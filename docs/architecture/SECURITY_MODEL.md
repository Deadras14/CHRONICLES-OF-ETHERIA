# CHRONICLES OF ETHERIA — Security Model

- **Status:** Design baseline; enforcement begins in approved phases
- **Scope:** Client, world server, Go backend, PostgreSQL, internal services, operators
- **Principle:** Never trust the client. Validate every gameplay and persistence operation on the server.

## 1. Trust Boundaries

```
Untrusted                    Semi-trusted                 Trusted
┌──────────────┐   TLS   ┌──────────────────┐  service  ┌──────────────┐
│ Game client  │◄───────►│  Go backend API   │◄─────────►│ World server │
│ (user device)│  WSS    │  public edge      │   auth    │  game logic  │
└──────┬───────┘         └────────┬─────────┘           └──────┬───────┘
       │ ENet UDP                 │ SQL                          │
       │ (untrusted packets)      ▼                              │
       │                 ┌──────────────────┐                    │
       └────────────────►│   PostgreSQL     │◄───────────────────┘
                         │ trusted durable  │   (no direct DB access
                         │ state            │    from world server)
                         └──────────────────┘
```

- **Client:** fully untrusted. Any packet can be forged, replayed, reordered, or modified.
- **World server:** trusted for gameplay simulation but authenticated to the backend; it must not be exposed as a general-purpose internal API.
- **Backend:** trusted edge for identity and persistence; validates all callers and inputs.
- **PostgreSQL:** trusted; reachable only from the backend over a private network.
- **Operators/admins:** authenticated, least-privilege, audited.

## 2. Threat Model

| Threat | Impact | Primary controls |
|---|---|---|
| Client-side damage/EXP manipulation | Economy/progression corruption | Server computes all outcomes; client sends intents only |
| Speed/teleport hacks | Unfair movement, map bypass | Server collision, speed caps, distance checks, input rate limits |
| Cooldown/range bypass | Combat exploit | Server cooldowns, range, LOS, state validation |
| Item duplication | Economy collapse | Atomic transactions, row locks, idempotency, item ledger |
| Currency injection | Economy collapse | Server-only currency mutations, ledger, audit |
| Enhancement RNG manipulation | Economy exploit | Server RNG, transactional material consumption, logs |
| Loot/EXP theft | Player loss | Server assigns loot rights; validated rewards |
| Session theft / replay | Account takeover | TLS, opaque tokens hashed at rest, rotation, revocation, one-time tickets |
| Credential stuffing | Account takeover | Argon2id, rate limits, lockouts, breach-password checks later |
| SQL injection | Data breach | Parameterized queries only; no string-built SQL |
| IDOR | Unauthorized character/guild access | Ownership checks on every request; deny by default |
| Guild privilege escalation | Social/economy abuse | Server-side role matrix; backend authorization |
| Trade scams/dupes | Player loss | Server-mediated two-party confirmation, item locks, atomic commit |
| Chat abuse/spam | Community harm | Rate limits, length limits, mute/report, moderation audit |
| Packet flooding / DoS | Service degradation | Per-IP/per-session rate limits, packet budgets, backpressure, edge protection |
| Internal API abuse | Data breach | Service authentication, network isolation, least privilege |
| Secret leakage | Full compromise | Env/secret manager, no secrets in repo, rotation, log redaction |
| Database compromise | Full data loss | Private network, least-privilege DB users, encryption at rest, backups |
| Admin abuse | Unfair changes | RBAC, audit log, dual control for high-risk actions |

## 3. Authentication

### Passwords

- Hash with **Argon2id** (memory-hard), per-user random salt.
- Parameters are configured and documented; tune to target hardware and rehash on login when parameters change.
- Minimum policy: length ≥ 12, maximum 128 bytes, reject known-breached passwords where feasible.
- Never log passwords, hashes, tokens, or reset secrets.
- Password reset tokens: random 256-bit, stored hashed, single-use, short TTL.

### Registration

