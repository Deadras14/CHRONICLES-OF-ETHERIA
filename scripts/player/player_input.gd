class_name PlayerInput
extends Node

signal interact_requested()
signal attack_requested()
signal dash_requested()
signal manual_movement_detected()

var _auto_move_world_dir: Vector3 = Vector3.ZERO
var _auto_move_target: Vector3 = Vector3.ZERO
var _has_auto_move_target: bool = false

@export var zoom_step: float = 0.75
@export var capture_mouse_on_enable: bool = false

var _enabled: bool = false
var _mouse_captured: bool = false
const LMB_DRAG_THRESHOLD_PX := 7.0

var _rmb_orbiting: bool = false
var _lmb_down: bool = false
var _lmb_press_pos: Vector2 = Vector2.ZERO
var _lmb_dragging: bool = false
var _camera_rig: PlayerCameraRig


func _ready() -> void:
	_camera_rig = get_parent().get_node_or_null("CameraRig") as PlayerCameraRig


func set_input_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not enabled:
		_rmb_orbiting = false
		clear_mouse_capture()
	elif capture_mouse_on_enable:
		capture_mouse()


func is_input_enabled() -> bool:
	return _enabled


func capture_mouse() -> void:
	_mouse_captured = true
	if not is_inside_tree():
		return
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func clear_mouse_capture() -> void:
	_mouse_captured = false
	if not is_inside_tree():
		return
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func is_mouse_captured() -> bool:
	if not _mouse_captured:
		return false
	if not is_inside_tree() or DisplayServer.get_name() == "headless":
		return true
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func set_auto_move_world_dir(dir: Vector3) -> void:
	_auto_move_world_dir = dir
	_has_auto_move_target = false


func move_to_world_position(world_position: Vector3) -> void:
	_auto_move_target = world_position
	_has_auto_move_target = true
	_auto_move_world_dir = Vector3.ZERO


func stop_auto_move() -> void:
	_auto_move_target = Vector3.ZERO
	_has_auto_move_target = false
	_auto_move_world_dir = Vector3.ZERO


func _is_blocking_modal_open() -> bool:
	if not is_inside_tree() or get_tree() == null:
		return false
	for node in get_tree().get_nodes_in_group("blocking_ui_modals"):
		if node is Control and (node as Control).visible:
			return true
	return false


func sample_input(state: PlayerInputState, camera_rig: PlayerCameraRig) -> PlayerInputState:
	if state == null:
		state = PlayerInputState.new()
	state.move = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	if state.move == Vector2.ZERO and get_tree() != null:
		var mhud := get_tree().get_first_node_in_group("mobile_touch_hud") as MobileTouchHud
		if mhud != null and mhud.visible:
			state.move = mhud.get_touch_move_vector()
	state.sprint = not Input.is_action_pressed("sprint")
	state.jump = Input.is_action_just_pressed("jump")
	if camera_rig != null:
		state.camera_yaw = camera_rig.get_yaw()
	if state.move.length() > 0.05:
		if _auto_move_world_dir != Vector3.ZERO or _has_auto_move_target:
			_auto_move_world_dir = Vector3.ZERO
			_has_auto_move_target = false
			manual_movement_detected.emit()
		if get_parent() != null and get_parent().has_method("clear_combat_target"):
			get_parent().call("clear_combat_target")
	elif _has_auto_move_target:
		var p3d := get_parent() as Node3D
		var delta_to_target: Vector3 = _auto_move_target - (p3d.global_position if p3d != null else Vector3.ZERO)
		delta_to_target.y = 0.0
		if delta_to_target.length() <= 0.55:
			stop_auto_move()
		else:
			_auto_move_world_dir = delta_to_target.normalized()
	elif _auto_move_world_dir.length() > 0.05:
		var local_dir := _auto_move_world_dir.rotated(Vector3.UP, -state.camera_yaw)
		state.move = Vector2(local_dir.x, local_dir.z).limit_length(1.0)
	state.sequence += 1
	return state


func _unhandled_input(event: InputEvent) -> void:
	if not _enabled:
		return
	var focus_owner := get_viewport().gui_get_focus_owner()
	var typing_text := focus_owner is LineEdit or focus_owner is TextEdit
	var modal_open := _is_blocking_modal_open()

	if modal_open or typing_text:
		_lmb_down = false
		_lmb_dragging = false
		if _rmb_orbiting:
			_rmb_orbiting = false
			if not _mouse_captured and is_inside_tree() and DisplayServer.get_name() != "headless":
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if not modal_open and not typing_text and not (focus_owner is Button):
					_lmb_down = true
					_lmb_press_pos = mb.position
					_lmb_dragging = false
					get_viewport().set_input_as_handled()
					return
			else:
				var was_dragging := _lmb_dragging
				var was_down := _lmb_down
				_lmb_down = false
				_lmb_dragging = false
				if was_down and not was_dragging and not modal_open and not typing_text and not (focus_owner is Button):
					var click_res := _classify_world_left_click(mb.position)
					if click_res == "interact":
						interact_requested.emit()
						get_viewport().set_input_as_handled()
						return
					elif click_res == "locked" or click_res == "move":
						get_viewport().set_input_as_handled()
						return
					elif click_res == "attack":
						attack_requested.emit()
						get_viewport().set_input_as_handled()
						return
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			if mb.pressed and not modal_open and not typing_text:
				_rmb_orbiting = true
				if is_inside_tree() and DisplayServer.get_name() != "headless":
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
				get_viewport().set_input_as_handled()
				return
			elif not mb.pressed and _rmb_orbiting:
				_rmb_orbiting = false
				if not _mouse_captured and is_inside_tree() and DisplayServer.get_name() != "headless":
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				get_viewport().set_input_as_handled()
				return

	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _lmb_down and not _lmb_dragging and motion.position.distance_to(_lmb_press_pos) > LMB_DRAG_THRESHOLD_PX:
			_lmb_dragging = true
		if (_lmb_dragging or _rmb_orbiting or is_mouse_captured()) and not modal_open and not typing_text:
			if _camera_rig != null:
				_camera_rig.orbit(motion.relative)
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_cancel"):
		_rmb_orbiting = false
		clear_mouse_capture()
		if get_parent() != null and get_parent().has_method("clear_combat_target"):
			get_parent().call("clear_combat_target")
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		if not modal_open and not typing_text:
			interact_requested.emit()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("dash") or (event.is_action_pressed("jump") and Input.is_action_pressed("sprint")):
		if not modal_open and not typing_text:
			dash_requested.emit()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("attack"):
		if typing_text or focus_owner is Button or modal_open:
			return
		attack_requested.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("camera_zoom_in"):
		if not modal_open and _camera_rig != null:
			_camera_rig.zoom_by(-zoom_step)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("camera_zoom_out"):
		if not modal_open and _camera_rig != null:
			_camera_rig.zoom_by(zoom_step)
			get_viewport().set_input_as_handled()


