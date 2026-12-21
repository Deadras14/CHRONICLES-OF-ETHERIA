class_name QuestManager
extends Node

## Manages local & server-synced quest state, objective progress,
## XP awards (capped at Level 100), and level-up notifications.

signal quests_updated()
signal tracked_quest_changed(quest_id: String)
signal story_updated()
signal progression_updated(level: int, xp: int, xp_to_next: int, gold: int, is_max_level: bool)
signal leveled_up(new_level: int, is_max_level: bool)
signal quest_feedback(message: String)
signal monster_reward_claimed(data: Dictionary, online: bool)

var _char_id: int = 0
var _level: int = 1
var _xp: int = 0
var _gold: int = 0
var _quest_states: Dictionary = {} # quest_id -> {status, progress: Dictionary, completion_count: int}
var _story_choices: Dictionary = {} # choice_id -> option_id
var _discovered_lore: Array[String] = []
var _faction_rep: Dictionary = {"dawn_concord": 0, "veiled_watch": 0}
var _unlocked_titles: Array[String] = []
var _tracked_quest_id: String = ""
var _gateway: Node
var _inventory: InventoryManager
var _server_sync_elapsed: float = 0.0
var _server_sync_in_flight: bool = false
var _pending_quest_actions: Dictionary = {}
var _quest_state_revision: int = 0


func set_inventory_manager(inv: InventoryManager) -> void:
	_inventory = inv
	if _inventory != null:
		_inventory.set_level(_level)


func _process(delta: float) -> void:
	if not _has_authenticated_session():
		return
	_server_sync_elapsed += delta
	if _server_sync_elapsed >= 5.0 and not _server_sync_in_flight:
		_server_sync_elapsed = 0.0
		_load_server_quest_state()


func setup(char_data: Dictionary) -> void:
	_gateway = get_node_or_null("/root/AuthGateway")
	_char_id = int(char_data.get("id", 0))
	_level = clampi(int(char_data.get("level", 1)), LevelProgression.MIN_LEVEL, LevelProgression.MAX_LEVEL)
	_xp = maxi(int(char_data.get("experience", 0)), 0)
	if _level >= LevelProgression.MAX_LEVEL:
		_xp = 0
	_gold = maxi(int(char_data.get("gold", 0)), 0)
	_load_tracked_quest()
	_load_server_quest_state()
	_emit_progression()
	quests_updated.emit()


func get_level() -> int:
	return _level


func get_xp() -> int:
	return _xp


func get_gold() -> int:
	return _gold


func set_authoritative_gold(amount: int) -> void:
	_gold = maxi(amount, 0)
	if _gateway != null and _gateway.get("selected_character") is Dictionary:
		var ch: Dictionary = _gateway.get("selected_character")
		ch["gold"] = _gold
	_emit_progression()


func is_max_level() -> bool:
	return _level >= LevelProgression.MAX_LEVEL


func get_quest_status(quest_id: String) -> String:
	var st: Dictionary = _quest_states.get(quest_id, {})
	return str(st.get("status", "available"))


func set_tracked_quest(quest_id: String) -> void:
	_tracked_quest_id = quest_id
	_save_tracked_quest()
	tracked_quest_changed.emit(_tracked_quest_id)
	quests_updated.emit()


func _save_tracked_quest() -> void:
	if _char_id <= 0:
		return
	var cfg := ConfigFile.new()
	cfg.load("user://tracked_quests.cfg")
	cfg.set_value("tracked", str(_char_id), _tracked_quest_id)
	cfg.save("user://tracked_quests.cfg")


func _load_tracked_quest() -> void:
	if _char_id <= 0:
		return
	var cfg := ConfigFile.new()
	if cfg.load("user://tracked_quests.cfg") == OK:
		_tracked_quest_id = str(cfg.get_value("tracked", str(_char_id), ""))


func get_tracked_quest_id() -> String:
	if not _tracked_quest_id.is_empty():
		var st := get_quest_status(_tracked_quest_id)
		if st == "active" or st == "completed":
			return _tracked_quest_id
	for qid in _quest_states.keys():
		var st := get_quest_status(str(qid))
		if st == "active" or st == "completed":
			_tracked_quest_id = str(qid)
			return _tracked_quest_id
	return ""


