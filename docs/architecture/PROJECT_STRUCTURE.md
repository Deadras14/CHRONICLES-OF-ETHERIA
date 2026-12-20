# CHRONICLES OF ETHERIA — Project Structure and Architecture Baseline

- **Date:** 2026-12-20
- **Phase status:** Phase 0 complete and passing; Phase 1 (Player Foundation) implemented and verified (335/335 checks), awaiting explicit approval; Phase 2 (Backend Foundation) planned, not started
- **Engine:** Godot 4.8.stable (GDScript, Forward+)
- **Backend:** Go (HTTP + WebSocket)
- **Database:** PostgreSQL
- **Project root:** repository root (no nested Godot project)

> This document defines the repository layout for the full persistent MMORPG. Phase 0 initialization/assets and Phase 1 single-player Player Foundation items are implemented. Everything marked **PLANNED** is an architectural reservation and must not be treated as working code.

## 1. Status Legend

| Marker | Meaning |
|---|---|
| **ACTIVE** | Implemented and validated in Phase 0 or Phase 1 |
| **PLANNED** | Directory reserved for a future approved phase; empty until then |
| **GENERATED** | Produced by Godot or tooling; not hand-edited |

## 2. Architecture at a Glance

```
┌────────────────────┐        HTTPS / WebSocket        ┌─────────────────────┐
│  Godot 4.8 client  │◄───────────────────────────────►│   Go backend API    │
│  (Windows/macOS/   │                                 │  auth, characters,  │
│   Linux, Forward+) │                                 │  social, persistence│
└─────────┬──────────┘                                 └──────────┬──────────┘
          │ ENet UDP (authoritative gameplay)                     │ SQL
          ▼                                                       ▼
┌────────────────────┐        internal HTTPS/WS        ┌─────────────────────┐
│ Godot 4.8 headless │◄───────────────────────────────►│    PostgreSQL       │
│  world server      │      service-authenticated       │  durable state      │
│  (same project)    │                                 └─────────────────────┘
└────────────────────┘
```

- **Client** sends input intents, renders predicted/interpolated state, and never authorizes gameplay outcomes.
- **World server** is the authority for movement, combat, monsters, loot, EXP, enhancement, trading, and world state.
- **Go backend** owns identity, sessions, character persistence, social data, and database transactions.
- **PostgreSQL** is the durable source of truth; the world server never connects to it directly.

## 3. Directory Tree

