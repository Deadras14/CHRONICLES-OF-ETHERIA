CREATE TABLE IF NOT EXISTS world_event_claims (
    character_id BIGINT NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    event_run_id TEXT NOT NULL,
    event_id TEXT NOT NULL,
    xp_granted BIGINT NOT NULL DEFAULT 0,
    gold_granted BIGINT NOT NULL DEFAULT 0,
    claimed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (character_id, event_run_id)
);

CREATE TABLE IF NOT EXISTS exploration_discoveries (
    character_id BIGINT NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    landmark_id TEXT NOT NULL,
    discovered_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (character_id, landmark_id)
);
