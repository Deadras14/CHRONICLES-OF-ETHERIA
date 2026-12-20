# CHRONICLES OF ETHERIA — Development Roadmap

- **Status:** Phase 0 complete; Phase 1 (Player Foundation) implemented with all tests passing and awaiting explicit approval; Phase 2 (Backend Foundation) planned, not started.
- **PvP status:** PvP is a mandatory core feature. It is scheduled as dedicated **Phases 8–13**, after the Phase 7 gate confirms that core multiplayer, character, combat, skill, item, party/guild, and content systems are stable. Hardening and content/launch move to Phases 14–15. **No PvP code has been implemented.**
- **Rule:** Every phase implements only its assigned scope, runs tests, produces a report, and stops for approval.
- **PvP rule:** PvP modes are not merged into one phase. Each PvP phase has its own scope, server-authority requirements, tests, exit criteria, and approval gate. No PvP phase starts automatically.

## Phase Summary

| Phase | Name | Status | Primary outcome |
|---|---|---|---|
| 0 | Project initialization and asset setup | **COMPLETE / PASSED** | Godot 4.8 project, folder architecture, KayKit assets validated |
| 1 | Player foundation: playable character, camera, HUD | **IMPLEMENTED — AWAITING APPROVAL** | 3D CharacterBody3D player, KayKit Knight model/animation states, third-person camera, basic HUD, test arena, multiplayer-ready code structure |
| 2 | Backend foundation: auth, sessions, characters | **PLANNED — awaiting approval** | Go API + PostgreSQL + auth + character APIs + game tickets |
| 3 | World server and client connectivity | Not started | ENet handshake, spawn/despawn, authoritative movement, reconnect |
| 4 | Combat, monsters, and progression | Not started | Server-authoritative combat, AI, respawn, loot, EXP/job, skills |
| 5 | Inventory, equipment, enhancement, trading | Not started | Persistent items, equipment, enhancement, atomic trading, currency ledger |
| 6 | Chat, parties, and guilds | Not started | Global/map/party/guild/PM chat, party and guild systems |
| 7 | NPCs, quests, dungeons, bosses | Not started | NPC interaction, quests, dungeon instances, boss encounters |
| 8 | PvP foundation and 1v1 duels | Not started — PvP track begins after Phase 7 | Server-authoritative PvP ruleset, 1v1 duels, combat validation, match-result persistence, PvP balance baseline |
| 9 | Ranked team arenas: 2v2 and 3v3 | Not started | Arena matchmaking, ratings, seasons, leaderboards, rewards, match history, win/loss stats |
| 10 | Guild vs Guild | Not started | Guild battle registration, GvG matches, guild rankings, guild rewards |
| 11 | Battlegrounds | Not started | Queued instanced objective PvP, larger teams, battleground rewards/ranking |
| 12 | Castle Siege | Not started | Scheduled multi-guild castle siege, persistent castle ownership, siege rewards/rankings |
| 13 | Open-world PvP zones (optional) | Not started — feature-flagged | Optional opt-in PvP zones with server-authoritative rules and safeguards |
| 14 | Hardening and production readiness | Not started | Load, security/competitive integrity, observability, deployment, backups (was Phase 8) |
| 15 | Content, beta, and launch readiness | Not started | Maps, PvP content/seasons, classes, balance, beta operations (was Phase 9) |

## Phase 0 — Project Initialization and Asset Setup (COMPLETE)

**Delivered:**
- Godot 4.8 project at repository root, Forward+ renderer, 1280×720, input map foundation.
- Full folder architecture.
- KayKit Adventurers extracted to `assets/characters/kaykit_adventurers/` (5 characters, 27 accessories, 4 atlases, 76 animations per character).
- Asset inventory and validation: 344/344 automated checks passed.
- Documentation: `ASSET_INVENTORY.md`, `PROJECT_STRUCTURE.md`, `PHASE_0_TEST_REPORT.md`.

