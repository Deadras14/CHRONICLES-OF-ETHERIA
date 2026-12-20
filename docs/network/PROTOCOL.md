# CHRONICLES OF ETHERIA — Game Protocol (Design Baseline v0.1)

- **Status:** Design baseline for approval; not implemented
- **Transport:** ENet over UDP for gameplay; WebSocket for chat/social; HTTPS for account/character APIs
- **Encoding:** UTF-8 JSON control messages initially; packed binary snapshots later
- **Authority:** The world server is authoritative; clients send intents only

> Field names, opcode values, and exact schemas are provisional until Phase 3 implements the protocol. Any change requires a protocol version bump and updated contract tests.

## 1. Design Principles

1. Client messages are **intents**, never trusted outcomes.
2. Every message is versioned, size-limited, and validated.
3. Reliable delivery is used for state-changing events; unreliable delivery for transient movement/snapshots.
4. The server never blocks the tick loop on a slow client; excess data is dropped.
5. Unknown optional fields are ignored; unknown required opcodes are rejected.
6. Snapshots are interest-filtered; clients never receive the whole world.

## 2. Transport and Channels

### ENet gameplay connection

| Channel | Reliability | Use |
|---|---|---|
| 0 — Control | Reliable ordered | Handshake, session, character selection, errors |
| 1 — Movement | Unreliable sequenced | Movement input, acknowledgements |
| 2 — Snapshots | Unreliable sequenced | World state snapshots, spawn/despawn |
| 3 — Events | Reliable ordered | Combat events, inventory updates, chat events |
| 4 — Bulk | Reliable | Initial state, large transfers, reconnect catch-up |

ENet channels are independent, so a lost snapshot does not block control messages.

### WebSocket social connection

- URL: `wss://<backend>/v1/ws`
- Auth: first message `AUTH` with access token, or `Authorization` header where supported.
- Heartbeat: ping/pong every 25–30 s; idle timeout ~60 s.
- Subscriptions: global, map, party, guild, private.
- Chat fan-out is handled by the backend; map chat is published by the world server.

### HTTPS APIs

Account, character, reference data, and social management use REST. See `docs/api/BACKEND_API.md`.

## 3. Protocol Versioning

- Envelope carries `v` as `major.minor` (e.g. `"0.1"`).
- Major mismatch: server rejects with `VERSION_MISMATCH` and closes.
- Minor mismatch: compatible; server ignores unknown optional fields.
- Deprecated fields remain for at least one phase.
- `protocol/` holds language-neutral schemas and golden messages.
- Client build ID is reported in `HELLO` for diagnostics and compatibility gates.

## 4. Envelope

All gameplay messages use a common envelope. Control messages are JSON objects; snapshots may use a binary payload with the same header fields.

```json
{
  "v": "0.1",
  "op": "INPUT_MOVE",
  "seq": 1042,
  "ack": 998,
  "tick": 51234,
  "ts": 1766000000123,
  "sid": "sess_01J...",
  "payload": {}
}
```

| Field | Type | Required | Description |
|---|---|---|---|
| `v` | string | Yes | Protocol version `major.minor` |
| `op` | string | Yes | Opcode name |
| `seq` | uint32 | Conditional | Client input sequence; server event sequence |
| `ack` | uint32 | Conditional | Last acknowledged input sequence |
| `tick` | uint64 | Conditional | Server tick or client tick |
| `ts` | int64 | No | Client/server timestamp (ms, informational) |
| `sid` | string | After auth | Session ID |
| `payload` | object/bytes | Yes | Opcode-specific data |

Rules:
- Maximum control message size: 8 KiB (configurable).
- Maximum initial/bulk message size: 256 KiB, chunked if larger.
- Strings are UTF-8 and length-limited.
- Numeric values are range-checked before use.

## 5. Handshake and Session Lifecycle

```
C→S  HELLO           { protocol_version, client_build, ticket }
S→C  WELCOME         { session_id, resume_token, server_tick, world_id, character_summary }
S→C  CHARACTER_LIST  { characters[] }        (if selection is server-side)
C→S  SELECT_CHARACTER{ character_id }
S→C  CHARACTER_READY { character_id, spawn }
S→C  SPAWN           { entities[] }           (initial visible set)
S→C  SNAPSHOT        { tick, entities[], removals[] }
C→S  INPUT_MOVE      { seq, dt, move, jump, sprint, yaw }
S→C  SNAPSHOT        { last_ack_seq, self_state, ... }
...
C→S  DISCONNECT      { reason }
S→C  KICK            { code, message }
```

### HELLO

