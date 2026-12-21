class_name PlayerController
extends CharacterBody3D

signal vitals_changed(hit_points: int, max_hit_points: int, skill_points: int, max_skill_points: int)
signal identity_changed(display_name: String, character_level: int, character_class: String)
signal authority_mode_changed(mode: AuthorityMode)
signal local_jump_requested()
signal interaction_triggered(target: Interactable)
signal attack_requested()
signal dashed(direction: Vector3)
signal blinked(from_pos: Vector3, to_pos: Vector3)
signal died(source_type: String)
signal respawned()

enum AuthorityMode {
	LOCAL_PREDICTION,
	SERVER_SIMULATION,
	REMOTE_PRESENTATION,
}

@export var display_name: String = "Wanderer"
@export var character_level: int = 1
@export var character_class: String = "Swordsman"
@export var max_hit_points: int = 100
@export var max_skill_points: int = 50
@export var starting_hit_points: int = 100
@export var starting_skill_points: int = 50
@export var walk_speed: float = 3.2
@export var run_speed: float = 6.0
@export var acceleration: float = 24.0
@export var deceleration: float = 28.0
@export var air_control: float = 0.35
@export var jump_height: float = 1.3
@export var gravity: float = 20.0
@export var rotation_smoothing: float = 12.0
@export var remote_position_smoothing: float = 14.0
@export var initial_network_id: int = 0
@export var local_player: bool = false
@export var camera_rig_path: NodePath = ^"CameraRig"
@export var presentation_path: NodePath = ^"Visual"
@export var player_input_path: NodePath = ^"PlayerInput"
@export var interaction_origin_path: NodePath = ^"InteractionOrigin"

var authority_mode: AuthorityMode = AuthorityMode.REMOTE_PRESENTATION
var network_id: int = 0

var _camera_rig: PlayerCameraRig
var _presentation: PlayerPresentation
var _player_input: PlayerInput
var _interaction_origin: Marker3D
var _interactor: PlayerInteractor
var _input_state: PlayerInputState = PlayerInputState.new()
var _last_local_command: PlayerInputState = PlayerInputState.new()
var _pending_server_input: PlayerInputState
var _has_server_input: bool = false
var _remote_state: PlayerReplicationState = PlayerReplicationState.new()
var _has_remote_state: bool = false
var _server_correction_target: Vector3 = Vector3.ZERO
var _server_correction_blend_speed: float = 10.0
var _has_server_correction: bool = false
var _device_input_enabled: bool = true
var _visual_yaw: float = 0.0
var _target_visual_yaw: float = 0.0
var _sprinting: bool = false
@export var dash_distance: float = 4.5
@export var dash_duration: float = 0.22
@export var dash_cooldown: float = 3.0
@export var blink_range: float = 7.0
@export var blink_cooldown: float = 6.0
@export var blink_mana_cost: int = 18
var _dash_timer: float = 0.0
var _dash_cd_timer: float = 0.0
var _dash_dir: Vector3 = Vector3.ZERO
var _blink_cd_timer: float = 0.0
var _is_mounted: bool = false
var _mount_speed_mult: float = 1.0
var _mount_sprint_mult: float = 1.0
var _tick: int = 0
var _display_name: String = "Wanderer"
var _character_level: int = 1
var _character_class: String = "Swordsman"
var _account_role: String = "player"
var _rank_title: String = ""
var _nameplate_root: Node3D
var _gm_badge_label: Label3D
var _nameplate_label: Label3D
var _is_dead: bool = false
var _save_point: Dictionary = {"id": "asteria_town", "name": "Asteria Town Square", "pos": Vector3(0.0, 0.25, 11.0)}
var _hit_points: int = 100
var _max_hit_points: int = 100
var _skill_points: int = 50
var _max_skill_points: int = 50
var _allocated_primary_stats: Dictionary = {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0}
var _locked_combat_target: Node3D = null
var _auto_attack_timer: float = 0.0
var _target_ring: MeshInstance3D = null


