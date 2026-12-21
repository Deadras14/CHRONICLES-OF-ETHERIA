class_name MonsterSpawnRegistry
extends RefCounted
## Centralized map-specific monster spawn registry (Phase 49).
## Enforces safe-zone protection in Asteria, non-overlapping zone spawn distribution,
## and locks spawns for unimplemented future regions (Lv. 11-100).

const SAFE_ZONES := {
	"first_frontier": {
		"zone_id": "asteria_town",
		"name": "Town of Asteria",
		"center": Vector3(0.0, 0.0, 0.0),
		"radius": 18.0,
		"hostile_spawns_allowed": false,
	},
}

const MIN_SPAWN_SPACING := 2.4

## Playable map spawn definitions (Lv. 1-10 First Frontier & Forgotten Catacombs).
## Future region blueprints (Lv. 11-100) are defined with playable=false so no monsters
## spawn in unfinished maps.
const MAP_SPAWN_ZONES := {
	"first_frontier": {
		"playable": true,
		"level_range": "1-10",
		"zones": [
			{
				"zone_id": "beginner_meadow",
				"name": "Beginner Meadow",
				"min_level": 1, "max_level": 3, "required_player_level": 1,
				"patrol_range": 4.2, "spawn_cap": 6,
				"spawns": [
					{"slot": "meadow_slime_1", "monster_id": "tiny_slime", "pos": Vector3(-20.0, 0.0, 22.0), "respawn": 30.0, "loot_table": "common"},
					{"slot": "meadow_slime_2", "monster_id": "tiny_slime", "pos": Vector3(-25.0, 0.0, 26.0), "respawn": 30.0, "loot_table": "common"},
					{"slot": "meadow_frog_1", "monster_id": "meadow_frog", "pos": Vector3(-23.0, 0.0, 19.0), "respawn": 30.0, "loot_table": "common"},
					{"slot": "meadow_rat_1", "monster_id": "field_rat", "pos": Vector3(-18.0, 0.0, 29.0), "respawn": 30.0, "loot_table": "common"},
				],
			},
			{
				"zone_id": "whispering_fields",
				"name": "Whispering Fields",
				"min_level": 3, "max_level": 5, "required_player_level": 2,
				"patrol_range": 5.5, "spawn_cap": 6,
				"spawns": [
					{"slot": "fields_snake_1", "monster_id": "field_serpent", "pos": Vector3(23.0, 0.0, 14.0), "respawn": 30.0, "loot_table": "common"},
					{"slot": "fields_spider_1", "monster_id": "briar_spider", "pos": Vector3(28.0, 0.0, 8.0), "respawn": 30.0, "loot_table": "common"},
					{"slot": "fields_wasp_rare", "monster_id": "gilded_wasp", "pos": Vector3(33.0, 0.0, 12.0), "respawn": 60.0, "loot_table": "strong"},
				],
			},
			{
				"zone_id": "forest_outskirts",
				"name": "Forest Outskirts",
				"min_level": 5, "max_level": 7, "required_player_level": 4,
				"patrol_range": 6.0, "spawn_cap": 6,
				"spawns": [
					{"slot": "outskirts_bat_1", "monster_id": "dusk_bat", "pos": Vector3(-24.0, 0.0, -11.0), "respawn": 30.0, "loot_table": "common"},
					{"slot": "outskirts_adder_1", "monster_id": "venom_adder", "pos": Vector3(-29.0, 0.0, -16.0), "respawn": 30.0, "loot_table": "common"},
					{"slot": "outskirts_spider_1", "monster_id": "forest_spider", "pos": Vector3(-21.0, 0.0, -21.0), "respawn": 30.0, "loot_table": "common"},
				],
			},
			{
				"zone_id": "ancient_forest",
				"name": "Ancient Forest",
				"min_level": 7, "max_level": 10, "required_player_level": 6,
				"patrol_range": 6.5, "spawn_cap": 5,
				"spawns": [
					{"slot": "ancient_wasp_1", "monster_id": "ancient_wasp", "pos": Vector3(-14.0, 0.0, -36.0), "respawn": 30.0, "loot_table": "strong"},
					{"slot": "ancient_warden_elite", "monster_id": "moss_warden", "pos": Vector3(-22.0, 0.0, -40.0), "respawn": 180.0, "loot_table": "elite"},
					{"slot": "ancient_wyrm_elite", "monster_id": "ancient_wyrmling", "pos": Vector3(12.0, 0.0, -38.0), "respawn": 180.0, "loot_table": "elite"},
				],
			},
		],
	},
	"forgotten_catacombs": {
		"playable": true,
		"level_range": "8-10",
		"zones": [
			{
				"zone_id": "catacombs_corridor",
				"name": "Forgotten Catacombs — Outer Crypt",
				"min_level": 8, "max_level": 10, "required_player_level": 7,
				"patrol_range": 4.5, "spawn_cap": 6,
				"spawns": [
					{"slot": "crypt_skel_1", "monster_id": "crypt_skeleton", "pos": Vector3(0.0, 0.0, -12.0), "respawn": 60.0, "loot_table": "strong"},
					{"slot": "crypt_skel_2", "monster_id": "crypt_skeleton", "pos": Vector3(-6.0, 0.0, -18.0), "respawn": 60.0, "loot_table": "strong"},
					{"slot": "crypt_guardian", "monster_id": "moss_warden", "pos": Vector3(6.0, 0.0, -24.0), "respawn": 180.0, "loot_table": "elite"},
				],
			},
		],
	},
	"whispering_woods": {"playable": false, "locked": true, "level_range": "11-20", "zones": []},
	"ashen_highlands": {"playable": false, "locked": true, "level_range": "21-30", "zones": []},
	"frostveil_mountains": {"playable": false, "locked": true, "level_range": "31-40", "zones": []},
	"sunken_kingdom": {"playable": false, "locked": true, "level_range": "41-50", "zones": []},
	"shadowfen": {"playable": false, "locked": true, "level_range": "51-60", "zones": []},
	"dragonspire": {"playable": false, "locked": true, "level_range": "61-70", "zones": []},
	"celestial_ruins": {"playable": false, "locked": true, "level_range": "71-80", "zones": []},
	"abyssal_frontier": {"playable": false, "locked": true, "level_range": "81-90", "zones": []},
	"ethereal_citadel": {"playable": false, "locked": true, "level_range": "91-100", "zones": []},
}


