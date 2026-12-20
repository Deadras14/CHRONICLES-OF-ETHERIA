class_name WorldRegionRegistry
extends RefCounted

## Scalable 10-region registry of Etheria playable maps, arrival points,
## travel connections, level requirements, and safe location validation/fallback.

const REGION_ORDER: Array[String] = [
	"first_frontier",
	"whispering_woods",
	"ashen_highlands",
	"frostveil_mountains",
	"sunken_kingdom",
	"shadowfen",
	"dragonspire",
	"celestial_ruins",
	"abyssal_frontier",
	"ethereal_citadel",
]

const REGIONS := {
	"first_frontier": {
		"id": "first_frontier",
		"number": 1,
		"display_name": "Asteria & The First Frontier",
		"description": "Welcoming frontier valley anchored by the walled Town of Asteria, sunlit meadows, and the Ancient Forest leading to the Forgotten Catacombs.",
		"recommended_level": "1–10",
		"scene_path": "res://scenes/world/regions/first_frontier_world.tscn",
		"status": "PLAYABLE",
		"playable": true,
		"travel_points": ["Town of Asteria", "Beginner Meadow", "Whispering Fields", "Forest Outskirts", "Ancient Forest", "Forgotten Catacombs"],
		"music_ref": "asteria_frontier",
	},
	"whispering_woods": {
		"id": "whispering_woods",
		"number": 2,
		"display_name": "Whispering Woods",
		"description": "Misty ancient canopy where corrupted spirits and overgrown shrines echo memories of the shattered Core.",
		"recommended_level": "11–20",
		"scene_path": "",
		"status": "COMING SOON",
		"playable": false,
		"travel_points": ["Sylvan Outpost (Planned)"],
		"music_ref": "",
	},
	"ashen_highlands": {
		"id": "ashen_highlands",
		"number": 3,
		"display_name": "Ashen Highlands",
		"description": "Volcanic ridges and abandoned iron mines scarred by early Void fissures.",
		"recommended_level": "21–30",
		"scene_path": "",
		"status": "LOCKED",
		"playable": false,
		"travel_points": ["Cinderwatch Camp (Planned)"],
		"music_ref": "",
	},
	"frostveil_mountains": {
		"id": "frostveil_mountains",
		"number": 4,
		"display_name": "Frostveil Mountains",
		"description": "Glacial peaks and frozen monasteries guarding the Northern Guardian's seal.",
		"recommended_level": "31–40",
		"scene_path": "",
		"status": "LOCKED",
		"playable": false,
		"travel_points": ["Frosthold Bastion (Planned)"],
		"music_ref": "",
	},
	"sunken_kingdom": {
		"id": "sunken_kingdom",
		"number": 5,
		"display_name": "Sunken Kingdom",
		"description": "Submerged marble aqueducts and tidal ruins of a forgotten coastal civilization.",
		"recommended_level": "41–50",
		"scene_path": "",
		"status": "LOCKED",
		"playable": false,
		"travel_points": ["Tidebreak Pier (Planned)"],
		"music_ref": "",
	},
	"shadowfen": {
		"id": "shadowfen",
		"number": 6,
		"display_name": "Shadowfen",
		"description": "Bioluminescent boglands shrouded in twilight fog and ancient alchemy.",
		"recommended_level": "51–60",
		"scene_path": "",
		"status": "LOCKED",
		"playable": false,
		"travel_points": ["Mirelight Refuge (Planned)"],
		"music_ref": "",
	},
	"dragonspire": {
		"id": "dragonspire",
		"number": 7,
		"display_name": "Dragonspire",
		"description": "Obsidian crags where elder wyrms nest above rivers of molten ether.",
		"recommended_level": "61–70",
		"scene_path": "",
		"status": "LOCKED",
		"playable": false,
		"travel_points": ["Wyrmrest Watch (Planned)"],
		"music_ref": "",
	},
	"celestial_ruins": {
		"id": "celestial_ruins",
		"number": 8,
		"display_name": "Celestial Ruins",
		"description": "Floating astral sanctuaries suspended above the clouds by ancient ley lines.",
		"recommended_level": "71–80",
		"scene_path": "",
		"status": "LOCKED",
		"playable": false,
		"travel_points": ["Starfall Terrace (Planned)"],
		"music_ref": "",
	},
	"abyssal_frontier": {
		"id": "abyssal_frontier",
		"number": 9,
		"display_name": "Abyssal Frontier",
		"description": "Fractured borderlands at the edge of the Void where reality bends.",
		"recommended_level": "81–90",
		"scene_path": "",
		"status": "LOCKED",
		"playable": false,
		"travel_points": ["Vanguard Riftgate (Planned)"],
		"music_ref": "",
	},
	"ethereal_citadel": {
		"id": "ethereal_citadel",
		"number": 10,
		"display_name": "Ethereal Citadel",
		"description": "The heart of the shattered Ethereal Core and final stronghold against the Void.",
		"recommended_level": "91–100",
		"scene_path": "",
		"status": "LOCKED",
		"playable": false,
		"travel_points": ["Core Sanctum (Planned)"],
		"music_ref": "",
	},
}