func _ready() -> void:
	_camera_rig = get_node_or_null(camera_rig_path) as PlayerCameraRig
	_presentation = get_node_or_null(presentation_path) as PlayerPresentation
	_player_input = get_node_or_null(player_input_path) as PlayerInput
	_interaction_origin = get_node_or_null(interaction_origin_path) as Marker3D
	_interactor = _interaction_origin as PlayerInteractor
	if _player_input != null and not _player_input.interact_requested.is_connected(_on_interact_requested):
		_player_input.interact_requested.connect(_on_interact_requested)
	if _player_input != null and not _player_input.attack_requested.is_connected(_on_attack_requested):
		_player_input.attack_requested.connect(_on_attack_requested)
	if _player_input != null and not _player_input.dash_requested.is_connected(_on_dash_requested):
		_player_input.dash_requested.connect(_on_dash_requested)
	if _interactor != null and not _interactor.interaction_triggered.is_connected(_on_interactor_triggered):
		_interactor.interaction_triggered.connect(_on_interactor_triggered)
	network_id = initial_network_id if initial_network_id > 0 else 0
	_display_name = display_name
	_character_level = maxi(character_level, 1)
	_character_class = character_class
	_max_hit_points = maxi(max_hit_points, 1)
	_max_skill_points = maxi(max_skill_points, 0)
	_hit_points = clampi(starting_hit_points, 0, _max_hit_points)
	_skill_points = clampi(starting_skill_points, 0, _max_skill_points)
	add_to_group("player")
	if local_player:
		acquire_local_authority()
	else:
		set_authority_mode(AuthorityMode.REMOTE_PRESENTATION)
	_emit_all_player_state()


func set_authority_mode(mode: AuthorityMode) -> void:
	authority_mode = mode
	_input_state.jump = false
	_has_server_input = false
	_has_server_correction = false
	_last_local_command.reset()
	match authority_mode:
		AuthorityMode.LOCAL_PREDICTION:
			if _camera_rig != null:
				_camera_rig.set_camera_active(true)
			if _player_input != null:
				_player_input.set_input_enabled(true)
		AuthorityMode.SERVER_SIMULATION:
			if _camera_rig != null:
				_camera_rig.set_camera_active(false)
			if _player_input != null:
				_player_input.set_input_enabled(false)
		AuthorityMode.REMOTE_PRESENTATION:
			if _camera_rig != null:
				_camera_rig.set_camera_active(false)
			if _player_input != null:
				_player_input.set_input_enabled(false)
			_input_state.reset()
	authority_mode_changed.emit(authority_mode)


func acquire_local_authority() -> void:
	if network_id <= 0:
		assign_network_id(int(get_instance_id()))
	set_authority_mode(AuthorityMode.LOCAL_PREDICTION)


func release_local_authority() -> void:
	set_authority_mode(AuthorityMode.REMOTE_PRESENTATION)


func assign_network_id(new_network_id: int) -> void:
	if new_network_id <= 0:
		push_warning("PlayerController: refusing invalid network id %d" % new_network_id)
		return
	network_id = new_network_id


func get_network_id() -> int:
	return network_id


func is_local_player() -> bool:
	return authority_mode == AuthorityMode.LOCAL_PREDICTION


func is_remote_presentation() -> bool:
	return authority_mode == AuthorityMode.REMOTE_PRESENTATION


func set_device_input_enabled(enabled: bool) -> void:
	_device_input_enabled = enabled
	if _player_input != null and not enabled:
		_player_input.clear_mouse_capture()


func set_local_input_state(state: PlayerInputState) -> void:
	_input_state.copy_from(state)


func get_local_input_state() -> PlayerInputState:
	return _input_state


func get_last_local_command() -> PlayerInputState:
	return _last_local_command.duplicate_state()


func apply_network_correction(state: PlayerReplicationState, snap_threshold: float = 1.5, blend_speed: float = 10.0) -> void:
	if authority_mode != AuthorityMode.LOCAL_PREDICTION or state == null:
		return
	var error_distance := global_position.distance_to(state.position)
	if error_distance > snap_threshold:
		global_position = state.position
		velocity = state.velocity
		_visual_yaw = state.visual_yaw
		_target_visual_yaw = state.visual_yaw
		if _presentation != null:
			_presentation.rotation.y = _visual_yaw
		_has_server_correction = false
	else:
		_server_correction_target = state.position
		_server_correction_blend_speed = maxf(blend_speed, 0.0)
		_has_server_correction = true


