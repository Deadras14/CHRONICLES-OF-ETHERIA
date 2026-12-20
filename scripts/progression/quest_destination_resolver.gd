class_name QuestDestinationResolver
extends RefCounted
## Resolves active quest objectives into real world coordinates, destination names,
## and interaction stop distances using verified Asteria, Frontier, and Monster data.

const NPC_POSITIONS := {
	"Innkeeper Mara": Vector3(-9.2, 0.0, -3.2),
	"Merchant Pip": Vector3(7.2, 0.0, 1.5),
	"Blacksmith Doran": Vector3(8.5, 0.0, 10.2),
	"Alchemist Lyra": Vector3(-6.2, 0.0, 4.2),
	"Guard Captain Rhea": Vector3(-3.2, 0.0, 14.5),
	"Grand Elder Aurelion": Vector3(0.0, 0.0, -7.2),
	"Scholar Eldrin": Vector3(6.5, 0.0, -7.2),
	"Kaelen, the Veiled Wanderer": Vector3(-11.0, 0.0, 9.5),
	"Training Instructor": Vector3(-7.8, 0.0, 12.2),
	"Teleport Guide Seraphina": Vector3(4.2, 0.0, 14.5),
	"Meadow Caretaker Elwen": Vector3(-15.5, 0.0, 21.0),
	"Field Researcher Tomas": Vector3(-17.2, 0.0, 17.5),
	"Farmer Bram": Vector3(19.5, 0.0, 12.0),
	"Hunter Selene": Vector3(21.0, 0.0, 6.5),
	"Ranger Kael": Vector3(-18.5, 0.0, -9.5),
	"Herbalist Mira": Vector3(-21.0, 0.0, -6.5),
	"Forest Guardian Thalen": Vector3(-10.5, 0.0, -31.0),
	"Ancient Scholar Erynd": Vector3(-7.0, 0.0, -33.0),
}

const LOCATION_POSITIONS := {
	"Asteria Fountain": Vector3(0.0, 0.0, 3.2),
	"Asteria Forge Anvil": Vector3(8.5, 0.0, 10.2),
	"Northern Stone Bridge": Vector3(0.0, 0.0, -24.0),
	"Sunken Bridge Shrine": Vector3(-14.0, 0.0, -30.0),
	"Whispering Cairn": Vector3(18.0, 0.0, -24.0),
	"Hidden Frontier Cache": Vector3(-36.0, 0.0, 22.0),
	"forgotten_catacombs": Vector3(-22.0, 0.0, -34.0),
	"Class Trial Dummy": Vector3(12.0, 0.0, 12.0),
	"Asteria Apple Crate": Vector3(7.2, 0.0, 1.5),
	"Sunleaf Herb": Vector3(-22.0, 0.0, -10.0),
}

const MONSTER_POSITIONS := {
	"Tiny Slime": Vector3(-20.0, 0.0, 22.0),
	"Meadow Toad": Vector3(-23.0, 0.0, 19.0),
	"Plague Rat": Vector3(-18.0, 0.0, 29.0),
	"Field Serpent": Vector3(23.0, 0.0, 14.0),
	"Briar Spider": Vector3(28.0, 0.0, 8.0),
	"Dusk Bat": Vector3(-24.0, 0.0, -11.0),
	"Void-Touched Warden": Vector3(-22.0, 0.0, -40.0),
	"Skeleton Warrior": Vector3(-22.0, 0.0, -34.0),
	"Crypt Guardian": Vector3(-22.0, 0.0, -34.0),
	"The Void Titan": Vector3(28.0, 0.0, -34.0),
}


