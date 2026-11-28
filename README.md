# Ask AI — голосовий ChatGPT для Garmin fēnix 9 Pro Solar

Натискаєте кнопку → говорите (до 15 с) → годинник показує коротку відповідь.

![Ask AI](docs/hero-1440x720.png)

<p align="center">
  <img src="docs/screenshots/1-home.jpg" width="200" alt="Home">
  <img src="docs/screenshots/3-listening.jpg" width="200" alt="Listening">
  <img src="docs/screenshots/2-thinking.jpg" width="200" alt="Thinking">
  <img src="docs/screenshots/4-answer.jpg" width="200" alt="Answer">
</p>

## Як це працює

```
годинник (мікрофон, Ogg/Opus 16 kHz)
   │  Bluetooth → телефон (Garmin Connect) → інтернет
   ├─ 1) POST /v1/audio/transcriptions  (gpt-transcribe, multipart)  → текст питання
   └─ 2) POST /v1/chat/completions      (gpt-6-luna, JSON)           → відповідь 1–3 речення
```

Сервер-проксі не потрібен. Ключ OpenAI зберігається в налаштуваннях застосунку на годиннику.

## Керування

| Дія | Кнопка / жест |
|---|---|
| Почати / зупинити запис | START або тап по екрану |
| Скасувати / назад / вихід | BACK або свайп вправо |
| Довжина відповіді (на головному екрані) | UP — коротша, DOWN — довша |
| Прокрутка відповіді | UP / DOWN або свайп |

## Налаштування (Garmin Connect → Пристрої → Мої застосунки → Ask AI → Налаштування)

| Поле | Типово | Примітка |
|---|---|---|
| Ключ OpenAI API | — | обов'язково |
| Модель для відповіді | `gpt-6-luna` | можна `gpt-6.1-terra` — розумніша, повільніша |
| Reasoning effort | `none` | порожньо = не передавати параметр |
| Модель розпізнавання | `gpt-transcribe` | |

У симуляторі: **File → Edit Application Settings** (після запуску через `./run.sh`).

## Збірка

```bash
SDK="$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks/$(ls "$HOME/Library/Application Support/Garmin/ConnectIQ/Sdks" | tail -1)"
"$SDK/bin/monkeyc" -d fenix9prosolar51mm -f monkey.jungle -o bin/askAI.prg -y ~/garmin-keys/developer_key.der
```

У VS Code: **F5** (Run → Start Debugging).

## Запуск у симуляторі

```bash
./run.sh
```

Скрипт збирає застосунок, запускає симулятор і передає разом із `.prg` файл налаштувань
(`-a bin/askAI-settings.json:GARMIN/Settings/ASKAI-settings.json`). Без цього файлу
симулятор пише, що в застосунку немає налаштувань.

## Встановлення на годинник

```bash
echo 'sk-...' > ~/garmin-keys/openai.key && chmod 600 ~/garmin-keys/openai.key
./deploy.sh
```

`deploy.sh` збирає `bin/AskAI-watch.prg` з ключем усередині (вихідні файли не змінюються).
Не передавайте цей `.prg` нікому: у ньому ваш ключ.

1. Під'єднайте годинник кабелем (на macOS — через OpenMTP).
2. Скопіюйте `bin/AskAI-watch.prg` у `GARMIN/Apps/`.
3. Від'єднайте — застосунок з'явиться в списку.
4. **Ключ для sideload-версії.** Налаштування в Garmin Connect на телефоні працюють лише
   для застосунків зі Store. Тому є два варіанти:
   - швидко: впишіть ключ у `resources/settings/properties.xml` (`openaiKey`), зберіть
     і скопіюйте `.prg`. Не комітьте файл із ключем;
   - зручно: завантажте `.iq` у Connect IQ Store як **Beta app** (видно лише вам).
     Тоді ключ задається з телефону, як і планували.

## Connect IQ Store (Beta)

```bash
./package.sh
```

Збирає `bin/AskAI.iq` без ключа (з перевіркою на секрети). Порядок завантаження, тексти для форми та іконка — у [STORE.md](STORE.md) і `store/`.

## Що треба перевірити на першому тесті (не підтверджено документацією)

- `Audio.Capture` викликається як функції модуля, а `Recorder` передається як об'єкт Callbacks.
- Ogg/Opus з годинника приймається `gpt-transcribe`.
- `makeWebRequest` відправляє ByteArray-тіло з `multipart/form-data` (з SDK 6.0.3 дозволено довільний Content-Type).
- Розмір запису: 15 с Opus ≈ 30–50 KB (ліміт у коді — 200 KB).

Розмір аудіо пишеться в лог симулятора (`Audio bytes: …`).
