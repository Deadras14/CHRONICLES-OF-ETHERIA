extends Node3D
## Psychic verbal strike. Presentation only; caller owns spell rules and damage.
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const RIBBON = preload("res://addons/seahill_vfx/effects/vicious_mockery/whisper_ribbon.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/vicious_mockery/vicious_mockery_flipbook.webp")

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
	name = "ViciousMockery"
	global_position = _target
	var start := _source - _target
	var finish := Vector3(0.0, 0.48, 0.0)
	var travel := finish - start
	var travel_time := clampf(travel.length() * 0.095, 0.34, 0.72)
	var materials: Array[ShaderMaterial] = []
	# Three tightly grouped, uneven whisper cuts converge on the target's head.
	for strand in 3:
		var mat := ShaderMaterial.new()
		mat.shader = RIBBON
		mat.set_shader_parameter("strand", float(strand))
		mat.set_shader_parameter("tint", [Color(0.78, 0.48, 1.0), Color(0.43, 0.22, 0.92), Color(0.92, 0.78, 1.0)][strand])
		mat.set_shader_parameter("progress", 0.0)
		materials.append(mat)
		var ribbon := MeshInstance3D.new()
		ribbon.name = "WhisperCut_%d" % strand
		ribbon.mesh = _ribbon_mesh(start, finish, strand)
		ribbon.material_override = mat
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ribbon)
	var departure := _glow(self, start + travel * 0.12, Color(0.56, 0.27, 1.0), 0.36)
	departure.name = "WhisperAtCaster"
	departure.scale = Vector3.ONE * 0.25
	var cast := departure.create_tween().set_parallel(true)
	cast.tween_property(departure, "position", start + travel * 0.3, travel_time * 0.48)
	cast.tween_property(departure, "scale", Vector3.ZERO, travel_time * 0.48)
	var flight := create_tween()
	flight.tween_method(func(value: float):
		for mat in materials:
			mat.set_shader_parameter("progress", value), 0.0, 1.0, travel_time
	).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	flight.tween_callback(func(): _dissolve_wake(materials))
	flight.tween_callback(func(): if _hit: _impact(finish))
	flight.tween_interval(0.95 if _hit else 0.25)
	flight.tween_callback(queue_free)

