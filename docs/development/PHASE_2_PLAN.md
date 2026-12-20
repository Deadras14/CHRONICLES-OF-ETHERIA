# CHRONICLES OF ETHERIA — Phase 2 Plan: Backend Foundation

- **Status:** PLANNED — not started; awaiting explicit user approval
- **Depends on:** Phase 0 (complete and passing) and Phase 1 (Player Foundation — implemented, tests passing, awaiting approval)
- **Goal:** Establish the secure identity, session, character, and persistence foundation required by the MMORPG.
- **Risk level:** Medium (new Go backend and PostgreSQL schema; no online networking yet)

> Nothing in this document has been implemented. Phase 2 starts only after the user explicitly approves it. Phase 3 will not start automatically after Phase 2.

## 1. Phase 2 Objective

Deliver a production-shaped, fully tested Go backend with PostgreSQL persistence that can:

1. Register and authenticate accounts securely.
2. Issue, rotate, and revoke sessions.
3. Create, list, and read persistent characters with strict ownership and validation.
4. Issue one-time game tickets and validate/resume/end game sessions for the future world server.
5. Provide a machine-validated API contract and repeatable migrations.

Godot gameplay and the world server are **not** part of Phase 2. They begin in Phase 3 after approval.

## 2. Scope

### In scope

| # | Workstream | Details |
|---|---|---|
| 1 | Backend skeleton | Go module, package layout, config via env, structured logging, graceful shutdown |
| 2 | Local infrastructure | Docker Compose PostgreSQL for development; ephemeral PostgreSQL for tests |
| 3 | Migrations | `golang-migrate` setup; initial schema; up/down/up verification; class seed data |
| 4 | Authentication | Register, login, refresh rotation, logout, `/v1/me`; Argon2id; opaque hashed tokens; rate limits |
| 5 | Characters | List/create/get; ownership; name/class/appearance validation; server-assigned starting state |
| 6 | Game tickets | `POST /v1/game/tickets`; internal `validate-ticket`, `resume`, `end`, and character state load |
| 7 | API contract | `backend/api/openapi.yaml` for implemented endpoints; request/response examples validated |
| 8 | Automated tests | Unit, integration, migration, contract, security, race; Phase 0 (344/344) and Phase 1 (335/335) regressions |
| 9 | Documentation | API/DB notes updated with implementation details; Phase 2 test report; Phase 0/1 regressions recorded |

### Explicitly out of scope

- Any Godot client gameplay, world server, ENet transport, or protocol implementation.
- Character selection UI, in-world spawn, movement, combat, monsters, NPCs, maps.
- Inventory, equipment, enhancement, trading, currency mutations.
- Chat/WebSocket hub, parties, guilds, quests, dungeons, bosses.
- Password reset, email verification, MFA, account recovery (planned after Phase 2).
- Production deployment manifests, load testing, paid infrastructure.
- Phase 3 work of any kind.

## 3. Technical Choices

| Concern | Choice | Notes |
|---|---|---|
| Language | Go (latest stable at implementation) | Static binary, strong HTTP/DB ecosystem |
| HTTP | Standard library `net/http` (Go 1.22+ routing) | Minimal dependencies |
| Database driver | `pgx/v5` | Context-aware, PostgreSQL-native |
| Migrations | `golang-migrate` | SQL up/down files |
| Password hashing | Argon2id (`golang.org/x/crypto/argon2`) | Parameters documented and configurable |
| Tokens | `crypto/rand` 256-bit opaque values, SHA-256 hashed at rest | Access + refresh |
| Logging | `log/slog` JSON | No secrets in logs |
| Config | Environment variables, validated at startup | `.env.example` only; never real secrets |
| Tests | Standard `testing`, `httptest`, `testcontainers-go` or ephemeral local Postgres | Race detector enabled |
| API contract | Hand-written OpenAPI 3.1 + contract tests | No code generation required initially |

If the environment cannot run Docker/testcontainers, the plan uses a locally available PostgreSQL instance for integration tests; this must be reported and must not skip tests.

## 4. Planned Deliverables

### Repository paths