**Evidence:** `tests/automated/phase0_validate.gd`, `docs/testing/PHASE_0_TEST_REPORT.md`.

**Gate:** Passed. Results preserved; do not regress.

## Phase 1 — Player Foundation: Playable Character, Camera, HUD (IMPLEMENTED)

**Goal:** Deliver the first playable single-player slice of the game while establishing clean boundaries for later server-authoritative multiplayer.

**Delivered (detailed in `PHASE_1_PLAN.md`):**
- `PlayerController` (`CharacterBody3D`): camera-relative walk/run, sprint, jump, gravity, collision, smooth visual turning, one-shot server-input and remote-state hooks.
- `PlayerInput` / `PlayerInputState`: WASD, Shift sprint, Space jump, captured-mouse orbit, wheel zoom, Escape release, left-click recapture.
- `PlayerCameraRig`: third-person follow, orbit, pitch clamp, zoom clamp, and raycast camera collision.
- `PlayerPresentation`: Knight.glb integration, runtime AnimationTree state machine (Idle, Walk, Run, Jump, Fall, Land), loop-mode setup, Jump_Idle fallback for the missing Falling clip, and weapon mesh selection (1H_Sword + Round_Shield).
- `PlayerHud`: player name, level, class, HP bar/value, SP bar/value, control hints, signal-driven updates.
- `NetworkIdAllocator`, `PlayerReplicationState`, and `AuthorityMode` separation (`LOCAL_PREDICTION`, `SERVER_SIMULATION`, `REMOTE_PRESENTATION`); no online transport or server implemented.
- Player test arena (`scenes/world/player_test_arena.tscn`) and playable main scene (`scenes/main/main.tscn`).
- Automated validation: 335/335 Phase 1 checks passed; Phase 0 remains 344/344; headless import and boot clean.
- Deterministic Metal Forward+ screenshots captured in `docs/testing/screenshots/`.

**Evidence:** `tests/automated/phase1_validate.gd`, `docs/testing/PHASE_1_TEST_REPORT.md`, `docs/development/PHASE_1_IMPLEMENTATION_REPORT.md`.

**Explicitly out of scope:** backend, database, online transport/world server, combat, monsters, NPCs, quests, inventory, chat, guilds, content maps, PvP.

**Gate:** Implementation and verification complete. **Awaiting explicit user approval before Phase 2 starts.**

## Phase 2 — Backend Foundation: Auth, Sessions, Characters (PLANNED)

**Goal:** Establish the secure, tested persistence and identity layer required before any networked gameplay.

**Scope (detailed in `PHASE_2_PLAN.md`):**
- Go backend scaffolding, config, health checks, structured logging.
- Local PostgreSQL via container, migration framework, initial schema.
- Registration, login, refresh, logout, current account.
- Character list/create/get with ownership and validation.
- One-time game ticket issuance and internal ticket validation/resume endpoints.
- API contract documentation and OpenAPI spec for implemented endpoints.
- Automated unit/integration/security/contract tests and CI script.

**Explicitly out of scope:** world server, ENet, online movement/networking, combat, inventory, chat, guilds, quests, content maps, PvP. (The Phase 1 single-player player foundation is already delivered and must remain green.)

**Exit criteria:** All Phase 2 tests pass; migration up/down/up verified; no secrets in repo; Phase 0 and Phase 1 validations still pass; report produced; approval requested.

## Phase 3 — World Server and Client Connectivity

**Goal:** Two or more clients connect to a headless authoritative world server, select persistent characters, spawn/despawn, move with server validation, and reconnect.

**Scope:**
- Shared Godot project dedicated-server configuration and headless export.
- Protocol v0.1 implementation: handshake, session, spawn/despawn, input, snapshots, ping, errors.
- World server tick loop, spatial grid, interest management, snapshot budget.
- Single shared test map (placeholder geometry is sufficient).
- Server-authoritative movement validation with client prediction/reconciliation integrated with the Phase 1 player foundation.
- Reconnection grace window and resume tokens; duplicate-session policy.
- World server → backend internal client for ticket validation, character load, checkpoint save.
- Multi-client automated integration harness (headless Godot clients).

