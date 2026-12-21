class_name ProfessionManager
extends Node

## Manages character professions (Mining, Herbalism, Blacksmithing, Alchemy),
## timed gathering with node locks & respawn synchronization, and atomic crafting.

signal professions_changed()
signal profession_ranked_up(profession_id: String, new_rank_index: int, rank_name: String)
signal gathering_started(node_id: String, resource_name: String, duration_sec: float)
signal gathering_progress(node_id: String, progress: float)
signal gathering_finished(succeeded: bool, node_id: String, message: String)
signal crafting_finished(succeeded: bool, recipe_id: String, message: String)
signal node_state_changed(node_id: String, available: bool, locked_by_char_id: int)

const MAX_GATHER_DISTANCE := 5.5

var _character_id: int = 0
var _character_level: int = 1
var _inv: InventoryManager
var _player: PlayerController
var _professions: Dictionary = {} # profession_id -> {rank_index: int, xp: int}
var _node_states: Dictionary = {} # node_id -> {available: bool, respawn_remaining: float, locked_by: int}
var _seen_craft_requests: Dictionary = {}

var _active_gather_node: String = ""
var _active_gather_elapsed: float = 0.0
var _active_gather_duration: float = 1.5
var _active_gather_start_pos: Vector3 = Vector3.ZERO
var _craft_in_flight: bool = false


func _server_action(action: String, payload: Dictionary, on_done: Callable = Callable()) -> bool:
	var gw := get_node_or_null("/root/AuthGateway")
	if gw == null or not gw.has_method("api_request") or str(gw.get("session_token")).is_empty():
		return false
	var body := payload.duplicate(true)
	body["character_id"] = _character_id
	gw.api_request(HTTPClient.METHOD_POST, "/api/professions?action=%s" % action.uri_encode(), body,
		func(ok: bool, code: int, data: Dictionary) -> void:
			if on_done.is_valid():
				on_done.call(ok, code, data)
	)
	return true


func _apply_server_profession_result(data: Dictionary) -> void:
	var pid := str(data.get("profession_id", ""))
	if pid.is_empty() or not _professions.has(pid):
		return
	var st: Dictionary = _professions[pid]
	var old_rank := int(st.get("rank_index", 0))
	st["xp"] = int(data.get("xp", st.get("xp", 0)))
	st["rank_index"] = int(data.get("rank_index", st.get("rank_index", 0)))
	_professions[pid] = st
	_persist_to_gateway()
	professions_changed.emit()
	if int(st["rank_index"]) > old_rank:
		profession_ranked_up.emit(pid, int(st["rank_index"]), ProfessionCatalog.get_rank_name(int(st["rank_index"])))


func setup(char_data: Dictionary, inv: InventoryManager, player: PlayerController = null) -> void:
	_character_id = int(char_data.get("id", 0))
	_character_level = maxi(int(char_data.get("level", 1)), 1)
	_inv = inv
	_player = player

	_professions.clear()
	var saved: Variant = char_data.get("professions", null)
	for pid in ProfessionCatalog.PROFESSIONS.keys():
		var xp := 0
		if saved is Dictionary and (saved as Dictionary).has(pid):
			var entry: Variant = (saved as Dictionary)[pid]
			if entry is Dictionary:
				xp = maxi(int((entry as Dictionary).get("xp", 0)), 0)
		_professions[pid] = {
			"xp": xp,
			"rank_index": ProfessionCatalog.compute_rank_from_xp(xp),
		}

	_node_states.clear()
	for nd in ProfessionCatalog.GATHERING_NODES:
		_node_states[str(nd["node_id"])] = {
			"available": true,
			"respawn_remaining": 0.0,
			"locked_by": 0,
		}
	professions_changed.emit()
	var gw := get_node_or_null("/root/AuthGateway")
	if gw != null and gw.has_method("api_request") and not str(gw.get("session_token")).is_empty():
		gw.api_request(HTTPClient.METHOD_GET, "/api/professions?character_id=%d" % _character_id, {},
			func(ok: bool, _code: int, data: Dictionary) -> void:
				if not ok:
					return
				for pid in data.get("professions", {}).keys():
					var state: Dictionary = (data["professions"][pid] as Dictionary).duplicate(true)
					_professions[str(pid)] = state
					var saved_professions: Dictionary = char_data.get("professions", {})
					saved_professions[str(pid)] = state
					char_data["professions"] = saved_professions
				for node in data.get("nodes", []):
					if node is Dictionary:
						set_node_state(str(node.get("node_id", "")), bool(node.get("available", true)), int(node.get("locked_by", 0)), float(node.get("respawn_in_s", 0)))
				professions_changed.emit()
		)