const PLAYABLE_MAPS := {
	"asteria": {
		"map_id": "asteria", "name": "Town of Asteria", "region": "first_frontier",
		"scene_path": "res://scenes/world/regions/first_frontier_world.tscn",
		"min_level": 1, "rec_level": "Lv. 1–2 (Safe Town)",
		"arrival_pos": Vector3(0.0, 0.25, 11.0), "arrival_yaw": 0.0,
		"connections": ["beginner_meadow"],
	},
	"beginner_meadow": {
		"map_id": "beginner_meadow", "name": "Beginner Meadow", "region": "first_frontier",
		"scene_path": "res://scenes/world/regions/first_frontier_world.tscn",
		"min_level": 1, "rec_level": "Lv. 1–3",
		"arrival_pos": Vector3(-16.0, 0.25, 20.0), "arrival_yaw": 0.6,
		"connections": ["asteria", "whispering_fields"],
	},
	"whispering_fields": {
		"map_id": "whispering_fields", "name": "Whispering Fields", "region": "first_frontier",
		"scene_path": "res://scenes/world/regions/first_frontier_world.tscn",
		"min_level": 3, "rec_level": "Lv. 3–5",
		"arrival_pos": Vector3(19.0, 0.25, 10.0), "arrival_yaw": -1.2,
		"connections": ["beginner_meadow", "forest_outskirts"],
	},
	"forest_outskirts": {
		"map_id": "forest_outskirts", "name": "Forest Outskirts", "region": "first_frontier",
		"scene_path": "res://scenes/world/regions/first_frontier_world.tscn",
		"min_level": 5, "rec_level": "Lv. 5–7",
		"arrival_pos": Vector3(-18.0, 0.25, -8.0), "arrival_yaw": 0.9,
		"connections": ["whispering_fields", "ancient_forest"],
	},
	"ancient_forest": {
		"map_id": "ancient_forest", "name": "Ancient Forest", "region": "first_frontier",
		"scene_path": "res://scenes/world/regions/first_frontier_world.tscn",
		"min_level": 7, "rec_level": "Lv. 7–10",
		"arrival_pos": Vector3(-9.0, 0.25, -30.0), "arrival_yaw": 0.2,
		"connections": ["forest_outskirts", "forgotten_catacombs"],
	},
	"forgotten_catacombs": {
		"map_id": "forgotten_catacombs", "name": "The Forgotten Catacombs", "region": "first_frontier",
		"scene_path": "res://scenes/dungeon/forgotten_catacombs.tscn",
		"min_level": 8, "rec_level": "Lv. 8–10 (Dungeon)",
		"arrival_pos": Vector3(0.0, 0.25, 4.0), "arrival_yaw": 0.0,
		"connections": ["ancient_forest"],
	},
}


static func get_region(region_id: String) -> Dictionary:
	return REGIONS.get(region_id, REGIONS["first_frontier"])


static func list_region_ids() -> Array[String]:
	return REGION_ORDER.duplicate()


static func get_map(map_id: String) -> Dictionary:
	return PLAYABLE_MAPS.get(map_id.to_lower(), {})


static func can_travel_to(map_id: String, char_level: int) -> Dictionary:
	var m := get_map(map_id)
	if m.is_empty():
		return {"ok": false, "reason": "Region not yet implemented"}
	var min_lv := int(m.get("min_level", 1))
	if char_level < min_lv:
		return {"ok": false, "reason": "Requires Level %d" % min_lv}
	return {"ok": true, "map": m}


static func validate_saved_location(map_id: String, pos: Vector3, yaw: float) -> Dictionary:
	var m := get_map(map_id)
	if m.is_empty() or is_nan(pos.x) or is_nan(pos.y) or is_nan(pos.z) or absf(pos.x) > 58.0 or absf(pos.z) > 58.0 or pos.y < -2.0 or pos.y > 15.0:
		var fallback: Dictionary = PLAYABLE_MAPS["asteria"]
		return {"valid": false, "map_id": "asteria", "pos": fallback["arrival_pos"], "yaw": float(fallback["arrival_yaw"])}
	return {"valid": true, "map_id": str(m["map_id"]), "pos": pos, "yaw": yaw}
