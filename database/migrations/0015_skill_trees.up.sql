CREATE TABLE IF NOT EXISTS character_skill_trees (
    character_id BIGINT PRIMARY KEY REFERENCES characters(id) ON DELETE CASCADE,
    unspent_points INTEGER NOT NULL DEFAULT 1 CHECK (unspent_points >= 0),
    allocations JSONB NOT NULL DEFAULT '{}'::jsonb,
    hotbar_slots JSONB NOT NULL DEFAULT '[]'::jsonb,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
