# CHRONICLES OF ETHERIA — Testing Strategy

- **Status:** Strategy baseline; Phase 0 and Phase 1 automated suites exist and pass; later layers are planned
- **Current evidence:**
  - Phase 0: 344/344 checks passed (`docs/testing/PHASE_0_TEST_REPORT.md`)
  - Phase 1: 335/335 checks passed, Metal Forward+ renders inspected (`docs/testing/PHASE_1_TEST_REPORT.md`)
  - Phase 0 regression remains green after Phase 1; headless import/boot clean
- **Current boundary:** Phase 1 is single-player; backend, transport, and multiplayer test layers begin with Phase 2/3 and are not present yet.

## 1. Testing Principles

1. Test behavior and contracts, not implementation details.
2. Server authority is verified with adversarial tests (tamper, replay, IDOR, rate limits).
3. Multiplayer tests use multiple real headless clients, not mocks only.
4. Tests are deterministic: server RNG seeds, fixed clocks, isolated databases.
5. A failing test is fixed and re-run; it is never ignored or deleted to pass a phase.
6. Environment limitations are reported, not hidden by skipping tests.
7. Existing phase suites remain regression gates for every later phase.

## 2. Test Pyramid

```
                 ┌─────────────────────────────┐
                 │ Manual visual / playtest    │  small, release-focused
                 ├─────────────────────────────┤
                 │ Load & soak (HTTP/WS/ENet)  │
                 ├─────────────────────────────┤
                 │ Security & abuse tests      │
                 ├─────────────────────────────┤
                 │ Multi-client integration    │  headless Godot clients
                 ├─────────────────────────────┤
                 │ Contract & protocol tests   │  API + message schemas
                 ├─────────────────────────────┤
                 │ Integration (DB/services)   │
                 ├─────────────────────────────┤
                 │ Unit tests (Go + GDScript)  │  fast, broad
                 └─────────────────────────────┘
```

## 3. Test Layers

### 3.1 Godot headless tests

- **Location:** `tests/automated/`, plus colocated test scripts under `tests/` by domain.
- **Runner:** `godot --headless --path . --script res://tests/...gd` using `SceneTree` scripts.
- **Implemented suites:**
  - `tests/automated/phase0_validate.gd` (344 checks): project configuration, folders, KayKit asset inventory and animation library.
  - `tests/automated/phase1_validate.gd` (335 checks): script parsing; scenes/resources/input map; HUD binding; KayKit model, AnimationTree, loops, and weapon visibility; movement/gravity/jump/collision; camera orbit/zoom/follow/collision; runtime input handling; multiplayer-ready state/authority architecture; main scene integration.
- **Planned coverage (future phases):**
  - Protocol encode/decode and snapshot application.
  - Movement validation math and prediction/reconciliation.
  - Combat/cooldown/range validation helpers.
  - UI data-binding logic that can run headless.
- **Optional framework:** GUT may be added in a later phase only if approved; the baseline uses built-in headless scripts to avoid unapproved dependencies.

### 3.2 Visual capture and manual checks

- **Implemented capture tool:** `tools/capture_phase1_screenshots.gd` renders the real Metal Forward+ scene at 1280×720, disables device input, resets camera orbit/distance, and saves idle, sprint, and jump frames to `docs/testing/screenshots/`.
- **Inspected artifacts:** `phase1_player_idle.png`, `phase1_player_sprint.png`, `phase1_player_jump.png`.
- **Still manual:** interactive WASD/Shift/Space feel, mouse look/zoom feel, camera collision feel around obstacles, animation transition smoothness, audio, and target-hardware performance. Checklist results are recorded, not assumed.
- Screenshot capture is deterministic visual evidence, not a substitute for a human playtest.

### 3.3 Go unit tests

- Colocated `*_test.go` files.
- Pure functions: password hashing/verification, token generation/hashing, validation, error mapping, formulas, rate limiter.
- Run with `go test ./...` and `go test -race ./...`.
- Begins in Phase 2.

### 3.4 Backend integration tests

- Real PostgreSQL via testcontainers or an ephemeral local instance.
- Each test package uses an isolated schema/database.
- Cover repositories, transactions, constraints, idempotency, concurrency.
- Migration tests: up → verify → down → up.
- Begins in Phase 2.

### 3.5 API contract tests

- `httptest` against the real router + test database.
- Verify status codes, error envelope, field names, pagination, auth requirements.
- Validate `backend/api/openapi.yaml` against implemented routes.
- Reference `docs/api/BACKEND_API.md` examples; drift is a failure.
- Begins in Phase 2.

### 3.6 Protocol contract tests

- Location: `tests/protocol/`.
- JSON schema validation for envelope and payloads.
- Golden messages for every opcode.
- Version negotiation, unknown optional fields, unknown required opcodes.
- Oversized/malformed message rejection.
- Snapshot delta/removal semantics.
- Chat channel authorization and rate limits.
- Begins in Phase 3.

### 3.7 Multiplayer integration tests

- Location: `tests/integration/`.
- Harness launches:
  - Ephemeral PostgreSQL.
  - Go backend.
  - Headless Godot world server.
  - N headless Godot test clients (Godot `--headless` with test scripts).
