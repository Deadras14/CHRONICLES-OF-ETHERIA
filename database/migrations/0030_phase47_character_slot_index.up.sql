-- Phase 47 Addition: Persistent Character Slot Index (1..6) & Unique Active Account+Slot Constraint

ALTER TABLE characters
    ADD COLUMN IF NOT EXISTS slot_index INTEGER NOT NULL DEFAULT 1;

WITH ranked AS (
    SELECT id, ROW_NUMBER() OVER (PARTITION BY account_id ORDER BY created_at ASC, id ASC) AS rn
    FROM characters
    WHERE deleted_at IS NULL
)
UPDATE characters c
SET slot_index = LEAST(r.rn, 6)
FROM ranked r
WHERE c.id = r.id;

-- Give soft-deleted characters negative or 0 slot_index? Keep >= 1 and enforce uniqueness ONLY on active rows
ALTER TABLE characters DROP CONSTRAINT IF EXISTS characters_slot_index_check;
ALTER TABLE characters ADD CONSTRAINT characters_slot_index_check CHECK (slot_index BETWEEN 1 AND 6);

CREATE UNIQUE INDEX IF NOT EXISTS idx_characters_account_slot_active
    ON characters(account_id, slot_index)
    WHERE deleted_at IS NULL;
