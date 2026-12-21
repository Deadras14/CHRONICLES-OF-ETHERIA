-- Phase 49 Addition: Persistent Mount Ownership & Collection
CREATE TABLE IF NOT EXISTS character_mounts (
    id BIGSERIAL PRIMARY KEY,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    mount_id TEXT NOT NULL,
    rarity TEXT NOT NULL DEFAULT 'common',
    acquired_via TEXT NOT NULL DEFAULT 'gameplay',
    is_active BOOLEAN NOT NULL DEFAULT FALSE,
    acquired_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (character_id, mount_id)
);

CREATE INDEX IF NOT EXISTS idx_character_mounts_char ON character_mounts(character_id);
CREATE INDEX IF NOT EXISTS idx_character_mounts_acct ON character_mounts(account_id);