**Out of scope:** Combat, monsters, loot, inventory, chat, guilds, quests, real content maps, PvP.

**Exit criteria:** Two headless clients see each other move; tampered movement rejected; reconnect works; persistence checkpoint verified; load smoke test; report; approval.

## Phase 4 — Combat, Monsters, and Progression

**Goal:** Server-authoritative combat against monsters with AI, respawn, loot, EXP, job progression, and the shared skill/status engine that PvP will reuse.

**Scope:**
- Combat intent validation (range, LOS, cooldown, cast, resource, weapon/class, target state).
- Server-authoritative skill execution, hit/damage calculation, cooldowns, SP costs, buffs/debuffs, status effects, death, and respawn.
- Monster templates and spawn groups; AI state machines; pathfinding/leash; respawn.
- Server loot rolls and loot rights; EXP/job EXP; level-up; skill points/stat points.
- Basic class skill data for the six classes.
- Economy/progress internal APIs and transactional persistence.
- Combat/simulation tests and anti-cheat validation tests.

**Out of scope:** Player trading, enhancement, guilds, chat, quests, dungeons, PvP.

**Exit criteria:** Automated kill→loot→EXP→persist test; tampered damage/cooldown/range rejected; AI/respawn tests; skill/status synchronization tests; report; approval.

## Phase 5 — Inventory, Equipment, Enhancement, Trading

**Goal:** Persistent item system with server-validated mutations and economy integrity, including the reward/currency ledger PvP rewards will use.

**Scope:**
- Item templates/instances, inventory, equipment slots, bind/stack rules.
- Consumable use, equip/unequip, drop/pickup, capacity checks.
- Enhancement NPC/flow with server RNG, atomic consumption, logs.
- Two-party trading with locks, confirmation, atomic commit, anti-dupe.
- Currency wallet + ledgers + reconciliation checks.
- Client inventory/equipment UI (read + intent actions).
- Concurrency/idempotency tests and economy audit tests.

**Exit criteria:** Duplication/tamper tests fail safely; trade concurrency tests pass; ledger reconciles; report; approval.

## Phase 6 — Chat, Parties, and Guilds

**Goal:** Complete social layer with real-time chat and persistent party/guild structures required for team queues, GvG registration, and guild rankings.

**Scope:**
- Backend WebSocket hub: auth, subscriptions, rate limits, moderation hooks.
- Global/map/party/guild chat, private messaging, system notices.
- Party create/invite/accept/leave/kick/disband, max size, leader rules.
- Guild create/invite/kick/promote/demote/disband/transfer, permission matrix.
- Presence and social events; world server sync.
- Chat/social UI in Godot client.
- Abuse/rate-limit/moderation tests, authorization matrix tests.

**Exit criteria:** Cross-channel authorization tests pass; guild permission matrix enforced; chat load test; report; approval.

## Phase 7 — NPCs, Quests, Dungeons, Bosses

**Goal:** PvE content framework and instanced encounters; establishes the content and instance infrastructure that PvP arenas, battlegrounds, and sieges build on.

**Scope:**
- NPC templates/placements, interaction/dialogue, shops/services as designed.
- Quest templates, accept/progress/turn-in, rewards transactionally persisted.
- Dungeon templates, entry validation, isolated instances, timers, lockouts.
- Boss state machines, phases, abilities, loot rights.
- Client UI for quests/dialogue/instance flow.
- End-to-end quest and dungeon integration tests.

**Exit criteria:** Quest lifecycle and instance lifecycle tests pass; lockout/reward transaction tests pass; report; approval.

---

## PvP Track Overview (Phases 8–13)

PvP is a mandatory core feature of CHRONICLES OF ETHERIA. It is scheduled after the core multiplayer, character, combat, skill, item, party/guild, and content foundations are stable.