const TARGET_MAP_IDS := {
	"Innkeeper Mara": "asteria",
	"Merchant Pip": "asteria",
	"Blacksmith Doran": "asteria",
	"Alchemist Lyra": "asteria",
	"Guard Captain Rhea": "asteria",
	"Grand Elder Aurelion": "asteria",
	"Scholar Eldrin": "asteria",
	"Kaelen, the Veiled Wanderer": "asteria",
	"Training Instructor": "asteria",
	"Teleport Guide Seraphina": "asteria",
	"Asteria Fountain": "asteria",
	"Asteria Forge Anvil": "asteria",
	"Class Trial Dummy": "asteria",
	"Asteria Apple Crate": "asteria",
	"Meadow Caretaker Elwen": "beginner_meadow",
	"Field Researcher Tomas": "beginner_meadow",
	"Hidden Frontier Cache": "beginner_meadow",
	"Tiny Slime": "beginner_meadow",
	"Meadow Toad": "beginner_meadow",
	"Plague Rat": "beginner_meadow",
	"Farmer Bram": "whispering_fields",
	"Hunter Selene": "whispering_fields",
	"Field Serpent": "whispering_fields",
	"Briar Spider": "whispering_fields",
	"Ranger Kael": "forest_outskirts",
	"Herbalist Mira": "forest_outskirts",
	"Sunleaf Herb": "forest_outskirts",
	"Dusk Bat": "forest_outskirts",
	"Forest Guardian Thalen": "ancient_forest",
	"Ancient Scholar Erynd": "ancient_forest",
	"Northern Stone Bridge": "ancient_forest",
	"Sunken Bridge Shrine": "ancient_forest",
	"Whispering Cairn": "ancient_forest",
	"Void-Touched Warden": "ancient_forest",
	"The Void Titan": "ancient_forest",
	"forgotten_catacombs": "forgotten_catacombs",
	"Skeleton Warrior": "forgotten_catacombs",
	"Crypt Guardian": "forgotten_catacombs",
}

const CATACOMBS_PORTAL_POS := Vector3(-22.0, 0.0, -34.0)


static func _build_result(kind: String, target_name: String, pos: Vector3, stop_dist: float, lbl: String, qm: QuestManager, current_map_id: String) -> Dictionary:
	var dest_map := str(TARGET_MAP_IDS.get(target_name, current_map_id))
	if dest_map != current_map_id and qm != null:
		var chk := WorldRegionRegistry.can_travel_to(dest_map, qm.get_level())
		if not bool(chk.get("ok", false)):
			return {"valid": false, "reason": str(chk.get("reason", "Map locked"))}
	if dest_map == "forgotten_catacombs" and current_map_id != "forgotten_catacombs":
		return {
			"valid": true,
			"kind": "portal",
			"target_name": "Forgotten Catacombs Portal",
			"pos": CATACOMBS_PORTAL_POS,
			"stop_dist": 2.6,
			"objective_label": "%s (via Portal)" % lbl,
			"map_id": "ancient_forest",
			"target_map_id": "forgotten_catacombs",
			"cross_map": true,
		}
	return {
		"valid": true,
		"kind": kind,
		"target_name": target_name,
		"pos": pos,
		"stop_dist": stop_dist,
		"objective_label": lbl,
		"map_id": dest_map,
		"target_map_id": dest_map,
		"cross_map": dest_map != current_map_id,
	}


static func resolve_quest(q: QuestData, qm: QuestManager, current_map_id: String = "asteria") -> Dictionary:
	if q == null or qm == null:
		return {"valid": false, "reason": "No tracked quest"}
	if not q.implemented:
		return {"valid": false, "reason": "Region not yet implemented"}

	var st := qm.get_quest_status(q.quest_id)
	if st == "completed":
		if not q.quest_giver.is_empty() and NPC_POSITIONS.has(q.quest_giver):
			return _build_result("npc", q.quest_giver, NPC_POSITIONS[q.quest_giver], 2.3, "Return to %s" % q.quest_giver, qm, current_map_id)
		return {"valid": false, "reason": "Quest ready to claim"}

	for obj in q.objectives:
		var oid := str(obj.get("id", ""))
		var req := int(obj.get("quantity", 1))
		var cur := qm.get_objective_progress(q.quest_id, oid)
		if cur >= req:
			continue
		var otype := str(obj.get("type", ""))
		var target := str(obj.get("target", ""))
		var lbl := str(obj.get("label", target))
		if NPC_POSITIONS.has(target):
			return _build_result("npc", target, NPC_POSITIONS[target], 2.3, lbl, qm, current_map_id)
		if MONSTER_POSITIONS.has(target):
			return _build_result("monster", target, MONSTER_POSITIONS[target], 3.5, lbl, qm, current_map_id)
		if LOCATION_POSITIONS.has(target):
			var k := "portal" if otype == "enter_dungeon" else ("collection" if otype == "collect_item" else "visit")
			return _build_result(k, target, LOCATION_POSITIONS[target], 2.6, lbl, qm, current_map_id)

	if not q.quest_giver.is_empty() and NPC_POSITIONS.has(q.quest_giver):
		return _build_result("npc", q.quest_giver, NPC_POSITIONS[q.quest_giver], 2.3, q.quest_giver, qm, current_map_id)

	return {"valid": false, "reason": "No reachable objective destination"}
