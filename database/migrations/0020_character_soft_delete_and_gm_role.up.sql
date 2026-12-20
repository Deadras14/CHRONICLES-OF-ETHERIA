-- Account Management Update: Soft-Delete Recovery Window + GAME_MASTER Role Assignment

ALTER TABLE characters
    ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMPTZ;

CREATE INDEX IF NOT EXISTS idx_characters_deleted_at ON characters(deleted_at);

-- Allow reusing character names after soft deletion while keeping active names unique
ALTER TABLE characters DROP CONSTRAINT IF EXISTS characters_normalized_name_key;
DROP INDEX IF EXISTS idx_characters_normalized_name_active;
CREATE UNIQUE INDEX idx_characters_normalized_name_active
    ON characters(normalized_name)
    WHERE deleted_at IS NULL;

-- Assign GAME_MASTER role to existing account ralphalmarez29 (never creates fake accounts)
DO $$
DECLARE
    v_id INTEGER;
    v_prev_role VARCHAR(32);
    v_count INTEGER;
BEGIN
    SELECT COUNT(*) INTO v_count FROM accounts WHERE normalized_username = 'ralphalmarez29';
    IF v_count = 1 THEN
        SELECT id, role INTO v_id, v_prev_role FROM accounts WHERE normalized_username = 'ralphalmarez29';
        UPDATE accounts SET role = 'game_master', updated_at = NOW() WHERE id = v_id;
        INSERT INTO admin_audit_logs (
            admin_account_id, admin_role, action, target_account_id,
            before_state, after_state, result
        ) VALUES (
            v_id, 'system', 'assign_gm_role', v_id,
            jsonb_build_object('role', v_prev_role),
            jsonb_build_object('role', 'game_master', 'username', 'ralphalmarez29'),
            'success'
        );
    END IF;
END $$;
