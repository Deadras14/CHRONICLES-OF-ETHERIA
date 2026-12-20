extends Node3D
## Fitted arcane armor presentation. AC and duration remain game-owned.
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/mage_armor/mage_armor_flipbook.webp")

var _target: Vector3

static func spawn(parent: Node, target: Vector3) -> Node3D:
	var effect := new()
	effect._target = target
	parent.add_child(effect)
	return effect

func _ready() -> void:
	name = "MageArmor"
	global_position = _target
	var camera := get_viewport().get_camera_3d()
	var viewer := camera.global_position - _target if camera else Vector3(0.0, 0.0, 1.0)
	viewer.y = 0.0
	if viewer.length_squared() > 0.001:
		basis = Basis.looking_at(-viewer.normalized(), Vector3.UP)
	var armor_light := OmniLight3D.new()
	armor_light.light_color = Color(0.32, 0.78, 1.0)
	armor_light.light_energy = 3.8
	armor_light.omni_range = 5.5
	armor_light.position = Vector3(0.0, 0.2, 0.0)
	add_child(armor_light)
	var light_tween := create_tween()
	light_tween.tween_property(armor_light, "light_energy", 0.0, 1.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 1.9 if layer_i == 0 else 2.0
		flip.delay = 0.0 if layer_i == 0 else 0.04
		flip.effect_size = randf_range(2.6, 2.8) if layer_i == 0 else randf_range(2.8, 3.0)
		flip.intensity = 0.96 if layer_i == 0 else 0.40
		flip.tint = Color(0.76, 0.94, 1.0, 0.96) if layer_i == 0 else Color(0.34, 0.72, 1.0, 0.68)
		flip.roll_angle = randf_range(-0.02, 0.02)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.002 if layer_i == 0 else 0.005
		flip.edge_softness = 0.14
		flip.camera_offset = 0.44 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.03, 0.03), 0.15, randf_range(-0.03, 0.03))
		add_child(flip)
	_add_arcane_glints()
	var resolve := create_tween()
	resolve.tween_interval(2.15)
	resolve.tween_callback(queue_free)

func _add_arcane_glints() -> void:
	for i in 9:
		var angle := TAU * float(i) / 9.0 + randf_range(-0.24, 0.24)
		var radius := randf_range(0.32, 0.58)
		var mote := MeshInstance3D.new()
		mote.name = "ArmorGlint_%d" % i
		var quad := QuadMesh.new()
		quad.size = Vector2(0.1, 0.1)
		mote.mesh = quad
		var material := ShaderMaterial.new()
		material.shader = GLOW
		material.set_shader_parameter("tint", Color(0.38, 0.76, 1.0))
		mote.material_override = material
		mote.position = Vector3(cos(angle) * radius, randf_range(-0.78, 0.76), 0.28)
		add_child(mote)
		var drift := mote.create_tween().set_parallel(true)
		drift.tween_property(mote, "position", mote.position + Vector3(randf_range(-0.08, 0.08), randf_range(0.24, 0.55), 0.0), 0.9 + randf_range(0.0, 0.5)).set_delay(randf_range(0.15, 0.65))
		drift.tween_property(mote, "scale", Vector3.ZERO, 0.45).set_delay(randf_range(0.45, 1.0))
