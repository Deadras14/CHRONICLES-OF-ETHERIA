extends Node3D
## Brief visual restraint cue. The game owns paralysis rules and duration.
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const RIBBON = preload("res://addons/seahill_vfx/effects/hold_person/force_ribbon.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/hold_person/hold_person_flipbook.webp")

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
	name = "HoldPerson"
	global_position = _target
	if not _hit:
		var fizzle := _glow(self, (_source - _target) * 0.45, Color(0.48, 0.38, 0.9), 0.24)
		var fizzle_tween := fizzle.create_tween()
		fizzle_tween.tween_property(fizzle, "scale", Vector3.ZERO, 0.32)
		var miss_cleanup := create_tween()
		miss_cleanup.tween_interval(0.45)
		miss_cleanup.tween_callback(queue_free)
		return

	_traveling_whisper()

func _traveling_whisper() -> void:
	var start := _source - _target
	var finish := Vector3(0.0, 0.35, 0.0)
	var direction := (finish - start).normalized()
	var bend := start.lerp(finish, 0.58) + Vector3.UP * 0.3
	var trail_materials: Array[ShaderMaterial] = []
	# A shader-revealed path stays connected to the caster, then dissolves
	# behind the moving core as the force reaches its target.
	for lane in 2:
		var ribbon := MeshInstance3D.new()
		ribbon.name = "TravelRibbon_%d" % lane
		ribbon.mesh = _travel_mesh(start, bend, finish, lane)
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://addons/seahill_vfx/effects/hold_person/travel_streak.gdshader")
		mat.set_shader_parameter("tint", Color(0.33, 0.7, 1.0) if lane == 0 else Color(0.76, 0.38, 1.0))
		mat.set_shader_parameter("progress", 0.0)
		mat.set_shader_parameter("opacity", 0.85 if lane == 0 else 0.64)
		ribbon.material_override = mat
		ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ribbon)
		trail_materials.append(mat)
	var carrier := Node3D.new()
	carrier.name = "TravelingWhisper"
	carrier.position = start
	add_child(carrier)
	var whisper_light := OmniLight3D.new()
	whisper_light.light_color = Color(0.38, 0.78, 1.0)
	whisper_light.light_energy = 1.8
	whisper_light.omni_range = 3.2
	carrier.add_child(whisper_light)
	var core := _glow(carrier, Vector3.ZERO, Color(0.62, 0.39, 1.0), 0.3)
	core.name = "WhisperCore"
	core.scale = Vector3.ONE * 0.45
	var core_anim := core.create_tween().set_loops(3)
	core_anim.tween_property(core, "scale", Vector3.ONE * 1.1, 0.11)
	core_anim.tween_property(core, "scale", Vector3.ONE * 0.72, 0.13)
	for i in 2:
		var streak := MeshInstance3D.new()
		streak.name = "WhisperStreak_%d" % i
		var mesh := QuadMesh.new()
		mesh.size = Vector2(0.85 - i * 0.18, 0.12 - i * 0.02)
		streak.mesh = mesh
		var material := ShaderMaterial.new()
		material.shader = preload("res://addons/seahill_vfx/effects/hold_person/travel_streak.gdshader")
		material.set_shader_parameter("tint", Color(0.28, 0.72, 1.0) if i == 0 else Color(0.78, 0.38, 1.0))
		material.set_shader_parameter("opacity", 0.85 - i * 0.18)
		streak.material_override = material
		streak.position = -direction * (0.16 + i * 0.09)
		streak.rotation.z = atan2(direction.y, direction.x)
		carrier.add_child(streak)
		var fade := streak.create_tween()
		fade.tween_method(func(value: float): material.set_shader_parameter("opacity", value), 0.85 - i * 0.18, 0.0, 0.38).set_delay(0.08 + i * 0.07)
	var tail_colors := [Color(0.48, 0.33, 1.0), Color(0.27, 0.65, 1.0), Color(0.78, 0.47, 1.0)]
	for i in 3:
		var wisp := _glow(carrier, -direction * (0.22 + i * 0.17), tail_colors[i], 0.16 - i * 0.02)
		wisp.name = "WhisperWake_%d" % i
		var fade := wisp.create_tween()
		fade.tween_method(func(value: float): wisp.material_override.set_shader_parameter("opacity", value), 0.75, 0.0, 0.36).set_delay(0.08 + i * 0.08)
	var travel := create_tween()
	var next_wake := [0.0]
	var wake_index := [0]
	travel.tween_method(func(progress: float):
		carrier.position = start.lerp(bend, progress).lerp(bend.lerp(finish, progress), progress)
		for trail_material in trail_materials:
			trail_material.set_shader_parameter("progress", progress)
		if progress >= next_wake[0]:
			var wake_tint := Color(0.28, 0.72, 1.0) if wake_index[0] % 2 == 0 else Color(0.78, 0.38, 1.0)
			_wake_stamp(carrier.position, direction, wake_tint)
			wake_index[0] += 1
			next_wake[0] += 0.14
	, 0.0, 1.0, 0.4).set_trans(Tween.TRANS_LINEAR)
	travel.tween_callback(func():
		for trail_material in trail_materials:
			var fade := create_tween()
			fade.tween_method(func(value: float): trail_material.set_shader_parameter("opacity", value), trail_material.get_shader_parameter("opacity"), 0.0, 0.32)
	)
	travel.tween_callback(carrier.queue_free)
	travel.tween_callback(_bind_ribbons)

