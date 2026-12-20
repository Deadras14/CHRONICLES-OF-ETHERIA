# CHRONICLES OF ETHERIA — MMORPG Architecture Baseline

- **Status:** Architecture baseline; Phase 1 (Player Foundation) implemented and verified; no Phase 2 (Backend Foundation) implementation started
- **Date:** 2026-12-20
- **Client:** Godot 4.8, GDScript, Forward+
- **World server:** Godot 4.8 headless dedicated server (same project)
- **Backend:** Go, HTTP + WebSocket
- **Database:** PostgreSQL

## 1. Goals and Non-Negotiable Constraints

CHRONICLES OF ETHERIA is a persistent, server-authoritative 3D fantasy MMORPG inspired by Ragnarok Online, rendered in the KayKit Adventurers low-poly style.

Non-negotiable constraints:

1. Multiplayer from the first gameplay phase; no offline-only architecture.
2. The server is authoritative for movement, combat, rewards, inventory, currency, enhancement, drops, and guild permissions.
3. Persistent characters, inventory, equipment, skills, guilds, and quests survive disconnects and server restarts.
4. The client is a presentation and input device; it is never trusted for outcomes.
5. Modular, typed, testable code; no giant scripts.
6. Every phase ends with tests, a report, and an explicit approval gate.

## 2. System Context

```
                        ┌──────────────────────────────┐
                        │        Godot 4.8 client       │
                        │  input, prediction, render,   │
                        │  interpolation, UI, chat      │
                        └───────┬──────────────┬────────┘
                                │              │
              ENet UDP          │              │  HTTPS + WebSocket
              gameplay          │              │  auth, characters, chat
                                ▼              ▼
                 ┌──────────────────┐   ┌──────────────────────┐
                 │ Godot headless   │   │      Go backend      │
                 │ world server     │◄─►│  stateless API nodes │
                 │ authoritative    │   │  auth, persistence,  │
                 │ simulation       │   │  social, chat hub    │
                 └──────────────────┘   └──────────┬───────────┘
                                                    │ SQL (pgx)
                                                    ▼
                                         ┌──────────────────────┐
                                         │      PostgreSQL      │
                                         │ durable source of    │
                                         │ truth + audit logs   │
                                         └──────────────────────┘
```

### Component responsibilities

| Component | Owns | Must never do |
|---|---|---|
| Godot client | Input capture, camera, UI, prediction, interpolation, audio | Decide damage, EXP, drops, currency, enhancement, inventory, permissions |
| World server | Tick simulation, movement validation, combat, AI, spawns, instances, world state | Trust client-reported positions, damage, loot, or inventory |
| Go backend | Accounts, sessions, characters, persistence, guilds, parties, quests, trades, chat hub | Simulate real-time combat or trust unsigned world-server calls |
| PostgreSQL | Durable state and audit records | Be directly reachable by clients or the world server |

## 3. Authority Model

### Client authority: input only

The client sends **intents**, not results:

- Movement input: direction, jump, sprint, sequence number, client tick.
- Combat intent: target ID, skill ID, item ID, facing.
- Interaction intent: NPC/object ID.
- UI/social requests: chat message, party invite, trade request, quest accept.

The client may predict local movement for responsiveness, but the server correction is final.

### World-server authority

The world server validates and resolves:

- Position, velocity, collision, map bounds, teleport and speed limits.
- Attack range, line of sight, facing, cooldowns, cast times, resource costs.
- Damage, healing, status effects, death, respawn.
- Monster aggro, pathing, abilities, loot rolls, respawn timers.
- EXP awards, level-ups, job progression.
- Enhancement RNG, material consumption, currency changes.
- Trade execution, item locks, anti-duplication checks.
- Map/instance state, spawn/despawn, portal transitions.

### Backend authority

The backend validates and persists:

- Account ownership and session validity.
- Character ownership, name uniqueness, class/appearance legality.
- Inventory/equipment/currency mutations submitted by an authenticated world server.
- Guild membership, ranks, permissions, invites.
- Party membership and leadership.
- Quest state transitions.
- Trade records and audit ledger.
- Chat channel authorization and rate limits.

