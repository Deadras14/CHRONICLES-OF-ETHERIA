-- Phase 47 Addition: Male/Female Character Appearance & Separate Authoritative GM Testing Loadout

ALTER TABLE characters
    ADD COLUMN IF NOT EXISTS appearance_type VARCHAR(16) NOT NULL DEFAULT 'male'
    CHECK (appearance_type IN ('male', 'female'));

CREATE TABLE IF NOT EXISTS gm_test_loadouts (
    character_id INTEGER PRIMARY KEY REFERENCES characters(id) ON DELETE CASCADE,
    account_id INTEGER NOT NULL REFERENCES accounts(id) ON DELETE CASCADE,
    active_mode VARCHAR(16) NOT NULL DEFAULT 'gm_test' CHECK (active_mode IN ('normal', 'gm_test')),
    granted_items_json JSONB NOT NULL DEFAULT '[]'::jsonb,
    missing_legendary_slots JSONB NOT NULL DEFAULT '[]'::jsonb,
    max_skills_json JSONB NOT NULL DEFAULT '{}'::jsonb,
    granted_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
