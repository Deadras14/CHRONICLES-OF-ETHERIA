class_name QuestAutoNavigator
extends Node
## Manages Godot NavigationAgent3D pathfinding, obstacle/stuck recovery,
## manual input override, combat/death interruption, and subtle 3D path markers
## for the currently tracked quest.

enum NavState { IDLE, NAVIGATING, PAUSED, REACHED, CANCELLED, ERROR }

signal state_changed(new_state: int, status_text: String, dest_info: Dictionary)
signal path_updated(points: PackedVector3Array, dest_pos: Vector3)
signal arrived_at_objective(dest_info: Dictionary)

const WORLD_BOUND := 58.0

var _player: PlayerController
var _qm: QuestManager
var _sc: SkillController
var _agent: NavigationAgent3D
var _state: NavState = NavState.IDLE
var _dest: Dictionary = {}
var _status_text: String = ""
var _current_map_id: String = "asteria"
var _path_root: Node3D
var _path_dots: Array[MeshInstance3D] = []
var _dest_ring: MeshInstance3D
var _stuck_timer: float = 0.0
var _stuck_retries: int = 0
var _last_check_pos: Vector3 = Vector3.ZERO
var _continuous_quest_nav: bool = false
var _turning_to_target: bool = false
var _turn_target_yaw: float = 0.0
var _turn_timer: float = 0.0


func set_current_map_id(map_id: String) -> void:
	_current_map_id = map_id
	if _state == NavState.NAVIGATING:
		start_navigation(_continuous_quest_nav)


func notify_loading_started() -> void:
	if _state == NavState.NAVIGATING or _state == NavState.PAUSED:
		cancel_navigation("Paused for map transition")


func setup(player: PlayerController, qm: QuestManager, sc: SkillController, world: Node3D) -> void:
	_player = player
	_qm = qm
	_sc = sc
	if _player != null and _agent == null:
		_agent = NavigationAgent3D.new()
		_agent.name = "QuestNavAgent3D"
		_agent.path_desired_distance = 1.0
		_agent.target_desired_distance = 2.0
		_player.add_child(_agent)
	if _player != null:
		if not _player.died.is_connected(_on_player_died):
			_player.died.connect(_on_player_died)
	if _qm != null:
		if not _qm.quests_updated.is_connected(_on_quests_updated):
			_qm.quests_updated.connect(_on_quests_updated)
		if not _qm.tracked_quest_changed.is_connected(_on_tracked_quest_changed):
			_qm.tracked_quest_changed.connect(_on_tracked_quest_changed)
	if _sc != null:
		if not _sc.skill_executed.is_connected(_on_combat_activity):
			_sc.skill_executed.connect(_on_combat_activity)
	if world != null and _path_root == null:
		_path_root = Node3D.new()
		_path_root.name = "QuestNavPathVisuals"
		world.add_child(_path_root)
		_build_path_visuals()


func get_state() -> int:
	return _state


func get_status_text() -> String:
	return _status_text


func get_destination_info() -> Dictionary:
	return _dest


func get_distance_to_destination() -> float:
	if _player == null or not bool(_dest.get("valid", false)):
		return -1.0
	var p: Vector3 = _dest["pos"]
	return Vector2(_player.global_position.x - p.x, _player.global_position.z - p.z).length()


func start_navigation(continuous: bool = false) -> bool:
	_continuous_quest_nav = continuous
	if _player == null or _qm == null:
		_set_state(NavState.ERROR, "Player not ready")
		return false
	if _player.is_dead():
		_set_state(NavState.ERROR, "Cannot navigate while dead")
		return false
	if _player.has_method("is_incapacitated") and _player.is_incapacitated():
		_set_state(NavState.ERROR, "Cannot navigate while incapacitated")
		return false
	var qid := _qm.get_tracked_quest_id()
	var q := QuestCatalog.get_quest(qid)
	var info := QuestDestinationResolver.resolve_quest(q, _qm, _current_map_id)
	if not bool(info.get("valid", false)):
		_set_state(NavState.ERROR, str(info.get("reason", "Invalid destination")))
		return false
	return _begin_navigation_to_info(info)


