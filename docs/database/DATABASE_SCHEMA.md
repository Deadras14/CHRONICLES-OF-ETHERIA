# CHRONICLES OF ETHERIA — Database Schema and Migration Plan

- **Status:** Design baseline; no migrations created yet
- **Database:** PostgreSQL 16+
- **Owner:** Go backend only (the world server never connects directly)
- **Migrations:** `golang-migrate`, SQL files under `database/migrations/`
- **Seeds:** versioned static game data under `database/seeds/`

## 1. Conventions

- `snake_case` tables and columns; plural table names.
- Primary keys are UUIDv7 (`uuid` type) for domain entities; `bigserial` for append-only logs/ledgers.
- Timestamps are `timestamptz`, default `now()`.
- All foreign keys have explicit `ON DELETE` behavior (`RESTRICT` by default; `CASCADE` only for owned child rows).
- Money/currency is `bigint` minor units (e.g. zeny as integer); never floating point.
- JSONB is used only for flexible, validated attributes (appearance, item stats, quest objectives); anything queried/filtered frequently gets a real column.
- Email uniqueness is case-insensitive (`citext` or a normalized lowercase column).
- Every state-changing transaction writes appropriate audit/ledger rows.
- No plaintext passwords, tokens, or secrets are stored.
- All SQL is parameterized.

## 2. Migration Rules

1. Migrations live in `database/migrations/` as `NNNN_description.up.sql` and `.down.sql`.
2. Migrations are applied by `backend/cmd/migrate` using `golang-migrate`; never manually in production.
3. Migrations are forward-only in production; `.down.sql` exists for local/test rollback.
4. Use expand/contract for breaking changes: add new columns/tables, backfill, dual-write/read, then remove in a later migration.
5. No destructive migration in the same release that adds a replacement.
6. Seeds are idempotent, versioned, and separate from schema migrations.
7. CI runs migrations up, down, and up again against an ephemeral PostgreSQL instance.
8. Migration files are reviewed for locks and long-running operations on large tables.

### Migration test flow

```
migrate up → verify schema → migrate down (all) → migrate up → run integration tests
```

## 3. Schema Overview

```
accounts ──< account_sessions
   │
   └──< characters ──< character_stats
            ├──< character_inventory (item_instances)
            ├──< character_equipment
            ├──< character_skills >── skill_templates
            ├──< character_quests >── quest_templates
            ├──< character_dungeon_lockouts >── dungeon_templates
            ├──< currency_ledger
            ├──< item_ledger
            ├──1 guild_members >── guilds
            ├──1 party_members >── parties
            └──< trades / trade_items / enhancement_logs
maps ──< monster_spawn_groups >── monster_templates
dungeon_templates >── maps
chat_messages / chat_reports / moderation_actions
audit_log (append-only)
```

## 4. Identity and Sessions

### `accounts`

| Column | Type | Notes |
|---|---|---|
| `id` | uuid PK | `acc_` |
| `email` | citext UNIQUE NOT NULL | normalized lowercase |
| `password_hash` | text NOT NULL | Argon2id encoded string |
| `display_name` | varchar(32) | optional |
| `status` | varchar(16) NOT NULL | `active`, `locked`, `banned`, `deleted` |
| `created_at` / `updated_at` | timestamptz | |
| `last_login_at` | timestamptz | nullable |

### `account_sessions`

| Column | Type | Notes |
|---|---|---|
| `id` | uuid PK | session family/ID |
| `account_id` | uuid FK → accounts | |
| `refresh_token_hash` | bytea UNIQUE NOT NULL | SHA-256 of opaque refresh token |
| `rotated_from` | uuid | previous session token ID |
| `created_at` / `last_used_at` / `expires_at` / `revoked_at` | timestamptz | |
| `client_info` | jsonb | client name/version, not sensitive |
| `ip_hash` | bytea | privacy-preserving audit |

### `game_tickets`

| Column | Type | Notes |
|---|---|---|
| `id` | uuid PK | |
| `account_id` | uuid FK | |
| `character_id` | uuid FK → characters | |
| `world_id` | text | |
| `ticket_hash` | bytea UNIQUE NOT NULL | SHA-256; raw ticket never stored |
| `protocol_version` | varchar(16) | |
| `expires_at` | timestamptz NOT NULL | ≤ 60 s TTL |
| `consumed_at` | timestamptz | null until single use |
| `created_at` | timestamptz | |

