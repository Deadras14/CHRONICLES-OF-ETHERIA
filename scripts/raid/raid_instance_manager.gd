class_name RaidInstanceManager
extends Node
## Manages Chronicles of Etheria Raid Instances (5/10/15/20 players),
## World Boss Spawn Schedule/Status, Instance Isolation, Contribution Tracking,
## Duplicate-Reward Prevention, Disconnect/Reconnect, and Vorath Boss Lifecycle.

signal raid_updated(snapshot: Dictionary)
signal world_boss_updated(status: Dictionary)
signal raid_feedback(message: String, is_error: bool)
signal raid_completed(instance_id: String, rewards: Dictionary)

var _instances: Dictionary = {} # instance_id -> Dictionary
var _char_to_instance: Dictionary = {} # char_id -> instance_id
var _claimed_rewards: Dictionary = {} # "inst_id:char_id" -> true
var _achievements: Dictionary = {} # char_id -> Array[String]
var _history: Array[Dictionary] = []
var _seq: int = 1
var _active_boss: VorathDragonBoss

var _world_boss_status: Dictionary = {
	"boss_id": "vorath_ancient_void_dragon",
	"boss_name": "Vorath, the Ancient Void Dragon",
	"map_id": "asteria",
	"pos": Vector3(0.0, 0.0, -36.0),
	"status": "scheduled",
	"current_hp": 207500,
	"max_hp": 207500,
	"phase": 1,
	"respawn_interval_sec": 900,
	"active_instance_id": "",
}


func create_raid(leader_id: int, leader_name: String, leader_class: String, difficulty: String = "normal", max_players: int = 10, loot_rule: String = "personal") -> Dictionary:
	if not RaidConfig.SUPPORTED_PARTY_SIZES.has(max_players):
		return _err("Party size must be 5, 10, 15, or 20.")
	if not RaidConfig.DIFFICULTIES.has(difficulty.to_lower()):
		return _err("Invalid difficulty.")
	if _char_to_instance.has(leader_id):
		return _err("Character is already registered in an active raid instance.")

	var inst_id := "raid_%d_%d" % [leader_id, _seq]
	_seq += 1
	var diff := difficulty.to_lower()
	var cfg: Dictionary = RaidConfig.DIFFICULTIES[diff]
	var hp := RaidConfig.compute_scaled_hp(diff, 1)

	_instances[inst_id] = {
		"instance_id": inst_id,
		"raid_id": "void_sanctum_vorath",
		"difficulty": diff,
		"max_players": max_players,
		"loot_rule": loot_rule,
		"leader_id": leader_id,
		"state": "lobby",
		"boss_id": "vorath_ancient_void_dragon",
		"boss_name": "Vorath, the Ancient Void Dragon",
		"boss_hp": hp,
		"boss_max_hp": hp,
		"boss_phase": 1,
		"enrage_sec": int(cfg["enrage_sec"]),
		"deaths_count": 0,
		"participants": {
			leader_id: {
				"character_id": leader_id,
				"name": leader_name,
				"role_class": leader_class,
				"is_ready": true,
				"connected": true,
				"alive": true,
				"hp": 1000,
				"max_hp": 1000,
				"mp": 400,
				"max_mp": 400,
				"damage_dealt": 0,
				"healing_done": 0,
				"mechanics_done": 0,
				"deaths": 0,
			}
		},
	}
	_char_to_instance[leader_id] = inst_id
	var snap := get_instance_snapshot(inst_id)
	raid_updated.emit(snap)
	return {"ok": true, "instance_id": inst_id, "snapshot": snap}


func join_raid(inst_id: String, char_id: int, char_name: String, char_class: String) -> Dictionary:
	if not _instances.has(inst_id):
		return _err("Raid instance not found.")
	if _char_to_instance.has(char_id):
		if str(_char_to_instance[char_id]) == inst_id:
			return {"ok": true, "instance_id": inst_id, "already_member": true}
		return _err("Cannot join multiple raid instances simultaneously.")
	var inst: Dictionary = _instances[inst_id]
	if str(inst["state"]) != "lobby":
		return _err("Raid has already started or ended.")
	var parts: Dictionary = inst["participants"]
	if parts.size() >= int(inst["max_players"]):
		return _err("Raid party is full.")

	parts[char_id] = {
		"character_id": char_id,
		"name": char_name,
		"role_class": char_class,
		"is_ready": false,
		"connected": true,
		"alive": true,
		"hp": 1000,
		"max_hp": 1000,
		"mp": 400,
		"max_mp": 400,
		"damage_dealt": 0,
		"healing_done": 0,
		"mechanics_done": 0,
		"deaths": 0,
	}
	_char_to_instance[char_id] = inst_id
	var new_hp := RaidConfig.compute_scaled_hp(str(inst["difficulty"]), parts.size())
	inst["boss_hp"] = new_hp
	inst["boss_max_hp"] = new_hp
	var snap := get_instance_snapshot(inst_id)
	raid_updated.emit(snap)
	return {"ok": true, "instance_id": inst_id, "snapshot": snap}