## 4. Runtime Topology

### Initial topology (Phase 2–4)

- One Go API process.
- One PostgreSQL instance.
- One Godot headless world-server process for the initial shared map.
- Clients connect directly to the world server via ENet after obtaining a game ticket from the backend.

This is intentionally simple, but the boundaries (tickets, internal APIs, per-character versioning) are designed for horizontal growth.

### Growth topology (later phases)

- Backend stateless replicas behind a TLS load balancer.
- World server shards: one process per map group or zone; a session registry maps character/session to shard.
- Dungeon instances: short-lived world-server processes or isolated scenes, launched on demand.
- PostgreSQL primary plus read replicas for read-heavy APIs.
- Optional Redis for presence, cross-shard chat fan-out, and rate-limit counters. Redis is **not** required for the first phases and must not become a source of truth.
- Object storage for logs/backups; metrics and tracing pipeline.

### Ports and protocols (defaults, configurable)

| Service | Protocol | Default port |
|---|---|---|
| Backend public API | HTTPS | 443 (local 8080) |
| Backend WebSocket | WSS | 443 (local 8080, `/v1/ws`) |
| World server gameplay | ENet/UDP | 7777 |
| PostgreSQL | TCP | 5432 (private network only) |

## 5. Simulation Model

### Tick and update rates

| Loop | Rate | Notes |
|---|---|---|
| Server simulation | 20 Hz (50 ms) | Movement, AI, combat timers, cooldowns |
| Snapshot broadcast | 10 Hz (100 ms) | Per-client interest-filtered |
| Client input send | 30–60 Hz | Batched movement samples |
| Client interpolation buffer | 100–150 ms | Smooth remote entities |
| Persistence checkpoint | 15–30 s + logout | Dirty-state save through backend |

Rates are configuration values, not hardcoded constants. Lower rates are acceptable for early phases if tests confirm correctness.

### Client prediction and reconciliation

1. Client applies movement locally and stores `(sequence, input, predicted_position)`.
2. Server simulates the same intent from the last acknowledged state.
3. Server includes `last_ack_input_seq` and authoritative position in snapshots.
4. Client discards acknowledged inputs and replays unacknowledged inputs from the authoritative state.
5. Corrections above a threshold snap; small errors blend.

The server's collision, speed, and state-machine rules are identical in intent but always authoritative. The client may not send a final position as truth.

### Interest management

- Spatial hash grid per map (cell size ~32–64 m).
- Each client has an area of interest; entities outside it are not sent.
- Snapshot budget per client (entity count and byte budget).
- Priority: self, party/guild members, nearby combatants, monsters, distant players.
- Static world geometry is streamed by map/region, not by entity snapshots.
- Despawn messages are explicit; snapshots are not allowed to leak off-map state.

### Determinism and RNG

- All gameplay RNG runs on the server.
- RNG streams are seeded per encounter/roll and logged for audit where required (loot, enhancement).
- Client RNG is cosmetic only (particles, UI shake) and cannot affect outcomes.

## 6. Networking Model

| Traffic | Transport | Why |
|---|---|---|
| Auth, account, character list, guild/party/quest APIs | HTTPS REST | Request/response, cacheable, easy to secure |
| Global/map/party/guild/private chat, presence, social events | WebSocket | Low-latency bidirectional, appropriate for fan-out |
| Real-time gameplay: movement, combat, snapshots, spawns | ENet UDP | Ordered/unreliable channels, low latency, game-tuned |

### Game session handshake