func has_pending_network_correction() -> bool:
	return _has_server_correction


func set_server_input(state: PlayerInputState) -> void:
	_pending_server_input = state.duplicate_state()
	_has_server_input = true


func clear_server_input() -> void:
	_has_server_input = false


func get_replication_state() -> PlayerReplicationState:
	var state := PlayerReplicationState.new()
	state.network_id = network_id
	state.position = global_position
	state.velocity = velocity
	state.visual_yaw = _visual_yaw
	state.on_floor = is_on_floor()
	state.sprinting = _sprinting
	state.tick = _tick
	return state


func apply_replication_state(state: PlayerReplicationState) -> void:
	if state == null:
		return
	if network_id <= 0 and state.network_id > 0:
		network_id = state.network_id
	_remote_state = state
	if not _has_remote_state or authority_mode != AuthorityMode.REMOTE_PRESENTATION:
		_has_remote_state = true
		global_position = state.position
		velocity = state.velocity
		_visual_yaw = state.visual_yaw
		_target_visual_yaw = state.visual_yaw
		_sprinting = state.sprinting
		if _presentation != null:
			_presentation.rotation.y = _visual_yaw
	_has_remote_state = true


func get_forward_direction() -> Vector3:
	if _presentation != null:
		var f := -_presentation.global_transform.basis.z
		f.y = 0.0
		if f.length_squared() > 0.0001:
			return f.normalized()
	return Vector3(-sin(_visual_yaw), 0.0, -cos(_visual_yaw)).normalized()


func set_visual_yaw_immediate(yaw: float) -> void:
	_visual_yaw = yaw
	_target_visual_yaw = yaw
	if _presentation != null:
		_presentation.rotation.y = yaw


func face_toward_position(world_position: Vector3) -> void:
	var flat := world_position - global_position
	flat.y = 0.0
	if flat.length_squared() > 0.0001:
		_target_visual_yaw = atan2(-flat.x, -flat.z)


func _on_attack_requested() -> void:
	if authority_mode != AuthorityMode.LOCAL_PREDICTION or not _device_input_enabled or _is_dead:
		return
	attack_requested.emit()


func is_dead() -> bool:
	return _is_dead


func set_save_point(sp_id: String, sp_name: String, pos: Vector3) -> void:
	_save_point = {"id": sp_id, "name": sp_name, "pos": pos}


func get_save_point() -> Dictionary:
	return _save_point.duplicate()


func die(source_type: String = "normal") -> void:
	if _is_dead:
		return
	_is_dead = true
	set_vitals(0, _max_hit_points, _skill_points, _max_skill_points)
	velocity = Vector3.ZERO
	if _presentation != null:
		_presentation.play_skill_action("Death_A", 0.08, 2.0)
	died.emit(source_type)


func respawn_at(pos: Vector3, hp_pct: float = 0.75, sp_pct: float = 0.60) -> void:
	_is_dead = false
	global_position = pos
	velocity = Vector3.ZERO
	var new_hp := maxi(int(round(float(_max_hit_points) * hp_pct)), 1)
	var new_sp := maxi(int(round(float(_max_skill_points) * sp_pct)), 0)
	set_vitals(new_hp, _max_hit_points, new_sp, _max_skill_points)
	if _presentation != null:
		_presentation.request_state("Idle")
	respawned.emit()


func get_remote_state() -> PlayerReplicationState:
	return _remote_state


func _physics_process(delta: float) -> void:
	if _is_dead:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= gravity * delta
		move_and_slide()
		return
	match authority_mode:
		AuthorityMode.LOCAL_PREDICTION:
			_update_ragnarok_auto_combat(delta)
			if _device_input_enabled and _player_input != null:
				_player_input.sample_input(_input_state, _camera_rig)
			if _input_state.jump:
				local_jump_requested.emit()
			_last_local_command.copy_from(_input_state)
			_simulate_input(_input_state, delta)
			_input_state.jump = false
		AuthorityMode.SERVER_SIMULATION:
			if _has_server_input and _pending_server_input != null:
				_simulate_input(_pending_server_input, delta)
				_has_server_input = false
			else:
				_simulate_input(null, delta)
		AuthorityMode.REMOTE_PRESENTATION:
			_update_remote_presentation(delta)


