-- Phase 38: World Boss, Raid Dungeon & Cooperative Endgame Combat System

CREATE TABLE IF NOT EXISTS raid_instances (
    instance_id VARCHAR(64) PRIMARY KEY,
    raid_id VARCHAR(64) NOT NULL DEFAULT 'void_sanctum_vorath',
    difficulty VARCHAR(16) NOT NULL DEFAULT 'normal' CHECK (difficulty IN ('normal', 'hard', 'elite')),
    max_players INTEGER NOT NULL DEFAULT 10 CHECK (max_players IN (5, 10, 15, 20)),
    leader_character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    state VARCHAR(24) NOT NULL DEFAULT 'lobby' CHECK (state IN ('lobby', 'active', 'completed', 'failed', 'closed')),
    boss_id VARCHAR(64) NOT NULL DEFAULT 'vorath_ancient_void_dragon',
    boss_hp INTEGER NOT NULL DEFAULT 50000,
    boss_max_hp INTEGER NOT NULL DEFAULT 50000,
    boss_phase INTEGER NOT NULL DEFAULT 1 CHECK (boss_phase BETWEEN 1 AND 4),
    enrage_timer_sec INTEGER NOT NULL DEFAULT 600,
    loot_rule VARCHAR(24) NOT NULL DEFAULT 'personal' CHECK (loot_rule IN ('personal', 'party', 'contribution')),
    deaths_count INTEGER NOT NULL DEFAULT 0,
    duration_sec INTEGER NOT NULL DEFAULT 0,
    started_at TIMESTAMPTZ,
    ended_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS raid_participants (
    instance_id VARCHAR(64) NOT NULL REFERENCES raid_instances(instance_id) ON DELETE CASCADE,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    role_class VARCHAR(32) NOT NULL DEFAULT 'Warrior',
    job_name VARCHAR(48) NOT NULL DEFAULT 'Vanguard',
    is_ready BOOLEAN NOT NULL DEFAULT FALSE,
    damage_dealt BIGINT NOT NULL DEFAULT 0,
    healing_done BIGINT NOT NULL DEFAULT 0,
    mechanics_done INTEGER NOT NULL DEFAULT 0,
    deaths INTEGER NOT NULL DEFAULT 0,
    connected BOOLEAN NOT NULL DEFAULT TRUE,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (instance_id, character_id)
);

CREATE INDEX IF NOT EXISTS idx_raid_participants_char ON raid_participants(character_id);

CREATE TABLE IF NOT EXISTS raid_reward_claims (
    instance_id VARCHAR(64) NOT NULL REFERENCES raid_instances(instance_id) ON DELETE CASCADE,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    reward_tier VARCHAR(24) NOT NULL DEFAULT 'standard',
    rewards_json TEXT NOT NULL DEFAULT '[]',
    claimed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (instance_id, character_id)
);

CREATE TABLE IF NOT EXISTS world_boss_spawns (
    boss_id VARCHAR(64) PRIMARY KEY,
    boss_name TEXT NOT NULL,
    map_id VARCHAR(64) NOT NULL DEFAULT 'asteria',
    pos_x DOUBLE PRECISION NOT NULL DEFAULT 0.0,
    pos_y DOUBLE PRECISION NOT NULL DEFAULT 0.0,
    pos_z DOUBLE PRECISION NOT NULL DEFAULT -36.0,
    status VARCHAR(24) NOT NULL DEFAULT 'scheduled' CHECK (status IN ('scheduled', 'active', 'defeated', 'respawning')),
    current_hp INTEGER NOT NULL DEFAULT 207500,
    max_hp INTEGER NOT NULL DEFAULT 207500,
    phase INTEGER NOT NULL DEFAULT 1,
    active_instance_id VARCHAR(64) NOT NULL DEFAULT '',
    respawn_interval_sec INTEGER NOT NULL DEFAULT 900,
    next_spawn_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_defeated_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO world_boss_spawns (
    boss_id, boss_name, map_id, pos_x, pos_y, pos_z,
    status, current_hp, max_hp, phase, respawn_interval_sec, next_spawn_at
) VALUES (
    'vorath_ancient_void_dragon',
    'Vorath, the Ancient Void Dragon',
    'asteria',
    0.0, 0.0, -36.0,
    'scheduled',
    207500, 207500, 1, 900, NOW()
) ON CONFLICT (boss_id) DO NOTHING;

CREATE TABLE IF NOT EXISTS raid_achievements (
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    achievement_id VARCHAR(64) NOT NULL,
    title_reward TEXT NOT NULL DEFAULT '',
    unlocked_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (character_id, achievement_id)
);

CREATE TABLE IF NOT EXISTS raid_history (
    id SERIAL PRIMARY KEY,
    instance_id VARCHAR(64) NOT NULL,
    raid_id VARCHAR(64) NOT NULL,
    difficulty VARCHAR(16) NOT NULL,
    player_count INTEGER NOT NULL,
    outcome VARCHAR(24) NOT NULL CHECK (outcome IN ('completed', 'failed')),
    duration_sec INTEGER NOT NULL DEFAULT 0,
    deaths_count INTEGER NOT NULL DEFAULT 0,
    completed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