```
Client                Backend                     World server
  │  POST /auth/login    │                              │
  │─────────────────────►│                              │
  │  access + refresh    │                              │
  │◄─────────────────────┤                              │
  │  POST /game/tickets  │                              │
  │  (character_id)      │                              │
  │─────────────────────►│                              │
  │  one-time ticket     │                              │
  │◄─────────────────────┤                              │
  │                      │                              │
  │  ENet connect + HELLO(ticket, protocol_version)     │
  │────────────────────────────────────────────────────►│
  │                      │  validate ticket (internal)  │
  │                      │◄─────────────────────────────│
  │                      │  session + character state   │
  │                      │─────────────────────────────►│
  │  WELCOME(server_tick, session_id, resume_token)     │
  │◄────────────────────────────────────────────────────┤
  │  SELECT_CHARACTER / SPAWN                           │
  │────────────────────────────────────────────────────►│
  │  SPAWN + initial snapshot                           │
  │◄────────────────────────────────────────────────────┤
```

The ticket is short-lived, single-use, bound to account + character + world, and validated server-to-server. The client never receives database credentials or backend service credentials.

### Versioning

- Protocol has a major/minor version. Major mismatch is rejected at `HELLO`.
- Minor versions add optional fields; unknown fields are ignored.
- Deprecations are documented for at least one phase before removal.
- Protocol schemas live in `protocol/` and are validated by tests.

## 7. Persistence Model

### Ownership and flow

- The backend is the only component with a database connection.
- The world server loads character state through an authenticated internal API at session start.
- During play, the world server keeps live state in memory and checkpoints dirty state through the backend.
- Mutations that affect durable economy state (inventory, currency, trade, enhancement, EXP/level) are committed transactionally with idempotency keys.
- On graceful shutdown, the world server flushes all sessions before exit.
- On crash, the last checkpoint is the recovery point; the server must never invent progress that was not committed.

### Character state split

| State | Live authority | Durable storage |
|---|---|---|
| Position, velocity, combat state | World server | Periodic checkpoint |
| HP/MP/status effects | World server | Checkpoint + logout |
| Base stats, level, EXP, job level | World server | Transactional commit on change |
| Inventory, equipment, currency | Backend transaction | Immediate commit |
| Skills, quests, guild, party | Backend | Immediate commit |
| Chat | Backend | Configurable retention |
| Audit (trades, enhancement, admin) | Backend | Append-only |

### Versioning and conflicts

- Character records carry a monotonically increasing `version`.
- Internal save calls include the expected version; stale writes are rejected.
- Economy mutations use database transactions, row locks, and idempotency keys.
- The world server is the only writer for live gameplay state; backend APIs reject client attempts to mutate authoritative fields.

## 8. Session Lifecycle

1. **Register/login:** backend issues a short-lived access token and rotating refresh token.
2. **Character selection:** client lists characters via HTTPS; selection is not yet a gameplay spawn.
3. **Game ticket:** backend issues a one-time ticket bound to the selected character and world server.
4. **World handshake:** world server validates the ticket, loads character state, assigns a session ID and resume token.
5. **Spawn:** server places the character at a validated spawn point and sends the initial snapshot.
6. **Disconnect:** session enters a grace period (e.g. 30–60 s); the character remains in world but is marked disconnected.
7. **Reconnect:** client reconnects with the resume token and session ID; server resumes the same session if valid and within grace.
8. **Expiry:** after grace, the character is despawned and state is checkpointed.
9. **Logout:** explicit logout flushes state and revokes the game session.

Single active game session per character is enforced by default. A second login either takes over after a confirmed grace policy or is rejected; this policy is defined in Phase 3.

## 9. Map and Instance Model

- **Shared maps:** persistent zones where all eligible players coexist, with channels/shards if population exceeds a threshold.
- **Map definitions:** static data (geometry, spawn points, portals, NPC placements, monster spawn groups) under `resources/world/`.
- **Channels:** optional per-map shards; players can switch channels only through safe, validated transitions.
- **Dungeon instances:** isolated world state created per party, with entry requirements, timers, and completion records.
- **Boss encounters:** dungeon-scoped state machines, server-authoritative ability resolution, loot rights, and lockout timers.
- **Portals:** server validates destination, level, quest, party, and instance eligibility before transition.

## 10. Failure Handling

