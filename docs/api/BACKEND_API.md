# CHRONICLES OF ETHERIA — Backend HTTP & WebSocket API (Design Baseline)

- **Status:** Design contract; Phase 2 will implement the subset marked **P2**
- **Base URL (dev):** `http://localhost:8080`
- **Base URL (prod):** `https://api.<domain>`
- **Format:** JSON, UTF-8, `snake_case`
- **Auth:** `Authorization: Bearer <access_token>`
- **Versioning:** URL prefix `/v1`; breaking changes require `/v2`

> This document is the API contract for the Go backend. Endpoints marked **P2** are in Phase 2 scope (`docs/development/PHASE_2_PLAN.md`). Others are planned for later approved phases.

## 1. Conventions

### Request headers

| Header | Use |
|---|---|
| `Authorization` | `Bearer <access_token>` for authenticated endpoints |
| `Content-Type` | `application/json` |
| `Idempotency-Key` | Required for state-changing internal calls and optional for client retries |
| `X-Request-Id` | Client-generated correlation ID (optional) |

### Response envelope

Success responses return the resource object directly, or:

```json
{ "data": { }, "meta": { "page": 1, "per_page": 50, "total": 120 } }
```

List endpoints use `meta` for pagination. Single-resource endpoints return the object or `{ "data": ... }` consistently per endpoint (documented below).

### Error envelope

```json
{
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "Character name is already taken.",
    "details": { "field": "name" },
    "request_id": "req_01J..."
  }
}
```

| HTTP | Code examples | Meaning |
|---|---|---|
| 400 | `VALIDATION_ERROR`, `INVALID_JSON` | Malformed or invalid input |
| 401 | `UNAUTHENTICATED`, `TOKEN_EXPIRED` | Missing/invalid access token |
| 403 | `FORBIDDEN`, `NOT_OWNER` | Authenticated but not allowed |
| 404 | `NOT_FOUND` | Resource does not exist or is hidden |
| 409 | `CONFLICT`, `NAME_TAKEN` | State conflict |
| 422 | `UNPROCESSABLE` | Semantically invalid operation |
| 429 | `RATE_LIMITED` | Too many requests |
| 500 | `INTERNAL_ERROR` | Unexpected server failure |
| 503 | `SERVICE_UNAVAILABLE` | Dependency unavailable; retry |

Error responses never include stack traces, SQL, tokens, or internal identifiers beyond safe public IDs.

### Identifiers and timestamps

- Public IDs are prefixed UUIDv7 strings: `acc_...`, `chr_...`, `gld_...`, `pty_...`, `itm_...`, `sess_...`, `req_...`.
- Timestamps are RFC 3339 UTC (`2026-12-20T09:30:00Z`).
- Pagination: `?page=1&per_page=50`, maximum `per_page=100`.

### Rate limits (baseline)

| Endpoint group | Limit |
|---|---|
| `POST /v1/auth/register` | 5/hour per IP |
| `POST /v1/auth/login` | 10/minute per IP + per account backoff |
| `POST /v1/auth/refresh` | 30/hour per session |
| `POST /v1/game/tickets` | 10/minute per account |
| General authenticated API | 120/minute per account |
| Internal service API | Per-service quota + network isolation |
| WebSocket messages | See `docs/network/PROTOCOL.md` |

Rate-limited responses return `429` with `Retry-After`.

### Idempotency

State-changing internal calls (`progress`, `economy`, `instances/complete`, `chat/publish`) require `Idempotency-Key`. The backend stores the key with the result for a retention window and returns the original result on retry.

## 2. Health and Reference

| Method | Path | Auth | Phase | Purpose |
|---|---|---|---|---|
| GET | `/healthz` | None | P2 | Liveness probe |
| GET | `/readyz` | None | P2 | Readiness (DB connectivity) |
| GET | `/v1/classes` | None | P2 | Class catalog (static reference data) |
| GET | `/v1/items` | None | Later | Item templates (public fields) |
| GET | `/v1/version` | None | P2 | API version and environment |

