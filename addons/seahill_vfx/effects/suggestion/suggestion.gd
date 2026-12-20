extends Node3D
## A soft persuasive whisper that blooms into drifting thought-petals.
## The caller owns the Wisdom save, charm, and suggested activity.
const WHISPER_SHADER = preload("res://addons/seahill_vfx/effects/suggestion/suggestion_whisper.gdshader")
const SOFT_GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/suggestion/suggestion_flipbook.webp")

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
	name = "Suggestion"
	global_position = Vector3.ZERO
	var camera := get_viewport().get_camera_3d()
	var view := (camera.global_position - _target).normalized() if camera else Vector3(0, 0, 1)
	var temple := _target + Vector3.UP * 0.62
	var bend := _source.lerp(temple, 0.52) + Vector3.UP * 0.14 + view * 0.08
	var duration := clampf(_source.distance_to(temple) * 0.09, 0.34, 0.62)
	_spawn_whisper_strands(temple, bend, view, duration)
	_spawn_travel_motes(temple, bend, view, duration)
	var impact := create_tween()
	impact.tween_interval(duration)
	if _hit:
		impact.tween_callback(_whisper_touch.bind(temple, view))
	else:
		impact.tween_callback(_dissipate.bind(temple, view))
	var cleanup := create_tween()
	cleanup.tween_interval(maxf(2.45, duration + 1.95) if _hit else 0.9)
	cleanup.tween_callback(queue_free)

func _spawn_whisper_strands(temple: Vector3, bend: Vector3, view: Vector3, duration: float) -> void:
	var side := (_target - _source).normalized().cross(view).normalized()
	if side.length_squared() < 0.001:
		side = Vector3.RIGHT
	var colors := [Color(1.0, 0.55, 0.55), Color(0.93, 0.57, 0.86), Color(1.0, 0.82, 0.56)]
	var widths := [0.11, 0.065, 0.045]
	for i in 3:
		var offset := float(i - 1) * 0.065
		var start := _source + side * offset * 0.28
		var end := temple + side * offset * 0.24
		var strand_bend := bend + side * offset + view * (0.035 if i == 1 else -0.025)
		var strand := MeshInstance3D.new()
		strand.name = "WhisperFilament_%d" % i
		strand.mesh = _ribbon_mesh(start, strand_bend, end, view, widths[i], float(i) * 0.7)
		var material := ShaderMaterial.new()
		material.shader = WHISPER_SHADER
		material.set_shader_parameter("tint", colors[i])
		material.set_shader_parameter("progress", 0.0)
		material.set_shader_parameter("opacity", 0.0)
		material.set_shader_parameter("phase", float(i) * 2.1)
		strand.material_override = material
		strand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(strand)
		var motion := create_tween().set_parallel(true)
		motion.tween_method(func(v: float): material.set_shader_parameter("progress", v), 0.0, 1.0, duration).set_delay(float(i) * 0.045).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		motion.tween_method(func(v: float): material.set_shader_parameter("opacity", v), 0.0, 1.0 if i == 0 else 0.82, 0.18).set_delay(float(i) * 0.045)
		var fade := strand.create_tween()
		fade.tween_interval(duration + 0.08)
		fade.tween_method(func(v: float): material.set_shader_parameter("opacity", v), 1.0 if i == 0 else 0.82, 0.0, 0.42)

