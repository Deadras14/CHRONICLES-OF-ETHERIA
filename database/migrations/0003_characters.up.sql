CREATE TABLE IF NOT EXISTS characters (
    id SERIAL PRIMARY KEY,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    name VARCHAR(24) NOT NULL,
    normalized_name VARCHAR(24) NOT NULL,
    class_id VARCHAR(20) NOT NULL CHECK (class_id IN ('warrior', 'mage', 'archer', 'thief', 'cleric')),
    level INTEGER NOT NULL DEFAULT 1 CHECK (level >= 1),
    experience BIGINT NOT NULL DEFAULT 0 CHECK (experience >= 0),
    appearance JSONB NOT NULL DEFAULT '{}'::jsonb,
    current_region VARCHAR(32) NOT NULL DEFAULT 'ph-mnl',
    world_x DOUBLE PRECISION NOT NULL DEFAULT 0.0,
    world_y DOUBLE PRECISION NOT NULL DEFAULT 0.1,
    world_z DOUBLE PRECISION NOT NULL DEFAULT 6.0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    last_played_at TIMESTAMPTZ
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_characters_normalized_name ON characters (normalized_name);
CREATE INDEX IF NOT EXISTS idx_characters_account_id ON characters (account_id, created_at);

DROP TRIGGER IF EXISTS update_characters_timestamp_trigger ON characters;
CREATE TRIGGER update_characters_timestamp_trigger
    BEFORE UPDATE ON characters
    FOR EACH ROW
    EXECUTE FUNCTION update_accounts_timestamp();