func _simulate_input(command: PlayerInputState, delta: float) -> void:
	_tick += 1
	var was_on_floor := is_on_floor()
	var move_vector := Vector2.ZERO
	var wants_sprint := false
	var wants_jump := false
	var camera_yaw := 0.0
	if command != null:
		move_vector = command.move.limit_length(1.0)
		wants_sprint = command.sprint
		wants_jump = command.jump
		camera_yaw = command.camera_yaw
	var forward := Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))
	var right := Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw))
	var wish_direction := right * move_vector.x - forward * move_vector.y
	wish_direction.y = 0.0
	if wish_direction.length_squared() > 1.0:
		wish_direction = wish_direction.normalized()
	var target_speed := (run_speed * _mount_sprint_mult) if wants_sprint else (walk_speed * _mount_speed_mult)
	var horizontal_velocity := Vector3(velocity.x, 0.0, velocity.z)
	var control_factor := 1.0 if is_on_floor() else air_control
	var accel_rate := acceleration if wish_direction.length_squared() > 0.0001 else deceleration
	var blend := clampf(accel_rate * control_factor * delta, 0.0, 1.0)
	_dash_cd_timer = maxf(_dash_cd_timer - delta, 0.0)
	_blink_cd_timer = maxf(_blink_cd_timer - delta, 0.0)
	if _dash_timer > 0.0:
		_dash_timer = maxf(_dash_timer - delta, 0.0)
		var dash_speed := dash_distance / maxf(dash_duration, 0.05)
		horizontal_velocity = _dash_dir * dash_speed
	else:
		horizontal_velocity = horizontal_velocity.lerp(wish_direction * target_speed, blend)
	velocity.x = horizontal_velocity.x
	velocity.z = horizontal_velocity.z
	if is_on_floor():
		if velocity.y < 0.0:
			velocity.y = 0.0
		if wants_jump:
			velocity.y = sqrt(2.0 * gravity * jump_height)
	else:
		velocity.y -= gravity * delta
	move_and_slide()
	var horizontal_speed := Vector2(velocity.x, velocity.z).length()
	_sprinting = wants_sprint and horizontal_speed > walk_speed + 0.25
	if wish_direction.length_squared() > 0.0001 and horizontal_speed > 0.2:
		_target_visual_yaw = atan2(-wish_direction.x, -wish_direction.z)
	var yaw_blend := clampf(rotation_smoothing * delta, 0.0, 1.0)
	_visual_yaw = lerp_angle(_visual_yaw, _target_visual_yaw, yaw_blend)
	if _presentation != null:
		_presentation.rotation.y = _visual_yaw
		_presentation.update_state(horizontal_speed, velocity.y, is_on_floor(), delta)
	if not was_on_floor and is_on_floor() and _presentation != null:
		_presentation.notify_landed()
	if _has_server_correction:
		var correction_blend := clampf(_server_correction_blend_speed * delta, 0.0, 1.0)
		global_position = global_position.lerp(_server_correction_target, correction_blend)
		if global_position.distance_squared_to(_server_correction_target) < 0.001:
			global_position = _server_correction_target
			_has_server_correction = false
	if authority_mode == AuthorityMode.LOCAL_PREDICTION and _interactor != null:
		_interactor.refresh_focus()


func _update_remote_presentation(delta: float) -> void:
	if not _has_remote_state:
		return
	var blend := clampf(remote_position_smoothing * delta, 0.0, 1.0)
	global_position = global_position.lerp(_remote_state.position, blend)
	velocity = _remote_state.velocity
	var yaw_blend := clampf(rotation_smoothing * delta, 0.0, 1.0)
	_visual_yaw = lerp_angle(_visual_yaw, _remote_state.visual_yaw, yaw_blend)
	_target_visual_yaw = _visual_yaw
	_sprinting = _remote_state.sprinting
	if _presentation != null:
		_presentation.rotation.y = _visual_yaw
		var horizontal_speed := Vector2(velocity.x, velocity.z).length()
		_presentation.update_state(horizontal_speed, velocity.y, _remote_state.on_floor, delta)


func get_hit_points() -> int:
	return _hit_points


func get_max_hit_points() -> int:
	return _max_hit_points


func get_skill_points() -> int:
	return _skill_points