func _process(delta: float) -> void:
	# Tick node respawn timers
	for nid in _node_states.keys():
		var st: Dictionary = _node_states[nid]
		if not bool(st["available"]):
			st["respawn_remaining"] = maxf(float(st["respawn_remaining"]) - delta, 0.0)
			if float(st["respawn_remaining"]) <= 0.0:
				st["available"] = true
				st["locked_by"] = 0
				node_state_changed.emit(nid, true, 0)

	# Tick active gathering channel
	if not _active_gather_node.is_empty():
		if _player != null and is_instance_valid(_player):
			if _player.global_position.distance_to(_active_gather_start_pos) > 1.25:
				cancel_gathering("Moved too far while gathering.")
				return
		_active_gather_elapsed += delta
		var pct := clampf(_active_gather_elapsed / maxf(_active_gather_duration, 0.1), 0.0, 1.0)
		gathering_progress.emit(_active_gather_node, pct)
		if _active_gather_elapsed >= _active_gather_duration:
			complete_gathering()


func get_profession_state(profession_id: String) -> Dictionary:
	return _professions.get(profession_id, {"xp": 0, "rank_index": 0}).duplicate()


func get_all_professions() -> Dictionary:
	return _professions.duplicate(true)


func get_node_state(node_id: String) -> Dictionary:
	return _node_states.get(node_id, {"available": true, "respawn_remaining": 0.0, "locked_by": 0}).duplicate()


func set_node_state(node_id: String, available: bool, locked_by_char_id: int = 0, respawn_sec: float = 0.0) -> void:
	_node_states[node_id] = {
		"available": available,
		"respawn_remaining": respawn_sec if not available else 0.0,
		"locked_by": locked_by_char_id,
	}
	node_state_changed.emit(node_id, available, locked_by_char_id)


func is_gathering() -> bool:
	return not _active_gather_node.is_empty()


func start_gathering(node_id: String, actor_char_id: int = -1, actor_pos: Vector3 = Vector3.ZERO, check_distance: bool = true) -> Dictionary:
	var cid := _character_id if actor_char_id < 0 else actor_char_id
	var nd := ProfessionCatalog.get_node_def(node_id)
	if nd.is_empty():
		return _fail_gather(node_id, "Unknown resource node.")
	if not _active_gather_node.is_empty():
		return _fail_gather(node_id, "Already gathering a resource.")

	if check_distance:
		var ppos := _player.global_position if (_player != null and is_instance_valid(_player)) else actor_pos
		var npos: Vector3 = nd["pos"]
		if Vector2(ppos.x, ppos.z).distance_to(Vector2(npos.x, npos.z)) > MAX_GATHER_DISTANCE:
			return _fail_gather(node_id, "Move closer to gather %s." % str(nd["name"]))
		_active_gather_start_pos = ppos

	var pid := str(nd["profession_id"])
	var prof := get_profession_state(pid)
	var req_rank := int(nd["required_rank"])
	if int(prof["rank_index"]) < req_rank:
		return _fail_gather(node_id, "Requires %s (%s)." % [ProfessionCatalog.get_rank_name(req_rank), pid.capitalize()])

	var st := get_node_state(node_id)
	if not bool(st["available"]):
		return _fail_gather(node_id, "%s is depleted (%.0fs)." % [str(nd["name"]), float(st["respawn_remaining"])])
	var locked_by := int(st["locked_by"])
	if locked_by != 0 and locked_by != cid:
		return _fail_gather(node_id, "Another adventurer is already gathering this node.")

	# Lock node & start timed channel
	_node_states[node_id]["locked_by"] = cid
	node_state_changed.emit(node_id, true, cid)
	_active_gather_node = node_id
	_active_gather_elapsed = 0.0
	_active_gather_duration = float(nd.get("gather_sec", 1.5))

	if _player != null and is_instance_valid(_player):
		var pres := _player.get_node_or_null("Visual") as PlayerPresentation
		if pres != null:
			pres.play_skill_action("Interact", 0.08, 0.8)

	gathering_started.emit(node_id, str(nd["name"]), _active_gather_duration)
	_server_action("gather_start", {"node_id": node_id, "has_pos": true, "pos_x": _active_gather_start_pos.x, "pos_z": _active_gather_start_pos.z},
		func(ok: bool, _code: int, data: Dictionary) -> void:
			if not ok and is_gathering() and _active_gather_node == node_id:
				cancel_gathering(str(data.get("error", "Server rejected gathering.")))
	)
	return {"ok": true, "node_id": node_id}