func _wake_stamp(at: Vector3, direction: Vector3, tint: Color) -> void:
	var stamp := Node3D.new()
	stamp.name = "DiffusingWhisper"
	stamp.position = at
	add_child(stamp)
	var glow := _glow(stamp, Vector3.ZERO, tint, 0.28)
	var streak := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.5, 0.1)
	streak.mesh = mesh
	var material := ShaderMaterial.new()
	material.shader = preload("res://addons/seahill_vfx/effects/hold_person/travel_streak.gdshader")
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("opacity", 0.62)
	streak.material_override = material
	streak.rotation.z = atan2(direction.y, direction.x)
	stamp.add_child(streak)
	var dissolve := create_tween().set_parallel(true)
	dissolve.tween_property(stamp, "scale", Vector3.ONE * 1.8, 0.56).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	dissolve.tween_method(func(value: float): glow.material_override.set_shader_parameter("opacity", value), 0.8, 0.0, 0.54)
	dissolve.tween_method(func(value: float): material.set_shader_parameter("opacity", value), 0.62, 0.0, 0.48)
	dissolve.chain().tween_callback(stamp.queue_free)

func _travel_mesh(start: Vector3, bend: Vector3, finish: Vector3, lane: int) -> ArrayMesh:
	var segments := 40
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
		center += side * (0.035 if lane == 0 else -0.035)
		var width := (0.064 if lane == 0 else 0.035) * (0.28 + 0.72 * sin(PI * t))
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

