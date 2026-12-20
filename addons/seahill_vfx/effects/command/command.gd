extends Node3D
## Command's spoken compulsion as a focused word pulse and overhead sigil.
## This is presentation only; the caller resolves the spell and save.
const THREAD_SHADER = preload("res://addons/seahill_vfx/effects/command/command_thread.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/command/command_flipbook.webp")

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
	name = "Command"
	global_position = Vector3.ZERO
	var camera := get_viewport().get_camera_3d()
	var view := (camera.global_position - _target).normalized() if camera else Vector3(0, 0, 1)
	var direction := (_target - _source).normalized()
	var bend := _source.lerp(_target, 0.52) + Vector3.UP * 0.12
	var tether := MeshInstance3D.new()
	tether.name = "SpokenCompulsion"
	tether.mesh = _ribbon_mesh(_source, bend, _target, view)
	var thread_mat := ShaderMaterial.new()
	thread_mat.shader = THREAD_SHADER
	thread_mat.set_shader_parameter("progress", 0.0)
	thread_mat.set_shader_parameter("opacity", 0.0)
	tether.material_override = thread_mat
	tether.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tether)
	var flight := clampf(_source.distance_to(_target) * 0.085, 0.3, 0.58)
	var reveal := create_tween().set_parallel(true)
	reveal.tween_method(func(v: float): thread_mat.set_shader_parameter("progress", v), 0.0, 1.0, flight).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	reveal.tween_method(func(v: float): thread_mat.set_shader_parameter("opacity", v), 0.0, 1.0, 0.14)
	_spawn_word_pulses(_source, bend, _target, view, flight)
	var impact := create_tween()
	impact.tween_interval(flight)
	if _hit:
		impact.tween_callback(_compel.bind(view, direction))
	else:
		impact.tween_callback(_miss.bind(view))
	var fade := create_tween()
	fade.tween_interval(flight + 0.06)
	fade.tween_method(func(v: float): thread_mat.set_shader_parameter("opacity", v), 1.0, 0.0, 0.26)
	var cleanup := create_tween()
	cleanup.tween_interval(maxf(2.45, flight + 2.05) if _hit else 0.8)
	cleanup.tween_callback(queue_free)

func _compel(_view: Vector3, _direction: Vector3) -> void:
	var seal_light := OmniLight3D.new()
	seal_light.light_color = Color(1.0, 0.84, 0.38)
	seal_light.light_energy = 4.0
	seal_light.omni_range = 5.8
	seal_light.position = _target + Vector3.UP * 0.65
	add_child(seal_light)
	var light_tween := create_tween()
	light_tween.tween_property(seal_light, "light_energy", 0.0, 1.8).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 1.85 if layer_i == 0 else 1.95
		flip.delay = 0.0 if layer_i == 0 else 0.04
		flip.effect_size = randf_range(3.2, 3.45) if layer_i == 0 else randf_range(3.45, 3.7)
		flip.intensity = 0.98 if layer_i == 0 else 0.42
		flip.tint = Color(1.0, 0.92, 0.72, 0.96) if layer_i == 0 else Color(1.0, 0.78, 0.36, 0.68)
		flip.roll_angle = randf_range(-0.03, 0.03)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.002 if layer_i == 0 else 0.006
		flip.edge_softness = 0.12
		flip.camera_offset = 0.44 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		flip.position = _target + Vector3(randf_range(-0.04, 0.04), 0.65, randf_range(-0.04, 0.04))
		add_child(flip)

func _miss(view: Vector3) -> void:
	for i in 5:
		var mote := _mote(self, _target + Vector3.UP * 1.4 + view * 0.05, Color(1.0, 0.69, 0.2))
		var tw := mote.create_tween().set_parallel(true)
		tw.tween_property(mote, "position", mote.position + Vector3(randf_range(-0.4, 0.4), randf_range(-0.2, 0.4), randf_range(-0.35, 0.35)), 0.36)
		tw.tween_property(mote, "scale", Vector3.ZERO, 0.36)

func _spawn_word_pulses(start: Vector3, bend: Vector3, finish: Vector3, view: Vector3, duration: float) -> void:
	for i in 3:
		var delay := float(i) * duration * 0.22
		var pulse := _mote(self, start, Color(1.0, 0.74, 0.28))
		pulse.name = "WordPulse_%d" % i
		pulse.scale = Vector3.ONE * (0.075 - float(i) * 0.012)
		var phase := float(i) * 0.16
		var p0 := _curve(start, bend, finish, phase)
		pulse.global_position = p0
		var tw := pulse.create_tween().set_parallel(true)
		tw.tween_method(func(t: float): pulse.global_position = _curve(start, bend, finish, lerpf(phase, 1.0, t)), 0.0, 1.0, duration * 0.74).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(pulse, "scale", Vector3.ONE * 0.01, duration * 0.74).set_delay(delay + duration * 0.5)
		var tail := _mote(self, _curve(start, bend, finish, phase), Color(1.0, 0.84, 0.48))
		tail.scale = Vector3(0.018, 0.07, 0.018)
		tail.look_at(finish, Vector3.UP)
		tail.create_tween().tween_property(tail, "scale", Vector3.ZERO, duration * 0.7).set_delay(delay)

func _ribbon_mesh(start: Vector3, bend: Vector3, finish: Vector3, view: Vector3) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var steps := 48
	for i in steps + 1:
		var t := float(i) / float(steps)
		var center := _curve(start, bend, finish, t)
		var tangent := (bend - start).lerp(finish - bend, t).normalized()
		var side := tangent.cross(view).normalized()
		if side.length_squared() < 0.001:
			side = Vector3.RIGHT
		center += side * sin(t * TAU * 1.55) * 0.055
		var width := (0.045 + 0.115 * sin(PI * t)) * (0.85 + 0.15 * sin(t * TAU * 4.0))
		vertices.append(center - side * width)
		vertices.append(center + side * width)
		uvs.append(Vector2(t, 0.0))
		uvs.append(Vector2(t, 1.0))
		if i < steps:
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

func _curve(start: Vector3, bend: Vector3, finish: Vector3, t: float) -> Vector3:
	return start.lerp(bend, t).lerp(bend.lerp(finish, t), t)

func _mote(parent: Node3D, at: Vector3, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.055
	sphere.height = 0.11
	sphere.radial_segments = 8
	sphere.rings = 5
	node.mesh = sphere
	var material := _material(tint, 3.5)
	node.material_override = material
	parent.add_child(node)
	node.position = at
	return node

func _material(tint: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = tint
	material.emission_enabled = true
	material.emission = Color(tint.r, tint.g, tint.b)
	material.emission_energy_multiplier = energy
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	return material