func get_max_skill_points() -> int:
	return _max_skill_points


func get_mana_points() -> int:
	return _skill_points


func get_max_mana_points() -> int:
	return _max_skill_points


func get_display_name() -> String:
	return _display_name


func get_character_level() -> int:
	return _character_level


func get_character_class() -> String:
	return _character_class


func set_vitals(new_hit_points: int, new_max_hit_points: int, new_skill_points: int, new_max_skill_points: int) -> void:
	_max_hit_points = maxi(new_max_hit_points, 1)
	_hit_points = clampi(new_hit_points, 0, _max_hit_points)
	_max_skill_points = maxi(new_max_skill_points, 0)
	_skill_points = clampi(new_skill_points, 0, _max_skill_points)
	vitals_changed.emit(_hit_points, _max_hit_points, _skill_points, _max_skill_points)


func set_character_identity(new_display_name: String, new_character_level: int, new_character_class: String) -> void:
	_display_name = new_display_name
	_character_level = maxi(new_character_level, 1)
	_character_class = new_character_class
	_refresh_overhead_nameplate()
	identity_changed.emit(_display_name, _character_level, _character_class)


func set_allocated_primary_stats(stats: Dictionary) -> void:
	for key in ["str", "agi", "vit", "int", "dex", "luk"]:
		_allocated_primary_stats[key] = maxi(int(stats.get(key, 0)), 0)

func get_allocated_primary_stats() -> Dictionary:
	return _allocated_primary_stats.duplicate(true)

func set_account_role(new_role: String) -> void:
	_account_role = PlayerIdentity.sanitize_role(new_role)
	_refresh_overhead_nameplate()


func get_account_role() -> String:
	return _account_role


func is_gm() -> bool:
	return _account_role == "gm" or _account_role == "game_master"


func set_rank_title(title: String) -> void:
	_rank_title = title.strip_edges()
	_refresh_overhead_nameplate()


func get_rank_title() -> String:
	return _rank_title


func _ensure_overhead_nameplate() -> void:
	if _nameplate_root != null and is_instance_valid(_nameplate_root):
		return
	_nameplate_root = Node3D.new()
	_nameplate_root.name = "OverheadNameplate"
	_nameplate_root.position = Vector3(0.0, 2.35, 0.0)
	add_child(_nameplate_root)

	_gm_badge_label = Label3D.new()
	_gm_badge_label.name = "GMBadgeLabel"
	_gm_badge_label.text = "[GM]"
	_gm_badge_label.position = Vector3(0.0, 0.28, 0.0)
	_gm_badge_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_gm_badge_label.font_size = 28
	_gm_badge_label.outline_size = 8
	_gm_badge_label.modulate = Color(1.0, 0.84, 0.24)
	_gm_badge_label.outline_modulate = Color(0.32, 0.06, 0.08, 0.95)
	_gm_badge_label.visible = false
	_nameplate_root.add_child(_gm_badge_label)

	_nameplate_label = Label3D.new()
	_nameplate_label.name = "CharacterNameLabel"
	_nameplate_label.position = Vector3(0.0, 0.0, 0.0)
	_nameplate_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_nameplate_label.font_size = 26
	_nameplate_label.outline_size = 6
	_nameplate_label.modulate = Color(0.96, 0.96, 0.98)
	_nameplate_label.outline_modulate = Color(0.06, 0.08, 0.14, 0.92)
	_nameplate_root.add_child(_nameplate_label)


func _refresh_overhead_nameplate() -> void:
	if not is_inside_tree():
		call_deferred("_refresh_overhead_nameplate")
		return
	_ensure_overhead_nameplate()
	if _nameplate_label != null:
		if is_gm():
			_nameplate_label.text = "[GM] %s" % _display_name
			_nameplate_label.modulate = Color(1.0, 0.86, 0.28)
			_nameplate_label.outline_modulate = Color(0.32, 0.06, 0.08, 0.95)
		else:
			_nameplate_label.text = _display_name
			_nameplate_label.modulate = Color(0.96, 0.96, 0.98)
			_nameplate_label.outline_modulate = Color(0.06, 0.08, 0.14, 0.92)
	if _gm_badge_label != null:
		if not _rank_title.is_empty():
			_gm_badge_label.text = "[%s]" % _rank_title
			_gm_badge_label.modulate = Color(1.0, 0.84, 0.28)
			_gm_badge_label.outline_modulate = Color(0.28, 0.08, 0.42, 0.95)
			_gm_badge_label.visible = true
		else:
			_gm_badge_label.visible = false


