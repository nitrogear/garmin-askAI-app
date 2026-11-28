# Ask AI — voice ChatGPT for Garmin fēnix 9 Pro Solar

**English** · [Українська](README-ua.md)

Press START → speak (up to 15 s) → the watch shows ChatGPT's answer.
No proxy server: the watch talks to the OpenAI API directly through your phone, using your own key.

![Ask AI](docs/hero-1440x720.png)

<p align="center">
  <img src="docs/screenshots/1-home.jpg" width="200" alt="Home">
  <img src="docs/screenshots/3-listening.jpg" width="200" alt="Listening">
  <img src="docs/screenshots/2-thinking.jpg" width="200" alt="Thinking">
  <img src="docs/screenshots/4-answer.jpg" width="200" alt="Answer">
</p>

## Features

- **Voice question → text answer** on the watch screen, with scrolling.
- **Answers in the language of the question:** Ukrainian, English, German, Spanish (detected automatically).
- **Three answer lengths:** short (1–2 screens), detailed (2–4), extended (4–8). Switch with UP/DOWN on the main screen.
- **Up-to-date information from the web:** weather, news, prices, scores, schedules (OpenAI web search, can be turned off).
- **Context:** every question includes the current date, time and time zone, and optionally your approximate location: the watch's last known GPS position, rounded to ~1 km.
- Minimal interface designed for the 280×280 MIP screen.

Release history: [CHANGELOG.md](CHANGELOG.md).

## Requirements

- A **fēnix 9 Pro Solar 51mm** watch (other models are not supported yet).
- A phone with Garmin Connect nearby: internet access goes over Bluetooth.
- An [OpenAI API](https://platform.openai.com/api-keys) key with credit.

## How it works

```
watch (microphone, Ogg/Opus 16 kHz)
   │  Bluetooth → phone (Garmin Connect) → internet
   ├─ 1) POST /v1/audio/transcriptions  (gpt-transcribe)        → question text and language
   └─ 2) POST /v1/responses + web_search (gpt-6-luna)           → answer
         or /v1/chat/completions when web search is off
```

The system prompt (length, date/time, location, language) is in [source/Prompts.mc](source/Prompts.mc).

## Controls

| Action | Button / gesture |
|---|---|
| Start / stop recording | START or tap the screen |
| Cancel / back / exit | BACK or swipe right |
| Answer length (main screen) | UP — shorter, DOWN — longer |
| Scroll the answer | UP / DOWN or swipe |

## Settings

Connect IQ (or Garmin Connect) app on the phone → Ask AI → Settings. Works for the version installed from the Connect IQ Store.

| Setting | Default | Notes |
|---|---|---|
| OpenAI API key | — | required |
| Chat model | `gpt-6-luna` | model used for answers |
| Reasoning effort | `none` | empty = parameter not sent |
| Transcribe model | `gpt-transcribe` | speech-to-text model |
| Web search | on | searches the web for current questions (paid, ~$10 per 1,000 searches) |
| Send approximate location | on | approximate coordinates for "here" questions |

In the simulator: **File → Edit Application Settings** (after starting it with `./run.sh`).

## Privacy

There is no server of our own. The voice recording, question text, date/time and (if enabled) approximate
coordinates are sent directly to the OpenAI API with your key and are used only to answer the question.
The key is stored in the app settings on the watch.

## Development

You need the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) (9.x), Java 17+ and a developer key
at `~/garmin-keys/developer_key.der`.

### Run in the simulator

```bash
./run.sh
```

The script builds the app, starts the simulator and pushes the settings file along with the `.prg`
(`-a bin/askAI-settings.json:GARMIN/Settings/ASKAI-settings.json`). Without that file the simulator
says the app has no settings. To test location, set a position in **Simulation → Set Position**.

### Install on the watch (sideload)

```bash
echo 'sk-...' > ~/garmin-keys/openai.key && chmod 600 ~/garmin-keys/openai.key
./deploy.sh
```

`deploy.sh` builds `bin/AskAI-watch.prg` with the key baked in (source files are not changed), because
sideloaded apps don't receive settings from the phone. Don't share this `.prg` with anyone — it contains your key.

1. Connect the watch with a cable (on macOS, use OpenMTP).
2. Copy `bin/AskAI-watch.prg` to `GARMIN/Apps/`.
3. Disconnect — the app appears in the app list.

### Connect IQ Store (Beta)

```bash
./package.sh
```

Builds `bin/AskAI.iq` without the key (with a secrets check). Upload steps and listing texts are in
[STORE.md](STORE.md); the icon and image generators are in `store/`, store images are in `docs/`.
