CREATE TABLE IF NOT EXISTS character_professions (
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    profession_id VARCHAR(32) NOT NULL,
    rank_index INTEGER NOT NULL DEFAULT 0 CHECK (rank_index >= 0 AND rank_index <= 4),
    xp INTEGER NOT NULL DEFAULT 0 CHECK (xp >= 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (character_id, profession_id)
);

CREATE TABLE IF NOT EXISTS gathering_node_states (
    node_id VARCHAR(64) PRIMARY KEY,
    profession_id VARCHAR(32) NOT NULL,
    resource_item_id VARCHAR(64) NOT NULL,
    required_rank INTEGER NOT NULL DEFAULT 0,
    respawn_sec INTEGER NOT NULL DEFAULT 15,
    available_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    locked_by_character_id INTEGER REFERENCES characters(id) ON DELETE SET NULL,
    lock_expires_at TIMESTAMPTZ,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS crafting_transactions (
    id BIGSERIAL PRIMARY KEY,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    request_id VARCHAR(96) NOT NULL,
    recipe_id VARCHAR(64) NOT NULL,
    station_id VARCHAR(32) NOT NULL,
    output_item_id VARCHAR(64) NOT NULL,
    quantity INTEGER NOT NULL DEFAULT 1,
    xp_awarded INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (character_id, request_id)
);

CREATE INDEX IF NOT EXISTS idx_crafting_tx_char ON crafting_transactions(character_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_gather_nodes_avail ON gathering_node_states(available_at);