```
CHRONICLES OF ETHERIA/
├── project.godot                        ACTIVE   Godot 4.8 project configuration
├── addons/
│   └── ziva_agent/                      ACTIVE   Pre-existing editor extension, untouched
├── assets/                              ACTIVE   Source and extracted art
│   ├── *.zip                            ACTIVE   6 source archives, untouched
│   ├── characters/
│   │   └── kaykit_adventurers/          ACTIVE   Extracted KayKit Adventurers 1.0
│   │       ├── Assets/gltf/             ACTIVE   27 weapons/accessories + .bin + atlases
│   │       ├── Characters/gltf/         ACTIVE   5 GLB characters + textures
│   │       ├── Textures/                ACTIVE   4 source atlases
│   │       ├── LICENSE.txt              ACTIVE   CC0 1.0
│   │       └── README.txt               ACTIVE   Original pack documentation
│   ├── monsters/                        PLANNED
│   ├── npcs/                            PLANNED
│   ├── environments/                    PLANNED
│   ├── weapons/                         PLANNED
│   ├── armor/                           PLANNED   (empty; outfits baked into KayKit models)
│   ├── animations/                      PLANNED
│   ├── materials/                       PLANNED
│   ├── textures/                        PLANNED
│   ├── ui/                              PLANNED
│   └── audio/                           PLANNED
├── backend/                             PLANNED   Go HTTP/WebSocket backend (Phase 2+)
│   ├── cmd/
│   │   ├── api/                         PLANNED   API server entry point
│   │   └── migrate/                     PLANNED   Migration runner entry point
│   ├── internal/                        PLANNED   Private packages (domain modules)
│   └── pkg/                             PLANNED   Reusable public packages
├── database/                            PLANNED   PostgreSQL schema assets (Phase 2+)
│   ├── migrations/                      PLANNED   Numbered up/down migrations
│   └── seeds/                           PLANNED   Versioned static game data seeds
├── protocol/                            PLANNED   Language-neutral protocol schemas (Phase 3+)
├── config/                              PLANNED   Example configuration, never secrets
├── deploy/                              PLANNED   Local dev and deployment manifests
├── tools/                               ACTIVE   Developer automation
│   ├── build_phase1_scenes.gd           ACTIVE   Generates the four Phase 1 scenes
│   └── capture_phase1_screenshots.gd    ACTIVE   Deterministic Metal Forward+ captures
├── scenes/
│   ├── main/
│   │   └── main.tscn                    ACTIVE   Playable main scene (arena + local player + HUD)
│   ├── player/
│   │   └── player.tscn                  ACTIVE   CharacterBody3D player, model, camera, input
│   ├── world/
│   │   └── player_test_arena.tscn       ACTIVE   Placeholder movement/camera test arena
│   ├── ui/
│   │   └── player_hud.tscn              ACTIVE   Basic player HUD panel
│   ├── server/                          PLANNED   Headless world-server root scenes
│   ├── characters/                      PLANNED   Character selection/creation scenes
│   ├── npcs/                            PLANNED
│   ├── monsters/                        PLANNED
│   └── combat/                          PLANNED
├── scripts/
│   ├── main.gd                          ACTIVE   Main scene bootstrap (spawn player, bind HUD)
│   ├── player/                          ACTIVE   Player foundation (Phase 1)
│   │   ├── player_controller.gd         ACTIVE   Simulation, authority modes, vitals, replication hooks
│   │   ├── player_input.gd              ACTIVE   Input sampling, mouse capture, orbit/zoom events
│   │   ├── player_input_state.gd        ACTIVE   Pure input command state
│   │   ├── player_camera_rig.gd         ACTIVE   Orbit/follow/zoom/collision camera
│   │   ├── player_presentation.gd       ACTIVE   AnimationTree state machine + weapon visibility
│   │   └── player_replication_state.gd  ACTIVE   Serializable player snapshot
│   ├── networking/                      ACTIVE   Phase 1 runtime IDs only; protocol/transport PLANNED
│   │   └── network_id_allocator.gd      ACTIVE   Unique runtime network ID allocator (no transport)
│   ├── ui/                              ACTIVE   Phase 1 HUD only
│   │   └── player_hud.gd                ACTIVE   HUD signal binding and updates
│   ├── character/                       PLANNED   Character selection/creation client state
│   ├── camera/                          PLANNED   Additional camera modes (Phase 1 camera lives in scripts/player/)
│   ├── world/                           PLANNED
│   ├── npcs/                            PLANNED
│   ├── monsters/                        PLANNED
│   ├── combat/                          PLANNED
│   ├── inventory/                       PLANNED
│   ├── equipment/                       PLANNED
│   ├── skills/                          PLANNED
│   ├── quests/                          PLANNED
│   ├── social/                          PLANNED   Chat, party, guild client services
│   ├── server/                          PLANNED   Authoritative simulation modules
│   └── autoload/                        PLANNED   Minimal, justified singletons only
├── resources/                           PLANNED   Phase 1 uses constants; data resources arrive later
│   ├── characters/
│   ├── classes/
│   ├── items/
│   ├── weapons/
│   ├── armor/
│   ├── monsters/
│   ├── skills/
│   ├── npcs/
│   ├── quests/
│   └── world/
├── tests/
│   ├── automated/
│   │   ├── phase0_validate.gd           ACTIVE   344-check Phase 0 validation
│   │   └── phase1_validate.gd           ACTIVE   335-check Phase 1 validation
│   ├── backend/                         PLANNED   Go unit tests (Phase 2+)
│   ├── integration/                     PLANNED   Cross-service and multi-client tests
│   ├── load/                            PLANNED   HTTP/WS/ENet load scenarios
│   ├── protocol/                        PLANNED   Schema and golden-message tests
│   ├── security/                        PLANNED   Authz, replay, tamper, rate-limit tests
│   └── manual/                          PLANNED   Visual and gameplay checklists
├── docs/
│   ├── README.md                        ACTIVE   Documentation index
│   ├── architecture/
│   │   ├── PROJECT_STRUCTURE.md         ACTIVE   This file
│   │   ├── MMORPG_ARCHITECTURE.md       ACTIVE   System architecture baseline
│   │   └── SECURITY_MODEL.md            ACTIVE   Trust boundaries and validation
│   ├── api/
│   │   └── BACKEND_API.md               ACTIVE   HTTP/WebSocket API contract (design)
│   ├── network/
│   │   └── PROTOCOL.md                  ACTIVE   Game protocol (design)
│   ├── database/
│   │   └── DATABASE_SCHEMA.md           ACTIVE   Schema and migration plan
│   ├── gameplay/
│   │   └── SYSTEMS_DESIGN.md            ACTIVE   22-system design plan
│   ├── development/
│   │   ├── ROADMAP.md                   ACTIVE   Phases 0–9 and exit criteria
│   │   ├── PHASE_1_PLAN.md              ACTIVE   Phase 1 Player Foundation plan (implemented)
│   │   ├── PHASE_1_IMPLEMENTATION_REPORT.md ACTIVE Phase 1 delivery report
│   │   ├── PHASE_2_PLAN.md              ACTIVE   Phase 2 Backend Foundation plan (planned)
│   │   ├── PHASE_GATES.md               ACTIVE   Mandatory phase process
│   │   └── CODING_STANDARDS.md          ACTIVE   GDScript/Go/SQL conventions
│   ├── testing/
│   │   ├── TESTING_STRATEGY.md          ACTIVE   Test strategy and current evidence
│   │   ├── PHASE_0_TEST_REPORT.md       ACTIVE   Preserved Phase 0 results
│   │   ├── PHASE_1_TEST_REPORT.md       ACTIVE   Phase 1 commands, results, limitations
│   │   └── screenshots/                 ACTIVE   Phase 1 Metal Forward+ captures + .import
│   ├── assets/
│   │   └── ASSET_INVENTORY.md           ACTIVE   Verified Phase 0 inventory
│   └── operations/                      PLANNED   Runbooks, deployment, incident response
└── .godot/                              GENERATED Godot import cache
```