func complete_gathering() -> Dictionary:
	var node_id := _active_gather_node
	if node_id.is_empty():
		return {"ok": false, "message": "Not gathering."}
	_active_gather_node = ""
	_active_gather_elapsed = 0.0

	var nd := ProfessionCatalog.get_node_def(node_id)
	if nd.is_empty():
		return _fail_gather(node_id, "Invalid node.")
	var item_id := str(nd["resource_item_id"])
	var qty := int(nd["min_yield"])

	if _inv == null or not _inv.can_add_item(item_id, qty):
		_node_states[node_id]["locked_by"] = 0
		node_state_changed.emit(node_id, true, 0)
		return _fail_gather(node_id, "Inventory is full!")

	var server_enabled := _server_action("gather_complete", {"node_id": node_id},
		func(ok: bool, _code: int, data: Dictionary) -> void:
			if not ok:
				if _inv != null:
					_inv.reload_from_server()
				_fail_gather(node_id, str(data.get("error", "Server rejected gathering.")))
				return
			_apply_server_profession_result(data)
			if _inv != null:
				_inv.reload_from_server()
	)
	_inv.add_item(item_id, qty)
	var pid := str(nd["profession_id"])
	var xp_gain := int(nd["xp_reward"])
	if not server_enabled:
		_award_profession_xp(pid, xp_gain)

	var respawn := float(nd["respawn_sec"])
	_node_states[node_id] = {"available": false, "respawn_remaining": respawn, "locked_by": 0}
	node_state_changed.emit(node_id, false, 0)

	var item := ItemCatalog.get_item(item_id)
	var item_name := item.item_name if item != null else item_id
	var msg := "Gathered %s x%d (+%d %s XP)" % [item_name, qty, xp_gain, pid.capitalize()]
	gathering_finished.emit(true, node_id, msg)
	return {"ok": true, "node_id": node_id, "item_id": item_id, "quantity": qty, "message": msg}


func cancel_gathering(reason: String = "Gathering cancelled.") -> void:
	if _active_gather_node.is_empty():
		return
	var nid := _active_gather_node
	_server_action("gather_cancel", {"node_id": nid})
	_active_gather_node = ""
	_active_gather_elapsed = 0.0
	if _node_states.has(nid):
		_node_states[nid]["locked_by"] = 0
		node_state_changed.emit(nid, bool(_node_states[nid]["available"]), 0)
	gathering_finished.emit(false, nid, reason)


