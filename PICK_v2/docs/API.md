# План REST API /v1 (этап 2, не действующий сервер)
Bearer short-lived access token; refresh rotation; error envelope `{code,message,request_id,details}`; UTC ISO timestamps; cursor pagination; write endpoints accept `Idempotency-Key`; `If-Match` for revisions. Authenticated principal determines account/profile access. Do not trust result owner from body.

| Module | Endpoints |
|---|---|
| Auth | POST /auth/register, /verify-email, /login, /refresh, /logout, /password/reset/request, /password/reset/confirm, /oauth/apple, /oauth/google; GET /auth/sessions; DELETE /auth/sessions/{id}; PATCH /auth/email, /auth/password |
| Profiles | GET/PATCH /profiles/me; GET /profiles/{id}; GET /profiles?query=; PATCH /profiles/me/privacy; POST /profiles/me/export; DELETE /account |
| Catalog | GET /activities?category=&difficulty=&duration=&skill=&tier=&q=&sort=; GET /activities/{id}; CRUD /programs; PUT/DELETE /favorites/{id} |
| Training | POST /workouts; GET /workouts; GET/PATCH/DELETE /workouts/{id}; PUT /workouts/{id}/shots/{shot_id}; GET /analytics?from=&to=; GET /ratings; GET /records; GET /shot-chart |
| Social | POST/DELETE /follows/{profile_id}; GET /follow-requests; POST /follow-requests/{id}/accept or /reject; POST/DELETE /blocks/{id}; GET /feed; POST/DELETE /posts; POST /reports |
| Teams | CRUD /teams; POST /teams/{id}/invites; POST /team-invites/{id}/accept; PATCH/DELETE /teams/{id}/members/{profile}; GET /teams/{id}/analytics |
| Competitions | GET /challenges; POST /challenges/{id}/entries; POST /battles; POST /battles/{id}/accept; POST /battles/{id}/submit; GET /leaderboards?scope=&period=&metric= |
| Rewards | GET /achievements; GET /wallet; POST /collections/{id}/redeem |
| Family | CRUD /families; POST /families/{id}/members; POST /families/{id}/transfer |
| Scout | CRUD /scout/assessments; POST/DELETE /scout/share-grants |
| Billing | GET /entitlements; POST /billing/apple/verify; POST /billing/google/verify; POST /billing/webhooks/apple or /google |
| Notifications | GET /notifications; PATCH /notifications/{id}; PUT /notification-preferences; POST /devices |
| Media | POST /media/upload-intents; POST /media/{id}/complete; GET /media/{id}/download-url; DELETE /media/{id} |
| Sync | POST /sync/batch (operation UUID, entity, revision, action, payload); GET /sync/changes?cursor= |
| Admin | GET /admin/audit, /admin/reports, /admin/users, /admin/metrics; PATCH /admin/users/{id}; CRUD /admin/activities, /admin/challenges; POST /admin/notifications |

Workout submit: `{id, activity_id, started_at, duration_seconds, source, shots:[{id, outcome, type, x, y, source}], repetitions, revision}`. Server recomputes attempts/made and validates bounds, deduplicates by UUID/payload hash. Same key and different body => 409. Manual source cannot count as verified. Sync response per operation: applied, duplicate, conflict, rejected; client acknowledges only applied/duplicate. WS `/v1/events` authenticated, reconnect cursor; no sensitive raw data in broadcast.
