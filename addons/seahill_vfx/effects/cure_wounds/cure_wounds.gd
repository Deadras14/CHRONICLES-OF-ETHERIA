extends Node3D
## Touch healing presentation. Health and status changes stay in game code.
const WISP = preload("res://addons/seahill_vfx/effects/healing_word/healing_wisp.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/cure_wounds/cure_wounds_flipbook.webp")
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
	name = "CureWounds"
	global_position = _target
	var camera := get_viewport().get_camera_3d()
	var toward_viewer := (camera.global_position - _target).normalized() if camera else Vector3(0.0, 0.0, 1.0)
	# Cure Wounds is a touch spell: keep its visual anchored to the target's
	# chest surface. The caster position is used for range/gameplay only; using
	# it to offset this point makes the healing appear suspended between actors.
	var touch := toward_viewer * 0.27 + Vector3.UP * 0.035
	if not _hit:
		var fizzle := _wisp(self, touch, Color(0.8, 0.72, 0.42), Vector2(0.36, 0.32), randf_range(0.0, 30.0))
		var fade := fizzle.create_tween().set_parallel(true)
		fade.tween_property(fizzle, "scale", Vector3(1.4, 1.5, 1.0), 0.28)
		fade.tween_method(func(value: float): fizzle.material_override.set_shader_parameter("opacity", value), 0.42, 0.0, 0.3)
		var cleanup := create_tween()
		cleanup.tween_interval(0.36)
		cleanup.tween_callback(queue_free)
		return
	_mend(touch)

func _mend(touch: Vector3) -> void:
	var heal_light := OmniLight3D.new()
	heal_light.light_color = Color(0.54, 1.0, 0.66)
	heal_light.light_energy = 3.8
	heal_light.omni_range = 5.5
	heal_light.position = Vector3(0.0, 0.2, 0.0)
	add_child(heal_light)
	var light_tween := create_tween()
	light_tween.tween_property(heal_light, "light_energy", 0.0, 1.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 1.65 if layer_i == 0 else 1.75
		flip.delay = 0.0 if layer_i == 0 else 0.04
		flip.effect_size = randf_range(2.95, 3.15) if layer_i == 0 else randf_range(3.15, 3.35)
		flip.intensity = 0.78 if layer_i == 0 else 0.32
		flip.tint = Color(0.84, 1.0, 0.86, 0.96) if layer_i == 0 else Color(1.0, 0.92, 0.58, 0.68)
		flip.roll_angle = randf_range(-0.03, 0.03)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.003 if layer_i == 0 else 0.008
		flip.edge_softness = 0.14
		flip.camera_offset = 0.44 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.04, 0.04), 0.15, randf_range(-0.04, 0.04))
		add_child(flip)
	# Loose healing embers lift from the ally and thin away.
	for i in 18:
		var mote := _mote(self, touch + Vector3(randf_range(-0.42, 0.42), randf_range(-0.22, 0.38), randf_range(-0.12, 0.14)), Color(1.0, 0.82, 0.42) if i % 3 else Color(0.58, 1.0, 0.64), randf_range(0.018, 0.052))
		var lift := mote.create_tween().set_parallel(true)
		lift.tween_property(mote, "position", mote.position + Vector3(randf_range(-0.22, 0.22), randf_range(0.72, 1.42), randf_range(-0.12, 0.12)), randf_range(0.68, 1.0)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		lift.tween_property(mote, "scale", Vector3.ZERO, randf_range(0.48, 0.72)).set_delay(randf_range(0.12, 0.3))
	var cleanup := create_tween()
	cleanup.tween_interval(1.85)
	cleanup.tween_callback(queue_free)

func _mote(parent: Node3D, at: Vector3, tint: Color, radius: float) -> MeshInstance3D:
	var shape := SphereMesh.new()
	shape.radius = radius
	shape.height = radius * 2.6
	shape.radial_segments = 6
	shape.rings = 3
	var node := MeshInstance3D.new()
	node.mesh = shape
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = tint
	material.emission_enabled = true
	material.emission = tint
	material.emission_energy_multiplier = 1.7
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node

func _wisp(parent: Node3D, at: Vector3, tint: Color, size: Vector2, seed: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	node.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = WISP
	material.set_shader_parameter("tint", tint)
	material.set_shader_parameter("seed", seed)
	material.set_shader_parameter("opacity", 0.42)
	node.material_override = material
	node.position = at
	parent.add_child(node)
	return node
