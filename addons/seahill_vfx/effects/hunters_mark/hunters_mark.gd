extends Node3D
## Tracking mark presentation. Mark duration and bonus damage remain game-owned.
const VFX_SHADER = preload("res://addons/seahill_vfx/effects/hunters_mark/hunters_mark.gdshader")
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/hunters_mark/hunters_mark_flipbook.webp")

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
	name = "HuntersMark"
	global_position = _target
	var camera := get_viewport().get_camera_3d()
	var toward_viewer := (camera.global_position - _target).normalized() if camera else Vector3(0.0, 0.0, 1.0)
	# The preset supplies a chest-height target point; keep the mark centered on
	# that point and offset only enough to sit on the visible body surface.
	var focus := toward_viewer * 0.25
	if not _hit:
		var fizzle := _glow(self, _source - _target, Color(0.58, 0.9, 0.26), 0.25)
		var miss := fizzle.create_tween().set_parallel(true)
		miss.tween_property(fizzle, "scale", Vector3.ONE * 1.6, 0.3)
		miss.tween_method(func(value: float): fizzle.material_override.set_shader_parameter("opacity", value), 0.8, 0.0, 0.32)
		var miss_cleanup := create_tween()
		miss_cleanup.tween_interval(0.36)
		miss_cleanup.tween_callback(queue_free)
		return
	var start := _source - _target
	var bend := start.lerp(focus, 0.58) + Vector3.UP * 0.28
	var trails: Array[ShaderMaterial] = []
	for i in 2:
		var trail := MeshInstance3D.new()
		trail.name = "TrackingTrace_%d" % i
		var spread := Vector3((float(i) - 0.5) * 0.085, (float(i) - 0.5) * 0.06, 0.0)
		trail.mesh = _ribbon_mesh(start, bend + spread, focus + spread * 0.35, 0.032 if i == 0 else 0.019, i)
		var material := ShaderMaterial.new()
		material.shader = VFX_SHADER
		material.set_shader_parameter("tint", Color(0.65, 1.0, 0.28) if i == 0 else Color(0.95, 0.76, 0.27))
		material.set_shader_parameter("phase", float(i) * 1.7)
		material.set_shader_parameter("progress", 0.0)
		material.set_shader_parameter("opacity", 0.0)
		trail.material_override = material
		trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(trail)
		trails.append(material)
	var carrier := Node3D.new()
	carrier.name = "WildHuntSpark"
	carrier.position = start
	add_child(carrier)
	var spark := _glow(carrier, Vector3.ZERO, Color(0.8, 1.0, 0.32), 0.28)
	spark.name = "TrackingSpark"
	var flight := create_tween()
	flight.tween_method(func(progress: float):
		carrier.position = start.lerp(bend, progress).lerp(bend.lerp(focus, progress), progress)
		for material in trails:
			material.set_shader_parameter("progress", progress)
			material.set_shader_parameter("opacity", 0.86)
	, 0.0, 1.0, clampf(start.length() * 0.11, 0.32, 0.58)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	flight.tween_callback(carrier.queue_free)
	flight.tween_callback(func(): _mark(focus, toward_viewer))
	flight.tween_interval(1.35)
	flight.tween_callback(func():
		for material in trails:
			var dissolve := create_tween()
			dissolve.tween_method(func(value: float): material.set_shader_parameter("opacity", value), 0.86, 0.0, 0.38)
	)
	flight.tween_interval(0.48)
	flight.tween_callback(queue_free)

func _mark(at: Vector3, _toward_viewer: Vector3) -> void:
	var mark_light := OmniLight3D.new()
	mark_light.light_color = Color(0.28, 1.0, 0.52)
	mark_light.light_energy = 3.8
	mark_light.omni_range = 5.5
	mark_light.position = Vector3(0.0, 0.35, 0.0)
	add_child(mark_light)
	var light_tween := create_tween()
	light_tween.tween_property(mark_light, "light_energy", 0.0, 1.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 1.65 if layer_i == 0 else 1.75
		flip.delay = 0.0 if layer_i == 0 else 0.04
		flip.effect_size = randf_range(3.2, 3.4) if layer_i == 0 else randf_range(3.4, 3.6)
		flip.intensity = 0.98 if layer_i == 0 else 0.40
		flip.tint = Color(0.76, 1.0, 0.86, 0.96) if layer_i == 0 else Color(0.32, 0.95, 0.56, 0.68)
		flip.roll_angle = randf_range(-0.02, 0.02)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.002 if layer_i == 0 else 0.005
		flip.edge_softness = 0.14
		flip.camera_offset = 0.44 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.03, 0.03), 0.50, randf_range(-0.03, 0.03))
		add_child(flip)
	# Scent motes lift in a loose wake, not in an orbit around the mark.
	for i in 8:
		var mote := _glow(self, at + Vector3(randf_range(-0.24,0.24), randf_range(-0.22,0.3), randf_range(0.04,0.15)), Color(0.64, 1.0, 0.28) if i % 2 == 0 else Color(1.0, 0.78, 0.3), randf_range(0.045,0.08))
		mote.name = "ScentMote_%d" % i
		var drift := mote.create_tween().set_parallel(true)
		drift.tween_property(mote, "position", mote.position + Vector3(randf_range(-0.18,0.18), randf_range(0.32,0.68), randf_range(-0.08,0.08)), randf_range(0.68,1.0)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		drift.tween_method(func(value: float): mote.material_override.set_shader_parameter("opacity", value), 0.82, 0.0, 0.78).set_delay(0.12)

func _ribbon_mesh(start: Vector3, bend: Vector3, finish: Vector3, width: float, lane: int) -> ArrayMesh:
	var segments := 40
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
		center += side * sin(t * TAU * 1.5 + float(lane) * 2.4) * 0.028
		var taper := 0.12 + 0.88 * sin(PI * t)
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
