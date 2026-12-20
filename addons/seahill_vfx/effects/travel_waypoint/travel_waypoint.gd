class_name SeahillTravelWaypoint
extends Node3D
## A floor-hugging directional guide for exits, portals and teleport points.
## It presents a route only; callers own destination and travel rules.

const TRAIL_SHADER := preload("res://addons/seahill_vfx/effects/travel_waypoint/travel_waypoint.gdshader")
const MOTE_COUNT := 28

@export var colour := Color(0.3, 0.96, 0.72)
@export_range(1.0, 12.0, 0.1) var length := 5.0
@export_range(0.7, 3.0, 0.05) var width := 1.65
@export_range(0.4, 4.0, 0.05) var travel_speed := 1.0
@export var show_destination_sigil := true

var _clock := 0.0
var _trail: MeshInstance3D
var _trail_material: ShaderMaterial
var _arrow: MeshInstance3D
var _arrow_material: StandardMaterial3D
var _motes: Array[MeshInstance3D] = []
var _mote_phase: Array[float] = []
var _mote_speed: Array[float] = []
var _mote_side: Array[float] = []
var _mote_drift: Array[float] = []


static func create(mark_color := Color(0.3, 0.96, 0.72)) -> SeahillTravelWaypoint:
	var effect := SeahillTravelWaypoint.new()
	effect.colour = mark_color
	return effect


func _ready() -> void:
	_clock = randf() * TAU
	_build_trail()
	_build_arrow()
	_build_motes()
	_process(0.0)


func _build_trail() -> void:
	_trail = MeshInstance3D.new()
	_trail.name = "FloorboundRunicRoute"
	_trail.mesh = _route_mesh()
	_trail.position.y = 0.042
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_material = ShaderMaterial.new()
	_trail_material.shader = TRAIL_SHADER
	_trail_material.set_shader_parameter("jade", Color(colour, 1.0))
	_trail_material.set_shader_parameter("amber", Color(1.0, 0.67, 0.28, 1.0))
	_trail_material.set_shader_parameter("opacity", 0.82)
	_trail_material.set_shader_parameter("destination_strength", 1.0 if show_destination_sigil else 0.0)
	_trail.material_override = _trail_material
	add_child(_trail)


func _route_mesh() -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	_route_vertex(mesh, Vector3(-width * 0.5, 0, length * 0.5), Vector2(0, 0))
	_route_vertex(mesh, Vector3(width * 0.5, 0, length * 0.5), Vector2(1, 0))
	_route_vertex(mesh, Vector3(width * 0.5, 0, -length * 0.5), Vector2(1, 1))
	_route_vertex(mesh, Vector3(-width * 0.5, 0, length * 0.5), Vector2(0, 0))
	_route_vertex(mesh, Vector3(width * 0.5, 0, -length * 0.5), Vector2(1, 1))
	_route_vertex(mesh, Vector3(-width * 0.5, 0, -length * 0.5), Vector2(0, 1))
	mesh.surface_end()
	return mesh


func _route_vertex(mesh: ImmediateMesh, vertex: Vector3, uv: Vector2) -> void:
	mesh.surface_set_normal(Vector3.UP)
	mesh.surface_set_uv(uv)
	mesh.surface_add_vertex(vertex)


func _build_arrow() -> void:
	_arrow = MeshInstance3D.new()
	_arrow.name = "GlidingDestinationArrow"
	_arrow.mesh = _arrowhead_mesh()
	_arrow.position.y = 0.075
	_arrow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arrow_material = _glow_material(Color(1.0, 0.76, 0.38), 3.0, 0.95)
	_arrow.material_override = _arrow_material
	add_child(_arrow)


func _arrowhead_mesh() -> ImmediateMesh:
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	# A tapered, broken rune-chevron. Its point faces local -Z (forward).
	for point in [
		Vector3(-0.22, 0, 0.13), Vector3(0, 0, -0.25), Vector3(-0.085, 0, 0.055),
		Vector3(-0.085, 0, 0.055), Vector3(0, 0, -0.25), Vector3(-0.01, 0, -0.02),
		Vector3(0, 0, -0.25), Vector3(0.22, 0, 0.13), Vector3(0.085, 0, 0.055),
		Vector3(0, 0, -0.25), Vector3(0.085, 0, 0.055), Vector3(-0.01, 0, -0.02),
		Vector3(-0.07, 0, 0.1), Vector3(0, 0, -0.18), Vector3(0.07, 0, 0.1),
	]:
		mesh.surface_set_normal(Vector3.UP)
		mesh.surface_add_vertex(point)
	mesh.surface_end()
	return mesh


func _build_motes() -> void:
	for i in MOTE_COUNT:
		var mote := MeshInstance3D.new()
		mote.name = "PathSpark%02d" % i
		var sphere := SphereMesh.new()
		sphere.radius = randf_range(0.012, 0.034)
		sphere.height = sphere.radius * 2.0
		sphere.radial_segments = 6
		sphere.rings = 3
		mote.mesh = sphere
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tint := Color(1.0, 0.72, 0.34) if i % 5 == 0 else colour.lightened(0.12)
		mote.material_override = _glow_material(tint, randf_range(1.0, 2.4), 0.9)
		add_child(mote)
		_motes.append(mote)
		_mote_phase.append(randf())
		_mote_speed.append(randf_range(0.07, 0.19))
		_mote_side.append(randf_range(-0.4, 0.4))
		_mote_drift.append(randf_range(0.12, 0.52))


func _path_x(progress: float, side: float) -> float:
	var bend := 0.105 * sin(progress * 5.6 + 0.4) + 0.035 * sin(progress * 17.0 + 1.2)
	return (bend + side) * width * 0.5


func _path_position(progress: float, side: float = 0.0, lift: float = 0.06) -> Vector3:
	return Vector3(_path_x(progress, side), lift, lerpf(length * 0.5, -length * 0.5, progress))


func _process(delta: float) -> void:
	_clock += delta * travel_speed
	if is_instance_valid(_trail_material):
		_trail_material.set_shader_parameter("opacity", 0.74 + 0.08 * sin(_clock * 1.35))
	if is_instance_valid(_arrow):
		var progress := fposmod(_clock * 0.31, 1.0)
		var route_t := lerpf(0.13, 0.91, progress)
		_arrow.position = _path_position(route_t, 0.0, 0.072)
		var fade := sin(progress * PI)
		_arrow_material.albedo_color.a = 0.18 + fade * 0.77
		_arrow.scale = Vector3.ONE * (0.83 + 0.2 * sin(progress * PI))
		_arrow.rotation.y = sin(_clock * 0.7) * 0.035
	for i in _motes.size():
		var progress := fposmod(_mote_phase[i] + _clock * _mote_speed[i] / maxf(length, 0.1), 1.0)
		var drift := sin(_clock * _mote_drift[i] + _mote_phase[i] * TAU) * 0.035
		var mote := _motes[i]
		mote.position = _path_position(progress, _mote_side[i] + drift, 0.052 + 0.012 * sin(_clock + i))
		var alpha := sin(progress * PI) * (0.58 + 0.42 * sin(_clock * 1.8 + i * 2.17))
		var material := mote.material_override as StandardMaterial3D
		material.albedo_color.a = clampf(alpha, 0.025, 0.85)
		mote.scale = Vector3.ONE * (0.72 + maxf(alpha, 0.0) * 0.65)


func _glow_material(tint: Color, energy: float, alpha: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.albedo_color = Color(tint, alpha)
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = energy
	return material
