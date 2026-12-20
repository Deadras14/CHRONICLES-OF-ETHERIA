extends Node3D
## Per-recipient Bless presentation. Target selection and d4 bonuses stay game-owned.
const THREAD_SHADER = preload("res://addons/seahill_vfx/effects/bless/blessing_thread.gdshader")
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/bless/bless_flipbook.webp")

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
	name = "Bless"
	global_position = _target
	var camera := get_viewport().get_camera_3d()
	var toward_viewer := (camera.global_position - _target).normalized() if camera else Vector3(0.0, 0.0, 1.0)
	var finish := toward_viewer * 0.3 + Vector3.UP * 0.08
	if not _hit:
		var fizzle := _glow(self, _source - _target, Color(1.0, 0.77, 0.32), 0.2)
		var miss := fizzle.create_tween().set_parallel(true)
		miss.tween_property(fizzle, "scale", Vector3.ONE * 1.7, 0.28)
		miss.tween_method(func(value: float): fizzle.material_override.set_shader_parameter("opacity", value), 0.72, 0.0, 0.32)
		var miss_cleanup := create_tween()
		miss_cleanup.tween_interval(0.38)
		miss_cleanup.tween_callback(queue_free)
		return
	var start := _source - _target
	var bend := start.lerp(finish, 0.58) + Vector3.UP * 0.24
	var direction := (finish - start).normalized()
	var strands: Array[ShaderMaterial] = []
	for i in 3:
		var strand := MeshInstance3D.new()
		strand.name = "BlessingFilament_%d" % i
		strand.mesh = _travel_mesh(start, bend + Vector3((i - 1) * 0.075, 0.0, 0.0), finish, i)
		var material := ShaderMaterial.new()
		material.shader = THREAD_SHADER
		material.set_shader_parameter("tint", Color(1.0, 0.69, 0.22) if i == 1 else Color(1.0, 0.88, 0.48))
		material.set_shader_parameter("lane", float(i))
		material.set_shader_parameter("progress", 0.0)
		material.set_shader_parameter("opacity", 0.0)
		strand.material_override = material
		strand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(strand)
		strands.append(material)
	var carrier := Node3D.new()
	carrier.name = "BlessingSpark"
	carrier.position = start
	add_child(carrier)
	var core := _glow(carrier, Vector3.ZERO, Color(1.0, 0.82, 0.38), 0.3)
	core.name = "TravelingSpark"
	var flight := create_tween()
	flight.tween_method(func(progress: float):
		carrier.position = start.lerp(bend, progress).lerp(bend.lerp(finish, progress), progress)
		for material in strands:
			material.set_shader_parameter("progress", progress)
			material.set_shader_parameter("opacity", 0.82)
	, 0.0, 1.0, clampf(start.length() * 0.1, 0.3, 0.56)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	flight.tween_callback(carrier.queue_free)
	flight.tween_callback(func(): _bestow(finish, direction, strands))
	flight.tween_interval(1.35)
	flight.tween_callback(func():
		for material in strands:
			var fade := create_tween()
			fade.tween_method(func(value: float): material.set_shader_parameter("opacity", value), 0.82, 0.0, 0.36)
	)
	flight.tween_interval(0.42)
	flight.tween_callback(queue_free)

func _bestow(at: Vector3, _direction: Vector3, _strands: Array[ShaderMaterial]) -> void:
	var bless_light := OmniLight3D.new()
	bless_light.light_color = Color(1.0, 0.86, 0.44)
	bless_light.light_energy = 4.0
	bless_light.omni_range = 5.8
	bless_light.position = Vector3(0.0, 0.25, 0.0)
	add_child(bless_light)
	var light_tween := create_tween()
	light_tween.tween_property(bless_light, "light_energy", 0.0, 1.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 1.65 if layer_i == 0 else 1.75
		flip.delay = 0.0 if layer_i == 0 else 0.04
		flip.effect_size = randf_range(3.2, 3.4) if layer_i == 0 else randf_range(3.4, 3.6)
		flip.intensity = 0.92 if layer_i == 0 else 0.38
		flip.tint = Color(1.0, 0.94, 0.78, 0.96) if layer_i == 0 else Color(1.0, 0.82, 0.38, 0.68)
		flip.roll_angle = randf_range(-0.02, 0.02)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.002 if layer_i == 0 else 0.006
		flip.edge_softness = 0.14
		flip.camera_offset = 0.44 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.03, 0.03), 0.55, randf_range(-0.03, 0.03))
		add_child(flip)
	var mark := Node3D.new()
	mark.name = "BlessingMark"
	mark.position = at
	add_child(mark)
	# Motes evoke an encouraging favor without crowding the target.
	for i in 7:
		var mote := _glow(mark, Vector3(randf_range(-0.28,0.28), randf_range(-0.22,0.22), randf_range(-0.08,0.08)), Color(1.0, 0.78, 0.32), randf_range(0.055,0.1))
		mote.name = "BlessingMote_%d" % i
		var drift := mote.create_tween().set_parallel(true)
		drift.tween_property(mote, "position", mote.position + Vector3(randf_range(-0.15,0.15), randf_range(0.45,0.82), randf_range(-0.08,0.08)), randf_range(0.62,0.94)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		drift.tween_method(func(value: float): mote.material_override.set_shader_parameter("opacity", value), 0.85, 0.0, 0.7).set_delay(0.12)

func _travel_mesh(start: Vector3, bend: Vector3, finish: Vector3, lane: int) -> ArrayMesh:
	var segments := 42
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var camera := get_viewport().get_camera_3d()
	var view := (camera.global_position - _target).normalized() if camera else Vector3(0.0, 0.0, 1.0)
	for i in segments + 1:
		var t := float(i) / segments
		var center := start.lerp(bend, t).lerp(bend.lerp(finish, t), t)
		var tangent := (bend - start).lerp(finish - bend, t).normalized()
		var side := tangent.cross(view).normalized()
		if side.length_squared() < 0.001:
			side = Vector3.UP
		center += side * sin(t * TAU * 1.3 + float(lane) * 1.9) * 0.035
		var width := (0.048 if lane % 3 == 1 else 0.025) * (0.12 + 0.88 * sin(PI * t))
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