func set_ready(inst_id: String, char_id: int, ready: bool) -> Dictionary:
	if not _instances.has(inst_id):
		return _err("Raid not found.")
	var parts: Dictionary = _instances[inst_id]["participants"]
	if not parts.has(char_id):
		return _err("Not a member of this raid.")
	parts[char_id]["is_ready"] = ready
	var snap := get_instance_snapshot(inst_id)
	raid_updated.emit(snap)
	return {"ok": true, "snapshot": snap}


func start_raid(inst_id: String, leader_id: int, world_parent: Node3D = null) -> Dictionary:
	if not _instances.has(inst_id):
		return _err("Raid not found.")
	var inst: Dictionary = _instances[inst_id]
	if int(inst["leader_id"]) != leader_id:
		return _err("Only the raid leader can start the encounter.")
	if str(inst["state"]) != "lobby":
		return _err("Raid is not in lobby state.")
	var parts: Dictionary = inst["participants"]
	for p in parts.values():
		if not bool(p["is_ready"]):
			return _err("Ready check incomplete — all raiders must be ready.")

	var hp := RaidConfig.compute_scaled_hp(str(inst["difficulty"]), parts.size())
	inst["state"] = "active"
	inst["boss_hp"] = hp
	inst["boss_max_hp"] = hp
	inst["boss_phase"] = 1

	_world_boss_status["status"] = "active"
	_world_boss_status["current_hp"] = hp
	_world_boss_status["max_hp"] = hp
	_world_boss_status["phase"] = 1
	_world_boss_status["active_instance_id"] = inst_id
	world_boss_updated.emit(_world_boss_status.duplicate(true))

	if world_parent != null:
		spawn_vorath_in_world(world_parent, inst_id, str(inst["difficulty"]), parts.size())

	var snap := get_instance_snapshot(inst_id)
	raid_updated.emit(snap)
	return {"ok": true, "snapshot": snap}


func spawn_vorath_in_world(world_parent: Node3D, inst_id: String, difficulty: String, player_count: int) -> VorathDragonBoss:
	if _active_boss != null and is_instance_valid(_active_boss):
		_active_boss.queue_free()
	var boss := VorathDragonBoss.new()
	boss.name = "VorathAncientVoidDragon"
	boss.difficulty = difficulty
	boss.participant_count = player_count
	boss.position = Vector3(0.0, 0.0, -36.0)
	world_parent.add_child(boss)
	boss.hp_changed.connect(func(chp: int, mhp: int) -> void:
		if _instances.has(inst_id):
			_instances[inst_id]["boss_hp"] = chp
			_instances[inst_id]["boss_max_hp"] = mhp
			_instances[inst_id]["boss_phase"] = boss.current_phase
		_world_boss_status["current_hp"] = chp
		_world_boss_status["max_hp"] = mhp
		_world_boss_status["phase"] = boss.current_phase
		world_boss_updated.emit(_world_boss_status.duplicate(true))
	)
	boss.boss_died.connect(func(_b: VorathDragonBoss) -> void:
		complete_raid(inst_id, true)
	)
	_active_boss = boss
	return boss


func get_active_boss() -> VorathDragonBoss:
	return _active_boss


func record_contribution(inst_id: String, char_id: int, dmg: int = 0, heal: int = 0, mech: int = 0, died: bool = false) -> Dictionary:
	if not _instances.has(inst_id):
		return _err("Raid not found.")
	var inst: Dictionary = _instances[inst_id]
	if str(inst["state"]) != "active":
		return _err("Raid is not active.")
	var parts: Dictionary = inst["participants"]
	if not parts.has(char_id):
		return _err("Not a raid participant.")
	var p: Dictionary = parts[char_id]
	p["damage_dealt"] = int(p["damage_dealt"]) + maxi(0, dmg)
	p["healing_done"] = int(p["healing_done"]) + maxi(0, heal)
	p["mechanics_done"] = int(p["mechanics_done"]) + maxi(0, mech)
	if died:
		p["deaths"] = int(p["deaths"]) + 1
		p["alive"] = false
		inst["deaths_count"] = int(inst["deaths_count"]) + 1

	var new_hp := maxi(0, int(inst["boss_hp"]) - maxi(0, dmg))
	inst["boss_hp"] = new_hp
	inst["boss_phase"] = RaidConfig.compute_phase(new_hp, int(inst["boss_max_hp"]))
	if new_hp == 0:
		complete_raid(inst_id, true)
	var snap := get_instance_snapshot(inst_id)
	raid_updated.emit(snap)
	return {"ok": true, "snapshot": snap}


