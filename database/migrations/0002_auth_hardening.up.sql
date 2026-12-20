-- Phase 3 Hardening: normalized identities, last_login_at, last_used_at, unique token_hash, event metadata
ALTER TABLE accounts ADD COLUMN IF NOT EXISTS normalized_username VARCHAR(50);
ALTER TABLE accounts ADD COLUMN IF NOT EXISTS normalized_email VARCHAR(100);
ALTER TABLE accounts ADD COLUMN IF NOT EXISTS last_login_at TIMESTAMPTZ;

UPDATE accounts
SET normalized_username = LOWER(TRIM(username))
WHERE normalized_username IS NULL;

UPDATE accounts
SET normalized_email = LOWER(TRIM(email))
WHERE normalized_email IS NULL;

ALTER TABLE accounts ALTER COLUMN normalized_username SET NOT NULL;
ALTER TABLE accounts ALTER COLUMN normalized_email SET NOT NULL;

CREATE UNIQUE INDEX IF NOT EXISTS idx_accounts_normalized_username ON accounts (normalized_username);
CREATE UNIQUE INDEX IF NOT EXISTS idx_accounts_normalized_email ON accounts (normalized_email);

ALTER TABLE sessions ADD COLUMN IF NOT EXISTS last_used_at TIMESTAMPTZ;
CREATE UNIQUE INDEX IF NOT EXISTS idx_sessions_token_hash_unique ON sessions (token_hash);

ALTER TABLE account_security_events ADD COLUMN IF NOT EXISTS metadata JSONB;
