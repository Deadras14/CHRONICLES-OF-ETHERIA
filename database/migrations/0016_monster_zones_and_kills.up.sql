CREATE TABLE IF NOT EXISTS character_monster_kills (
    id BIGSERIAL PRIMARY KEY,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    monster_id TEXT NOT NULL,
    zone_id TEXT NOT NULL,
    kill_nonce TEXT NOT NULL,
    xp_awarded INTEGER NOT NULL DEFAULT 0,
    gold_awarded INTEGER NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    UNIQUE (character_id, kill_nonce)
);

CREATE INDEX IF NOT EXISTS idx_monster_kills_char ON character_monster_kills(character_id, monster_id);
