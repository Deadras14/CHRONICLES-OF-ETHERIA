ALTER TABLE characters DROP COLUMN IF EXISTS assigned_server_id;
DROP TABLE IF EXISTS server_active_sessions;
DROP TABLE IF EXISTS server_population_settings;
DROP TABLE IF EXISTS game_servers;
