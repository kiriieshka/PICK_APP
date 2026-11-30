# Целевая модель PostgreSQL (проект, не развёрнутая БД)
Все id UUID, timestamps UTC timestamptz, FK с индексами. `profiles.id` — ID спортсмена, `users.id` — ID аккаунта, не смешивать. Таблицы ниже — будущий backend, не миграция, поскольку gate frontend ещё не пройден.

| Сущность | Поля и связи / ограничения |
|---|---|
| users | id, email normalized UNIQUE, password_hash nullable, verified_at, status, created_at, deleted_at |
| auth_identities | user_id FK, provider, subject UNIQUE(provider,subject) |
| sessions | user_id FK, refresh_hash UNIQUE, family_id, expires_at, revoked_at, device, rotated_from FK |
| profiles | owner_user_id FK, nickname UNIQUE normalized, display_name, birth_date restricted, height_cm, position, level, goals, avatar_media_id FK, revision |
| privacy_settings | profile_id PK/FK, profile_visibility, workout_visibility, video_visibility, discovery, coach_consent, guardian_consent, version |
| activities | id, slug UNIQUE, category, skill, difficulty, duration_seconds CHECK >0, equipment, instructions, targets JSONB validated, access_tier, version, preview_media_id |
| custom_workouts | profile_id FK, title, revision, ordered steps in custom_workout_steps (program_id, activity_id or custom drill, position UNIQUE per program, duration, target) |
| workouts | id client UUID, profile_id FK, activity_id FK nullable, started_at, ended_at, duration_seconds >=0, source, visibility, revision, deleted_at, UNIQUE(profile_id,id) |
| workout_results | workout_id PK/FK, attempts, made CHECK 0<=made<=attempts, repetitions >=0, best_streak <=made, verified_state, result_revision |
| shot_attempts | id UUID, workout_id FK, ordinal UNIQUE per workout, timestamp, outcome, shot_type, x,y nullable paired normalized 0..1, source, confidence nullable 0..1, corrected_at |
| shot_analytics | shot_id PK/FK, release_time_ms, angle_deg, vertical_cm, speed_mps, leg_angle_deg, model_version, calibration_id, confidence, nullable metrics |
| dribble_metrics | workout_id FK, repetitions, frequency_hz, speed_mps nullable, hand, model_version, confidence |
| agility_metrics | workout_id FK, test_type, elapsed_ms, distance_m, speed_mps, vertical_cm nullable, source, calibration_id |
| skill_ratings | profile_id FK, skill, calculated_at, score CHECK 0..99, sample_size, algorithm_version, UNIQUE(profile_id,skill,calculated_at) |
| personal_records | profile_id FK, metric, activity_id nullable, workout_id FK, value, achieved_at, scope key UNIQUE |
| follows | follower_id FK, target_id FK, status, UNIQUE pair, CHECK distinct |
| blocks | blocker_id FK, blocked_id FK, UNIQUE pair |
| posts | author_profile_id FK, workout_id nullable, text, visibility, moderation_state, created_at |
| teams | owner_profile_id FK, name, description, logo_media_id |
| team_members | team_id FK, profile_id FK, role enum, coach_access boolean, UNIQUE pair |
| team_invites | team_id FK, inviter_id, invitee_id, status, expiry, token_hash UNIQUE |
| challenges | organizer_profile_id nullable, team_id nullable, activity_id, metric, rules, starts_at, ends_at, reward, verification_required |
| challenge_entries | challenge_id FK, profile_id FK, workout_id FK nullable, verified_score nullable, state, UNIQUE(challenge_id,profile_id) |
| battles | challenger_id, opponent_id, activity_id, state, expires_at, accepted_at, challenger_workout_id, opponent_workout_id, winner_id nullable |
| achievements | id, code UNIQUE, title, description, rule_version, rule JSONB, image_media_id |
| user_achievements | profile_id FK, achievement_id FK, earned_at, UNIQUE pair |
| coin_ledger | profile_id FK, amount signed, reason, event_id, UNIQUE(profile_id,reason,event_id); balance derived |
| collections | id, collection_type, item_number UNIQUE per type, price |
| user_collections | profile_id, item_id, acquired_at, UNIQUE pair |
| notifications | profile_id FK, category, payload JSONB, read_at, created_at, dedup_key |
| subscriptions | user_id FK, provider, external_transaction_id UNIQUE per provider, product_id, state, valid_until, verified_at |
| families | owner_user_id FK, entitlement_id FK nullable |
| family_members | family_id FK, profile_id FK, role, consent_state, UNIQUE profile_id |
| media | owner_profile_id FK, object_key UNIQUE, content_type, size, checksum, visibility, state, deleted_at |
| scout_assessments | profile_id FK, measurement, value, unit, source, measured_at, consent_version, share_grant_id nullable |
| reports | reporter_id, target type/id, reason, status, assigned_admin_id |
| audit_logs | actor_user_id nullable, action, target type/id, result, request_id, timestamp; no secrets/PII payloads |
| sync_operations | profile_id FK, client_operation_id, payload_hash, response_status, revision, UNIQUE pair |

Index workouts(profile_id, started_at DESC), shot_attempts(workout_id,ordinal), follows(target_id,status), team_members(profile_id), challenges(starts_at,ends_at), challenge_entries(challenge_id,verified_score DESC), notifications(profile_id,read_at,created_at DESC), sessions(user_id,revoked_at), posts(author_profile_id,created_at DESC), audit_logs(created_at). Case-insensitive nickname/email unique. Partial unique indexes for pending invites and active entities where necessary. CHECK valid ranges, end >= start, visibility enum. Delete cascades owned workout details; subscription/audit retention minimization and anonymization according to reviewed policy; object deletion asynchronous and retriable; prevent orphaned teams/families via explicit ownership transfer. Server checks cross-profile references, roles and consent within transaction, not only FK.

## Локальная модель этапа 1
`PlayerProfile`, `Drill`, `WorkoutResult`, `ShotAttempt`, `ProfileData` represented by typed workout/domain classes and per-profile JSON sections. Version 2 snapshot contains active profile, profile records, preferences, drafts, outbox (pending IDs), social sandbox data. Old v1 aggregate attempts are imported as individual outcomes with unknown coordinates; ordering is unknown and imported best streak not inferred. No server claims.