```json
{
  "v": "0.1",
  "op": "HELLO",
  "payload": {
    "protocol_version": "0.1",
    "client_build": "0.1.0-dev",
    "ticket": "one-time-ticket"
  }
}
```

Server validates ticket via backend, checks version/build, creates or resumes session, and replies `WELCOME` or `AUTH_FAILED`.

### WELCOME

```json
{
  "v": "0.1",
  "op": "WELCOME",
  "payload": {
    "session_id": "sess_01J...",
    "resume_token": "opaque-resume-token",
    "server_tick": 51234,
    "tick_rate": 20,
    "snapshot_rate": 10,
    "world_id": "etheria_starting_plains",
    "character": { "id": "chr_01J...", "name": "Aria", "class": "swordsman", "level": 1 }
  }
}
```

### Reconnect

- Client reconnects with `HELLO` containing `session_id` and `resume_token` instead of a new ticket.
- Server resumes within the grace window if the character is still live.
- If expired or invalid, server returns `RESUME_EXPIRED`; client performs a fresh login/ticket flow.
- Duplicate active session: reject with `SESSION_CONFLICT` or take over per Phase 3 policy.

## 6. Opcode Catalog

### Client → Server (gameplay)

| Opcode | Channel | Reliability | Auth | Rate limit | Purpose |
|---|---|---|---|---|---|
| `HELLO` | Control | Reliable | Ticket/resume | 5/min per IP | Open or resume session |
| `SELECT_CHARACTER` | Control | Reliable | Session | 5/min | Select character |
| `INPUT_MOVE` | Movement | Unreliable seq | Session | 60/s | Movement intent |
| `INPUT_ACTION` | Events | Reliable | Session | 10/s | Jump/dodge/interact intent |
| `COMBAT_INTENT` | Events | Reliable | Session | 10/s | Target/skill/item intent |
| `INTERACT` | Events | Reliable | Session | 5/s | NPC/object interaction |
| `CHAT_SEND` | Events | Reliable | Session | 2/s | Map/local chat via game server |
| `TRADE_REQUEST` | Events | Reliable | Session | 1/s | Request trade |
| `TRADE_RESPONSE` | Events | Reliable | Session | 2/s | Accept/decline/confirm |
| `PARTY_REQUEST` | Events | Reliable | Session | 1/s | Party invite/response |
| `GUILD_REQUEST` | Events | Reliable | Session | 1/s | Guild action |
| `QUEST_REQUEST` | Events | Reliable | Session | 2/s | Accept/progress/turn-in |
| `RESPAWN_REQUEST` | Control | Reliable | Session | 1/5s | Respawn after death |
| `PING` | Control | Unreliable | Any | 2/s | Latency/RTT |
| `CLIENT_ACK` | Snapshots | Unreliable | Session | 20/s | Snapshot acknowledgement |
| `DISCONNECT` | Control | Reliable | Session | — | Graceful close |

### Server → Client (gameplay)

| Opcode | Channel | Reliability | Purpose |
|---|---|---|---|
| `WELCOME` | Control | Reliable | Session established |
| `AUTH_FAILED` | Control | Reliable | Ticket/version failure |
| `CHARACTER_LIST` | Control | Reliable | Selectable characters |
| `CHARACTER_READY` | Control | Reliable | Selection accepted |
| `SPAWN` | Snapshots | Reliable | Initial entities |
| `DESPAWN` | Snapshots | Reliable | Remove entities |
| `SNAPSHOT` | Snapshots | Unreliable seq | World state delta |
| `SELF_STATE` | Snapshots | Unreliable seq | Authoritative self state |
| `COMBAT_EVENT` | Events | Reliable | Attack/cast/impact events |
| `DAMAGE` | Events | Reliable | Damage/heal results |
| `DEATH` | Events | Reliable | Death/respawn state |
| `EXP_GAIN` | Events | Reliable | EXP/level updates |
| `LEVEL_UP` | Events | Reliable | Level/job changes |
| `INVENTORY_UPDATE` | Events | Reliable | Inventory/equipment delta |
| `LOOT_UPDATE` | Events | Reliable | Loot rights/results |
| `QUEST_UPDATE` | Events | Reliable | Quest state changes |
| `CHAT_MESSAGE` | Events | Reliable | Map/local chat |
| `SYSTEM_MESSAGE` | Events | Reliable | Notices, errors |
| `PARTY_UPDATE` | Events | Reliable | Party state |
| `GUILD_UPDATE` | Events | Reliable | Guild state |
| `TRADE_UPDATE` | Events | Reliable | Trade state |
| `PONG` | Control | Unreliable | RTT response |
| `ERROR` | Control | Reliable | Recoverable error |
| `KICK` | Control | Reliable | Forced disconnect |

