class_name SeahillMovementPath
extends Node3D
## World-space route cue combining an arc-length scrolling chevron ribbon with a
## looping flipbook waypoint beacon at the destination. Gameplay owns navigation.

const PATH_SHADER := preload("res://addons/seahill_vfx/effects/movement_path/movement_path.gdshader")
const WAYPOINT_TEX := preload("res://addons/seahill_vfx/effects/movement_path/movement_path_flipbook.webp")
const BEACON_INTENSITY := 1.65
const BEACON_LIGHT_ENERGY := 1.15

@export var colour := Color(0.08, 1.0, 0.58)
@export_range(0.12, 0.9, 0.01) var width := 0.68
@export_range(0.0, 1.5, 0.025) var glow := 1.18
@export_range(0.1, 4.0, 0.05) var flow_speed := 1.0

var _clock := 0.0
var _trail: MeshInstance3D
var _material: ShaderMaterial
var _beacon: FlipbookVFX
var _beacon_light: OmniLight3D
var _points := PackedVector3Array()
var _fade_tween: Tween
var _fading := false


static func create(mark_color := Color(0.08, 1.0, 0.58)) -> SeahillMovementPath:
	var effect := SeahillMovementPath.new()
	effect.colour = mark_color
	return effect


func _ready() -> void:
	_trail = MeshInstance3D.new()
	_trail.name = "FlowingFootpath"
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material = ShaderMaterial.new()
	_material.shader = PATH_SHADER
	_material.set_shader_parameter("jade", Color(colour, 1.0))
	_material.set_shader_parameter("amber", Color(1.0, 0.68, 0.18, 1.0))
	_material.set_shader_parameter("opacity", glow)
	_material.set_shader_parameter("flow_time", 0.0)
	_material.set_shader_parameter("direction_strength", 1.0)
	_material.set_shader_parameter("path_length", 4.0)
	_trail.material_override = _material
	add_child(_trail)
	_build_beacon()


## [param world_path] is the current world-space path from actor to destination.
func set_path(world_path: PackedVector3Array) -> void:
	if is_instance_valid(_fade_tween) and _fade_tween.is_running():
		_fade_tween.kill()
	if _fading:
		# Replace the fading beacon so an interrupted FlipbookVFX.fade_out() tween cannot zero out intensity.
		_fading = false
		if is_instance_valid(_beacon):
			_beacon.queue_free()
			_beacon = null
		_ensure_beacon()
	var starting_new_path := _points.size() < 2
	_points.clear()
	for point in world_path:
		if _points.is_empty() or _points[_points.size() - 1].distance_to(point) > 0.025:
			_points.append(to_local(point))
	visible = _points.size() >= 2
	if not visible:
		if is_instance_valid(_beacon):
			_beacon.visible = false
		if is_instance_valid(_beacon_light):
			_beacon_light.visible = false
		return
	_material.set_shader_parameter("opacity", glow)
	_trail.mesh = _make_ribbon()
	_ensure_beacon()
	var dest := _points[_points.size() - 1]
	if starting_new_path:
		_beacon._elapsed = 0.0
		_beacon._sync_material()
	_beacon.position = dest + Vector3.UP * 0.72
	_beacon.visible = true
	_beacon_light.position = dest + Vector3.UP * 0.45
	_beacon_light.light_energy = BEACON_LIGHT_ENERGY
	_beacon_light.visible = true


func fade_out(seconds := 0.42) -> void:
	if not visible or not is_instance_valid(_material):
		return
	if is_instance_valid(_fade_tween) and _fade_tween.is_running():
		_fade_tween.kill()
	_fading = true
	var duration := maxf(seconds, 0.05)
	if is_instance_valid(_beacon):
		_beacon.fade_out(duration)
	_fade_tween = create_tween()
	_fade_tween.set_parallel(true)
	_fade_tween.tween_method(func(value: float):
		if is_instance_valid(_material):
			_material.set_shader_parameter("opacity", value)
	, glow, 0.0, duration)
	if is_instance_valid(_beacon_light):
		_fade_tween.tween_property(_beacon_light, "light_energy", 0.0, duration)
	_fade_tween.chain().tween_callback(func():
		_fading = false
		visible = false
		_points.clear()
		if is_instance_valid(_trail):
			_trail.mesh = null
		if is_instance_valid(_beacon):
			_beacon.visible = false
		if is_instance_valid(_beacon_light):
			_beacon_light.visible = false
	)