### `GET /healthz`

```json
{ "status": "ok" }
```

### `GET /v1/classes`

```json
{
  "data": [
    { "id": "swordsman", "name": "Swordsman", "role": "melee", "description": "Front-line warrior." },
    { "id": "mage", "name": "Mage", "role": "magic_dps", "description": "Elemental caster." },
    { "id": "archer", "name": "Archer", "role": "ranged_dps", "description": "Ranged physical attacker." },
    { "id": "acolyte", "name": "Acolyte", "role": "support", "description": "Healer and buffer." },
    { "id": "thief", "name": "Thief", "role": "melee_dps", "description": "Fast, evasive attacker." },
    { "id": "merchant", "name": "Merchant", "role": "hybrid", "description": "Trader and utility fighter." }
  ]
}
```

## 3. Authentication

| Method | Path | Auth | Phase | Purpose |
|---|---|---|---|---|
| POST | `/v1/auth/register` | None | P2 | Create account |
| POST | `/v1/auth/login` | None | P2 | Authenticate and create session |
| POST | `/v1/auth/refresh` | Refresh token | P2 | Rotate refresh token, issue access token |
| POST | `/v1/auth/logout` | Bearer | P2 | Revoke session |
| GET | `/v1/me` | Bearer | P2 | Current account |
| POST | `/v1/auth/password/forgot` | None | Later | Start password reset |
| POST | `/v1/auth/password/reset` | Reset token | Later | Complete password reset |

### `POST /v1/auth/register` (P2)

Request:

```json
{
  "email": "player@example.com",
  "password": "correct horse battery staple",
  "display_name": "Aria"
}
```

Response `201`:

```json
{
  "account": {
    "id": "acc_01J...",
    "email": "player@example.com",
    "display_name": "Aria",
    "status": "active",
    "created_at": "2026-12-20T09:30:00Z"
  }
}
```

Rules:
- Email normalized to lowercase; unique.
- Password hashed with Argon2id; never returned or logged.
- `display_name` is optional; character names are separate and unique.
- Registration does not auto-login; the client logs in explicitly.

### `POST /v1/auth/login` (P2)

Request:

```json
{
  "email": "player@example.com",
  "password": "correct horse battery staple",
  "client": { "name": "godot", "version": "0.1.0-dev" }
}
```

Response `200`:

```json
{
  "access_token": "opaque-access-token",
  "refresh_token": "opaque-refresh-token",
  "token_type": "Bearer",
  "expires_in": 900,
  "refresh_expires_in": 2592000,
  "account": {
    "id": "acc_01J...",
    "email": "player@example.com",
    "display_name": "Aria",
    "status": "active"
  }
}
```

Rules:
- Same generic error for unknown email and wrong password.
- Failed attempts are rate-limited and logged.
- A new login creates a new session; old sessions are not silently revoked unless policy says so.

### `POST /v1/auth/refresh` (P2)

Request:

```json
{ "refresh_token": "opaque-refresh-token" }
```

Response `200`: same shape as login, with a rotated refresh token. The old refresh token is invalid immediately.

### `POST /v1/auth/logout` (P2)

Request: `{ "refresh_token": "opaque-refresh-token" }` (optional if session is identified by access token).

Response `204`. Revokes the refresh session, associated access tokens where applicable, and active game tickets.

### `GET /v1/me` (P2)

Response `200`:

```json
{
  "id": "acc_01J...",
  "email": "player@example.com",
  "display_name": "Aria",
  "status": "active",
  "created_at": "2026-12-20T09:30:00Z",
  "last_login_at": "2026-12-20T09:31:00Z"
}
```

## 4. Characters

| Method | Path | Auth | Phase | Purpose |
|---|---|---|---|---|
| GET | `/v1/characters` | Bearer | P2 | List caller's characters |
| POST | `/v1/characters` | Bearer | P2 | Create character |
| GET | `/v1/characters/{character_id}` | Bearer + owner | P2 | Get character |
| DELETE | `/v1/characters/{character_id}` | Bearer + owner | Later | Delete character (confirmation/cooldown) |