func _dissolve_wake(materials: Array[ShaderMaterial]) -> void:
	for mat in materials:
		var fade := create_tween()
		fade.tween_method(func(value: float): mat.set_shader_parameter("opacity", value), 1.0, 0.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _ribbon_mesh(start: Vector3, finish: Vector3, strand: int) -> ArrayMesh:
	var segments := 24
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var camera := get_viewport().get_camera_3d()
	var view := (camera.global_position - _target).normalized() if camera else Vector3(0, 0, 1)
	for i in segments + 1:
		var t := float(i) / segments
		var center := start.lerp(finish, t)
		var envelope := sin(PI * t)
		var phase := float(strand) * 2.1
		center += Vector3(0, sin(t * TAU * 1.8 + phase) * 0.24 * envelope, cos(t * TAU * 1.15 + phase) * 0.13 * envelope)
		var tangent := (finish - start).normalized()
		var side := tangent.cross(view).normalized()
		if side.length_squared() < 0.001:
			side = Vector3.RIGHT
		var width := (0.064 + 0.024 * sin(t * PI)) * (1.0 - 0.52 * t)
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

func _impact(at: Vector3) -> void:
	var burst := Node3D.new()
	burst.name = "PsychicImpact"
	burst.position = at
	add_child(burst)
	var flash := _glow(burst, Vector3.ZERO, Color(0.76, 0.43, 1.0), 0.8)
	flash.scale = Vector3.ONE * 0.15
	var flash_tween := flash.create_tween().set_parallel(true)
	flash_tween.tween_property(flash, "scale", Vector3.ONE * 1.7, 0.14).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	flash_tween.tween_method(func(value: float): flash.material_override.set_shader_parameter("opacity", value), 1.0, 0.0, 0.34).set_delay(0.06)
	var psychic_light := OmniLight3D.new()
	psychic_light.light_color = Color(0.88, 0.35, 1.0)
	psychic_light.light_energy = 3.6
	psychic_light.omni_range = 5.2
	burst.add_child(psychic_light)
	flash_tween.tween_property(psychic_light, "light_energy", 0.0, 0.70).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 0.78 + float(layer_i) * 0.12
		flip.delay = float(layer_i) * 0.04
		flip.effect_size = randf_range(2.2, 2.5) if layer_i == 0 else randf_range(2.5, 2.8)
		flip.intensity = 1.15 if layer_i == 0 else 0.65
		flip.tint = Color(1.0, 0.72, 0.96, 0.96) if layer_i == 0 else Color(0.76, 0.35, 1.0, 0.72)
		flip.roll_angle = randf_range(0.0, TAU)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.010 if layer_i == 0 else 0.016
		flip.edge_softness = 0.18
		flip.camera_offset = 0.44 if layer_i == 0 else -0.10
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.08, 0.08), randf_range(-0.06, 0.10), randf_range(-0.08, 0.08))
		burst.add_child(flip)
	# A few sharp glass-like thought splinters kick out unevenly from the strike.
	for i in 9:
		var angle := TAU * float(i) / 9.0 + randf_range(-0.16, 0.16)
		var direction := Vector3(cos(angle), sin(angle), randf_range(-0.24, 0.24)).normalized()
		var shard := _shard(burst, direction, randf_range(0.2, 0.36), Color(0.75, 0.55, 1.0, 0.92))
		var destination := direction * randf_range(0.58, 0.96)
		var move := shard.create_tween().set_parallel(true)
		move.tween_property(shard, "position", destination, 0.46).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		move.tween_property(shard, "scale", Vector3.ZERO, 0.36).set_delay(0.12)
	# Concentric, incomplete ripples sell the hit as a mental shockwave.
	for ring_i in 2:
		var ring := TorusMesh.new()
		ring.inner_radius = 0.86
		ring.outer_radius = 1.0
		ring.rings = 5
		ring.ring_segments = 24
		var arc := MeshInstance3D.new()
		arc.name = "ThoughtRipple_%d" % ring_i
		arc.mesh = ring
		arc.material_override = _material(Color(0.64, 0.37, 1.0, 0.62))
		arc.rotation.x = randf_range(-0.35, 0.35)
		arc.rotation.y = randf_range(-0.35, 0.35)
		arc.scale = Vector3.ONE * 0.16
		burst.add_child(arc)
		var ripple := arc.create_tween().set_parallel(true)
		ripple.tween_property(arc, "scale", Vector3.ONE * (0.48 + ring_i * 0.22), 0.48).set_delay(ring_i * 0.055)
		ripple.tween_property(arc.material_override, "albedo_color:a", 0.0, 0.4).set_delay(ring_i * 0.055)
	# Dim psychic afterimage hangs briefly, then contracts and disappears.
	var echo := _glow(burst, Vector3.ZERO, Color(0.44, 0.2, 0.8), 0.52)
	echo.name = "PsychicAfterimage"
	echo.scale = Vector3.ONE * 1.2
	var fade := echo.create_tween().set_parallel(true)
	fade.tween_property(echo, "scale", Vector3.ONE * 0.2, 0.58).set_delay(0.12)
	fade.tween_method(func(value: float): echo.material_override.set_shader_parameter("opacity", value), 0.8, 0.0, 0.58).set_delay(0.12)

func _shard(parent: Node3D, direction: Vector3, length: float, color: Color) -> MeshInstance3D:
	var vertices := PackedVector3Array([Vector3.ZERO, direction * length, direction * length * 0.34 + Vector3.UP * length * 0.22])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _material(color)
	parent.add_child(node)
	return node

func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.8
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
