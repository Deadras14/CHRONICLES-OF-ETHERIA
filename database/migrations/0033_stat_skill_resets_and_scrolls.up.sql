-- 0033: Authoritative Free Stat/Skill Resets (3/3 per character), Reset Scrolls & Audit History

ALTER TABLE characters
    ADD COLUMN IF NOT EXISTS free_stat_resets_remaining INTEGER NOT NULL DEFAULT 3 CHECK (free_stat_resets_remaining BETWEEN 0 AND 3),
    ADD COLUMN IF NOT EXISTS free_skill_resets_remaining INTEGER NOT NULL DEFAULT 3 CHECK (free_skill_resets_remaining BETWEEN 0 AND 3);

CREATE TABLE IF NOT EXISTS character_reset_history (
    id SERIAL PRIMARY KEY,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    account_id INTEGER NOT NULL,
    reset_type VARCHAR(16) NOT NULL CHECK (reset_type IN ('stat', 'skill')),
    funding_source VARCHAR(24) NOT NULL CHECK (funding_source IN ('free_reset', 'reset_scroll')),
    scroll_item_id VARCHAR(64) NOT NULL DEFAULT '',
    idempotency_key VARCHAR(128) NOT NULL UNIQUE,
    previous_state JSONB NOT NULL DEFAULT '{}'::jsonb,
    resulting_state JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_char_reset_history_char ON character_reset_history (character_id, created_at DESC);

CREATE TABLE IF NOT EXISTS reset_scroll_entitlements (
    id SERIAL PRIMARY KEY,
    account_id INTEGER NOT NULL,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    item_id VARCHAR(64) NOT NULL CHECK (item_id IN ('item_stat_reset_scroll', 'item_skill_reset_scroll')),
    acquisition_method VARCHAR(32) NOT NULL CHECK (acquisition_method IN (
        'gameplay_gold', 'dungeon_reward', 'achievement_reward', 'quest_reward', 'verified_payment'
    )),
    order_id VARCHAR(128) NOT NULL DEFAULT '',
    provider_tx_id VARCHAR(128) NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_reset_scroll_ent_char ON reset_scroll_entitlements (character_id, created_at DESC);
