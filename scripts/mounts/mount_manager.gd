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
var _mount_motion_state: bool = false


func _process(delta: float) -> void:
	if not _is_mounted or _mounted_player == null or not is_instance_valid(_mounted_player):
		return
	if _mount_visual_root == null or not is_instance_valid(_mount_visual_root):
		return
	var flat_speed := Vector2(_mounted_player.velocity.x, _mounted_player.velocity.z).length()
	var moving := flat_speed > 0.25
	if moving != _mount_motion_state:
		_mount_motion_state = moving
		update_mount_motion(moving)
	var mdef := MountCatalog.get_mount(_active_mount_id)
	var yaw_offset := deg_to_rad(float(mdef.get("yaw_offset_deg", 180.0)))
	var pres := _mounted_player.get_presentation()
	if pres != null and _mount_visual_root.get_parent() == pres:
		_mount_visual_root.rotation.y = yaw_offset
	else:
		var forward := _mounted_player.get_forward_direction()
		_mount_visual_root.rotation.y = atan2(-forward.x, -forward.z) + yaw_offset
	var is_flying := bool(mdef.get("is_flying", false))
	var t := float(Time.get_ticks_msec()) * 0.001
	var hover_y := 0.0
	if is_flying:
		var base_hover := float(mdef.get("hover_height", 1.15))
		var amp := float(mdef.get("bob_amp", 0.16))
		hover_y = base_hover + sin(t * 4.2) * amp
		_mount_visual_root.position.y = lerpf(_mount_visual_root.position.y, hover_y, clampf(delta * 10.0, 0.0, 1.0))
		_mount_visual_root.rotation.x = lerpf(_mount_visual_root.rotation.x, 0.08 if moving else 0.0, clampf(delta * 6.0, 0.0, 1.0))
	else:
		hover_y = (sin(t * 14.0) * 0.035) if moving else 0.0
		_mount_visual_root.position.y = lerpf(_mount_visual_root.position.y, hover_y, clampf(delta * 14.0, 0.0, 1.0))
		_mount_visual_root.rotation.x = lerpf(_mount_visual_root.rotation.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))

	var pres_check := _mounted_player.get_presentation()
	if pres_check != null:
		pres_check.set_mounted_y_offset(_mount_visual_root.position.y)


func setup_server_state(character_id: int) -> void:
	_character_id = character_id
	_gateway = get_node_or_null("/root/AuthGateway")
	if _gateway == null or _character_id <= 0:
		grant_mount("mount_meadow_runner", "starter_mount", true)
		return
	_gateway.api_request(HTTPClient.METHOD_GET, "/api/mounts?character_id=%d" % _character_id, {},
		func(ok: bool, _code: int, data: Dictionary) -> void:
			if not ok:
				mount_feedback.emit(str(data.get("error", "Could not load mounts from server.")))
				return
			var owned: Array = data.get("owned_mounts", []) if data.get("owned_mounts") is Array else []
			if owned.is_empty() and _owned_mounts.is_empty():
				_grant_starter_mount_from_server()
			elif not owned.is_empty():
				var merged := _owned_mounts.duplicate(true)
				for entry in owned:
					if entry is Dictionary:
						var mid := str(entry.get("mount_id", ""))
						if not MountCatalog.get_mount(mid).is_empty():
							merged[mid] = entry.duplicate(true)
				load_owned_mounts(merged.values(), str(data.get("active_mount_id", _active_mount_id)))
	)


