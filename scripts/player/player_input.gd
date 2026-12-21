class_name PlayerInput
extends Node

signal interact_requested()
signal attack_requested()
signal dash_requested()
signal manual_movement_detected()

var _auto_move_world_dir: Vector3 = Vector3.ZERO

@export var zoom_step: float = 0.75
@export var capture_mouse_on_enable: bool = false

var _enabled: bool = false
var _mouse_captured: bool = false
var _rmb_orbiting: bool = false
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
	state.sprint = Input.is_action_pressed("sprint")
	state.jump = Input.is_action_just_pressed("jump")
	if camera_rig != null:
		state.camera_yaw = camera_rig.get_yaw()
	if state.move.length() > 0.05:
		if _auto_move_world_dir != Vector3.ZERO:
			_auto_move_world_dir = Vector3.ZERO
			manual_movement_detected.emit()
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
		if _rmb_orbiting:
			_rmb_orbiting = false
			if not _mouse_captured and is_inside_tree() and DisplayServer.get_name() != "headless":
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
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
		if (_rmb_orbiting or is_mouse_captured()) and not modal_open and not typing_text:
			var motion := event as InputEventMouseMotion
			if _camera_rig != null:
				_camera_rig.orbit(motion.relative)
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_cancel"):
		_rmb_orbiting = false
		clear_mouse_capture()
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
