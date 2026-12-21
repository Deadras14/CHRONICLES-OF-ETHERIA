DELETE FROM chat_messages WHERE channel = 'guild';

ALTER TABLE chat_messages
    DROP CONSTRAINT IF EXISTS chat_messages_channel_check;

ALTER TABLE chat_messages
    ADD CONSTRAINT chat_messages_channel_check
    CHECK (channel IN ('local', 'global', 'party', 'whisper', 'system'));