Godot generates `.uid` sidecars for scripts and `.import` sidecars for imported resources/screenshots; these are tooling artifacts. `assets/armor/` is empty because the current KayKit pack contains no separate armor meshes; outfits are baked into the character models. No duplicate folders are created.

## 4. Godot Project: Client and Dedicated Server

A **single Godot project** serves both client and world server. This avoids duplicating scenes, resources, and protocol code. The dedicated server is the same project exported with the `dedicated_server` feature and run headlessly.

Planned module boundaries:

| Module | Location | Responsibility |
|---|---|---|
| Protocol | `scripts/networking/` + `protocol/` | Message definitions, codecs, validation, versioning — **PLANNED (Phase 3+)**; only `network_id_allocator.gd` exists now |
| Transport | `scripts/networking/` | ENet connection lifecycle, reconnect, backpressure — **PLANNED (Phase 3+)** |
| Client state | `scripts/player/`, `scripts/character/`, `scripts/camera/` | Input capture, prediction, interpolation, presentation — **Phase 1 implements `scripts/player/`; the other folders are PLANNED** |
| Client UI | `scenes/ui/`, `scripts/ui/`, `scripts/social/` | Login, character select, HUD, chat, inventory UI — **Phase 1 implements only `player_hud`** |
| Server simulation | `scripts/server/`, `scenes/server/` | Tick loop, movement validation, combat, AI, spawns, instances |
| Server persistence client | `scripts/server/` | Internal HTTP client to Go backend |
| Shared game data | `resources/` | Classes, items, skills, maps, spawn definitions |

Rules:
- Client scripts must never compute authoritative damage, EXP, drops, currency, enhancement results, or inventory mutations.
- Server scripts must validate every client intent against server state, cooldowns, range, line of sight, ownership, and rate limits.
- No giant scripts: one responsibility per script; compose scenes instead of monoliths.
- Typed GDScript everywhere; avoid untyped dictionaries crossing module boundaries.

## 5. Go Backend

Planned package layout (Phase 2 — Backend Foundation — will create it; not started):

```
backend/
├── cmd/
│   ├── api/           HTTP/WS server bootstrap
│   └── migrate/       migration runner
├── internal/
│   ├── auth/          registration, login, password hashing, tokens
│   ├── sessions/      access/refresh sessions, revocation
│   ├── characters/    character CRUD and ownership
│   ├── inventory/     item instances, equipment, ledger
│   ├── guilds/        guild membership and permissions
│   ├── parties/       party lifecycle
│   ├── quests/        quest state
│   ├── trades/        atomic trade execution
│   ├── chat/          channels, moderation, WebSocket hub
│   ├── worldapi/      internal world-server endpoints
│   ├── httpapi/       public HTTP handlers, middleware
│   ├── database/      pgx pool, transactions, repositories
│   ├── config/        env-based configuration
│   └── platform/      logging, metrics, clock, IDs
└── pkg/               shared protocol types, validation helpers
```

The backend is stateless except for database state and ephemeral WebSocket connections. It scales horizontally behind a load balancer.

## 6. Data Ownership

| Data | Authoritative owner | Notes |
|---|---|---|
| Account identity, credentials | Go backend | Password hashes never leave backend |
| Sessions and game tickets | Go backend | Short-lived, revocable |
| Character identity, class, appearance | Go backend | Created through validated API |
| Character position and live state | World server (in memory) | Periodically checkpointed to backend |
| Combat outcomes, damage, EXP, drops | World server | Server RNG only |
| Inventory, equipment, currency | Backend (transactional) | World server submits validated mutations |
| Enhancement outcomes | World server + backend transaction | Server RNG; atomic material/currency consumption |
| Guilds, parties, quests | Backend | World server consumes/caches with version checks |
| Chat messages | Backend (WS hub) | Map chat published by world server |
| Monster/world state | World server | Ephemeral; durable only where designed |
| Dungeon instance state | World server | Ephemeral; completion records persisted |