### `GET /v1/characters` (P2)

Response `200`:

```json
{
  "data": [
    {
      "id": "chr_01J...",
      "name": "Aria",
      "class_id": "swordsman",
      "level": 1,
      "job_level": 1,
      "map_id": "etheria_starting_plains",
      "appearance": { "body": "knight", "outfit_tint": 0 },
      "created_at": "2026-12-20T09:40:00Z",
      "last_played_at": "2026-12-20T10:00:00Z"
    }
  ]
}
```

### `POST /v1/characters` (P2)

Request:

```json
{
  "name": "Aria",
  "class_id": "swordsman",
  "appearance": { "body": "knight", "outfit_tint": 0 }
}
```

Response `201`:

```json
{
  "id": "chr_01J...",
  "name": "Aria",
  "class_id": "swordsman",
  "level": 1,
  "job_level": 1,
  "exp": 0,
  "job_exp": 0,
  "map_id": "etheria_starting_plains",
  "appearance": { "body": "knight", "outfit_tint": 0 },
  "created_at": "2026-12-20T09:40:00Z"
}
```

Validation rules (server-side):
- Name: 3–16 characters, Unicode letters/digits only, no leading/trailing spaces, profanity filter; unique case-insensitively.
- Class: must be one of `swordsman`, `mage`, `archer`, `acolyte`, `thief`, `merchant`.
- Appearance: must match an allowed preset for the class; no arbitrary values.
- Character slot limit per account (e.g. 6 initially).
- Initial stats and items are assigned by the server; clients cannot supply stats, inventory, currency, or level.

### `GET /v1/characters/{character_id}` (P2)

Response `200`: same shape as the create response, plus persisted read-only summary fields (`stats`, `equipment` summary). The caller must own the character; otherwise `404`/`403` without leaking existence.

## 5. Game Tickets

| Method | Path | Auth | Phase | Purpose |
|---|---|---|---|---|
| POST | `/v1/game/tickets` | Bearer + owner | P2 | Issue one-time world-server ticket |

### `POST /v1/game/tickets` (P2)

Request:

```json
{
  "character_id": "chr_01J...",
  "world_id": "etheria_starting_plains",
  "client_build": "0.1.0-dev"
}
```

Response `201`:

```json
{
  "ticket": "one-time-opaque-ticket",
  "expires_at": "2026-12-20T10:00:30Z",
  "world": {
    "id": "etheria_starting_plains",
    "host": "play.example.com",
    "port": 7777,
    "protocol_version": "0.1"
  }
}
```

Rules:
- Caller must own the character.
- Character must not be deleted or locked.
- Ticket TTL ≤ 60 seconds, single use, bound to account + character + world + protocol version.
- Only a ticket hash is stored; consuming it is atomic.
- Issuance is rate-limited per account/character.

## 6. Inventory, Equipment, and Progression (Read APIs)

| Method | Path | Auth | Phase | Purpose |
|---|---|---|---|---|
| GET | `/v1/characters/{id}/inventory` | Bearer + owner | Later | Read inventory |
| GET | `/v1/characters/{id}/equipment` | Bearer + owner | Later | Read equipment |
| GET | `/v1/characters/{id}/skills` | Bearer + owner | Later | Read skills |
| GET | `/v1/characters/{id}/quests` | Bearer + owner | Later | Read quests |

Gameplay mutations (equip, use item, drop, enhance, trade) are executed by the world server and committed through internal APIs. Public HTTP endpoints are read-only for these resources to avoid dual authority.

## 7. Social and Economy Endpoints (Planned)

These endpoints are documented at a high level; exact schemas will be finalized in their phases. All require ownership/membership checks and audit logging.

### Guilds