func _classify_world_left_click(screen_pos: Vector2) -> String:
	var vp := get_viewport()
	if vp == null:
		return "attack"
	var cam := vp.get_camera_3d()
	var owner_3d := get_parent() as Node3D
	if cam == null or owner_3d == null or not owner_3d.is_inside_tree():
		return "attack"
	var world_3d := owner_3d.get_world_3d()
	if world_3d == null:
		return "attack"
	var space_state := world_3d.direct_space_state
	if space_state == null:
		return "attack"

	var ray_from := cam.project_ray_origin(screen_pos)
	var ray_to := ray_from + cam.project_ray_normal(screen_pos) * 90.0

	# 1. Check Interactable (NPC / Portal / Save Point / Station) on collision_mask = 4
	var area_q := PhysicsRayQueryParameters3D.create(ray_from, ray_to, 4)
	area_q.collide_with_areas = true
	area_q.collide_with_bodies = false
	var area_hit := space_state.intersect_ray(area_q)
	if not area_hit.is_empty():
		var col: Variant = area_hit.get("collider", null)
		if col is Interactable:
			if owner_3d.global_position.distance_to((col as Node3D).global_position) <= 4.5 and (col as Interactable).can_interact(owner_3d):
				return "interact"
			move_to_world_position((col as Node3D).global_position)
			return "move"

	# 2. Check Monster bodies (MonsterEntity / DungeonMonster / WorldBoss)
	var body_q := PhysicsRayQueryParameters3D.create(ray_from, ray_to)
	body_q.collide_with_areas = false
	body_q.collide_with_bodies = true
	body_q.exclude = [owner_3d.get_rid()] if owner_3d is CollisionObject3D else []
	var body_hit := space_state.intersect_ray(body_q)
	if not body_hit.is_empty():
		var bcol: Variant = body_hit.get("collider", null)
		var combat_target := _resolve_combat_target(bcol as Node if bcol is Node else null)
		if combat_target != null:
			var huds := get_tree().get_nodes_in_group("world_hud")
			for h in huds:
				if h.has_method("show_monster_target"):
					h.call("show_monster_target", combat_target)
			if owner_3d.has_method("lock_combat_target"):
				owner_3d.call("lock_combat_target", combat_target)
			return "locked"
		var hit_pos: Vector3 = body_hit.get("position", Vector3.ZERO)
		if hit_pos != Vector3.ZERO:
			var near_mob := _find_monster_near_point(hit_pos, 1.5)
			if near_mob != null:
				var huds2 := get_tree().get_nodes_in_group("world_hud")
				for h in huds2:
					if h.has_method("show_monster_target"):
						h.call("show_monster_target", near_mob)
				if owner_3d.has_method("lock_combat_target"):
					owner_3d.call("lock_combat_target", near_mob)
				return "locked"
			if owner_3d.has_method("clear_combat_target"):
				owner_3d.call("clear_combat_target")
			move_to_world_position(hit_pos)
			return "move"
	var ground: Variant = Plane(Vector3.UP, 0.0).intersects_ray(ray_from, cam.project_ray_normal(screen_pos))
	if ground is Vector3:
		var near_mob2 := _find_monster_near_point(ground as Vector3, 1.5)
		if near_mob2 != null:
			var huds3 := get_tree().get_nodes_in_group("world_hud")
			for h in huds3:
				if h.has_method("show_monster_target"):
					h.call("show_monster_target", near_mob2)
			if owner_3d.has_method("lock_combat_target"):
				owner_3d.call("lock_combat_target", near_mob2)
			return "locked"
		if owner_3d.has_method("clear_combat_target"):
			owner_3d.call("clear_combat_target")
		move_to_world_position(ground)
		return "move"

	return "attack"


func _find_monster_near_point(pt: Vector3, radius: float) -> Node3D:
	if not is_inside_tree():
		return null
	var best: Node3D = null
	var best_d := radius
	for g in ["practice_targets", "dungeon_monsters"]:
		for n in get_tree().get_nodes_in_group(g):
			var nd := n as Node3D
			if nd == null or not nd.has_method("is_alive") or not nd.has_method("take_damage") or not nd.is_alive():
				continue
			var d := Vector2(nd.global_position.x - pt.x, nd.global_position.z - pt.z).length()
			if d <= best_d:
				best_d = d
				best = nd
	return best


func _resolve_combat_target(node: Node) -> Node3D:
	var current := node
	while current != null:
		if current is Node3D and current.has_method("is_alive") and current.has_method("take_damage"):
			return current as Node3D
		current = current.get_parent()
	return null
