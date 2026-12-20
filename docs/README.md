# CHRONICLES OF ETHERIA — Documentation Index

- **Project:** Persistent 3D fantasy MMORPG inspired by Ragnarok Online, KayKit Adventurers visual style
- **Current status:** Phase 0 complete and passing; **Phase 1 (Player Foundation) implemented and verified (335/335 checks), awaiting explicit approval**; Phase 2 (Backend Foundation) planned, not started
- **Current phase gate:** Phase 1 is awaiting user approval. No Phase 2 code exists.

## Start Here

| Document | What it covers |
|---|---|
| `development/ROADMAP.md` | Phases 0–9: scope, status, exit criteria, dependencies |
| `development/PHASE_1_PLAN.md` | Phase 1 Player Foundation plan, controls, architecture, acceptance criteria, approval gate |
| `development/PHASE_1_IMPLEMENTATION_REPORT.md` | Phase 1 delivered scope, files, decisions, fixes, risks, approval request |
| `development/PHASE_2_PLAN.md` | Phase 2 Backend Foundation scope (planned, awaits approval) |
| `development/PHASE_GATES.md` | Mandatory test/report/stop process and approval record |
| `architecture/MMORPG_ARCHITECTURE.md` | Components, authority, simulation, topology |
| `architecture/PROJECT_STRUCTURE.md` | Repository layout and module boundaries |
| `architecture/SECURITY_MODEL.md` | Trust boundaries, auth, validation, anti-cheat |

## Design References

| Document | What it covers |
|---|---|
| `network/PROTOCOL.md` | ENet/WebSocket protocol, opcodes, snapshots, errors (design; begins Phase 3) |
| `api/BACKEND_API.md` | Go backend HTTP and WebSocket API contract (design; Phase 2 subset marked P2) |
| `database/DATABASE_SCHEMA.md` | PostgreSQL schema, migrations, transactions (design) |
| `gameplay/SYSTEMS_DESIGN.md` | All 22 MMORPG systems, classes, progression, authority |
| `development/CODING_STANDARDS.md` | GDScript, Go, SQL conventions |
| `testing/TESTING_STRATEGY.md` | Test layers, current evidence, multi-client harness, load/security testing |

## Phase Evidence

| Document | What it covers |
|---|---|
| `assets/ASSET_INVENTORY.md` | Verified KayKit Adventurers inventory |
| `testing/PHASE_0_TEST_REPORT.md` | Phase 0 commands, results, errors fixed, manual checks |
| `testing/PHASE_1_TEST_REPORT.md` | Phase 1 commands, 335/335 result, coverage detail, visual verification, fixes, limitations |
| `testing/screenshots/phase1_player_idle.png` | Metal Forward+ idle render |
| `testing/screenshots/phase1_player_sprint.png` | Metal Forward+ sprint render |
| `testing/screenshots/phase1_player_jump.png` | Metal Forward+ jump/fall render |

## Current Boundary

- **Implemented:** Godot 4.8 project configuration, folder architecture, KayKit Adventurers assets, Phase 0 validation; Phase 1 single-player player foundation (3D `CharacterBody3D` controller, input, third-person camera, KayKit Knight animation presentation, HUD, test arena, playable main scene, multiplayer-ready state/authority separation), scene builder, visual capture tool, Phase 1 validation suite.
- **Not implemented:** Go backend, PostgreSQL migrations, auth/sessions/characters/tickets, world server, ENet/WebSocket transport, online gameplay/networking, combat, monsters, NPCs, quests, inventory, equipment, trading, chat, parties, guilds, dungeons, deployment.
- **Next gate:** Phase 1 needs explicit user approval. After approval, the next planned phase is Phase 2 — Backend Foundation. No Phase 2 work starts automatically.
