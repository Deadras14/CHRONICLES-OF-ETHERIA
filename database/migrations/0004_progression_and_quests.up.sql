ALTER TABLE characters
    ADD COLUMN IF NOT EXISTS gold BIGINT NOT NULL DEFAULT 0 CHECK (gold >= 0);

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM pg_constraint WHERE conname = 'characters_level_cap_100'
    ) THEN
        ALTER TABLE characters
            ADD CONSTRAINT characters_level_cap_100 CHECK (level >= 1 AND level <= 100);
    END IF;
END $$;

CREATE TABLE IF NOT EXISTS character_quests (
    id SERIAL PRIMARY KEY,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    quest_id VARCHAR(64) NOT NULL,
    status VARCHAR(20) NOT NULL CHECK (status IN ('active', 'completed', 'claimed')),
    objectives_progress JSONB NOT NULL DEFAULT '{}'::jsonb,
    accepted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    completed_at TIMESTAMPTZ,
    claimed_at TIMESTAMPTZ,
    last_daily_reset_date DATE,
    completion_count INTEGER NOT NULL DEFAULT 0 CHECK (completion_count >= 0),
    UNIQUE (character_id, quest_id)
);

CREATE INDEX IF NOT EXISTS idx_character_quests_char_status ON character_quests (character_id, status);

CREATE TABLE IF NOT EXISTS character_reward_history (
    id SERIAL PRIMARY KEY,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    quest_id VARCHAR(64) NOT NULL,
    xp_awarded BIGINT NOT NULL DEFAULT 0 CHECK (xp_awarded >= 0),
    gold_awarded BIGINT NOT NULL DEFAULT 0 CHECK (gold_awarded >= 0),
    claimed_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_character_reward_history_char ON character_reward_history (character_id, claimed_at DESC);
