CREATE TABLE IF NOT EXISTS friend_requests (
    id BIGSERIAL PRIMARY KEY,
    sender_character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    target_character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    status VARCHAR(20) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'declined', 'cancelled')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CHECK (sender_character_id <> target_character_id)
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_friend_req_pending_pair
    ON friend_requests (LEAST(sender_character_id, target_character_id), GREATEST(sender_character_id, target_character_id))
    WHERE status = 'pending';

CREATE TABLE IF NOT EXISTS friendships (
    character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    friend_character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (character_id, friend_character_id),
    CHECK (character_id <> friend_character_id)
);

CREATE TABLE IF NOT EXISTS player_blocks (
    blocker_character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    blocked_character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (blocker_character_id, blocked_character_id),
    CHECK (blocker_character_id <> blocked_character_id)
);

CREATE TABLE IF NOT EXISTS parties (
    party_id VARCHAR(64) PRIMARY KEY,
    leader_character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    max_size INTEGER NOT NULL DEFAULT 5 CHECK (max_size >= 2 AND max_size <= 8),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    disbanded_at TIMESTAMPTZ
);

CREATE TABLE IF NOT EXISTS party_members (
    party_id VARCHAR(64) NOT NULL REFERENCES parties(party_id) ON DELETE CASCADE,
    character_id INTEGER NOT NULL UNIQUE REFERENCES characters(id) ON DELETE CASCADE,
    joined_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    PRIMARY KEY (party_id, character_id)
);

CREATE TABLE IF NOT EXISTS party_invitations (
    invite_id VARCHAR(64) PRIMARY KEY,
    party_id VARCHAR(64) NOT NULL REFERENCES parties(party_id) ON DELETE CASCADE,
    inviter_character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    target_character_id INTEGER NOT NULL REFERENCES characters(id) ON DELETE CASCADE,
    status VARCHAR(20) NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'accepted', 'declined', 'cancelled', 'expired')),
    expires_at TIMESTAMPTZ NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS chat_messages (
    id BIGSERIAL PRIMARY KEY,
    channel VARCHAR(20) NOT NULL CHECK (channel IN ('local', 'global', 'party', 'whisper', 'system')),
    sender_character_id INTEGER REFERENCES characters(id) ON DELETE SET NULL,
    target_character_id INTEGER REFERENCES characters(id) ON DELETE SET NULL,
    party_id VARCHAR(64),
    content VARCHAR(240) NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_chat_messages_channel_time ON chat_messages(channel, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_party_invites_target ON party_invitations(target_character_id, status);
