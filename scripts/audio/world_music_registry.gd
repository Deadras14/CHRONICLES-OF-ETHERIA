class_name WorldMusicRegistry
extends RefCounted

## Centralized data-driven music & ambient registry for all implemented maps,
## combat states, and boss encounters in Chronicles of Etheria.
## Only genuinely playable maps are marked playable = true.

const MAPS := {
	"asteria": {
		"map_id": "asteria",
		"display_name": "Town of Asteria",
		"default_state": "TOWN",
		"playable": true,
		"bgm_paths": ["res://assets/audio/music/asteria_town.ogg", "res://assets/audio/music/asteria_world.ogg"],
		"ambient_paths": ["res://assets/audio/ambient/asteria_town_amb.ogg"],
		"combat_paths": ["res://assets/audio/music/frontier_combat.ogg"],
		"boss_paths": ["res://assets/audio/music/boss_battle.ogg"],
		"fade_out_sec": 2.0,
		"fade_in_sec": 3.0,
		"volume_db": 0.0,
		"priority": 10,
		"synth_root_hz": 293.66, # D4 peaceful town
	},
	"beginner_meadow": {
		"map_id": "beginner_meadow",
		"display_name": "Beginner Meadow",
		"default_state": "EXPLORATION",
		"playable": true,
		"bgm_paths": ["res://assets/audio/music/beginner_meadow.ogg"],
		"ambient_paths": ["res://assets/audio/ambient/meadow_wind_birds.ogg"],
		"combat_paths": ["res://assets/audio/music/frontier_combat.ogg"],
		"boss_paths": ["res://assets/audio/music/boss_battle.ogg"],
		"fade_out_sec": 2.0,
		"fade_in_sec": 3.0,
		"volume_db": 0.0,
		"priority": 10,
		"synth_root_hz": 329.63, # E4 light adventure
	},
	"whispering_fields": {
		"map_id": "whispering_fields",
		"display_name": "Whispering Fields",
		"default_state": "EXPLORATION",
		"playable": true,
		"bgm_paths": ["res://assets/audio/music/whispering_fields.ogg"],
		"ambient_paths": ["res://assets/audio/ambient/fields_breeze.ogg"],
		"combat_paths": ["res://assets/audio/music/frontier_combat.ogg"],
		"boss_paths": ["res://assets/audio/music/boss_battle.ogg"],
		"fade_out_sec": 2.0,
		"fade_in_sec": 3.0,
		"volume_db": 0.0,
		"priority": 10,
		"synth_root_hz": 349.23, # F4 lively exploration
	},
	"forest_outskirts": {
		"map_id": "forest_outskirts",
		"display_name": "Forest Outskirts",
		"default_state": "EXPLORATION",
		"playable": true,
		"bgm_paths": ["res://assets/audio/music/forest_outskirts.ogg"],
		"ambient_paths": ["res://assets/audio/ambient/forest_leaves_birds.ogg"],
		"combat_paths": ["res://assets/audio/music/frontier_combat.ogg"],
		"boss_paths": ["res://assets/audio/music/boss_battle.ogg"],
		"fade_out_sec": 2.0,
		"fade_in_sec": 3.0,
		"volume_db": 0.0,
		"priority": 10,
		"synth_root_hz": 261.63, # C4 mysterious forest
	},
	"ancient_forest": {
		"map_id": "ancient_forest",
		"display_name": "Ancient Forest",
		"default_state": "EXPLORATION",
		"playable": true,
		"bgm_paths": ["res://assets/audio/music/ancient_forest.ogg"],
		"ambient_paths": ["res://assets/audio/ambient/ancient_forest_magic.ogg"],
		"combat_paths": ["res://assets/audio/music/elite_combat.ogg"],
		"boss_paths": ["res://assets/audio/music/boss_void_titan.ogg"],
		"fade_out_sec": 2.0,
		"fade_in_sec": 3.0,
		"volume_db": 0.0,
		"priority": 15,
		"synth_root_hz": 246.94, # B3 ethereal ancient forest
	},
	"forgotten_catacombs": {
		"map_id": "forgotten_catacombs",
		"display_name": "The Forgotten Catacombs",
		"default_state": "DUNGEON",
		"playable": true,
		"bgm_paths": ["res://assets/audio/music/forgotten_catacombs.ogg"],
		"ambient_paths": ["res://assets/audio/ambient/catacombs_echoes.ogg"],
		"combat_paths": ["res://assets/audio/music/dungeon_combat.ogg"],
		"boss_paths": ["res://assets/audio/music/boss_crypt_lord.ogg"],
		"fade_out_sec": 2.0,
		"fade_in_sec": 3.0,
		"volume_db": 0.0,
		"priority": 20,
		"synth_root_hz": 220.0, # A3 dark underground
	},
}

const SPECIAL_TRACKS := {
	"combat": ["res://assets/audio/music/frontier_combat.ogg"],
	"elite_combat": ["res://assets/audio/music/elite_combat.ogg"],
	"dungeon_combat": ["res://assets/audio/music/dungeon_combat.ogg"],
	"boss_battle": ["res://assets/audio/music/boss_battle.ogg"],
	"boss_void_titan": ["res://assets/audio/music/boss_void_titan.ogg"],
	"boss_crypt_lord": ["res://assets/audio/music/boss_crypt_lord.ogg"],
	"victory": ["res://assets/audio/music/victory_fanfare.ogg"],
	"defeat": ["res://assets/audio/music/defeat_sting.ogg"],
}


static func get_map_entry(map_id: String) -> Dictionary:
	return MAPS.get(map_id.to_lower().strip_edges(), {})


static func is_playable_map(map_id: String) -> bool:
	var e := get_map_entry(map_id)
	return not e.is_empty() and bool(e.get("playable", false))


static func list_missing_external_assets() -> Array[String]:
	var missing: Array[String] = []
	for k in MAPS.keys():
		var e: Dictionary = MAPS[k]
		var found_bgm := false
		for p in e.get("bgm_paths", []):
			if ResourceLoader.exists(str(p)):
				found_bgm = true
				break
		if not found_bgm and (e.get("bgm_paths", []) as Array).size() > 0:
			missing.append(str(e["bgm_paths"][0]))
		for ap in e.get("ambient_paths", []):
			if not ResourceLoader.exists(str(ap)):
				missing.append(str(ap))
	for sk in SPECIAL_TRACKS.keys():
		var found := false
		for sp in SPECIAL_TRACKS[sk]:
			if ResourceLoader.exists(str(sp)):
				found = true
				break
		if not found:
			missing.append(str(SPECIAL_TRACKS[sk][0]))
	return missing