- Validate email format and normalize case.
- Enforce unique email and username with database constraints.
- Rate limit per IP and per email.
- Optional email verification before first character creation.
- Do not reveal whether an email exists on login failure or reset request.

### Sessions

- **Access token:** short-lived (e.g. 15 minutes), opaque 256-bit token or signed JWT with minimal claims. Stored hashed if opaque.
- **Refresh token:** rotating, single-use, long-lived (e.g. 30 days), stored hashed, revocable.
- Bind sessions to device/client metadata where practical; do not rely on it as the only factor.
- Logout revokes the refresh session and the associated game session.
- Expose "revoke all sessions" for account recovery.

### Game tickets

- Issued only after authenticated character ownership validation.
- One-time use, TTL ≤ 60 seconds, bound to `account_id`, `character_id`, `world_id`, and protocol version.
- Random 256-bit value; stored hashed or signed with a server key.
- Consumed atomically by the world server through an internal endpoint.
- Replay attempts are rejected and logged.

### Service-to-service authentication

- Internal backend endpoints require a service credential (mTLS or HMAC-signed request with timestamp + nonce).
- Internal endpoints are not exposed through the public load balancer.
- Rotate service credentials; never embed them in the Godot client.
- World server → backend calls use a dedicated service identity with least privilege.

## 4. Authorization

- **Deny by default.** Every endpoint declares required authentication and ownership.
- Character operations require `account_id` ownership.
- Inventory/equipment operations require character ownership and item ownership.
- Guild operations require membership and a role permission from a server-side matrix.
- Party operations require membership; leader-only actions are enforced.
- Quest operations require eligibility and server-validated state transitions.
- Admin operations require a separate role, stronger authentication, and audit logging.

### Guild permission matrix (baseline)

| Action | Member | Officer | Leader |
|---|---|---|---|
| View guild | Yes | Yes | Yes |
| Chat | Yes | Yes | Yes |
| Invite | No | Yes | Yes |
| Kick | No | Yes | Yes |
| Promote/demote | No | No | Yes |
| Edit guild info | No | Yes | Yes |
| Start guild quest | No | Yes | Yes |
| Disband | No | No | Yes |
| Transfer leadership | No | No | Yes |

Permissions are enforced in the backend, not in the client UI. World-server guild actions are validated against backend state.

## 5. Server-Authoritative Validation

### Movement

- Accept only input intents (direction, jump, sprint, sequence).
- Enforce maximum speed, acceleration, turn rate, and map bounds.
- Reject teleport-like deltas; validate portals and respawns separately.
- Validate collision and walkable surfaces server-side.
- Rate-limit input packets; drop excess samples.
- Track violation counts; disconnect repeat offenders.

### Combat

- Client sends target/skill intent, never damage.
- Validate target exists, is alive, is in range, and is visible (LOS).
- Validate cooldowns, cast times, resource costs, weapon requirements, and state.
- Roll all hit/crit/damage RNG on the server.
- Apply status effects and death on the server.
- Reject impossible action rates and contradictory states.
- Log suspicious combat patterns for review.

### Rewards and economy

- EXP, level-ups, job EXP, loot, and currency are computed and committed by the server.
- Loot rights are assigned server-side (personal, party, or free-for-all per rules).
- Drop tables and RNG seeds are server-side; clients receive results only.
- Enhancement success/failure, material consumption, and currency cost are transactional.
- Inventory changes are validated for ownership, capacity, slot validity, and item state.
- Trades require both parties' confirmation, item locks, and an atomic database transaction.
- Currency and item mutations write an append-only ledger for reconciliation.

### Guilds, parties, quests

- Membership and permissions are checked server-side for every action.
- Invites are single-use, expiring, and bound to the inviter/invitee.
- Party leadership transfer and disband are validated.
- Quest acceptance, progress, and turn-in use server-defined prerequisites and state machines.
- Clients cannot set quest progress or rewards directly.

## 6. Input and Protocol Hardening