- Scenarios:
  - Two clients authenticate, get tickets, connect, select characters, spawn, see each other.
  - Movement propagation and authoritative correction.
  - Disconnect/reconnect within grace; expiry after grace.
  - Duplicate session policy.
  - Spawn/despawn and interest management boundaries.
  - Combat: kill → loot → EXP → persistence (Phase 4+).
  - Trade concurrency (Phase 5+).
  - Chat/party/guild authorization (Phase 6+).
- Tests assert database state after scenarios, not just client views.
- Begins in Phase 3.

### 3.8 Security tests

- Location: `tests/security/`, plus Go tests.
- Authentication: weak password, duplicate email, brute-force/rate limit, generic errors.
- Tokens: forged, expired, revoked, refresh reuse.
- Authorization: cross-account IDOR, guild role matrix, party leader actions, trade ownership.
- Game tickets: replay, expiry, wrong character/world, concurrent consumption.
- Gameplay tampering: speed/teleport, cooldown bypass, out-of-range attacks, fake damage/EXP/loot, invalid inventory moves, enhancement attempts without materials.
- Input: oversized payloads, malformed JSON, invalid enums, numeric extremes, SQL injection strings.
- Internal APIs: unauthenticated/unsigned calls rejected.
- Secrets: repository scan in CI.
- Begins in Phase 2 for backend auth/session/character/ticket controls; expands with each gameplay phase.

### 3.9 Load and soak tests

- Location: `tests/load/`.
- HTTP/WS: k6 or equivalent against backend.
- ENet: custom headless Godot bot clients or a Go UDP test client.
- Metrics: tick duration, snapshot size, bandwidth per client, backend latency, DB connections, error rate.
- Scenarios: login storm, many idle clients, dense map movement, combat bursts, chat fan-out, reconnect storm.
- Soak: sustained run to detect leaks and degradation.
- Targets are defined in Phase 8; early phases use smoke load tests starting in Phase 3.

## 4. Test Data and Determinism

- Test databases are created fresh per run; no shared mutable state.
- Server RNG uses injectable seeds in tests.
- Time is injected via a clock interface; no real sleeps for timing tests where avoidable.
- Fixtures create accounts/characters through services or SQL with explicit IDs.
- Tests are independent and order-agnostic.
- No production credentials or data in tests.
- Godot gameplay tests run in headless mode; visual capture runs in a real rendering context with deterministic harness setup.

## 5. CI Pipeline (Planned)

1. Checkout and toolchain setup (Go, Godot 4.8, PostgreSQL service).
2. Static checks: `go vet`, formatting, secret scan, dependency scan.
3. Go unit tests + race detector (Phase 2+).
4. Migrations up/down/up (Phase 2+).
5. Backend integration + contract + security tests (Phase 2+).
6. Godot headless import, Phase 0 validation, Phase 1 validation, GDScript tests.
7. Protocol schema tests (Phase 3+).
8. Multiplayer integration suite (Phase 3+).
9. Load smoke test (Phase 3+; full load in Phase 8).
10. Collect logs and test reports as artifacts.

Pipeline stages are added only in the phase that owns them; existing stages must stay green.

## 6. Environment Strategy

| Environment | Data | Purpose |
|---|---|---|
| Local unit | In-memory/fakes | Fast developer loop |
| CI integration | Ephemeral PostgreSQL | Merge gate |
| Staging | Isolated persistent test data | Multiplayer/load/security exercises |
| Production | Real data | Not used for tests |

## 7. Current Evidence

| Check | Status |
|---|---|
| Godot 4.8 import (`--import`) | Passed, exit 0, zero errors/warnings |
| Phase 0 automated validation (`phase0_validate.gd`) | 344/344 passed |
| Phase 1 automated validation (`phase1_validate.gd`) | 335/335 passed |
| Headless main boot (`--quit-after 60`) | Passed, exit 0, zero errors/warnings |
| Visual capture (`tools/capture_phase1_screenshots.gd`) | 3 Metal Forward+ PNGs at 1280×720 saved and inspected |
| Interactive manual playtest | Still recommended (controls, camera feel, animation transitions, performance) |

## 8. Phase Ownership of Tests

| Phase | Adds |
|---|---|
| 1 | Phase 1 GDScript headless validation (scripts, resources, HUD, KayKit animation, movement, camera, input, multiplayer-ready architecture, main integration), Phase 0 regression, visual capture tool/screenshots |
| 2 | Go unit, DB integration, API contract, auth/security tests, migration tests |
| 3 | Protocol contract tests, multi-client headless harness, movement/reconnect tests, load smoke tests |
| 4 | Combat/AI/loot/progression tests, tamper tests, persistence integration |
| 5 | Inventory/equipment/enhancement/trade concurrency and ledger tests |
| 6 | Chat/party/guild authorization and rate-limit tests, WS integration |
| 7 | Quest lifecycle, NPC, dungeon instance, boss tests |
| 8 | Full load/soak, failure injection, restore drills, security audit |
| 9 | Beta feedback regression suite and release checks |

## 9. Reporting

Every phase report must list exact commands, pass/fail counts, errors found, errors fixed, remaining warnings, manual checks, and skipped tests with reasons. See `docs/development/PHASE_GATES.md` and the Phase 0/1 reports under `docs/testing/`.
