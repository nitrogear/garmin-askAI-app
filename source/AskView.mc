import Toybox.Graphics;
import Toybox.Lang;
import Toybox.System;
import Toybox.Math;
import Toybox.WatchUi;

const APP_VERSION = "0.4.1";

// Minimal UI for a 280x280 round MIP screen (64 colors): black background,
// white text, one orange accent, red while recording.
class AskView extends WatchUi.View {

    const ACCENT = 0xFF5500;
    const REC = 0xFF0000;
    const DIM = 0xAAAAAA;
    const FAINT = 0x555555;

    private var _c as AskController;
    private var _lines as Array<String> = [];
    private var _scroll as Number = 0;
    private var _visibleLines as Number = 1;

    function initialize(controller as AskController) {
        View.initialize();
        _c = controller;
    }

    function onStateChanged() as Void {
        _lines = [];
        _scroll = 0;
    }

    // +1 down, -1 up. Returns true if the view consumed it.
    function scroll(delta as Number) as Boolean {
        if (_lines.size() <= _visibleLines) {
            return false;
        }
        var max = _lines.size() - _visibleLines;
        var next = _scroll + delta * (_visibleLines - 1 > 0 ? _visibleLines - 1 : 1);
        if (next < 0) { next = 0; }
        if (next > max) { next = max; }
        if (next != _scroll) {
            _scroll = next;
            WatchUi.requestUpdate();
        }
        return true;
    }

    function onUpdate(dc as Dc) as Void {
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_BLACK);
        dc.clear();
        if (dc has :setAntiAlias) {
            dc.setAntiAlias(true);
        }

