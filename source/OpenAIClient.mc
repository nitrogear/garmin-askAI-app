import Toybox.Communications;
import Toybox.Lang;
import Toybox.StringUtil;
import Toybox.System;

// Two-step OpenAI flow, no proxy:
//   1) POST /v1/audio/transcriptions (multipart, Ogg/Opus)  -> question text
//   2) POST /v1/chat/completions (JSON)                      -> short answer
class OpenAIClient {

    private const TRANSCRIBE_URL = "https://api.openai.com/v1/audio/transcriptions";
    private const CHAT_URL = "https://api.openai.com/v1/chat/completions";
    private const RESPONSES_URL = "https://api.openai.com/v1/responses";
    private const BOUNDARY = "askaiBoundary7MA4YWxkTrZu0gW";

    // Languages the speech-to-text may detect (ISO 639-1). Limiting the set
    // improves accuracy; the detected one is reported back in `language`.
    private const STT_LANGUAGES = ["uk", "en", "de", "es"];

    // Language code detected in the last transcription (e.g. "en"), or null.
    var language as String? = null;

    private var _apiKey as String;
    private var _onTranscribed as Method(code as Number, text as String?, err as String?) as Void;
    private var _onAnswered as Method(code as Number, text as String?, err as String?) as Void;

    function initialize(apiKey as String,
                        onTranscribed as Method(code as Number, text as String?, err as String?) as Void,
                        onAnswered as Method(code as Number, text as String?, err as String?) as Void) {
        _apiKey = apiKey;
        _onTranscribed = onTranscribed;
        _onAnswered = onAnswered;
    }

    // ---------- Step 1: speech-to-text ----------

    function transcribe(audio as ByteArray, model as String) as Void {
        var head = part("model", model);
        for (var i = 0; i < STT_LANGUAGES.size(); i++) {
            head += part("languages[]", STT_LANGUAGES[i]);
        }
        head +=
            "--" + BOUNDARY + "\r\n" +
            "Content-Disposition: form-data; name=\"file\"; filename=\"question.ogg\"\r\n" +
            "Content-Type: audio/ogg\r\n\r\n";
        var tail = "\r\n--" + BOUNDARY + "--\r\n";

        var body = toBytes(head);
        body.addAll(audio);
        body.addAll(toBytes(tail));

        Communications.makeWebRequest(
            TRANSCRIBE_URL,
            null,
            {
                :method => Communications.HTTP_REQUEST_METHOD_POST,
                :headers => {
                    "Content-Type" => "multipart/form-data; boundary=" + BOUNDARY,
                    "Authorization" => "Bearer " + _apiKey
                },
                :body => body,
                :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
            },
            method(:onTranscribeResponse)
        );
    }

    function onTranscribeResponse(code as Number, data as Dictionary or String or Null) as Void {
        language = null;
        if (code == 200 && data instanceof Dictionary) {
            // {"text": "...", "languages": [{"code": "en"}]}
            var langs = data["languages"];
            if (langs instanceof Array && langs.size() > 0 && langs[0] instanceof Dictionary) {
                var c = (langs[0] as Dictionary)["code"];
                if (c instanceof String) {
                    language = c;
                }
            }
            System.println("STT language: " + language);
            var text = data["text"];
            _onTranscribed.invoke(code, text instanceof String ? text : null, null);
        } else {
            _onTranscribed.invoke(code, null, errorMessage(data));
        }
    }

    // ---------- Step 2: answer ----------

    function ask(question as String, model as String, effort as String,
                 systemPrompt as String, maxTokens as Number) as Void {
        var params = {
            "model" => model,
            "max_completion_tokens" => maxTokens,
            "store" => false,
            "messages" => [
                { "role" => "system", "content" => systemPrompt },
                { "role" => "user", "content" => question }
            ]
        } as Dictionary<Object, Object>;
        if (effort.length() > 0) {
            params["reasoning_effort"] = effort;
        }

        Communications.makeWebRequest(
            CHAT_URL,
            params,
            {
                :method => Communications.HTTP_REQUEST_METHOD_POST,
                :headers => {
                    "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON,
                    "Authorization" => "Bearer " + _apiKey
                },
                :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
            },
            method(:onChatResponse)
        );
    }

    function onChatResponse(code as Number, data as Dictionary or String or Null) as Void {
        if (code == 200 && data instanceof Dictionary) {
            var choices = data["choices"];
            if (choices instanceof Array && choices.size() > 0) {
                var message = (choices[0] as Dictionary)["message"];
                if (message instanceof Dictionary) {
                    var content = message["content"];
                    if (content instanceof String) {
                        _onAnswered.invoke(code, content, null);
                        return;
                    }
                }
            }
            _onAnswered.invoke(code, null, null);
        } else {
            _onAnswered.invoke(code, null, errorMessage(data));
        }
    }

    // ---------- Step 2 (alternative): answer with live web search ----------
    // POST /v1/responses with the built-in web_search tool; the model decides
    // when to search (tool_choice auto).

    private var _searchParams as Dictionary<Object, Object>? = null;
    private var _searchRetried as Boolean = false;

    function askWithSearch(question as String, model as String, effort as String,
                           systemPrompt as String, maxTokens as Number) as Void {
        var params = {
            "model" => model,
            "instructions" => systemPrompt,
            "input" => question,
            "max_output_tokens" => maxTokens,
            "store" => false,
            "tool_choice" => "auto",
            "tools" => [ { "type" => "web_search", "search_context_size" => "low" } ]
        } as Dictionary<Object, Object>;
        if (effort.length() > 0) {
            params["reasoning"] = { "effort" => effort };
        }
        _searchParams = params;
        _searchRetried = false;
        sendSearch();
    }

