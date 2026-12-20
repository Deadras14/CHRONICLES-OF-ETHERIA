extends Node3D
## Faerie Fire mark presentation; game rules and saves remain game-owned.
const FIRE_SHADER = preload("res://addons/seahill_vfx/effects/faerie_fire/faerie_outline.gdshader")
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/faerie_fire/faerie_fire_flipbook.webp")

var _source: Vector3
var _targets: Array[Vector3] = []
var _hits: Array[bool] = []

static func spawn(parent: Node, source: Vector3, target: Vector3, size := 3.0, hit := true) -> Node3D:
	var effect := spawn_targets(parent, source, [target], [hit], 3.0)
	effect.set_meta("effect_size", maxf(size, 0.5))
	return effect

## Supply one world-space base point and save result per affected creature.
## Supply a visual lifetime; the game remains responsible for the actual condition duration.
static func spawn_targets(parent: Node, source: Vector3, targets: Array[Vector3], hits: Array[bool] = [], lifetime := 3.0) -> Node3D:
	var effect := new()
	effect._source = source
	effect.set_meta("lifetime", clampf(lifetime, 0.25, 3.0))
	for i in targets.size():
		effect._targets.append(targets[i])
		effect._hits.append(hits[i] if i < hits.size() else true)
	parent.add_child(effect)
	return effect

func _ready() -> void:
	name = "FaerieFire"
	global_position = Vector3.ZERO
	_build_effect()

func _build_effect() -> void:
	var palette := [Color(0.18, 0.95, 1.0), Color(0.68, 0.36, 1.0), Color(1.0, 0.36, 0.64), Color(1.0, 0.74, 0.3)]
	var lifetime := float(get_meta("lifetime", 3.0))
	for i in _targets.size():
		var tint: Color = palette[i % palette.size()]
		var target := _targets[i]
		var delay := float(i) * 0.12
		if _hits[i]:
			var outline := _make_outline(target, tint, i, delay, lifetime)
			_cast_motes(target, tint, i, delay)
			var fae_light := OmniLight3D.new()
			fae_light.light_color = Color(0.75, 0.45, 1.0)
			fae_light.light_energy = 3.4
			fae_light.omni_range = 5.5
			fae_light.position = target + Vector3.UP * 1.1
			add_child(fae_light)
			var light_tween := create_tween()
			light_tween.tween_property(fae_light, "light_energy", 0.0, 1.6).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			for layer_i in 2:
				var flip := FlipbookVFX.new()
				flip.flipbook_texture = FLIPBOOK_TEX
				flip.cols = 8
				flip.rows = 8
				flip.duration = 1.65 + float(layer_i) * 0.15
				flip.delay = delay + float(layer_i) * 0.05
				flip.effect_size = randf_range(3.5, 3.8) if layer_i == 0 else randf_range(3.8, 4.1)
				flip.intensity = 1.10 if layer_i == 0 else 0.62
				flip.tint = Color(0.95, 0.82, 1.0, 0.96) if layer_i == 0 else Color(0.75, 0.52, 1.0, 0.72)
				flip.roll_angle = randf_range(-0.04, 0.04)
				flip.seed = randf_range(0.0, 50.0)
				flip.distortion = 0.008 if layer_i == 0 else 0.015
				flip.edge_softness = 0.14
				flip.camera_offset = 0.44 if layer_i == 0 else -0.12
				flip.billboard = true
				flip.auto_free = false
				flip.position = target + Vector3(randf_range(-0.06, 0.06), 1.65, randf_range(-0.06, 0.06))
				add_child(flip)
		else:
			var fizzle := _glow(self, target + Vector3.UP * 0.9, tint, 0.32)
			var fade := fizzle.create_tween().set_parallel(true)
			fade.tween_property(fizzle, "scale", Vector3.ONE * 1.5, 0.3).set_delay(delay)
			fade.tween_method(func(value: float): fizzle.material_override.set_shader_parameter("opacity", value), 0.72, 0.0, 0.3).set_delay(delay)
			fade.chain().tween_callback(fizzle.queue_free)
	var cleanup := create_tween()
	cleanup.tween_interval(lifetime)
	cleanup.tween_callback(queue_free)

