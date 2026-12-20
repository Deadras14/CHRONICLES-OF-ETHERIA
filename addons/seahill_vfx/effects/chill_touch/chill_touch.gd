extends Node3D
## Contact visual only. Caller determines melee reach, hit and health effects.
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const THREAD_SHADER = preload("res://addons/seahill_vfx/effects/chill_touch/chill_thread.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/chill_touch/chill_touch_flipbook.webp")
var _target: Vector3
var _source: Vector3
var _hit := true
static func spawn(parent: Node, source: Vector3, target: Vector3, hit := true) -> Node3D:
	var effect := new()
	effect._source = source
	effect._target = target
	effect._hit = hit
	parent.add_child(effect)
	return effect
func _ready() -> void:
	name = "ChillTouch"
	global_position = _source
	var finish := _target - _source
	var camera := get_viewport().get_camera_3d()
	var view := (camera.global_position - _target).normalized() if camera else Vector3(0.0, 0.0, 1.0)
	var bend := finish * 0.53 + Vector3.UP * 0.08
	var thread := MeshInstance3D.new()
	thread.name = "GraveThread"
	thread.mesh = _thread_mesh(Vector3.ZERO, bend, finish, view)
	var thread_mat := ShaderMaterial.new()
	thread_mat.shader = THREAD_SHADER
	thread_mat.set_shader_parameter("tint", Color(0.46, 0.22, 0.88))
	thread_mat.set_shader_parameter("progress", 0.0)
	thread_mat.set_shader_parameter("opacity", 0.0)
	thread.material_override = thread_mat
	thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(thread)
	var flight_time := clampf(_source.distance_to(_target) * 0.1, 0.28, 0.5)
	var travel := create_tween().set_parallel(true)
	travel.tween_method(func(value: float): thread_mat.set_shader_parameter("progress", value), 0.0, 1.0, flight_time).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	travel.tween_method(func(value: float): thread_mat.set_shader_parameter("opacity", value), 0.0, 0.92, 0.12)
	_spawn_travel_sparks(finish, bend, view, flight_time)
	var impact := create_tween()
	impact.tween_interval(flight_time)
	if _hit:
		impact.tween_callback(_impact)
	else:
		impact.tween_callback(_fizzle)
	var cleanup := create_tween()
	cleanup.tween_interval(2.45 if _hit else 0.8)
	cleanup.tween_callback(queue_free)
	var trail_fade := create_tween()
	trail_fade.tween_interval(flight_time + 0.04)
	trail_fade.tween_method(func(value: float): thread_mat.set_shader_parameter("opacity", value), 0.92, 0.0, 0.46)

