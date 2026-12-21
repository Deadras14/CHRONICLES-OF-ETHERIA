CREATE TABLE IF NOT EXISTS guild_invitations (
    id BIGSERIAL PRIMARY KEY,
    guild_id INTEGER NOT NULL REFERENCES guilds(id) ON DELETE CASCADE,
    inviter_character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    target_character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    status VARCHAR(20) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'declined', 'cancelled', 'expired')),
    expires_at TIMESTAMPTZ NOT NULL DEFAULT (NOW() + INTERVAL '7 days'),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (inviter_character_id <> target_character_id)
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_guild_invitation_pending_target
    ON guild_invitations (guild_id, target_character_id)
    WHERE status = 'pending';

CREATE INDEX IF NOT EXISTS idx_guild_invitation_target
    ON guild_invitations (target_character_id, status, created_at DESC);
