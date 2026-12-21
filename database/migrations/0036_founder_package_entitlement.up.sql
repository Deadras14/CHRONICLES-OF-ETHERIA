-- 0036: Idempotent account-level entitlement table for special_legendary_founder_package
CREATE TABLE IF NOT EXISTS account_entitlements (
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    entitlement_id VARCHAR(64) NOT NULL,
    granted_via VARCHAR(64) NOT NULL DEFAULT 'system',
    metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
    granted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (account_id, entitlement_id)
);

-- Idempotently grant special_legendary_founder_package to canonical ralphalmarez29 account if present (without altering role)
INSERT INTO account_entitlements (account_id, entitlement_id, granted_via, metadata)
SELECT id, 'special_legendary_founder_package', 'canonical_username_match', '{"package":"legendary_12slot_wings_pet"}'::jsonb
FROM accounts
WHERE LOWER(normalized_username) = 'ralphalmarez29'
ON CONFLICT (account_id, entitlement_id) DO NOTHING;
