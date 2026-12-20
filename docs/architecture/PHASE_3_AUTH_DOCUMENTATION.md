# CHRONICLES OF ETHERIA — Phase 3 Authentication & Go Backend Documentation

- **Date:** 2026-12-20
- **Phase:** Phase 3 — Account Registration, Login & Go Authentication Backend
- **Stack:** Go (`backend/main.go`, `backend/internal/auth/*`), PostgreSQL 16 (`chronicles_etheria`), Godot 4.8 (`AuthGateway`, `login_screen.gd`, `register_screen.gd`)

## 1. Architecture & Separation

- **Authentication Backend (Go + PostgreSQL):** Owns account registration, Argon2id password verification, cryptographic session tokens, session expiration/revocation, rate limiting, and security event auditing.
- **Game Server (Godot 4.8 ENet):** Remains strictly separated from PostgreSQL. Successful account login issues an opaque bearer session token (`AuthGateway.session_token`) without granting direct game-world authority; future phases will exchange a valid session for a short-lived game-server realm ticket.

## 2. Database Schema & Migrations

Additive, non-destructive migrations under `database/migrations/`:
- `0001_auth_baseline.{up,down}.sql` — Idempotent `accounts`, `sessions`, `account_security_events`, and `update_accounts_timestamp()`.
- `0002_auth_hardening.{up,down}.sql` — Adds `normalized_username`, `normalized_email`, `last_login_at` on `accounts` (with unique indexes), `last_used_at` + unique `idx_sessions_token_hash_unique` on `sessions`, and `metadata JSONB` on `account_security_events`.

## 3. Password & Session Security

- **Argon2id (`backend/internal/auth/password.go`):**
  - Parameters: `memory = 65536` (64 MiB), `time = 3`, `threads = 2`, `keyLen = 32`, `salt = 16` random bytes (`crypto/rand`).
  - Stored as PHC string `$argon2id$v=19$m=65536,t=3,p=2$<salt>$<hash>`.
  - Verified with `crypto/subtle.ConstantTimeCompare` (backward-compatible verifier included for legacy base64 seed rows).
- **Session Tokens (`backend/internal/auth/token.go`):**
  - `32` random bytes (`crypto/rand`), base64url-encoded (`43` chars), `24h` TTL.
  - Database stores **only** `SHA-256` hex digest (`HashSessionToken(token)`). Raw tokens and plaintext passwords are never stored or logged.
- **Protections:** `http.MaxBytesReader` (`16 KiB`), `DisallowUnknownFields()`, parameterized SQL (`$1..$N`), sliding-window IP rate limiters (`5/hr` register, `10/min` login), generic `"invalid credentials"` errors, `account_status == "active"` check, and `account_security_events` logging.

## 4. API Endpoints

| Method | Path | Auth | Success | Description |
|---|---|---|---|---|
| `GET` | `/healthz` | None | `200` | Liveness check (`{"status":"ok"}`) |
| `GET` | `/readyz` | None | `200` / `503` | Database readiness check |
| `POST` | `/api/auth/register` | None | `201` | `{username, email, password}` → `{account_id, username, message}` |
| `POST` | `/api/auth/login` | None | `200` | `{identity, password}` → `{account_id, username, token, expires_at, message}` |
| `POST` | `/api/auth/logout` | `Bearer <token>` | `200` | Revokes session (`revoked_at = NOW()`) |
| `GET` | `/api/auth/me` | `Bearer <token>` | `200` | Validates active, non-revoked, non-expired session → `{account_id, username, email, status}` |

## 5. Local & TLS Development Setup (macOS)

```bash
# 1. Apply migrations
psql -h 127.0.0.1 -d chronicles_etheria -v ON_ERROR_STOP=1 \
  -f database/migrations/0001_auth_baseline.up.sql \
  -f database/migrations/0002_auth_hardening.up.sql

# 2. Generate dev TLS cert (written to config/dev_tls/, git-ignored)
bash tools/gen_dev_tls.sh

# 3. Run Go unit + PostgreSQL + TLS integration tests
go test -v ./...

# 4. Start HTTPS Auth API on :8443
TLS_ENABLED=true TLS_CERT_FILE=config/dev_tls/cert.pem TLS_KEY_FILE=config/dev_tls/key.pem PORT=8443 ./backend/backend
```

Godot's `AuthGateway` (`scripts/authentication/auth_gateway.gd`) automatically detects `res://config/dev_tls/cert.pem` and connects over `https://127.0.0.1:8443` using `TLSOptions.client(ca_cert)` with full certificate verification enabled.