Index: `(expires_at)` for cleanup; `(character_id, created_at)` for rate/audit.

### Auth support tables (later)

- `password_reset_tokens` — hashed token, account, expiry, used_at.
- `email_verifications` — hashed token, account, expiry, verified_at.
- `login_attempts` — audit table for rate limiting/forensics (or use audit_log + counters).

## 5. Characters and Progression

### `classes` (static reference)

| Column | Type | Notes |
|---|---|---|
| `id` | text PK | `swordsman`, `mage`, `archer`, `acolyte`, `thief`, `merchant` |
| `name` | text | display name |
| `role` | text | `melee`, `magic_dps`, `ranged_dps`, `support`, `hybrid` |
| `description` | text | |
| `base_stats` | jsonb | might/agility/vitality/intellect/dexterity/fortune |
| `growth_stats` | jsonb | per-level gains |
| `allowed_bodies` | jsonb | KayKit model IDs allowed |
| `starting_items` | jsonb | item template IDs + quantities |
| `starting_map_id` | text FK → maps | |

### `characters`

| Column | Type | Notes |
|---|---|---|
| `id` | uuid PK | `chr_` |
| `account_id` | uuid FK → accounts NOT NULL | |
| `name` | citext UNIQUE NOT NULL | 3–16 chars, validated |
| `class_id` | text FK → classes | |
| `level` | int NOT NULL DEFAULT 1 | 1–99 |
| `job_level` | int NOT NULL DEFAULT 1 | 1–50 |
| `exp` | bigint NOT NULL DEFAULT 0 | base EXP |
| `job_exp` | bigint NOT NULL DEFAULT 0 | job EXP |
| `map_id` | text FK → maps | current map |
| `position_x` / `position_y` / `position_z` | real | last checkpoint |
| `yaw` | real | |
| `hp` / `mp` | int | checkpoint values |
| `appearance` | jsonb NOT NULL | validated `{body, outfit_tint}` |
| `version` | bigint NOT NULL DEFAULT 0 | optimistic concurrency |
| `created_at` / `updated_at` / `last_played_at` | timestamptz | |
| `deleted_at` | timestamptz | soft delete, nullable |

Indexes: `(account_id)`, unique lower(`name`), `(map_id)`.

### `character_stats`

| Column | Type | Notes |
|---|---|---|
| `character_id` | uuid PK FK → characters | |
| `might` / `agility` / `vitality` / `intellect` / `dexterity` / `fortune` | int | allocated base stats |
| `stat_points` | int | unspent |
| `updated_at` | timestamptz | |

Derived combat stats (max HP/MP, attack, defense, etc.) are computed by the server from base stats, level, equipment, and buffs; only inputs needed for persistence are stored.

### `skill_templates` / `character_skills`

- `skill_templates`: `id` text PK, `class_id`, `name`, `description`, `max_level`, `kind` (`active`/`passive`), `target_type`, `cooldown_ms`, `cast_time_ms`, `mp_cost`, `range_m`, `params` jsonb.
- `character_skills`: `(character_id, skill_id)` PK, `level`, `updated_at`.

## 6. Items, Inventory, Equipment, and Ledger

### `item_templates`

| Column | Type | Notes |
|---|---|---|
| `id` | text PK | stable game ID |
| `name` | text | |
| `kind` | text | `weapon`, `armor`, `accessory`, `consumable`, `material`, `quest`, `currency` |
| `category` | text | e.g. `sword_1h`, `staff`, `shield`, `potion` |
| `stackable` | bool | |
| `max_stack` | int | 1 for equipment |
| `bind_type` | text | `none`, `on_pickup`, `on_equip` |
| `base_stats` | jsonb | validated stat modifiers |
| `enhanceable` | bool | |
| `max_enhance` | int | e.g. 10 |
| `sell_price` | bigint | |
| `required_level` | int | |
| `icon_path` / `model_path` | text | asset references |
| `enabled` | bool | |

### `item_instances`

| Column | Type | Notes |
|---|---|---|
| `id` | uuid PK | `itm_` |
| `template_id` | text FK → item_templates | |
| `owner_character_id` | uuid FK → characters | null if escrowed/system |
| `quantity` | int NOT NULL DEFAULT 1 | for stackables |
| `enhance_level` | int NOT NULL DEFAULT 0 | |
| `durability` | int | nullable |
| `bound` | bool | |
| `custom_data` | jsonb | validated extra state |
| `created_at` / `updated_at` | timestamptz | |

