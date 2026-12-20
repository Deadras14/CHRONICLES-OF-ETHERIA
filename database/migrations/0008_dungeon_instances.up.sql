CREATE TABLE IF NOT EXISTS dungeon_instances (
    instance_id VARCHAR(64) PRIMARY KEY,
    dungeon_id VARCHAR(64) NOT NULL,
    owner_character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    state VARCHAR(24) NOT NULL DEFAULT 'active',
    current_stage INTEGER NOT NULL DEFAULT 0,
    boss_defeated BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS dungeon_instance_members (
    instance_id VARCHAR(64) NOT NULL REFERENCES dungeon_instances(instance_id) ON DELETE CASCADE,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (instance_id, character_id)
);

CREATE TABLE IF NOT EXISTS dungeon_reward_claims (
    instance_id VARCHAR(64) NOT NULL REFERENCES dungeon_instances(instance_id) ON DELETE CASCADE,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    claim_key VARCHAR(48) NOT NULL,
    claimed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (instance_id, character_id, claim_key)
);

CREATE INDEX IF NOT EXISTS idx_dungeon_inst_owner ON dungeon_instances(owner_character_id, state);
