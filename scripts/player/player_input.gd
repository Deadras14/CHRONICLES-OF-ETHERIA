class_name PlayerInput
extends Node

signal interact_requested()
signal attack_requested()
signal manual_movement_detected()

var _auto_move_world_dir: Vector3 = Vector3.ZERO

@export var zoom_step: float = 0.75
@export var capture_mouse_on_enable: bool = true

var _enabled: bool = false
var _mouse_captured: bool = false
var _camera_rig: PlayerCameraRig


func _ready() -> void:
	_camera_rig = get_parent().get_node_or_null("CameraRig") as PlayerCameraRig


func set_input_enabled(enabled: bool) -> void:
	_enabled = enabled
	if not enabled:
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
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if is_mouse_captured() and _camera_rig != null:
			_camera_rig.orbit(motion.relative)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel"):
		clear_mouse_capture()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("interact"):
		interact_requested.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("attack"):
		var focus_owner := get_viewport().gui_get_focus_owner()
		if focus_owner is LineEdit or focus_owner is TextEdit or focus_owner is Button:
			return
		if _is_blocking_modal_open():
			return
		if event is InputEventMouseButton and not is_mouse_captured():
			capture_mouse()
			get_viewport().set_input_as_handled()
			return
		attack_requested.emit()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("camera_zoom_in"):
		if _camera_rig != null:
			_camera_rig.zoom_by(-zoom_step)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("camera_zoom_out"):
		if _camera_rig != null:
			_camera_rig.zoom_by(zoom_step)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var button := event as InputEventMouseButton
		if button.pressed and button.button_index == MOUSE_BUTTON_LEFT and not is_mouse_captured():
			capture_mouse()
			get_viewport().set_input_as_handled()
