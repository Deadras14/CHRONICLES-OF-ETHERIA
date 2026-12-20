DROP TABLE IF EXISTS character_enhancement_history;
ALTER TABLE character_equipment
    DROP COLUMN IF EXISTS enhancement_level,
    DROP COLUMN IF EXISTS instance_uuid;
ALTER TABLE character_inventory
    DROP COLUMN IF EXISTS enhancement_level,
    DROP COLUMN IF EXISTS instance_uuid;
