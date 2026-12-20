class_name DungeonInstanceManager
extends Node

## Server-authoritative / isolated Dungeon Instance Manager for solo and future party PvE.
## Ensures each instance tracks its own stage, monsters, boss, rewards, and cleanup.

signal instance_created(instance_id: String, dungeon_id: String)
signal stage_advanced(instance_id: String, new_stage: int)
signal boss_hp_updated(boss_name: String, current_hp: int, max_hp: int)
signal dungeon_completed(instance_id: String, rewards: Array[String])
signal dungeon_feedback(message: String, is_error: bool)

const DUNGEONS := {
	"forgotten_catacombs": {
		"dungeon_id": "forgotten_catacombs",
		"name": "The Forgotten Catacombs",
		"recommended_level": 5,
		"min_level": 1,
		"total_stages": 4,
		"completion_xp": 350,
		"completion_gold": 150,
	}
}

var _instances: Dictionary = {} # instance_id -> Dictionary
var _char_to_instance: Dictionary = {} # char_id -> instance_id
var _seq: int = 1


func create_instance(dungeon_id: String, owner_char_id: int, party_member_ids: Array[int] = []) -> Dictionary:
	if not DUNGEONS.has(dungeon_id):
		return {"ok": false, "message": "Unknown dungeon."}
	if _char_to_instance.has(owner_char_id):
		exit_instance(owner_char_id)

	var inst_id := "inst_%d_%d" % [owner_char_id, _seq]
	_seq += 1
	var members: Array[int] = [owner_char_id]
	for mid in party_member_ids:
		if not members.has(mid):
			members.append(mid)

	_instances[inst_id] = {
		"instance_id": inst_id,
		"dungeon_id": dungeon_id,
		"owner_char_id": owner_char_id,
		"members": members,
		"stage": 0, # 0=Entrance, 1=Crypt Hall, 2=Bone Gallery, 3=Elite Ossuary, 4=Boss Sanctum
		"boss_defeated": false,
		"state": "active",
		"claimed_rewards": {}, # "char_id:claim_key" -> true
		"stage_kills": {1: 0, 2: 0, 3: 0, 4: 0},
		"stage_totals": {1: 3, 2: 3, 3: 2, 4: 1},
	}
	for m in members:
		_char_to_instance[m] = inst_id

	instance_created.emit(inst_id, dungeon_id)
	return {"ok": true, "instance_id": inst_id, "dungeon": DUNGEONS[dungeon_id]}


func get_instance(instance_id: String) -> Dictionary:
	return _instances.get(instance_id, {}).duplicate(true)


func get_character_instance_id(char_id: int) -> String:
	return str(_char_to_instance.get(char_id, ""))


func can_join_instance(instance_id: String, char_id: int) -> bool:
	if not _instances.has(instance_id) or char_id <= 0:
		return false
	var inst: Dictionary = _instances[instance_id]
	if str(inst.get("state", "")) == "closed":
		return false
	var members: Array = inst.get("members", [])
	return members.has(char_id)


func get_active_instance_count() -> int:
	return _instances.size()


func can_enter_stage(instance_id: String, stage: int) -> bool:
	if not _instances.has(instance_id):
		return false
	return int(_instances[instance_id]["stage"]) >= stage - 1