func _emit_all_player_state() -> void:
	vitals_changed.emit(_hit_points, _max_hit_points, _skill_points, _max_skill_points)
	identity_changed.emit(_display_name, _character_level, _character_class)


func get_camera_rig() -> PlayerCameraRig:
	return _camera_rig


func get_presentation() -> PlayerPresentation:
	return _presentation


func get_player_input() -> PlayerInput:
	return _player_input


func get_facing_forward() -> Vector3:
	return Vector3(-sin(_visual_yaw), 0.0, -cos(_visual_yaw))


func get_visual_yaw() -> float:
	return _visual_yaw


func get_jump_velocity() -> float:
	return sqrt(2.0 * gravity * jump_height)


func get_current_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func get_interaction_origin() -> Marker3D:
	return _interaction_origin


func get_interactor() -> PlayerInteractor:
	return _interactor


func trigger_dash(direction: Vector3 = Vector3.ZERO) -> Dictionary:
	if _is_dead:
		return {"ok": false, "reason": "Character is dead."}
	if _dash_cd_timer > 0.01:
		return {"ok": false, "reason": "Dash on cooldown.", "remaining": _dash_cd_timer}
	var dir := direction
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		dir = get_forward_direction()
		dir.y = 0.0
	if dir.length_squared() < 0.01:
		dir = Vector3.FORWARD
	_dash_dir = dir.normalized()
	_dash_timer = dash_duration
	_dash_cd_timer = dash_cooldown
	dashed.emit(_dash_dir)
	return {"ok": true, "cooldown": dash_cooldown, "direction": _dash_dir}


func trigger_arcane_blink(class_id: String = "", direction: Vector3 = Vector3.ZERO) -> Dictionary:
	if _is_dead:
		return {"ok": false, "reason": "Character is dead."}
	var cls := class_id.to_lower().strip_edges() if not class_id.is_empty() else _character_class.to_lower().strip_edges()
	if cls != "mage":
		return {"ok": false, "reason": "Arcane Blink is exclusive to Mage."}
	if _blink_cd_timer > 0.01:
		return {"ok": false, "reason": "Arcane Blink on cooldown.", "remaining": _blink_cd_timer}
	if _skill_points < blink_mana_cost:
		return {"ok": false, "reason": "Insufficient Mana."}
	var dir := direction
	dir.y = 0.0
	if dir.length_squared() < 0.01:
		dir = get_forward_direction()
		dir.y = 0.0
	if dir.length_squared() < 0.01:
		dir = Vector3.FORWARD
	dir = dir.normalized()
	var origin := global_position
	var dest := origin + dir * blink_range
	if is_inside_tree() and get_world_3d() != null and get_world_3d().direct_space_state != null:
		var from_eye := origin + Vector3(0.0, 1.0, 0.0)
		var to_eye := dest + Vector3(0.0, 1.0, 0.0)
		var q := PhysicsRayQueryParameters3D.create(from_eye, to_eye)
		q.exclude = [get_rid()]
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			var hp: Vector3 = hit.get("position", to_eye)
			var safe_d := maxf(from_eye.distance_to(hp) - 0.65, 0.0)
			dest = origin + dir * safe_d
	_blink_cd_timer = blink_cooldown
	set_vitals(_hit_points, _max_hit_points, _skill_points - blink_mana_cost, _max_skill_points)
	global_position = dest
	blinked.emit(origin, dest)
	return {"ok": true, "destination": dest, "distance": origin.distance_to(dest), "cooldown": blink_cooldown}


func get_dash_cooldown_remaining() -> float:
	return _dash_cd_timer


func get_blink_cooldown_remaining() -> float:
	return _blink_cd_timer


func _on_dash_requested() -> void:
	trigger_dash()


func set_mounted_state(mounted: bool, walk_mult: float = 1.0, sprint_mult: float = 1.0) -> void:
	_is_mounted = mounted
	_mount_speed_mult = clampf(walk_mult, 1.0, 2.0) if mounted else 1.0
	_mount_sprint_mult = clampf(sprint_mult, 1.0, 2.2) if mounted else 1.0


