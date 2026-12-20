class_name WorldRegionRegistry
extends RefCounted

## Scalable registry of Etheria playable maps, arrival points, travel connections,
## level requirements, and safe location validation/fallback.

const REGIONS := {
	"first_frontier": {
		"id": "first_frontier",
		"display_name": "Etheria — The First Frontier",
		"starting_town": "Town of Asteria",
		"scene_path": "res://scenes/world/regions/first_frontier_world.tscn",
		"recommended_level": "1–10",
		"kind": "open_world",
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
		"map_id": "forgotten_catacombs", "name": "The Forgotten Catacombs", "region": "forgotten_catacombs",
		"scene_path": "res://scenes/dungeon/forgotten_catacombs.tscn",
		"min_level": 8, "rec_level": "Lv. 8–10 (Dungeon)",
		"arrival_pos": Vector3(0.0, 0.25, 4.0), "arrival_yaw": 0.0,
		"connections": ["ancient_forest"],
	},
}


static func get_region(region_id: String) -> Dictionary:
	return REGIONS.get(region_id, REGIONS["first_frontier"])


static func list_region_ids() -> Array[String]:
	var ids: Array[String] = []
	for k in REGIONS.keys():
		ids.append(str(k))
	return ids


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