func resurrect_member(inst_id: String, cleric_id: int, target_char_id: int) -> Dictionary:
	if not _instances.has(inst_id):
		return _err("Raid not found.")
	var parts: Dictionary = _instances[inst_id]["participants"]
	if not parts.has(cleric_id) or not parts.has(target_char_id):
		return _err("Invalid raid participants.")
	parts[target_char_id]["alive"] = true
	parts[target_char_id]["hp"] = int(round(float(parts[target_char_id]["max_hp"]) * 0.6))
	parts[cleric_id]["healing_done"] = int(parts[cleric_id]["healing_done"]) + 600
	parts[cleric_id]["mechanics_done"] = int(parts[cleric_id]["mechanics_done"]) + 1
	var snap := get_instance_snapshot(inst_id)
	raid_updated.emit(snap)
	return {"ok": true, "snapshot": snap}


func complete_raid(inst_id: String, victory: bool) -> void:
	if not _instances.has(inst_id):
		return
	var inst: Dictionary = _instances[inst_id]
	if str(inst["state"]) in ["completed", "failed"]:
		return
	inst["state"] = "completed" if victory else "failed"
	if victory:
		_world_boss_status["status"] = "defeated"
		_world_boss_status["current_hp"] = 0
		_world_boss_status["active_instance_id"] = ""
		world_boss_updated.emit(_world_boss_status.duplicate(true))
	_history.push_front({
		"instance_id": inst_id,
		"difficulty": inst["difficulty"],
		"player_count": (inst["participants"] as Dictionary).size(),
		"outcome": inst["state"],
		"deaths": int(inst["deaths_count"]),
	})
	for cid in (inst["participants"] as Dictionary).keys():
		if str(_char_to_instance.get(cid, "")) == inst_id:
			_char_to_instance.erase(cid)
	var snap := get_instance_snapshot(inst_id)
	raid_updated.emit(snap)
	if victory:
		raid_completed.emit(inst_id, snap)


func claim_rewards(inst_id: String, char_id: int) -> Dictionary:
	if not _instances.has(inst_id):
		return _err("Raid not found.")
	var inst: Dictionary = _instances[inst_id]
	if str(inst["state"]) != "completed":
		return _err("Raid must be completed before claiming rewards.")
	var parts: Dictionary = inst["participants"]
	if not parts.has(char_id):
		return _err("Character did not participate in this raid.")
	var claim_key := "%s:%d" % [inst_id, char_id]
	if _claimed_rewards.has(claim_key):
		return _err("Reward already claimed for this raid instance.")

	var p: Dictionary = parts[char_id]
	var score := float(p["damage_dealt"]) * 0.01 + float(p["healing_done"]) * 0.0135 + float(p["mechanics_done"]) * 40.0
	if score <= 0.0:
		return _err("No eligible contribution recorded.")
	_claimed_rewards[claim_key] = true

	var tier := "heroic" if score >= 120.0 else ("valor" if score >= 50.0 else "standard")
	var cfg: Dictionary = RaidConfig.DIFFICULTIES[str(inst["difficulty"])]
	var ach_list: Array = _achievements.get(char_id, [])
	for aid in ["first_world_boss_defeat", "dragon_slayer"]:
		if not ach_list.has(aid):
			ach_list.append(aid)
	if int(inst["deaths_count"]) == 0 and not ach_list.has("flawless_raid"):
		ach_list.append("flawless_raid")
	if str(inst["difficulty"]) == "elite" and not ach_list.has("void_conqueror"):
		ach_list.append("void_conqueror")
	_achievements[char_id] = ach_list

	return {
		"ok": true,
		"tier": tier,
		"gold": int(cfg["gold"]),
		"xp": int(cfg["xp"]),
		"loot_summary": str(cfg["loot_summary"]),
		"achievements": ach_list.duplicate(),
	}


func set_connected(inst_id: String, char_id: int, is_conn: bool) -> Dictionary:
	if not _instances.has(inst_id):
		return _err("Raid not found.")
	var parts: Dictionary = _instances[inst_id]["participants"]
	if not parts.has(char_id):
		return _err("Not a raid member.")
	parts[char_id]["connected"] = is_conn
	var snap := get_instance_snapshot(inst_id)
	raid_updated.emit(snap)
	return {"ok": true, "connected": is_conn, "snapshot": snap}


func get_instance_snapshot(inst_id: String) -> Dictionary:
	return _instances.get(inst_id, {}).duplicate(true)


func get_world_boss_status() -> Dictionary:
	return _world_boss_status.duplicate(true)


func get_history() -> Array[Dictionary]:
	return _history.duplicate(true)


func get_achievements(char_id: int) -> Array:
	return _achievements.get(char_id, []).duplicate()


func _err(msg: String) -> Dictionary:
	raid_feedback.emit(msg, true)
	return {"ok": false, "message": msg}
