ALTER TABLE character_inventory
    ADD COLUMN IF NOT EXISTS instance_uuid UUID NOT NULL DEFAULT gen_random_uuid(),
    ADD COLUMN IF NOT EXISTS enhancement_level INTEGER NOT NULL DEFAULT 0 CHECK (enhancement_level >= 0 AND enhancement_level <= 10);

ALTER TABLE character_equipment
    ADD COLUMN IF NOT EXISTS instance_uuid UUID NOT NULL DEFAULT gen_random_uuid(),
    ADD COLUMN IF NOT EXISTS enhancement_level INTEGER NOT NULL DEFAULT 0 CHECK (enhancement_level >= 0 AND enhancement_level <= 10);

CREATE TABLE IF NOT EXISTS character_enhancement_history (
    id SERIAL PRIMARY KEY,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    instance_uuid UUID NOT NULL,
    item_id VARCHAR(64) NOT NULL,
    from_level INTEGER NOT NULL CHECK (from_level >= 0 AND from_level <= 10),
    to_level INTEGER NOT NULL CHECK (to_level >= 0 AND to_level <= 10),
    succeeded BOOLEAN NOT NULL,
    used_protection BOOLEAN NOT NULL DEFAULT FALSE,
    used_lucky BOOLEAN NOT NULL DEFAULT FALSE,
    gold_spent BIGINT NOT NULL DEFAULT 0 CHECK (gold_spent >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_char_enhance_history_char ON character_enhancement_history (character_id, created_at DESC);