| Method | Path | Phase | Purpose |
|---|---|---|---|
| GET | `/v1/guilds` | Later | List/search guilds |
| POST | `/v1/guilds` | Later | Create guild (cost/level requirements) |
| GET | `/v1/guilds/{guild_id}` | Later | Guild details and roster |
| POST | `/v1/guilds/{guild_id}/invites` | Later | Invite character (officer+) |
| POST | `/v1/guilds/{guild_id}/invites/{invite_id}/accept` | Later | Accept invite |
| POST | `/v1/guilds/{guild_id}/members/{character_id}/kick` | Later | Kick member (officer+, rank rules) |
| PATCH | `/v1/guilds/{guild_id}/members/{character_id}` | Later | Change rank (leader) |
| PATCH | `/v1/guilds/{guild_id}` | Later | Edit guild info (officer+) |
| DELETE | `/v1/guilds/{guild_id}` | Later | Disband (leader) |

### Parties

| Method | Path | Phase | Purpose |
|---|---|---|---|
| POST | `/v1/parties` | Later | Create party |
| GET | `/v1/parties/{party_id}` | Later | Party state |
| POST | `/v1/parties/{party_id}/invites` | Later | Invite character |
| POST | `/v1/parties/invites/{invite_id}/accept` | Later | Accept invite |
| POST | `/v1/parties/{party_id}/leave` | Later | Leave party |
| POST | `/v1/parties/{party_id}/kick` | Later | Kick member (leader) |
| DELETE | `/v1/parties/{party_id}` | Later | Disband (leader) |

Party state may be mirrored by the world server for real-time play; the backend remains authoritative for membership.

### Quests

| Method | Path | Phase | Purpose |
|---|---|---|---|
| GET | `/v1/characters/{id}/quests` | Later | Quest log |
| POST | `/v1/characters/{id}/quests/{quest_id}/accept` | Later | Accept eligible quest |
| POST | `/v1/characters/{id}/quests/{quest_id}/turn-in` | Later | Turn in completed quest |

Quest progress is updated by the world server through internal calls.

### Trading

Trading is fully server-mediated during gameplay. There are no public HTTP endpoints that mutate trade state. Completed trades are persisted via `POST /internal/v1/characters/{id}/economy` in one transaction.

## 8. Internal Service API (World Server → Backend)

All internal endpoints:
- Are mounted under `/internal/v1` and are not exposed through the public load balancer.
- Require service authentication (mTLS or HMAC with timestamp + nonce).
- Require `Idempotency-Key` for state-changing calls.
- Reject calls for characters not owned by the claimed account.
- Return the standard error envelope with internal-safe detail.

| Method | Path | Purpose |
|---|---|---|
| POST | `/internal/v1/sessions/validate-ticket` | Consume a game ticket and return session claims |
| POST | `/internal/v1/sessions/resume` | Validate a resume token |
| POST | `/internal/v1/sessions/end` | End a session and flush/checkpoint state |
| GET | `/internal/v1/characters/{id}/state` | Load full authoritative character state |
| PUT | `/internal/v1/characters/{id}/state` | Checkpoint live state with version check |
| POST | `/internal/v1/characters/{id}/progress` | Commit EXP/job EXP/level changes |
| POST | `/internal/v1/characters/{id}/economy` | Commit inventory/equipment/currency mutations atomically |
| POST | `/internal/v1/chat/publish` | Publish map chat to backend hub |
| POST | `/internal/v1/presence` | Update online/offline presence |
| POST | `/internal/v1/instances/complete` | Record dungeon/boss completion and lockouts |

### `POST /internal/v1/sessions/validate-ticket`

Request:

```json
{
  "ticket": "one-time-opaque-ticket",
  "world_id": "etheria_starting_plains",
  "protocol_version": "0.1",
  "client_build": "0.1.0-dev"
}
```

Response `200`:

```json
{
  "valid": true,
  "account_id": "acc_01J...",
  "character_id": "chr_01J...",
  "world_id": "etheria_starting_plains",
  "expires_at": "2026-12-20T10:00:30Z"
}
```

Invalid, expired, or replayed tickets return `401` with `INVALID_TICKET`.

### `GET /internal/v1/characters/{id}/state`

