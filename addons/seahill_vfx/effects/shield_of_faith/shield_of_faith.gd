extends Node3D
## Sustained divine ward presentation. AC and concentration stay game-owned.
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/shield_of_faith/shield_of_faith_flipbook.webp")

var _target: Vector3
var _hit := true

static func spawn(parent: Node, target: Vector3, hit := true) -> Node3D:
	var effect := new()
	effect._target = target
	effect._hit = hit
	parent.add_child(effect)
	return effect

func _ready() -> void:
	name = "ShieldOfFaith"
	global_position = _target
	var camera := get_viewport().get_camera_3d()
	var facing := camera.global_position - _target if camera else Vector3(0.0, 0.0, 1.0)
	facing.y = 0.0
	if facing.length_squared() > 0.001:
		basis = Basis.looking_at(-facing.normalized(), Vector3.UP)
	if not _hit:
		var fizzle := _glow(Vector3(0.0, 0.1, 0.3), Color(1.0, 0.82, 0.42), 0.34)
		var miss := create_tween().set_parallel(true)
		miss.tween_property(fizzle, "scale", Vector3.ONE * 1.5, 0.32)
		miss.tween_method(func(value: float): fizzle.material_override.set_shader_parameter("opacity", value), 0.8, 0.0, 0.34)
		var cleanup_miss := create_tween()
		cleanup_miss.tween_interval(0.42)
		cleanup_miss.tween_callback(queue_free)
		return
	var ward_light := OmniLight3D.new()
	ward_light.light_color = Color(1.0, 0.86, 0.44)
	ward_light.light_energy = 3.8
	ward_light.omni_range = 5.5
	ward_light.position = Vector3(0.0, 0.25, 0.0)
	add_child(ward_light)
	var light_tween := create_tween()
	light_tween.tween_property(ward_light, "light_energy", 0.0, 1.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 1.85 if layer_i == 0 else 1.95
		flip.delay = 0.0 if layer_i == 0 else 0.04
		flip.effect_size = randf_range(3.1, 3.3) if layer_i == 0 else randf_range(3.3, 3.5)
		flip.intensity = 0.92 if layer_i == 0 else 0.38
		flip.tint = Color(1.0, 0.94, 0.78, 0.96) if layer_i == 0 else Color(1.0, 0.82, 0.38, 0.68)
		flip.roll_angle = randf_range(-0.02, 0.02)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.002 if layer_i == 0 else 0.005
		flip.edge_softness = 0.14
		flip.camera_offset = 0.44 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.03, 0.03), 0.35, randf_range(-0.03, 0.03))
		add_child(flip)
	_add_votive_motes()
	var cleanup := create_tween()
	cleanup.tween_interval(2.15)
	cleanup.tween_callback(queue_free)

func _add_votive_motes() -> void:
	for i in 13:
		var angle := randf_range(0.0, TAU)
		var mote := _glow(Vector3(cos(angle) * randf_range(0.38,0.72), randf_range(-0.72,0.72), randf_range(0.06,0.25)), Color(1.0, 0.74 + randf_range(0.0,0.2), 0.32), randf_range(0.045,0.085))
		mote.name = "VotiveMote_%d" % i
		var drift := mote.create_tween().set_parallel(true)
		drift.tween_property(mote, "position", mote.position + Vector3(randf_range(-0.16,0.16), randf_range(0.18,0.48), randf_range(-0.06,0.12)), randf_range(0.72,1.2)).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		drift.tween_property(mote, "scale", Vector3.ZERO, randf_range(0.48,0.78)).set_delay(randf_range(0.18,0.46))

func _glow(at: Vector3, tint: Color, radius: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius
	node.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = GLOW
	material.set_shader_parameter("tint", tint)
	node.material_override = material
	node.position = at
	add_child(node)
	return node