### Internal (world server ↔ backend)

Internal messages use HTTPS, not the ENet protocol.

| Endpoint | Direction | Purpose |
|---|---|---|
| `POST /internal/v1/sessions/validate-ticket` | world → backend | Consume game ticket |
| `POST /internal/v1/sessions/resume` | world → backend | Validate resume token |
| `GET /internal/v1/characters/{id}/state` | world → backend | Load character state |
| `PUT /internal/v1/characters/{id}/state` | world → backend | Checkpoint live state |
| `POST /internal/v1/characters/{id}/progress` | world → backend | Commit EXP/level/job changes |
| `POST /internal/v1/characters/{id}/economy` | world → backend | Commit inventory/currency mutation |
| `POST /internal/v1/chat/publish` | world → backend | Publish map chat |
| `POST /internal/v1/presence` | world → backend | Update online presence |
| `POST /internal/v1/instances/complete` | world → backend | Persist dungeon completion |

All internal calls require service authentication, timestamps, nonces, and idempotency keys.

## 7. Movement Protocol

### INPUT_MOVE

```json
{
  "v": "0.1",
  "op": "INPUT_MOVE",
  "seq": 1042,
  "tick": 51234,
  "payload": {
    "dt_ms": 33,
    "move": { "x": 0.0, "z": 1.0 },
    "yaw": 1.57,
    "jump": false,
    "sprint": true
  }
}
```

Validation:
- `dt_ms` bounded (e.g. 10–100 ms); server clamps.
- `move` vector magnitude ≤ 1; normalized server-side.
- `yaw` finite and normalized.
- Input rate ≤ configured maximum.
- Sequence strictly increasing; stale inputs ignored.
- Speed/acceleration/collision validated against server state.

### SELF_STATE / SNAPSHOT self block

```json
{
  "last_ack_seq": 1040,
  "position": { "x": 12.5, "y": 0.0, "z": -3.2 },
  "velocity": { "x": 0.0, "y": 0.0, "z": 4.2 },
  "yaw": 1.57,
  "state": "running",
  "hp": 120,
  "mp": 40,
  "correction": false
}
```

Client reconciliation:
1. Remove acknowledged inputs.
2. If server position differs beyond threshold, snap and replay remaining inputs.
3. Otherwise blend small corrections.
4. Never overwrite server HP/MP/state with local values.

## 8. Snapshot Protocol

### Entity record (JSON form; binary later)

```json
{
  "id": "ent_01J...",
  "kind": "player",
  "character_id": "chr_01J...",
  "name": "Aria",
  "class": "swordsman",
  "level": 12,
  "position": { "x": 12.5, "y": 0.0, "z": -3.2 },
  "yaw": 1.57,
  "state": "running",
  "hp": 120,
  "max_hp": 180,
  "animation": "Running_A",
  "guild_id": null,
  "party_id": null
}
```

### SNAPSHOT

```json
{
  "v": "0.1",
  "op": "SNAPSHOT",
  "tick": 51240,
  "payload": {
    "baseline": 51230,
    "entities": [],
    "removals": ["ent_01J..."],
    "self": { "last_ack_seq": 1040, "position": {}, "hp": 120 }
  }
}
```

Snapshot rules:
- Server sends at snapshot rate; clients acknowledge the latest applied tick.
- Entities are interest-filtered and priority-sorted.
- Removals are explicit.
- A full baseline is sent on spawn, reconnect, or after a large delta.
- Binary encoding may pack positions/rotations/HP into fixed-width arrays; the semantic fields remain the same.
- Clients interpolate remote entities; they do not simulate them.

## 9. Combat Protocol

### COMBAT_INTENT (client → server)

```json
{
  "v": "0.1",
  "op": "COMBAT_INTENT",
  "seq": 2099,
  "payload": {
    "target_id": "ent_01J...",
    "skill_id": "swordsman_slash_01",
    "item_id": null,
    "facing": 1.57
  }
}
```

Server validates existence, liveness, range, LOS, cooldown, cast time, resources, weapon, and state. The server never accepts damage values from the client.

### COMBAT_EVENT / DAMAGE (server → client)

```json
{
  "v": "0.1",
  "op": "DAMAGE",
  "tick": 51242,
  "payload": {
    "source_id": "ent_01J...",
    "target_id": "ent_01K...",
    "amount": 37,
    "element": "physical",
    "critical": false,
    "target_hp": 83,
    "target_max_hp": 120
  }
}
```

