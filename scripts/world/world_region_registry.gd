class_name WorldRegionRegistry
extends RefCounted

## Scalable registry of Etheria world regions, towns, dungeons, and future zones.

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


static func get_region(region_id: String) -> Dictionary:
	return REGIONS.get(region_id, REGIONS["first_frontier"])


static func list_region_ids() -> Array[String]:
	var ids: Array[String] = []
	for k in REGIONS.keys():
		ids.append(str(k))
	return ids
