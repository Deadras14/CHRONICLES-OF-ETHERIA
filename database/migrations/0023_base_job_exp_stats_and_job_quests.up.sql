-- Phase 36 Expansion: Separate Job Level/EXP, 6 Primary Stats (5 SP/Base Level), Auto-Preset, Job Quests

ALTER TABLE characters
    ADD COLUMN IF NOT EXISTS job_level INTEGER NOT NULL DEFAULT 1 CHECK (job_level BETWEEN 1 AND 50),
    ADD COLUMN IF NOT EXISTS job_exp BIGINT NOT NULL DEFAULT 0 CHECK (job_exp >= 0),
    ADD COLUMN IF NOT EXISTS unspent_stat_points INTEGER NOT NULL DEFAULT 0 CHECK (unspent_stat_points >= 0),
    ADD COLUMN IF NOT EXISTS stat_str INTEGER NOT NULL DEFAULT 5 CHECK (stat_str BETWEEN 1 AND 99),
    ADD COLUMN IF NOT EXISTS stat_agi INTEGER NOT NULL DEFAULT 5 CHECK (stat_agi BETWEEN 1 AND 99),
    ADD COLUMN IF NOT EXISTS stat_vit INTEGER NOT NULL DEFAULT 5 CHECK (stat_vit BETWEEN 1 AND 99),
    ADD COLUMN IF NOT EXISTS stat_int INTEGER NOT NULL DEFAULT 5 CHECK (stat_int BETWEEN 1 AND 99),
    ADD COLUMN IF NOT EXISTS stat_dex INTEGER NOT NULL DEFAULT 5 CHECK (stat_dex BETWEEN 1 AND 99),
    ADD COLUMN IF NOT EXISTS stat_luk INTEGER NOT NULL DEFAULT 5 CHECK (stat_luk BETWEEN 1 AND 99),
    ADD COLUMN IF NOT EXISTS stat_preset VARCHAR(32) NOT NULL DEFAULT 'manual';

CREATE TABLE IF NOT EXISTS character_job_quests (
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    quest_id TEXT NOT NULL,
    class_id VARCHAR(32) NOT NULL,
    target_stage INTEGER NOT NULL CHECK (target_stage IN (1, 2)),
    status VARCHAR(24) NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'completed')),
    progress INTEGER NOT NULL DEFAULT 0 CHECK (progress >= 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (character_id, quest_id)
);

-- Preserve existing characters: grant retroactive unspent_stat_points = (level - 1) * 5 where still at default 0 and level > 1
UPDATE characters
SET unspent_stat_points = (level - 1) * 5
WHERE level > 1 AND unspent_stat_points = 0
  AND stat_str = 5 AND stat_agi = 5 AND stat_vit = 5 AND stat_int = 5 AND stat_dex = 5 AND stat_luk = 5;
