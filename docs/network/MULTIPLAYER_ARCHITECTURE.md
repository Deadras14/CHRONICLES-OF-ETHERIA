# CHRONICLES OF ETHERIA — Phase 2 Multiplayer Architecture & Operations Guide

- **Date:** 2026-12-20
- **Phase:** Phase 2 — Dedicated Multiplayer Network Foundation
- **Engine:** `Godot Engine v4.8.stable.official.6b1d9928d`
- **Transport:** `ENetMultiplayerPeer` (UDP, 3 channels: reliable control `ch 0`, unreliable-ordered input/snapshots `ch 1`)

## 1. Architecture Summary

- **Dedicated Authoritative Server (`scenes/server/dedicated_server.tscn` + `scripts/server/server_application.gd`):**
  - Runs headless, loads `scenes/world/player_test_arena.tscn`, and starts `NetworkManager.start_server(...)` using `ServerConfig` (CLI flags or environment variables, default `127.0.0.1:7777`).
  - Simulates all connected players in `PlayerController.AuthorityMode.SERVER_SIMULATION` (`60 Hz` physics ticks) and broadcasts world snapshots at `20 Hz` (`snapshot_rate_hz`).
- **Autoload Coordinator (`scripts/networking/network_manager.gd` — `NetworkManager`):**
  - Manages `Mode.NONE`, `Mode.SERVER`, `Mode.CLIENT`.
  - Public API: `start_server()`, `start_client()`, `stop_server()`, `stop_client()`, `is_server_running()`, `is_client_active()`, `get_status_snapshot()`.
  - Routes RPCs (`_rpc_server_hello`, `_rpc_server_player_input`, `_rpc_server_client_bye`, `_rpc_client_hello_response`, `_rpc_client_player_spawned`, `_rpc_client_player_left`, `_rpc_client_snapshot`, `_rpc_client_server_shutdown`) and guards peer-targeted RPCs with `_is_peer_connected()`.
- **Server Modules (`scripts/networking/`):**
  - `ServerHost`: manages ENet server lifecycle, pending handshake timeouts, `PlayerIdentity` allocation, `ConnectionRegistry`, `InputRateLimiter`, `PlayerInputValidator`, spawn ring placement, bounds reset, and snapshot emission.
  - `PlayerSpawner`: instantiates `res://scenes/player/player.tscn` with `SERVER_SIMULATION`, `LOCAL_PREDICTION`, or `REMOTE_PRESENTATION`.
- **Client Modules (`scripts/networking/` + `scripts/main.gd` + `scripts/ui/multiplayer_connect_panel.gd`):**
  - `ClientConnection`: connects via ENet, sends `hello` (`PROTOCOL_VERSION = "0.2"`), spawns `own_player` (`LOCAL_PREDICTION`) and remote players (`REMOTE_PRESENTATION`), reconciles local prediction against server snapshots (`apply_network_correction`), and interpolates remote players (`lerp` position + `lerp_angle` yaw).
  - `MultiplayerConnectPanel` (`F4`): development-only connection/debug panel (Address, Port, Display Name, Connect/Disconnect, live Peer ID, Network ID, Connected Players, Input/Tick counters, real errors — never fakes online status).

## 2. Authority & Security Model (Phase 2 Scope)

- **Server owns world membership:** Peers remain pending until `hello` is validated (`protocol_version == "0.2"`). Unknown or unspawned peers cannot inject inputs.
- **Input-only client protocol:** Clients send `seq`, `move_x`, `move_y`, `sprint`, `jump`, `camera_yaw` at `30 Hz`. Clients never send authoritative world coordinates.
- **Validation (`PlayerInputValidator` + `InputRateLimiter`):** Rejects non-dictionary payloads, missing fields, non-integer/stale/out-of-range `seq`, `NAN`/`INF` floats, `|move| > 1.0`, invalid types, and excessive packet rates (`60/sec` default).
- **Ownership isolation:** Remote `PlayerController` instances run in `REMOTE_PRESENTATION` with `CameraRig` and `PlayerInput` disabled, so local keyboard/mouse never controls remote characters.

### Known Security Limitations (Intentional for Phase 2)
1. No authentication ticket verification against the Go backend yet (`hello` accepts unauthenticated display names in Phase 2).
2. Unencrypted ENet UDP transport (no DTLS/encryption yet).
3. Basic speed/bounds sanity only (no lag-compensated replay, server-side collision anti-cheat auditing, or IP-level DDoS protection yet).
4. Client prediction reconciliation uses simple position error blending/snapping (`1.5m` threshold) rather than full client-side input-history re-simulation.

## 3. Running Locally on macOS (Exact Commands)

### A. Start the Dedicated Headless Server
```bash
/Applications/Godot.app/Contents/MacOS/Godot --headless --path "/Users/emerson/Documents/CHRONICLES OF ETHERIA" res://scenes/server/dedicated_server.tscn -- --bind-address=127.0.0.1 --port=7777
```

### B. Start Client 1 (Auto-Connect)
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path "/Users/emerson/Documents/CHRONICLES OF ETHERIA" res://scenes/main/main.tscn -- --server=127.0.0.1 --port=7777 --player-name=HeroA
```

### C. Start Client 2 (Auto-Connect)
```bash
/Applications/Godot.app/Contents/MacOS/Godot --path "/Users/emerson/Documents/CHRONICLES OF ETHERIA" res://scenes/main/main.tscn -- --server=127.0.0.1 --port=7777 --player-name=HeroB
```

*(Alternatively, launch `res://scenes/main/main.tscn` without flags and use the **MULTIPLAYER DEV (F4)** panel in the top-right corner to enter Address, Port, and Name and click **Connect**.)*

## 4. Asia-First Regional Readiness & Production Requirements

- Planned regions in `config/regions.example.json`: Philippines (Manila, featured), Singapore, Japan, South Korea, Hong Kong, Thailand, Indonesia, Malaysia.
- Phase 2 keeps server address and port fully configurable (`ServerConfig` / `ClientConfig` CLI & env vars) with zero hardcoded regional IPs or fake online indicators.
- **Future Production Requirements:** Go regional discovery API + signed realm tickets, DTLS/encrypted transport, server capacity/drain orchestration, and PostgreSQL persistence sync.