func reset_daily_quests() -> int:
	var count := 0
	for qid in _quest_states.keys().duplicate():
		var q := QuestCatalog.get_quest(str(qid))
		if q != null and q.daily and get_quest_status(str(qid)) == "claimed":
			var cnt := int(_quest_states[qid].get("completion_count", 0))
			_quest_states[qid] = {"status": "available", "progress": {}, "completion_count": cnt}
			count += 1
	if count > 0:
		quests_updated.emit()
	return count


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
	_server_quest_action("accept", quest_id)
	if _tracked_quest_id.is_empty():
		_tracked_quest_id = quest_id
		tracked_quest_changed.emit(_tracked_quest_id)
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
					_server_quest_progress(str(qid), oid, mini(amount, qty - cur))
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
		if not _has_authenticated_session():
			_inventory.add_item(reward_item_id, 1)

	st["status"] = "claimed"
	st["completion_count"] = int(st.get("completion_count", 0)) + 1
	_quest_states[quest_id] = st

	var gained := 0

	if _gateway != null and _gateway.get("selected_character") is Dictionary:
		var ch: Dictionary = _gateway.get("selected_character")
		if not _has_authenticated_session():
			var res := LevelProgression.apply_xp(_level, _xp, q.xp_reward)
			_level = int(res["level"])
			_xp = int(res["xp"])
			_gold += q.gold_reward
			gained = int(res["levels_gained"])
			ch["level"] = _level
			ch["experience"] = _xp
			ch["gold"] = _gold
			var jlv := maxi(int(ch.get("job_level", 1)), 1)
			var jxp := maxi(int(ch.get("job_exp", 0)), 0) + q.job_xp_reward
			while jlv < 50:
				var jreq := 80 + jlv * jlv * 25
				if jxp < jreq:
					break
				jxp -= jreq
				jlv += 1
			if jlv >= 50:
				jxp = 0
			ch["job_level"] = jlv
			ch["job_exp"] = jxp
			if gained > 0:
				ch["unspent_stat_points"] = int(ch.get("unspent_stat_points", 0)) + gained * 5
	else:
		if not _has_authenticated_session():
			var offline_res := LevelProgression.apply_xp(_level, _xp, q.xp_reward)
			_level = int(offline_res["level"])
			_xp = int(offline_res["xp"])
			_gold += q.gold_reward
			gained = int(offline_res["levels_gained"])
	if _has_authenticated_session():
		_server_quest_action("claim", quest_id)

	if not q.lore_reward_id.is_empty():
		unlock_lore(q.lore_reward_id)
	if not q.title_reward.is_empty() and not _unlocked_titles.has(q.title_reward):
		_unlocked_titles.append(q.title_reward)

	_emit_progression()
	quests_updated.emit()
	quest_feedback.emit("Completed '%s' (+%d Base XP, +%d Job XP, +%d Gold)" % [q.title, q.xp_reward, q.job_xp_reward, q.gold_reward])
	if gained > 0:
		leveled_up.emit(_level, is_max_level())
	return true


func _has_authenticated_session() -> bool:
	return _gateway != null and not str(_gateway.get("session_token")).is_empty()