### PvP Entry Gate

No PvP phase may start until:

- Phases 2–7 are complete, approved, and passing (authentication/characters, world server/connectivity, combat/skills, inventory/currency, parties/guilds, content/instances), with all prior phase suites green.
- The Phase 4 combat/skill/status engine is stable and reusable with a PvP ruleset profile.
- Reward, currency, and item persistence from Phase 5 is transactional and idempotent.
- Party/guild membership and permission checks from Phase 6 are enforced server-side.
- The user explicitly approves the specific PvP phase.

### Non-Negotiable PvP Authority Rules

The client sends **intents only** (movement, target selection, skill use, queue/registration, forfeit). The authoritative game server decides all outcomes:

- **Damage/healing dealt:** server computes from server-side stats, skill data, PvP ruleset modifiers, buffs/debuffs, and validated state. Client-supplied damage numbers are rejected.
- **Skill hit/success:** server validates range, line of sight, facing, target validity, cast time, cooldown, SP cost, silence/stun/root/dead state, and match phase before applying any hit, miss, resist, or critical result.
- **PvP rewards:** server determines eligibility and grant amounts; rewards are committed transactionally with idempotency keys. Clients cannot claim or construct reward results.
- **Match results:** server owns the match state machine (queue → warmup → live → overtime/end → settled → closed), winner/draw/forfeit, timers, and scores.
- **Ranking points / ratings / season points:** server computes deltas from settled match results; clients receive read-only views. Rating/leaderboard updates are server-side, transactional, and exactly-once.
- **Validation and anti-abuse:** match ID, roster, team/guild membership, level bracket, zone/PvP flags, duplicate queue/registration, replay/idempotency, rate limits, and anti-collusion/win-trading controls are server-enforced.

### Shared PvP Services

These capabilities are delivered incrementally across dedicated phases, not all at once:

| Capability | Delivered in |
|---|---|
| Server-authoritative PvP combat ruleset, targeting, HP/SP, cooldowns, buffs/debuffs, status effects, death/respawn | Phase 8 |
| 1v1 player duels | Phase 8 |
| PvP-specific balancing profile and data | Phase 8 (baseline), refined in Phases 9–13 and 15 |
| Match result, win/loss stats, match history foundation, idempotent persistence | Phase 8 (foundation), expanded in Phases 9–11 |
| Matchmaking (arena/team) | Phase 9 |
| Arena rating/ranking, seasonal leaderboard, PvP rewards | Phase 9 |
| Guild battle registration, Guild vs Guild, guild rankings, guild rewards | Phase 10 |
| Battleground queues, objectives, rewards, ranking contribution, history | Phase 11 |
| Castle Siege registration, ownership, rewards, ranking contribution | Phase 12 |
| Open-world PvP zones (optional, feature-flagged) | Phase 13 |
| Competitive integrity/anti-collusion, season rollover, PvP load/security sign-off | Phase 14 |

### Mandatory PvP Testing Matrix

Every PvP phase must run the applicable rows plus its own phase-specific tests. A phase report must show actual commands, results, failures found/fixed, and remaining limitations.

| Test requirement | Primary phases |
|---|---|
| Two-player duels (challenge, accept, combat, result, persistence) | 8 |
| Multiple players in arenas (2v2, 3v3) | 9 (also 10–12) |
| Simultaneous attacks and cooldown/resource contention | 8, 9, 11, 12 |
| Skill synchronization (client prediction/presentation vs server result, status/cooldown sync) | 8, 9, 11, 12 |
| Disconnect during battle (forfeit/timeout/reconnect cleanup, no false rewards) | 8–13 |
| Invalid combat requests (out-of-range, dead target, wrong team, cooldown/resource bypass, forged damage/result/reward, duplicate idempotency keys) | 8–13 |
| Match completion, reward calculation, and exactly-once reward persistence | 8–12 |
| PvP result/rating/ranking persistence and transaction rollback safety | 8–12 |
| Guild registration, roster lock, permissions, GvG settlement/guild ranking | 10 |
| Battleground objectives, queue/rejoin, reward caps | 11 |
| Siege scheduling, ownership persistence, restart/crash recovery, large-scale settlement | 12 |
| Open-world PvP zone flags/safe zones/opt-in/anti-farm (if enabled) | 13 |
| Anti-collusion/win-trading, rating/reward exploit, full PvP load/soak, season rollover | 14 |
| PvP balance, season content, beta regression | 15 |

