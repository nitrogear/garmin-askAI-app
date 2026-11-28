import Toybox.Application;
import Toybox.Attention;
import Toybox.Communications;
import Toybox.Lang;
import Toybox.System;
import Toybox.Timer;
import Toybox.WatchUi;

enum AskState {
    STATE_IDLE,
    STATE_RECORDING,
    STATE_TRANSCRIBING,
    STATE_THINKING,
    STATE_ANSWER,
    STATE_ERROR
}

const MAX_RECORD_MS = 15000;
const ANIM_MS = 120;
const MAX_AUDIO_BYTES = 200000;

// Answer length modes (stored on the watch in Application.Storage).
enum LengthMode {
    LENGTH_SHORT,    // 1-2 screens
    LENGTH_MEDIUM,   // 2-4 screens
    LENGTH_LONG      // 4-8 screens
}
const STORAGE_LENGTH = "lengthMode";
// Upper bound on generated tokens per mode (Cyrillic ≈ 2-3 chars per token).
// Sized for FONT_XTINY answers (~300 chars per screen).
const LENGTH_TOKENS = [700, 1400, 3000];

// State machine: idle -> recording -> transcribing -> thinking -> answer/error.
class AskController {

    var state as AskState = STATE_IDLE;
    var question as String? = null;
    var answer as String? = null;
    var errorText as String? = null;
    var recordStartedAt as Number = 0;
    var animFrame as Number = 0;

    private var _view as AskView?;
    private var _recorder as Recorder;
    private var _client as OpenAIClient?;
    private var _stopTimer as Timer.Timer = new Timer.Timer();
    private var _animTimer as Timer.Timer = new Timer.Timer();
    private var _animRunning as Boolean = false;

    function initialize() {
        _recorder = new Recorder(method(:onAudioReady), method(:onAudioError));
    }

    function setView(view as AskView) as Void {
        _view = view;
    }

    // ---------- answer length setting ----------

    function getLengthMode() as LengthMode {
        var v = null;
        try {
            v = Application.Storage.getValue(STORAGE_LENGTH);
        } catch (e) {
        }
        if (v instanceof Number && v >= LENGTH_SHORT && v <= LENGTH_LONG) {
            return v as LengthMode;
        }
        return LENGTH_MEDIUM;
    }

    function setLengthMode(mode as LengthMode) as Void {
        Application.Storage.setValue(STORAGE_LENGTH, mode as Number);
        WatchUi.requestUpdate();
    }

    // UP/DOWN on the idle screen: step through short -> medium -> long.
    // Returns true if handled (only on the idle screen).
    function stepLength(delta as Number) as Boolean {
        if (state != STATE_IDLE) {
            return false;
        }
        var next = (getLengthMode() as Number) + delta;
        if (next < LENGTH_SHORT) { next = LENGTH_SHORT; }
        if (next > LENGTH_LONG) { next = LENGTH_LONG; }
        if (next != getLengthMode()) {
            setLengthMode(next as LengthMode);
            buzz(25);
        }
        return true;
    }

    static function lengthName(mode as LengthMode) as String {
        var ids = [Rez.Strings.LenShort, Rez.Strings.LenMedium, Rez.Strings.LenLong];
        return WatchUi.loadResource(ids[mode as Number]) as String;
    }

    static function lengthHint(mode as LengthMode) as String {
        var ids = [Rez.Strings.LenShortSub, Rez.Strings.LenMediumSub, Rez.Strings.LenLongSub];
        return WatchUi.loadResource(ids[mode as Number]) as String;
    }

    // Base prompt + length rule + date/time + (location) + (search rule) + language.
    private function systemPrompt(mode as LengthMode, language as String?, search as Boolean) as String {
        var prompt = Prompts.SYSTEM + " " + (Prompts.LENGTH_RULES[mode as Number] as String);
        prompt += " " + Prompts.dateTimeRule();
        if (boolProp("sendLocation", true)) {
            var loc = null;
            try {
                loc = Prompts.locationRule();
            } catch (e) {
            }
            if (loc != null) {
                prompt += " " + loc;
            }
        }
        if (search) {
            prompt += " " + Prompts.SEARCH_RULE;
        }
        if (language != null && language.length() > 0) {
            prompt += " " + Prompts.languageRule(language);
        }
        System.println("Prompt: " + prompt);
        return prompt;
    }

    private function boolProp(key as String, fallback as Boolean) as Boolean {
        var v = Application.Properties.getValue(key);
        return v instanceof Boolean ? v : fallback;
    }

    // ---------- user actions ----------

    // START button / tap.
    function onPrimary() as Void {
        if (state == STATE_RECORDING) {
            stopRecording();
        } else if (state == STATE_IDLE || state == STATE_ANSWER || state == STATE_ERROR) {
            startRecording();
        }
        // While a request is in flight the button is ignored.
    }

    // BACK button. Returns true if handled (false = exit app).
    function onBack() as Boolean {
        if (state == STATE_RECORDING) {
            _stopTimer.stop();
            _recorder.cancel();
            setState(STATE_IDLE);
            return true;
        }
        if (state == STATE_ANSWER || state == STATE_ERROR) {
            setState(STATE_IDLE);
            return true;
        }
        if (state == STATE_TRANSCRIBING || state == STATE_THINKING) {
            Communications.cancelAllRequests();
            setState(STATE_IDLE);
            return true;
        }
        return false;
    }

    function shutdown() as Void {
        _stopTimer.stop();
        _animTimer.stop();
        _recorder.cancel();
    }

    // ---------- recording ----------

