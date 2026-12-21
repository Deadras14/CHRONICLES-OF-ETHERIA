class_name MountManager
extends Node
## Client + authoritative-ready Mount Manager (Phase 49 Addition).
## Manages mount ownership, active selection, 3D summoning/riding attachment,
## Legendary Ethereal Dragon aura VFX, map/combat restrictions, and dismounting.

signal mount_collection_changed()
signal mount_state_changed(is_mounted: bool, mount_id: String)
signal mount_feedback(message: String)

var _owned_mounts: Dictionary = {} # mount_id -> {mount_id, rarity, acquired_via}
var _active_mount_id: String = ""
var _is_mounted: bool = false
var _current_map_id: String = "first_frontier"
var _mount_visual_root: Node3D = null
var _mounted_player: PlayerController = null
var _character_id: int = 0
var _gateway: Node = null


func setup_server_state(character_id: int) -> void:
	_character_id = character_id
	_gateway = get_node_or_null("/root/AuthGateway")
	if _gateway == null or _character_id <= 0:
		return
	_gateway.api_request(HTTPClient.METHOD_GET, "/api/mounts?character_id=%d" % _character_id, {},
		func(ok: bool, _code: int, data: Dictionary) -> void:
			if not ok:
				mount_feedback.emit(str(data.get("error", "Could not load mounts from server.")))
				return
			var owned: Array = data.get("owned_mounts", []) if data.get("owned_mounts") is Array else []
			load_owned_mounts(owned, str(data.get("active_mount_id", "")))
	)


func set_current_map(map_id: String) -> void:
	_current_map_id = map_id
	if _is_mounted and not MountCatalog.is_mount_allowed_on_map(map_id) and _mounted_player != null:
		dismount(_mounted_player, "Mounts are prohibited in this area.")


func load_owned_mounts(owned_list: Array, active_id: String = "") -> void:
	_owned_mounts.clear()
	for entry in owned_list:
		if entry is Dictionary:
			var mid := str(entry.get("mount_id", ""))
			if not MountCatalog.get_mount(mid).is_empty():
				_owned_mounts[mid] = entry.duplicate(true)
	if not active_id.is_empty() and _owned_mounts.has(active_id):
		_active_mount_id = active_id
	elif not _owned_mounts.is_empty():
		_active_mount_id = str(_owned_mounts.keys()[0])
	else:
		_active_mount_id = ""
	mount_collection_changed.emit()


func grant_mount(mount_id: String, source: String = "gameplay", make_active_if_none: bool = true) -> bool:
	var mdef := MountCatalog.get_mount(mount_id)
	if mdef.is_empty():
		return false
	if _owned_mounts.has(mount_id):
		return false
	if _gateway != null and _character_id > 0:
		_gateway.api_request(HTTPClient.METHOD_POST, "/api/mounts/acquire", {
			"character_id": _character_id, "mount_id": mount_id, "source": source,
		}, func(ok: bool, _code: int, data: Dictionary) -> void:
			if not ok:
				mount_feedback.emit(str(data.get("error", "Could not save mount unlock.")))
				return
			var owned: Array = _owned_mounts.values()
			owned.append({"mount_id": mount_id, "rarity": str(mdef.get("rarity", "common")), "acquired_via": source})
			load_owned_mounts(owned, _active_mount_id if not _active_mount_id.is_empty() else (mount_id if make_active_if_none else ""))
			mount_feedback.emit("Mount Unlocked: %s!" % str(mdef.get("name", mount_id)))
		)
		return true
	_owned_mounts[mount_id] = {
		"mount_id": mount_id,
		"rarity": str(mdef.get("rarity", "common")),
		"acquired_via": source,
	}
	if make_active_if_none and _active_mount_id.is_empty():
		_active_mount_id = mount_id
	mount_collection_changed.emit()
	mount_feedback.emit("Mount Unlocked: %s!" % str(mdef.get("name", mount_id)))
	return true


func owns_mount(mount_id: String) -> bool:
	return _owned_mounts.has(mount_id)


func get_owned_mount_ids() -> Array[String]:
	var out: Array[String] = []
	for k in _owned_mounts.keys():
		out.append(str(k))
	return out


func get_active_mount_id() -> String:
	return _active_mount_id


func is_mounted() -> bool:
	return _is_mounted


func set_active_mount(mount_id: String) -> bool:
	if not _owned_mounts.has(mount_id):
		mount_feedback.emit("You do not own this mount.")
		return false
	if _gateway != null and _character_id > 0:
		_gateway.api_request(HTTPClient.METHOD_POST, "/api/mounts/active", {
			"character_id": _character_id, "mount_id": mount_id,
		}, func(ok: bool, _code: int, data: Dictionary) -> void:
			if not ok:
				mount_feedback.emit(str(data.get("error", "Could not select mount.")))
				return
			_active_mount_id = mount_id
			mount_collection_changed.emit()
		)
		return true
	_active_mount_id = mount_id
	mount_collection_changed.emit()
	return true


func can_summon(player: PlayerController, map_id: String = "") -> Dictionary:
	var mid := _active_mount_id
	if mid.is_empty() or not _owned_mounts.has(mid):
		return {"ok": false, "reason": "No owned mount selected."}
	if player == null or not is_instance_valid(player):
		return {"ok": false, "reason": "Invalid player."}
	if player.is_dead():
		return {"ok": false, "reason": "Cannot summon a mount while dead."}
	var check_map := map_id if not map_id.is_empty() else _current_map_id
	if not MountCatalog.is_mount_allowed_on_map(check_map):
		return {"ok": false, "reason": "Mounts cannot be summoned inside dungeons or arenas."}
	return {"ok": true, "mount_id": mid}


