DROP TABLE IF EXISTS character_reward_history;
DROP TABLE IF EXISTS character_quests;
ALTER TABLE characters DROP CONSTRAINT IF EXISTS characters_level_cap_100;
ALTER TABLE characters DROP COLUMN IF EXISTS gold;