    private function startRecording() as Void {
        if (apiKey().length() == 0) {
            fail(WatchUi.loadResource(Rez.Strings.ErrNoKey) as String);
            return;
        }
        if (!Recorder.isSupported() || !_recorder.start()) {
            fail(WatchUi.loadResource(Rez.Strings.ErrMic) as String);
            return;
        }
        question = null;
        answer = null;
        errorText = null;
        recordStartedAt = System.getTimer();
        _stopTimer.start(method(:stopRecording), MAX_RECORD_MS, false);
        buzz(60);
        setState(STATE_RECORDING);
    }

    function stopRecording() as Void {
        _stopTimer.stop();
        if (state == STATE_RECORDING) {
            buzz(40);
            setState(STATE_TRANSCRIBING);
            _recorder.stop(); // -> onAudioReady after flush
        }
    }

    function onAudioReady(audio as ByteArray) as Void {
        if (state != STATE_TRANSCRIBING) {
            return;
        }
        System.println("Audio bytes: " + audio.size());
        if (audio.size() < 200) {
            fail(WatchUi.loadResource(Rez.Strings.ErrEmpty) as String);
            return;
        }
        if (audio.size() > MAX_AUDIO_BYTES) {
            fail(WatchUi.loadResource(Rez.Strings.ErrTooLarge) as String);
            return;
        }
        var client = new OpenAIClient(apiKey(), method(:onTranscribed), method(:onAnswered));
        _client = client;
        client.transcribe(audio, prop("transcribeModel", "gpt-transcribe"));
    }

    function onAudioError(error as Number) as Void {
        _stopTimer.stop();
        fail(WatchUi.loadResource(Rez.Strings.ErrMic) as String + " (" + error + ")");
    }

    // ---------- network callbacks ----------

    function onTranscribed(code as Number, text as String?, err as String?) as Void {
        if (state != STATE_TRANSCRIBING) {
            return;
        }
        if (code != 200) {
            fail(httpError(code, err));
            return;
        }
        if (text == null || text.length() == 0) {
            fail(WatchUi.loadResource(Rez.Strings.ErrEmpty) as String);
            return;
        }
        question = text;
        setState(STATE_THINKING);
        var mode = getLengthMode();
        var client = _client as OpenAIClient;
        var search = boolProp("webSearch", true);
        var prompt = systemPrompt(mode, client.language, search);
        var model = prop("chatModel", "gpt-6-luna");
        var effort = prop("reasoningEffort", "");
        var tokens = LENGTH_TOKENS[mode as Number] as Number;
        if (search) {
            client.askWithSearch(text, model, effort, prompt, tokens);
        } else {
            client.ask(text, model, effort, prompt, tokens);
        }
    }

    function onAnswered(code as Number, text as String?, err as String?) as Void {
        if (state != STATE_THINKING) {
            return;
        }
        _client = null;
        if (code != 200) {
            fail(httpError(code, err));
            return;
        }
        if (text == null || text.length() == 0) {
            fail(WatchUi.loadResource(Rez.Strings.ErrEmpty) as String);
            return;
        }
        answer = text;
        buzz(80);
        setState(STATE_ANSWER);
    }

    // ---------- animation ----------

    function onAnimTick() as Void {
        animFrame++;
        if (state == STATE_RECORDING && System.getTimer() - recordStartedAt > MAX_RECORD_MS + 1000) {
            stopRecording(); // safety net if the stop timer was missed
        }
        WatchUi.requestUpdate();
    }

    // ---------- helpers ----------

    private function setState(newState as AskState) as Void {
        state = newState;
        var animate = newState == STATE_RECORDING || newState == STATE_TRANSCRIBING || newState == STATE_THINKING;
        if (animate && !_animRunning) {
            _animTimer.start(method(:onAnimTick), ANIM_MS, true);
            _animRunning = true;
        } else if (!animate && _animRunning) {
            _animTimer.stop();
            _animRunning = false;
        }
        if (_view != null) {
            _view.onStateChanged();
        }
        WatchUi.requestUpdate();
    }

    private function fail(message as String) as Void {
        _client = null;
        errorText = message;
        buzz(200);
        setState(STATE_ERROR);
    }

    private function httpError(code as Number, err as String?) as String {
        var base;
        if (code == Communications.BLE_CONNECTION_UNAVAILABLE || code == Communications.BLE_HOST_TIMEOUT) {
            base = WatchUi.loadResource(Rez.Strings.ErrNoPhone) as String;
        } else if (code == 401) {
            base = WatchUi.loadResource(Rez.Strings.ErrBadKey) as String;
        } else if (code == 429) {
            base = WatchUi.loadResource(Rez.Strings.ErrQuota) as String;
        } else if (code == Communications.BLE_REQUEST_TOO_LARGE) {
            base = WatchUi.loadResource(Rez.Strings.ErrTooLarge) as String;
        } else {
            base = WatchUi.loadResource(Rez.Strings.ErrGeneric) as String + " " + code;
        }
        if (err != null && code != 401) {
            var short = err.length() > 120 ? err.substring(0, 120) + "…" : err;
            return base + "\n" + short;
        }
        return base;
    }

    private function apiKey() as String {
        return prop("openaiKey", "");
    }

    private function prop(key as String, fallback as String) as String {
        var v = Application.Properties.getValue(key);
        if (v instanceof String) {
            var trimmed = trim(v);
            if (trimmed.length() > 0 || key.equals("reasoningEffort")) {
                return trimmed;
            }
        }
        return fallback;
    }

    private function trim(s as String) as String {
        var chars = s.toCharArray();
        var start = 0;
        var finish = chars.size();
        while (start < finish && chars[start] <= ' ') { start++; }
        while (finish > start && chars[finish - 1] <= ' ') { finish--; }
        return s.substring(start, finish) as String;
    }

    private function buzz(ms as Number) as Void {
        if (Attention has :vibrate) {
            Attention.vibrate([new Attention.VibeProfile(60, ms)]);
        }
    }
}
