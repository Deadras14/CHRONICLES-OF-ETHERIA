ALTER TABLE account_security_events DROP COLUMN IF EXISTS metadata;
DROP INDEX IF EXISTS idx_sessions_token_hash_unique;
ALTER TABLE sessions DROP COLUMN IF EXISTS last_used_at;
DROP INDEX IF EXISTS idx_accounts_normalized_email;
DROP INDEX IF EXISTS idx_accounts_normalized_username;
ALTER TABLE accounts DROP COLUMN IF EXISTS last_login_at;
ALTER TABLE accounts DROP COLUMN IF EXISTS normalized_email;
ALTER TABLE accounts DROP COLUMN IF EXISTS normalized_username;
