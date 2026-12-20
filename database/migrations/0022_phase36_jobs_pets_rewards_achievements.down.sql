DROP TABLE IF EXISTS character_achievements;
DROP TABLE IF EXISTS weekly_objective_claims;
DROP TABLE IF EXISTS daily_login_claims;
DROP TABLE IF EXISTS character_pet_materials;
DROP TABLE IF EXISTS character_pets;
ALTER TABLE characters DROP COLUMN IF EXISTS job_title, DROP COLUMN IF EXISTS job_stage;
