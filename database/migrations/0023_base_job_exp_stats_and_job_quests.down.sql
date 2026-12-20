DROP TABLE IF EXISTS character_job_quests;
ALTER TABLE characters
    DROP COLUMN IF EXISTS stat_preset,
    DROP COLUMN IF EXISTS stat_luk,
    DROP COLUMN IF EXISTS stat_dex,
    DROP COLUMN IF EXISTS stat_int,
    DROP COLUMN IF EXISTS stat_vit,
    DROP COLUMN IF EXISTS stat_agi,
    DROP COLUMN IF EXISTS stat_str,
    DROP COLUMN IF EXISTS unspent_stat_points,
    DROP COLUMN IF EXISTS job_exp,
    DROP COLUMN IF EXISTS job_level;