```
backend/
├── go.mod / go.sum
├── cmd/api/main.go
├── cmd/migrate/main.go
├── internal/
│   ├── config/          env loading and validation
│   ├── platform/        logging, IDs, clock, HTTP helpers
│   ├── database/        pgx pool, transaction helpers
│   ├── auth/            password hashing, tokens, service
│   ├── sessions/        refresh sessions, rotation, revocation
│   ├── accounts/        account repository/service
│   ├── characters/      character repository/service/validation
│   ├── tickets/         game ticket issue/consume/resume
│   ├── httpapi/         router, middleware, handlers, error mapping
│   └── worldapi/        internal service endpoints
└── api/openapi.yaml

database/
├── migrations/0001_init.up.sql
├── migrations/0001_init.down.sql
└── seeds/0001_classes.sql

deploy/docker-compose.dev.yml     local PostgreSQL only
tools/test_backend.sh             repeatable test runner (or Makefile target)
tests/backend/                    black-box API contract/integration tests (optional if colocated)
```

Unit tests live beside the code (`*_test.go`). Black-box API tests live in `tests/backend/` where practical.

### Initial database tables (Phase 2 subset)

- `accounts`
- `account_sessions`
- `game_tickets`
- `classes` (seeded with six classes)
- `characters`
- `character_stats`
- Supporting indexes/constraints and `schema_migrations` managed by the migration tool.

No inventory, guild, party, quest, chat, trade, or dungeon tables in Phase 2. The schema must remain compatible with `docs/database/DATABASE_SCHEMA.md`.

### Initial classes seed

`swordsman`, `mage`, `archer`, `acolyte`, `thief`, `merchant` with base stats, allowed KayKit bodies, starting map ID, and starting items descriptors. Starting state is assigned server-side on character creation.

## 5. API Surface To Implement

Exact contracts: `docs/api/BACKEND_API.md`.

### Public

| Method | Path | Purpose |
|---|---|---|
| GET | `/healthz` | Liveness |
| GET | `/readyz` | DB readiness |
| GET | `/v1/version` | API version/environment |
| GET | `/v1/classes` | Class catalog |
| POST | `/v1/auth/register` | Create account |
| POST | `/v1/auth/login` | Authenticate; issue tokens |
| POST | `/v1/auth/refresh` | Rotate refresh token |
| POST | `/v1/auth/logout` | Revoke session |
| GET | `/v1/me` | Current account |
| GET | `/v1/characters` | List owned characters |
| POST | `/v1/characters` | Create character |
| GET | `/v1/characters/{id}` | Read owned character |
| POST | `/v1/game/tickets` | Issue one-time world ticket |

### Internal (service-authenticated)

| Method | Path | Purpose |
|---|---|---|
| POST | `/internal/v1/sessions/validate-ticket` | Atomically consume a game ticket |
| POST | `/internal/v1/sessions/resume` | Validate a resume token |
| POST | `/internal/v1/sessions/end` | End a session |
| GET | `/internal/v1/characters/{id}/state` | Load character state for the world server |

The internal state-save/progress/economy endpoints may be implemented as validated no-op-compatible contracts only if they are fully tested; otherwise they are deferred to the phase that owns them (world-server state persistence from Phase 3, progression from Phase 4, economy from Phase 5) and documented as such. No untested endpoint is allowed.

## 6. Security Requirements for Phase 2

| Requirement | Acceptance |
|---|---|
| Argon2id hashing | No plaintext or reversible password storage; hash parameters documented |
| Token storage | Only SHA-256 hashes of access/refresh/ticket values stored; raw tokens returned once |
| Refresh rotation | Old refresh token invalid immediately; reuse rejected |
| Session revocation | Logout invalidates refresh session and outstanding tickets |
| Ownership checks | Accessing another account's character returns 403/404 without data leak |
| Password/secret redaction | Responses and logs never contain passwords, tokens, or hashes |
| Rate limiting | Register/login/refresh/ticket endpoints enforce limits; `429` tested |
| Input validation | Email, password, display name, character name, class, appearance bounded/whitelisted |
| SQL injection | All queries parameterized; injection attempts tested |
| Game tickets | One-time, ≤60 s TTL, bound to account + character + world; replay rejected |
| Service auth | Internal endpoints reject unauthenticated/unsigned requests; not exposed publicly |
| Secrets | No credentials in repo; config from env; `.env.example` has placeholders only |
| Generic auth errors | Login does not reveal whether email exists |
| Audit events | Register, login success/failure, refresh, logout, character create, ticket issue/consume logged (no secrets) |

## 7. Test Plan

### Automated test layers

1. **Go unit tests**
   - Password hashing/verification.
   - Token generation, hashing, expiry, rotation.
   - Validation rules (email, password, name, class, appearance).
   - Error mapping.