The server broadcasts only to clients with interest in the source/target.

## 10. Chat Protocol

### WebSocket (social channels)

Connect: `wss://<backend>/v1/ws`

Client → server:

```json
{ "op": "AUTH", "token": "access-token" }
{ "op": "SUBSCRIBE", "channel": "global" }
{ "op": "SUBSCRIBE", "channel": "party", "id": "pty_01J..." }
{ "op": "SUBSCRIBE", "channel": "guild", "id": "gld_01J..." }
{ "op": "CHAT_SEND", "channel": "global", "text": "Hello Etheria" }
{ "op": "PM_SEND", "to_character_id": "chr_01J...", "text": "Hi" }
{ "op": "PING", "ts": 1766000000123 }
```

Server → client:

```json
{
  "op": "CHAT_MESSAGE",
  "channel": "global",
  "from": { "character_id": "chr_01J...", "name": "Aria", "level": 12 },
  "text": "Hello Etheria",
  "ts": 1766000000456
}
{ "op": "SYSTEM", "code": "RATE_LIMITED", "message": "Slow down." }
{ "op": "PONG", "ts": 1766000000123 }
```

Rules:
- Authenticate before subscribing.
- Authorize every channel; party/guild membership is checked server-side.
- Enforce length (e.g. 1–500 characters), rate limits, and mute state.
- Map chat is sent through the world server and published by the backend.
- Private messages are delivered only to the recipient and sender.
- Chat history is not guaranteed; system notices may be replayed on reconnect.

## 11. Error Model

### Gameplay ERROR

```json
{
  "v": "0.1",
  "op": "ERROR",
  "payload": {
    "code": "INVALID_TARGET",
    "message": "Target is out of range.",
    "retryable": false,
    "request_seq": 2099
  }
}
```

| Code | Meaning |
|---|---|
| `VERSION_MISMATCH` | Protocol major version incompatible |
| `AUTH_FAILED` | Invalid/expired ticket |
| `RESUME_EXPIRED` | Resume window elapsed |
| `SESSION_CONFLICT` | Character already has an active session |
| `NOT_AUTHORIZED` | Session lacks permission |
| `INVALID_PAYLOAD` | Malformed or out-of-range message |
| `RATE_LIMITED` | Too many messages |
| `INVALID_TARGET` | Target missing/dead/out of range |
| `ON_COOLDOWN` | Ability not ready |
| `INVALID_STATE` | Action not allowed in current state |
| `INVENTORY_FULL` | No space |
| `INSUFFICIENT_FUNDS` | Currency check failed |
| `TRADE_BUSY` | Trade already in progress |
| `INTERNAL_ERROR` | Server-side failure; retry safe operations |

### HTTP errors

See `docs/api/BACKEND_API.md` for the HTTP error envelope and status codes.

## 12. Rate Limits and Backpressure

Baseline limits (configurable, tuned by tests):

| Scope | Limit |
|---|---|
| Connection attempts | 10/min per IP |
| HELLO | 5/min per IP |
| Movement input | 60/s per session |
| Combat intent | 10/s per session |
| Interaction | 5/s per session |
| Chat | 2/s per session; burst 5 |
| Social actions | 1–2/s per session |
| Snapshot size | Per-client byte budget |
| Packet queue | Drop unreliable, disconnect on sustained abuse |

The server prioritizes control and events over snapshots when bandwidth is constrained.

## 13. Security Notes

- Never accept client positions as authoritative; recompute from inputs.
- Never accept client damage, EXP, loot, currency, enhancement, or inventory results.
- Validate ticket/resume tokens server-to-server; never trust client claims.
- Reject replayed sequence numbers and duplicate tickets.
- Cap all string lengths and numeric ranges.
- Log protocol violations with session/character correlation, not secrets.
- Do not expose internal backend endpoints to clients.

## 14. Contract Testing

Phase 3 must add `tests/protocol/` checks for:

- Envelope and payload JSON schemas.
- Golden request/response messages for each opcode.
- Version negotiation and unknown-field tolerance.
- Oversized/malformed packet rejection.
- Replay and stale-sequence rejection.
- Snapshot delta application and removal semantics.
- Chat authorization and rate limits.

## 15. Open Decisions (Before Phase 3)

- JSON vs binary for snapshots (binary recommended once entity counts grow).
- Whether character selection occurs on backend only or also on world server.
- Single-session takeover policy vs strict rejection.
- Exact snapshot rates and interest radius after load testing.
- Whether map chat uses the world server or backend as the primary entry point (current design: world server entry, backend publish).