## 7. Godot Configuration (Phase 0, preserved)

### Application
- `config/name` = `CHRONICLES OF ETHERIA`
- `run/main_scene` = `res://scenes/main/main.tscn`
- `config/features` = `("4.8", "Forward Plus")`
- Boot splash: solid dark color, no image

### Display
- Viewport: `1280 × 720`, resizable, windowed
- Stretch: `canvas_items`, aspect `expand`
- VSync enabled

### Rendering
- Forward+ (`forward_plus`); mobile fallback `mobile`
- MSAA 3D 2×; anisotropic filtering level 2
- Soft shadow filter quality 2
- Clear color `Color(0.05, 0.06, 0.09, 1)`

### Asset Import
- New textures: mipmaps enabled via `[importer_defaults]`
- glTF/GLB: default Godot scene importer, tangents, LODs, shadow meshes, skeleton handling

### Input Map Foundation

| Action | Binding |
|---|---|
| `move_forward` / `move_backward` / `move_left` / `move_right` | W / S / A / D |
| `jump` | Space |
| `sprint` | Shift |
| `interact` | E |
| `attack` | Left mouse |
| `toggle_inventory` | I |
| `toggle_character` | C |
| `camera_zoom_in` / `camera_zoom_out` | Wheel up / down |
| `ui_cancel` | Escape (built-in) |

Phase 0 bindings remain unchanged. Network and gameplay phases will add actions only when their systems are implemented.

## 8. Current Main Scene (Phase 1)

`scenes/main/main.tscn` is a `Node3D` named `Main` with `scripts/main.gd`. On ready it:

1. Instantiates `scenes/world/player_test_arena.tscn` under a `World` node.
2. Loads `scenes/player/player.tscn`, assigns a runtime network ID through `NetworkIdAllocator`, activates local authority, and places it at the arena's `PlayerSpawn` marker.
3. Instantiates `scenes/ui/player_hud.tscn`, binds it to the local player's vitals/identity signals, and adds it to a `CanvasLayer`.

Phase 0's minimal empty boot scene was replaced by this playable Phase 1 main scene. No online, persistence, or combat logic runs here.

## 9. Runtime Environments

| Environment | Client | World server | Backend | Database |
|---|---|---|---|---|
| Local dev | Godot editor | `godot --headless` | `go run ./cmd/api` | Docker PostgreSQL |
| Integration test | Headless Godot test clients | Headless Godot server | Test process | Ephemeral PostgreSQL |
| Production | Exported Godot client | Dedicated server containers | Stateless containers | Managed PostgreSQL + backups |

No credentials are committed. All secrets come from environment variables or a secret manager.

## 10. Documentation Map

| Document | Purpose |
|---|---|
| `docs/architecture/MMORPG_ARCHITECTURE.md` | Components, authority, simulation, scaling |
| `docs/architecture/SECURITY_MODEL.md` | Threat model, trust boundaries, validation |
| `docs/network/PROTOCOL.md` | Game transport, messages, snapshots, errors |
| `docs/api/BACKEND_API.md` | HTTP/WebSocket API design |
| `docs/database/DATABASE_SCHEMA.md` | Schema, migrations, transactions |
| `docs/gameplay/SYSTEMS_DESIGN.md` | All 22 MMORPG systems and authority |
| `docs/development/ROADMAP.md` | Phases 0–9, status, and exit criteria |
| `docs/development/PHASE_1_PLAN.md` | Phase 1 Player Foundation plan and acceptance criteria |
| `docs/development/PHASE_1_IMPLEMENTATION_REPORT.md` | Phase 1 delivered scope, files, decisions, fixes, risks |
| `docs/development/PHASE_2_PLAN.md` | Phase 2 Backend Foundation scope (planned, awaits approval) |
| `docs/development/PHASE_GATES.md` | Mandatory test/report/stop process |
| `docs/development/CODING_STANDARDS.md` | GDScript, Go, SQL conventions |
| `docs/testing/TESTING_STRATEGY.md` | Automated, integration, load, security tests |
| `docs/assets/ASSET_INVENTORY.md` | Verified KayKit asset inventory |
| `docs/testing/PHASE_0_TEST_REPORT.md` | Preserved Phase 0 test evidence |
| `docs/testing/PHASE_1_TEST_REPORT.md` | Phase 1 test evidence, visual verification, limitations |

## 11. Current Boundary

Phase 0 is complete and passing. Phase 1 (Player Foundation) is implemented and verified: single-player controller, input, third-person camera, KayKit Knight presentation, basic HUD, test arena, playable main scene, scene/capture tools, and Phase 1 validation (335/335; Phase 0 regression 344/344). **No Phase 2 (Backend Foundation) code exists.** Phase 2 must not begin until the user explicitly approves `docs/development/PHASE_2_PLAN.md`.