    private function sendSearch() as Void {
        Communications.makeWebRequest(
            RESPONSES_URL,
            _searchParams,
            {
                :method => Communications.HTTP_REQUEST_METHOD_POST,
                :headers => {
                    "Content-Type" => Communications.REQUEST_CONTENT_TYPE_JSON,
                    "Authorization" => "Bearer " + _apiKey
                },
                :responseType => Communications.HTTP_RESPONSE_CONTENT_TYPE_JSON
            },
            method(:onSearchResponse)
        );
    }

    function onSearchResponse(code as Number, data as Dictionary or String or Null) as Void {
        // Some models reject a reasoning effort (e.g. "none") together with
        // tools: retry once without the reasoning parameter.
        if (code == 400 && !_searchRetried && _searchParams != null && _searchParams.hasKey("reasoning")) {
            var err = errorMessage(data);
            if (err != null && err.find("reasoning") != null) {
                System.println("Retrying without reasoning: " + err);
                _searchRetried = true;
                _searchParams.remove("reasoning");
                sendSearch();
                return;
            }
        }
        _searchParams = null;
        if (code == 200 && data instanceof Dictionary) {
            // output: [ {type:"web_search_call",...},
            //           {type:"message", content:[{type:"output_text", text:"..."}]} ]
            var text = "";
            var output = data["output"];
            if (output instanceof Array) {
                for (var i = 0; i < output.size(); i++) {
                    var item = output[i];
                    if (item instanceof Dictionary && "message".equals(item["type"])) {
                        var content = item["content"];
                        if (content instanceof Array) {
                            for (var j = 0; j < content.size(); j++) {
                                var c = content[j];
                                if (c instanceof Dictionary && "output_text".equals(c["type"])
                                        && c["text"] instanceof String) {
                                    text += c["text"] as String;
                                }
                            }
                        }
                    } else if (item instanceof Dictionary && "web_search_call".equals(item["type"])) {
                        System.println("Web search used");
                    }
                }
            }
            _onAnswered.invoke(code, text.length() > 0 ? stripLinks(text) : null, null);
        } else {
            _onAnswered.invoke(code, null, errorMessage(data));
        }
    }

    // Removes markdown links / bare URLs that web-search answers may contain:
    //   "[site](https://...)" -> "site",  "(https://...)" -> "",  "https://..." -> ""
    static function stripLinks(s as String) as String {
        var idx = s.find("](http");
        while (idx != null) {
            var start = lastIndexOf(s, '[', idx);
            var close = indexFrom(s, ')', idx);
            if (start < 0 || close < 0) { break; }
            s = s.substring(0, start) + s.substring(start + 1, idx) + s.substring(close + 1, s.length());
            idx = s.find("](http");
        }
        idx = s.find("http");
        while (idx != null) {
            var end = idx;
            var chars = s.toCharArray();
            while (end < chars.size() && chars[end] != ' ' && chars[end] != ')' && chars[end] != '\n') { end++; }
            var from = idx;
            // drop a wrapping "(" ... ")" too
            if (from > 0 && chars[from - 1] == '(' && end < chars.size() && chars[end] == ')') {
                from--; end++;
            }
            s = s.substring(0, from) + s.substring(end, s.length());
            idx = s.find("http");
        }
        // tidy up leftovers like " ." or "( )" and double spaces
        s = replaceAll(s, "()", "");
        s = replaceAll(s, " .", ".");
        s = replaceAll(s, " ,", ",");
        s = replaceAll(s, "  ", " ");
        return s;
    }

    private static function lastIndexOf(s as String, ch as Char, before as Number) as Number {
        var chars = s.toCharArray();
        for (var i = before - 1; i >= 0; i--) {
            if (chars[i] == ch) { return i; }
        }
        return -1;
    }

    private static function indexFrom(s as String, ch as Char, from as Number) as Number {
        var chars = s.toCharArray();
        for (var i = from; i < chars.size(); i++) {
            if (chars[i] == ch) { return i; }
        }
        return -1;
    }

    private static function replaceAll(s as String, what as String, with as String) as String {
        var idx = s.find(what);
        while (idx != null) {
            s = s.substring(0, idx) + with + s.substring(idx + what.length(), s.length());
            idx = s.find(what);
        }
        return s;
    }

    // ---------- helpers ----------

    private function part(name as String, value as String) as String {
        return "--" + BOUNDARY + "\r\n" +
            "Content-Disposition: form-data; name=\"" + name + "\"\r\n\r\n" +
            value + "\r\n";
    }

    private function toBytes(s as String) as ByteArray {
        return StringUtil.convertEncodedString(s, {
            :fromRepresentation => StringUtil.REPRESENTATION_STRING_PLAIN_TEXT,
            :toRepresentation => StringUtil.REPRESENTATION_BYTE_ARRAY,
            :encoding => StringUtil.CHAR_ENCODING_UTF8
        }) as ByteArray;
    }

    // Extracts OpenAI's {"error":{"message":...}} if present.
    private function errorMessage(data as Dictionary or String or Null) as String? {
        if (data instanceof Dictionary) {
            var err = data["error"];
            if (err instanceof Dictionary && err["message"] instanceof String) {
                return err["message"] as String;
            }
        }
        return null;
    }
}