- Versioned message envelope with maximum sizes.
- Reject unknown opcodes, malformed payloads, and out-of-range values.
- Enum whitelists for classes, skills, items, channels, and actions.
- Numeric bounds for coordinates, distances, rates, and counts.
- Per-session and per-IP rate limits for connections, inputs, chat, and social actions.
- Sequence numbers and acknowledgements for movement; reject stale/replayed inputs.
- Packet budgets per tick; drop or disconnect clients that exceed them.
- Never deserialize untrusted data into executable objects.
- Treat all strings as untrusted; length-limit and sanitize before display.
- Validate chat channel membership before delivery.

## 7. Data Protection

- TLS 1.2+ for all public HTTP/WebSocket traffic; ENet traffic is game data, not credentials.
- Database connections use TLS where supported and least-privilege roles.
- Encrypt backups and storage at rest.
- Minimize PII: email and account metadata only; no payment data in scope.
- Redact tokens, passwords, and secrets from logs.
- Separate application logs from security audit logs.
- Retention policy for chat and audit data is documented and enforced.
- No credentials, API keys, or signing keys in the repository or client binary.

## 8. Anti-Duplication and Economy Integrity

- Every item instance has a unique ID and an owner.
- Inventory moves are transactional and row-locked.
- Trades lock both sides before commit; cancellation releases locks.
- Enhancement consumes materials/currency in the same transaction as the outcome.
- Idempotency keys prevent double-submission from retries.
- Append-only ledger records currency/item changes with reason and correlation ID.
- Periodic reconciliation jobs detect negative balances, orphaned items, and ledger mismatches.
- Admin grants require audit entries and, for high-value actions, dual approval.

## 9. Chat and Community Safety

- Authenticate WebSocket connections with a valid access token.
- Authorize channel subscriptions (global, map, party, guild, private).
- Rate limit messages per user/channel; enforce maximum length.
- Server-side filtering is a defense-in-depth layer, not the only moderation.
- Mute, kick, and ban actions are audited.
- Report workflow stores minimal evidence with retention limits.
- Private messages are delivered only to authorized recipients.

## 10. Logging, Auditing, and Monitoring

### Security events to log

- Login success/failure, lockout, password reset, token refresh/revocation.
- Game ticket issuance, consumption, replay rejection.
- Session start/end, reconnect, duplicate-session rejection.
- Authorization failures and IDOR attempts.
- Trade completion/cancellation, enhancement attempts/results.
- Currency/item grants and admin actions.
- Guild role changes, kicks, disbands.
- Rate-limit violations and protocol violations.
- Service authentication failures.

### Monitoring and alerts

- Spikes in auth failures or ticket replay attempts.
- Abnormal currency/item creation rates.
- Tick time degradation and packet loss.
- Database latency and connection saturation.
- Error-rate and latency SLOs for public APIs.

## 11. Security Testing Requirements

Each relevant phase must include:

- Authentication and session unit/integration tests.
- Authorization matrix tests (owner vs non-owner, member vs officer vs leader).
- Replay and tamper tests for game tickets and protocol messages.
- Movement speed/teleport validation tests.
- Combat cooldown/range/LOS validation tests.
- Trade/enhancement concurrency and idempotency tests.
- Rate-limit and oversized-packet tests.
- SQL injection and input-validation tests.
- Dependency and secret scanning in CI.
- Load tests that include abusive clients, not just well-behaved ones.

## 12. Incident Response Baseline

1. Detect via alerts/audit.
2. Contain: revoke sessions/tickets, isolate affected service, disable compromised credentials.
3. Preserve logs and evidence.
4. Recover from known-good backups; verify economy integrity.
5. Notify affected users where required.
6. Post-incident review with corrective actions.
7. Update threat model and tests.

## 13. Phase Boundary

This document specifies controls to implement in approved phases. It does not itself add authentication, database tables, or server validation code. Phase 1 (Player Foundation) is single-player only: it adds no accounts, persistence, network transport, server authority, or trusted gameplay outcomes. Its multiplayer-ready modes and state objects are structural hooks, not security controls. Phase 2 (not started) is limited to backend auth/session/character foundations as defined in `docs/development/PHASE_2_PLAN.md`; online gameplay validation begins with Phase 3.
