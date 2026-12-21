class_name SkillTreeManager
extends Node
## Manages character skill points, prerequisite validation, rank allocations,
## Second Job level-40 gating, passive stat bonuses, and multi-page hotbar slots.

signal skill_tree_updated()
signal skill_tree_feedback(message: String, is_error: bool)

var _class_id: String = "warrior"
var _level: int = 1
var _unspent_points: int = 1
var _allocations: Dictionary = {} # skill_id -> int rank
var _hotbar_pages: Array[Array] = [[], []] # 2 pages of 4-5 skill_ids


func setup(class_id: String, level: int) -> void:
	_class_id = class_id.to_lower()
	_level = maxi(level, 1)
	_unspent_points = maxi(_level - 1, 0) * 3
	_allocations.clear()
	# Every new character starts with one real class skill, free of skill-point cost.
	var starter_skill_id := ""
	match _class_id:
		"warrior": starter_skill_id = "warrior_basic"
		"mage": starter_skill_id = "mage_bolt"
		"archer": starter_skill_id = "archer_quick_shot"
		"thief": starter_skill_id = "thief_dagger_strike"
		"cleric": starter_skill_id = "cleric_heal"
	if not starter_skill_id.is_empty():
		_allocations[starter_skill_id] = 1
	var tree := SkillTreeCatalog.get_tree_for_class(_class_id)
	var page0: Array[String] = []
	var page1: Array[String] = []
	for s in tree:
		if not s.is_passive:
			if page0.size() < 4:
				page0.append(s.skill_id)
			elif page1.size() < 4:
				page1.append(s.skill_id)
	_hotbar_pages = [page0, page1]
	skill_tree_updated.emit()


func apply_saved_tree(tree_data: Dictionary, is_gm: bool = false) -> void:
	if tree_data.get("allocations") is Dictionary:
		var saved_allocs: Dictionary = tree_data["allocations"]
		for sid in saved_allocs.keys():
			_allocations[str(sid)] = maxi(int(saved_allocs[sid]), 0)
	if tree_data.has("unspent_points") and not is_gm:
		_unspent_points = maxi(int(tree_data["unspent_points"]), 0)
	if is_gm:
		for s in SkillTreeCatalog.get_tree_for_class(_class_id):
			_allocations[s.skill_id] = maxi(get_rank(s.skill_id), s.max_rank)
		_unspent_points = 0
	var page0: Array[String] = []
	var page1: Array[String] = []
	for s in SkillTreeCatalog.get_tree_for_class(_class_id):
		if not s.is_passive and (is_gm or get_rank(s.skill_id) > 0 or page0.size() < 4):
			if page0.size() < 6:
				page0.append(s.skill_id)
			elif page1.size() < 6:
				page1.append(s.skill_id)
	if not page0.is_empty():
		_hotbar_pages = [page0, page1]
	skill_tree_updated.emit()


func get_unlocked_active_skills(max_count: int = 6) -> Array[SkillData]:
	var out: Array[SkillData] = []
	var tree := SkillTreeCatalog.get_tree_for_class(_class_id)
	for s in tree:
		if not s.is_passive and get_rank(s.skill_id) > 0:
			out.append(s)
			if out.size() >= max_count:
				return out
	return out


func set_level(lv: int) -> void:
	var old_lv := _level
	_level = maxi(lv, 1)
	if _level > old_lv:
		_unspent_points += (_level - old_lv) * 3
		skill_tree_updated.emit()


func can_upgrade(skill: SkillData) -> Dictionary:
	if skill == null:
		return {"ok": false, "reason": "Invalid skill"}
	if skill.job_tier == "second" and _level < 60:
		return {"ok": false, "reason": "Requires Level 60 (Job 2 Change)"}
	if _unspent_points < 1:
		return {"ok": false, "reason": "No Skill Points"}
	var cur := get_rank(skill.skill_id)
	if cur >= skill.max_rank:
		return {"ok": false, "reason": "Max Rank"}
	if not skill.prereq_skill_id.is_empty() and get_rank(skill.prereq_skill_id) <= 0:
		return {"ok": false, "reason": "Prerequisite Required"}
	return {"ok": true}


func upgrade_skill(skill_id: String) -> Dictionary:
	var target: SkillData = null
	for s in SkillTreeCatalog.get_tree_for_class(_class_id):
		if s.skill_id == skill_id:
			target = s
			break
	var chk := can_upgrade(target)
	if not bool(chk.get("ok", false)):
		skill_tree_feedback.emit(str(chk.get("reason", "Cannot upgrade")), true)
		return chk
	_unspent_points -= 1
	_allocations[skill_id] = get_rank(skill_id) + 1
	_sync_server_tree("upgrade", skill_id)
	skill_tree_updated.emit()
	skill_tree_feedback.emit("Upgraded %s to Rank %d!" % [target.skill_name, _allocations[skill_id]], false)
	return {"ok": true, "rank": _allocations[skill_id], "unspent_points": _unspent_points}


func reset_skills() -> void:
	var spent := 0
	var starter_skill_id := _starter_skill_id()
	for r in _allocations.values():
		spent += int(r)
	_allocations.clear()
	if not starter_skill_id.is_empty():
		_allocations[starter_skill_id] = 1
		spent -= 1
	_unspent_points += maxi(spent, 0)
	_sync_server_tree("reset")
	skill_tree_updated.emit()
	skill_tree_feedback.emit("Skill allocations reset (%d points available)." % _unspent_points, false)


