extends Node3D
## Melee radiant impact presentation. Attack and damage resolution stay game-owned.
const SMITE_SHADER = preload("res://addons/seahill_vfx/effects/divine_smite/smite_radiance.gdshader")
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/divine_smite/divine_smite_flipbook.webp")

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
	name = "DivineSmite"
	global_position = _target
	var camera := get_viewport().get_camera_3d()
	var view := (camera.global_position - _target).normalized() if camera else Vector3(0.0, 0.0, 1.0)
	var start := _source - _target
	var finish := view * 0.18
	if not _hit:
		var fizzle := _glow(self, start, Color(1.0, 0.86, 0.5), 0.2)
		var fade := fizzle.create_tween().set_parallel(true)
		fade.tween_property(fizzle, "scale", Vector3.ONE * 1.4, 0.22)
		fade.tween_method(func(value: float): fizzle.material_override.set_shader_parameter("opacity", value), 0.72, 0.0, 0.26)
		var miss_cleanup := create_tween()
		miss_cleanup.tween_interval(0.3)
		miss_cleanup.tween_callback(queue_free)
		return
	var bend := start.lerp(finish, 0.58) + Vector3.UP * 0.08
	var conduits: Array[ShaderMaterial] = []
	for i in 2:
		var conduit := MeshInstance3D.new()
		conduit.name = "BladeConduit_%d" % i
		var offset := Vector3(0.0, (float(i) - 0.5) * 0.06, 0.0)
		conduit.mesh = _ribbon_mesh(start + offset, bend + offset, finish + offset, 0.035 if i == 0 else 0.018, i)
		var material := ShaderMaterial.new()
		material.shader = SMITE_SHADER
		material.set_shader_parameter("tint", Color(1.0, 0.73, 0.25) if i == 0 else Color(1.0, 0.95, 0.68))
		material.set_shader_parameter("phase", float(i) * 1.8)
		material.set_shader_parameter("progress", 0.0)
		material.set_shader_parameter("opacity", 0.0)
		conduit.material_override = material
		conduit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(conduit)
		conduits.append(material)
	var blade_spark := _glow(self, start, Color(1.0, 0.81, 0.34), 0.25)
	blade_spark.name = "BladeSpark"
	var charge := create_tween()
	charge.tween_method(func(progress: float):
		blade_spark.position = start.lerp(bend, progress).lerp(bend.lerp(finish, progress), progress)
		for material in conduits:
			material.set_shader_parameter("progress", progress)
			material.set_shader_parameter("opacity", 0.95)
	, 0.0, 1.0, clampf(start.length() * 0.15, 0.16, 0.3)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	charge.tween_callback(func(): _detonate(finish, start, view, blade_spark))
	charge.tween_interval(1.25)
	charge.tween_interval(0.42)
	charge.tween_callback(queue_free)

func _detonate(at: Vector3, _incoming: Vector3, view: Vector3, blade_spark: MeshInstance3D) -> void:
	blade_spark.queue_free()
	# The sword-bound traces should merge into the impact, not linger as two
	# narrow after-spikes beside the broader radiant flare.
	for child in get_children():
		if child is MeshInstance3D and child.name.begins_with("BladeConduit_"):
			child.queue_free()
	var smite_light := OmniLight3D.new()
	smite_light.light_color = Color(1.0, 0.9, 0.55)
	smite_light.light_energy = 5.5
	smite_light.omni_range = 6.5
	smite_light.position = Vector3(0.0, 0.3, 0.0)
	add_child(smite_light)
	var light_tween := create_tween()
	light_tween.tween_property(smite_light, "light_energy", 0.0, 1.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 1.55 if layer_i == 0 else 1.65
		flip.delay = 0.0 if layer_i == 0 else 0.03
		flip.effect_size = randf_range(3.5, 3.7) if layer_i == 0 else randf_range(3.7, 3.9)
		flip.intensity = 0.96 if layer_i == 0 else 0.42
		flip.tint = Color(1.0, 0.96, 0.82, 0.98) if layer_i == 0 else Color(1.0, 0.82, 0.36, 0.70)
		flip.roll_angle = randf_range(-0.02, 0.02)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.002 if layer_i == 0 else 0.006
		flip.edge_softness = 0.14
		flip.camera_offset = 0.44 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.03, 0.03), 0.55, randf_range(-0.03, 0.03))
		add_child(flip)
	var impact := Node3D.new()
	impact.name = "RadiantImpact"
	impact.position = at
	add_child(impact)
	var screen_right := Vector3.UP.cross(view).normalized()
	if screen_right.length_squared() < 0.001:
		screen_right = Vector3.RIGHT
	var screen_up := view.cross(screen_right).normalized()
	# Angular refractive fragments make the hit feel forceful.
	for i in 13:
		var shard := MeshInstance3D.new()
		shard.name = "SmiteFragment_%02d" % i
		var prism := PrismMesh.new()
		prism.size = Vector3(randf_range(0.025,0.06), randf_range(0.07,0.16), 0.025)
		shard.mesh = prism
		var tint := Color(1.0, 0.85, 0.48, 0.9) if i % 3 else Color(1.0, 0.98, 0.78, 0.92)
		var shard_mat := StandardMaterial3D.new()
		shard_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		shard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		shard_mat.albedo_color = tint
		shard_mat.emission_enabled = true
		shard_mat.emission = tint
		shard_mat.emission_energy_multiplier = 1.8
		shard.material_override = shard_mat
		shard.position = Vector3(randf_range(-0.14,0.14), randf_range(-0.12,0.12), randf_range(0.02,0.16))
		impact.add_child(shard)
		var travel := (screen_right * randf_range(-1.0,1.0) + screen_up * randf_range(-0.65,0.95) + view * randf_range(-0.1,0.25)).normalized() * randf_range(0.35,0.95)
		var fragment := shard.create_tween().set_parallel(true)
		fragment.tween_property(shard, "position", shard.position + travel, randf_range(0.32,0.58)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		fragment.tween_property(shard, "rotation", Vector3(randf_range(-4.0,4.0),randf_range(-4.0,4.0),randf_range(-4.0,4.0)), 0.48)
		fragment.tween_property(shard, "scale", Vector3.ZERO, 0.38).set_delay(0.08)

func _ribbon_mesh(start: Vector3, bend: Vector3, finish: Vector3, width: float, lane: int) -> ArrayMesh:
	var segments := 36
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var camera := get_viewport().get_camera_3d()
	var view := (camera.global_position - _target).normalized() if camera else Vector3(0.0,0.0,1.0)
	for i in segments + 1:
		var t := float(i) / segments
		var center := start.lerp(bend,t).lerp(bend.lerp(finish,t),t)
		var tangent := (bend - start).lerp(finish - bend,t).normalized()
		var side := tangent.cross(view).normalized()
		if side.length_squared() < 0.001:
			side = Vector3.UP
		center += side * sin(t * TAU * 1.2 + float(lane) * 2.1) * 0.028
		var taper := 0.12 + 0.88 * pow(sin(PI * t), 0.72)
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