func claim_monster_reward(monster_id: String, kill_nonce: String, damage_contributed: int, fallback_xp: int, fallback_gold: int) -> void:
	if _char_id <= 0 or monster_id.strip_edges().is_empty() or kill_nonce.is_empty():
		return
	if _has_authenticated_session():
		_gateway.api_request(HTTPClient.METHOD_POST, "/api/progression/monsters", {
			"character_id": _char_id,
			"monster_id": monster_id,
			"kill_nonce": kill_nonce,
			"damage_contributed": maxi(damage_contributed, 1),
		}, func(ok: bool, code: int, data: Dictionary) -> void:
			if not ok:
				quest_feedback.emit("Monster reward could not be saved (HTTP %d)." % code)
				monster_reward_claimed.emit(data, false)
				return
			var old_level := _level
			_apply_authoritative_progression(0, data)
			var stat_gain := maxi(int(data.get("stat_points_gained", 0)), 0)
			if stat_gain > 0 and _gateway.get("selected_character") is Dictionary:
				var character: Dictionary = _gateway.get("selected_character")
				character["unspent_stat_points"] = int(character.get("unspent_stat_points", 0)) + stat_gain
			var stm := get_parent().get_node_or_null("SkillTreeManager") if get_parent() != null else null
			if stm != null:
				if stm.has_method("set_level"):
					stm.call("set_level", _level)
				if stm.has_method("reload_from_server"):
					stm.call("reload_from_server")
			if _level > old_level:
				leveled_up.emit(_level, is_max_level())
			quest_feedback.emit("%s defeated: +%d XP, +%d Gold" % [monster_id.replace("_", " ").capitalize(), int(data.get("xp_awarded", 0)), int(data.get("gold_awarded", 0))])
			monster_reward_claimed.emit(data, true)
		)
		return
	var result := LevelProgression.apply_xp(_level, _xp, maxi(fallback_xp, 0))
	_level = int(result.get("level", _level))
	_xp = int(result.get("xp", _xp))
	_gold += maxi(fallback_gold, 0)
	var ch: Dictionary = {}
	if _gateway != null and _gateway.get("selected_character") is Dictionary:
		ch = _gateway.get("selected_character")
		ch["level"] = _level
		ch["experience"] = _xp
		ch["gold"] = _gold
		ch["unspent_stat_points"] = int(ch.get("unspent_stat_points", 0)) + int(result.get("levels_gained", 0)) * 5
	_emit_progression()
	if int(result.get("levels_gained", 0)) > 0:
		leveled_up.emit(_level, is_max_level())
	monster_reward_claimed.emit({"xp_awarded": fallback_xp, "gold_awarded": fallback_gold, "drops": []}, false)


func _load_server_quest_state() -> void:
	if not _has_authenticated_session() or _char_id <= 0 or _server_sync_in_flight:
		return
	_server_sync_in_flight = true
	var request_revision := _quest_state_revision
	_gateway.api_request(HTTPClient.METHOD_GET, "/api/progression/quests?character_id=%d" % _char_id, {},
		func(ok: bool, _code: int, data: Dictionary) -> void:
			_server_sync_in_flight = false
			if not ok:
				return
			if request_revision != _quest_state_revision:
				_load_server_quest_state()
				return
			_quest_states.clear()
			for row in data.get("quests", []):
				if row is Dictionary:
					_quest_states[str(row.get("quest_id", ""))] = {
						"status": str(row.get("status", "available")),
						"progress": row.get("progress", {}),
						"completion_count": int(row.get("completion_count", 0)),
					}
			for pending_id in _pending_quest_actions.keys():
				var pending_status := str(_pending_quest_actions[pending_id])
				var pending_state: Dictionary = _quest_states.get(str(pending_id), {})
				pending_state["status"] = pending_status
				_quest_states[str(pending_id)] = pending_state
			_apply_authoritative_progression(0, data)
			quests_updated.emit()
	)


func _server_quest_progress(quest_id: String, objective_id: String, delta: int) -> void:
	if not _has_authenticated_session() or _char_id <= 0:
		return
	_gateway.api_request(HTTPClient.METHOD_POST, "/api/progression/quests?action=progress", {
		"character_id": _char_id, "quest_id": quest_id, "objective_id": objective_id, "delta": delta,
	}, func(ok: bool, _code: int, _data: Dictionary) -> void:
		if not ok:
			_load_server_quest_state()
	)


func _server_quest_action(action: String, quest_id: String) -> void:
	if not _has_authenticated_session() or _char_id <= 0:
		return
	_quest_state_revision += 1
	_pending_quest_actions[quest_id] = "active" if action == "accept" else ("claimed" if action == "claim" else "available")
	_gateway.api_request(HTTPClient.METHOD_POST, "/api/progression/quests?action=%s" % action, {
		"character_id": _char_id, "quest_id": quest_id,
	}, func(ok: bool, _code: int, data: Dictionary) -> void:
		if not ok:
			_pending_quest_actions.erase(quest_id)
			quest_feedback.emit("Could not %s quest: %s" % [action, str(data.get("error", "server request failed"))])
			_load_server_quest_state()
			return
		_pending_quest_actions.erase(quest_id)
		var confirmed: Dictionary = _quest_states.get(quest_id, {})
		confirmed["status"] = "active" if action == "accept" else ("claimed" if action == "claim" else "available")
		_quest_states[quest_id] = confirmed
		if action == "claim":
			_apply_authoritative_progression(0, data)
			var q := QuestCatalog.get_quest(quest_id)
			if q != null:
				var reward_item_id := "potion_health_minor" if quest_id == "ast_01_awakening" else ("acc_frontier_ring" if quest_id == "ast_05_seal_of_asteria" else "")
				if not reward_item_id.is_empty() and _inventory != null:
					_inventory.add_item(reward_item_id, 1)
		quests_updated.emit()
	)