## Phase 8 — PvP Foundation and 1v1 Duels

**Goal:** Establish the server-authoritative PvP combat foundation and ship consensual 1v1 player duels with persistent results and win/loss statistics.

**Scope:**
- **PvP ruleset profile** over the Phase 4 combat/skill/status engine: PvP-specific damage/healing/CC scaling, diminishing returns, level brackets, item/consumable restrictions, cooldowns, buffs/debuffs, death, and respawn.
- **Player targeting and skill execution:** server-validated target selection, hit/miss/resist/crit, HP/SP, skill cooldowns, status effects, and death/respawn. Clients send intents and render server results.
- **1v1 duel flow:** challenge/accept/decline/cancel, mutual consent, eligibility checks (not dead, not in combat/instance conflict, not self), countdown, duel area/bounds, forfeit, timeout/draw.
- **Duel result handling:** server commits winner/loser/draw, duration, damage/healing/CC statistics; no PvE loot/EXP loss; clean return to pre-duel state.
- **Persistence foundation:** match/duel records, participants, result settlement, win/loss statistics, match history foundation, and server-generated match IDs with idempotent settlement.
- **Reward hook:** server-decided duel reward eligibility (if enabled) recorded through the Phase 5 ledger; full ranked/season rewards arrive in Phase 9.
- **PvP balancing baseline:** server-side configurable PvP modifiers and combat logging for balance review.
- **Security:** reject client-supplied damage/result/reward, self/duplicate/invalid challenges, forged or stale skill intents, out-of-range targets, rate-limit abuse; settle each duel exactly once.

**Out of scope:** 2v2/3v3 arenas, matchmaking, rating, seasons, leaderboards, GvG, battlegrounds, castle siege, open-world PvP zones.

**Exit criteria:** Two headless clients complete a duel through challenge→accept→combat→death→result→persisted history; simultaneous attack/cooldown/status tests pass; skill synchronization verified; disconnect during duel handled without false rewards; invalid combat/result requests rejected; reward/result idempotency and persistence tests pass; Phase 0–7 regressions remain green; report; approval.

## Phase 9 — Ranked Team Arenas: 2v2 and 3v3

**Goal:** Deliver matchmade, ranked 2v2 and 3v3 instanced arena play with ratings, seasons, rewards, leaderboards, match history, and win/loss statistics.

**Scope:**
- **Arena modes:** 2v2 and 3v3 queues, solo and permitted party/premade entry, composition validation, matchmade teams or team registration as designed, warmup/countdown/live/overtime/end state machine.
- **Matchmaking:** server-side queue with rating/team-size/latency buckets, expanding search, cancellation, duplicate-queue prevention, and team-integrity checks.
- **Arena rating/ranking:** per-mode ratings computed on the server from settled results (rating algorithm selected and documented before implementation); placement/decay rules if approved; ranking tiers derived server-side.
- **Seasons and leaderboards:** season definition/start/end, soft reset, seasonal leaderboard per mode, rank/tier snapshots, season reward eligibility and idempotent distribution.
- **PvP rewards:** win/loss/participation rewards and season rewards (currency/items/cosmetics) via the Phase 5 ledger, with daily/weekly caps and exactly-once settlement.
- **Match history and statistics:** per-character/per-mode match history, win/loss/draw counts, rating history, damage/healing/objective stats; API and client UI for queue, scoreboard, history, and season leaderboard.
- **Disconnect/reconnect/abandonment:** grace window, reconnect/rejoin policy, forfeit/leaver penalties, AFK detection, and no rewards for unplayed/abandoned matches.
- **Security:** server-only result/rating/reward decisions; roster/team validation; replay/idempotency; queue manipulation and rating tampering rejection.

