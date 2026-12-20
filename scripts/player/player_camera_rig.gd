class_name PlayerCameraRig
extends Node3D

@export var pivot_height: float = 1.38
@export var min_distance: float = 3.2
@export var max_distance: float = 9.5
@export var default_distance: float = 5.6
@export var min_pitch_degrees: float = -10.0
@export var max_pitch_degrees: float = 65.0
@export var default_pitch_degrees: float = 16.0
@export var default_yaw: float = 0.0
@export var mouse_sensitivity: float = 0.0025
@export var horizontal_sensitivity: float = 0.25
@export var vertical_sensitivity: float = 0.20
@export var smooth_rotation: bool = true
@export var rotation_smoothing: float = 18.0
@export var invert_y: bool = false
var _sens_multiplier: float = 1.0
@export var zoom_smoothing: float = 12.0
@export var collision_margin: float = 0.25
@export var collision_mask: int = 1

var _target: Node3D
var _camera: Camera3D
var _yaw: float = 0.0
var _pitch: float = 0.0
var _target_yaw: float = 0.0
var _target_pitch: float = 0.0
var _target_distance: float = 5.5
var _current_distance: float = 5.5
var _active: bool = false
var _shake_strength: float = 0.0
var _shake_duration: float = 0.0
var _shake_elapsed: float = 0.0
@export var shake_enabled: bool = true


func _ready() -> void:
	_target = get_parent() as Node3D
	_camera = get_node_or_null("Camera3D") as Camera3D
	_yaw = default_yaw
	_pitch = deg_to_rad(default_pitch_degrees)
	_target_yaw = _yaw
	_target_pitch = _pitch
	_target_distance = clampf(default_distance, min_distance, max_distance)
	_current_distance = _target_distance
	set_process(false)
	if _camera != null:
		_camera.current = false


func set_camera_active(active: bool) -> void:
	_active = active
	if _camera != null:
		_camera.current = active
	set_process(active)
	if active:
		_update_camera(0.0)


func is_camera_active() -> bool:
	return _active


func get_camera() -> Camera3D:
	return _camera


func get_yaw() -> float:
	return _yaw


func get_pitch() -> float:
	return _pitch


func get_distance() -> float:
	return _current_distance


func get_target_distance() -> float:
	return _target_distance


func get_pivot_position() -> Vector3:
	if _target == null:
		return global_position + Vector3(0.0, pivot_height, 0.0)
	return _target.global_position + Vector3(0.0, pivot_height, 0.0)


func set_sensitivity_multiplier(mult: float) -> void:
	_sens_multiplier = clampf(mult, 0.3, 2.5)


func orbit(pixel_delta: Vector2) -> void:
	var hx := mouse_sensitivity * _sens_multiplier * (horizontal_sensitivity / 0.25)
	var vy := mouse_sensitivity * _sens_multiplier * (vertical_sensitivity / 0.25)
	var y_sign := -1.0 if invert_y else 1.0
	_target_yaw = wrapf(_target_yaw - pixel_delta.x * hx, -PI, PI)
	_target_pitch = clampf(_target_pitch + pixel_delta.y * vy * y_sign, deg_to_rad(min_pitch_degrees), deg_to_rad(max_pitch_degrees))
	if not smooth_rotation or not _active:
		_yaw = _target_yaw
		_pitch = _target_pitch


func apply_look_delta(pixel_delta: Vector2) -> void:
	orbit(pixel_delta)


func set_orbit(yaw_radians: float, pitch_radians: float) -> void:
	_target_yaw = wrapf(yaw_radians, -PI, PI)
	_target_pitch = clampf(pitch_radians, deg_to_rad(min_pitch_degrees), deg_to_rad(max_pitch_degrees))
	_yaw = _target_yaw
	_pitch = _target_pitch
	if _active:
		_update_camera(0.0)


func zoom_by(steps: float) -> void:
	_target_distance = clampf(_target_distance + steps, min_distance, max_distance)
	if not _active or zoom_smoothing <= 0.0:
		_current_distance = _target_distance
		if _active:
			_update_camera(0.0)


func set_distance(distance: float, immediate: bool = true) -> void:
	_target_distance = clampf(distance, min_distance, max_distance)
	if immediate:
		_current_distance = _target_distance
		if _active:
			_update_camera(0.0)


func add_shake(strength: float, duration: float = 0.16) -> void:
	if not shake_enabled:
		return
	_shake_strength = maxf(_shake_strength, clampf(strength, 0.0, 0.25))
	_shake_duration = maxf(duration, 0.05)
	_shake_elapsed = 0.0


func _process(delta: float) -> void:
	if not _active or _target == null:
		return
	if smooth_rotation:
		var rot_t := clampf(rotation_smoothing * delta, 0.0, 1.0)
		_yaw = lerp_angle(_yaw, _target_yaw, rot_t)
		_pitch = lerpf(_pitch, _target_pitch, rot_t)
	else:
		_yaw = _target_yaw
		_pitch = _target_pitch
	_current_distance = lerpf(_current_distance, _target_distance, clampf(zoom_smoothing * delta, 0.0, 1.0))
	if _shake_strength > 0.001:
		_shake_elapsed += delta
		if _shake_elapsed >= _shake_duration:
			_shake_strength = 0.0
	_update_camera(delta)


func _update_camera(_delta: float) -> void:
	if _camera == null or _target == null:
		return
	var pivot := get_pivot_position()
	var offset := _compute_offset(_current_distance)
	var camera_position := pivot + offset
	if is_inside_tree():
		var space_state := get_world_3d().direct_space_state
		if space_state != null:
			var query := PhysicsRayQueryParameters3D.create(pivot, camera_position)
			query.collision_mask = collision_mask
			query.collide_with_areas = false
			if _target is CollisionObject3D:
				query.exclude = [(_target as CollisionObject3D).get_rid()]
			var hit: Dictionary = space_state.intersect_ray(query)
			if not hit.is_empty():
				var hit_position: Vector3 = hit.get("position", camera_position)
				var hit_distance := pivot.distance_to(hit_position)
				var allowed_distance := maxf(hit_distance - collision_margin, 0.5)
				camera_position = pivot + offset.normalized() * allowed_distance
	_camera.global_position = camera_position
	if _shake_strength > 0.001 and _shake_duration > 0.0:
		var decay := 1.0 - clampf(_shake_elapsed / _shake_duration, 0.0, 1.0)
		var amp := _shake_strength * decay
		_camera.global_position += Vector3(
			sin(_shake_elapsed * 65.0) * amp,
			cos(_shake_elapsed * 52.0) * amp * 0.7,
			0.0
		)
	if camera_position.distance_squared_to(pivot) > 0.0001:
		_camera.look_at(pivot, Vector3.UP)


func _compute_offset(distance: float) -> Vector3:
	var elevation := Vector3(0.0, sin(_pitch), cos(_pitch)) * distance
	return Basis(Vector3.UP, _yaw) * elevation
