extends Node3D
## A descending presentation-only sacred flame. No targeting or damage rules.
const SIGIL = preload("res://addons/seahill_vfx/shaders/cast_sigil.gdshader")
const RADIANCE = preload("res://addons/seahill_vfx/effects/sacred_flame/radiance.gdshader")
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/sacred_flame/sacred_flame_flipbook.webp")
var _target: Vector3
var _hit := true
static func spawn(parent: Node, target: Vector3, hit := true) -> Node3D:
	var effect := new()
	effect._target = target
	effect._hit = hit
	parent.add_child(effect)
	return effect
func _ready() -> void:
	name = "SacredFlame"
	global_position = _target
	var halo := MeshInstance3D.new()
	halo.name = "OverheadHalo"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.4, 1.4)
	halo.mesh = plane
	var mat := ShaderMaterial.new()
	mat.shader = SIGIL
	mat.set_shader_parameter("tint", Color(1.0, 0.78, 0.3))
	halo.material_override = mat
	add_child(halo)
	halo.position.y = 2.8
	halo.scale = Vector3.ONE * 0.15
	var timeline := create_tween()
	timeline.tween_property(halo, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	timeline.tween_callback(_strike)
	timeline.tween_method(func(v): mat.set_shader_parameter("phase", v), 0.0, 1.0, 0.8)
	timeline.tween_interval(0.5)
	timeline.tween_callback(queue_free)
func _strike() -> void:
	var beam := MeshInstance3D.new()
	beam.name = "DescendingFlame"
	var quad := QuadMesh.new()
	quad.size = Vector2(0.85, 2.8)
	beam.mesh = quad
	var material := ShaderMaterial.new()
	material.shader = RADIANCE
	beam.material_override = material
	var anchor := Node3D.new()
	anchor.name = "FlameAnchor"
	add_child(anchor)
	anchor.position.y = 2.8
	anchor.add_child(beam)
	beam.position.y = -1.4
	anchor.scale.y = 0.01
	var tween := anchor.create_tween()
	tween.tween_property(anchor, "scale:y", 1.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(func(): if _hit: _impact())
	tween.tween_interval(0.12)
	tween.tween_method(func(v): material.set_shader_parameter("opacity", v), 1.0, 0.0, 0.4)
func _impact() -> void:
	var impact := Node3D.new()
	impact.name = "RadiantImpact"
	add_child(impact)
	impact.position.y = 0.8
	var flash := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.4, 1.4)
	flash.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = GLOW
	mat.set_shader_parameter("tint", Color(1.0, 0.8, 0.4))
	flash.material_override = mat
	impact.add_child(flash)
	var fade := flash.create_tween()
	fade.tween_property(flash, "scale", Vector3.ONE * 1.3, 0.12)
	fade.tween_method(func(v): mat.set_shader_parameter("opacity", v), 1.0, 0.0, 0.42)
	var sacred_light := OmniLight3D.new()
	sacred_light.light_color = Color(1.0, 0.85, 0.42)
	sacred_light.light_energy = 4.2
	sacred_light.omni_range = 6.0
	impact.add_child(sacred_light)
	var light_tween := impact.create_tween()
	light_tween.tween_property(sacred_light, "light_energy", 0.0, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 0.92 + float(layer_i) * 0.12
		flip.delay = float(layer_i) * 0.04
		flip.effect_size = randf_range(3.6, 4.0) if layer_i == 0 else randf_range(3.9, 4.3)
		flip.intensity = 1.10 if layer_i == 0 else 0.62
		flip.tint = Color(1.0, 0.92, 0.68, 0.96) if layer_i == 0 else Color(1.0, 0.80, 0.40, 0.72)
		flip.roll_angle = randf_range(-0.04, 0.04)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.010 if layer_i == 0 else 0.018
		flip.edge_softness = 0.14
		flip.camera_offset = 0.44 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.06, 0.06), 0.85, randf_range(-0.06, 0.06))
		impact.add_child(flip)
	var motes := CPUParticles3D.new()
	motes.name = "RadiantEmbers"
	motes.amount = 32
	motes.lifetime = 0.8
	motes.one_shot = true
	motes.explosiveness = 0.9
	motes.direction = Vector3.UP
	motes.spread = 90.0
	motes.initial_velocity_min = 0.4
	motes.initial_velocity_max = 1.8
	motes.gravity = Vector3(0, 0.2, 0)
	var mesh := SphereMesh.new()
	mesh.radius = 0.035
	mesh.height = 0.07
	mesh.radial_segments = 5
	mesh.rings = 3
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.83, 0.44)
	glow.emission_enabled = true
	glow.emission = Color(1.0, 0.6, 0.18)
	mesh.material = glow
	motes.mesh = mesh
	impact.add_child(motes)
	motes.emitting = true