        switch (_c.state) {
            case STATE_IDLE:
                drawIdle(dc);
                break;
            case STATE_RECORDING:
                drawRecording(dc);
                break;
            case STATE_TRANSCRIBING:
                drawBusy(dc, Rez.Strings.Transcribing, null);
                break;
            case STATE_THINKING:
                drawBusy(dc, Rez.Strings.Thinking, _c.question);
                break;
            case STATE_ANSWER:
                drawText(dc, _c.answer, Graphics.COLOR_WHITE);
                break;
            case STATE_ERROR:
                drawError(dc);
                break;
        }
    }

    // ---------- screens ----------

    private function drawIdle(dc as Dc) as Void {
        var cx = dc.getWidth() / 2;
        var cy = dc.getHeight() / 2 - 10;
        dc.setColor(ACCENT, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, 54);
        drawMic(dc, cx, cy, Graphics.COLOR_WHITE, ACCENT);

        dc.setColor(DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 30, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.HintTap) as String, Graphics.TEXT_JUSTIFY_CENTER);

        // Answer length (changed with UP/DOWN).
        var mode = _c.getLengthMode();
        dc.setColor(ACCENT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy + 64, Graphics.FONT_XTINY,
            AskController.lengthName(mode) + " (" + AskController.lengthHint(mode) + ")",
            Graphics.TEXT_JUSTIFY_CENTER);
        // Arrows next to the UP / DOWN buttons on the left bezel.
        drawTriangle(dc, 24, 100, true, (mode as Number) > LENGTH_SHORT ? ACCENT : FAINT);
        drawTriangle(dc, 24, 180, false, (mode as Number) < LENGTH_LONG ? ACCENT : FAINT);

        // Provider label: right edge, vertically centered.
        dc.setColor(DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(dc.getWidth() - 10, dc.getHeight() / 2, Graphics.FONT_XTINY, "ChatGPT",
            Graphics.TEXT_JUSTIFY_RIGHT | Graphics.TEXT_JUSTIFY_VCENTER);

        dc.setColor(FAINT, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, dc.getHeight() - 42, Graphics.FONT_XTINY,
            (WatchUi.loadResource(Rez.Strings.VersionLabel) as String) + " " + APP_VERSION,
            Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawTriangle(dc as Dc, x as Number, y as Number, up as Boolean, color as Number) as Void {
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        if (up) {
            dc.fillPolygon([[x - 7, y + 5], [x + 7, y + 5], [x, y - 6]]);
        } else {
            dc.fillPolygon([[x - 7, y - 5], [x + 7, y - 5], [x, y + 6]]);
        }
    }

    private function drawRecording(dc as Dc) as Void {
        var w = dc.getWidth();
        var cx = w / 2;
        var cy = dc.getHeight() / 2 - 10;
        var elapsed = System.getTimer() - _c.recordStartedAt;
        if (elapsed < 0) { elapsed = 0; }
        var total = MAX_RECORD_MS;
        if (elapsed > total) { elapsed = total; }

        // Remaining-time ring around the bezel.
        dc.setPenWidth(6);
        dc.setColor(FAINT, Graphics.COLOR_TRANSPARENT);
        dc.drawCircle(cx, dc.getHeight() / 2, w / 2 - 5);
        var remainingDeg = 360 - (360 * elapsed / total);
        if (remainingDeg > 0) {
            dc.setColor(REC, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(cx, dc.getHeight() / 2, w / 2 - 5, Graphics.ARC_CLOCKWISE, 90, 90 - remainingDeg);
        }
        dc.setPenWidth(1);

        // Pulsing record button.
        var pulse = (_c.animFrame % 8);
        var r = 50 + (pulse < 4 ? pulse : 8 - pulse) * 2;
        dc.setColor(REC, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, cy, r);
        drawMic(dc, cx, cy, Graphics.COLOR_WHITE, REC);

        var secs = (total - elapsed + 999) / 1000;
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy + 62, Graphics.FONT_SMALL, secs.toString(), Graphics.TEXT_JUSTIFY_CENTER);
        dc.setColor(DIM, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, dc.getHeight() - 46, Graphics.FONT_XTINY,
            WatchUi.loadResource(Rez.Strings.Recording) as String, Graphics.TEXT_JUSTIFY_CENTER);
    }

    private function drawBusy(dc as Dc, label as ResourceId, subtitle as String?) as Void {
        var w = dc.getWidth();
        var cx = w / 2;
        var cy = dc.getHeight() / 2;

        // Rotating accent arc along the bezel.
        var start = 90 - (_c.animFrame * 18) % 360;
        dc.setPenWidth(6);
        dc.setColor(ACCENT, Graphics.COLOR_TRANSPARENT);
        dc.drawArc(cx, cy, w / 2 - 5, Graphics.ARC_CLOCKWISE, start, start - 70);
        dc.setPenWidth(1);

        var dots = ["", ".", "..", "..."][(_c.animFrame / 4) % 4];
        dc.setColor(Graphics.COLOR_WHITE, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, cy - 40, Graphics.FONT_SMALL,
            (WatchUi.loadResource(label) as String) + dots, Graphics.TEXT_JUSTIFY_CENTER);

        if (subtitle != null) {
            dc.setColor(DIM, Graphics.COLOR_TRANSPARENT);
            var fitted = Graphics.fitTextToArea("«" + subtitle + "»", Graphics.FONT_XTINY, 190, 80, true);
            if (fitted != null) {
                dc.drawText(cx, cy, Graphics.FONT_XTINY, fitted, Graphics.TEXT_JUSTIFY_CENTER);
            }
        }
    }

    private function drawError(dc as Dc) as Void {
        var cx = dc.getWidth() / 2;
        dc.setColor(ACCENT, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, 62, 20);
        dc.setColor(Graphics.COLOR_BLACK, Graphics.COLOR_TRANSPARENT);
        dc.drawText(cx, 62, Graphics.FONT_SMALL, "!", Graphics.TEXT_JUSTIFY_CENTER | Graphics.TEXT_JUSTIFY_VCENTER);
        drawText(dc, _c.errorText, DIM);
    }

    // Wrapped, scrollable text centered in the round screen.
    private function drawText(dc as Dc, text as String?, color as Number) as Void {
        if (text == null) {
            return;
        }
        var font = Graphics.FONT_XTINY;
        var top = 50;
        var bottom = dc.getHeight() - 40;
        var width = 196;
        var lineH = dc.getFontHeight(font);
        _visibleLines = (bottom - top) / lineH;
        if (_lines.size() == 0) {
            var wrapped = Graphics.fitTextToArea(text, font, width, 10000, false);
            _lines = splitLines(wrapped != null ? wrapped : text);
        }
        var cx = dc.getWidth() / 2;
        var count = _lines.size();
        var shown = count - _scroll < _visibleLines ? count - _scroll : _visibleLines;
        // Vertically center short answers.
        var y = top + ((_visibleLines - shown) * lineH) / 2;

        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        for (var i = 0; i < shown; i++) {
            dc.drawText(cx, y + i * lineH, font, _lines[_scroll + i], Graphics.TEXT_JUSTIFY_CENTER);
        }

        // Scroll indicator on the right bezel.
        if (count > _visibleLines) {
            var h = dc.getHeight();
            var r = dc.getWidth() / 2 - 4;
            var span = 60;
            var frac = _scroll.toFloat() / (count - _visibleLines);
            var mid = 30 - (frac * span).toNumber();
            dc.setPenWidth(4);
            dc.setColor(FAINT, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(cx, h / 2, r, Graphics.ARC_CLOCKWISE, 30, -30);
            dc.setColor(ACCENT, Graphics.COLOR_TRANSPARENT);
            dc.drawArc(cx, h / 2, r, Graphics.ARC_CLOCKWISE, mid + 6, mid - 6);
            dc.setPenWidth(1);
        }
    }

    // ---------- drawing helpers ----------

    // Microphone: capsule, U-shaped holder (bottom half), stem and base.
    // The holder is drawn as a filled ring with the top half erased in the
    // background color, so its band has a constant width and clean ends
    // (pen-drawn arcs with thick strokes leave jagged joins on MIP).
    private function drawMic(dc as Dc, cx as Number, cy as Number, color as Number, bg as Number) as Void {
        var hy = cy - 6;        // holder center
        var outer = 20;
        var inner = 16;
        // holder ring
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, hy, outer);
        dc.setColor(bg, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx, hy, inner);
        dc.fillRectangle(cx - outer - 1, hy - outer - 1, 2 * outer + 2, outer + 1); // erase top half
        // rounded tips at the ends of the holder
        dc.setColor(color, Graphics.COLOR_TRANSPARENT);
        dc.fillCircle(cx - (outer + inner) / 2, hy, (outer - inner) / 2);
        dc.fillCircle(cx + (outer + inner) / 2, hy, (outer - inner) / 2);
        // capsule
        dc.fillRoundedRectangle(cx - 10, cy - 30, 20, 34, 10);
        // stem and base
        dc.fillRectangle(cx - 2, hy + outer - 1, 4, 9);
        dc.fillRoundedRectangle(cx - 11, hy + outer + 6, 22, 4, 2);
    }

    private function splitLines(s as String) as Array<String> {
        var out = [] as Array<String>;
        var rest = s;
        var idx = rest.find("\n");
        while (idx != null) {
            out.add(rest.substring(0, idx) as String);
            rest = rest.substring(idx + 1, rest.length()) as String;
            idx = rest.find("\n");
        }
        out.add(rest);
        return out;
    }
}
