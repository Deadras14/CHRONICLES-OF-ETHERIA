class_name QuestManager
extends Node

## Manages local & server-synced quest state, objective progress,
## XP awards (capped at Level 100), and level-up notifications.

signal quests_updated()
signal progression_updated(level: int, xp: int, xp_to_next: int, gold: int, is_max_level: bool)
signal leveled_up(new_level: int, is_max_level: bool)
signal quest_feedback(message: String)

var _char_id: int = 0
var _level: int = 1
var _xp: int = 0
var _gold: int = 0
var _quest_states: Dictionary = {} # quest_id -> {status, progress: Dictionary, completion_count: int}
var _gateway: Node
var _inventory: InventoryManager


func set_inventory_manager(inv: InventoryManager) -> void:
	_inventory = inv


func setup(char_data: Dictionary) -> void:
	_gateway = get_node_or_null("/root/AuthGateway")
	_char_id = int(char_data.get("id", 0))
	_level = clampi(int(char_data.get("level", 1)), LevelProgression.MIN_LEVEL, LevelProgression.MAX_LEVEL)
	_xp = maxi(int(char_data.get("experience", 0)), 0)
	if _level >= LevelProgression.MAX_LEVEL:
		_xp = 0
	_gold = maxi(int(char_data.get("gold", 0)), 0)
	_emit_progression()
	quests_updated.emit()


func get_level() -> int:
	return _level


func get_xp() -> int:
	return _xp


func get_gold() -> int:
	return _gold


func is_max_level() -> bool:
	return _level >= LevelProgression.MAX_LEVEL


func get_quest_status(quest_id: String) -> String:
	var st: Dictionary = _quest_states.get(quest_id, {})
	return str(st.get("status", "available"))


func get_objective_progress(quest_id: String, objective_id: String) -> int:
	var st: Dictionary = _quest_states.get(quest_id, {})
	var prog: Dictionary = st.get("progress", {})
	return int(prog.get(objective_id, 0))


func can_accept_quest(q: QuestData) -> Dictionary:
	if q == null:
		return {"ok": false, "reason": "Unknown quest"}
	if not q.implemented:
		return {"ok": false, "reason": "Future Region (Not Yet Playable)"}
	if _level < q.min_level:
		return {"ok": false, "reason": "Requires Lv. %d" % q.min_level}
	var st := get_quest_status(q.quest_id)
	if st == "active" or st == "completed":
		return {"ok": false, "reason": "Already active"}
	if st == "claimed":
		if not q.repeatable:
			return {"ok": false, "reason": "Completed"}
		var cnt := int(_quest_states.get(q.quest_id, {}).get("completion_count", 0))
		if q.max_repeats > 0 and cnt >= q.max_repeats:
			return {"ok": false, "reason": "Repeat limit reached"}
	for pre in q.prerequisites:
		if get_quest_status(pre) != "claimed":
			var pq := QuestCatalog.get_quest(pre)
			return {"ok": false, "reason": "Requires: %s" % (pq.title if pq != null else pre)}
	return {"ok": true, "reason": ""}


func accept_quest(quest_id: String) -> bool:
	var q := QuestCatalog.get_quest(quest_id)
	var chk := can_accept_quest(q)
	if not bool(chk.get("ok", false)):
		quest_feedback.emit(str(chk.get("reason", "Cannot accept quest")))
		return false
	var prev_cnt := int(_quest_states.get(quest_id, {}).get("completion_count", 0))
	_quest_states[quest_id] = {"status": "active", "progress": {}, "completion_count": prev_cnt}
	quest_feedback.emit("Accepted: %s" % q.title)
	quests_updated.emit()
	return true


func record_objective_event(event_type: String, target: String, amount: int = 1) -> void:
	if amount <= 0:
		return
	var changed := false
	for qid in _quest_states.keys():
		var st: Dictionary = _quest_states[qid]
		if str(st.get("status", "")) != "active":
			continue
		var q := QuestCatalog.get_quest(qid)
		if q == null:
			continue
		var prog: Dictionary = st.get("progress", {})
		for obj in q.objectives:
			if str(obj.get("type", "")) == event_type and str(obj.get("target", "")) == target:
				var oid := str(obj.get("id", ""))
				var qty := int(obj.get("quantity", 1))
				var cur := int(prog.get(oid, 0))
				if cur < qty:
					prog[oid] = mini(cur + amount, qty)
					changed = true
					quest_feedback.emit("%s: %s (%d/%d)" % [q.title, str(obj.get("label", target)), prog[oid], qty])
		if _are_all_objectives_done(q, prog):
			st["status"] = "completed"
			quest_feedback.emit("Quest Ready to Turn In: %s" % q.title)
		st["progress"] = prog
	if changed:
		quests_updated.emit()


func claim_quest(quest_id: String) -> bool:
	var q := QuestCatalog.get_quest(quest_id)
	if q == null:
		return false
	var st: Dictionary = _quest_states.get(quest_id, {})
	if str(st.get("status", "")) != "completed":
		return false

	# Quest item reward capacity check (never silently delete rewards)
	var reward_item_id := "potion_health_minor" if quest_id == "ast_01_awakening" else ("acc_frontier_ring" if quest_id == "ast_05_seal_of_asteria" else "")
	if not reward_item_id.is_empty() and _inventory != null:
		if not _inventory.can_add_item(reward_item_id, 1):
			quest_feedback.emit("Inventory full! Free a slot before claiming '%s'." % q.title)
			return false
		_inventory.add_item(reward_item_id, 1)

	st["status"] = "claimed"
	st["completion_count"] = int(st.get("completion_count", 0)) + 1
	_quest_states[quest_id] = st

	var res := LevelProgression.apply_xp(_level, _xp, q.xp_reward)
	_level = int(res["level"])
	_xp = int(res["xp"])
	_gold += q.gold_reward
	var gained := int(res["levels_gained"])

	if _gateway != null and _gateway.get("selected_character") is Dictionary:
		var ch: Dictionary = _gateway.get("selected_character")
		ch["level"] = _level
		ch["experience"] = _xp
		ch["gold"] = _gold

	_emit_progression()
	quests_updated.emit()
	quest_feedback.emit("Completed '%s' (+%d XP, +%d Gold)" % [q.title, q.xp_reward, q.gold_reward])
	if gained > 0:
		leveled_up.emit(_level, is_max_level())
	return true


func grant_rewards(xp_amount: int, gold_amount: int) -> void:
	var res := LevelProgression.apply_xp(_level, _xp, maxi(xp_amount, 0))
	_level = int(res["level"])
	_xp = int(res["xp"])
	_gold += maxi(gold_amount, 0)
	var gained := int(res["levels_gained"])
	if _gateway != null and _gateway.get("selected_character") is Dictionary:
		var ch: Dictionary = _gateway.get("selected_character")
		ch["level"] = _level
		ch["experience"] = _xp
		ch["gold"] = _gold
	_emit_progression()
	if gained > 0:
		leveled_up.emit(_level, is_max_level())


func _are_all_objectives_done(q: QuestData, prog: Dictionary) -> bool:
	for obj in q.objectives:
		var oid := str(obj.get("id", ""))
		var qty := int(obj.get("quantity", 1))
		if int(prog.get(oid, 0)) < qty:
			return false
	return true


func _emit_progression() -> void:
	progression_updated.emit(_level, _xp, LevelProgression.xp_to_next_level(_level), _gold, is_max_level())
