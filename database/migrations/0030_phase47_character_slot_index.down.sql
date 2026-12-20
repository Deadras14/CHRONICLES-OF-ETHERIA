DROP INDEX IF EXISTS idx_characters_account_slot_active;
ALTER TABLE characters DROP CONSTRAINT IF EXISTS characters_slot_index_check;
ALTER TABLE characters DROP COLUMN IF EXISTS slot_index;
