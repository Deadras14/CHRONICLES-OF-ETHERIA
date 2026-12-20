# CHRONICLES OF ETHERIA — Phase 1 Plan: Player Foundation

- **Status:** IMPLEMENTED — all automated checks pass; awaiting explicit user approval
- **Depends on:** Phase 0 (complete and passing)
- **Goal:** Deliver the first playable single-player slice and establish a clean client architecture that can later attach to server-authoritative multiplayer.
- **Risk level:** Low–Medium (first gameplay code and runtime animation setup; no network/server dependency)
- **Evidence:** `docs/testing/PHASE_1_TEST_REPORT.md`, `docs/development/PHASE_1_IMPLEMENTATION_REPORT.md`, `tests/automated/phase1_validate.gd`

> Phase 1 is complete and verified. Phase 2 (Backend Foundation) is planned in `PHASE_2_PLAN.md` and must not start without explicit user approval.

## 1. Objective

Deliver a playable 3D character in Godot 4.8 using the KayKit Knight model with responsive movement, a third-person camera, an animated state machine, a basic HUD, and a multiplayer-ready separation of input, simulation, presentation, and replication data.

## 2. Delivered Scope

| # | Workstream | Delivered |
|---|---|---|
| 1 | Player controller | `CharacterBody3D` controller with camera-relative walk/run/sprint, jump, gravity, collision, smooth visual turning, capsule collision, and land detection |
| 2 | Input handling | WASD, Shift sprint, Space jump, mouse orbit while captured, wheel zoom, Escape release, left-click recapture, action sampling into `PlayerInputState` |
| 3 | Third-person camera | Manual orbit rig with pitch clamp, zoom clamp (2.5–9.0 m), smooth zoom, follow pivot, and world raycast collision pull-in |
| 4 | Character presentation | `Knight.glb` with runtime `AnimationTree` state machine (Idle, Walk, Run, Jump, Fall, Land), loop modes, weapon mesh selection, and scale/orientation correction |
| 5 | HUD | Name, level, class, HP bar/value, SP bar/value, control hints, signal-driven updates and value clamping |
| 6 | Test arena & main scene | Arena floor, boundary walls, pillar, crate, low wall, lighting, environment, spawn marker; main scene spawns the local player and binds HUD |
| 7 | Multiplayer-ready architecture | `NetworkIdAllocator`, `PlayerInputState`, `PlayerReplicationState`, `AuthorityMode` separation, server-input hook, remote-state interpolation, no hardcoded player IDs |
| 8 | Tooling | Deterministic scene builder and Metal Forward+ screenshot capture tool under `tools/` |
| 9 | Tests & docs | 335-check automated validation, preserved Phase 0 regression, test report, implementation report, screenshots |

## 3. Explicit Non-Goals (Untouched)

- Go backend, PostgreSQL, migrations, accounts, sessions, characters API, tickets.
- World server, ENet transport, online sessions, protocol implementation, reconnection.
- Combat, monsters, NPCs, loot, quests, inventory, equipment, trading, chat, parties, guilds.
- Multiple playable maps, progression data, audio, settings menus, character selection UI.
- Production deployment, load testing, or content balancing.

## 4. Architecture Summary

| File | Responsibility |
|---|---|
| `scripts/player/player_controller.gd` | `CharacterBody3D` simulation, authority modes, vitals/identity state, replication hooks, camera/HUD-facing API |
| `scripts/player/player_input.gd` | Device input capture, action sampling, mouse capture/release/recapture, camera orbit/zoom events |
| `scripts/player/player_input_state.gd` | Pure input command data (`move`, `sprint`, `jump`, `camera_yaw`, `sequence`) |
| `scripts/player/player_camera_rig.gd` | Third-person orbit/follow/zoom camera with raycast collision |
| `scripts/player/player_presentation.gd` | Runtime AnimationTree build, animation naming/fallbacks, loops, weapon visibility, state selection |
| `scripts/player/player_replication_state.gd` | Serialization-ready authoritative player snapshot |
| `scripts/networking/network_id_allocator.gd` | Runtime unique network ID allocation (starts at 1) |
| `scripts/ui/player_hud.gd` | Binds to player signals and updates labels/progress bars |
| `scripts/main.gd` | Main scene bootstrap: spawn local player, allocate ID, activate authority, bind HUD |

### Authority modes

| Mode | Behavior |
|---|---|
| `LOCAL_PREDICTION` | Samples local input (unless disabled for automation), simulates movement, activates camera/input; intended for the local client |
| `SERVER_SIMULATION` | Ignores device input and camera; simulates only one-shot `set_server_input()` commands; intended for future headless world server |
| `REMOTE_PRESENTATION` | Ignores device input and camera; interpolates `apply_replication_state()` targets; does not apply local gravity; intended for other players and the default state of fresh instances |

### Data flow

```
Device actions / mouse events
        │
        ▼
PlayerInput ──► PlayerInputState ──► PlayerController (_physics_process)
                                         │  move_and_slide + local prediction
                                         ├─► PlayerCameraRig (follow/orbit/collision)
                                         ├─► PlayerPresentation (AnimationTree)
                                         └─► PlayerReplicationState (future server sync)
Remote snapshots ──► apply_replication_state ──► interpolation ──► PlayerPresentation
Player signals ──► PlayerHud (identity/vitals)
```

