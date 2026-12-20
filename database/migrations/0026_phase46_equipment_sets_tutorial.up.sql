-- Phase 46: Equipment Sets, Persisted Rarity Bonuses, Belt/Cape Slots & 25-Step Beginner Tutorial

CREATE TABLE IF NOT EXISTS character_tutorial_progress (
    character_id INTEGER PRIMARY KEY REFERENCES characters(id) ON DELETE CASCADE,
    current_step INTEGER NOT NULL DEFAULT 1 CHECK (current_step BETWEEN 1 AND 25),
    completed_steps JSONB NOT NULL DEFAULT '[]'::jsonb,
    status VARCHAR(24) NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'paused', 'skipped', 'completed')),
    tips_enabled BOOLEAN NOT NULL DEFAULT TRUE,
    reward_claimed BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS character_equipment_bonuses (
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    slot_name VARCHAR(32) NOT NULL CHECK (slot_name IN (
        'main_hand', 'off_hand', 'head', 'chest', 'legs', 'hands', 'feet',
        'belt', 'cape', 'necklace', 'ring_1', 'ring_2'
    )),
    item_id VARCHAR(64) NOT NULL,
    rarity VARCHAR(24) NOT NULL DEFAULT 'common',
    enhancement_level INTEGER NOT NULL DEFAULT 0 CHECK (enhancement_level BETWEEN 0 AND 10),
    set_id VARCHAR(64) NOT NULL DEFAULT '',
    bonus_stats_json JSONB NOT NULL DEFAULT '{}'::jsonb,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (character_id, slot_name)
);
