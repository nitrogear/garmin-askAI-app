# Changelog

## 0.4.1
- Location for "here" questions now comes from the watch's last known GPS position (falls back to the weather location), so local weather and nearby questions work even when weather data has no place name. Needs the new Location (Positioning) permission.
- Fixed a possible "Error 400: failed to parse JSON value" when location was added to the question.

## 0.4
- Live web search: questions about weather, news, prices, scores and schedules are answered with up-to-date information (OpenAI web search; can be turned off in settings).
- Every question now includes the current date, time and time zone, so "today", "tomorrow" and "what time is it" are answered correctly.
- Optional approximate location (from the watch's weather data) for "here" questions such as local weather. Can be turned off in settings.
- New settings: "Web search" and "Send approximate location".

## 0.3.1
- New app icon: chat bubble with "AI" and a microphone.
- Redrawn microphone on the watch screen.

## 0.3
- Answers come back in the language of the question.
- German and Spanish: interface translations and speech recognition (with English and Ukrainian).

## 0.2
- Three answer lengths (short / detailed / extended), switched with UP/DOWN on the main screen.
- Smaller answer font; more text per screen.
- Version shown on the main screen.

## 0.1
- First version: voice question → speech-to-text → ChatGPT answer on the watch.
