# EcoVision 🌿

Android-приложение для распознавания растений по фотографии с помощью ИИ (Pl@ntNet).

- **mobile/** — приложение на Flutter (Material 3, дизайн Liquid Glass, SQLite).
- **backend/** — сервер на FastAPI, который обращается к Pl@ntNet API.
- **render.yaml** — готовая конфигурация для бесплатного хостинга Render.

```
Телефон (Flutter) ──фото──▶ Backend (FastAPI) ──▶ Pl@ntNet API
        ◀──── единый JSON ───┘
```

Ключ Pl@ntNet хранится **только на сервере**. В APK его нет.

---

## 1. Ключ Pl@ntNet API

1. Зарегистрируйтесь на https://my.plantnet.org/.
2. Откройте *Settings → API key* и скопируйте ключ.
3. На бесплатном тарифе доступно около 500 распознаваний в сутки.

## 2. Локальный запуск Backend (резервный режим)

Нужен Python 3.10+.

```bash
cd backend
python -m venv .venv
# Windows: .venv\Scripts\activate    macOS/Linux: source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env        # Windows: copy .env.example .env
# откройте .env и вставьте ключ в PLANTNET_API_KEY=
uvicorn main:app --host 0.0.0.0 --port 8000
```

Проверка: откройте http://localhost:8000/health. Интерактивная документация API доступна на http://localhost:8000/docs.

**Подключение телефона:**
1. Подключите телефон и ноутбук к одной Wi-Fi сети или раздайте точку доступа с одного из устройств.
2. Узнайте IP ноутбука: Windows — `ipconfig` (IPv4-адрес), macOS — `ipconfig getifaddr en0`, Linux — `hostname -I`.
3. В приложении откройте *Настройки → Подключение → Локальный сервер* и введите, например, `192.168.1.105:8000`.
4. Нажмите «Проверить», затем «Сохранить».

> На Windows при первом запуске разрешите Python доступ к частной сети в брандмауэре, иначе телефон не увидит сервер.

## 3. Публикация Backend на Render (основной режим)

1. Загрузите проект в репозиторий на GitHub (файл `.env` туда не попадёт).
2. На https://render.com нажмите **New → Blueprint** и выберите репозиторий. Render прочитает `render.yaml`.
   Вручную: **New → Web Service**, Root Directory `backend`,
   Build Command `pip install -r requirements.txt`,
   Start Command `uvicorn main:app --host 0.0.0.0 --port $PORT`, тариф Free.
3. В разделе **Environment** добавьте `PLANTNET_API_KEY` со своим ключом.
4. После деплоя откройте `https://<ваш-сервис>.onrender.com/health`. Должно вернуться `"status": "ok"`.
5. Укажите этот адрес в приложении: *Настройки → Подключение → Облачный сервер*.

**Бесплатный тариф Render:** сервис засыпает через ~15 минут простоя. Первый запрос после этого может идти 30–60 секунд. Приложение это учитывает: показывает статус «Сервер просыпается…» и ждёт до 90 секунд, прежде чем сообщить об ошибке.

## 4. Сборка APK

### Вариант А — на GitHub, без установки Flutter
1. Загрузите проект на GitHub.
2. Откройте **Actions → Build APK → Run workflow**. Можно сразу указать адрес облачного сервера.
3. Через 5–10 минут скачайте `EcoVision-apk` в разделе **Artifacts**.

### Вариант Б — на своём компьютере
Нужны Flutter 3.24+ и Android SDK (проще всего через Android Studio).

```bash
cd mobile
flutter create --org com.ecovision --project-name ecovision --platforms android .
flutter pub get
flutter build apk --release
# с адресом облака по умолчанию:
# flutter build apk --release --dart-define=CLOUD_BACKEND_URL=https://ecovision.onrender.com
```

APK появится в `mobile/build/app/outputs/flutter-apk/app-release.apk`.

> `flutter create .` только **дополняет** проект недостающими Android-файлами (Gradle, иконки). Готовые `lib/`, `pubspec.yaml` и `AndroidManifest.xml` он не перезаписывает.

### Адрес облачного сервера без пересборки
Адрес меняется в любой момент в *Настройках*. Значение по умолчанию задаётся одним из способов: в `mobile/assets/config/app_config.json` (`cloud_backend_url`) или флагом `--dart-define=CLOUD_BACKEND_URL=...` при сборке.

## 5. API

### `GET /health`
```json
{ "status": "ok", "version": "1.0.0", "plantnet_configured": true, "server_time": "2026-12-17T14:00:00+00:00" }
```

### `POST /api/v1/identify`
`multipart/form-data`:

| Поле | Обязательно | Описание |
|---|---|---|
| `image` | да | Фото JPEG, PNG или WebP, до 8 МБ |
| `organ` | нет | `auto` (по умолчанию), `leaf`, `flower`, `fruit`, `bark`, `habit`, `other` |
| `project` | нет | Набор данных Pl@ntNet, по умолчанию `all` |

```bash
curl -F "image=@plant.jpg" http://localhost:8000/api/v1/identify
```

Ответ (сокращённо):
```json
{
  "success": true,
  "best_match": {
    "scientific_name": "Taraxacum officinale",
    "scientific_name_full": "Taraxacum officinale F.H.Wigg.",
    "russian_name": "Одуванчик лекарственный",
    "display_name": "Одуванчик лекарственный",
    "family": "Asteraceae", "genus": "Taraxacum",
    "score": 0.81, "iucn_category": "LC",
    "images": [{ "url": "...", "thumbnail_url": "...", "organ": "leaf", "author": "..." }]
  },
  "alternatives": [ { "scientific_name": "Taraxacum erythrospermum", "score": 0.12, "...": "..." } ],
  "description": { "text": "Одуванчик лекарственный — ...", "source": "Википедия", "url": "..." },
  "details": [ { "key": "family", "title": "Семейство", "value": "Asteraceae", "source": "Pl@ntNet" } ],
  "warnings": [],
  "links": [ { "title": "Википедия", "url": "..." }, { "title": "GBIF", "url": "..." } ],
  "project": "all",
  "remaining_requests": 498,
  "disclaimer": "Распознавание выполняется нейросетью Pl@ntNet и может быть неточным. ..."
}
```

Ошибки всегда приходят в одном формате:
```json
{ "success": false, "error": { "code": "not_recognized", "message": "Не удалось распознать растение..." } }
```

| HTTP | code | Когда |
|---|---|---|
| 404 | `not_recognized` | Pl@ntNet не нашёл растение на фото |
| 413 | `image_too_large` | Файл больше лимита |
| 415 | `unsupported_format` | Не JPEG/PNG/WebP |
| 422 | `image_required`, `invalid_organ`, `invalid_project` | Некорректный запрос |
| 429 | `rate_limited`, `plantnet_quota` | Слишком много запросов или исчерпана квота |
| 502 | `plantnet_unavailable`, `plantnet_error`, `plantnet_auth` | Проблема на стороне Pl@ntNet или с ключом |
| 503 | `server_not_configured` | Не задан `PLANTNET_API_KEY` |
| 504 | `plantnet_timeout` | Pl@ntNet не ответил вовремя |

### `GET /api/v1/projects`
Список наборов данных Pl@ntNet (флора регионов, тематические проекты).

## 6. Переменные окружения

| Переменная | По умолчанию | Описание |
|---|---|---|
| `PLANTNET_API_KEY` | — | **Обязательно.** Ключ Pl@ntNet |
| `PLANTNET_PROJECT` | `all` | Набор данных |
| `PLANTNET_LANG` | `ru` | Язык названий |
| `PLANTNET_NB_RESULTS` | `5` | Сколько вариантов возвращать (1–10) |
| `PLANTNET_TIMEOUT` | `40` | Тайм-аут запроса к Pl@ntNet, сек |
| `MAX_IMAGE_MB` | `8` | Максимальный размер фото |
| `ENABLE_WIKIPEDIA` | `true` | Загружать описание из Википедии |
| `RATE_LIMIT_PER_MINUTE` | `20` | Лимит запросов с одного IP |
| `PORT` | — | Задаёт Render автоматически |

## 7. Данные и безопасность

- Ключ API живёт только в переменной окружения сервера. Он не попадает в ответы и логи.
- Фото проверяется по сигнатуре файла и размеру, обрабатывается в памяти и не сохраняется на сервере.
- Перед отправкой приложение сжимает фото до ~1600 px.
- Коллекция хранится в SQLite на телефоне. Фото растений лежат в личной папке приложения и работают офлайн.
- Характеристики показываются только из источников (Pl@ntNet, МСОП, Википедия). Ничего не придумывается.

## 8. Структура

```
mobile/lib/
  main.dart            точка входа
  app/                 MaterialApp
  core/                конфигурация, форматирование, факты
  models/              модели ответа и коллекции
  services/            API, подключение (Cloud/Local), обработка фото
  database/            SQLite
  navigation/          нижняя панель, переходы
  screens/             главная, камера, предпросмотр, распознавание, карточка, коллекция, настройки
  widgets/             стеклянные компоненты, анимации
  theme/               палитра и тема
backend/
  main.py  config.py  requirements.txt  .env.example
  routers/  services/  models/
```
