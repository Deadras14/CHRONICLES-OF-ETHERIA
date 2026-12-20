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


static func resolve_quest(q: QuestData, qm: QuestManager) -> Dictionary:
	if q == null or qm == null:
		return {"valid": false, "reason": "No tracked quest"}
	if not q.implemented:
		return {"valid": false, "reason": "Region not yet implemented"}

	var st := qm.get_quest_status(q.quest_id)
	if st == "completed":
		if not q.quest_giver.is_empty() and NPC_POSITIONS.has(q.quest_giver):
			return {
				"valid": true,
				"kind": "npc",
				"target_name": q.quest_giver,
				"pos": NPC_POSITIONS[q.quest_giver],
				"stop_dist": 2.3,
				"objective_label": "Return to %s" % q.quest_giver,
			}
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
			return {"valid": true, "kind": "npc", "target_name": target, "pos": NPC_POSITIONS[target], "stop_dist": 2.3, "objective_label": lbl}
		if MONSTER_POSITIONS.has(target):
			return {"valid": true, "kind": "monster", "target_name": target, "pos": MONSTER_POSITIONS[target], "stop_dist": 3.5, "objective_label": lbl}
		if LOCATION_POSITIONS.has(target):
			var k := "dungeon" if otype == "enter_dungeon" else ("collection" if otype == "collect_item" else "visit")
			return {"valid": true, "kind": k, "target_name": target, "pos": LOCATION_POSITIONS[target], "stop_dist": 2.6, "objective_label": lbl}

	if not q.quest_giver.is_empty() and NPC_POSITIONS.has(q.quest_giver):
		return {"valid": true, "kind": "npc", "target_name": q.quest_giver, "pos": NPC_POSITIONS[q.quest_giver], "stop_dist": 2.3, "objective_label": q.quest_giver}

	return {"valid": false, "reason": "No reachable objective destination"}
