extends RefCounted
## Presentation-only helpers. Positions are world coordinates; gameplay owns outcomes.
const Effects = preload("res://addons/seahill_vfx/seahill_effects_vfx.gd")
const HEALING_FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/healing/healing_flipbook.webp")

static func hit(parent: Node, at: Vector3, amount: int, critical := false) -> void:
	Effects.hit_impact(parent, at, critical)
	var damage_color := Color(1.0, 0.35, 0.25) if not critical else Color(1.0, 0.8, 0.2)
	var text_at := at + Vector3.UP * 1.8
	floating_text(parent, text_at, "-%d HP" % maxi(0, amount), damage_color, 0.78, 64)

static func heal(parent: Node, at: Vector3, amount: int) -> void:
	var text_at := at + Vector3.UP * 1.8
	var heal_color := Color(0.4, 1.0, 0.55)
	_healing_bloom(parent, at)
	floating_text(parent, text_at, "+%d HP" % maxi(0, amount), heal_color, 0.78, 64)

static func health(parent: Node, at: Vector3, current: int, maximum: int, color := Color(0.7, 0.9, 1.0)) -> void:
	if maximum <= 0:
		return
	floating_text(parent, at + Vector3.UP * 1.8, "HP %d / %d" % [clampi(current, 0, maximum), maximum], color, 0.95)

static func _healing_bloom(parent: Node, at: Vector3) -> void:
	var bloom := Node3D.new()
	bloom.name = "HealingFeedback"
	parent.add_child(bloom)
	bloom.global_position = at
	var camera := parent.get_viewport().get_camera_3d()
	var view := (camera.global_position - at).normalized() if camera else Vector3(0.0, 0.0, 1.0)
	var heal_light := OmniLight3D.new()
	heal_light.light_color = Color(0.54, 1.0, 0.66)
	heal_light.light_energy = 3.4
	heal_light.omni_range = 5.0
	heal_light.position = Vector3(0.0, 1.0, 0.0)
	bloom.add_child(heal_light)
	var light_tween := bloom.create_tween()
	light_tween.tween_property(heal_light, "light_energy", 0.0, 1.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = HEALING_FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 1.35 if layer_i == 0 else 1.45
		flip.delay = 0.0 if layer_i == 0 else 0.04
		flip.effect_size = randf_range(2.9, 3.05) if layer_i == 0 else randf_range(3.1, 3.25)
		flip.intensity = 0.85 if layer_i == 0 else 0.35
		flip.tint = Color(0.84, 1.0, 0.86, 0.96) if layer_i == 0 else Color(1.0, 0.92, 0.58, 0.68)
		flip.roll_angle = randf_range(-0.03, 0.03)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.003 if layer_i == 0 else 0.007
		flip.edge_softness = 0.14
		flip.camera_offset = 0.44 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		flip.position = Vector3(randf_range(-0.03, 0.03), 1.15, randf_range(-0.03, 0.03))
		bloom.add_child(flip)
	for i in 10:
		var mote := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = randf_range(0.022, 0.046)
		sphere.height = sphere.radius * 2.2
		sphere.radial_segments = 6
		sphere.rings = 3
		mote.mesh = sphere
		var tint := Color(1.0, 0.78, 0.35) if i % 3 == 0 else Color(0.46, 1.0, 0.6)
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = tint
		material.emission_enabled = true
		material.emission = tint
		material.emission_energy_multiplier = 2.2
		mote.material_override = material
		bloom.add_child(mote)
		var start := Vector3(randf_range(-0.32, 0.32), randf_range(0.52, 1.42), 0.0) + view * randf_range(0.31, 0.39)
		mote.position = start
		var lift := mote.create_tween().set_parallel(true)
		lift.tween_property(mote, "position", start + Vector3(randf_range(-0.28, 0.28), randf_range(0.48, 0.92), 0.0) + view * randf_range(-0.06, 0.06), randf_range(0.58, 0.92)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		lift.tween_property(mote, "scale", Vector3.ZERO, 0.5).set_delay(0.2)
	var cleanup := bloom.create_tween()
	cleanup.tween_interval(1.6)
	cleanup.tween_callback(bloom.queue_free)

static func floating_text(parent: Node, at: Vector3, text: String, color := Color.WHITE, duration := 0.9, font_size := 48) -> void:
	var label := Label3D.new()
	label.name = "VfxFloatingText"
	label.text = text
	label.modulate = color
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = font_size
	label.outline_size = 8
	label.pixel_size = 0.003
	parent.add_child(label)
	label.global_position = at
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "position", label.position + Vector3.UP * 0.6, maxf(duration, 0.1))
	tween.tween_property(label, "modulate:a", 0.0, maxf(duration, 0.1) * 0.45).set_delay(maxf(duration, 0.1) * 0.55)
	tween.chain().tween_callback(label.queue_free)

static func ground_burst(parent: Node, at: Vector3, radius: float, color := Color(0.3, 0.9, 0.75)) -> void:
	Effects.area_burst(parent, at, maxf(radius, 0.0), color)
