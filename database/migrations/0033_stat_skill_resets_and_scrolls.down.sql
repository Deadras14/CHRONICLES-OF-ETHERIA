DROP TABLE IF EXISTS reset_scroll_entitlements;
DROP TABLE IF EXISTS character_reset_history;

ALTER TABLE characters
    DROP COLUMN IF EXISTS free_skill_resets_remaining,
    DROP COLUMN IF EXISTS free_stat_resets_remaining;