**Out of scope:** GvG, battlegrounds, castle siege, open-world PvP zones, new item/currency systems.

**Exit criteria:** Full 2v2 and 3v3 headless multi-client matches complete; simultaneous skills/status and synchronization tests pass; disconnect/reconnect/abandon cases settle correctly; invalid queue/combat/reward requests rejected; rating/leaderboard/reward/result persistence and rollback/idempotency tests pass; season rollover test passes; load smoke for concurrent arena matches; report; approval.

## Phase 10 — Guild vs Guild

**Goal:** Deliver registered, scheduled Guild vs Guild battles with guild rankings, guild rewards, and persistent history.

**Scope:**
- **Guild battle registration:** leader/officer permissions via the Phase 6 guild matrix, eligibility (guild level/roster size), registration windows, roster submission and lock, substitutes if approved, cancellation, and no-show handling.
- **Pairing and scheduling:** server-side pairing/seedings for GvG, scheduled match windows, match preparation, and opponent visibility rules.
- **GvG match ruleset:** team size, win conditions/time limit/score rules, respawn rules, PvP ruleset profile, dedicated/controlled battle instance.
- **Guild rankings:** guild GvG rating/points computed from settled results, seasonal guild leaderboard, guild match history and statistics.
- **Guild rewards:** guild currency/points/items/cosmetics with server-defined distribution rules, ledger-backed and exactly-once; no client-claimed match rewards.
- **Disconnect/no-show/forfeit:** server-timed outcomes, roster substitutions, penalties, and settlement cleanup.
- **Security:** validate guild membership/rank at registration and match start, roster locks, anti-collusion and win-trading detection, idempotent guild settlement.

**Out of scope:** Battlegrounds, castle siege ownership, open-world PvP zones.

**Exit criteria:** Registration/permission/roster-lock tests pass; multi-player GvG match completes through settlement; no-show/disconnect/forfeit tests pass; guild ranking/reward/history persistence and duplicate-settlement tests pass; unauthorized registration or client-supplied results rejected; report; approval.

## Phase 11 — Battlegrounds

**Goal:** Deliver queued instanced objective-based PvP for larger teams with rewards, ranking contribution, and reconnect support.

**Scope:**
- **Battleground definitions:** data-driven battleground modes/objectives (for example capture/control/score objectives), team sizes, time limits, respawn rules, and win/mercy rules as designed.
- **Queue and matchmaking:** solo/party/guild queue rules, team size balancing, matchmaking buckets, queue cancellation, duplicate prevention, and instance allocation.
- **Server-authoritative objectives:** objective capture/progress/score/timers, respawn waves, sudden death/mercy, and match state machine; clients receive state and render UI only.
- **Match flow:** warmup/countdown/live/end/settlement, backfill/replacement policy if approved, reconnect/rejoin within grace, leaver penalties, AFK detection.
- **Rewards and rankings:** win/loss/participation rewards with caps via the Phase 5 ledger; contribution to arena/PvP ranking or a dedicated battleground ranking; match history/statistics.
- **Client UI:** queue status, scoreboard, objective state, respawn timer, match results.
- **Security:** reject forged objective/score/skill/reward intents; validate team/roster/phase; settle once; rate limits for large fights.

**Out of scope:** Castle Siege, open-world PvP zones, new progression systems.

**Exit criteria:** Headless multi-client battleground completes with objective scoring; simultaneous abilities/objective contention and skill synchronization tests pass; disconnect/reconnect/leaver cases handled; invalid intents rejected; reward caps/idempotency/result persistence tests pass; load smoke for a full battleground; report; approval.

## Phase 12 — Castle Siege