static func is_in_safe_zone(map_id: String, pos: Vector3) -> bool:
	if not SAFE_ZONES.has(map_id):
		return false
	var sz: Dictionary = SAFE_ZONES[map_id]
	var c: Vector3 = sz.get("center", Vector3.ZERO)
	var r: float = float(sz.get("radius", 18.0))
	return Vector2(pos.x - c.x, pos.z - c.z).length() < r


static func is_map_playable(map_id: String) -> bool:
	if not MAP_SPAWN_ZONES.has(map_id):
		return false
	return bool((MAP_SPAWN_ZONES[map_id] as Dictionary).get("playable", false))


static func get_spawns_for_map(map_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not is_map_playable(map_id):
		return out
	var mdef: Dictionary = MAP_SPAWN_ZONES[map_id]
	for z in mdef.get("zones", []):
		var zdict := z as Dictionary
		var patrol_r := float(zdict.get("patrol_range", 4.5))
		var cap := int(zdict.get("spawn_cap", 8))
		var added := 0
		for sp in zdict.get("spawns", []):
			if added >= cap:
				break
			var sdict := (sp as Dictionary).duplicate(true)
			var pos: Vector3 = sdict.get("pos", Vector3.ZERO)
			if is_in_safe_zone(map_id, pos):
				continue
			sdict["zone_id"] = str(zdict.get("zone_id", ""))
			sdict["map_id"] = map_id
			sdict["patrol_range"] = patrol_r
			out.append(sdict)
			added += 1
	return out


static func validate_non_overlapping(spawns: Array[Dictionary]) -> bool:
	for i in range(spawns.size()):
		var pi: Vector3 = spawns[i].get("pos", Vector3.ZERO)
		for j in range(i + 1, spawns.size()):
			var pj: Vector3 = spawns[j].get("pos", Vector3.ZERO)
			if Vector2(pi.x - pj.x, pi.z - pj.z).length() < MIN_SPAWN_SPACING:
				return false
	return true
