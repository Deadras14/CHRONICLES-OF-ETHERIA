extends Node3D
## Spoken healing visual. Health changes remain owned by the game.
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const RIBBON = preload("res://addons/seahill_vfx/effects/healing_word/healing_ribbon.gdshader")
const WISP = preload("res://addons/seahill_vfx/effects/healing_word/healing_wisp.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/healing_word/healing_word_flipbook.webp")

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
	name = "HealingWord"
	global_position = _target
	var start := _source - _target
	var camera := get_viewport().get_camera_3d()
	var toward_viewer := (camera.global_position - _target).normalized() if camera else Vector3(0.0, 0.0, 1.0)
	var finish := toward_viewer * 0.42 + Vector3(0.0, 0.12, 0.0)
	var bend := start.lerp(finish, 0.55) + Vector3.UP * 0.32
	var direction := (finish - start).normalized()
	var colors := [Color(1.0, 0.77, 0.35), Color(1.0, 0.94, 0.68), Color(0.55, 0.94, 0.62)]
	var ribbons: Array[ShaderMaterial] = []
	for i in 3:
		var ribbon := MeshInstance3D.new()
		ribbon.name = "VoiceRibbon_%d" % i
		ribbon.mesh = _curve_mesh(start, bend, finish, i)
		var material := ShaderMaterial.new()
		material.shader = RIBBON
		material.set_shader_parameter("tint", colors[i])
		material.set_shader_parameter("lane", float(i))
		material.set_shader_parameter("progress", 0.0)
		material.set_shader_parameter("opacity", 0.9 if i == 1 else 0.66)
		ribbon.material_override = material
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ribbon)
		ribbons.append(material)
	var voice := Node3D.new()
	voice.name = "SpokenLight"
	voice.position = start
	add_child(voice)
	var core := _glow(voice, Vector3.ZERO, Color(1.0, 0.87, 0.52), 0.32)
	var core_breathe := core.create_tween().set_loops(4)
	core_breathe.tween_property(core, "scale", Vector3.ONE * 1.18, 0.12)
	core_breathe.tween_property(core, "scale", Vector3.ONE * 0.74, 0.15)
	for i in 3:
		var echo := _glow(voice, -direction * (0.2 + float(i) * 0.16), colors[i], 0.11)
		var fade := echo.create_tween()
		fade.tween_method(func(value: float): echo.material_override.set_shader_parameter("opacity", value), 0.7, 0.0, 0.36).set_delay(float(i) * 0.07)
	var flight := create_tween()
	var next_wake := [0.0]
	var wake_index := [0]
	flight.tween_method(func(progress: float):
		voice.position = start.lerp(bend, progress).lerp(bend.lerp(finish, progress), progress)
		for material in ribbons:
			material.set_shader_parameter("progress", progress)
		if progress >= next_wake[0]:
			var wake_tint: Color = colors[wake_index[0] % colors.size()]
			_voice_wisp(voice.position, direction, wake_tint, wake_index[0])
			wake_index[0] += 1
			next_wake[0] += 0.14
	, 0.0, 1.0, clampf(start.length() * 0.12, 0.34, 0.58)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	flight.tween_callback(voice.queue_free)
	if _hit:
		flight.tween_callback(_mend.bind(colors, finish))
		flight.tween_interval(0.82)
	flight.tween_callback(func():
		for material in ribbons:
			var fade := create_tween()
			fade.tween_method(func(value: float): material.set_shader_parameter("opacity", value), material.get_shader_parameter("opacity"), 0.0, 0.36)
	)
	flight.tween_interval(0.75)
	flight.tween_callback(queue_free)

func _mend(colors: Array, at: Vector3) -> void:
	var bloom := Node3D.new()
	bloom.name = "HealingBloom"
	bloom.position = at
	add_child(bloom)
	var mend_light := OmniLight3D.new()
	mend_light.light_color = Color(0.56, 1.0, 0.68)
	mend_light.light_energy = 3.6
	mend_light.omni_range = 5.2
	mend_light.position = Vector3(0.0, 0.25, 0.0)
	add_child(mend_light)
	var light_tween := create_tween()
	light_tween.tween_property(mend_light, "light_energy", 0.0, 1.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 1.45 if layer_i == 0 else 1.55
		flip.delay = 0.0 if layer_i == 0 else 0.04
		flip.effect_size = randf_range(2.8, 3.05) if layer_i == 0 else randf_range(3.05, 3.3)
		flip.intensity = 0.85 if layer_i == 0 else 0.35
		flip.tint = Color(0.84, 1.0, 0.86, 0.96) if layer_i == 0 else Color(1.0, 0.92, 0.58, 0.68)
		flip.roll_angle = randf_range(-0.04, 0.04)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.004 if layer_i == 0 else 0.009
		flip.edge_softness = 0.14
		flip.camera_offset = 0.44 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.04, 0.04), 0.35, randf_range(-0.04, 0.04))
		add_child(flip)
	var heartlight := _wisp(bloom, Vector3.ZERO, Color(1.0, 0.72, 0.3), Vector2(1.18, 0.72), randf_range(0.0, 30.0))
	heartlight.name = "HeartWarmth"
	heartlight.scale = Vector3(0.08, 0.12, 1.0)
	var flare := heartlight.create_tween().set_parallel(true)
	flare.tween_property(heartlight, "scale", Vector3(1.35, 1.05, 1.0), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	flare.tween_method(func(value: float): heartlight.material_override.set_shader_parameter("opacity", value), 0.72, 0.0, 0.78).set_delay(0.18)
	var renewal := _wisp(bloom, Vector3(0.0, 0.06, -0.035), Color(0.48, 1.0, 0.66), Vector2(0.8, 0.95), randf_range(0.0, 30.0))
	renewal.scale = Vector3(0.16, 0.3, 1.0)
	var renewal_tween := renewal.create_tween().set_parallel(true)
	renewal_tween.tween_property(renewal, "scale", Vector3(1.1, 1.25, 1.0), 0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	renewal_tween.tween_method(func(value: float): renewal.material_override.set_shader_parameter("opacity", value), 0.56, 0.0, 0.7).set_delay(0.22)
	# Fine light filaments fold toward the chest like warmth drawing inward.
	for i in 7:
		var angle := TAU * float(i) / 7.0 + randf_range(-0.18, 0.18)
		var from := Vector3(cos(angle) * randf_range(0.35, 0.58), sin(angle) * randf_range(0.3, 0.55), randf_range(-0.12, 0.12))
		var curl := from * 0.5 + Vector3(-sin(angle), cos(angle), 0.0) * randf_range(0.12, 0.24)
		var filament := MeshInstance3D.new()
		filament.name = "MendingThread_%d" % i
		filament.mesh = _curve_mesh(from, curl, Vector3.ZERO, i % 3)
		var material := ShaderMaterial.new()
		material.shader = RIBBON
		material.set_shader_parameter("tint", colors[i % colors.size()])
		material.set_shader_parameter("lane", float(i))
		material.set_shader_parameter("progress", 1.0)
		material.set_shader_parameter("opacity", 0.8)
		filament.material_override = material
		bloom.add_child(filament)
		var mend := create_tween()
		mend.tween_method(func(value: float): material.set_shader_parameter("opacity", value), 0.8, 0.0, 0.48).set_delay(0.22 + randf_range(0.0, 0.18))
	# A soft breath of light and a rising drift of restorative motes remain.
	for i in 4:
		var haze := _wisp(bloom, Vector3(randf_range(-0.24, 0.24), randf_range(-0.08, 0.24), randf_range(-0.12, 0.12)), Color(0.66, 1.0, 0.64), Vector2(randf_range(0.62, 0.92), randf_range(0.38, 0.66)), randf_range(0.0, 30.0))
		haze.scale = Vector3(0.7, 0.8, 1.0)
		var exhale := haze.create_tween().set_parallel(true)
		exhale.tween_property(haze, "position:y", haze.position.y + randf_range(0.2, 0.45), 0.78)
		exhale.tween_method(func(value: float): haze.material_override.set_shader_parameter("opacity", value), 0.32, 0.0, 0.68)
	for i in 14:
		var angle := randf_range(0.0, TAU)
		var mote := _mote(bloom, Vector3(cos(angle) * randf_range(0.18, 0.52), randf_range(-0.22, 0.26), sin(angle) * randf_range(-0.16, 0.16)), colors[i % colors.size()], randf_range(0.025, 0.065))
		var drift := mote.create_tween().set_parallel(true)
		drift.tween_property(mote, "position", mote.position + Vector3(randf_range(-0.16, 0.16), randf_range(0.62, 1.12), randf_range(-0.14, 0.14)), randf_range(0.62, 1.0)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		drift.tween_property(mote, "scale", Vector3.ZERO, randf_range(0.48, 0.74)).set_delay(randf_range(0.12, 0.34))

func _curve_mesh(start: Vector3, bend: Vector3, finish: Vector3, lane: int) -> ArrayMesh:
	var segments := 32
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
		center += side * sin(t * TAU * 1.4 + float(lane) * 2.1) * 0.075
		var width := (0.072 + 0.025 * float(lane % 2)) * (0.18 + 0.82 * sin(PI * t))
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

func _mote(parent: Node3D, at: Vector3, color: Color, radius: float) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 6
	sphere.rings = 3
	var node := MeshInstance3D.new()
	node.mesh = sphere
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.8
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node

func _voice_wisp(at: Vector3, direction: Vector3, tint: Color, index: int) -> void:
	var camera := get_viewport().get_camera_3d()
	var viewer := (camera.global_position - _target).normalized() if camera else Vector3(0.0, 0.0, 1.0)
	var puff := _wisp(self, at + viewer * 0.16, tint, Vector2(randf_range(0.62, 0.88), randf_range(0.36, 0.56)), randf_range(0.0, 40.0))
	puff.name = "DiffusingVoice_%d" % index
	puff.rotation.z = atan2(direction.y, direction.x) + randf_range(-0.22, 0.22)
	puff.scale = Vector3(0.35, 0.5, 1.0)
	var drift := Vector3(randf_range(-0.14, 0.14), randf_range(0.08, 0.24), randf_range(-0.12, 0.12))
	var dissolve := puff.create_tween().set_parallel(true)
	dissolve.tween_property(puff, "scale", Vector3(randf_range(1.5, 1.9), randf_range(1.55, 2.1), 1.0), 0.62).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	dissolve.tween_property(puff, "position", at + drift, 0.62)
	dissolve.tween_method(func(value: float): puff.material_override.set_shader_parameter("opacity", value), 0.82, 0.0, 0.66)
	var cleanup := create_tween()
	cleanup.tween_interval(0.7)
	cleanup.tween_callback(puff.queue_free)

func _wisp(parent: Node3D, at: Vector3, tint: Color, size: Vector2, seed: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	node.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = WISP
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("seed", seed)
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node

func _glow(parent: Node3D, at: Vector3, tint: Color, radius: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	node.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = GLOW
	material.set_shader_parameter("tint", tint)
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node