**Goal:** Deliver scheduled large-scale guild castle sieges with persistent castle ownership, siege rewards, and guild ranking impact.

**Scope:**
- **Castle definitions and schedule:** castle data, siege windows, registration/eligibility, attacker/defender roles, roster locks, and pairing/alliance rules only if approved by design.
- **Siege instance and objectives:** dedicated siege instance/shard handling, castle objectives (for example capture points, structures/gates, keeper/treasure as designed), respawn waves, timers, and win conditions.
- **Server-authoritative siege mechanics:** structures/objectives, damage/ownership transitions, timers, scores, and end-of-siege settlement are server-owned.
- **Persistent ownership and benefits:** castle owner persistence, server-defined occupation benefits, reward distribution, and guild ranking contribution; crash/restart recovery for live sieges.
- **Scale and operations:** instance/shard capacity, interest management and snapshot budgets for large fights, reconnect during siege, no-show/forfeit handling.
- **Rewards:** participating guild and character rewards via the Phase 5 ledger, server-defined and exactly-once; guild ranking updates from settled sieges.
- **Security:** validate registration/roles/roster/phases, reject forged objective/ownership/reward/result claims, anti-collusion, replay/idempotency, rate limits.

**Out of scope:** Open-world PvP zones, redesign of guild or arena systems.

**Exit criteria:** Scheduled registration and multi-guild siege flow pass end-to-end in headless multi-client tests; simultaneous combat/objective contention and skill synchronization tests pass; disconnect/reconnect/restart recovery preserves or safely voids siege state; ownership/reward/ranking persistence and duplicate-settlement tests pass; invalid registration/intents rejected; large-scale load smoke; report; approval.

## Phase 13 — Open-World PvP Zones (Optional, Feature-Flagged)

**Goal:** Provide optional open-world PvP in designated contested zones without affecting safe areas, controlled by server configuration and a feature flag.

**Scope:**
- **Zone rules and flags:** PvP-enabled zones, safe zones/towns, opt-in/consent rules if approved, level brackets, and server-side zone configuration; disabled by default until enabled.
- **Server-authoritative open-world PvP:** reuse the Phase 8 PvP ruleset and Phase 4 combat engine; server validates targets, flags, range, LOS, cooldowns, resources, status, death, respawn, and kill/assist credit.
- **Death/respawn rules:** server-configurable respawn and penalties (default: no equipment/item loss); spawn protection/safe zones; anti-spawn-camping safeguards.
- **Statistics and rewards:** server-validated kill/assist stats and optional rewards with diminishing returns/anti-farming; no rewards for invalid, duplicate, or self-farmed kills.
- **Safeguards:** anti-griefing controls, guards/safe-zone enforcement, combat-flag visibility, feature-flag kill switch, telemetry for abuse detection.
- **Security:** reject client-supplied damage/kill/reward claims, cross-zone flag exploits, and rate-limit abuse.

**Out of scope:** Castle Siege, arena/ranked changes, full faction or bounty systems unless separately approved.

**Exit criteria:** Feature-flag on/off behavior verified; zone boundary/safe-zone/opt-in tests pass; invalid combat/kill/reward requests rejected; disconnect/death/respawn and anti-farm tests pass; stats persistence verified; regression tests for PvE/safe zones; report; approval. If this optional phase is skipped, all mandatory PvP phases 8–12 still proceed to Phase 14.

## Phase 14 — Hardening and Production Readiness

**Goal:** Make the game safe and operable under real load, including competitive PvP integrity. (Shifted from prior Phase 8.)

**Scope:**
- Full security review against `SECURITY_MODEL.md`, including PvP threat model.
- PvP competitive-integrity audit: anti-collusion/win trading, rating/reward/season exploits, match settlement, disconnect abuse, open-world PvP abuse (if enabled).
- Load tests: HTTP/WS/ENet with many simulated clients; tick/snapshot budgets; arenas, battlegrounds, castle sieges, and season rollover drills.
- Observability: metrics, logs, traces, dashboards, alerts (including PvP settlement/rating/reward monitors).
- Deployment manifests, secret management, TLS, backups, restore drills.
- Database performance/index review, retention jobs, reconciliation jobs.
- Failure injection and recovery drills, including siege/restart recovery.
- Bug/exploit triage and fixes.