2. **Repository/integration tests** (real PostgreSQL)
   - Migrations up/down/up.
   - Account uniqueness and login lookup.
   - Session rotation/revocation.
   - Character creation ownership, slots, initial stats, name uniqueness.
   - Ticket single-use atomic consumption and expiry.
   - Concurrent ticket consumption (only one succeeds).
3. **HTTP contract tests** (`httptest` + real DB)
   - Every Phase 2 endpoint success and error cases.
   - Status codes, error envelope, field names match `BACKEND_API.md`.
   - OpenAPI spec validation against handlers.
4. **Security tests**
   - Wrong password, unknown email (same generic error), rate limits.
   - Expired/forged/revoked access and refresh tokens.
   - Refresh reuse after rotation.
   - IDOR across accounts.
   - Ticket replay, expiry, wrong world/character.
   - Oversized/malformed JSON, invalid enum values, SQL injection strings.
   - Internal endpoint without service credentials.
5. **Regression**
   - Phase 0 Godot validation (`tests/automated/phase0_validate.gd`) still passes 344/344.
   - Phase 1 Godot validation (`tests/automated/phase1_validate.gd`) still passes 335/335.
   - Godot headless import and boot still pass.
6. **Static checks**
   - `go vet ./...`
   - `go test -race ./...`
   - Secret scan / grep for committed credentials.
   - Migration up/down/up on clean database.

### Proposed commands (created in Phase 2)

```bash
./tools/test_backend.sh              # lint/vet, unit, integration, contract, security
go test -race ./...
migrate -path database/migrations -database "$DATABASE_URL" up
migrate -path database/migrations -database "$DATABASE_URL" down -all
migrate -path database/migrations -database "$DATABASE_URL" up
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . \
  --script res://tests/automated/phase0_validate.gd
/Applications/Godot.app/Contents/MacOS/Godot --headless --path . \
  --script res://tests/automated/phase1_validate.gd
```

## 8. Acceptance Criteria

Phase 2 is complete only when all of the following are true:

- [ ] Go backend builds and starts with validated env configuration.
- [ ] PostgreSQL migrations apply cleanly up/down/up; seeds are idempotent.
- [ ] All public and internal Phase 2 endpoints match the documented contract.
- [ ] Argon2id, opaque hashed tokens, refresh rotation, revocation, and rate limits are implemented and tested.
- [ ] Character creation/list/get enforce ownership and validation; initial state is server-assigned.
- [ ] Game tickets are one-time, expiring, bound, atomic, and tested for replay/concurrency.
- [ ] Internal endpoints require service authentication and are isolated from public routing.
- [ ] Unit, integration, contract, security, and race tests pass.
- [ ] OpenAPI spec validates and matches implemented handlers.
- [ ] Phase 0 validation still passes 344/344 and Phase 1 validation still passes 335/335; headless import/boot remain clean.
- [ ] No secrets committed; `.env.example` contains placeholders only.
- [ ] `docs/testing/PHASE_2_TEST_REPORT.md` produced with actual commands/results, errors found/fixed, warnings, and manual checks.
- [ ] Development report delivered; user approval requested; **development stops**.

## 9. Risks and Mitigations

| Risk | Mitigation |
|---|---|
| Docker/PostgreSQL unavailable locally | Use a local PostgreSQL service; report environment limitation; never skip DB tests |
| Go toolchain unavailable or outdated | Verify before starting; install/use supported version; report |
| Auth/session design mistakes | Tests for rotation, reuse, revocation, expiry, IDOR, and ticket replay before exit |
| Schema churn in later phases | Keep Phase 2 schema aligned with `DATABASE_SCHEMA.md`; use expand/contract migrations |
| Scope creep into world server/gameplay | Strict non-goals; no Godot client gameplay/networking changes in Phase 2; Phase 0 and Phase 1 validations remain regression gates |
| Secret leakage | Env-only config; `.gitignore` patterns; scan before completion |

## 10. Definition of Done and Stop Condition

Phase 2 ends with:

1. All applicable tests executed and passing (or failures reported honestly with fixes attempted).
2. `docs/testing/PHASE_2_TEST_REPORT.md` written.
3. Complete development report including structure, endpoints, schema, and test evidence.
4. Explicit stop: **no Phase 3 work is started** until the user approves.

## 11. Approval

Phase 2 has not started. To authorize implementation, reply with explicit approval (for example: **"Approve Phase 2"**).