func _bind_ribbons() -> void:
	# Presets pass a chest-height target point; keep the restraint centered there.
	var focus := Vector3(0.0, 0.08, 0.0)
	var colors := [Color(0.24, 0.68, 1.0), Color(0.78, 0.36, 1.0), Color(0.34, 0.48, 1.0)]
	var ribbons: Array[ShaderMaterial] = []
	var cage_light := OmniLight3D.new()
	cage_light.light_color = Color(0.32, 0.86, 1.0)
	cage_light.light_energy = 3.8
	cage_light.omni_range = 5.5
	cage_light.position = Vector3(0.0, 0.25, 0.0)
	add_child(cage_light)
	var light_tween := create_tween()
	light_tween.tween_property(cage_light, "light_energy", 0.0, 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 1.65 if layer_i == 0 else 1.75
		flip.delay = 0.0 if layer_i == 0 else 0.04
		flip.effect_size = randf_range(3.0, 3.2) if layer_i == 0 else randf_range(3.25, 3.45)
		flip.intensity = 0.95 if layer_i == 0 else 0.42
		flip.tint = Color(0.82, 0.96, 1.0, 0.96) if layer_i == 0 else Color(0.42, 0.78, 1.0, 0.68)
		flip.roll_angle = randf_range(-0.03, 0.03)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.003 if layer_i == 0 else 0.008
		flip.edge_softness = 0.14
		flip.camera_offset = 0.44 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.04, 0.04), 0.42, randf_range(-0.04, 0.04))
		add_child(flip)
	# Three independent helixes wrap the body at distinct heights and phases.
	# They never join into a box or form a flat floor ring.
	for i in 3:
		var mat := ShaderMaterial.new()
		mat.shader = RIBBON
		mat.set_shader_parameter("tint", colors[i])
		mat.set_shader_parameter("phase", float(i) * TAU / 3.0)
		mat.set_shader_parameter("pulse", 0.0)
		mat.set_shader_parameter("opacity", 0.0)
		ribbons.append(mat)
		var band := MeshInstance3D.new()
		band.name = "ForceHelix_%d" % i
		band.mesh = _helix_mesh(focus, i)
		band.material_override = mat
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var resting_yaw := (float(i) - 1.0) * 0.1
		band.rotation.y = resting_yaw
		add_child(band)
		var in_tween := create_tween()
		in_tween.tween_method(func(value: float): mat.set_shader_parameter("opacity", value), 0.0, 0.82, 0.24).set_delay(float(i) * 0.09)
		var brightness := create_tween().set_loops(3)
		brightness.tween_method(func(value: float): mat.set_shader_parameter("opacity", value), 0.34, 0.96, 0.22).set_delay(float(i) * 0.09)
		brightness.tween_method(func(value: float): mat.set_shader_parameter("opacity", value), 0.96, 0.38, 0.36)
		var traveling_glint := create_tween().set_loops(3)
		traveling_glint.tween_method(func(value: float): mat.set_shader_parameter("pulse", value), float(i) * 0.2, 2.0 + float(i) * 0.2, 0.62)
		var orbit := band.create_tween().set_loops(3)
		orbit.tween_property(band, "rotation:y", resting_yaw + 0.2, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT).set_delay(float(i) * 0.08)
		orbit.tween_property(band, "rotation:y", resting_yaw - 0.2, 0.72).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		orbit.tween_property(band, "rotation:y", resting_yaw, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	# An offset, broken orbit of motes adds motion without a ground sigil.
	for i in 8:
		var angle := TAU * float(i) / 8.0 + randf_range(-0.2, 0.2)
		var mote := _glow(self, focus + Vector3(cos(angle) * 0.48, randf_range(-0.62, 0.62), sin(angle) * 0.32), colors[i % colors.size()], randf_range(0.06, 0.12))
		mote.name = "OrbitMote_%d" % i
		var orbit := mote.create_tween().set_parallel(true)
		var drift := Vector3(-sin(angle), randf_range(-0.25, 0.25), cos(angle)) * randf_range(0.22, 0.38)
		orbit.tween_property(mote, "position", mote.position + drift, randf_range(0.65, 1.05)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		orbit.tween_property(mote, "scale", Vector3.ZERO, 0.75).set_delay(0.18)
	# This sample cue dissolves; games can sustain a status presentation separately.
	var release := create_tween()
	release.tween_interval(1.75)
	for mat in ribbons:
		release.parallel().tween_method(func(value: float): mat.set_shader_parameter("opacity", value), 0.85, 0.0, 0.4)
	release.tween_callback(queue_free)

func _helix_mesh(center: Vector3, strand: int) -> ArrayMesh:
	var segments := 96
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var view := Vector3(0, 0, 1)
	var camera := get_viewport().get_camera_3d()
	if camera:
		view = (camera.global_position - _target).normalized()
	for i in segments + 1:
		var t := float(i) / segments
		var angle := t * TAU * 1.25 + float(strand) * TAU / 3.0
		var radius: float = [0.48, 0.62, 0.76][strand] + 0.06 * sin(t * PI + float(strand))
		var vertical_phase := (float(strand) - 1.0) * 0.34
		var pos := center + Vector3(cos(angle) * radius, (t - 0.5) * 1.48 + vertical_phase, sin(angle) * radius * 0.86)
		var tangent := Vector3(-sin(angle) * radius, 1.48 / (TAU * 1.25), cos(angle) * radius * 0.86).normalized()
		var side := tangent.cross(view).normalized()
		if side.length_squared() < 0.001:
			side = Vector3.RIGHT
		var width := 0.052 + 0.02 * sin(t * PI * 5.0 + strand)
		vertices.append(pos - side * width)
		vertices.append(pos + side * width)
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