func _whisper_touch(temple: Vector3, view: Vector3) -> void:
	var bloom := _make_glow(temple + view * 0.055, view, Color(1.0, 0.5, 0.67, 1.0), Vector2(0.74, 0.74), 0.7, 0.12)
	bloom.name = "ListeningBloom"
	var bloom_mat: ShaderMaterial = bloom.material_override
	var bloom_tween := bloom.create_tween().set_parallel(true)
	bloom_tween.tween_property(bloom, "scale", Vector3.ONE * 1.8, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	bloom_tween.tween_method(func(v: float): bloom_mat.set_shader_parameter("opacity", v), 0.7, 0.0, 0.9).set_delay(0.08)
	var inner := _make_glow(temple + view * 0.08, view, Color(1.0, 0.83, 0.58, 1.0), Vector2(0.27, 0.27), 0.85, 0.08)
	inner.name = "ThoughtSpark"
	var inner_tween := inner.create_tween().set_parallel(true)
	inner_tween.tween_property(inner, "scale", Vector3.ONE * 1.55, 0.44).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	inner_tween.tween_method(func(v: float): inner.material_override.set_shader_parameter("opacity", v), 0.85, 0.0, 0.7).set_delay(0.14)
	var charm_light := OmniLight3D.new()
	charm_light.light_color = Color(1.0, 0.68, 0.82)
	charm_light.light_energy = 3.2
	charm_light.omni_range = 5.0
	charm_light.position = _target + Vector3.UP * 0.45
	add_child(charm_light)
	var light_tween := create_tween()
	light_tween.tween_property(charm_light, "light_energy", 0.0, 1.7).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 1.75 if layer_i == 0 else 1.85
		flip.delay = 0.0 if layer_i == 0 else 0.04
		flip.effect_size = randf_range(2.8, 3.1) if layer_i == 0 else randf_range(3.05, 3.35)
		flip.intensity = 0.98 if layer_i == 0 else 0.45
		flip.tint = Color(1.0, 0.88, 0.94, 0.96) if layer_i == 0 else Color(0.92, 0.72, 1.0, 0.70)
		flip.roll_angle = randf_range(-0.04, 0.04)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.004 if layer_i == 0 else 0.009
		flip.edge_softness = 0.14
		flip.camera_offset = 0.44 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		flip.position = _target + Vector3(randf_range(-0.04, 0.04), 0.42, randf_range(-0.04, 0.04))
		add_child(flip)
	_spawn_petals(temple, view)

func _dissipate(temple: Vector3, view: Vector3) -> void:
	for i in 5:
		var mote := _mote(temple + view * 0.04 + Vector3(randf_range(-0.12, 0.12), randf_range(-0.1, 0.1), randf_range(-0.08, 0.08)), Color(1.0, 0.67, 0.75))
		var drift := mote.create_tween().set_parallel(true)
		drift.tween_property(mote, "position", mote.position + Vector3(randf_range(-0.3, 0.3), randf_range(-0.12, 0.28), randf_range(-0.24, 0.24)), 0.44)
		drift.tween_property(mote, "scale", Vector3.ZERO, 0.44)

func _spawn_petals(temple: Vector3, view: Vector3) -> void:
	var palette := [Color(1.0, 0.63, 0.72, 0.82), Color(0.88, 0.59, 0.87, 0.76), Color(1.0, 0.82, 0.61, 0.78)]
	var leaf_mesh := _petal_mesh()
	for i in 14:
		var petal := MeshInstance3D.new()
		petal.name = "WhisperPetal_%02d" % i
		petal.mesh = leaf_mesh
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.albedo_color = palette[i % palette.size()]
		mat.emission_enabled = true
		mat.emission = Color(mat.albedo_color.r, mat.albedo_color.g, mat.albedo_color.b)
		mat.emission_energy_multiplier = 1.25
		petal.material_override = mat
		add_child(petal)
		var spread := Vector3(randf_range(-0.15, 0.15), randf_range(-0.1, 0.1), randf_range(-0.12, 0.12))
		var start := temple + view * 0.07 + spread
		var end := start + Vector3(randf_range(-0.5, 0.5), randf_range(-0.2, 0.56), randf_range(-0.38, 0.38))
		var control := start.lerp(end, 0.52) + Vector3(randf_range(-0.12, 0.12), randf_range(0.08, 0.34), randf_range(-0.2, 0.2))
		petal.global_position = start
		petal.scale = Vector3.ONE * randf_range(0.7, 1.2)
		petal.rotation = Vector3(randf_range(-0.6, 0.6), randf_range(-0.7, 0.7), randf_range(-PI, PI))
		var delay := randf_range(0.0, 0.28)
		var tw := petal.create_tween().set_parallel(true)
		tw.tween_method(func(t: float): petal.global_position = _curve(start, control, end, t), 0.0, 1.0, randf_range(0.68, 1.18)).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.tween_property(petal, "rotation", petal.rotation + Vector3(randf_range(-1.6, 1.6), randf_range(-1.6, 1.6), randf_range(-3.4, 3.4)), 0.95).set_delay(delay)
		tw.tween_property(petal, "scale", Vector3.ZERO, 0.72).set_delay(delay + 0.35)
		tw.tween_property(mat, "albedo_color:a", 0.0, 0.62).set_delay(delay + 0.42)

func _spawn_travel_motes(temple: Vector3, bend: Vector3, view: Vector3, duration: float) -> void:
	var finish := temple
	for i in 6:
		var from := randf_range(0.04, 0.62)
		var to := minf(from + randf_range(0.16, 0.35), 0.98)
		var mote := _mote(_curve(_source, bend, finish, from), Color(1.0, 0.77, 0.7))
		mote.scale = Vector3.ONE * randf_range(0.38, 0.75)
		var control := _curve(_source, bend, finish, (from + to) * 0.5) + view * randf_range(-0.04, 0.08) + Vector3.UP * randf_range(-0.08, 0.1)
		var tw := mote.create_tween().set_parallel(true)
		tw.tween_method(func(t: float): mote.global_position = _curve(_curve(_source, bend, finish, from), control, _curve(_source, bend, finish, to), t), 0.0, 1.0, duration * randf_range(0.58, 0.92)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_property(mote, "scale", Vector3.ZERO, duration * 0.78).set_delay(duration * 0.18)

func _ribbon_mesh(start: Vector3, bend: Vector3, finish: Vector3, view: Vector3, base_width: float, phase: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var steps := 42
	for i in steps + 1:
		var t := float(i) / float(steps)
		var center := _curve(start, bend, finish, t)
		var tangent := (bend - start).lerp(finish - bend, t).normalized()
		var side := tangent.cross(view).normalized()
		if side.length_squared() < 0.001:
			side = Vector3.RIGHT
		center += side * sin(t * TAU * 1.25 + phase) * 0.045
		center += view * sin(t * PI) * 0.018
		var width := base_width * (0.12 + 0.88 * sin(PI * t)) * (0.78 + 0.22 * sin(t * TAU * 2.1 + phase))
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

func _petal_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array([
		Vector3(0, -0.095, 0), Vector3(-0.048, -0.012, 0.012), Vector3(0, 0.03, 0.028),
		Vector3(0.048, -0.012, 0.012), Vector3(0, 0.115, 0)
	])
	var indices := PackedInt32Array([0, 1, 2, 0, 2, 3, 1, 4, 2, 2, 4, 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func _mote(at: Vector3, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.045
	sphere.height = 0.09
	sphere.radial_segments = 8
	sphere.rings = 5
	node.mesh = sphere
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(tint.r, tint.g, tint.b, 0.8)
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = 2.0
	node.material_override = material
	add_child(node)
	node.global_position = at
	return node

func _make_glow(at: Vector3, view: Vector3, tint: Color, size: Vector2, opacity: float, core: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	node.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = SOFT_GLOW
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("opacity", opacity)
	material.set_shader_parameter("core", core)
	node.material_override = material
	add_child(node)
	var right := Vector3.UP.cross(view).normalized()
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	var up := view.cross(right).normalized()
	node.global_position = at
	node.global_basis = Basis(right, up, view).orthonormalized()
	return node

func _curve(start: Vector3, bend: Vector3, finish: Vector3, t: float) -> Vector3:
	return start.lerp(bend, t).lerp(bend.lerp(finish, t), t)