func _impact() -> void:
	var finish := _target - _source
	var camera := get_viewport().get_camera_3d()
	var view := (camera.global_position - _target).normalized() if camera else Vector3(0.0, 0.0, 1.0)
	var travel := finish.normalized()
	var axis := (travel - view * travel.dot(view)).normalized()
	if axis.length_squared() < 0.01:
		axis = Vector3.RIGHT
	var screen_up := view.cross(axis).normalized()
	var grip := Node3D.new()
	grip.name = "SpectralGrasp"
	# Put the apparition in front of the target's chest so the hand reads as a grasp,
	# not a faint overlay hidden by the character's armor.
	grip.position = finish - axis * 0.12 + view * 0.58
	grip.basis = Basis(axis, screen_up, view).orthonormalized()
	grip.scale = Vector3.ONE * 0.08
	add_child(grip)
	var appear := grip.create_tween()
	appear.tween_property(grip, "scale", Vector3(1.5, 1.65, 1.0), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var bone_mat := StandardMaterial3D.new()
	bone_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bone_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bone_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bone_mat.albedo_color = Color(0.72, 0.55, 1.0, 0.86)
	bone_mat.emission_enabled = true
	bone_mat.emission = Color(0.46, 0.23, 0.92)
	bone_mat.emission_energy_multiplier = 1.8
	var palm_mat := StandardMaterial3D.new()
	palm_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	palm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	palm_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	palm_mat.albedo_color = Color(0.4, 0.19, 0.75, 0.55)
	palm_mat.emission_enabled = true
	palm_mat.emission = Color(0.28, 0.1, 0.68)
	var rim_mat := StandardMaterial3D.new()
	rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rim_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rim_mat.albedo_color = Color(0.8, 0.65, 1.0, 0.75)
	rim_mat.emission_enabled = true
	rim_mat.emission = Color(0.58, 0.3, 1.0)
	var vein_mat := StandardMaterial3D.new()
	vein_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vein_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vein_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	vein_mat.albedo_color = Color(0.61, 0.4, 0.98, 0.64)
	vein_mat.emission_enabled = true
	vein_mat.emission = Color(0.42, 0.2, 0.9)
	_palm(grip, palm_mat)
	_palm_rim(grip, rim_mat)
	_palm_veins(grip, vein_mat)
	_bone(grip, Vector3(-0.48, -0.2, 0), Vector3(-0.17, -0.02, 0), 0.05, bone_mat)
	_bone(grip, Vector3(-0.17, -0.02, 0), Vector3(-0.015, 0.02, 0), 0.064, bone_mat)
	for i in 4:
		var finger := Node3D.new()
		finger.name = "GraspFinger_%d" % i
		grip.add_child(finger)
		var y := -0.18 + float(i) * 0.12
		var knuckle := Vector3(-0.015, y, 0)
		finger.position = knuckle
		_bone(finger, Vector3.ZERO, Vector3(0.105, 0.045, 0), 0.034, bone_mat)
		_joint(finger, Vector3(0.105, 0.045, 0), 0.032, bone_mat)
		_bone(finger, Vector3(0.105, 0.045, 0), Vector3(0.205, 0.07, -0.012), 0.027, bone_mat)
		_joint(finger, Vector3(0.205, 0.07, -0.012), 0.024, bone_mat)
		_bone(finger, Vector3(0.205, 0.07, -0.012), Vector3(0.245, -0.015, -0.055), 0.019, bone_mat)
		finger.rotation.z = -0.22
		var curl := finger.create_tween()
		curl.tween_property(finger, "rotation:z", 0.18, 0.3).set_delay(0.12 + float(i) * 0.035).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_bone(grip, Vector3(-0.12, -0.08, 0), Vector3(0.04, -0.30, 0), 0.028, bone_mat)
	_bone(grip, Vector3(0.04, -0.30, 0), Vector3(0.15, -0.22, -0.04), 0.019, bone_mat)
	_joint(grip, Vector3(-0.12, -0.08, 0), 0.037, bone_mat)
	_joint(grip, Vector3(0.04, -0.30, 0), 0.027, bone_mat)
	var contact := _glow(grip, Vector3(-0.04, 0.0, 0.09), Color(0.53, 0.28, 1.0), 0.72)
	contact.name = "NecroticContact"
	var flash := contact.create_tween().set_parallel(true)
	flash.tween_property(contact, "scale", Vector3(1.8, 1.55, 1.0), 0.32).set_delay(0.08)
	flash.tween_method(func(value: float): contact.material_override.set_shader_parameter("opacity", value), 0.82, 0.0, 0.74).set_delay(0.28)
	_spawn_contact_sparks(grip, Vector3.ZERO, view)
	var chill_light := OmniLight3D.new()
	chill_light.light_color = Color(0.55, 0.28, 0.96)
	chill_light.light_energy = 3.4
	chill_light.omni_range = 5.0
	chill_light.position = finish
	add_child(chill_light)
	var light_tween := create_tween()
	light_tween.tween_property(chill_light, "light_energy", 0.0, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 0.88 + float(layer_i) * 0.14
		flip.delay = float(layer_i) * 0.04
		flip.effect_size = randf_range(2.2, 2.5) if layer_i == 0 else randf_range(2.4, 2.8)
		flip.intensity = 1.15 if layer_i == 0 else 0.65
		flip.tint = Color(0.88, 0.72, 1.0, 0.96) if layer_i == 0 else Color(0.58, 0.34, 0.96, 0.72)
		flip.roll_angle = randf_range(-0.35, 0.35)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.012 if layer_i == 0 else 0.020
		flip.edge_softness = 0.18
		flip.camera_offset = 0.44 if layer_i == 0 else -0.10
		flip.billboard = true
		flip.auto_free = false
		flip.position = finish + Vector3(randf_range(-0.08, 0.08), randf_range(-0.06, 0.10), randf_range(-0.08, 0.08))
		add_child(flip)
	var mats: Array[StandardMaterial3D] = [bone_mat, palm_mat, rim_mat, vein_mat]
	var dissolve := create_tween()
	dissolve.tween_interval(1.25)
	for material in mats:
		dissolve.parallel().tween_property(material, "albedo_color:a", 0.0, 0.68)
		dissolve.parallel().tween_property(material, "emission_energy_multiplier", 0.0, 0.68)
	var pullback := create_tween()
	pullback.tween_interval(1.45)
	pullback.tween_property(grip, "position", grip.position + view * 0.38 + screen_up * 0.16, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _fizzle() -> void:
	var camera := get_viewport().get_camera_3d()
	var view := (camera.global_position - _target).normalized() if camera else Vector3(0.0, 0.0, 1.0)
	_spawn_contact_sparks(self, _target - _source, view)

func _thread_mesh(start: Vector3, bend: Vector3, finish: Vector3, view: Vector3) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var steps := 40
	for i in steps + 1:
		var t := float(i) / float(steps)
		var center := start.lerp(bend, t).lerp(bend.lerp(finish, t), t)
		var tangent := (bend - start).lerp(finish - bend, t).normalized()
		var side := tangent.cross(view).normalized()
		if side.length_squared() < 0.001:
			side = Vector3.RIGHT
		center += side * sin(t * TAU * 1.4) * 0.025
		var width := 0.085 * (0.18 + 0.82 * sin(PI * t)) * (0.82 + 0.18 * sin(t * TAU * 3.0))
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

func _spawn_travel_sparks(finish: Vector3, bend: Vector3, view: Vector3, duration: float) -> void:
	for i in 10:
		var mote := _spark(self, Vector3.ZERO, randf_range(0.035, 0.065), Color(0.58, 0.33, 1.0))
		mote.name = "GraveSpark_%02d" % i
		var from := randf_range(0.0, 0.38)
		var to := minf(from + randf_range(0.42, 0.7), 1.0)
		var start := _curve(Vector3.ZERO, bend, finish, from) + Vector3(randf_range(-0.07, 0.07), randf_range(-0.05, 0.05), randf_range(-0.08, 0.08))
		var end := _curve(Vector3.ZERO, bend, finish, to) + Vector3(randf_range(-0.14, 0.14), randf_range(-0.12, 0.12), randf_range(-0.1, 0.1))
		mote.position = start
		var tw := create_tween().set_parallel(true)
		var fly_bend := (start + end) * 0.5 + view * randf_range(-0.05, 0.05) + Vector3.UP * randf_range(-0.05, 0.05)
		tw.tween_method(func(t: float): mote.position = _curve(start, fly_bend, end, t), 0.0, 1.0, duration * randf_range(0.7, 1.4)).set_delay(randf_range(0.0, duration * 0.2))
		tw.tween_property(mote, "scale", Vector3.ONE * 1.35, duration * 0.5)
		tw.tween_method(func(v: float): _set_spark_energy(mote, v), 2.0, 0.0, duration * 0.8).set_delay(duration * 0.2)
		tw.chain().tween_callback(mote.queue_free)

func _spawn_contact_sparks(parent: Node3D, center: Vector3, view: Vector3) -> void:
	for i in 12:
		var spark := _spark(parent, center + Vector3(randf_range(-0.28, 0.28), randf_range(-0.25, 0.25), 0.12), randf_range(0.03, 0.06), Color(0.68, 0.42, 1.0))
		var drift := Vector3(randf_range(-0.6, 0.6), randf_range(0.35, 1.0), randf_range(-0.25, 0.25)) + view * randf_range(0.0, 0.16)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(spark, "position", spark.position + drift, randf_range(0.55, 1.05)).set_delay(randf_range(0.0, 0.18)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(v: float): _set_spark_energy(spark, v), 2.4, 0.0, randf_range(0.55, 0.95)).set_delay(randf_range(0.05, 0.2))
		tw.chain().tween_callback(spark.queue_free)

func _spark(parent: Node3D, at: Vector3, radius: float, tint: Color) -> MeshInstance3D:
	var mote := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = 8
	sphere.rings = 4
	mote.mesh = sphere
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(tint.r, tint.g, tint.b, 0.9)
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = 2.4
	mote.material_override = material
	mote.position = at
	parent.add_child(mote)
	return mote

func _set_spark_energy(mote: MeshInstance3D, energy: float) -> void:
	if is_instance_valid(mote):
		var material := mote.material_override as StandardMaterial3D
		if material:
			material.emission_energy_multiplier = energy
			material.albedo_color.a = clampf(energy / 2.4, 0.0, 0.9)

func _curve(start: Vector3, bend: Vector3, finish: Vector3, t: float) -> Vector3:
	return start.lerp(bend, t).lerp(bend.lerp(finish, t), t)

func _bone(parent: Node3D, start: Vector3, end: Vector3, radius: float, material: Material) -> void:
	var bone := MeshInstance3D.new()
	var shape := CylinderMesh.new()
	shape.top_radius = radius * 0.65
	shape.bottom_radius = radius
	shape.height = start.distance_to(end)
	shape.radial_segments = 8
	bone.mesh = shape
	bone.material_override = material
	parent.add_child(bone)
	bone.position = (start + end) * 0.5
	bone.quaternion = Quaternion(Vector3.UP, (end - start).normalized())

func _joint(parent: Node3D, at: Vector3, radius: float, material: Material) -> void:
	var joint := MeshInstance3D.new()
	var shape := SphereMesh.new()
	shape.radius = radius
	shape.height = radius * 2.0
	shape.radial_segments = 10
	shape.rings = 6
	joint.mesh = shape
	joint.material_override = material
	joint.position = at
	parent.add_child(joint)

func _palm(parent: Node3D, material: Material) -> void:
	# A low-profile, slightly domed spectral web binds the wrist and finger roots.
	var rings := 9
	var sides := 18
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	for ring in rings:
		var t := float(ring) / float(rings - 1)
		var center_x := lerpf(-0.2, -0.015, t)
		var half_width := 0.075 + sin(t * PI) * 0.13
		for side in sides:
			var angle := TAU * float(side) / float(sides)
			vertices.append(Vector3(center_x + sin(angle) * 0.09, cos(angle) * half_width, 0.02 + sin(t * PI) * 0.055))
	for ring in rings - 1:
		for side in sides:
			var a := ring * sides + side
			var b := ring * sides + (side + 1) % sides
			var c := (ring + 1) * sides + side
			var d := (ring + 1) * sides + (side + 1) % sides
			indices.append_array(PackedInt32Array([a, b, c, b, d, c]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var web := MeshInstance3D.new()
	web.name = "SpectralPalmWeb"
	web.mesh = mesh
	web.material_override = material
	parent.add_child(web)

func _palm_rim(parent: Node3D, material: Material) -> void:
	var upper := [Vector3(-0.28, 0.08, 0.045), Vector3(-0.21, 0.19, 0.07), Vector3(-0.1, 0.25, 0.055), Vector3(-0.015, 0.19, 0.035)]
	var lower := [Vector3(-0.28, -0.08, 0.045), Vector3(-0.21, -0.19, 0.07), Vector3(-0.1, -0.25, 0.055), Vector3(-0.015, -0.19, 0.035)]
	for arc in [upper, lower]:
		for i in arc.size() - 1:
			_bone(parent, arc[i], arc[i + 1], 0.009, material)

func _palm_veins(parent: Node3D, material: Material) -> void:
	var heel := Vector3(-0.22, 0.0, 0.071)
	for i in 4:
		var y := -0.18 + float(i) * 0.12
		var root := Vector3(-0.015, y, 0.025)
		var mid := Vector3(-0.11, y * 0.55, 0.06)
		_bone(parent, heel, mid, 0.008, material)
		_bone(parent, mid, root, 0.006, material)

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
	var camera := get_viewport().get_camera_3d()
	if camera:
		var view := (camera.global_position - (_source + at)).normalized()
		node.basis = Basis.looking_at(-view, Vector3.UP)
	parent.add_child(node)
	return node
