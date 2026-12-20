ALTER TABLE characters
    ADD COLUMN IF NOT EXISTS is_test_character BOOLEAN NOT NULL DEFAULT FALSE;

CREATE TABLE IF NOT EXISTS admin_audit_logs (
    id BIGSERIAL PRIMARY KEY,
    admin_account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE RESTRICT,
    admin_role VARCHAR(20) NOT NULL,
    action VARCHAR(64) NOT NULL,
    target_account_id INTEGER,
    target_character_id INTEGER,
    before_state JSONB NOT NULL DEFAULT '{}'::jsonb,
    after_state JSONB NOT NULL DEFAULT '{}'::jsonb,
    result VARCHAR(32) NOT NULL DEFAULT 'success',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_admin_audit_admin ON admin_audit_logs(admin_account_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_admin_audit_action ON admin_audit_logs(action, created_at DESC);