Response `200`:

```json
{
  "id": "chr_01J...",
  "account_id": "acc_01J...",
  "name": "Aria",
  "class_id": "swordsman",
  "level": 12,
  "job_level": 4,
  "exp": 3400,
  "job_exp": 900,
  "version": 17,
  "map_id": "etheria_starting_plains",
  "position": { "x": 12.5, "y": 0.0, "z": -3.2 },
  "yaw": 1.57,
  "hp": 180,
  "mp": 60,
  "stats": { "might": 18, "agility": 12, "vitality": 15, "intellect": 6, "dexterity": 10, "fortune": 8 },
  "appearance": { "body": "knight", "outfit_tint": 0 },
  "inventory": [],
  "equipment": {},
  "skills": [],
  "quests": []
}
```

### `PUT /internal/v1/characters/{id}/state`

Request includes `expected_version` and the checkpoint fields (`map_id`, `position`, `yaw`, `hp`, `mp`, `state`). Response returns the new `version`. Stale versions return `409` with `VERSION_CONFLICT`.

### `POST /internal/v1/characters/{id}/economy`

Request:

```json
{
  "operations": [
    { "type": "remove_item", "item_instance_id": "itm_01J...", "quantity": 1 },
    { "type": "add_item", "item_template_id": "slime_gel", "quantity": 2 },
    { "type": "add_currency", "currency": "zeny", "amount": 50 }
  ],
  "reason": "monster_drop",
  "correlation_id": "enc_01J..."
}
```

The backend validates ownership, capacity, item state, and currency bounds, then applies all operations in a single transaction. Response contains the resulting inventory/currency version. In case of any failure, nothing is applied.

## 9. WebSocket API (Chat, Presence, Social Events)

- URL: `wss://<backend>/v1/ws`
- Authenticate with an access token in the first `AUTH` message.
- Heartbeat: `PING`/`PONG` every 25–30 s.
- Channels: `global`, `map`, `party`, `guild`, `private`.
- Message format and authorization rules: `docs/network/PROTOCOL.md` §10.
- The WebSocket hub is authoritative for chat rate limits, mute state, and channel authorization.
- On reconnect, the client re-authenticates and re-subscribes; history replay is limited to system notices and unread private messages (policy TBD).

## 10. Phase 2 Implementation Table

| Area | Endpoints | In Phase 2 |
|---|---|---|
| Health | `GET /healthz`, `GET /readyz`, `GET /v1/version` | Yes |
| Reference | `GET /v1/classes` | Yes |
| Auth | `register`, `login`, `refresh`, `logout`, `me` | Yes |
| Characters | list, create, get | Yes |
| Tickets | `POST /v1/game/tickets` | Yes |
| Internal | `validate-ticket`, `resume`, `end`, `GET character state` | Yes (state save/progress/economy hooks may be stubbed only if contracted and tested) |
| Inventory/economy mutations | internal economy | No (Phase 5) |
| Guilds/parties/quests | public social endpoints | No (Phase 6–7) |
| WebSocket chat | `/v1/ws` | No (Phase 6) |
| Password reset | forgot/reset | No (post-Phase 2) |

Phase 2 must publish `backend/api/openapi.yaml` (or equivalent) that matches the implemented subset and is validated in CI.

## 11. Compatibility and Deprecation

- Additive fields are non-breaking.
- Removing or changing field semantics requires `/v2`.
- Deprecated endpoints return `Deprecation` and `Sunset` headers.
- Clients must ignore unknown fields.
- Contract tests verify examples in this document against handlers.

## 12. Security Checklist for Every Endpoint

- [ ] Authentication requirement declared.
- [ ] Ownership/resource authorization enforced.
- [ ] Input schema validated with length and range limits.
- [ ] Rate limit applied.
- [ ] Errors do not leak sensitive data.
- [ ] State-changing operations are transactional and/or idempotent.
- [ ] Audit event emitted where required.
- [ ] Tests cover success, validation failure, unauthorized, and not-found cases.
