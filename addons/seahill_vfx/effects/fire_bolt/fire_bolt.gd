extends Node3D
## Visual-only Fire Bolt. Positions supplied to spawn() are world-space points.
## The caller resolves collision and damage; `hit` selects the impact visual.
const FLAME = preload("res://addons/seahill_vfx/effects/fire_bolt/flame.gdshader")
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/fire_bolt/fire_bolt_flipbook.webp")
const CHARGE := 0.28
const SPEED := 20.0
var _source: Vector3
var _destination: Vector3
var _hit := true
var _age := 0.0
var _flight := 0.4
var _impact_done := false
var _carrier: Node3D
var _charge_light: MeshInstance3D
var _sparks: CPUParticles3D

static func spawn(parent: Node, source: Vector3, destination: Vector3, hit := true) -> Node3D:
	var bolt := new()
	bolt._source = source
	bolt._destination = destination
	bolt._hit = hit
	bolt._flight = clampf(source.distance_to(destination) / SPEED, 0.15, 1.0)
	parent.add_child(bolt)
	bolt.global_position = source
	return bolt

func _ready() -> void:
	name = "FireBolt"
	_charge_light = _glow(self, 0.5, Color(1.0, 0.33, 0.04))
	_charge_light.name = "ChargeGlow"
	_charge_light.scale = Vector3.ONE * 0.05
	var hot := _glow(self, 0.17, Color(1.0, 0.82, 0.38))
	hot.name = "ChargeCore"
	var charge_tween := create_tween().set_parallel(true)
	charge_tween.tween_property(_charge_light, "scale", Vector3.ONE, CHARGE).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	charge_tween.tween_property(hot, "scale", Vector3.ONE * 1.5, CHARGE)
	_carrier = Node3D.new()
	_carrier.name = "Projectile"
	add_child(_carrier)
	_carrier.visible = false
	var orb := _glow(_carrier, 0.45, Color(1.0, 0.32, 0.02))
	orb.name = "ProjectileGlow"
	var core := _glow(_carrier, 0.18, Color(1.0, 0.84, 0.4))
	core.name = "HotCore"
	var dir := (_destination - _source).normalized()
	if dir.length_squared() < 0.001: dir = Vector3.FORWARD
	# Horizontal ribbon with its bright head at the projectile and taper behind it.
	var ribbon := MeshInstance3D.new()
	ribbon.name = "FlameRibbon"
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.7, 0.48)
	ribbon.mesh = plane
	var material := ShaderMaterial.new()
	material.shader = FLAME
	ribbon.material_override = material
	_carrier.add_child(ribbon)
	ribbon.position = -dir * 0.29
	ribbon.rotation.y = atan2(-dir.z, dir.x)
	_sparks = _particles(_carrier, 18, Color(1.0, 0.43, 0.08), 0.3, -dir * 1.5)
	_sparks.emitting = false
	var travel_light := OmniLight3D.new()
	travel_light.light_color = Color(1.0, 0.52, 0.14)
	travel_light.light_energy = 1.8
	travel_light.omni_range = 4.2
	_carrier.add_child(travel_light)

func _process(delta: float) -> void:
	_age += delta
	if _age < CHARGE: return
	_charge_light.visible = false
	var core := get_node_or_null("ChargeCore")
	if core: core.visible = false
	_carrier.visible = true
	if not _sparks.emitting and not _impact_done: _sparks.emitting = true
	var progress := clampf((_age - CHARGE) / _flight, 0.0, 1.0)
	_carrier.global_position = _source.lerp(_destination, progress)
	if progress >= 1.0 and not _impact_done:
		_impact_done = true
		_carrier.visible = false
		_sparks.emitting = false
		if _hit: _impact()
	if _age > CHARGE + _flight + 0.85: queue_free()

func _impact() -> void:
	var impact := Node3D.new()
	impact.name = "Impact"
	add_child(impact)
	impact.global_position = _destination
	var flash := _glow(impact, 0.75, Color(1.0, 0.47, 0.08))
	var inner := _glow(impact, 0.28, Color(1.0, 0.9, 0.55))
	var tween := impact.create_tween().set_parallel(true)
	tween.tween_property(flash, "scale", Vector3.ONE * 1.35, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(flash.material_override, "shader_parameter/opacity", 0.0, 0.32).set_delay(0.05)
	tween.tween_property(inner, "scale", Vector3.ZERO, 0.22)
	var impact_light := OmniLight3D.new()
	impact_light.light_color = Color(1.0, 0.54, 0.16)
	impact_light.light_energy = 3.8
	impact_light.omni_range = 5.5
	impact.add_child(impact_light)
	tween.tween_property(impact_light, "light_energy", 0.0, 0.48).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 0.62 + float(layer_i) * 0.10
		flip.delay = float(layer_i) * 0.04
		flip.effect_size = randf_range(2.0, 2.5) if layer_i == 0 else randf_range(2.3, 2.8)
		flip.intensity = 1.15 if layer_i == 0 else 0.65
		flip.tint = Color(1.0, 0.88, 0.62, 0.95) if layer_i == 0 else Color(1.0, 0.52, 0.16, 0.72)
		flip.roll_angle = randf_range(0.0, TAU)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.015 if layer_i == 0 else 0.022
		flip.edge_softness = 0.20
		flip.camera_offset = 0.42 if layer_i == 0 else -0.10
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.1, 0.1), randf_range(-0.08, 0.12), randf_range(-0.1, 0.1))
		impact.add_child(flip)
	var burst := _particles(impact, 50, Color(1.0, 0.42, 0.06), 0.6, Vector3.UP)
	burst.spread = 180.0
	burst.initial_velocity_min = 1.5
	burst.initial_velocity_max = 4.5

func _glow(parent: Node3D, radius: float, tint: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	node.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = GLOW
	mat.set_shader_parameter("tint", tint)
	mat.set_shader_parameter("opacity", 1.0)
	node.material_override = mat
	parent.add_child(node)
	return node

func _particles(parent: Node3D, amount: int, color: Color, life: float, direction: Vector3) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.local_coords = false
	p.one_shot = parent.name == "Impact"
	p.explosiveness = 0.95 if p.one_shot else 0.0
	p.direction = direction.normalized() if direction.length_squared() > 0.01 else Vector3.UP
	p.spread = 75.0
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0, -1.5, 0)
	p.scale_amount_min = 0.35
	p.scale_amount_max = 1.0
	var mesh := SphereMesh.new()
	mesh.radius = 0.035
	mesh.height = 0.07
	mesh.radial_segments = 5
	mesh.rings = 3
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mesh.material = mat
	p.mesh = mesh
	parent.add_child(p)
	p.emitting = true
	return p
