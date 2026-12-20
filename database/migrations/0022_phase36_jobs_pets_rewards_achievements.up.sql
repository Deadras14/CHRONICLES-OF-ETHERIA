-- Phase 36: Job Advancement (Jobs 1-4), Pet Companions & Hatching, Daily/Weekly Rewards, Achievements & GM Legendary Pet

ALTER TABLE characters
    ADD COLUMN IF NOT EXISTS job_stage INTEGER NOT NULL DEFAULT 1 CHECK (job_stage BETWEEN 1 AND 4),
    ADD COLUMN IF NOT EXISTS job_title TEXT NOT NULL DEFAULT '';

CREATE TABLE IF NOT EXISTS character_pets (
    id BIGSERIAL PRIMARY KEY,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    pet_species_id TEXT NOT NULL,
    nickname TEXT NOT NULL DEFAULT '',
    rarity VARCHAR(24) NOT NULL CHECK (rarity IN ('rare', 'epic', 'legendary', 'gm_legendary')),
    level INTEGER NOT NULL DEFAULT 1 CHECK (level BETWEEN 1 AND 50),
    xp INTEGER NOT NULL DEFAULT 0 CHECK (xp >= 0),
    is_active BOOLEAN NOT NULL DEFAULT FALSE,
    acquired_via TEXT NOT NULL DEFAULT 'egg_hatch',
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_character_pets_char ON character_pets(character_id);
CREATE UNIQUE INDEX IF NOT EXISTS idx_character_pets_one_active ON character_pets(character_id) WHERE is_active = TRUE;

CREATE TABLE IF NOT EXISTS character_pet_materials (
    character_id INTEGER PRIMARY KEY REFERENCES characters(id) ON DELETE CASCADE,
    eggs_count INTEGER NOT NULL DEFAULT 0 CHECK (eggs_count >= 0),
    hatch_catalysts INTEGER NOT NULL DEFAULT 0 CHECK (hatch_catalysts >= 0),
    pet_xp_treats INTEGER NOT NULL DEFAULT 0 CHECK (pet_xp_treats >= 0),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS daily_login_claims (
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    claim_day INTEGER NOT NULL CHECK (claim_day BETWEEN 1 AND 28),
    claim_date DATE NOT NULL,
    reward_summary TEXT NOT NULL,
    claimed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (account_id, claim_date)
);

CREATE TABLE IF NOT EXISTS weekly_objective_claims (
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    week_key VARCHAR(16) NOT NULL,
    objective_id TEXT NOT NULL,
    progress INTEGER NOT NULL DEFAULT 0 CHECK (progress >= 0),
    claimed BOOLEAN NOT NULL DEFAULT FALSE,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (character_id, week_key, objective_id)
);

CREATE TABLE IF NOT EXISTS character_achievements (
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    achievement_id TEXT NOT NULL,
    unlocked_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (character_id, achievement_id)
);

-- Authoritative idempotent GM Legendary Pet & Testing Materials grant for ralphalmarez29
DO $$
DECLARE
    v_acct_id INTEGER;
    v_role TEXT;
    v_gm_char_id INTEGER;
    v_exists BOOLEAN;
BEGIN
    SELECT id, role INTO v_acct_id, v_role
    FROM accounts
    WHERE normalized_username = 'ralphalmarez29'
      AND LOWER(role) IN ('gm', 'game_master');

    IF v_acct_id IS NOT NULL THEN
        SELECT id INTO v_gm_char_id
        FROM characters
        WHERE account_id = v_acct_id AND is_test_character = TRUE AND deleted_at IS NULL
        ORDER BY id ASC LIMIT 1;

        IF v_gm_char_id IS NOT NULL THEN
            SELECT EXISTS(
                SELECT 1 FROM character_pets
                WHERE character_id = v_gm_char_id AND pet_species_id = 'pet_gm_sovereign_dragon'
            ) INTO v_exists;

            IF NOT v_exists THEN
                INSERT INTO character_pets (account_id, character_id, pet_species_id, nickname, rarity, level, xp, is_active, acquired_via)
                VALUES (v_acct_id, v_gm_char_id, 'pet_gm_sovereign_dragon', 'Sovereign Aether Wyrm', 'gm_legendary', 50, 0, TRUE, 'gm_grant');

                INSERT INTO character_pet_materials (character_id, eggs_count, hatch_catalysts, pet_xp_treats)
                VALUES (v_gm_char_id, 10, 10, 50)
                ON CONFLICT (character_id) DO NOTHING;

                INSERT INTO admin_audit_logs (admin_account_id, admin_role, action, target_account_id, target_character_id, before_state, after_state, result)
                VALUES (
                    v_acct_id, 'gm', 'gm_pet_grant', v_acct_id, v_gm_char_id,
                    '{}',
                    '{"pet_species_id":"pet_gm_sovereign_dragon","rarity":"gm_legendary","level":50,"materials":{"eggs":10,"catalysts":10,"treats":50}}',
                    'success'
                );
            END IF;
        END IF;
    END IF;
END $$;