func _make_outline(target: Vector3, tint: Color, index: int, delay: float, lifetime: float) -> Node3D:
	var viewer := Vector3(0.0, 0.0, 1.0)
	var camera := get_viewport().get_camera_3d()
	if camera:
		viewer = (camera.global_position - target).normalized()
	var silhouette := Node3D.new()
	silhouette.name = "FaeSilhouette_%d" % index
	# The contour coordinates are centered around the creature; lift that center
	# from the supplied ground/base point so the feet don't sit below the floor.
	silhouette.position = target + Vector3.UP * 0.65
	silhouette.basis = Basis.looking_at(-viewer, Vector3.UP)
	add_child(silhouette)
	var contour := PackedVector2Array([
		Vector2(-0.18,0.06), Vector2(-0.25,0.18), Vector2(-0.27,0.43), Vector2(-0.39,0.57),
		Vector2(-0.33,0.66), Vector2(-0.22,0.69), Vector2(-0.18,1.34), Vector2(-0.14,1.56),
		Vector2(-0.07,1.66), Vector2(0.06,1.67), Vector2(0.15,1.57), Vector2(0.18,1.36),
		Vector2(0.22,0.7), Vector2(0.33,0.66), Vector2(0.42,0.57), Vector2(0.31,0.43),
		Vector2(0.28,0.17), Vector2(0.18,0.05), Vector2(0.16,-0.38), Vector2(0.2,-0.74),
		Vector2(0.1,-0.83), Vector2(0.02,-0.75), Vector2(-0.06,-0.84), Vector2(-0.18,-0.76),
		Vector2(-0.15,-0.4), Vector2(-0.18,0.06)
	])
	var silhouette_scale := clampf(sqrt(float(get_meta("effect_size", 3.0)) / 3.0), 0.78, 1.45)
	var final_scale := Vector3(silhouette_scale, silhouette_scale * 0.78, 1.0)
	# Lift the contour just ahead of the creature's camera-facing surface. Without
	# this offset, depth testing hides the far side and makes the mark read as a
	# ground-level wobble instead of a full-body enchantment.
	var edge := _outline_line(silhouette, contour, 0.042, tint, float(index) * 1.7, 0.34)
	var inner_tint := tint.lightened(0.32)
	var inner_edge := _outline_line(silhouette, contour, 0.014, inner_tint, float(index) * 1.7 + 2.1, 0.365)
	var appear := create_tween().set_parallel(true)
	appear.tween_property(silhouette, "scale", final_scale, 0.32).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	silhouette.scale = final_scale * Vector3(0.86, 0.9, 1.0)
	# The edge light crawls in sections, then breathes around the caught silhouette.
	var reveal := create_tween().set_parallel(true)
	for mat in [edge, inner_edge]:
		reveal.tween_method(func(value: float): mat.set_shader_parameter("progress", value), 0.0, 1.0, 0.48).set_delay(delay)
	reveal.tween_method(func(value: float): edge.set_shader_parameter("opacity", value), 0.0, 0.92, 0.24).set_delay(delay)
	reveal.tween_method(func(value: float): inner_edge.set_shader_parameter("opacity", value), 0.0, 0.72, 0.24).set_delay(delay)
	var fade := create_tween().set_parallel(true)
	fade.tween_method(func(value: float): edge.set_shader_parameter("opacity", value), 0.92, 0.0, 0.48).set_delay(maxf(lifetime - 0.48 - delay, delay))
	fade.tween_method(func(value: float): inner_edge.set_shader_parameter("opacity", value), 0.72, 0.0, 0.42).set_delay(maxf(lifetime - 0.42 - delay, delay))
	# Fae flames cling as scattered leaf-shaped sparks along the outer contour.
	var accents := [Vector2(-0.34,0.58), Vector2(-0.17,1.53), Vector2(0.34,0.62), Vector2(0.23,0.2), Vector2(-0.2,-0.35), Vector2(0.1,-0.72)]
	for j in accents.size():
		var leaf := MeshInstance3D.new()
		leaf.name = "FaeFlare_%d" % j
		leaf.mesh = _leaf_mesh(Vector2(randf_range(0.14,0.22), randf_range(0.26,0.4)))
		leaf.position = Vector3(accents[j].x, accents[j].y, 0.405)
		leaf.rotation.z = randf_range(-0.9,0.9)
		leaf.scale = Vector3.ONE * 0.1
		var leaf_mat := StandardMaterial3D.new()
		leaf_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		leaf_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		leaf_mat.albedo_color = Color(tint.r,tint.g,tint.b,0.0)
		leaf_mat.emission_enabled = true
		leaf_mat.emission = tint
		leaf_mat.emission_energy_multiplier = 1.6
		leaf.material_override = leaf_mat
		silhouette.add_child(leaf)
		var lick := leaf.create_tween().set_parallel(true)
		lick.tween_property(leaf, "scale", Vector3.ONE, 0.22).set_delay(delay + 0.28 + float(j) * 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		lick.tween_property(leaf_mat, "albedo_color:a", 0.92, 0.18).set_delay(delay + 0.28 + float(j) * 0.07)
		var leaf_fade := leaf.create_tween()
		leaf_fade.tween_interval(maxf(lifetime - 0.55 - delay, 0.2))
		leaf_fade.tween_property(leaf_mat, "albedo_color:a", 0.0, 0.5)
		var sway := leaf.create_tween().set_loops()
		sway.tween_property(leaf, "rotation:z", leaf.rotation.z + 0.16, 0.28).set_delay(delay + 0.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		sway.tween_property(leaf, "rotation:z", leaf.rotation.z - 0.1, 0.34).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	return silhouette

func _outline_line(parent: Node3D, points: PackedVector2Array, width: float, tint: Color, phase: float, z_offset: float) -> ShaderMaterial:
	var line := MeshInstance3D.new()
	line.name = "FaeOutline"
	line.mesh = _polyline_mesh(points, width, z_offset)
	var material := ShaderMaterial.new()
	material.shader = FIRE_SHADER
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("phase", phase)
	material.set_shader_parameter("progress", 0.0)
	material.set_shader_parameter("opacity", 0.0)
	line.material_override = material
	line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(line)
	return material

func _polyline_mesh(points: PackedVector2Array, width: float, z_offset: float) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var sampled: Array[Vector2] = []
	for i in points.size() - 1:
		var p0: Vector2 = points[maxi(i - 1, 0)]
		var p1: Vector2 = points[i]
		var p2: Vector2 = points[i + 1]
		var p3: Vector2 = points[mini(i + 2, points.size() - 1)]
		for step in 5:
			var t := float(step) / 5.0
			var t2 := t * t
			var t3 := t2 * t
			var point := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0*p0 - 5.0*p1 + 4.0*p2 - p3) * t2 + (-p0 + 3.0*p1 - 3.0*p2 + p3) * t3)
			sampled.append(point)
	sampled.append(points[points.size() - 1])
	for i in sampled.size():
		var tangent := sampled[mini(i + 1, sampled.size() - 1)] - sampled[maxi(i - 1, 0)]
		var side := Vector2(-tangent.y,tangent.x).normalized() * width
		var t := float(i) / float(sampled.size() - 1)
		vertices.append(Vector3(sampled[i].x - side.x,sampled[i].y - side.y,z_offset))
		vertices.append(Vector3(sampled[i].x + side.x,sampled[i].y + side.y,z_offset))
		uvs.append(Vector2(t,0.0))
		uvs.append(Vector2(t,1.0))
		if i < sampled.size() - 1:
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

