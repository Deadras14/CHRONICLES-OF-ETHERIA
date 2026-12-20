DROP INDEX IF EXISTS idx_death_events_char;
DROP TABLE IF EXISTS character_death_events;
ALTER TABLE characters
    DROP COLUMN IF EXISTS is_dead,
    DROP COLUMN IF EXISTS save_z,
    DROP COLUMN IF EXISTS save_y,
    DROP COLUMN IF EXISTS save_x,
    DROP COLUMN IF EXISTS save_point_id;