func is_mounted() -> bool:
	return _is_mounted


func get_basic_attack_range() -> float:
	var cid := _character_class.to_lower().strip_edges()
	if cid in ["mage", "archer", "wizard", "hunter"]:
		return 11.5
	return 2.8


func lock_combat_target(target: Node3D) -> void:
	if target == null or not is_instance_valid(target):
		clear_combat_target()
		return
	if target.has_method("is_alive") and not target.is_alive():
		clear_combat_target()
		return
	var is_new := (_locked_combat_target != target)
	if is_new and _locked_combat_target != null and is_instance_valid(_locked_combat_target) and _locked_combat_target.has_method("set_targeted"):
		_locked_combat_target.call("set_targeted", false)
	_locked_combat_target = target
	if target.has_method("set_targeted"):
		target.call("set_targeted", true)
	if is_new:
		_auto_attack_timer = 0.0
	if is_inside_tree():
		for h in get_tree().get_nodes_in_group("world_hud"):
			if h.has_method("show_monster_target"):
				h.call("show_monster_target", target)
	_ensure_target_ring()
	if _target_ring != null:
		_target_ring.visible = true
		_target_ring.global_position = target.global_position + Vector3(0.0, 0.06, 0.0)


func clear_combat_target() -> void:
	if _locked_combat_target != null and is_instance_valid(_locked_combat_target) and _locked_combat_target.has_method("set_targeted"):
		_locked_combat_target.call("set_targeted", false)
	_locked_combat_target = null
	_auto_attack_timer = 0.0
	if is_inside_tree():
		for h in get_tree().get_nodes_in_group("world_hud"):
			if h.has_method("clear_monster_target"):
				h.call("clear_monster_target")
	if _target_ring != null and is_instance_valid(_target_ring):
		_target_ring.visible = false


func get_locked_combat_target() -> Node3D:
	if _locked_combat_target == null or not is_instance_valid(_locked_combat_target):
		_locked_combat_target = null
		return null
	if _locked_combat_target.has_method("is_alive") and not _locked_combat_target.is_alive():
		clear_combat_target()
		return null
	return _locked_combat_target


func _ensure_target_ring() -> void:
	if _target_ring != null and is_instance_valid(_target_ring):
		return
	var parent_world := get_parent() if get_parent() != null else self
	_target_ring = MeshInstance3D.new()
	_target_ring.name = "RagnarokTargetRing"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.92
	torus.rings = 24
	torus.ring_segments = 8
	_target_ring.mesh = torus
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.25, 0.22, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.28, 0.18)
	mat.emission_energy_multiplier = 2.2
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_target_ring.material_override = mat
	_target_ring.visible = false
	parent_world.add_child(_target_ring)


func _update_ragnarok_auto_combat(delta: float) -> void:
	_auto_attack_timer = maxf(_auto_attack_timer - delta, 0.0)
	var target := get_locked_combat_target()
	if target == null:
		return
	if _target_ring != null and is_instance_valid(_target_ring):
		_target_ring.visible = true
		_target_ring.global_position = target.global_position + Vector3(0.0, 0.06, 0.0)
	var flat_delta := Vector2(target.global_position.x - global_position.x, target.global_position.z - global_position.z)
	var dist := flat_delta.length()
	var atk_range := get_basic_attack_range()
	if dist > atk_range:
		if _player_input != null:
			_player_input.move_to_world_position(target.global_position)
	else:
		if _player_input != null and _player_input.has_method("stop_auto_move"):
			_player_input.stop_auto_move()
		face_toward_position(target.global_position)
		if _auto_attack_timer <= 0.0:
			_auto_attack_timer = 0.90
			attack_requested.emit()


func try_interact() -> bool:
	if _interactor == null:
		return false
	return _interactor.try_interact()


func trigger_interact_if_available() -> bool:
	return try_interact()


func _on_interact_requested() -> void:
	if authority_mode == AuthorityMode.LOCAL_PREDICTION and _device_input_enabled:
		try_interact()


func _on_interactor_triggered(target: Interactable) -> void:
	interaction_triggered.emit(target)
