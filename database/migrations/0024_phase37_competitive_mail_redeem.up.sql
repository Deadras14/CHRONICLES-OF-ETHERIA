-- Phase 37: Competitive PvP (1v1/3v3), 5v5 Guild Battles, Ranked Seasons, Top 10 Titles, In-Game Mail & Redeem Codes

CREATE TABLE IF NOT EXISTS guilds (
    id SERIAL PRIMARY KEY,
    name VARCHAR(48) NOT NULL UNIQUE,
    normalized_name VARCHAR(48) NOT NULL UNIQUE,
    emblem VARCHAR(32) NOT NULL DEFAULT 'dawn_crest',
    leader_character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS guild_members (
    guild_id INTEGER NOT NULL REFERENCES guilds(id) ON DELETE CASCADE,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    role VARCHAR(24) NOT NULL DEFAULT 'member' CHECK (role IN ('leader', 'officer', 'member')),
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (guild_id, character_id),
    UNIQUE (character_id)
);

CREATE TABLE IF NOT EXISTS competitive_seasons (
    season_id VARCHAR(32) PRIMARY KEY,
    title TEXT NOT NULL,
    starts_at TIMESTAMPTZ NOT NULL,
    ends_at TIMESTAMPTZ NOT NULL,
    finalized BOOLEAN NOT NULL DEFAULT FALSE,
    finalized_at TIMESTAMPTZ
);

INSERT INTO competitive_seasons (season_id, title, starts_at, ends_at, finalized)
VALUES ('S1_2026_12', 'Season 1 — Dawn of Etheria', NOW(), NOW() + INTERVAL '30 days', FALSE)
ON CONFLICT (season_id) DO NOTHING;

CREATE TABLE IF NOT EXISTS competitive_player_ratings (
    season_id VARCHAR(32) NOT NULL REFERENCES competitive_seasons(season_id) ON DELETE CASCADE,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    rating INTEGER NOT NULL DEFAULT 1000,
    division VARCHAR(24) NOT NULL DEFAULT 'Bronze',
    wins INTEGER NOT NULL DEFAULT 0,
    losses INTEGER NOT NULL DEFAULT 0,
    placements_done INTEGER NOT NULL DEFAULT 0,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (season_id, character_id)
);

CREATE TABLE IF NOT EXISTS competitive_guild_ratings (
    season_id VARCHAR(32) NOT NULL REFERENCES competitive_seasons(season_id) ON DELETE CASCADE,
    guild_id INTEGER NOT NULL REFERENCES guilds(id) ON DELETE CASCADE,
    rating INTEGER NOT NULL DEFAULT 1000,
    division VARCHAR(24) NOT NULL DEFAULT 'Bronze',
    wins INTEGER NOT NULL DEFAULT 0,
    losses INTEGER NOT NULL DEFAULT 0,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (season_id, guild_id)
);

CREATE TABLE IF NOT EXISTS competitive_guild_rosters (
    season_id VARCHAR(32) NOT NULL REFERENCES competitive_seasons(season_id) ON DELETE CASCADE,
    guild_id INTEGER NOT NULL REFERENCES guilds(id) ON DELETE CASCADE,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    slot_index INTEGER NOT NULL CHECK (slot_index BETWEEN 1 AND 5),
    registered_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (season_id, guild_id, slot_index),
    UNIQUE (season_id, character_id)
);

CREATE TABLE IF NOT EXISTS competitive_matches (
    match_id VARCHAR(64) PRIMARY KEY,
    season_id VARCHAR(32) NOT NULL REFERENCES competitive_seasons(season_id),
    mode VARCHAR(32) NOT NULL CHECK (mode IN ('1v1', '3v3', 'guild_5v5_crystal')),
    status VARCHAR(24) NOT NULL DEFAULT 'completed' CHECK (status IN ('active', 'completed', 'cancelled')),
    team_a_id INTEGER NOT NULL,
    team_b_id INTEGER NOT NULL,
    winner_id INTEGER NOT NULL,
    score_a INTEGER NOT NULL DEFAULT 0,
    score_b INTEGER NOT NULL DEFAULT 0,
    rating_delta INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    finalized_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS player_titles (
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    season_id VARCHAR(32) NOT NULL DEFAULT '',
    is_active BOOLEAN NOT NULL DEFAULT FALSE,
    earned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (character_id, title, season_id)
);

CREATE TABLE IF NOT EXISTS guild_titles (
    guild_id INTEGER NOT NULL REFERENCES guilds(id) ON DELETE CASCADE,
    title TEXT NOT NULL,
    season_id VARCHAR(32) NOT NULL DEFAULT '',
    is_active BOOLEAN NOT NULL DEFAULT FALSE,
    earned_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (guild_id, title, season_id)
);

CREATE TABLE IF NOT EXISTS mail_messages (
    id BIGSERIAL PRIMARY KEY,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    character_id INTEGER REFERENCES characters(id) ON DELETE CASCADE,
    mail_type VARCHAR(24) NOT NULL DEFAULT 'system' CHECK (mail_type IN ('system', 'competitive', 'guild', 'event', 'admin')),
    sender TEXT NOT NULL DEFAULT 'Chronicles of Etheria',
    subject TEXT NOT NULL,
    body TEXT NOT NULL,
    attachments JSONB NOT NULL DEFAULT '{}'::jsonb,
    reward_source TEXT NOT NULL DEFAULT '',
    season_id VARCHAR(32) NOT NULL DEFAULT '',
    is_read BOOLEAN NOT NULL DEFAULT FALSE,
    claimed BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_mail_messages_acct ON mail_messages(account_id, created_at DESC);

CREATE TABLE IF NOT EXISTS redeem_campaigns (
    id SERIAL PRIMARY KEY,
    campaign_name TEXT NOT NULL,
    code_hash VARCHAR(64) NOT NULL UNIQUE,
    description TEXT NOT NULL DEFAULT '',
    active BOOLEAN NOT NULL DEFAULT TRUE,
    max_global INTEGER NOT NULL DEFAULT 100 CHECK (max_global > 0),
    used_count INTEGER NOT NULL DEFAULT 0 CHECK (used_count >= 0),
    reward_gold INTEGER NOT NULL DEFAULT 0 CHECK (reward_gold >= 0),
    reward_treats INTEGER NOT NULL DEFAULT 0 CHECK (reward_treats >= 0),
    reward_title TEXT NOT NULL DEFAULT '',
    created_by INTEGER NOT NULL DEFAULT 0,
    starts_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ NOT NULL DEFAULT NOW() + INTERVAL '30 days'
);

CREATE TABLE IF NOT EXISTS redeem_redemptions (
    campaign_id INTEGER NOT NULL REFERENCES redeem_campaigns(id) ON DELETE CASCADE,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    redeemed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (campaign_id, account_id)
);
