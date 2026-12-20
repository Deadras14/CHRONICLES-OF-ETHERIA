class_name PlayerInputState
extends RefCounted

var move: Vector2 = Vector2.ZERO
var sprint: bool = false
var jump: bool = false
var camera_yaw: float = 0.0
var sequence: int = 0


func reset() -> void:
	move = Vector2.ZERO
	sprint = false
	jump = false
	camera_yaw = 0.0
	sequence = 0


func copy_from(other: PlayerInputState) -> void:
	move = other.move
	sprint = other.sprint
	jump = other.jump
	camera_yaw = other.camera_yaw
	sequence = other.sequence


func duplicate_state() -> PlayerInputState:
	var copy := PlayerInputState.new()
	copy.copy_from(self)
	return copy
