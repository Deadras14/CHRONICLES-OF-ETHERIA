ALTER TABLE accounts
    ADD COLUMN IF NOT EXISTS role VARCHAR(20) NOT NULL DEFAULT 'player';

CREATE TABLE IF NOT EXISTS premium_wallets (
    account_id INTEGER PRIMARY KEY REFERENCES accounts(id) ON DELETE CASCADE,
    ether_gems BIGINT NOT NULL DEFAULT 0 CHECK (ether_gems >= 0),
    etherian_marks BIGINT NOT NULL DEFAULT 0 CHECK (etherian_marks >= 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS premium_wallet_transactions (
    id BIGSERIAL PRIMARY KEY,
    tx_id TEXT NOT NULL UNIQUE,
    idempotency_key TEXT NOT NULL UNIQUE,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    currency_type TEXT NOT NULL CHECK (currency_type IN ('ether_gems', 'etherian_marks', 'ether_coins')),
    amount_delta BIGINT NOT NULL,
    balance_after BIGINT NOT NULL CHECK (balance_after >= 0),
    reason TEXT NOT NULL,
    source_ref TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_wallet_tx_account ON premium_wallet_transactions (account_id, created_at DESC);

CREATE TABLE IF NOT EXISTS payment_orders (
    order_id TEXT PRIMARY KEY,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    package_id TEXT NOT NULL,
    provider TEXT NOT NULL DEFAULT 'sandbox',
    currency VARCHAR(8) NOT NULL DEFAULT 'PHP',
    price_amount INTEGER NOT NULL CHECK (price_amount > 0),
    gems_amount BIGINT NOT NULL CHECK (gems_amount > 0),
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'verified', 'refunded', 'chargeback', 'failed')),
    provider_tx_id TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    verified_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS payment_webhook_events (
    event_id TEXT PRIMARY KEY,
    provider TEXT NOT NULL,
    order_id TEXT NOT NULL,
    signature_valid BOOLEAN NOT NULL,
    processed BOOLEAN NOT NULL DEFAULT FALSE,
    received_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS cosmetic_ownership (
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    product_id TEXT NOT NULL,
    acquired_via TEXT NOT NULL DEFAULT 'shop',
    acquired_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (account_id, product_id)
);

CREATE TABLE IF NOT EXISTS equipped_cosmetics (
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    slot TEXT NOT NULL,
    product_id TEXT NOT NULL,
    equipped_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (character_id, slot)
);

CREATE TABLE IF NOT EXISTS wardrobe_presets (
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    preset_slot INTEGER NOT NULL CHECK (preset_slot >= 1 AND preset_slot <= 6),
    preset_name VARCHAR(32) NOT NULL DEFAULT 'Preset',
    cosmetics_json JSONB NOT NULL DEFAULT '{}'::jsonb,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (character_id, preset_slot)
);

CREATE TABLE IF NOT EXISTS seasonal_pass_progress (
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    season_id TEXT NOT NULL,
    season_xp INTEGER NOT NULL DEFAULT 0 CHECK (season_xp >= 0),
    season_level INTEGER NOT NULL DEFAULT 1 CHECK (season_level >= 1),
    premium_unlocked BOOLEAN NOT NULL DEFAULT FALSE,
    claimed_free JSONB NOT NULL DEFAULT '[]'::jsonb,
    claimed_premium JSONB NOT NULL DEFAULT '[]'::jsonb,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (account_id, season_id)
);

CREATE TABLE IF NOT EXISTS purchase_audit_logs (
    id BIGSERIAL PRIMARY KEY,
    actor_account_id INTEGER NOT NULL,
    action TEXT NOT NULL,
    target_id TEXT NOT NULL DEFAULT '',
    details JSONB NOT NULL DEFAULT '{}'::jsonb,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