func record_monster_defeated(instance_id: String, monster: DungeonMonster, inv: InventoryManager = null, quest_mgr: QuestManager = null) -> void:
	if not _instances.has(instance_id) or monster == null:
		return
	var inst: Dictionary = _instances[instance_id]
	var stg := monster.encounter_stage
	var kills: Dictionary = inst["stage_kills"]
	var totals: Dictionary = inst["stage_totals"]
	kills[stg] = int(kills.get(stg, 0)) + 1

	if quest_mgr != null:
		quest_mgr.record_objective_event("kill_dungeon_monster", monster.monster_type, 1)
		if monster.is_elite:
			quest_mgr.record_objective_event("kill_dungeon_elite", "elite_warden", 1)
		if monster.is_boss:
			quest_mgr.record_objective_event("kill_dungeon_boss", "ignis_wyrm", 1)

	# Normal monster drop
	if inv != null and not monster.is_boss:
		inv.add_item("mat_enhance_stone" if monster.is_elite else "mat_iron_ore", 1)

	if int(kills[stg]) >= int(totals.get(stg, 1)) and int(inst["stage"]) < stg:
		inst["stage"] = stg
		stage_advanced.emit(instance_id, stg)
		dungeon_feedback.emit("Encounter %d cleared! Gate unlocked." % stg, false)

	if monster.is_boss:
		inst["boss_defeated"] = true
		inst["state"] = "completed"
		boss_hp_updated.emit(monster.target_name, 0, monster.max_hp)
		var char_id := int(inst["owner_char_id"])
		var rewards := claim_reward(instance_id, char_id, "boss", inv, quest_mgr)
		var comp_rewards := claim_reward(instance_id, char_id, "completion", inv, quest_mgr)
		var all_r: Array[String] = []
		all_r.append_array(rewards)
		all_r.append_array(comp_rewards)
		if quest_mgr != null:
			quest_mgr.record_objective_event("complete_dungeon", str(inst["dungeon_id"]), 1)
		dungeon_completed.emit(instance_id, all_r)


func claim_reward(instance_id: String, char_id: int, claim_key: String, inv: InventoryManager = null, quest_mgr: QuestManager = null) -> Array[String]:
	var granted: Array[String] = []
	if not _instances.has(instance_id):
		return granted
	var inst: Dictionary = _instances[instance_id]
	var members: Array = inst["members"]
	if not members.has(char_id):
		return granted
	if claim_key in ["boss", "treasure", "completion"] and not bool(inst["boss_defeated"]):
		dungeon_feedback.emit("Defeat the Dungeon Boss first!", true)
		return granted

	var dedup_key := "%d:%s" % [char_id, claim_key]
	var claimed: Dictionary = inst["claimed_rewards"]
	if claimed.has(dedup_key):
		return granted
	claimed[dedup_key] = true

	match claim_key:
		"boss":
			if inv != null:
				if inv.can_add_item("wpn_dawn_greatsword", 1):
					inv.add_item("wpn_dawn_greatsword", 1)
				if inv.can_add_item("mat_protect_stone", 1):
					inv.add_item("mat_protect_stone", 1)
				# Server-controlled rarity roll
				var roll := randf()
				var bonus_id := "mat_legendary_core" if roll < 0.15 else ("mat_enhance_stone" if roll < 0.60 else "potion_health_minor")
				if inv.can_add_item(bonus_id, 1):
					inv.add_item(bonus_id, 1)
					var bitem := ItemCatalog.get_item(bonus_id)
					if bitem != null:
						granted.append("%s (%s Roll)" % [bitem.item_name, bitem.rarity.capitalize()])
			granted.append("Dawnbreaker Greatsword")
			granted.append("Enhancement Protection Stone")
		"treasure":
			if inv != null:
				inv.add_item("acc_frontier_ring", 1)
				inv.add_item("mat_lucky_charm", 1)
			granted.append("Signet of Asteria")
			granted.append("Lucky Enhancement Charm")
			dungeon_feedback.emit("Opened Ancient Treasure Chest!", false)
		"completion":
			if quest_mgr != null:
				quest_mgr.grant_rewards(350, 150)
			granted.append("+350 XP & 150 Gold")
	return granted


func handle_disconnect(char_id: int) -> void:
	if not _char_to_instance.has(char_id):
		return
	var inst_id := str(_char_to_instance[char_id])
	if _instances.has(inst_id):
		var inst: Dictionary = _instances[inst_id]
		var disc: Array = inst.get("disconnected", [])
		if not disc.has(char_id):
			disc.append(char_id)
		inst["disconnected"] = disc
		var members: Array = inst.get("members", [])
		if disc.size() >= members.size():
			for m in members:
				_char_to_instance.erase(m)
			_instances.erase(inst_id)


func exit_instance(char_id: int) -> void:
	if not _char_to_instance.has(char_id):
		return
	var inst_id := str(_char_to_instance[char_id])
	_char_to_instance.erase(char_id)
	if _instances.has(inst_id):
		var inst: Dictionary = _instances[inst_id]
		var members: Array = inst["members"]
		members.erase(char_id)
		if members.is_empty():
			_instances.erase(inst_id)
