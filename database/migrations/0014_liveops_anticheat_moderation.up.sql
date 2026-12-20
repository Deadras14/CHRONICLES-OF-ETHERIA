CREATE TABLE IF NOT EXISTS security_events (
    id BIGSERIAL PRIMARY KEY,
    account_id INTEGER NOT NULL DEFAULT 0,
    character_id INTEGER NOT NULL DEFAULT 0,
    event_type TEXT NOT NULL,
    suspicion_points INTEGER NOT NULL DEFAULT 1,
    total_score INTEGER NOT NULL DEFAULT 1,
    severity TEXT NOT NULL DEFAULT 'low' CHECK (severity IN ('low', 'medium', 'high', 'critical')),
    details JSONB NOT NULL DEFAULT '{}'::jsonb,
    reviewed BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_security_events_acct ON security_events (account_id, created_at DESC);

CREATE TABLE IF NOT EXISTS player_reports (
    id BIGSERIAL PRIMARY KEY,
    reporter_account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    target_character_id INTEGER NOT NULL DEFAULT 0,
    category TEXT NOT NULL CHECK (category IN ('cheating', 'harassment', 'inappropriate', 'exploit', 'other')),
    description TEXT NOT NULL,
    status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'investigating', 'resolved', 'dismissed')),
    moderator_notes TEXT NOT NULL DEFAULT '',
    reviewed_by INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS sanction_history (
    id BIGSERIAL PRIMARY KEY,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    sanction_type TEXT NOT NULL CHECK (sanction_type IN ('warning', 'mute', 'temp_suspend', 'perm_ban')),
    reason TEXT NOT NULL,
    expires_at TIMESTAMPTZ,
    issued_by INTEGER NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS regional_servers (
    region_id TEXT PRIMARY KEY,
    display_name TEXT NOT NULL,
    endpoint TEXT NOT NULL DEFAULT '',
    available BOOLEAN NOT NULL DEFAULT FALSE,
    maintenance BOOLEAN NOT NULL DEFAULT FALSE,
    healthy BOOLEAN NOT NULL DEFAULT FALSE,
    game_version TEXT NOT NULL DEFAULT '0.18.0',
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO regional_servers (region_id, display_name, endpoint, available, maintenance, healthy, game_version) VALUES
    ('ph-mnl', 'Philippines (Manila)', '', FALSE, FALSE, FALSE, '0.18.0'),
    ('sg-sin', 'Singapore', '', FALSE, FALSE, FALSE, '0.18.0'),
    ('jp-tyo', 'Japan (Tokyo)', '', FALSE, FALSE, FALSE, '0.18.0'),
    ('kr-sel', 'South Korea (Seoul)', '', FALSE, FALSE, FALSE, '0.18.0'),
    ('hk-hkg', 'Hong Kong', '', FALSE, FALSE, FALSE, '0.18.0'),
    ('th-bkk', 'Thailand (Bangkok)', '', FALSE, FALSE, FALSE, '0.18.0'),
    ('id-jkt', 'Indonesia (Jakarta)', '', FALSE, FALSE, FALSE, '0.18.0'),
    ('my-kul', 'Malaysia (Kuala Lumpur)', '', FALSE, FALSE, FALSE, '0.18.0')
ON CONFLICT (region_id) DO NOTHING;
