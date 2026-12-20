extends Node3D
## A presentation-only frost ray: caller supplies world points and hit result.
const Shared = preload("res://addons/seahill_vfx/seahill_effects_vfx.gd")
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/ray_of_frost/ray_of_frost_flipbook.webp")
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
	name = "RayOfFrost"
	global_position = _end
	var charge := _glow(self, _start - _end, 0.42, Color(0.35, 0.8, 1.0))
	charge.name = "Charge"
	charge.scale = Vector3.ONE * 0.08
	var tween := create_tween()
	tween.tween_property(charge, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_release)
	tween.tween_property(charge, "scale", Vector3.ZERO, 0.18)
	tween.tween_interval(1.35)
	tween.tween_callback(queue_free)

func _release() -> void:
	# Shared ray expects actor ground positions and supplies its own height offsets.
	Shared.ray(self, _start - Vector3.UP * 1.05, _end - Vector3.UP * 0.85, Color(0.5, 0.9, 1.0), 1, 0.12)
	var distance := _start.distance_to(_end)
	if distance > 0.01:
		var shaft := MeshInstance3D.new()
		shaft.name = "BrightBeam"
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.035
		cylinder.bottom_radius = 0.035
		cylinder.height = distance
		cylinder.radial_segments = 8
		shaft.mesh = cylinder
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color = Color(0.65, 0.95, 1.0)
		material.emission_enabled = true
		material.emission = Color(0.4, 0.85, 1.0)
		shaft.material_override = material
		add_child(shaft)
		shaft.global_position = (_start + _end) * 0.5
		shaft.quaternion = Quaternion(Vector3.UP, (_end - _start).normalized())
		var fade := shaft.create_tween()
		fade.tween_interval(0.18)
		fade.tween_property(material, "albedo_color:a", 0.0, 0.2)
	if _hit: _impact()

func _impact() -> void:
	var impact := Node3D.new()
	impact.name = "FrostImpact"
	add_child(impact)
	impact.position = (_start - _end).normalized() * 0.28
	var flash := _glow(impact, Vector3.ZERO, 0.65, Color(0.5, 0.9, 1.0))
	var flash_tween := flash.create_tween()
	flash_tween.tween_property(flash, "scale", Vector3.ONE * 1.5, 0.12)
	flash_tween.tween_property(flash, "scale", Vector3.ZERO, 0.3)
	var frost_light := OmniLight3D.new()
	frost_light.light_color = Color(0.45, 0.88, 1.0)
	frost_light.light_energy = 3.5
	frost_light.omni_range = 5.5
	impact.add_child(frost_light)
	var light_tween := impact.create_tween()
	light_tween.tween_property(frost_light, "light_energy", 0.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 0.80 + float(layer_i) * 0.12
		flip.delay = float(layer_i) * 0.04
		flip.effect_size = randf_range(2.2, 2.6) if layer_i == 0 else randf_range(2.5, 2.9)
		flip.intensity = 1.05 if layer_i == 0 else 0.58
		flip.tint = Color(0.85, 0.96, 1.0, 0.95) if layer_i == 0 else Color(0.45, 0.85, 1.0, 0.72)
		flip.roll_angle = randf_range(0.0, TAU)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.010 if layer_i == 0 else 0.016
		flip.edge_softness = 0.18
		flip.camera_offset = 0.42 if layer_i == 0 else -0.10
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.08, 0.08), randf_range(-0.06, 0.12), randf_range(-0.08, 0.08))
		impact.add_child(flip)
	# A compact plume of frost crystals and vapour breaks off the hit point.
	var ice := CPUParticles3D.new()
	ice.name = "IceDust"
	ice.amount = 60
	ice.lifetime = 0.8
	ice.one_shot = true
	ice.explosiveness = 0.94
	ice.spread = 140.0
	ice.direction = Vector3.UP
	ice.initial_velocity_min = 0.25
	ice.initial_velocity_max = 1.3
	ice.gravity = Vector3(0, -0.45, 0)
	ice.scale_amount_min = 0.35
	ice.scale_amount_max = 1.0
	var points := SphereMesh.new()
	points.radius = 0.025
	points.height = 0.05
	points.radial_segments = 5
	points.rings = 3
	var particle_material := StandardMaterial3D.new()
	particle_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	particle_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	particle_material.albedo_color = Color(0.7, 0.95, 1.0, 0.7)
	points.material = particle_material
	ice.mesh = points
	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.8, 0.98, 1, 0.9))
	gradient.set_color(1, Color(0.35, 0.7, 1, 0))
	ice.color_ramp = gradient
	impact.add_child(ice)
	ice.emitting = true
	# Subtle, soft haze rises as the cold disperses, separate from the flash.
	for i in 5:
		var offset := Vector3(randf_range(-0.28, 0.28), randf_range(-0.25, 0.18), randf_range(-0.15, 0.15))
		var mist := _glow(impact, offset, randf_range(0.18, 0.3), Color(0.25, 0.65, 1.0, 0.35))
		mist.name = "FrostMist_%d" % i
		mist.scale = Vector3.ONE * 0.35
		var drift := mist.create_tween().set_parallel(true)
		drift.tween_property(mist, "position", offset + Vector3(randf_range(-0.2, 0.2), randf_range(0.25, 0.55), 0), 0.9)
		drift.tween_property(mist, "scale", Vector3.ONE * 1.4, 0.9)
		drift.tween_method(func(value): mist.material_override.set_shader_parameter("opacity", value), 0.5, 0.0, 0.9)

func _glow(parent: Node3D, offset: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2.ONE * radius * 2.0
	node.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = GLOW
	mat.set_shader_parameter("tint", color)
	node.material_override = mat
	parent.add_child(node)
	node.position = offset
	return node