**Exit criteria:** Load targets met including PvP modes; restore drill passes; no open critical security or competitive-integrity findings; report; approval.

## Phase 15 — Content, Beta, and Launch Readiness

**Goal:** Populate the world and prepare launch, including PvP content, seasons, and balance. (Shifted from prior Phase 9.)

**Scope:**
- Additional maps/environments, monsters, NPCs, items, quests, dungeons, bosses.
- PvP content: arena maps, battleground maps, castle siege map(s), seasonal reward content, PvP-specific balance pass, open-world PvP zone rollout if enabled.
- Remaining art/audio/UI polish; class balance pass.
- Closed beta operations including PvP seasons, feedback triage, live-ops tooling.
- Launch checklist, rollback plan, community/support processes.

**Exit criteria:** Beta stability and feedback thresholds met, including PvP modes; launch checklist signed off; approval.

## Phase Gate Process

Every phase follows `docs/development/PHASE_GATES.md`:

1. Implement only assigned scope.
2. Run automated tests and Godot validation.
3. Fix errors and repeat failed tests.
4. Produce a complete development report.
5. Stop and wait for explicit user approval.

## Dependencies and Critical Path

```
Phase 0 (init/assets) ─► Phase 1 (player foundation) ─► Phase 2 (backend/auth)
                                                              │
                                                              ▼
                                                     Phase 3 (world/connectivity)
                                                        ├─► Phase 4 (combat/skills) ─► Phase 5 (items/currency) ─┐
                                                        └─► Phase 6 (social/guilds) ───────────────────────────┴─► Phase 7 (content/instances)
                                                                                                                     │
                                                                                                                     ▼
                                                                                          PvP TRACK (mandatory, starts only after Phase 7 gate + approval)
                                                                                          │
                                                                                          ├─► Phase 8 — PvP Foundation + 1v1 Duels
                                                                                          │      ├─► Phase 9 — Team Arenas (2v2 / 3v3)
                                                                                          │      │      └─► Phase 11 — Battlegrounds
                                                                                          │      ├─► Phase 10 — Guild vs Guild
                                                                                          │      │      └─► Phase 12 — Castle Siege (also uses Phase 11 instance/objective infrastructure)
                                                                                          │      └─► Phase 13 — Open-World PvP Zones (optional, feature-flagged)
                                                                                          │
                                                                                          ▼
                                                                                Phase 14 — Hardening & Production Readiness
                                                                                          │
                                                                                          ▼
                                                                                Phase 15 — Content, Beta, Launch Readiness
```

- **Core stability gate:** Phases 3–7 must be complete, approved, and passing before Phase 8 starts. Core multiplayer, character, combat, skill, item/currency, party/guild, and instance/content systems must be stable; Phase 4's combat/skill/status engine must support a PvP ruleset profile.
- **PvP sequencing:** Phase 9 depends on Phase 8 (and the shared matchmaking/reward foundations it introduces). Phase 10 depends on Phase 8 and Phase 6 guilds. Phase 11 depends on Phase 8 and the queue/reward/rating infrastructure from Phase 9. Phase 12 depends on Phase 10 guild registration/rankings and Phase 11 instance/objective infrastructure. Phase 13 depends on Phase 8 and is optional. Phase 14 requires all approved PvP phases (8–12 mandatory; 13 if enabled).
- **Execution order:** phases proceed sequentially unless the user explicitly approves a different order. Phase 8 is not authorized by this roadmap update.

Phase 1 is implemented and verified and still awaits explicit approval. Phase 2 must not begin without explicit user approval. **No PvP phase has started or been approved.**
