-- Phase 47: AI-Assisted Anti-Cheat, Enforcement, Permanent Bans, Appeals & Performance Indexes

CREATE TABLE IF NOT EXISTS anti_cheat_risk_assessments (
    id SERIAL PRIMARY KEY,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    character_id INTEGER NOT NULL DEFAULT 0,
    category VARCHAR(32) NOT NULL CHECK (category IN ('movement', 'combat', 'bot_automation', 'economy_exploit', 'composite')),
    risk_level VARCHAR(16) NOT NULL CHECK (risk_level IN ('NORMAL', 'LOW', 'MODERATE', 'HIGH', 'CRITICAL')),
    risk_score INTEGER NOT NULL CHECK (risk_score BETWEEN 0 AND 100),
    confidence DOUBLE PRECISION NOT NULL CHECK (confidence BETWEEN 0.0 AND 1.0),
    reason TEXT NOT NULL,
    evidence_json JSONB NOT NULL DEFAULT '{}'::jsonb,
    recommended_action VARCHAR(32) NOT NULL DEFAULT 'none',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS account_enforcements (
    id SERIAL PRIMARY KEY,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    action_type VARCHAR(24) NOT NULL CHECK (action_type IN ('warning', 'temp_suspension', 'permanent_ban')),
    status VARCHAR(16) NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'expired', 'reversed')),
    reason TEXT NOT NULL,
    evidence_ref TEXT NOT NULL DEFAULT '',
    expires_at TIMESTAMPTZ,
    issued_by_account_id INTEGER NOT NULL REFERENCES accounts(id),
    reversed_by_account_id INTEGER REFERENCES accounts(id),
    reversal_reason TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS ban_appeals (
    id SERIAL PRIMARY KEY,
    enforcement_id INTEGER NOT NULL REFERENCES account_enforcements(id) ON DELETE CASCADE,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    appeal_text TEXT NOT NULL,
    status VARCHAR(16) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected')),
    reviewer_account_id INTEGER REFERENCES accounts(id),
    reviewer_notes TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    reviewed_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS admin_review_logs (
    id SERIAL PRIMARY KEY,
    admin_account_id INTEGER NOT NULL REFERENCES accounts(id),
    target_account_id INTEGER NOT NULL REFERENCES accounts(id),
    action VARCHAR(48) NOT NULL,
    explanation TEXT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

-- Phase 47 Database Performance Indexes
CREATE INDEX IF NOT EXISTS idx_ac_risk_account_time ON anti_cheat_risk_assessments(account_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_enforcements_account_status ON account_enforcements(account_id, status);
CREATE INDEX IF NOT EXISTS idx_ban_appeals_status ON ban_appeals(status, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_characters_account_id ON characters(account_id);
CREATE INDEX IF NOT EXISTS idx_raid_instances_state ON raid_instances(state, created_at DESC);
