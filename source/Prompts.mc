import Toybox.Lang;
import Toybox.Position;
import Toybox.System;
import Toybox.Time;
import Toybox.Time.Gregorian;
import Toybox.Weather;

// Prompts sent to the model. Kept in English and out of the localized
// string resources on purpose: a Ukrainian system prompt nudges the model
// to answer in Ukrainian even when the question is asked in English.
module Prompts {

    const SYSTEM =
        "You are a voice assistant; the answer is read on a small round watch screen. " +
        "Always reply in the same language the user's question is in. " +
        "Plain text only: no markdown, headings, bullet lists or emoji. " +
        "Start with the substance, no preamble, don't repeat the question.";

    // Indexed by LengthMode. ~300 characters fit on one screen.
    const LENGTH_RULES = [
        "Length: a short answer of 3-5 sentences, about 300-550 characters.",
        "Length: a substantive answer of 6-10 sentences, about 600-1100 characters. " +
            "Give the main point and key details. 2-3 paragraphs separated by a blank line are fine.",
        "Length: an extended answer of 12-25 sentences, about 1200-2300 characters. " +
            "Split into 3-6 paragraphs separated by a blank line. Give explanation, details and examples."
    ];

    // Added when web search is enabled.
    const SEARCH_RULE =
        "You can search the web. Use it for anything current or time-sensitive " +
        "(weather, news, prices, scores, schedules, opening hours). " +
        "Do not include URLs, links or source citations in the answer.";

    const DAY_NAMES = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];

    // "Current local date and time: 2026-11-28 18:45 (Saturday, UTC+02:00)."
    function dateTimeRule() as String {
        var t = Gregorian.info(Time.now(), Time.FORMAT_SHORT);
        var offset = System.getClockTime().timeZoneOffset; // seconds
        var sign = offset < 0 ? "-" : "+";
        var abs = offset < 0 ? -offset : offset;
        var day = DAY_NAMES[((t.day_of_week as Number) - 1) % 7] as String;
        return "Current local date and time: " +
            (t.year as Number).format("%04d") + "-" + (t.month as Number).format("%02d") + "-" +
            (t.day as Number).format("%02d") + " " + (t.hour as Number).format("%02d") + ":" +
            (t.min as Number).format("%02d") + " (" + day + ", UTC" + sign +
            (abs / 3600).format("%02d") + ":" + ((abs % 3600) / 60).format("%02d") + ").";
    }

    // Approximate location: the watch's last known GPS position (no GPS fix is
    // started), falling back to the weather observation point. Rounded to
    // ~1 km. Returns null if neither is available.
    function locationRule() as String? {
        var loc = lastGpsPosition();
        if (loc == null) {
            loc = weatherPosition();
        }
        if (loc == null) {
            return null;
        }
        var deg = loc.toDegrees();
        var lat = deg[0] as Double;
        var lon = deg[1] as Double;
        // (0, 0) is what an empty position looks like on some devices.
        if (lat == 0.0d && lon == 0.0d) {
            return null;
        }
        System.println("Location: " + lat.format("%.2f") + ", " + lon.format("%.2f"));
        return "The user's approximate location: latitude " + lat.format("%.2f") +
            ", longitude " + lon.format("%.2f") + ". " +
            "Use it when the question refers to 'here', local weather, nearby places, etc.";
    }

    function lastGpsPosition() as Position.Location? {
        var info = Position.getInfo();
        if (info == null || info.accuracy == Position.QUALITY_NOT_AVAILABLE) {
            return null;
        }
        return info.position;
    }

    function weatherPosition() as Position.Location? {
        if (!(Toybox has :Weather)) {
            return null;
        }
        var cc = Weather.getCurrentConditions();
        return cc != null ? cc.observationLocationPosition : null;
    }

    function languageRule(language as String) as String {
        return "The question was spoken in language '" + language +
            "' (ISO 639-1 code). Reply only in that language.";
    }
}