func craft_recipe(recipe_id: String, station_id: String, request_id: String = "") -> Dictionary:
	if _craft_in_flight:
		return _fail_craft(recipe_id, "Crafting request already in progress.")
	if not request_id.is_empty() and _seen_craft_requests.has(request_id):
		return _fail_craft(recipe_id, "Duplicate crafting request rejected.")

	var rec := ProfessionCatalog.get_recipe(recipe_id)
	if rec.is_empty():
		return _fail_craft(recipe_id, "Unknown recipe.")
	if str(rec["station_id"]) != station_id:
		return _fail_craft(recipe_id, "Requires %s station." % str(rec["station_id"]).capitalize())

	var pid := str(rec["profession_id"])
	var prof := get_profession_state(pid)
	var req_rank := int(rec["required_rank"])
	if int(prof["rank_index"]) < req_rank:
		return _fail_craft(recipe_id, "Requires %s %s." % [ProfessionCatalog.get_rank_name(req_rank), pid.capitalize()])

	if _character_level < int(rec.get("required_level", 1)):
		return _fail_craft(recipe_id, "Requires Character Level %d." % int(rec["required_level"]))

	if _inv == null:
		return _fail_craft(recipe_id, "Inventory unavailable.")

	# Check all required materials before consuming anything
	for m in rec["materials"]:
		var mid := str(m["item_id"])
		var mqty := int(m["quantity"])
		if _inv.get_item_count(mid) < mqty:
			var mi := ItemCatalog.get_item(mid)
			return _fail_craft(recipe_id, "Insufficient %s (need %d)." % [mi.item_name if mi != null else mid, mqty])

	var out_id := str(rec["output_item_id"])
	var out_qty := int(rec["output_quantity"])
	if not _inv.can_add_item(out_id, out_qty):
		return _fail_craft(recipe_id, "Inventory is full!")

	_craft_in_flight = true
	if not request_id.is_empty():
		_seen_craft_requests[request_id] = true

	var server_enabled := _server_action("craft", {"recipe_id": recipe_id, "station_id": station_id, "request_id": request_id if not request_id.is_empty() else "craft_%d_%d" % [_character_id, Time.get_ticks_usec()]},
		func(ok: bool, _code: int, data: Dictionary) -> void:
			if not ok:
				if _inv != null:
					_inv.reload_from_server()
				crafting_finished.emit(false, recipe_id, str(data.get("error", "Server rejected crafting.")))
				return
			_apply_server_profession_result(data)
			if _inv != null:
				_inv.reload_from_server()
	)
	# The server transaction is authoritative while authenticated.
	for m in rec["materials"]:
		_inv.consume_item_by_id(str(m["item_id"]), int(m["quantity"]))
	_inv.add_item(out_id, out_qty)

	var xp_gain := int(rec["xp_reward"])
	if not server_enabled:
		_award_profession_xp(pid, xp_gain)
	_craft_in_flight = false

	var out_item := ItemCatalog.get_item(out_id)
	var msg := "Crafted %s x%d (+%d %s XP)" % [out_item.item_name if out_item != null else out_id, out_qty, xp_gain, pid.capitalize()]
	crafting_finished.emit(true, recipe_id, msg)
	return {"ok": true, "recipe_id": recipe_id, "item_id": out_id, "quantity": out_qty, "message": msg}


func _award_profession_xp(profession_id: String, amount: int) -> void:
	if amount <= 0 or not _professions.has(profession_id):
		return
	var st: Dictionary = _professions[profession_id]
	var old_rank := int(st["rank_index"])
	var new_xp := int(st["xp"]) + amount
	var new_rank := ProfessionCatalog.compute_rank_from_xp(new_xp)
	st["xp"] = new_xp
	st["rank_index"] = new_rank
	_professions[profession_id] = st
	_persist_to_gateway()
	professions_changed.emit()
	if new_rank > old_rank:
		profession_ranked_up.emit(profession_id, new_rank, ProfessionCatalog.get_rank_name(new_rank))


func _persist_to_gateway() -> void:
	var gw := get_node_or_null("/root/AuthGateway")
	if gw != null and gw.selected_character is Dictionary:
		gw.selected_character["professions"] = _professions.duplicate(true)


func _fail_gather(node_id: String, msg: String) -> Dictionary:
	gathering_finished.emit(false, node_id, msg)
	return {"ok": false, "message": msg}


func _fail_craft(recipe_id: String, msg: String) -> Dictionary:
	crafting_finished.emit(false, recipe_id, msg)
	return {"ok": false, "message": msg}
