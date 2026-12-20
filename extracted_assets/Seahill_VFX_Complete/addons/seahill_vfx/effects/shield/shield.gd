extends Node3D
## Reactive arcane ward. Damage and reaction timing remain owned by the game.
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/shield/shield_flipbook.webp")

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
	name = "ShieldWard"
	global_position = _target
	var ward_light := OmniLight3D.new()
	ward_light.light_color = Color(0.32, 0.84, 1.0)
	ward_light.light_energy = 3.8 if _hit else 1.8
	ward_light.omni_range = 5.5
	ward_light.position = Vector3(0.0, 0.25, 0.0)
	add_child(ward_light)
	var light_tween := create_tween()
	light_tween.tween_property(ward_light, "light_energy", 0.0, 1.8 if _hit else 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = (1.9 if layer_i == 0 else 2.0) if _hit else (0.55 if layer_i == 0 else 0.62)
		flip.delay = 0.0 if layer_i == 0 else 0.03
		flip.effect_size = randf_range(3.05, 3.25) if layer_i == 0 else randf_range(3.25, 3.45)
		flip.intensity = (0.92 if layer_i == 0 else 0.38) if _hit else (0.55 if layer_i == 0 else 0.25)
		flip.tint = Color(0.78, 0.96, 1.0, 0.96) if layer_i == 0 else Color(0.36, 0.78, 1.0, 0.68)
		flip.roll_angle = randf_range(-0.02, 0.02)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.002 if layer_i == 0 else 0.005
		flip.edge_softness = 0.12
		flip.camera_offset = 0.44 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.03, 0.03), 0.25, randf_range(-0.03, 0.03))
		add_child(flip)
	var cleanup := create_tween()
	cleanup.tween_interval(2.2 if _hit else 0.75)
	cleanup.tween_callback(queue_free)