func navigate_to_position(target_pos: Vector3, target_name: String, kind: String = "waypoint", stop_dist: float = 2.6) -> bool:
	if _player == null:
		_set_state(NavState.ERROR, "Player not ready")
		return false
	if _player.is_dead():
		_set_state(NavState.ERROR, "Cannot navigate while dead")
		return false
	var info := {
		"valid": true,
		"kind": kind,
		"target_name": target_name,
		"pos": target_pos,
		"stop_dist": stop_dist,
		"objective_label": target_name,
		"map_id": _current_map_id,
		"target_map_id": _current_map_id,
		"cross_map": false,
	}
	return _begin_navigation_to_info(info)


func _begin_navigation_to_info(info: Dictionary) -> bool:
	var target_pos: Vector3 = info["pos"]
	if absf(target_pos.x) > WORLD_BOUND or absf(target_pos.z) > WORLD_BOUND:
		_set_state(NavState.ERROR, "Destination outside world bounds")
		return false

	_dest = info
	_turning_to_target = false
	_stuck_timer = 0.0
	_stuck_retries = 0
	_last_check_pos = _player.global_position
	if _agent != null:
		_agent.target_desired_distance = float(info.get("stop_dist", 2.2))
		_agent.target_position = target_pos
	_set_state(NavState.NAVIGATING, "Navigating to %s" % str(info["target_name"]))
	_refresh_path_visuals()
	return true


func pause_navigation(reason: String = "Paused") -> void:
	if _state == NavState.NAVIGATING:
		_clear_player_auto_move()
		_set_state(NavState.PAUSED, reason)


func cancel_navigation(reason: String = "Cancelled") -> void:
	if _state == NavState.IDLE:
		return
	_clear_player_auto_move()
	_hide_path_visuals()
	_set_state(NavState.CANCELLED, reason)


func notify_manual_input() -> void:
	if _state == NavState.NAVIGATING:
		pause_navigation("Manual control active")


func _physics_process(delta: float) -> void:
	if _turning_to_target and _player != null and is_instance_valid(_player):
		_turn_timer += delta
		_player.rotation.y = lerp_angle(_player.rotation.y, _turn_target_yaw, clampf(delta * 10.0, 0.0, 1.0))
		if absf(angle_difference(_player.rotation.y, _turn_target_yaw)) < 0.03 or _turn_timer >= 0.45:
			_player.rotation.y = _turn_target_yaw
			_turning_to_target = false
	if _state != NavState.NAVIGATING or _player == null or not is_instance_valid(_player):
		return
	if _player.is_dead():
		cancel_navigation("Interrupted by death")
		return
	if _player.has_method("is_incapacitated") and _player.is_incapacitated():
		cancel_navigation("Interrupted while incapacitated")
		return

	var target_pos: Vector3 = _dest.get("pos", Vector3.ZERO)
	var stop_dist := float(_dest.get("stop_dist", 2.3))
	var flat_delta := Vector2(target_pos.x - _player.global_position.x, target_pos.z - _player.global_position.z)
	if flat_delta.length() <= stop_dist:
		_on_destination_reached(target_pos)
		return

	var next_pt := target_pos
	if _agent != null and not _agent.is_navigation_finished():
		next_pt = _agent.get_next_path_position()
	var step_dir := Vector3(next_pt.x - _player.global_position.x, 0.0, next_pt.z - _player.global_position.z)
	if step_dir.length() < 0.15:
		step_dir = Vector3(flat_delta.x, 0.0, flat_delta.y)
	if step_dir.length() > 0.01:
		step_dir = step_dir.normalized()
		var pi := _player.get_node_or_null("PlayerInput") as PlayerInput
		if pi != null:
			pi.set_auto_move_world_dir(step_dir)

	# Stuck detection over 1.2s intervals (with retry limit)
	_stuck_timer += delta
	if _stuck_timer >= 1.2:
		var moved := Vector2(_player.global_position.x - _last_check_pos.x, _player.global_position.z - _last_check_pos.z).length()
		_last_check_pos = _player.global_position
		_stuck_timer = 0.0
		if moved < 0.35:
			_stuck_retries += 1
			if _stuck_retries >= 3:
				_clear_player_auto_move()
				_hide_path_visuals()
				_set_state(NavState.ERROR, "Path blocked or unreachable")
				return
			if _agent != null:
				_agent.target_position = target_pos # recalculate
			_refresh_path_visuals()
		else:
			_stuck_retries = 0


