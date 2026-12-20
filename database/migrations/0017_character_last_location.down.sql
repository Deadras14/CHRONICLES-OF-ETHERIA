ALTER TABLE characters
    DROP COLUMN IF EXISTS location_updated_at,
    DROP COLUMN IF EXISTS last_instance_id,
    DROP COLUMN IF EXISTS world_yaw,
    DROP COLUMN IF EXISTS last_map_id;
