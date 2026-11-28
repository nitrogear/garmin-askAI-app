# Завантаження в Connect IQ Store (Beta)

## Чекліст

- [ ] `./package.sh` → `bin/AskAI.iq` (збирається без ключа; скрипт перевіряє, що секретів немає)
- [ ] Іконка для Store: `store/icon-500.png` (500×500)
- [ ] Hero image (необов'язково): `docs/hero-1440x720.png` (1440×720, PNG, ~350 KB; ліміт 2048 KB).
      Перегенерувати: `swift store/make_hero.swift`
- [ ] Скріншоти (`docs/screenshots/`, кожен до 150 KB): у симуляторі **File → Save Screen Capture** — головний екран, запис, відповідь
- [ ] Тексти нижче скопійовано в поля форми
- [ ] Sideload-версію (`AskAI-watch.prg`) видалено з `GARMIN/Apps/` на годиннику

## Кроки

1. https://apps-developer.garmin.com → увійти акаунтом Garmin, до якого прив'язаний годинник.
2. **Upload an App** → вибрати `bin/AskAI.iq`.
3. Позначити **Beta App** (видно лише вам, без рев'ю).
4. Заповнити поля (тексти нижче), додати іконку/скріншоти → зберегти.
5. Beta-застосунки **не показуються в мобільному Connect IQ**. Відкрийте сторінку застосунку з дашборду
   у браузері (веб-версія Store, увійти тим самим акаунтом) → **Install / Встановити** → синхронізувати годинник.
6. Garmin Connect → годинник → **Дії та застосунки → Ask AI → Налаштування** →
   вставити ключ OpenAI → зберегти → синхронізувати.

## Оновлення

1. Підняти `APP_VERSION` у `source/AskView.mc`.
2. `./package.sh`
3. Дашборд → Ask AI → **Upload new version** → той самий Beta-застосунок.

Підписувати завжди тим самим ключем `~/garmin-keys/developer_key.der` — інакше оновлення не прийметься.

---

## Тексти для форми

**Назва:** Ask AI

**Версія:** 0.4.1

**Категорія:** Tools / Інструменти

**Короткий опис (UA):**
Голосові запитання до ChatGPT прямо з годинника.

**Короткий опис (EN):**
Ask ChatGPT by voice, right from your watch.

**Повний опис (UA):**
Натисніть START і поставте запитання голосом (до 15 секунд) — годинник покаже відповідь ChatGPT.

• Розпізнавання мови й відповіді — через OpenAI API (потрібен власний ключ API).
• Три режими довжини відповіді: коротка, змістовна, розширена — перемикаються кнопками UP/DOWN.
• Мінімалістичний інтерфейс для екранів MIP, прокрутка відповіді кнопками або свайпом.
• Ключ OpenAI вводиться в налаштуваннях застосунку в Garmin Connect.

Потрібно: телефон із Garmin Connect поруч (інтернет через Bluetooth) і ключ OpenAI API з поповненим балансом.

**Повний опис (EN):**
Press START and ask a question by voice (up to 15 seconds) — the watch shows ChatGPT's answer.

• Speech recognition and answers via the OpenAI API (bring your own API key).
• Three answer lengths: short, detailed, extended — switch with UP/DOWN.
• Minimal UI for MIP screens; scroll answers with buttons or swipes.
• Enter your OpenAI key in the app settings in Garmin Connect.

Requires: a phone with Garmin Connect nearby (internet over Bluetooth) and an OpenAI API key with credit.

**Що нового (0.4.1):**
Approximate location now uses the watch's last known GPS position, so "here" questions (local weather, nearby places) work reliably. Requires the Location permission. Fixed a possible "Error 400" when location was sent.

**Що нового (0.4):**
Live web search for current info (weather, news, prices, scores); current date, time and approximate location added to questions; new settings to turn web search and location off.

**Що нового (0.3):**
Відповідь мовою запитання; підтримка англійської, німецької та іспанської (інтерфейс і розпізнавання мови).

**Що нового (0.2):**
Режими довжини відповіді, менший шрифт відповіді, версія на головному екрані.

**Дозволи (пояснення, якщо форма питає):**
- Microphone (AudioInput) — запис голосового запитання, лише поки застосунок відкритий.
- Communications — надсилання запису на OpenAI для розпізнавання та отримання відповіді.
- Positioning — остання відома позиція годинника (без увімкнення GPS), округлена до ~1 км, для запитань про погоду й місця «тут». Вимикається в налаштуваннях («Send approximate location»).

**Приватність (коротко):**
Застосунок не має власного сервера. Запис голосу надсилається напряму в OpenAI API
(через телефон) з вашим ключем і використовується лише для відповіді на запитання.
Ключ зберігається в налаштуваннях застосунку на годиннику.
