extends Node3D
## Presentation only: cone size and direction are supplied by the game.
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/burning_hands/burning_hands_flipbook.webp")
var _origin: Vector3
var _direction: Vector3
var _length: float
static func spawn(parent: Node, origin: Vector3, direction: Vector3, length: float) -> Node3D:
	var effect := new()
	effect._origin = origin
	effect._direction = Vector3(direction.x, 0.0, direction.z).normalized()
	if effect._direction.length_squared() < 0.01: effect._direction = Vector3.FORWARD
	effect._length = maxf(length, 0.1)
	parent.add_child(effect)
	return effect
func _ready() -> void:
	name = "BurningHands"
	global_position = _origin
	var cleanup := create_tween()
	cleanup.tween_interval(1.25)
	cleanup.tween_callback(queue_free)
	var embers := CPUParticles3D.new()
	embers.name = "Embers"
	embers.amount = 60
	embers.lifetime = 0.65
	embers.one_shot = true
	embers.explosiveness = 0.72
	embers.direction = (_direction + Vector3.UP * 0.15).normalized()
	embers.spread = 35.0
	embers.initial_velocity_min = _length * 0.8
	embers.initial_velocity_max = _length * 1.8
	embers.gravity = Vector3(0, 0.2, 0)
	var mesh := SphereMesh.new()
	mesh.radius = 0.035
	mesh.height = 0.07
	mesh.radial_segments = 5
	mesh.rings = 3
	var ember_mat := StandardMaterial3D.new()
	ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember_mat.albedo_color = Color(1.0, 0.47, 0.08)
	ember_mat.emission_enabled = true
	ember_mat.emission = Color(1.0, 0.28, 0.02)
	mesh.material = ember_mat
	embers.mesh = mesh
	add_child(embers)
	embers.position.y = 0.65
	embers.emitting = true

	var cone_pivot := Node3D.new()
	cone_pivot.name = "FlameFan"
	cone_pivot.position = Vector3(0.0, 0.82, 0.0)
	var z_axis := _direction.cross(Vector3.UP).normalized()
	if z_axis.length_squared() < 0.001:
		z_axis = Vector3.BACK
	cone_pivot.basis = Basis(_direction, Vector3.UP, z_axis)
	add_child(cone_pivot)

	var pitches := [-88.0, -80.0]
	for i in pitches.size():
		var cone := FlipbookVFX.new()
		cone.flipbook_texture = FLIPBOOK_TEX
		cone.cols = 8
		cone.rows = 8
		cone.duration = 1.05
		cone.delay = float(i) * 0.03
		cone.effect_size = _length * 1.15
		cone.intensity = 1.05 if i == 0 else 0.55
		cone.tint = Color(1.0, 0.86, 0.58, 0.94) if i == 0 else Color(1.0, 0.54, 0.16, 0.70)
		cone.seed = randf_range(0.0, 50.0)
		cone.distortion = 0.012 if i == 0 else 0.020
		cone.edge_softness = 0.16
		cone.billboard = false
		cone.auto_free = false
		cone.position = Vector3(_length * 0.50 + 0.35, float(i) * 0.22, 0.0)
		cone.rotation_degrees = Vector3(pitches[i], 0.0, -28.0)
		cone_pivot.add_child(cone)

	var cone_light := OmniLight3D.new()
	cone_light.light_color = Color(1.0, 0.50, 0.12)
	cone_light.light_energy = 3.8
	cone_light.omni_range = _length * 1.4
	cone_light.position = _direction * (_length * 0.45) + Vector3.UP * 0.9
	add_child(cone_light)
	var light_tween := create_tween()
	light_tween.tween_property(cone_light, "light_energy", 0.0, 0.95).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
