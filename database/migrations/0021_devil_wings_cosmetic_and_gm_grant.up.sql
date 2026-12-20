-- Premium Cosmetic Store: Devil Wings Product Config, Direct Purchase Orders & GM Grant

CREATE TABLE IF NOT EXISTS cosmetic_products (
    product_id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    description TEXT NOT NULL,
    category TEXT NOT NULL,
    rarity VARCHAR(32) NOT NULL DEFAULT 'Common',
    slot TEXT NOT NULL,
    asset_ref TEXT NOT NULL,
    currency TEXT NOT NULL DEFAULT 'ether_gems',
    price_amount INTEGER NOT NULL CHECK (price_amount >= 0),
    available BOOLEAN NOT NULL DEFAULT TRUE,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

INSERT INTO cosmetic_products (
    product_id, name, description, category, rarity, slot, asset_ref, currency, price_amount, available
) VALUES (
    'cosmetic_devil_wings',
    'Devil Wings',
    'Crimson abyssal wings forged in the Outer Veil. Permanent cosmetic unlock with zero stat bonuses.',
    'Cosmetic Wings',
    'Legendary',
    'wings',
    'res://assets/cosmetics/devil_wings/Godot4/SM_DevilWings01_LP_C2.glb',
    'ether_gems',
    450,
    TRUE
) ON CONFLICT (product_id) DO NOTHING;

CREATE TABLE IF NOT EXISTS cosmetic_purchase_orders (
    order_id TEXT PRIMARY KEY,
    idempotency_key TEXT NOT NULL UNIQUE,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    product_id TEXT NOT NULL REFERENCES cosmetic_products(product_id),
    provider TEXT NOT NULL,
    platform TEXT NOT NULL DEFAULT 'pc',
    currency VARCHAR(16) NOT NULL DEFAULT 'PHP',
    price_amount INTEGER NOT NULL CHECK (price_amount > 0),
    status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'verified', 'refunded', 'chargeback', 'failed')),
    provider_tx_id TEXT NOT NULL DEFAULT '',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    verified_at TIMESTAMPTZ
);

CREATE INDEX IF NOT EXISTS idx_cosmetic_purchase_orders_acct ON cosmetic_purchase_orders(account_id, created_at DESC);

-- Authoritative one-time GM grant for ralphalmarez29 (verified role = gm/game_master)
DO $$
DECLARE
    v_id INTEGER;
    v_role TEXT;
    v_inserted INTEGER;
BEGIN
    SELECT id, role INTO v_id, v_role
    FROM accounts
    WHERE normalized_username = 'ralphalmarez29'
      AND LOWER(role) IN ('gm', 'game_master');

    IF v_id IS NOT NULL THEN
        INSERT INTO cosmetic_ownership (account_id, product_id, acquired_via)
        VALUES (v_id, 'cosmetic_devil_wings', 'gm_grant')
        ON CONFLICT (account_id, product_id) DO NOTHING;

        GET DIAGNOSTICS v_inserted = ROW_COUNT;
        IF v_inserted > 0 THEN
            INSERT INTO purchase_audit_logs (actor_account_id, action, target_id, details)
            VALUES (
                v_id,
                'gm_cosmetic_grant',
                'cosmetic_devil_wings',
                jsonb_build_object('username', 'ralphalmarez29', 'role', v_role, 'grant_type', 'automatic_gm_unlock')
            );
        END IF;
    END IF;
END $$;
