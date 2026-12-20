class_name PlayerInputValidator
extends RefCounted

const MAX_MOVE_COMPONENT: float = 1.0
const MAX_MOVE_LENGTH: float = 1.0001
const MAX_CAMERA_YAW_MAGNITUDE: float = 1000.0
const MAX_SEQUENCE: int = 2147483647


static func validate(payload: Variant, last_sequence: int = 0) -> Dictionary:
	if not (payload is Dictionary):
		return _failure("payload_not_dictionary")
	var data := payload as Dictionary
	for required_key: String in ["seq", "move_x", "move_y", "sprint", "jump", "camera_yaw"]:
		if not data.has(required_key):
			return _failure("missing_field_%s" % required_key)
	if typeof(data["seq"]) != TYPE_INT:
		return _failure("invalid_seq_type")
	var sequence: int = data["seq"]
	if sequence <= 0 or sequence > MAX_SEQUENCE:
		return _failure("seq_out_of_range")
	if sequence <= last_sequence:
		return _failure("stale_sequence")
	if not _is_number(data["move_x"]) or not _is_number(data["move_y"]):
		return _failure("invalid_move_type")
	var move_x := float(data["move_x"])
	var move_y := float(data["move_y"])
	if not is_finite(move_x) or not is_finite(move_y):
		return _failure("non_finite_move")
	if absf(move_x) > MAX_MOVE_COMPONENT or absf(move_y) > MAX_MOVE_COMPONENT:
		return _failure("move_component_out_of_range")
	var move := Vector2(move_x, move_y)
	if move.length() > MAX_MOVE_LENGTH:
		return _failure("move_vector_too_large")
	if move.length() > 1.0:
		move = move.normalized()
	if typeof(data["sprint"]) != TYPE_BOOL:
		return _failure("invalid_sprint_type")
	if typeof(data["jump"]) != TYPE_BOOL:
		return _failure("invalid_jump_type")
	if not _is_number(data["camera_yaw"]):
		return _failure("invalid_camera_yaw_type")
	var camera_yaw := float(data["camera_yaw"])
	if not is_finite(camera_yaw):
		return _failure("non_finite_camera_yaw")
	if absf(camera_yaw) > MAX_CAMERA_YAW_MAGNITUDE:
		return _failure("camera_yaw_out_of_range")
	var state := PlayerInputState.new()
	state.move = move
	state.sprint = bool(data["sprint"])
	state.jump = bool(data["jump"])
	state.camera_yaw = wrapf(camera_yaw, -PI, PI)
	state.sequence = sequence
	return {
		"valid": true,
		"error": "",
		"state": state,
		"sequence": sequence,
	}


static func to_payload(state: PlayerInputState) -> Dictionary:
	if state == null:
		return {}
	return {
		"seq": state.sequence,
		"move_x": state.move.x,
		"move_y": state.move.y,
		"sprint": state.sprint,
		"jump": state.jump,
		"camera_yaw": state.camera_yaw,
	}


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT


static func _failure(error_code: String) -> Dictionary:
	return {
		"valid": false,
		"error": error_code,
		"state": null,
		"sequence": 0,
	}