| Failure | Behavior |
|---|---|
| Client disconnect | Grace period, character remains, reconnect supported |
| Client sends malformed packet | Reject, count violation, disconnect after threshold |
| World server crash | Restart, reload last checkpoints, invalidate live sessions, clients re-login |
| Backend unavailable | World server stops accepting new sessions; existing sessions enter safe mode or disconnect with retry |
| Database unavailable | Backend returns 503; no partial commits; world server retries idempotent calls |
| Duplicate character session | Reject or take over per policy; never run two authorities for one character |
| Stale state write | Reject via version check; log conflict; reload authoritative state |
| Trade/enhancement interruption | Database transaction rolls back; item locks released |
| Chat hub disconnect | Client reconnects and resubscribes; missed messages are not replayed except system notices |

## 11. Security Summary

Full detail: `docs/architecture/SECURITY_MODEL.md`.

- Argon2id password hashing; no plaintext credentials.
- Opaque, hashed session tokens; short access lifetime; rotating refresh tokens.
- One-time game tickets validated server-to-server.
- Service-to-service authentication for internal APIs; internal endpoints not publicly exposed.
- Strict input schema validation, enum whitelists, numeric bounds, and rate limits.
- Server-authoritative economy with transactional, idempotent mutations.
- Audit logs for authentication, trades, enhancement, currency, and moderation actions.
- No secrets or credentials in the repository.

## 12. Observability

- Structured JSON logs with correlation IDs (`request_id`, `session_id`, `character_id`, `world_id`).
- Metrics: active sessions, tick duration, snapshot size, packet loss, auth failures, DB latency, trade/enhancement counts.
- Traces across client → backend and world server → backend calls.
- Audit log separated from application logs.
- Dashboards and alerts are required before public beta, not before Phase 2.

## 13. Technology Decisions

| Decision | Choice | Rationale |
|---|---|---|
| Client engine | Godot 4.8 / GDScript | Project constraint; strong 3D + networking primitives |
| World server | Headless Godot, same project | Reuse scenes/data/protocol; dedicated-server export |
| Gameplay transport | ENet UDP | Low-latency, reliable/unreliable channels |
| Social transport | WebSocket | Appropriate for chat/presence fan-out |
| Backend | Go | Simple concurrency, strong HTTP/WS ecosystem, static binaries |
| Database | PostgreSQL | Transactions, constraints, JSONB, mature tooling |
| Migrations | golang-migrate | Versioned up/down SQL, CI-friendly |
| Auth | Argon2id + opaque sessions | Memory-hard hashing; revocable server-side sessions |

## 14. Current Implementation Boundary

This document is an architecture baseline, not an implementation. As of **Phase 1 (Player Foundation)**, the repository contains a playable single-player Godot slice:

- Implemented: `CharacterBody3D` player with KayKit Knight presentation and runtime animation state machine, input handling, third-person orbit/zoom/collision camera, basic HUD, test arena, main scene integration, and multiplayer-ready authority/state separation (`PlayerInputState`, `PlayerReplicationState`, `NetworkIdAllocator`).
- Not implemented in Phase 1: online networking/transport, world server, backend, database, authentication, or server-authoritative validation.

Still not implemented anywhere in the repository:

- Accounts, auth, characters, or database migrations.
- World server processes, ENet handshake, or online gameplay networking.
- Combat, monsters, NPCs, content maps, chat, parties, guilds, quests, dungeons, or bosses.
- Deployment automation.

Those are delivered only in approved phases per `docs/development/ROADMAP.md`. Phase 2 (Backend Foundation) has not started and awaits explicit approval.

## 15. Related Documents

- `docs/architecture/PROJECT_STRUCTURE.md`
- `docs/architecture/SECURITY_MODEL.md`
- `docs/network/PROTOCOL.md`
- `docs/api/BACKEND_API.md`
- `docs/database/DATABASE_SCHEMA.md`
- `docs/gameplay/SYSTEMS_DESIGN.md`
- `docs/testing/TESTING_STRATEGY.md`
- `docs/development/ROADMAP.md`
- `docs/development/PHASE_1_PLAN.md`
- `docs/development/PHASE_2_PLAN.md`