func _apply_authoritative_progression(_unused: int, data: Dictionary) -> void:
	if data.is_empty():
		return
	var previous_level := _level
	_level = clampi(int(data.get("level", _level)), LevelProgression.MIN_LEVEL, LevelProgression.MAX_LEVEL)
	_xp = maxi(int(data.get("experience", _xp)), 0)
	_gold = maxi(int(data.get("gold", _gold)), 0)
	var stat_points := 0
	if data.has("unspent_stat_points"):
		stat_points = maxi(int(data["unspent_stat_points"]), 0)
	elif _gateway != null and _gateway.get("selected_character") is Dictionary:
		stat_points = maxi(int((_gateway.get("selected_character") as Dictionary).get("unspent_stat_points", 0)), 0)
	if _gateway != null and _gateway.get("selected_character") is Dictionary:
		var ch: Dictionary = _gateway.get("selected_character")
		ch["level"] = _level
		ch["experience"] = _xp
		ch["gold"] = _gold
		ch["unspent_stat_points"] = stat_points
	if _inventory != null and previous_level != _level:
		_inventory.set_level(_level)
	var tree_mgr := get_parent().get_node_or_null("SkillTreeManager") if get_parent() != null else null
	if tree_mgr != null:
		if previous_level != _level and tree_mgr.has_method("set_level"):
			tree_mgr.call("set_level", _level)
		if tree_mgr.has_method("reload_from_server"):
			tree_mgr.call("reload_from_server")
	_emit_progression()


func record_story_choice(choice_id: String, option_id: String) -> Dictionary:
	if _story_choices.has(choice_id):
		return {"ok": false, "message": "Choice already recorded."}
	var def: Dictionary = StoryCatalog.STORY_CHOICES.get(choice_id, {})
	var chosen_opt: Dictionary = {}
	for opt in def.get("options", []):
		if str(opt.get("id", "")) == option_id:
			chosen_opt = opt
			break
	if chosen_opt.is_empty():
		return {"ok": false, "message": "Invalid story option."}
	_story_choices[choice_id] = option_id
	var fac := str(chosen_opt.get("faction", ""))
	var rep := int(chosen_opt.get("rep", 0))
	if not fac.is_empty():
		_faction_rep[fac] = int(_faction_rep.get(fac, 0)) + rep
	var trew := str(chosen_opt.get("title_reward", ""))
	if not trew.is_empty() and not _unlocked_titles.has(trew):
		_unlocked_titles.append(trew)
	record_objective_event("story_choice", choice_id, 1)
	story_updated.emit()
	quest_feedback.emit("Story Choice Recorded: %s" % str(chosen_opt.get("label", option_id)))
	return {"ok": true, "option_id": option_id, "faction": fac, "rep": rep, "title": trew}


func get_story_choice(choice_id: String) -> String:
	return str(_story_choices.get(choice_id, ""))


func unlock_lore(lore_id: String) -> bool:
	if lore_id.is_empty() or _discovered_lore.has(lore_id):
		return false
	_discovered_lore.append(lore_id)
	story_updated.emit()
	return true


func is_lore_unlocked(lore_id: String) -> bool:
	return _discovered_lore.has(lore_id)


func get_discovered_lore() -> Array[String]:
	return _discovered_lore.duplicate()


func get_faction_reputation() -> Dictionary:
	return _faction_rep.duplicate()


func get_unlocked_titles() -> Array[String]:
	return _unlocked_titles.duplicate()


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
		if gained > 0:
			ch["unspent_stat_points"] = int(ch.get("unspent_stat_points", 0)) + gained * 5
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