func _grant_starter_mount_from_server() -> void:
	if _gateway == null or _character_id <= 0:
		return
	_gateway.api_request(HTTPClient.METHOD_POST, "/api/mounts/acquire", {
		"character_id": _character_id,
		"mount_id": "mount_meadow_runner",
		"source": "starter_mount",
	}, func(ok: bool, _code: int, data: Dictionary) -> void:
		if not ok:
			mount_feedback.emit(str(data.get("error", "Starter mount could not be unlocked.")))
			return
		load_owned_mounts([{"mount_id": "mount_meadow_runner", "rarity": "common", "acquired_via": "starter_mount"}], "mount_meadow_runner")
		mount_feedback.emit("Your Meadow Runner is ready. Press R to ride.")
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
			if source == "gm_provision":
				set_active_mount(mount_id)
			mount_feedback.emit("Mount Unlocked: %s!" % str(mdef.get("name", mount_id)))
		)
		return true
	_owned_mounts[mount_id] = {
		"mount_id": mount_id,
		"rarity": str(mdef.get("rarity", "common")),
		"acquired_via": source,
	}
	if (make_active_if_none and _active_mount_id.is_empty()) or source == "gm_provision":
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
	if _active_mount_id.is_empty() and not _owned_mounts.is_empty():
		_active_mount_id = str(_owned_mounts.keys()[0])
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

	# Attach 3D mount model under PlayerPresentation so mount & rider rotate in lockstep
	var pres := player.get_presentation()
	var host: Node3D = pres if pres != null else player
	_mount_visual_root = Node3D.new()
	_mount_visual_root.name = "ActiveMountVisual"
	host.add_child(_mount_visual_root)
	var saddle_y := float(mdef.get("saddle_y", 1.0))
	var init_hover := float(mdef.get("hover_height", 1.15)) if bool(mdef.get("is_flying", false)) else 0.0
	_mount_visual_root.position = Vector3(0.0, init_hover, 0.0)
	var yaw_offset := deg_to_rad(float(mdef.get("yaw_offset_deg", 180.0)))
	if pres != null:
		_mount_visual_root.rotation.y = yaw_offset
	else:
		var init_fwd := player.get_forward_direction()
		_mount_visual_root.rotation.y = atan2(-init_fwd.x, -init_fwd.z) + yaw_offset

	var path := str(mdef.get("asset_path", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var sc := load(path) as PackedScene
		if sc != null:
			var inst := sc.instantiate() as Node3D
			if inst != null:
				inst.scale = Vector3.ONE * float(mdef.get("scale", 1.25))
				inst.position = Vector3.ZERO
				_mount_visual_root.add_child(inst)
				_mount_visual_root.set_meta("mount_model", inst)
				var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
				if ap != null:
					_mount_visual_root.set_meta("mount_animation_player", ap)
					_play_mount_animation(ap, str(mdef.get("idle_anim", "")))
			else:
				mount_feedback.emit("Mount model could not be created; using riding speed without a model.")
		else:
			mount_feedback.emit("Mount model is unavailable; using riding speed without a model.")
	else:
		mount_feedback.emit("Mount asset is missing; using riding speed without a model.")
	if pres != null:
		pres.set_mounted_visual(true, saddle_y)
		pres.set_mounted_y_offset(init_hover)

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


func update_mount_motion(is_moving: bool) -> void:
	if not _is_mounted or _mount_visual_root == null or not is_instance_valid(_mount_visual_root):
		return
	var mdef := MountCatalog.get_mount(_active_mount_id)
	var ap := _mount_visual_root.get_meta("mount_animation_player", null) as AnimationPlayer
	if ap != null:
		var anim_name := str(mdef.get("idle_anim", ""))
		if is_moving:
			var gallop_anim := str(mdef.get("move_anim", ""))
			var walk_anim := str(mdef.get("walk_anim", ""))
			var sprinting := _mounted_player != null and is_instance_valid(_mounted_player) and Vector2(_mounted_player.velocity.x, _mounted_player.velocity.z).length() > (_mounted_player.walk_speed * 1.25)
			anim_name = gallop_anim if (sprinting or walk_anim.is_empty()) else walk_anim
		_play_mount_animation(ap, anim_name)
	_mount_visual_root.position.y = lerpf(_mount_visual_root.position.y, 0.04 if is_moving else 0.0, 0.18)


func _play_mount_animation(ap: AnimationPlayer, animation_name: String) -> void:
	if ap == null or animation_name.is_empty() or not ap.has_animation(animation_name):
		return
	var anim := ap.get_animation(animation_name)
	if anim != null:
		anim.loop_mode = Animation.LOOP_LINEAR
	if ap.current_animation != animation_name or not ap.is_playing():
		ap.play(animation_name, 0.15)


func dismount(player: PlayerController = null, reason: String = "") -> void:
	var target := player if player != null else _mounted_player
	if _mount_visual_root != null and is_instance_valid(_mount_visual_root):
		if _mount_visual_root.get_parent() != null:
			_mount_visual_root.get_parent().remove_child(_mount_visual_root)
		_mount_visual_root.queue_free()
	_mount_visual_root = null
	if target != null and is_instance_valid(target):
		target.set_mounted_state(false, 1.0, 1.0)
		var pres := target.get_presentation()
		if pres != null:
			pres.set_mounted_visual(false)
	_is_mounted = false
	_mount_motion_state = false
	_mounted_player = null
	mount_state_changed.emit(false, "")
	if not reason.is_empty():
		mount_feedback.emit(reason)


func toggle_quick_mount(player: PlayerController, map_id: String = "") -> Dictionary:
	if _is_mounted:
		dismount(player, "Dismounted.")
		return {"ok": true, "mounted": false}
	if _owned_mounts.is_empty() and (_gateway == null or _character_id <= 0):
		grant_mount("mount_meadow_runner", "starter_mount", true)
	var res := summon_mount(player, map_id)
	res["mounted"] = bool(res.get("ok", false))
	return res


func _on_player_died(_source_type: String) -> void:
	if _is_mounted:
		dismount(_mounted_player, "Dismounted upon defeat.")
