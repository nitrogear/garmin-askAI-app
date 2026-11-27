import Toybox.Audio;
import Toybox.Lang;
import Toybox.System;

// Records microphone audio (Ogg/Opus, 16 kHz mono) into one ByteArray.
// Implements the Audio.Capture.Callbacks interface (onData/onError/onComplete).
class Recorder {

    private var _buffer as ByteArray = []b;
    private var _onDone as Method(audio as ByteArray) as Void;
    private var _onFail as Method(error as Number) as Void;
    private var _active as Boolean = false;

    function initialize(onDone as Method(audio as ByteArray) as Void,
                        onFail as Method(error as Number) as Void) {
        _onDone = onDone;
        _onFail = onFail;
    }

    static function format() as Audio.AudioFormat {
        return {
            :containerFormat => Audio.CONTAINER_OGG,
            :codec => Audio.CODEC_OPUS,
            :frequency => Audio.FREQ_16_KHZ,
            :channels => Audio.CHANNEL_MONO
        };
    }

    static function isSupported() as Boolean {
        if (!(Toybox has :Audio) || !(Audio has :Capture)) {
            return false;
        }
        return Audio.Capture.isFormatSupported(format());
    }

    // Returns false if capture could not start.
    function start() as Boolean {
        _buffer = []b;
        var settings = {
            :format => format(),
            :windowFilledBehavior => Audio.Capture.WINDOW_FILLED_CONTINUE
        };
        var filters = Audio.Capture.getSupportedFilters();
        if (filters.indexOf(Audio.Capture.FILTER_NREC) >= 0) {
            settings[:filters] = [Audio.Capture.FILTER_NREC];
        }
        try {
            Audio.Capture.initializeAudioCapture(self, settings);
            Audio.Capture.start();
        } catch (e) {
            System.println("Capture init failed: " + e.getErrorMessage());
            return false;
        }
        _active = true;
        return true;
    }

    // Stop recording; remaining data is flushed to onData, then onComplete fires.
    function stop() as Void {
        if (_active && Audio.Capture.getState() == Audio.Capture.CAPTURE_CAPTURING) {
            Audio.Capture.stop();
        }
    }

    // Abort without delivering audio.
    function cancel() as Void {
        var wasActive = _active;
        _active = false;
        if (wasActive && Audio.Capture.getState() == Audio.Capture.CAPTURE_CAPTURING) {
            Audio.Capture.stop();
        }
        _buffer = []b;
    }

    // --- Audio.Capture.Callbacks ---

    function onData(audioData as ByteArray) as Void {
        if (_active) {
            _buffer.addAll(audioData);
        }
    }

    function onError(error as Audio.Capture.Error) as Void {
        if (_active) {
            _active = false;
            _buffer = []b;
            _onFail.invoke(error as Number);
        }
    }

    function onComplete() as Void {
        if (_active) {
            _active = false;
            var audio = _buffer;
            _buffer = []b;
            _onDone.invoke(audio);
        }
    }
}
