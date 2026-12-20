extends Node3D
## Three independently aimed fire rays. Attack rolls and damage stay game-owned.
const FLAME_SHADER = preload("res://addons/seahill_vfx/effects/scorching_ray/scorching_ribbon.gdshader")
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/scorching_ray/scorching_ray_flipbook.webp")

var _source: Vector3
var _targets: Array[Vector3] = []
var _hits: Array[bool] = []

static func spawn(parent: Node, source: Vector3, target: Vector3, hit := true) -> Node3D:
	return spawn_targets(parent, source, [target, target, target], [hit, hit, hit])

## Use this when the spell chooses separate creatures for its individual rays.
static func spawn_targets(parent: Node, source: Vector3, targets: Array[Vector3], hits: Array[bool] = []) -> Node3D:
	var effect := new()
	effect._source = source
	for i in mini(targets.size(), 3):
		effect._targets.append(targets[i])
		effect._hits.append(hits[i] if i < hits.size() else true)
	parent.add_child(effect)
	return effect

func _ready() -> void:
	name = "ScorchingRay"
	global_position = _source
	var camera := get_viewport().get_camera_3d()
	var default_view := (camera.global_position - _source).normalized() if camera else Vector3(0.0, 0.0, 1.0)
	var longest := 0.0
	for i in _targets.size():
		var aim := _targets[i]
		var direction := (aim - _source).normalized()
		# Presets pass actor-center points. Stop just before the center so the
		# fiery head kisses the near surface instead of travelling through it.
		var contact := aim - direction * 0.24
		var destination := contact - _source
		var view := (camera.global_position - aim).normalized() if camera else default_view
		var side := direction.cross(view).normalized()
		if side.length_squared() < 0.001:
			side = Vector3.RIGHT
		var offset := side * (float(i) - 1.0) * 0.035
		var bend := destination * 0.52 + side * (0.18 if i == 0 else (-0.24 if i == 2 else 0.0)) + Vector3.UP * (0.18 if i == 0 else (-0.12 if i == 2 else 0.04))
		var ray := Node3D.new()
		ray.name = "Ray_%d" % (i + 1)
		add_child(ray)
		var traces: Array[ShaderMaterial] = []
		for lane in 2:
			var trace := MeshInstance3D.new()
			trace.name = "FlameWake_%d" % lane
			trace.mesh = _ribbon_mesh(Vector3.ZERO + offset, bend + offset, destination + offset, 0.036 if lane == 0 else 0.018, i * 2 + lane)
			var material := ShaderMaterial.new()
			material.shader = FLAME_SHADER
			material.set_shader_parameter("tint", Color(1.0, 0.36, 0.055) if lane == 0 else Color(1.0, 0.82, 0.3))
			material.set_shader_parameter("seed", float(i * 3 + lane))
			material.set_shader_parameter("progress", 0.0)
			material.set_shader_parameter("opacity", 0.88 if lane == 0 else 0.68)
			trace.material_override = material
			trace.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(trace)
			traces.append(material)
		var core := MeshInstance3D.new()
		core.name = "WhiteHotPoint"
		var prism := PrismMesh.new()
		prism.size = Vector3(0.09, 0.09, 0.28)
		core.mesh = prism
		var core_mat := StandardMaterial3D.new()
		core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		core_mat.albedo_color = Color(1.0, 0.84, 0.4)
		core_mat.emission_enabled = true
		core_mat.emission = Color(1.0, 0.35, 0.04)
		core_mat.emission_energy_multiplier = 2.5
		core.material_override = core_mat
		ray.add_child(core)
		var halo := _glow(ray, Vector3.ZERO, Color(1.0, 0.36, 0.06), 0.27)
		halo.name = "FireCorona"
		var ray_light := OmniLight3D.new()
		ray_light.light_color = Color(1.0, 0.5, 0.12)
		ray_light.light_energy = 1.4
		ray_light.omni_range = 3.6
		ray.add_child(ray_light)
		var delay := float(i) * 0.11
		var flight_time := clampf(_source.distance_to(_targets[i]) * 0.095, 0.24, 0.52)
		var arrival := delay + flight_time
		longest = maxf(longest, arrival + 0.78)
		var travel := create_tween()
		travel.tween_interval(delay)
		travel.tween_method(func(progress: float):
			var current := Vector3.ZERO.lerp(bend, progress).lerp(bend.lerp(destination, progress), progress)
			var ahead_t := minf(progress + 0.018, 1.0)
			var ahead := Vector3.ZERO.lerp(bend, ahead_t).lerp(bend.lerp(destination, ahead_t), ahead_t)
			ray.position = current
			if ahead.distance_squared_to(current) > 0.0001:
				ray.basis = Basis.looking_at(ahead - current, Vector3.UP)
			for material in traces:
				material.set_shader_parameter("progress", progress)
		, 0.0, 1.0, flight_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		travel.tween_callback(func():
			if _hits[i]:
				_impact(ray, destination, direction, view, i)
			else:
				ray.queue_free()
		)
		for lane in traces.size():
			var material := traces[lane]
			var opacity := 0.88 if lane == 0 else 0.68
			var fade := create_tween()
			fade.tween_interval(arrival)
			fade.tween_method(func(value: float): material.set_shader_parameter("opacity", value), opacity, 0.0, 0.26)
	var cleanup := create_tween()
	cleanup.tween_interval(longest + 0.12)
	cleanup.tween_callback(queue_free)

func _impact(ray: Node3D, destination: Vector3, direction: Vector3, view: Vector3, index: int) -> void:
	var local_hit := destination + view * 0.04
	var burst := Node3D.new()
	burst.name = "FlameImpact_%d" % (index + 1)
	burst.position = local_hit
	add_child(burst)
	var flash := _glow(burst, Vector3.ZERO, Color(1.0, 0.79, 0.32), 0.68)
	flash.scale = Vector3(0.12, 0.12, 1.0)
	var flare := flash.create_tween().set_parallel(true)
	flare.tween_property(flash, "scale", Vector3(1.6, 1.25, 1.0), 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	flare.tween_method(func(value: float): flash.material_override.set_shader_parameter("opacity", value), 1.0, 0.0, 0.35)
	var hit_light := OmniLight3D.new()
	hit_light.light_color = Color(1.0, 0.52, 0.14)
	hit_light.light_energy = 2.6
	hit_light.omni_range = 4.8
	burst.add_child(hit_light)
	flare.tween_property(hit_light, "light_energy", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var flip := FlipbookVFX.new()
	flip.flipbook_texture = FLIPBOOK_TEX
	flip.cols = 8
	flip.rows = 8
	flip.duration = 0.65
	flip.effect_size = randf_range(1.75, 2.25)
	flip.intensity = 0.95
	flip.tint = Color(1.0, 0.85, 0.52, 0.92)
	flip.roll_angle = randf_range(0.0, TAU)
	flip.seed = randf_range(0.0, 50.0)
	flip.distortion = 0.015
	flip.edge_softness = 0.20
	flip.camera_offset = 0.42 + float(index) * 0.04
	flip.billboard = true
	flip.auto_free = false
	flip.position = Vector3(randf_range(-0.12, 0.12), randf_range(-0.08, 0.14), randf_range(-0.08, 0.08))
	burst.add_child(flip)
	var screen_right := Vector3.UP.cross(view).normalized()
	if screen_right.length_squared() < 0.001:
		screen_right = Vector3.RIGHT
	var screen_up := view.cross(screen_right).normalized()
	var back := -direction
	# Compact, irregular tongues of flame follow the ray's direction into the hit.
	for j in 6:
		var spread := float(j) / 5.0
		var fan_angle := lerpf(-0.9, 0.85, spread) + randf_range(-0.14,0.14)
		var outward := back * 0.45 + screen_right * cos(fan_angle) * 0.48 + screen_up * sin(fan_angle) * 0.4
		var tongue := MeshInstance3D.new()
		tongue.name = "FlameTongue_%d" % j
		tongue.mesh = _ribbon_mesh(Vector3.ZERO, outward * 0.58 + view * 0.05, outward + view * 0.08, randf_range(0.035,0.075), j + index * 4)
		var material := ShaderMaterial.new()
		material.shader = FLAME_SHADER
		material.set_shader_parameter("tint", Color(1.0,0.48,0.08) if j % 2 == 0 else Color(1.0,0.82,0.32))
		material.set_shader_parameter("seed", float(index * 8 + j))
		material.set_shader_parameter("progress", 0.0)
		material.set_shader_parameter("opacity", 0.0)
		tongue.material_override = material
		burst.add_child(tongue)
		var erupt := tongue.create_tween().set_parallel(true)
		erupt.tween_method(func(value: float): material.set_shader_parameter("progress", value), 0.0, 1.0, randf_range(0.16,0.25)).set_delay(randf_range(0.0,0.05)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		erupt.tween_method(func(value: float): material.set_shader_parameter("opacity", value), 0.0, 0.9, 0.1)
		var die := tongue.create_tween()
		die.tween_interval(0.18 + randf_range(0.0,0.08))
		die.tween_method(func(value: float): material.set_shader_parameter("opacity", value), 0.9, 0.0, 0.28)
	# Hand-sized cinders are scattered with varied speed and lift.
	for j in 8:
		var ember := MeshInstance3D.new()
		var shape := SphereMesh.new()
		shape.radius = randf_range(0.018,0.035)
		shape.height = shape.radius * 2.0
		shape.radial_segments = 6
		shape.rings = 3
		ember.mesh = shape
		var ember_mat := StandardMaterial3D.new()
		ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ember_mat.albedo_color = Color(1.0,0.72,0.25)
		ember_mat.emission_enabled = true
		ember_mat.emission = Color(1.0,0.32,0.03)
		ember_mat.emission_energy_multiplier = 1.6
		ember.material_override = ember_mat
		ember.position = Vector3(randf_range(-0.1,0.1),randf_range(-0.1,0.1),randf_range(-0.04,0.08))
		burst.add_child(ember)
		var drift := (back * randf_range(0.18,0.5) + screen_right * randf_range(-0.38,0.38) + screen_up * randf_range(-0.08,0.42))
		var fly := ember.create_tween().set_parallel(true)
		fly.tween_property(ember,"position",ember.position + drift,randf_range(0.28,0.52)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		fly.tween_property(ember,"scale",Vector3.ZERO,0.34).set_delay(0.08)
	var cleanup := burst.create_tween()
	cleanup.tween_interval(0.72)
	cleanup.tween_callback(burst.queue_free)
	ray.queue_free()

func _ribbon_mesh(start: Vector3, bend: Vector3, finish: Vector3, width: float, lane: int) -> ArrayMesh:
	var segments := 42
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var camera := get_viewport().get_camera_3d()
	var view := (camera.global_position - _source).normalized() if camera else Vector3(0.0,0.0,1.0)
	for i in segments + 1:
		var t := float(i) / segments
		var center := start.lerp(bend,t).lerp(bend.lerp(finish,t),t)
		var tangent := (bend - start).lerp(finish - bend,t).normalized()
		var side := tangent.cross(view).normalized()
		if side.length_squared() < 0.001:
			side = Vector3.UP
		center += side * (sin(t * TAU * 1.7 + float(lane) * 2.0) * 0.03 + sin(t * TAU * 3.2 + lane) * 0.012)
		var taper := (0.12 + 0.88 * pow(sin(PI * t),0.68)) * (1.0 + 0.14 * sin(t * TAU * 2.0 + lane))
		vertices.append(center - side * width * taper)
		vertices.append(center + side * width * taper)
		uvs.append(Vector2(t,0.0))
		uvs.append(Vector2(t,1.0))
		if i < segments:
			var a := i * 2
			indices.append_array(PackedInt32Array([a,a+1,a+2,a+1,a+3,a+2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func _glow(parent: Node3D, at: Vector3, tint: Color, radius: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius
	node.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = GLOW
	material.set_shader_parameter("tint", tint)
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node