func summon_mount(player: PlayerController, map_id: String = "") -> Dictionary:
	var chk := can_summon(player, map_id)
	if not bool(chk.get("ok", false)):
		mount_feedback.emit(str(chk.get("reason", "Cannot summon mount.")))
		return chk
	if _gateway != null and _character_id > 0:
		var mid := str(chk.get("mount_id", ""))
		var server_map := map_id if not map_id.is_empty() else _current_map_id
		_gateway.api_request(HTTPClient.METHOD_POST, "/api/mounts/summon", {
			"character_id": _character_id, "mount_id": mid, "map_id": server_map,
		}, func(ok: bool, _code: int, data: Dictionary) -> void:
			if not ok:
				mount_feedback.emit(str(data.get("error", "Server rejected mount summon.")))
				return
			_summon_mount_local(player, mid, data)
		)
		return {"ok": true, "pending": true, "mount_id": str(chk.get("mount_id", ""))}
	return _summon_mount_local(player, str(chk.get("mount_id", "")), {})


func select_and_summon(player: PlayerController, mount_id: String, map_id: String = "") -> void:
	if not _owned_mounts.has(mount_id):
		mount_feedback.emit("You do not own this mount.")
		return
	if _gateway == null or _character_id <= 0:
		set_active_mount(mount_id)
		summon_mount(player, map_id)
		return
	_gateway.api_request(HTTPClient.METHOD_POST, "/api/mounts/active", {
		"character_id": _character_id, "mount_id": mount_id,
	}, func(ok: bool, _code: int, data: Dictionary) -> void:
		if not ok:
			mount_feedback.emit(str(data.get("error", "Could not select mount.")))
			return
		_active_mount_id = mount_id
		mount_collection_changed.emit()
		summon_mount(player, map_id)
	)


func _summon_mount_local(player: PlayerController, mid: String, server_data: Dictionary) -> Dictionary:
	if _is_mounted:
		dismount(player)
	var mdef := MountCatalog.get_mount(mid)
	_mounted_player = player
	_is_mounted = true

	var walk_mult := float(server_data.get("speed_mult", mdef.get("speed_mult", 1.35)))
	var sprint_mult := float(server_data.get("sprint_mult", mdef.get("sprint_mult", 1.55)))
	player.set_mounted_state(true, walk_mult, sprint_mult)

	# Attach 3D mount model under PlayerPresentation (preserves player male/female appearance & orientation)
	var pres := player.get_node_or_null("VisualRoot") as Node3D
	if pres == null:
		pres = player.get_node_or_null("PlayerPresentation") as Node3D
	var host := pres if pres != null else player
	_mount_visual_root = Node3D.new()
	_mount_visual_root.name = "ActiveMountVisual"
	host.add_child(_mount_visual_root)

	var path := str(mdef.get("asset_path", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var sc := load(path) as PackedScene
		if sc != null:
			var inst := sc.instantiate() as Node3D
			if inst != null:
				inst.scale = Vector3.ONE * float(mdef.get("scale", 1.25))
				_mount_visual_root.add_child(inst)
				var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
				var idle_a := str(mdef.get("idle_anim", ""))
				if ap != null and not idle_a.is_empty() and ap.has_animation(idle_a):
					var anim := ap.get_animation(idle_a)
					if anim != null:
						anim.loop_mode = Animation.LOOP_LINEAR
					ap.play(idle_a)

	# Legendary Ethereal Aura (low-end friendly OmniLight3D)
	if str(mdef.get("rarity", "")) == "legendary":
		var aura := OmniLight3D.new()
		aura.light_color = mdef.get("aura_color", Color(0.88, 0.65, 1.0))
		aura.light_energy = 2.2
		aura.omni_range = 4.5
		aura.position = Vector3(0.0, 1.2, 0.0)
		_mount_visual_root.add_child(aura)

	if not player.died.is_connected(_on_player_died):
		player.died.connect(_on_player_died)
	mount_state_changed.emit(true, mid)
	mount_feedback.emit("Summoned %s!" % str(mdef.get("name", mid)))
	return {"ok": true, "mount_id": mid, "speed_mult": walk_mult, "sprint_mult": sprint_mult}


func dismount(player: PlayerController = null, reason: String = "") -> void:
	var target := player if player != null else _mounted_player
	if _mount_visual_root != null and is_instance_valid(_mount_visual_root):
		_mount_visual_root.queue_free()
	_mount_visual_root = null
	if target != null and is_instance_valid(target):
		target.set_mounted_state(false, 1.0, 1.0)
	_is_mounted = false
	_mounted_player = null
	mount_state_changed.emit(false, "")
	if not reason.is_empty():
		mount_feedback.emit(reason)


func toggle_quick_mount(player: PlayerController, map_id: String = "") -> Dictionary:
	if _is_mounted:
		dismount(player, "Dismounted.")
		return {"ok": true, "mounted": false}
	var res := summon_mount(player, map_id)
	res["mounted"] = bool(res.get("ok", false))
	return res


func _on_player_died(_source_type: String) -> void:
	if _is_mounted:
		dismount(_mounted_player, "Dismounted upon defeat.")