Indexes: `(owner_character_id, template_id)`, `(template_id)`. Unique partial constraint to prevent duplicate equipment instances is enforced by `character_equipment`.

### `character_equipment`

| Column | Type | Notes |
|---|---|---|
| `character_id` | uuid PK part FK | |
| `slot` | text PK part | `weapon`, `offhand`, `head`, `body`, `accessory_1`, `accessory_2` |
| `item_instance_id` | uuid UNIQUE FK → item_instances | one instance equipped once |
| `equipped_at` | timestamptz | |

### `item_ledger` (append-only)

`id bigserial PK`, `item_instance_id`, `template_id`, `character_id`, `delta_quantity`, `reason`, `correlation_id`, `created_at`. Index `(character_id, created_at)`.

### `character_wallet` and `currency_ledger`

- `character_wallet`: `(character_id, currency)` PK, `balance bigint CHECK (balance >= 0)`, `version bigint`.
- `currency_ledger`: `id bigserial PK`, `character_id`, `currency`, `delta`, `balance_after`, `reason`, `correlation_id`, `created_at`.

Currency changes always update wallet and insert ledger row in the same transaction.

## 7. World Static Data

### `maps`

`id text PK`, `name`, `kind` (`shared`/`dungeon`/`instance`), `max_players`, `pvp` bool, `default_spawn` jsonb, `flags` jsonb. Map geometry lives in Godot resources; the database stores IDs and rules.

### `map_portals`

`id uuid PK`, `from_map_id`, `to_map_id`, `from_position` jsonb, `to_position` jsonb, `requirements` jsonb (level, quest, party), `enabled`.

### `monster_templates`

`id text PK`, `name`, `level`, `max_hp`, `attack`, `defense`, `exp_reward`, `job_exp_reward`, `aggro_range`, `move_speed`, `respawn_sec`, `loot_table` jsonb (weighted template IDs/quantities), `model_path`, `enabled`.

### `monster_spawn_groups`

`id uuid PK`, `map_id`, `monster_template_id`, `position` jsonb, `radius`, `max_alive`, `respawn_sec`, `enabled`.

NPC placements, portals, and static world objects can be stored in the same pattern when their phases arrive.

## 8. Social: Guilds, Parties, Friends

### `guilds`

`id uuid PK`, `name citext UNIQUE`, `tag varchar(6) UNIQUE`, `leader_character_id` FK, `description`, `level`, `exp`, `created_at`, `updated_at`, `disbanded_at`.

### `guild_members`

`guild_id` + `character_id` (PK), `role` (`member`, `officer`, `leader`), `joined_at`, `contribution`. A character may belong to at most one guild; enforce with a unique index on `character_id`.

### `guild_invites`

`id uuid PK`, `guild_id`, `character_id`, `invited_by_character_id`, `status` (`pending`, `accepted`, `declined`, `expired`, `revoked`), `expires_at`, `created_at`; unique pending invite per guild/character.

### `parties` / `party_members` / `party_invites`

- `parties`: `id`, `leader_character_id`, `created_at`, `updated_at`, `disbanded_at`.
- `party_members`: `(party_id, character_id)` PK, `joined_at`; unique `character_id` for one party at a time.
- `party_invites`: same pattern as guild invites.

### `friendships` / `blocks` (later)

Symmetric or directional relationships with unique constraints and block precedence.

## 9. Quests

### `quest_templates`

`id text PK`, `name`, `description`, `kind` (`kill`, `collect`, `talk`, `deliver`, `instance`), `min_level`, `class_restrictions` jsonb, `prerequisites` jsonb, `objectives` jsonb (validated schema), `rewards` jsonb (exp, job_exp, currency, item template IDs), `repeatable` bool, `enabled`.

### `character_quests`

`(character_id, quest_id)` PK, `status` (`available`, `active`, `completed`, `turned_in`, `failed`), `progress` jsonb, `accepted_at`, `completed_at`, `turned_in_at`. Progress is updated only by the world server through internal validated calls.

## 10. Dungeons and Bosses

### `dungeon_templates`

`id text PK`, `name`, `map_id` FK → maps, `min_level`, `max_party_size`, `entry_cost`, `lockout_sec`, `boss_monster_template_id`, `enabled`.

### `dungeon_runs`

`id uuid PK`, `dungeon_template_id`, `leader_character_id`, `party_id` nullable, `started_at`, `completed_at`, `success` bool, `participants` jsonb, `rng_seed` bigint. Used for audit and anti-abuse.

