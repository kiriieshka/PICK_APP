# PICK — технический план и архитектура

## 1. Аудит исходной версии
В архиве v1: Flutter Material 3, SharedPreferences, 10 упражнений, ручной счёт, таймер, монеты, коллекции, история, дневник, две темы. 1 основной Dart-файл, 2 теста, скрипты генерации платформ. Нет backend, настоящей авторизации, камеры, проверяемых рейтингов, синхронизации. В v2 сохраняются графические активы, концепция и импорт локальных тренировок, монет, заметок, имени и темы. Старый архив остаётся неизменным.

## 2. Стек и границы этапа
- Flutter/Dart, Material 3, GoRouter (shell с IndexedStack), ChangeNotifier + ListenableBuilder: меньше зависимостей, repository port; Riverpod можно внедрить позже без изменения моделей. SDK >=3.27, Dart >=3.6; зависимости разрешаются Flutter pub. Целевые Android API 24+, iOS 13+ (минимумы уточнить после resolution). 
- Камера: официальный camera, lifecycle и ручной режим; flutter_tts для озвучивания; UUID для локальных идентификаторов; файлы приложения (атомарная замена snapshot, backup), SharedPreferences только для импорта v1. Не хранить пароль или токены в локальном демо.
- Backend (этап 2): FastAPI, SQLAlchemy 2, Alembic, PostgreSQL, Pydantic, Redis (rate limits, очередь и WebSocket fanout), S3-compatible private object storage. HTTPS reverse proxy, Argon2id, refresh rotation, Flutter Secure Storage для настоящих сессий. REST сначала; WS только для realtime событий.
- AI (этап 3): MediaPipe pose, OpenCV offline evaluation, TFLite/Core ML адаптеры; модель мяча/кольца требует датасета с разрешением, разметки и проверки на разных устройствах. Никаких случайных результатов. Сырые кадры остаются на устройстве по умолчанию.
- Push: FCM/APNs; покупки: store billing и серверная верификация signed transactions/Play purchase tokens; админка: отдельный web UI с RBAC и MFA; мониторинг: OpenTelemetry + crash reporting с редактированием PII. Не подключены в этапе 1.

## 3. Структура
```
lib/main.dart              bootstrap, router, themes
lib/domain/                модели, каталог, аналитика
lib/data/                  repository port, локальное хранилище, миграция
lib/services/              vision port, camera/audio integration
lib/ui/                    компоненты, dashboard, каталог, тренировка,
                           профиль/аналитика, community/competitions/settings
assets/rewards/            изображения из v1
 test/                     unit/widget tests
 docs/                     план, ERD, API, статус, acceptance
 tools/                    native permission configuration
 .github/workflows/        CI analyze/test, Android build
```
UI -> AppStore (state/controller) -> Repository -> local files; backend adapter в будущем реализует тот же контракт. AI events -> Workout controller -> results -> repository; UI не вычисляет фиктивную статистику. Route branches сохраняют state при переключении. Тема и выбранная вкладка сохраняются. Локальные профили изолированы по ID. Данные demo не являются серверными аккаунтами.

## 4. Дизайн
Референсы пользователя: белый #FAFAFA / почти чёрный #101010; панели #EDEDED/#292929, оранжевый #FF6900 / #FF4400, градиент hero, круглые иконки, pill navbar, заголовки 29/23, отступы 22/12, радиус 17. Пять вкладок по ТЗ: Home, Workouts, Competitions, Community, Profile; Rewards доступен из Home/Profile. Английские UI-тексты как в макете; документация на русском. Не копируем HomeCourt.

## 5. Порядок и критерии перехода
1. Frontend: каталоги, ручная тренировка, локальные данные, навигация, профиль, графики, локальные workflows community/team/battle/challenge, явно обозначенные ограничения auth/premium. Gate: flutter analyze, unit/widget, camera smoke test Android/iOS, проверка миграции и сохранения. **Gate не пройден в среде без Flutter SDK; этап 2 не начинается.**
2. Backend: миграции, tenancy, auth, privacy, idempotency, REST, media, offline queue. Gate: API contract/integration, abuse tests, auth refresh replay, concurrency, permissions, deletion.
3. Camera/AI: сбор согласованного датасета, измерение precision/recall по event matching, качество калибровки, device benchmarks, ручная коррекция. Метрики только с confidence/calibration и units. Gate: согласованный порог качества по разным условиям, thermal/battery tests. 
4. Social: серверные follows, moderation, teams, events, verified competition results, consent/minor safeguards. Gate: access matrix, abuse/report/block, race conditions.
5. Monetization: products from stores, restore, server validation, family eligibility, revocation/expiry webhooks. Gate: sandbox purchases and refunds on both stores.
6. QA/release: all 22 scenarios, accessibility, localization, performance 60 FPS target, privacy review, account deletion, store review, CI signed builds. No claim of compliance before review.

## 6. Data model design
See DATA_MODEL.md for all entities and relations. See API.md for planned endpoints, STATUS.md for actual implementation scope. Server owns entitlements, leaderboard and trusted results. Local manual results never enter a verified leaderboard. User ID never inferred from request body. Session UUID and shot UUID immutable; server accepts idempotent client IDs; changed results use revisions and conflict response. Server stores source (manual/model/reviewed) and model version, measurement confidence, optional calibration. 

## 7. Security and sync design
Private by default; owner/approved follower/team membership with explicit coach grant; minors private with restricted discovery; do not use the demo as a production minor-account system. HTTPS only, secrets in vault, signed URLs short TTL and authorized per request, no public buckets. Refresh token family rotation with hash and replay revocation. Deletion transaction with queued object deletion, audit minimization. Export via authorized short-lived download. Offline outbox per profile, monotonic revision, retry with jitter, tombstones, conflict UI, server dedup and atomic reward ledger. Local snapshot is not encrypted in v2; use OS sandbox only, avoid sensitive real data until secure storage and encrypted DB are added.

Sources checked: https://docs.flutter.dev/app-architecture/recommendations ; https://docs.flutter.dev/app-architecture/design-patterns/offline-first ; https://pub.dev/packages/camera ; https://pub.dev/packages/flutter_tts . SDK/package resolution and physical camera tests still required.
