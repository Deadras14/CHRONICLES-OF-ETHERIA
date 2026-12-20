-- Phase 19: Asia — Philippines Game Server Registry, Live Population & Session Tracking

CREATE TABLE IF NOT EXISTS game_servers (
    server_id VARCHAR(32) PRIMARY KEY,
    server_number INT NOT NULL UNIQUE,
    server_name VARCHAR(64) NOT NULL,
    region_id VARCHAR(32) NOT NULL DEFAULT 'ASIA_PHILIPPINES',
    region_display VARCHAR(64) NOT NULL DEFAULT 'Asia — Philippines',
    location VARCHAR(64) NOT NULL DEFAULT 'Philippines',
    host VARCHAR(128) NOT NULL DEFAULT '',
    port INT NOT NULL DEFAULT 7777,
    max_capacity INT NOT NULL DEFAULT 500 CHECK (max_capacity >= 1),
    online_players INT NOT NULL DEFAULT 0 CHECK (online_players >= 0),
    status VARCHAR(24) NOT NULL DEFAULT 'offline',
    is_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    maintenance_mode BOOLEAN NOT NULL DEFAULT FALSE,
    maintenance_message TEXT NOT NULL DEFAULT '',
    last_heartbeat_at TIMESTAMPTZ,
    last_health_check_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS server_population_settings (
    id INT PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    low_max_pct INT NOT NULL DEFAULT 49,
    moderate_max_pct INT NOT NULL DEFAULT 89,
    high_max_pct INT NOT NULL DEFAULT 99,
    heartbeat_timeout_sec INT NOT NULL DEFAULT 30,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO server_population_settings (id, low_max_pct, moderate_max_pct, high_max_pct, heartbeat_timeout_sec)
VALUES (1, 49, 89, 99, 30)
ON CONFLICT (id) DO NOTHING;

INSERT INTO game_servers (
    server_id, server_number, server_name, region_id, region_display, location,
    host, port, max_capacity, online_players, status, is_enabled, maintenance_mode
) VALUES
    ('ph-asteria', 1, 'Asteria', 'ASIA_PHILIPPINES', 'Asia — Philippines', 'Philippines', '', 7777, 500, 0, 'offline', TRUE, FALSE),
    ('ph-etheria', 2, 'Etheria', 'ASIA_PHILIPPINES', 'Asia — Philippines', 'Philippines', '', 7778, 500, 0, 'offline', TRUE, FALSE),
    ('ph-valoria', 3, 'Valoria', 'ASIA_PHILIPPINES', 'Asia — Philippines', 'Philippines', '', 7779, 500, 0, 'offline', TRUE, FALSE)
ON CONFLICT (server_id) DO NOTHING;

CREATE TABLE IF NOT EXISTS server_active_sessions (
    id BIGSERIAL PRIMARY KEY,
    server_id VARCHAR(32) NOT NULL REFERENCES game_servers(server_id) ON DELETE CASCADE,
    account_id BIGINT NOT NULL UNIQUE REFERENCES accounts(id) ON DELETE CASCADE,
    character_id BIGINT NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    session_token_hash VARCHAR(128) NOT NULL DEFAULT '',
    connected_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_seen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ NOT NULL
);

CREATE INDEX IF NOT EXISTS idx_server_active_sessions_server_id ON server_active_sessions(server_id);
CREATE INDEX IF NOT EXISTS idx_server_active_sessions_expires_at ON server_active_sessions(expires_at);

ALTER TABLE characters
    ADD COLUMN IF NOT EXISTS assigned_server_id VARCHAR(32) NOT NULL DEFAULT 'ph-asteria';
