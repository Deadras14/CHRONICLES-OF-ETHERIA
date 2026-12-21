-- Player-to-Player Marketplace (Authoritative Atomic Escrow & Transaction Ledger)
CREATE TABLE IF NOT EXISTS marketplace_listings (
    id BIGSERIAL PRIMARY KEY,
    seller_account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    seller_character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    item_id TEXT NOT NULL,
    item_name TEXT NOT NULL,
    category TEXT NOT NULL DEFAULT 'other',
    rarity TEXT NOT NULL DEFAULT 'common',
    min_level INTEGER NOT NULL DEFAULT 1,
    enhancement_level INTEGER NOT NULL DEFAULT 0,
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    unit_price BIGINT NOT NULL CHECK (unit_price > 0),
    total_price BIGINT NOT NULL CHECK (total_price > 0),
    status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'sold', 'cancelled', 'expired')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMPTZ NOT NULL DEFAULT NOW() + INTERVAL '48 hours',
    sold_at TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_mkt_listings_status_cat ON marketplace_listings(status, category, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_mkt_listings_seller ON marketplace_listings(seller_character_id, status);

CREATE TABLE IF NOT EXISTS marketplace_transactions (
    id BIGSERIAL PRIMARY KEY,
    listing_id BIGINT NOT NULL REFERENCES marketplace_listings(id) ON DELETE CASCADE,
    seller_character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    buyer_character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    item_id TEXT NOT NULL,
    quantity INTEGER NOT NULL CHECK (quantity > 0),
    total_price BIGINT NOT NULL CHECK (total_price > 0),
    fee_amount BIGINT NOT NULL DEFAULT 0,
    seller_proceeds BIGINT NOT NULL CHECK (seller_proceeds >= 0),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_mkt_tx_seller ON marketplace_transactions(seller_character_id, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_mkt_tx_buyer ON marketplace_transactions(buyer_character_id, created_at DESC);