func _on_destination_reached(target_pos: Vector3) -> void:
	_clear_player_auto_move()
	_hide_path_visuals()
	if _player != null:
		var to_t := target_pos - _player.global_position
		to_t.y = 0.0
		if to_t.length() > 0.1:
			_turn_target_yaw = atan2(-to_t.x, -to_t.z)
			_turn_timer = 0.0
			_turning_to_target = true
	_set_state(NavState.REACHED, "Arrived at %s" % str(_dest.get("target_name", "Destination")))
	arrived_at_objective.emit(_dest)


func _clear_player_auto_move() -> void:
	if _player != null:
		var pi := _player.get_node_or_null("PlayerInput") as PlayerInput
		if pi != null:
			pi.set_auto_move_world_dir(Vector3.ZERO)


func _on_player_died(_source_type: String = "") -> void:
	cancel_navigation("Interrupted by death")


func _on_combat_activity(_sk: SkillData, _fb: String) -> void:
	if _state == NavState.NAVIGATING:
		pause_navigation("Paused for combat")


func _on_tracked_quest_changed(_qid: String) -> void:
	if _state == NavState.NAVIGATING:
		start_navigation(_continuous_quest_nav)


func _on_quests_updated() -> void:
	if _qm == null:
		return
	var qid := _qm.get_tracked_quest_id()
	if qid.is_empty():
		return
	var st := _qm.get_quest_status(qid)
	if st == "claimed":
		cancel_navigation("Quest completed")
		return
	if _state == NavState.NAVIGATING:
		if st == "completed" and not _continuous_quest_nav:
			cancel_navigation("Objectives complete")
		else:
			start_navigation(_continuous_quest_nav)


func _set_state(st: NavState, txt: String) -> void:
	_state = st
	_status_text = txt
	state_changed.emit(st, txt, _dest)


func _build_path_visuals() -> void:
	var dot_mat := StandardMaterial3D.new()
	dot_mat.albedo_color = Color(0.35, 0.90, 1.0, 0.85)
	dot_mat.emission_enabled = true
	dot_mat.emission = Color(0.35, 0.90, 1.0)
	dot_mat.emission_energy_multiplier = 1.1
	dot_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.12
	sm.material = dot_mat
	for i in 12:
		var m := MeshInstance3D.new()
		m.mesh = sm
		m.visible = false
		_path_root.add_child(m)
		_path_dots.append(m)

	_dest_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.15
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(1.0, 0.85, 0.30, 0.9)
	rmat.emission_enabled = true
	rmat.emission = Color(1.0, 0.85, 0.30)
	rmat.emission_energy_multiplier = 1.3
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.material = rmat
	_dest_ring.mesh = tm
	_dest_ring.visible = false
	_path_root.add_child(_dest_ring)


func _refresh_path_visuals() -> void:
	if _player == null or not bool(_dest.get("valid", false)):
		return
	var start := _player.global_position + Vector3(0.0, 0.15, 0.0)
	var end: Vector3 = _dest["pos"] + Vector3(0.0, 0.15, 0.0)
	var nav_pts := PackedVector3Array()
	if _agent != null:
		nav_pts = _agent.get_current_navigation_path()
	if nav_pts.size() < 2:
		nav_pts = PackedVector3Array([start, end])

	# Sample path dots evenly along the actual navigation polyline
	var total_len := 0.0
	for j in range(1, nav_pts.size()):
		total_len += nav_pts[j - 1].distance_to(nav_pts[j])
	for i in _path_dots.size():
		if total_len < 0.1:
			_path_dots[i].visible = false
			continue
		var target_d := total_len * (float(i + 1) / float(_path_dots.size() + 1))
		var acc := 0.0
		var pt := end
		for j in range(1, nav_pts.size()):
			var seg := nav_pts[j - 1].distance_to(nav_pts[j])
			if acc + seg >= target_d and seg > 0.001:
				pt = nav_pts[j - 1].lerp(nav_pts[j], (target_d - acc) / seg)
				break
			acc += seg
		pt.y = 0.15
		_path_dots[i].position = pt
		_path_dots[i].visible = true
	if _dest_ring != null:
		_dest_ring.position = end
		_dest_ring.visible = true
	path_updated.emit(nav_pts, end)


func _hide_path_visuals() -> void:
	for d in _path_dots:
		d.visible = false
	if _dest_ring != null:
		_dest_ring.visible = false
