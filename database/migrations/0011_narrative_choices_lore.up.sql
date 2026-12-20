CREATE TABLE IF NOT EXISTS character_story_choices (
    character_id BIGINT NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    choice_id TEXT NOT NULL,
    option_id TEXT NOT NULL,
    faction_id TEXT NOT NULL DEFAULT '',
    reputation_delta INT NOT NULL DEFAULT 0,
    chosen_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (character_id, choice_id)
);

CREATE TABLE IF NOT EXISTS character_lore_discoveries (
    character_id BIGINT NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    lore_id TEXT NOT NULL,
    discovered_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (character_id, lore_id)
);
