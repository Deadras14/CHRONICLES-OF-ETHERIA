extends Node3D
## Toxic ray presentation. The game owns attack resolution and poisoned duration.
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const RAY = preload("res://addons/seahill_vfx/effects/ray_of_sickness/sickly_ray.gdshader")
const CLOUD = preload("res://addons/seahill_vfx/effects/ray_of_sickness/poison_cloud.gdshader")

var _source: Vector3
var _target: Vector3
var _hit := true

static func spawn(parent: Node, source: Vector3, target: Vector3, hit := true) -> Node3D:
	var effect := new()
	effect._source = source
	effect._target = target
	effect._hit = hit
	parent.add_child(effect)
	return effect

func _ready() -> void:
	name = "RayOfSickness"
	global_position = _target
	var start := _source - _target
	var finish := Vector3.ZERO
	var direction := (finish - start).normalized()
	var bend := start.lerp(finish, 0.56) + Vector3.UP * 0.12
	var ray_mat := ShaderMaterial.new()
	ray_mat.shader = RAY
	ray_mat.set_shader_parameter("progress", 0.0)
	ray_mat.set_shader_parameter("opacity", 1.0)
	var ray := MeshInstance3D.new()
	ray.name = "SicklyRayTrail"
	ray.mesh = _ray_mesh(start, bend, finish)
	ray.material_override = ray_mat
	ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ray)
	var head := Node3D.new()
	head.name = "ToxicRayHead"
	head.position = start
	add_child(head)
	var core := _glow(head, Vector3.ZERO, Color(0.77, 1.0, 0.15), 0.16)
	var core_pulse := core.create_tween().set_loops(3)
	core_pulse.tween_property(core, "scale", Vector3.ONE * 1.2, 0.09)
	core_pulse.tween_property(core, "scale", Vector3.ONE * 0.7, 0.1)
	# A few liquid flecks trail behind the ray head and dissolve as it travels.
	for i in 4:
		var drop := _droplet(head, -direction * (0.14 + float(i) * 0.11), Color(0.48, 0.82, 0.08), randf_range(0.025, 0.055))
		var drift := drop.create_tween().set_parallel(true)
		drift.tween_property(drop, "position", drop.position + Vector3(randf_range(-0.07, 0.07), randf_range(-0.12, 0.12), randf_range(-0.07, 0.07)), 0.42)
		drift.tween_property(drop, "scale", Vector3.ZERO, 0.3).set_delay(0.08 + float(i) * 0.04)
	var beam_tween := create_tween()
	beam_tween.tween_method(func(progress: float):
		ray_mat.set_shader_parameter("progress", progress)
		head.position = start.lerp(bend, progress).lerp(bend.lerp(finish, progress), progress)
	, 0.0, 1.0, clampf(start.length() * 0.08, 0.24, 0.48)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	beam_tween.tween_callback(head.queue_free)
	beam_tween.tween_callback(func():
		if _hit:
			_impact()
		else:
			var fade := create_tween()
			fade.tween_method(func(value: float): ray_mat.set_shader_parameter("opacity", value), 1.0, 0.0, 0.18)
	)
	if _hit:
		beam_tween.tween_interval(0.92)
		beam_tween.tween_callback(_fade_ray.bind(ray_mat))
		beam_tween.tween_interval(0.32)
	else:
		beam_tween.tween_interval(0.24)
	beam_tween.tween_callback(queue_free)

func _fade_ray(material: ShaderMaterial) -> void:
	var fade := create_tween()
	fade.tween_method(func(value: float): material.set_shader_parameter("opacity", value), 1.0, 0.0, 0.22)

func _ray_mesh(start: Vector3, bend: Vector3, finish: Vector3) -> ArrayMesh:
	var segments := 42
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var camera := get_viewport().get_camera_3d()
	var view := (camera.global_position - _target).normalized() if camera else Vector3(0, 0, 1)
	for i in segments + 1:
		var t := float(i) / segments
		var center := start.lerp(bend, t).lerp(bend.lerp(finish, t), t)
		var tangent := (bend - start).lerp(finish - bend, t).normalized()
		var side := tangent.cross(view).normalized()
		if side.length_squared() < 0.001:
			side = Vector3.UP
		center += side * sin(t * PI * 3.0) * 0.025
		var width := (0.11 * (1.0 - t) + 0.018) * (0.72 + 0.28 * sin(t * PI * 9.0))
		vertices.append(center - side * width)
		vertices.append(center + side * width)
		uvs.append(Vector2(t, 0.0))
		uvs.append(Vector2(t, 1.0))
		if i < segments:
			var a := i * 2
			indices.append_array(PackedInt32Array([a, a + 1, a + 2, a + 1, a + 3, a + 2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _impact() -> void:
	var impact := Node3D.new()
	impact.name = "ToxicImpact"
	add_child(impact)
	var flash := _glow(impact, Vector3.ZERO, Color(0.86, 1.0, 0.14), 0.55)
	flash.scale = Vector3.ONE * 0.25
	var bloom := flash.create_tween().set_parallel(true)
	bloom.tween_property(flash, "scale", Vector3.ONE * 1.55, 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	bloom.tween_method(func(value: float): flash.material_override.set_shader_parameter("opacity", value), 1.0, 0.0, 0.28).set_delay(0.04)
	# Uneven viscous branches and splashed droplets radiate from the impact.
	for i in 9:
		var angle := TAU * float(i) / 9.0 + randf_range(-0.22, 0.22)
		var dir := Vector3(cos(angle), sin(angle), randf_range(0.25, 0.6)).normalized()
		var length := randf_range(0.42, 0.92)
		var tendril := _tendril(impact, dir, length, Color(0.57, 0.9, 0.08, 0.88))
		var travel := tendril.create_tween().set_parallel(true)
		travel.tween_property(tendril, "position", dir * 0.12, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		travel.tween_property(tendril, "scale", Vector3(0.95, 0.95, 1.0), 0.36).set_delay(0.08)
		travel.tween_property(tendril.material_override, "albedo_color:a", 0.0, 0.3).set_delay(0.16)
		var drop := _droplet(impact, dir * randf_range(0.05, 0.18), Color(0.75, 1.0, 0.12), randf_range(0.045, 0.095))
		var fling := drop.create_tween().set_parallel(true)
		fling.tween_property(drop, "position", dir * randf_range(0.42, 0.86) + Vector3.UP * randf_range(-0.08, 0.32), 0.5).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		fling.tween_property(drop, "scale", Vector3.ZERO, 0.34).set_delay(0.16)
	_cloud(impact)

func _cloud(parent: Node3D) -> void:
	var cloud := Node3D.new()
	cloud.name = "LingeringPoisonCloud"
	parent.add_child(cloud)
	# Layered irregular billows create a soft volumetric read without a hard
	# spherical silhouette. Each lobe expands and fades on its own timing.
	for i in 6:
		var puff := MeshInstance3D.new()
		puff.name = "VaporPuff_%d" % i
		var mesh := QuadMesh.new()
		mesh.size = Vector2(randf_range(1.1, 1.55), randf_range(0.95, 1.35))
		puff.mesh = mesh
		var material := ShaderMaterial.new()
		material.shader = CLOUD
		material.set_shader_parameter("opacity", 0.0)
		material.set_shader_parameter("seed", randf_range(0.0, 30.0))
		material.set_shader_parameter("tint", Color(0.4, 0.68, 0.055) if i % 2 == 0 else Color(0.22, 0.43, 0.035))
		puff.material_override = material
		puff.position = Vector3(randf_range(-0.36, 0.36), randf_range(-0.24, 0.42), randf_range(-0.24, 0.24))
		puff.rotation.z = randf_range(-0.7, 0.7)
		puff.scale = Vector3(0.38, 0.42, 1.0)
		cloud.add_child(puff)
		var delay := randf_range(0.0, 0.13)
		var billow := create_tween().set_parallel(true)
		billow.tween_property(puff, "scale", Vector3(randf_range(0.88, 1.25), randf_range(0.82, 1.18), 1.0), 0.5).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		billow.tween_method(func(value: float): material.set_shader_parameter("opacity", value), 0.0, randf_range(0.52, 0.78), 0.24).set_delay(delay)
		billow.tween_property(puff, "position", puff.position + Vector3(randf_range(-0.16, 0.16), randf_range(0.12, 0.34), 0.0), 0.72).set_delay(delay)
		var fade := create_tween()
		fade.tween_interval(0.66 + delay)
		fade.tween_method(func(value: float): material.set_shader_parameter("opacity", value), 0.68, 0.0, 0.56)
	for i in 7:
		var angle := TAU * float(i) / 7.0 + randf_range(-0.3, 0.3)
		var bubble := _glow(cloud, Vector3(cos(angle) * 0.24, randf_range(-0.22, 0.32), sin(angle) * 0.12), Color(0.55, 0.85, 0.08), randf_range(0.1, 0.18))
		bubble.name = "PoisonBubble_%d" % i
		bubble.scale = Vector3.ONE * 0.4
		var rise := bubble.create_tween().set_parallel(true)
		rise.tween_property(bubble, "position", bubble.position + Vector3(randf_range(-0.22, 0.22), randf_range(0.45, 0.8), randf_range(-0.2, 0.2)), 0.8)
		rise.tween_property(bubble, "scale", Vector3.ZERO, 0.62).set_delay(randf_range(0.12, 0.32))

func _tendril(parent: Node3D, direction: Vector3, length: float, color: Color) -> MeshInstance3D:
	# A curved, tapered liquid ribbon reads as a splash filament rather than a
	# perfectly straight star ray.
	var side := Vector3(-direction.y, direction.x, 0.0).normalized()
	var bend := direction * length * 0.52 + side * randf_range(-0.16, 0.16)
	var tip := direction * length + side * randf_range(-0.1, 0.1)
	var vertices := PackedVector3Array([
		Vector3.ZERO - side * 0.105, Vector3.ZERO + side * 0.105,
		bend - side * 0.072, bend + side * 0.072,
		tip - side * 0.018, tip + side * 0.018,
	])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 1, 3, 2, 2, 3, 4, 3, 5, 4])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _material(color)
	node.scale = Vector3.ONE * 0.42
	parent.add_child(node)
	return node

func _droplet(parent: Node3D, at: Vector3, tint: Color, radius: float) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.4
	mesh.radial_segments = 8
	mesh.rings = 5
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _material(Color(tint.r, tint.g, tint.b, 0.9))
	node.position = at
	parent.add_child(node)
	return node

func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

func _glow(parent: Node3D, at: Vector3, tint: Color, radius: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	node.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = GLOW
	mat.set_shader_parameter("tint", tint)
	node.material_override = mat
	node.position = at
	parent.add_child(node)
	return node
