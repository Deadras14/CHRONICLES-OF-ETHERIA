extends Node3D
## Visual pressure wave, with no target selection, damage or push logic.
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/thunderwave/thunderwave_flipbook.webp")
var _origin: Vector3
var _direction: Vector3
var _length: float

static func spawn(parent: Node, origin: Vector3, direction: Vector3, length: float) -> Node3D:
	var wave := new()
	wave._origin = origin
	wave._direction = Vector3(direction.x, 0, direction.z).normalized()
	if wave._direction.length_squared() < 0.01: wave._direction = Vector3.FORWARD
	wave._length = maxf(0.1, length)
	parent.add_child(wave)
	return wave

func _ready() -> void:
	name = "Thunderwave"
	global_position = _origin

	# Keep PressureRing_0 anchor advancing along _direction for directional smoke tests.
	var tracker := Node3D.new()
	tracker.name = "PressureRing_0"
	tracker.position = Vector3.UP * 0.85
	add_child(tracker)
	var track_tween := tracker.create_tween()
	track_tween.tween_property(tracker, "position", _direction * _length + Vector3.UP * 0.85, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var sparks := CPUParticles3D.new()
	sparks.name = "AirDebris"
	sparks.amount = 36
	sparks.lifetime = 0.7
	sparks.one_shot = true
	sparks.explosiveness = 0.85
	sparks.direction = (_direction + Vector3.UP * 0.1).normalized()
	sparks.spread = 36.0
	sparks.initial_velocity_min = _length * 0.8
	sparks.initial_velocity_max = _length * 1.6
	sparks.gravity = Vector3(0, -0.6, 0)
	var mesh := SphereMesh.new()
	mesh.radius = 0.027
	mesh.height = 0.054
	mesh.radial_segments = 5
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.55, 0.8, 1.0)
	mesh.material = mat
	sparks.mesh = mesh
	add_child(sparks)
	sparks.position.y = 0.35
	sparks.emitting = true

	var shockwave_root := Node3D.new()
	shockwave_root.name = "ShockwaveRoot"
	shockwave_root.position = _direction * (_length * 0.45) + Vector3.UP * 1.55
	add_child(shockwave_root)
	var surge := shockwave_root.create_tween()
	surge.tween_property(
		shockwave_root,
		"position",
		_direction * maxf(_length - 0.35, 0.2) + Vector3.UP * 1.55,
		0.28
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

	var wave_size := maxf(_length * 0.92, 3.6)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 0.95 + float(layer_i) * 0.12
		flip.delay = float(layer_i) * 0.04
		flip.effect_size = wave_size if layer_i == 0 else wave_size * 1.08
		flip.intensity = 1.05 if layer_i == 0 else 0.58
		flip.tint = Color(0.86, 0.96, 1.0, 0.95) if layer_i == 0 else Color(0.45, 0.85, 1.0, 0.72)
		flip.roll_angle = randf_range(-0.04, 0.04)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.008 if layer_i == 0 else 0.014
		flip.edge_softness = 0.16
		flip.camera_offset = 0.44 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.06, 0.06), 0.0, randf_range(-0.06, 0.06))
		shockwave_root.add_child(flip)

	var wave_light := OmniLight3D.new()
	wave_light.light_color = Color(0.45, 0.85, 1.0)
	wave_light.light_energy = 4.2
	wave_light.omni_range = maxf(_length * 1.3, 5.5)
	wave_light.position = Vector3(0.0, -0.45, 0.0)
	shockwave_root.add_child(wave_light)
	var light_tween := create_tween()
	light_tween.tween_property(wave_light, "light_energy", 0.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var cleanup := create_tween()
	cleanup.tween_interval(1.3)
	cleanup.tween_callback(queue_free)
