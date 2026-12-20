CREATE TABLE IF NOT EXISTS character_inventory (
    id SERIAL PRIMARY KEY,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    slot_index INTEGER NOT NULL CHECK (slot_index >= 0 AND slot_index < 64),
    item_id VARCHAR(64) NOT NULL,
    quantity INTEGER NOT NULL DEFAULT 1 CHECK (quantity > 0),
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (character_id, slot_index)
);

CREATE INDEX IF NOT EXISTS idx_character_inventory_char ON character_inventory (character_id, slot_index);

CREATE TABLE IF NOT EXISTS character_equipment (
    id SERIAL PRIMARY KEY,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    slot_name VARCHAR(24) NOT NULL CHECK (slot_name IN (
        'main_hand', 'off_hand', 'head', 'chest', 'legs',
        'hands', 'feet', 'necklace', 'ring_1', 'ring_2'
    )),
    item_id VARCHAR(64) NOT NULL,
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    equipped_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (character_id, slot_name)
);

CREATE INDEX IF NOT EXISTS idx_character_equipment_char ON character_equipment (character_id);
