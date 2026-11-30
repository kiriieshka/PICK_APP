# PICK Basketball Training — v2 / Stage 1

Flutter iOS + Android, расширение предыдущего проекта по большому ТЗ. Самостоятельный бренд PICK, внешний вид по предоставленным светлому/тёмному макетам. **Development build: локальный функциональный frontend; не production и не готовый APK/IPA.**

## Запуск
Требуется Flutter stable >=3.27, Dart >=3.6, Python 3, Android Studio/SDK (Android) или Xcode/CocoaPods (iOS на macOS). Скачайте SDK с https://docs.flutter.dev/get-started/install и проверьте `flutter doctor -v`.

macOS/Linux:
```bash
bash setup.sh
flutter run
```
Windows (Android):
```powershell
powershell -ExecutionPolicy Bypass -File .\setup.ps1
flutter run
```
Скрипт создаёт `android/`, `ios/` из стандартного Flutter template с `com.picktraining.pick_app`, прописывает разрешения камеры, iOS deployment target и Android API 24, затем выполняет pub get / analyze / test. Если старые native directories уже есть, не удаляет их, но обновляет разрешения и минимумы. Проверьте фактические package constraints после pub get; некоторые плагины могут потребовать более новые SDK/OS. Не меняйте bundle ID существующего приложения для миграции локальных данных. 

```bash
flutter analyze
flutter test
flutter build apk --debug
flutter build ios --simulator --debug # macOS
```
Для release подписи и store configuration обязательны. Приложение не подключено к серверу. Flutter SDK отсутствовал в среде создания, поэтому команды сборки/тестов не запускались; сначала проверьте CI и реальные устройства. Не использовать для чувствительных реальных данных.

## Быстрая проверка после сборки
1. Create local player → name, optional age/height, goals → Start training. For demo discovery choose adult age only if testing with fictional data.
2. Explore Activities → Shooting → Daily shooting → Start workout → confirm safe setup/light → Start manual session. Enable camera optionally, allow OS prompt, try flip and background/foreground. No automatic detection.
3. Mark optional location on court; record made/missed, pause/resume, undo, finish. Save should show real summary. Exit and reopen to check history.
4. Profile → Analytics → date/skill/session filters; tap located shot. Workout history → change outcome; inspect changed totals.
5. Rewards → earn coins, redeem collectible, test duplicate unlock. Family → create another local profile and ensure previous history is not visible in its stats.
6. Community, Competitions, Teams are same-device sandbox workflows. No real network or remote opponents. Premium and cloud auth explicitly unavailable.
7. Airplane mode, force close during workout, resume draft from Home. Sync page lists pending local operations without claiming server sync.

## Docs
- `docs/ARCHITECTURE.md`: audit, chosen stack, architecture, phases, gates.
- `docs/DATA_MODEL.md`: target Postgres entities, relations, indexes, access and deletion design.
- `docs/API.md`: future API contract, idempotency and privacy.
- `docs/STATUS.md`: 28-section coverage, all 22 acceptance scenarios, verification limits.

## Notes
No random AI. Results use actual manual inputs; no fabricated sensor measurements. Local training ratings are heuristic, unverified. Existing reward assets and v1 migration retained. Local auth is not security: no passwords collected, no tokens, no secure separation for same-device profiles. Backup recovery is best-effort; secure erasure and encrypted persistence not implemented. No actual backend, billing, admin or models yet. The next major phase starts only after Flutter analyze/tests and device validation pass.
