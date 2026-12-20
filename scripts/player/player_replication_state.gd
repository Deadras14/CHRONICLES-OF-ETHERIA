class_name PlayerReplicationState
extends RefCounted

var network_id: int = 0
var position: Vector3 = Vector3.ZERO
var velocity: Vector3 = Vector3.ZERO
var visual_yaw: float = 0.0
var on_floor: bool = true
var sprinting: bool = false
var tick: int = 0


func to_dictionary() -> Dictionary:
	return {
		"network_id": network_id,
		"position": position,
		"velocity": velocity,
		"visual_yaw": visual_yaw,
		"on_floor": on_floor,
		"sprinting": sprinting,
		"tick": tick,
	}


static func from_dictionary(data: Dictionary) -> PlayerReplicationState:
	var state := PlayerReplicationState.new()
	state.network_id = int(data.get("network_id", 0))
	var pos_value: Variant = data.get("position", Vector3.ZERO)
	if pos_value is Vector3:
		state.position = pos_value
	var vel_value: Variant = data.get("velocity", Vector3.ZERO)
	if vel_value is Vector3:
		state.velocity = vel_value
	state.visual_yaw = float(data.get("visual_yaw", 0.0))
	state.on_floor = bool(data.get("on_floor", true))
	state.sprinting = bool(data.get("sprinting", false))
	state.tick = int(data.get("tick", 0))
	return state