func get_rank(skill_id: String) -> int:
	return int(_allocations.get(skill_id, 0))


func get_unspent_points() -> int:
	return _unspent_points


func _sync_server_tree(action: String, skill_id: String = "") -> void:
	var gw := get_node_or_null("/root/AuthGateway")
	if gw == null or not gw.has_method("api_request") or not (gw.get("selected_character") is Dictionary):
		return
	var ch: Dictionary = gw.get("selected_character")
	var char_id := int(ch.get("id", ch.get("character_id", 0)))
	if char_id <= 0:
		return
	var body := {"character_id": char_id, "skill_id": skill_id}
	gw.api_request(HTTPClient.METHOD_POST, "/api/progression/skill_tree?action=%s" % action, body,
		func(ok: bool, code: int, data: Dictionary) -> void:
			if not ok:
				push_warning("[SKILL_TREE_SYNC] %s rejected (code %d): %s" % [action, code, str(data.get("error", "request failed"))])
				_reload_server_tree(gw, char_id)
				return
			_apply_server_tree(data)
	)


func _reload_server_tree(gw: Node, char_id: int) -> void:
	gw.api_request(HTTPClient.METHOD_GET, "/api/progression/skill_tree?character_id=%d" % char_id, {},
		func(ok: bool, _code: int, data: Dictionary) -> void:
			if ok:
				_apply_server_tree(data)
	)


func reload_from_server() -> void:
	var gw := get_node_or_null("/root/AuthGateway")
	if gw == null or not gw.has_method("api_request") or not (gw.get("selected_character") is Dictionary):
		return
	var ch: Dictionary = gw.get("selected_character")
	var char_id := int(ch.get("id", ch.get("character_id", 0)))
	if char_id > 0:
		_reload_server_tree(gw, char_id)


func _apply_server_tree(data: Dictionary) -> void:
	if data.get("allocations") is Dictionary:
		_allocations = (data["allocations"] as Dictionary).duplicate()
	var starter_skill_id := _starter_skill_id()
	if not starter_skill_id.is_empty() and get_rank(starter_skill_id) < 1:
		_allocations[starter_skill_id] = 1
	_unspent_points = maxi(int(data.get("unspent_points", _unspent_points)), 0)
	skill_tree_updated.emit()


func _starter_skill_id() -> String:
	match _class_id:
		"warrior": return "warrior_basic"
		"mage": return "mage_bolt"
		"archer": return "archer_quick_shot"
		"thief": return "thief_dagger_strike"
		"cleric": return "cleric_heal"
	return ""


func get_level() -> int:
	return _level


func get_class_id() -> String:
	return _class_id


func get_passive_stat_bonuses() -> Dictionary:
	var bonuses: Dictionary = {}
	for s in SkillTreeCatalog.get_tree_for_class(_class_id):
		if s.is_passive:
			var r := get_rank(s.skill_id)
			if r > 0 and not s.passive_stat.is_empty():
				bonuses[s.passive_stat] = int(bonuses.get(s.passive_stat, 0)) + r * s.passive_bonus_per_rank
	return bonuses


func get_hotbar_page(page_idx: int) -> Array:
	return _hotbar_pages[clampi(page_idx, 0, _hotbar_pages.size() - 1)]


func equip_hotbar_skill(page_idx: int, slot_idx: int, skill_id: String) -> bool:
	var target: SkillData = null
	for s in SkillTreeCatalog.get_tree_for_class(_class_id):
		if s.skill_id == skill_id:
			target = s
			break
	if target == null:
		return false
	if target.is_passive or target.kind == "passive":
		skill_tree_feedback.emit("%s is a passive skill and cannot be equipped to the hotbar." % target.skill_name, true)
		return false
	if get_rank(skill_id) <= 0:
		skill_tree_feedback.emit("Unlock %s before equipping it." % target.skill_name, true)
		return false
	var p := clampi(page_idx, 0, _hotbar_pages.size() - 1)
	var page: Array = _hotbar_pages[p]
	var sidx := clampi(slot_idx, 0, 5)
	while page.size() <= sidx:
		page.append("")
	page[sidx] = skill_id
	_hotbar_pages[p] = page
	skill_tree_updated.emit()
	return true


func get_rank_multiplier_pct(rank: int) -> int:
	var r := maxi(rank, 1)
	if r >= 10:
		return 260
	return 120 + (r - 1) * 15


func get_rank_scaled_damage(skill: SkillData, rank_override: int = -1) -> int:
	if skill == null or skill.damage <= 0:
		return 0
	var r := rank_override if rank_override >= 0 else maxi(get_rank(skill.skill_id), 1)
	var pct := float(get_rank_multiplier_pct(r)) / 100.0
	return int(round(float(skill.damage) * pct))


func get_rank_scaled_heal(skill: SkillData, rank_override: int = -1) -> int:
	if skill == null or skill.heal_amount <= 0:
		return 0
	var r := rank_override if rank_override >= 0 else maxi(get_rank(skill.skill_id), 1)
	var pct := float(get_rank_multiplier_pct(r)) / 100.0
	return int(round(float(skill.heal_amount) * pct))


func get_rank_scaled_duration(skill: SkillData, rank_override: int = -1) -> float:
	if skill == null or skill.buff_duration <= 0.0:
		return 0.0
	var r := rank_override if rank_override >= 0 else maxi(get_rank(skill.skill_id), 1)
	return skill.buff_duration + float(maxi(r - 1, 0)) * 0.8