func clear_path() -> void:
	if is_instance_valid(_fade_tween) and _fade_tween.is_running():
		_fade_tween.kill()
	_fading = false
	_points.clear()
	visible = false
	if is_instance_valid(_trail):
		_trail.mesh = null
	if is_instance_valid(_beacon):
		_beacon.visible = false
	if is_instance_valid(_beacon_light):
		_beacon_light.visible = false


func _build_beacon() -> void:
	_ensure_beacon()
	_beacon_light = OmniLight3D.new()
	_beacon_light.name = "WaypointBeaconLight"
	_beacon_light.light_color = Color(0.32, 0.96, 0.62)
	_beacon_light.light_energy = BEACON_LIGHT_ENERGY
	_beacon_light.omni_range = 3.2
	_beacon_light.shadow_enabled = false
	_beacon_light.visible = false
	add_child(_beacon_light)


func _ensure_beacon() -> void:
	if is_instance_valid(_beacon):
		return
	_beacon = FlipbookVFX.new()
	_beacon.name = "WaypointBeacon"
	_beacon.flipbook_texture = WAYPOINT_TEX
	_beacon.cols = 8
	_beacon.rows = 8
	_beacon.duration = 3.2
	_beacon.effect_size = 2.4
	_beacon.intensity = BEACON_INTENSITY
	_beacon.tint = Color.WHITE
	_beacon.loop = true
	_beacon.loop_ping_pong = true
	_beacon.auto_free = false
	_beacon.billboard = true
	_beacon.distortion = 0.0
	_beacon.edge_softness = 0.14
	_beacon.camera_offset = 0.25
	_beacon.visible = false
	add_child(_beacon)


func _make_ribbon() -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	if _points.size() < 2:
		return mesh
	var cumulative := PackedFloat32Array()
	cumulative.append(0.0)
	for i in range(1, _points.size()):
		cumulative.append(cumulative[i - 1] + _points[i - 1].distance_to(_points[i]))
	var total := maxf(cumulative[cumulative.size() - 1], 0.001)
	if is_instance_valid(_material):
		_material.set_shader_parameter("path_length", total)
	var left_edges := PackedVector3Array()
	var right_edges := PackedVector3Array()
	for i in _points.size():
		var previous_direction := _points[i] - _points[maxi(i - 1, 0)]
		var next_direction := _points[mini(i + 1, _points.size() - 1)] - _points[i]
		previous_direction.y = 0.0
		next_direction.y = 0.0
		if previous_direction.length_squared() > 0.0001:
			previous_direction = previous_direction.normalized()
		if next_direction.length_squared() > 0.0001:
			next_direction = next_direction.normalized()
		var previous_normal := Vector3(-previous_direction.z, 0.0, previous_direction.x)
		var next_normal := Vector3(-next_direction.z, 0.0, next_direction.x)
		if i == 0:
			previous_normal = next_normal
		elif i == _points.size() - 1:
			next_normal = previous_normal
		var miter := (previous_normal + next_normal).normalized()
		if miter.length_squared() < 0.001:
			miter = next_normal if next_normal.length_squared() > 0.001 else previous_normal
		var half_width := width * 0.5 / maxf(absf(miter.dot(next_normal)), 0.55)
		left_edges.append(_points[i] + miter * half_width + Vector3.UP * 0.055)
		right_edges.append(_points[i] - miter * half_width + Vector3.UP * 0.055)
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(_points.size() - 1):
		var u0 := cumulative[i]
		var u1 := cumulative[i + 1]
		_add_vertex(mesh, left_edges[i], Vector2(0.0, u0))
		_add_vertex(mesh, left_edges[i + 1], Vector2(0.0, u1))
		_add_vertex(mesh, right_edges[i], Vector2(1.0, u0))
		_add_vertex(mesh, right_edges[i], Vector2(1.0, u0))
		_add_vertex(mesh, left_edges[i + 1], Vector2(0.0, u1))
		_add_vertex(mesh, right_edges[i + 1], Vector2(1.0, u1))
	mesh.surface_end()
	return mesh


func _add_vertex(mesh: ImmediateMesh, position: Vector3, uv: Vector2) -> void:
	mesh.surface_set_normal(Vector3.UP)
	mesh.surface_set_uv(uv)
	mesh.surface_add_vertex(position)


func _process(delta: float) -> void:
	_clock += delta * flow_speed
	if is_instance_valid(_material):
		_material.set_shader_parameter("flow_time", _clock)
