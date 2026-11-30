# Матрица реализации — этап 1 / PICK v2

«Код» = исходники реализованы, **не означает, что они скомпилированы или проверены на устройстве**. «Локально» = не серверный сценарий. «План» = спецификация, не реализация. 

| ТЗ | Статус | Что есть / что отсутствует |
|---|---|---|
| 1–4 Product, stack, navigation | Код | Material 3, 2 темы, 5 tabs, GoRouter, локальный repository, базовые route paths; OS universal/app link association и восстановление вложенного стека не настроены. |
| 5 Home | Код | персонализация, hero, задания, черновик, рекомендации по частоте тренировок, график, новости приложения, переходы. Нет внешних спортивных событий. |
| 6 Catalog | Код | 36 встроенных упражнений, описание, инвентарь, цели, иконки, поиск, категория/сложность/длительность/навык/доступ/локальная популярность, избранное, создание упражнений, составление и редактирование программ. Нет видеопревью, редактирования уже сохранённого отдельного упражнения или устойчивого прогресса всей программы. |
| 7 Active workout | Код | camera preview, выбор камеры, ручная проверка установки/света, секундомер, manual outcomes/reps, undo, optional manual coordinates, pause/finish, draft, TTS for outcomes/goal/streak, share text. Нет записи видео, автоматической калибровки/проверки света, озвучивания точности, полного измерения серии в live UI. |
| 8 AI | Интерфейс + план | ManualVisionEngine reports unavailable, no random outputs. Нет object detection/pose/shot or ball tracking и моделей, нет измерений углов, прыжка, скорости мяча или руки. |
| 9 Analytics | Код | реальные локальные aggregates, shot map, filters, details, corrections, history, skill index 0–99, history of index recalculated from existing sessions, records. Legacy aggregate shots unlocated, streak unknown. Нет validated skill/scout benchmark, spatial heatmap, video, per-skill speed measurement or all personal record types. |
| 10 Social | Локально | fictional demo player discovery/follow/block, private notes and local posts, minor/unknown-age discovery restricted. Нет реальных профилей, сети, follow requests, followers count, moderation, links. |
| 11 Competitions | Локально | practice challenges, join, same-device battle acceptance + two manually entered scores, winner, personal records ranking/periods. Нет remote invitations, team/global leaderboards, verification, prize settlement. |
| 12 Rewards | Код | local coin ledger balance, one daily bonus, previous art and collections, basic derived achievements. No signed/verified ledger or full trophy catalog. |
| 13 Teams | Локально | team creation, description, aliases roster, local role selection, own stats. Нет реальных invite/accept, coach authorization, other athletes' data. |
| 14 Family | Локально | multiple isolated profiles, switch/create/delete, persistence. No verified guardian relationship, shared subscription, transfer. |
| 15 Scout | Локально | named self-reported measurements with units, edit/delete; external sharing off. No verified tests/scouting or external consent grant flow. |
| 16 Auth | Частично | local profile creation/edit/select/sign out, onboarding. No real email/password auth, verification, OAuth, recovery, token rotation, secure sessions. No fake token/password handling. |
| 17 Premium | UI / план | clearly labeled free and planned features; paid drill disabled, prices not fabricated. Billing/restore disabled until store configuration and backend. |
| 18 Notifications | Локально | workout/reward inbox, read, category preference storage. No remote push, scheduled reminders, backend preference enforcement. |
| 19 Settings | Код / частично | account info, local profile, privacy, camera permission guidance, audio, theme, notifications, teams/family, subscription info, export, local sign out/delete. No production account/permission management. |
| 20 Security | План / базовые local controls | profile isolation, private default, minor discovery restrictions, no server, no upload. Unencrypted local snapshot; no actual security boundary between family members; no consent/age verification, no HTTPS server or auth. No production safety claim. |
| 21 Offline | Код | app support JSON snapshots, backup, serialized writes, draft checkpoints, local UUIDs, idempotent finish, pending op IDs, migration from v1. No remote sync, payload/tombstone conflict handling, media upload. |
| 22 Admin | План | target API and RBAC design; no web admin deployed. |
| 23 DB | План | target entity/relationships/indexes in DATA_MODEL.md. No DB migrations until backend stage. |
| 24 NFR | Частично | lifecycle camera release, bounded preview resolution, persisted draft, error handling. No measured FPS, startup, memory, thermal/battery, crash reporting, production monitoring. |
| 25–28 Test/release | Частично | unit/widget sources and CI; no execution on Flutter SDK in current environment, no APK/IPA. |

## Acceptance scenarios (22 from spec)
| # | Scenario | Status / verification required |
|---|---|---|
| 1 | Register & first workout | Local onboarding + manual workout; real auth pending |
| 2 | Search & launch | Code, widget/manual verification needed |
| 3 | Camera | Code, permission/lifecycle smoke tests needed on both OS |
| 4 | Automatic shot counting | Not implemented; model and validation required |
| 5 | Finish & save | Code, unit test idempotency/coins provided; execute tests |
| 6 | Analytics | Code, unit test aggregates provided |
| 7 | Shot chart | Code, manual tap and filter tests needed |
| 8 | Progress comparison | Local chart/history; visual tests needed |
| 9 | Follow athlete | Demo only |
| 10 | Publish result | Local only |
| 11 | Create Battle | Same-device practice only |
| 12 | Participate Challenge | Local practice only |
| 13 | Create team | Local roster only |
| 14 | Invite players | No remote invitations |
| 15 | Coach stats | No coach authorization or access to others |
| 16 | Family profiles | Local profile isolation test provided |
| 17 | Purchase Premium | Not implemented |
| 18 | Restore purchase | Not implemented |
| 19 | Offline | Local code, airplane mode / kill-restart tests needed |
| 20 | Sync | Pending operation IDs only; no server |
| 21 | Recover password | Not implemented |
| 22 | Delete account | Local deletion only; server account deletion pending |

## Actual verification performed
- Prior ZIP source inspected; original unchanged.
- Delimiter and relative imports check (`python tools/check_source.py`) — passed; does not validate Dart semantics or type checking.
- Python native setup script syntax and shell syntax checked; native generation not run.
- Flutter SDK/Dart not installed in current environment; dependency download unavailable. `flutter pub get`, analyze, tests, physical camera and builds not executed. CI workflow supplied, not run. Build readiness is unverified.
- Known risks: package/SDK/platform compatibility must be resolved by Flutter; layout overflow on small screens/large font and iPad share popover need device checks. Camera lifecycle and asynchronous initialization require real-device tests. Local JSON and backup may retain old records until overwritten; legacy shared preferences remain after migration; profile deletion isn't certified secure erasure. Do not deploy or enter sensitive data. No production backend or AI.
