-- Phase 47 Addition: AI Anti-Hack, Client Integrity, Replay Protection & Tamper-Evident Audit Chain

CREATE TABLE IF NOT EXISTS client_integrity_reports (
    id SERIAL PRIMARY KEY,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    client_version VARCHAR(32) NOT NULL,
    manifest_hash VARCHAR(64) NOT NULL,
    status VARCHAR(24) NOT NULL CHECK (status IN ('valid', 'outdated', 'tampered')),
    mismatched_files JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS security_request_nonces (
    nonce VARCHAR(96) PRIMARY KEY,
    account_id INTEGER NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_client_integrity_account ON client_integrity_reports(account_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_security_nonces_expires ON security_request_nonces(expires_at);

-- Expand threat category check constraint on anti_cheat_risk_assessments to support all 12 threat categories
ALTER TABLE anti_cheat_risk_assessments DROP CONSTRAINT IF EXISTS anti_cheat_risk_assessments_category_check;
ALTER TABLE anti_cheat_risk_assessments ADD CONSTRAINT anti_cheat_risk_assessments_category_check CHECK (
    category IN (
        'movement', 'combat', 'bot_automation', 'economy_exploit', 'composite',
        'CLIENT_TAMPERING', 'MEMORY_MANIPULATION', 'MOVEMENT_HACK', 'COMBAT_HACK',
        'PACKET_MANIPULATION', 'RPC_ABUSE', 'SPEED_HACK', 'RESOURCE_MANIPULATION',
        'ECONOMY_EXPLOIT', 'ACCOUNT_COMPROMISE', 'UNAUTHORIZED_ADMIN_ACCESS', 'BOT_AUTOMATION'
    )
);

-- Tamper-evident hash chain columns on admin_review_logs
ALTER TABLE admin_review_logs ADD COLUMN IF NOT EXISTS prev_hash VARCHAR(64) NOT NULL DEFAULT '';
ALTER TABLE admin_review_logs ADD COLUMN IF NOT EXISTS entry_hash VARCHAR(64) NOT NULL DEFAULT '';