### `character_dungeon_lockouts`

`(character_id, dungeon_template_id)` PK, `available_at timestamptz`, `last_run_id`.

Boss state is ephemeral in the instance process; completion and lockouts are committed to the backend.

## 11. Chat and Moderation

- `chat_messages` (optional retention): `id bigserial`, `channel`, `map_id`, `guild_id`, `party_id`, `sender_character_id`, `recipient_character_id`, `text`, `created_at`; indexes on `(channel, created_at)` and `(recipient_character_id, created_at)`. Retention policy applies.
- `chat_reports`: `id`, `reporter_character_id`, `message_id` nullable, `reported_character_id`, `reason`, `status`, `created_at`, `resolved_at`.
- `moderation_actions`: `id`, `moderator_account_id`, `target_account_id`, `action` (`mute`, `kick`, `ban`), `reason`, `expires_at`, `created_at`.
- `character_mutes`: `character_id`, `muted_until`, `reason`.

## 12. Economy Integrity Tables

- `trades`: `id`, `initiator_character_id`, `target_character_id`, `status` (`pending`, `confirmed`, `completed`, `cancelled`, `failed`), `created_at`, `completed_at`, `correlation_id`.
- `trade_items`: `trade_id`, `side` (`initiator`/`target`), `item_instance_id`, `quantity`, `enhance_level_snapshot`; item instances are locked/escrowed during a trade.
- `enhancement_logs`: `id`, `character_id`, `item_instance_id`, `from_level`, `to_level`, `success`, `materials` jsonb, `currency_cost`, `created_at`, `correlation_id`.
- `audit_log`: `id bigserial`, `actor_type` (`account`/`service`/`admin`), `actor_id`, `action`, `target_type`, `target_id`, `metadata` jsonb, `ip_hash`, `created_at`.

## 13. Transaction Patterns

### Trade completion

1. Begin transaction.
2. Lock both characters' wallets and affected item instances (`SELECT ... FOR UPDATE`).
3. Verify ownership, trade state, confirmations, and non-duplication.
4. Transfer items/currency; update equipment if needed.
5. Insert ledger/audit rows and mark trade completed.
6. Commit; on any error roll back and release locks.

### Enhancement

1. Begin transaction.
2. Lock item instance, character wallet, and material stacks.
3. Verify item is enhanceable, level < max, materials/currency present.
4. The world server supplies the outcome and RNG proof; backend re-validates bounds and consumes inputs atomically.
5. Update enhance level/durability, ledger, and enhancement log.
6. Commit.

### EXP/progress commit

- World server sends idempotent `progress` call with deltas and correlation ID.
- Backend locks character row, applies deltas, recomputes level-ups only within allowed rules, updates `version`, inserts audit, commits.
- Replayed idempotency key returns the original result.

### Checkpoint save

- World server sends `expected_version` and checkpoint fields.
- Backend updates only if version matches; otherwise `409 VERSION_CONFLICT`.
- Backend never accepts level/EXP/inventory/currency fields in a checkpoint save.

## 14. Indexes and Constraints Summary

- Unique: `accounts.email`, `characters.name`, `guilds.name`, `guilds.tag`, `account_sessions.refresh_token_hash`, `game_tickets.ticket_hash`, `character_equipment.item_instance_id`.
- Unique membership: `guild_members(character_id)`, `party_members(character_id)`.
- Check constraints: `characters.level BETWEEN 1 AND 99`, `character_wallet.balance >= 0`, `item_instances.quantity > 0`, `enhance_level >= 0`.
- Foreign keys on all ownership and membership columns.
- Partial indexes for active rows (e.g. pending invites, unconsumed tickets).
- `created_at` indexes on logs/ledgers for retention jobs.

## 15. Data Retention and Backups

- Backups: daily full + continuous WAL archiving; restore drill before public beta.
- Audit logs and ledgers: retained per policy (at least 1 year for economy audit).
- Chat history: short retention (e.g. 30 days) unless moderation needs longer.
- Expired sessions/tickets: purged periodically.
- Soft-deleted characters: retained per account recovery policy, then purged.
- PII minimization: no real names, addresses, or payment data in scope.

## 16. Out of Scope for This Document

No SQL migration files, Go repositories, or database connections exist yet. Phase 2 will create the initial migrations for `accounts`, `account_sessions`, `game_tickets`, `classes`, `characters`, and `character_stats`, with tests.
