extends Node3D
## Visual mist only: targeting, hit and poison mechanics belong to the caller.
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/poison_spray/poison_spray_flipbook.webp")
const CHARGE := 0.2
const TRAVEL := 0.4
var _start: Vector3
var _end: Vector3
var _hit := true
static func spawn(parent: Node, start: Vector3, end: Vector3, hit := true) -> Node3D:
	var effect := new()
	effect._start = start
	effect._end = end
	effect._hit = hit
	parent.add_child(effect)
	return effect
func _ready() -> void:
	name = "PoisonSpray"
	global_position = _start
	var charge := _cloud(12, 0.4, Vector3.UP, 0.08, 0.5, 0.22)
	charge.name = "ChargeMist"
	charge.emitting = true
	var timeline := create_tween()
	timeline.tween_interval(CHARGE)
	timeline.tween_callback(_release)
	timeline.tween_interval(TRAVEL)
	timeline.tween_callback(func(): if _hit: _impact())
	timeline.tween_interval(1.2)
	timeline.tween_callback(queue_free)
func _release() -> void:
	var distance := _start.distance_to(_end)
	var direction := (_end - _start).normalized()
	if direction.length_squared() < 0.01: direction = Vector3.FORWARD
	var spray := _cloud(55, 0.48, direction, distance / TRAVEL * 0.85, distance / TRAVEL * 0.98, 0.3)
	spray.name = "TravelMist"
	spray.spread = 2.5
	spray.gravity = Vector3.ZERO
	spray.emitting = true
func _impact() -> void:
	var impact := Node3D.new()
	impact.name = "PoisonImpact"
	add_child(impact)
	impact.global_position = _end + (_start - _end).normalized() * 0.25
	var cloud := _cloud(45, 0.95, Vector3.UP, 0.25, 1.1, 0.85, impact)
	cloud.name = "ImpactMist"
	cloud.spread = 110.0
	cloud.gravity = Vector3(0, 0.25, 0)
	cloud.emitting = true
	var poison_light := OmniLight3D.new()
	poison_light.light_color = Color(0.45, 0.95, 0.18)
	poison_light.light_energy = 3.2
	poison_light.omni_range = 5.5
	impact.add_child(poison_light)
	var light_tween := impact.create_tween()
	light_tween.tween_property(poison_light, "light_energy", 0.0, 0.78).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 0.92 + float(layer_i) * 0.14
		flip.delay = float(layer_i) * 0.05
		flip.effect_size = randf_range(2.4, 2.8) if layer_i == 0 else randf_range(2.8, 3.2)
		flip.intensity = 1.15 if layer_i == 0 else 0.68
		flip.tint = Color(0.88, 1.0, 0.78, 0.96) if layer_i == 0 else Color(0.55, 0.95, 0.35, 0.75)
		flip.roll_angle = randf_range(0.0, TAU)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.014 if layer_i == 0 else 0.022
		flip.edge_softness = 0.22
		flip.camera_offset = 0.44 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.10, 0.10), randf_range(-0.08, 0.14), randf_range(-0.10, 0.10))
		impact.add_child(flip)
func _cloud(amount: int, lifetime: float, direction: Vector3, speed_min: float, speed_max: float, size: float, parent: Node3D = self) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = true
	p.explosiveness = 0.9
	p.local_coords = false
	p.direction = direction
	p.spread = 50.0
	p.initial_velocity_min = speed_min
	p.initial_velocity_max = speed_max
	p.scale_amount_min = 0.55
	p.scale_amount_max = 1.3
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.65, 1.0, 0.18, 0.9))
	ramp.set_color(1, Color(0.22, 0.48, 0.08, 0.0))
	p.color_ramp = ramp
	var alpha := Gradient.new()
	alpha.set_color(0, Color(1, 1, 1, 0.95))
	alpha.set_color(1, Color(1, 1, 1, 0))
	var texture := GradientTexture2D.new()
	texture.gradient = alpha
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	texture.width = 64
	texture.height = 64
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.albedo_texture = texture
	material.vertex_color_use_as_albedo = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * size
	mesh.material = material
	p.mesh = mesh
	parent.add_child(p)
	p.emitting = false
	return p