func _cast_motes(target: Vector3, tint: Color, lane: int, delay: float) -> void:
	for i in 9:
		var mote_position := _source.lerp(target, float(i + 1) / 10.0) + Vector3(randf_range(-0.16,0.16), randf_range(-0.12,0.3), randf_range(-0.16,0.16))
		if i >= 5:
			mote_position = target + Vector3(randf_range(-0.5,0.5), randf_range(0.3,1.8), randf_range(-0.42,0.42))
		var mote := _glow(self, mote_position, tint, randf_range(0.32,0.48))
		mote.name = "FaeDrift_%d_%d" % [lane,i]
		mote.scale = Vector3.ONE * 0.42
		var travel := mote.create_tween().set_parallel(true)
		travel.tween_property(mote, "scale", Vector3.ONE * 1.15, 0.28).set_delay(delay + float(i) * 0.04).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		travel.tween_property(mote, "position", mote.position + Vector3(randf_range(-0.2,0.2), randf_range(0.3,0.7), randf_range(-0.08,0.12)), randf_range(0.62,0.95)).set_delay(delay + float(i) * 0.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		travel.tween_method(func(value: float): mote.material_override.set_shader_parameter("opacity", value), 0.8, 0.0, 0.9).set_delay(delay + 0.2)
		travel.chain().tween_callback(mote.queue_free)

func _leaf_mesh(size: Vector2) -> ArrayMesh:
	var vertices := PackedVector3Array([Vector3(0.0,size.y * 0.58,0.0),Vector3(-size.x * 0.5,0.0,0.0),Vector3(0.0,-size.y * 0.42,0.0),Vector3(size.x * 0.5,0.0,0.0)])
	var uvs := PackedVector2Array([Vector2(0.5,1.0),Vector2(0.0,0.5),Vector2(0.5,0.0),Vector2(1.0,0.5)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0,1,2,0,2,3])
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
	var camera := get_viewport().get_camera_3d()
	if camera:
		var viewer := (camera.global_position - at).normalized()
		node.basis = Basis.looking_at(-viewer, Vector3.UP)
	parent.add_child(node)
	return node