## 5. Character and Animation Decisions

- **Model:** `assets/characters/kaykit_adventurers/Characters/gltf/Knight.glb` (41 bones, 76 animations, 1024×1024 atlas).
- **Visual transform:** model rotated 180° around Y (KayKit model faces +Z; player forward is −Z) and scaled to 0.85; root `CharacterBody3D` never rotates, only `Visual` yaw changes so camera orbit stays independent.
- **Collision:** capsule radius 0.4 m, height 2.0 m, center y = 1.0 m (feet on y = 0); player layer 2, mask 1; arena world layer 1.
- **Weapons:** show `1H_Sword` (right hand) and `Round_Shield` (left hand); hide the other five KayKit hand meshes. Head/chest attachments remain untouched.
- **AnimationTree:** built at runtime by `PlayerPresentation`; states `Idle`, `Walk`, `Run`, `Jump`, `Fall`, `Land` map to `Idle`, `Walking_A`, `Running_A`, `Jump_Start`, `Jump_Idle`, `Jump_Land`. Manual travel transitions; no auto-advance transitions.
- **Looping:** `Idle`, `Walking_A`, `Running_A`, `Jump_Idle` are set to `Animation.LOOP_LINEAR` at runtime; `Jump_Start` and `Jump_Land` remain one-shot.
- **Missing clip:** KayKit Knight has **no dedicated `Falling` clip**. The `Fall` state intentionally reuses `Jump_Idle`; this is verified and documented rather than inventing an animation. A future approved phase may add a fall blend or clip.
- **Land state:** landing triggers a short `Land` lock (0.18 s) before returning to grounded locomotion.
- **State thresholds:** speed > 4.5 m/s → Run; speed > 0.2 m/s → Walk; otherwise Idle. Airborne: positive velocity → Jump, otherwise Fall.
- **Tuning:** walk 3.2 m/s, run 6.0 m/s, acceleration 24 m/s², air control 0.35, gravity 20 m/s², jump height 1.3 m (≈7.21 m/s launch), visual turn smoothing 12/s.

## 6. Controls

| Input | Action |
|---|---|
| W / S / A / D | Camera-relative movement |
| Shift | Sprint (run speed) |
| Space | Jump when grounded |
| Mouse movement | Orbit third-person camera while captured |
| Mouse wheel | Zoom camera in/out (2.5–9.0 m) |
| Escape | Release mouse capture (keyboard movement remains active) |
| Left click | Recapture mouse after release |

## 7. Test Summary

| Check | Result |
|---|---|
| Phase 1 automated validation (`tests/automated/phase1_validate.gd`) | **335 / 335 passed**, exit 0 |
| Phase 0 regression (`tests/automated/phase0_validate.gd`) | **344 / 344 passed**, exit 0 |
| Headless import (`--import`) | Exit 0, no errors/warnings |
| Headless main boot (`--quit-after 60`) | Exit 0, no errors/warnings |
| Metal Forward+ visual captures (1280×720) | Idle, sprint, jump screenshots saved and visually verified |

Coverage sections: script parsing/loading; scenes/resources/input map; HUD binding; KayKit model/AnimationTree/weapon/orientation; movement/gravity/jump/collision; camera orbit/zoom/follow/collision; runtime input handling; multiplayer-ready architecture; main scene integration.

## 8. Known Limitations

- Single-player only: no network transport, server, authentication, or persistence.
- `Falling` clip is absent from the source pack; `Jump_Idle` is used as fallback.
- Camera collision uses world layer 1 only and does not account for future player/NPC collision layers.
- Interactive mouse/keyboard feel in a live window was not exercised by an automated hardware-input harness; event handling, action sampling, and rendering were verified separately. A manual playtest is recommended.
- Interface is a single HUD panel; there are no menus, settings, character creation, or pause UI yet.
- Test arena is placeholder geometry, not a content map.

## 9. Acceptance Criteria

- [x] Player spawns as a 3D `CharacterBody3D` with a visible KayKit model and working collision capsule.
- [x] WASD camera-relative movement, Shift sprint, Space jump, gravity, and grounded collision work.
- [x] Walk/run/jump/fall/land animation states are configured and driven by a runtime AnimationTree.
- [x] Third-person camera follows, orbits, zooms, clamps pitch/distance, and pulls in on world collision.
- [x] Mouse capture, Escape release, click recapture, wheel zoom, and action sampling are implemented.
- [x] Basic HUD displays name, level, class, HP, and SP and updates from player signals.
- [x] Unique runtime network IDs, local/remote separation, server input hook, and replication state exist without hardcoded player IDs or an online server.
- [x] Automated tests cover scripts, resources, model/animation, collision, movement, camera, input handling, and multiplayer architecture.
- [x] Phase 0 validation still passes; import and boot are clean.
- [x] Test report, implementation report, and visual captures are produced.
- [x] No Phase 2 scope was implemented.

## 10. Approval

Phase 1 is awaiting user approval. The next planned phase is **Phase 2 — Backend Foundation** (`docs/development/PHASE_2_PLAN.md`). To authorize it, reply with explicit approval (for example: **"Approve Phase 2"**).
