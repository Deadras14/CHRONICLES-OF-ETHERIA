# Chronicles of Etheria — Production Operations, Deployment & Security Guide

## 1. Environments & Configuration
- **Development:** `deploy/env.development.example` (`APP_ENV=development`, `PAYMENT_PROVIDER_MODE=sandbox`)
- **Staging:** `deploy/env.staging.example` (`TLS_ENABLED=true`, `sslmode=require`, `PAYMENT_PROVIDER_MODE=sandbox`)
- **Production:** `deploy/env.production.example` (`TLS_ENABLED=true`, `PAYMENT_PROVIDER_MODE=disabled` until provider onboarding is approved)

## 2. Database Security & Backups
- Create a least-privilege DB role (`etheria_app`) with `SELECT, INSERT, UPDATE, DELETE` on application tables only (no `SUPERUSER` or `DROP`).
- Run `deploy/scripts/backup_db.sh <db_name> <backup_dir>` on a daily cron schedule; generates `.sql` + `.sha256` checksum and prunes backups older than `RETENTION_DAYS` (default 14).
- Restore and verify integrity with `deploy/scripts/restore_db.sh <backup.sql> <target_db>`.

## 3. Anti-Cheat & Moderation
- `liveops.AntiCheatEngine` validates movement deltas with a `1.35x` latency grace window (`MaxAllowedSpeedUnitsPerSec = 11.5`) and logs graduated suspicion points to `security_events` (never auto-permabans on a single anomaly).
- Players submit reports via `POST /api/liveops/report`; only `accounts.role = 'admin'` may view `GET /api/liveops/admin/status` or `GET /api/liveops/admin/security`.

## 4. Incident Response Runbook
- **Database Outage:** Check `/healthz` (`503` if DB unreachable), inspect PostgreSQL logs, failover or restore latest verified `.sql.sha256` backup.
- **Currency / Purchase Exploit:** Inspect `purchase_audit_logs` and `premium_wallet_transactions`; toggle maintenance via `POST /api/liveops/admin/maintenance`; verify `PAYMENT_PROVIDER_MODE` and `BOUTIQUE_WEBHOOK_SECRET`.
- **Account Compromise:** Revoke active rows in `sessions` for the affected `account_id` and require password reset.

## 5. Regional Servers & Patching
- `regional_servers` starts with `ph-mnl` (Philippines - Manila) and planned SEA/East Asia regions (`sg-sin`, `jp-tyo`, `kr-sel`, `hk-hkg`, `th-bkk`, `id-jkt`, `my-kul`), all marked `available = false` until verified healthy.
- `GET /api/liveops/version` returns `game_version`, `min_client_version`, `protocol_version`, and `maintenance` state; `VersionGuard` blocks incompatible clients cleanly.
