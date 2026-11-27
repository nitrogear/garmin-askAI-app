import Toybox.Communications;
import Toybox.Lang;
import Toybox.StringUtil;

// Two-step OpenAI flow, no proxy:
//   1) POST /v1/audio/transcriptions (multipart, Ogg/Opus)  -> question text
//   2) POST /v1/chat/completions (JSON)                      -> short answer
class OpenAIClient {

    private const TRANSCRIBE_URL = "https://api.openai.com/v1/audio/transcriptions";
    private const CHAT_URL = "https://api.openai.com/v1/chat/completions";
    private const BOUNDARY = "askaiBoundary7MA4YWxkTrZu0gW";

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
        var head =
            part("model", model) +
            part("languages[]", "uk") +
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
        if (code == 200 && data instanceof Dictionary) {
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
