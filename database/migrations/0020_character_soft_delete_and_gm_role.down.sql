DROP INDEX IF EXISTS idx_characters_normalized_name_active;
DROP INDEX IF EXISTS idx_characters_deleted_at;
ALTER TABLE characters DROP COLUMN IF EXISTS deleted_at;
