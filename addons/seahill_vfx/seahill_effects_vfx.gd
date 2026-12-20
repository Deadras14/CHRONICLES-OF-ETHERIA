extends RefCounted
## Reusable Compatibility-renderer-safe spell delivery visuals.
const ARROW_FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/arrow/arrow_flipbook.webp")
const DAMAGE_FLIPBOOK_TEX = preload("res://addons/seahill_vfx/effects/damage/damage_flipbook.webp")
static var _mote_texture: Texture2D

## Short actor-side cue that establishes the caster's visual identity.
static func cast_cue(parent: Node, at: Vector3, source_style := "wizard", accent := Color(0.45, 0.8, 1.0)) -> void:
	if source_style == "sorcerer":
		sorcerer_crystal_source(parent, at)
		return
	var style_color := _source_color(source_style)
	var cue := Node3D.new()
	cue.name = "CastCue_%s" % source_style.capitalize()
	parent.add_child(cue)
	cue.global_position = at + Vector3(0.0, 1.15, 0.0)
	var core := MeshInstance3D.new()
	var core_mesh := BoxMesh.new()
	core_mesh.size = Vector3(0.16, 0.16, 0.16)
	core.mesh = core_mesh
	core.material_override = _glow_material(accent.lerp(style_color, 0.28), 0.95)
	core.rotation = Vector3(PI / 4.0, PI / 4.0, 0.0)
	core.scale = Vector3.ONE * 0.35
	cue.add_child(core)
	var core_tween := core.create_tween()
	core_tween.set_parallel(true)
	core_tween.tween_property(core, "scale", Vector3.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	core_tween.tween_property(core, "rotation:y", core.rotation.y + TAU * 0.5, 0.36)
	core_tween.tween_property(core, "scale", Vector3.ONE * 0.05, 0.16).set_delay(0.22)
	if source_style == "warlock":
		for i in 4:
			var rune := MeshInstance3D.new()
			var rune_mesh := BoxMesh.new()
			rune_mesh.size = Vector3(0.07, 0.07, 0.07)
			rune.mesh = rune_mesh
			rune.material_override = _glow_material(style_color, 0.9)
			var angle := TAU * float(i) / 4.0
			rune.position = Vector3(cos(angle), 0.0, sin(angle)) * 0.3
			rune.rotation.y = angle
			cue.add_child(rune)
			var rune_tween := rune.create_tween()
			rune_tween.set_parallel(true)
			rune_tween.tween_property(rune, "position:y", 0.18 if i % 2 == 0 else -0.18, 0.28)
			rune_tween.tween_property(rune, "scale", Vector3.ZERO, 0.16).set_delay(0.2)
	elif source_style == "sorcerer":
		for i in 7:
			var angle := TAU * float(i) / 7.0 + randf_range(-0.2, 0.2)
			var finish := Vector3(cos(angle), randf_range(0.2, 0.8), sin(angle)) * randf_range(0.3, 0.58)
			_moving_spark(cue, Vector3.ZERO, finish, Color(1.0, randf_range(0.35, 0.72), 0.12), 0.0, 0.34, 0.06)
	else:
		for i in 4:
			var angle := TAU * float(i) / 4.0
			var finish := Vector3(cos(angle), 0.15, sin(angle)) * 0.48
			_moving_spark(cue, Vector3.ZERO, finish, accent.lightened(0.25), 0.0, 0.3, 0.05)
	var cleanup := cue.create_tween()
	cleanup.tween_interval(0.48)
	cleanup.tween_callback(cue.queue_free)

static func _source_color(source_style: String) -> Color:
	match source_style:
		"sorcerer": return Color(1.0, 0.45, 0.12)
		"warlock": return Color(0.28, 1.0, 0.56)
		_: return Color(0.34, 0.68, 1.0)

static func _glow_material(color: Color, alpha: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_color = Color(color, alpha)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.1
	return material

static func ray(parent: Node, origin: Vector3, destination: Vector3, color: Color, darts := 1,
		hold_seconds := 0.35, source_style := "wizard") -> void:
	var count := maxi(1, darts)
	var aim := destination + Vector3(0, 0.85, 0) - (origin + Vector3(0, 1.05, 0))
	var forward := aim.normalized()
	var side := forward.cross(Vector3.UP).normalized()
	if side.length_squared() < 0.01:
		side = Vector3.RIGHT
	var up := side.cross(forward).normalized()
	for i in count:
		var offset := Vector3.ZERO
		if count > 1:
			var angle := TAU * float(i) / count
			offset = (side * cos(angle) + up * sin(angle)) * 0.085
		var start := origin + Vector3(0, 1.05, 0) + offset
		var finish := destination + Vector3(0, 0.85, 0)
		var length := start.distance_to(finish)
		if length < 0.05: continue
		var ray := Node3D.new()
		ray.name = "DirectedRay"
		parent.add_child(ray)
		# Keep the shaft between caster and target; the flare travels inside it.
		ray.global_position = start.lerp(finish, 0.5)
		ray.look_at(finish, Vector3.FORWARD if absf((finish - start).normalized().dot(Vector3.UP)) > 0.99 else Vector3.UP)
		var style_width := 1.28 if source_style == "sorcerer" else 0.82 if source_style == "warlock" else 1.0
		var outer := _ray_layer(ray, length, color, (0.14 if count == 1 else 0.095) * style_width, 0.28, 0.0)
		var filament := _ray_layer(ray, length, color.lightened(0.12), (0.065 if count == 1 else 0.042) * style_width, 0.76, 1.0)
		var core := _ray_layer(ray, length, color.lightened(0.7), 0.022 if count == 1 else 0.016, 0.92, 0.0)
		_ray_style_motifs(ray, length, color, source_style)
		var travel_time := clampf(length / 24.0, 0.14, 0.32)
		var tween := ray.create_tween()
		tween.set_parallel(true)
		for material in [outer, filament, core]:
			tween.tween_property(material, "shader_parameter/progress", 1.0, travel_time) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.set_parallel(false)
		tween.tween_interval(maxf(0.0, hold_seconds))
		tween.set_parallel(true)
		for material in [outer, filament, core]:
			tween.tween_property(material, "shader_parameter/opacity", 0.0, 0.18)
		tween.set_parallel(false)
		tween.tween_callback(ray.queue_free)

static func _ray_layer(parent: Node3D, length: float, color: Color, radius: float, alpha: float, sheath: float) -> ShaderMaterial:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.025
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 12
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	visual.rotation.x = -PI / 2.0
	visual.scale.y = 1.0
	visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = _load_shader("spell_ray.gdshader")
	material.set_shader_parameter("spell_color", color)
	material.set_shader_parameter("opacity", alpha)
	material.set_shader_parameter("sheath", sheath)
	material.set_shader_parameter("progress", 0.0)
	visual.material_override = material
	parent.add_child(visual)
	return material

static func _ray_style_motifs(parent: Node3D, length: float, element_color: Color, source_style: String) -> void:
	var style_color := _source_color(source_style)
	var accent := element_color.lerp(style_color, 0.24)
	if source_style == "sorcerer":
		# Broken ember-like fragments make innate magic feel fast and irregular.
		for i in 8:
			var t := float(i) / 8.0
			var z := length * 0.42 - length * 0.84 * t
			var start := Vector3(randf_range(-0.08, 0.08), randf_range(-0.08, 0.08), z)
			var finish := start + Vector3(randf_range(-0.1, 0.1), randf_range(-0.1, 0.1), -0.18)
			_moving_spark(parent, start, finish, accent, t * 0.18, 0.3, 0.05)
	elif source_style == "warlock":
		# A few small jade facets travel with the pact beam.
		for i in 5:
			var facet := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			mesh.size = Vector3(0.075, 0.075, 0.075)
			facet.mesh = mesh
			facet.material_override = _glow_material(accent, 0.82)
			var t := float(i + 1) / 6.0
			facet.position = Vector3(0.0, 0.0, length * 0.42 - length * 0.84 * t)
			facet.rotation = Vector3(0.5, t * TAU, 0.4)
			parent.add_child(facet)
			var tween := facet.create_tween()
			tween.set_parallel(true)
			tween.tween_property(facet, "rotation:z", facet.rotation.z + PI, 0.34)
			tween.tween_property(facet, "scale", Vector3.ZERO, 0.24).set_delay(0.13)
	else:
		# Clean cyan sparks mark the wizard's measured line of force.
		for i in 3:
			var z := length * 0.28 - length * 0.28 * float(i)
			_moving_spark(parent, Vector3(0.0, 0.0, z), Vector3(0.0, 0.08, z - 0.12),
				accent.lightened(0.2), float(i) * 0.06, 0.24, 0.045)

static func area_burst(parent: Node, center: Vector3, radius: float, color: Color,
		source_style := "wizard") -> void:
	var bloom := Node3D.new()
	bloom.name = "AreaBurst_%s" % source_style.capitalize()
	parent.add_child(bloom)
	bloom.global_position = center
	var count := 44 if source_style == "sorcerer" else 28 if source_style == "warlock" else 36
	for i in count:
		var angle := randf_range(0.0, TAU)
		var distance := randf_range(radius * 0.2, radius)
		var start := Vector3(cos(angle) * 0.12, randf_range(0.3, 1.2), sin(angle) * 0.12)
		var lift := randf_range(0.1, 1.8) if source_style != "sorcerer" else randf_range(0.2, 2.1)
		var finish := Vector3(cos(angle) * distance, lift, sin(angle) * distance)
		_moving_spark(bloom, start, finish, color.lightened(randf_range(0.1, 0.45)),
			randf_range(0.0, 0.14), randf_range(0.42, 0.72), randf_range(0.05, 0.12))
	if source_style == "warlock":
		for i in 4:
			var angle := TAU * float(i) / 4.0
			var from := Vector3(cos(angle) * radius * 0.25, 0.35, sin(angle) * radius * 0.25)
			var to := Vector3(cos(angle) * radius, 0.35, sin(angle) * radius)
			_moving_spark(bloom, from, to, _source_color(source_style), 0.0, 0.52, 0.045)
	var cleanup := bloom.create_tween()
	cleanup.tween_interval(1.35)
	cleanup.tween_callback(bloom.queue_free)


## A bard's spell carries its melody forward as rising, glowing notes.
static func bard_notes(parent: Node, origin: Vector3, destination: Vector3, color: Color, texture: Texture2D) -> void:
	if texture == null:
		return
	var direction := destination - origin
	direction.y = 0.0
	direction = direction.normalized() if direction.length_squared() > 0.01 else Vector3.FORWARD
	var side := Vector3(-direction.z, 0.0, direction.x)
	var flourish := Node3D.new()
	flourish.name = "BardSpellNotes"
	parent.add_child(flourish)
	flourish.global_position = origin + Vector3(0.0, 0.85, 0.0)
	for i in 4:
		var note := Sprite3D.new()
		note.texture = texture
		note.pixel_size = 0.006
		note.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		note.no_depth_test = true
		note.shaded = false
		note.render_priority = 3
		note.modulate = Color(color.lightened(0.2 + 0.12 * i), 0.0)
		note.scale = Vector3.ONE * 0.45
		note.position = side * (0.12 * (i % 2))
		note.rotation.z = -0.18 + 0.12 * i
		flourish.add_child(note)
		var travel := direction * (0.45 + 0.3 * i) + side * (0.24 * sin(float(i) * 1.4)) + Vector3(0.0, 0.65 + 0.18 * i, 0.0)
		var tween := note.create_tween()
		tween.set_parallel(true)
		tween.tween_property(note, "position", note.position + travel, 0.8).set_delay(0.08 * i).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(note, "scale", Vector3.ONE * (0.85 + 0.12 * i), 0.8).set_delay(0.08 * i).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(note, "modulate:a", 0.9, 0.12).set_delay(0.08 * i)
		tween.tween_property(note, "modulate:a", 0.0, 0.42).set_delay(0.38 + 0.08 * i)
		tween.set_parallel(false)
		tween.tween_callback(note.queue_free)
	var cleanup := flourish.create_tween()
	cleanup.tween_interval(1.4)
	cleanup.tween_callback(flourish.queue_free)

static func area_cube(parent: Node, origin: Vector3, direction: Vector3, length: float, color: Color,
		delivery_style := "caster_wave", source_style := "wizard") -> void:
	var dir := Vector3(direction.x, 0, direction.z).normalized()
	if dir.length_squared() < 0.01: dir = Vector3.FORWARD
	var side := Vector3(-dir.z, 0, dir.x)
	var half_width := length * 0.5
	var area := Node3D.new()
	parent.add_child(area)
	area.global_position = origin
	if delivery_style == "skyfall_motes":
		var count := 46 if source_style == "sorcerer" else 34
		for i in count:
			var x := randf_range(-half_width, half_width)
			var z := randf_range(0.0, length)
			var start := side * x + dir * z + Vector3(0.0, length + randf_range(0.4, 1.8), 0.0)
			var finish := side * x + dir * z + Vector3(0.0, randf_range(0.05, 0.45), 0.0)
			_moving_spark(area, start, finish, color.lightened(randf_range(0.15, 0.5)),
				randf_range(0.0, 0.25), randf_range(0.65, 1.0), randf_range(0.045, 0.095))
	else:
		# A pressure wave races away from its source; scattered motes suggest
		# the cube's reach without drawing its walls or corners.
		for i in 34:
			var x := randf_range(-half_width, half_width)
			var y := randf_range(0.15, minf(length, 2.4))
			var start := side * x + dir * randf_range(0.0, 0.35) + Vector3(0.0, y, 0.0)
			var finish := side * (x * randf_range(0.7, 1.15)) + dir * randf_range(length * 0.7, length) + Vector3(0.0, y + randf_range(-0.2, 0.35), 0.0)
			_moving_spark(area, start, finish, color.lightened(randf_range(0.05, 0.35)),
				randf_range(0.0, 0.16), randf_range(0.42, 0.68), randf_range(0.055, 0.12))
	var cleanup := area.create_tween()
	cleanup.tween_interval(1.6)
	cleanup.tween_callback(area.queue_free)

static func cone(parent: Node, origin: Vector3, direction: Vector3, length: float, color: Color,
		delivery_style := "caster_surge", source_style := "wizard") -> void:
	var dir := Vector3(direction.x, 0, direction.z).normalized()
	if dir.length_squared() < 0.01: dir = Vector3.FORWARD
	var side := Vector3(-dir.z, 0, dir.x)
	var area := Node3D.new()
	parent.add_child(area)
	area.global_position = origin
	# Flame motes stream out from the caster and spread with the cone instead
	# of tracing its exact wedge boundary.
	var spread_ratio := 0.95 if source_style == "sorcerer" else 0.68 if source_style == "warlock" else 0.82 if delivery_style == "caster_surge" else 0.58
	var source_height := 0.75 if delivery_style == "caster_surge" else 0.25
	for i in 42:
		var distance := randf_range(length * 0.2, length)
		var spread := randf_range(-distance * spread_ratio, distance * spread_ratio)
		var start := Vector3(0.0, randf_range(source_height - 0.2, source_height + 0.3), 0.0)
		var finish := dir * distance + side * spread + Vector3(0.0, randf_range(0.08, 0.8), 0.0)
		_moving_spark(area, start, finish, color.lightened(randf_range(0.1, 0.45)),
			randf_range(0.0, 0.2), randf_range(0.38, 0.7), randf_range(0.05, 0.13))
	var cleanup := area.create_tween()
	cleanup.tween_interval(1.5)
	cleanup.tween_callback(area.queue_free)

## Sends a small stylized arrow or crossbow bolt from the attacker to the target.
static func projectile(parent: Node, origin: Vector3, destination: Vector3, kind := "arrow", travel_seconds := 0.3) -> void:
	var shot := Node3D.new()
	shot.name = "ArrowFlight" if kind == "arrow" else "BoltFlight"
	parent.add_child(shot)
	var start := origin + Vector3(0.0, 1.15, 0.0)
	var finish := destination + Vector3(0.0, 0.9, 0.0)
	shot.global_position = start
	if start.distance_squared_to(finish) < 0.001:
		shot.queue_free()
		return
	shot.look_at(finish, Vector3.UP)
	var wood := _projectile_material(Color(0.48, 0.27, 0.13))
	var metal := _projectile_material(Color(0.72, 0.78, 0.8))
	var shaft := MeshInstance3D.new()
	var shaft_mesh := CylinderMesh.new()
	shaft_mesh.top_radius = 0.012
	shaft_mesh.bottom_radius = 0.018
	shaft_mesh.height = 0.62 if kind == "arrow" else 0.36
	shaft_mesh.radial_segments = 6
	shaft.mesh = shaft_mesh
	shaft.material_override = wood
	shaft.rotation.x = -PI / 2.0
	shaft.position.z = -shaft_mesh.height * 0.5
	shot.add_child(shaft)
	var tip := MeshInstance3D.new()
	var tip_mesh := CylinderMesh.new()
	tip_mesh.top_radius = 0.0
	tip_mesh.bottom_radius = 0.055 if kind == "arrow" else 0.075
	tip_mesh.height = 0.16
	tip_mesh.radial_segments = 5
	tip.mesh = tip_mesh
	tip.material_override = metal
	tip.rotation.x = -PI / 2.0
	tip.position.z = -(shaft_mesh.height + 0.08)
	shot.add_child(tip)
	if kind == "arrow":
		for side in [-1.0, 1.0]:
			var feather := MeshInstance3D.new()
			var feather_mesh := BoxMesh.new()
			feather_mesh.size = Vector3(0.09, 0.012, 0.13)
			feather.mesh = feather_mesh
			feather.material_override = _projectile_material(Color(0.72, 0.66, 0.48))
			feather.position = Vector3(side * 0.025, 0.0, 0.02)
			shot.add_child(feather)
		var shot_light := OmniLight3D.new()
		shot_light.light_color = Color(0.76, 0.94, 1.0)
		shot_light.light_energy = 2.8
		shot_light.omni_range = 4.2
		shot.add_child(shot_light)
		var streak := Node3D.new()
		streak.name = "ArrowStreak"
		parent.add_child(streak)
		streak.global_position = start.lerp(finish, 0.5)
		var axis := (finish - start).normalized()
		var z_axis := axis.cross(Vector3.UP).normalized()
		if z_axis.length_squared() < 0.001:
			z_axis = Vector3.BACK
		var up_axis := z_axis.cross(axis).normalized()
		streak.basis = Basis(axis, up_axis, z_axis)
		var streak_duration := maxf(0.55, travel_seconds + 0.15)
		var streak_size := maxf(start.distance_to(finish) * 1.15, 2.4)
		var pitches := [0.0, -65.0]
		for i in pitches.size():
			var flip := FlipbookVFX.new()
			flip.flipbook_texture = ARROW_FLIPBOOK_TEX
			flip.cols = 8
			flip.rows = 8
			flip.duration = streak_duration
			flip.effect_size = streak_size
			flip.intensity = 1.05 if i == 0 else 0.50
			flip.tint = Color(0.88, 0.97, 1.0, 0.98) if i == 0 else Color(0.58, 0.88, 1.0, 0.70)
			flip.seed = randf_range(0.0, 50.0)
			flip.distortion = 0.002 if i == 0 else 0.005
			flip.edge_softness = 0.10
			flip.billboard = false
			flip.auto_free = false
			flip.rotation_degrees = Vector3(pitches[i], 0.0, -28.0)
			streak.add_child(flip)
		var streak_cleanup := streak.create_tween()
		streak_cleanup.tween_interval(streak_duration + 0.05)
		streak_cleanup.tween_callback(streak.queue_free)
	var flight := shot.create_tween()
	flight.tween_property(shot, "global_position", finish, maxf(0.08, travel_seconds)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	flight.tween_callback(shot.queue_free)

static func _projectile_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.metallic = 0.28
	material.roughness = 0.55
	return material

## A restrained, non-magical contact spark for weapon strikes and projectiles.
static func hit_impact(parent: Node, at: Vector3, critical := false) -> void:
	var burst := Node3D.new()
	burst.name = "WeaponHitImpact"
	parent.add_child(burst)
	burst.global_position = at + Vector3(0.0, 0.92, 0.0)
	var hit_light := OmniLight3D.new()
	hit_light.light_color = Color(1.0, 0.52, 0.22) if critical else Color(1.0, 0.38, 0.18)
	hit_light.light_energy = 4.2 if critical else 3.0
	hit_light.omni_range = 4.8
	burst.add_child(hit_light)
	var light_fade := burst.create_tween()
	light_fade.tween_property(hit_light, "light_energy", 0.0, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	for layer_i in 2:
		var flip := FlipbookVFX.new()
		flip.flipbook_texture = DAMAGE_FLIPBOOK_TEX
		flip.cols = 8
		flip.rows = 8
		flip.duration = 0.72 if layer_i == 0 else 0.80
		flip.delay = 0.0 if layer_i == 0 else 0.02
		flip.effect_size = randf_range(2.6, 2.95) if critical else randf_range(2.1, 2.45)
		flip.intensity = 1.05 if layer_i == 0 else 0.45
		flip.tint = Color(1.0, 0.88, 0.72, 0.98) if layer_i == 0 else Color(1.0, 0.42, 0.18, 0.72)
		flip.roll_angle = randf_range(0.0, TAU)
		flip.seed = randf_range(0.0, 50.0)
		flip.distortion = 0.003 if layer_i == 0 else 0.008
		flip.edge_softness = 0.14
		flip.camera_offset = 0.44 if layer_i == 0 else -0.12
		flip.billboard = true
		flip.auto_free = false
		burst.add_child(flip)
	var count := 11 if critical else 7
	for i in count:
		var angle := TAU * float(i) / count + randf_range(-0.2, 0.2)
		var start := Vector3(cos(angle), randf_range(0.0, 0.35), sin(angle)) * 0.08
		var finish := Vector3(cos(angle), randf_range(-0.1, 0.4), sin(angle)) * randf_range(0.28, 0.62)
		_moving_spark(burst, start, finish,
			Color(1.0, 0.88, 0.63) if critical else Color(1.0, 0.76, 0.45),
			0.0, 0.22 if critical else 0.3, 0.045)
	var cleanup := burst.create_tween()
	cleanup.tween_interval(0.95)
	cleanup.tween_callback(burst.queue_free)

static func impact(parent: Node, at: Vector3, color: Color, glyph_texture: Texture2D = null,
		source_style := "wizard") -> void:
	var burst := Node3D.new()
	burst.name = "SpellImpact"
	parent.add_child(burst)
	burst.global_position = at + Vector3(0, 0.85, 0)
	var halo := MeshInstance3D.new()
	var halo_plane := PlaneMesh.new()
	halo_plane.size = Vector2(2.6, 2.6)
	halo.mesh = halo_plane
	halo.position.y = -0.8
	halo.rotation.x = -PI * 0.5
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var halo_material := ShaderMaterial.new()
	halo_material.shader = _load_shader("spell_halo.gdshader")
	halo_material.set_shader_parameter("spell_color", color)
	halo_material.set_shader_parameter("opacity", 0.0)
	halo.material_override = halo_material
	burst.add_child(halo)
	var halo_tween := halo.create_tween()
	halo_tween.tween_property(halo_material, "shader_parameter/opacity", 0.82, 0.08)
	halo_tween.tween_interval(0.16)
	halo_tween.tween_property(halo_material, "shader_parameter/opacity", 0.0, 0.42)
	if source_style == "wizard":
		var sigil_script_path := "res://addons/seahill_vfx/effects/tide_sigil_impact.gd"
		var sigil := (load(sigil_script_path) as Script).new() as Node3D
		sigil.name = "WizardTideSigilImpact"
		sigil.tide_color = color
		sigil.radius = 1.65
		sigil.duration = 0.78
		sigil.position.y = -0.79
		burst.add_child(sigil)
	elif source_style == "sorcerer":
		for i in 9:
			var angle := TAU * float(i) / 9.0 + randf_range(-0.12, 0.12)
			var start := Vector3(cos(angle), randf_range(0.05, 0.2), sin(angle)) * 0.18
			var finish := Vector3(cos(angle), randf_range(0.12, 0.4), sin(angle)) * randf_range(0.7, 1.15)
			_moving_spark(burst, start, finish, Color(1.0, randf_range(0.32, 0.65), 0.08),
				randf_range(0.0, 0.06), 0.38, 0.055)
	elif source_style == "warlock":
		for i in 4:
			var rune := MeshInstance3D.new()
			var rune_mesh := BoxMesh.new()
			rune_mesh.size = Vector3(0.1, 0.1, 0.1)
			rune.mesh = rune_mesh
			rune.material_override = _glow_material(Color(0.28, 1.0, 0.56), 0.88)
			var angle := TAU * float(i) / 4.0 + PI / 4.0
			rune.position = Vector3(cos(angle) * 0.58, -0.72, sin(angle) * 0.58)
			rune.rotation.y = angle
			burst.add_child(rune)
			var rune_tween := rune.create_tween()
			rune_tween.set_parallel(true)
			rune_tween.tween_property(rune, "position", rune.position * 1.55, 0.44)
			rune_tween.tween_property(rune, "scale", Vector3.ZERO, 0.36)
	if glyph_texture != null:
		_impact_glyph(burst, glyph_texture, color)
	for i in 10:
		var angle := TAU * float(i) / 10.0 + randf_range(-0.22, 0.22)
		var distance := randf_range(0.38, 0.76)
		var start := Vector3(cos(angle), randf_range(0.0, 0.16), sin(angle)) * randf_range(0.06, 0.18)
		var finish := Vector3(cos(angle) * distance, randf_range(0.15, 0.5), sin(angle) * distance)
		_moving_spark(burst, start, finish, color.lightened(0.5), randf_range(0.0, 0.08), 0.34, 0.035)
	var cleanup := burst.create_tween()
	cleanup.tween_interval(0.8)
	cleanup.tween_callback(burst.queue_free)

## Adds a readable damage reaction to the shared sigil impact. Element names
## are the lowercase damage-type keys used by the game.
static func damage_impact(parent: Node, at: Vector3, color: Color, element := "",
		glyph_texture: Texture2D = null, source_style := "wizard") -> void:
	impact(parent, at, color, glyph_texture, source_style)
	var burst := Node3D.new()
	burst.name = "DamageImpact_%s" % element.capitalize()
	parent.add_child(burst)
	burst.global_position = at + Vector3(0.0, 0.9, 0.0)
	var count := 16 if element in ["fire", "cold", "lightning"] else 10
	for i in count:
		var angle := TAU * float(i) / count + randf_range(-0.14, 0.14)
		var start := Vector3(cos(angle), randf_range(0.15, 0.75), sin(angle)) * 0.12
		var distance := randf_range(0.45, 1.0)
		var finish := Vector3(cos(angle) * distance, randf_range(0.25, 1.25), sin(angle) * distance)
		var mote_color := color.lightened(0.35)
		if element == "fire":
			finish.y += randf_range(0.25, 0.8)
			mote_color = Color(1.0, randf_range(0.32, 0.72), 0.08)
		elif element == "cold":
			finish.y *= 0.45
			mote_color = Color(0.62, 0.9, 1.0)
		elif element == "lightning":
			mote_color = Color(0.78, 0.94, 1.0)
		elif element == "radiant":
			mote_color = Color(1.0, 0.86, 0.38)
		elif element in ["necrotic", "psychic"]:
			mote_color = Color(0.73, 0.48, 1.0)
		elif element in ["poison", "acid"]:
			mote_color = Color(0.52, 1.0, 0.28)
		elif element in ["bludgeoning", "slashing", "piercing"]:
			mote_color = Color(1.0, 0.82, 0.53)
		_moving_spark(burst, start, finish, mote_color, randf_range(0.0, 0.06),
			0.28 if element == "lightning" else 0.52, 0.045 if element == "lightning" else 0.065)
		if element == "cold":
			_ice_shard(burst, start, finish)
	if element == "lightning":
		# Three broken, branching arcs give lightning a sharp silhouette while
		# keeping every segment as a lightweight generated spark.
		for branch in 3:
			var angle := TAU * float(branch) / 3.0 + randf_range(-0.25, 0.25)
			var direction := Vector3(cos(angle), 0.0, sin(angle))
			var p := Vector3.ZERO
			for segment in 3:
				var next := p + direction * randf_range(0.22, 0.38) + Vector3(0.0, randf_range(-0.12, 0.22), 0.0)
				_bolt_segment(burst, p, next, Color(0.82, 0.96, 1.0), 0.018, 0.2)
				p = next
	var cleanup := burst.create_tween()
	cleanup.tween_interval(0.8)
	cleanup.tween_callback(burst.queue_free)

static func _ice_shard(parent: Node3D, start: Vector3, finish: Vector3) -> void:
	var shard := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.0
	mesh.bottom_radius = 0.055
	mesh.height = 0.28
	mesh.radial_segments = 4
	shard.mesh = mesh
	shard.material_override = _glow_material(Color(0.66, 0.92, 1.0), 0.86)
	shard.position = start
	shard.rotation.x = randf_range(-0.6, 0.6)
	shard.rotation.z = randf_range(-0.7, 0.7)
	parent.add_child(shard)
	var tween := shard.create_tween()
	tween.set_parallel(true)
	tween.tween_property(shard, "position", finish, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(shard, "scale", Vector3.ZERO, 0.34).set_delay(0.06)

static func _bolt_segment(parent: Node3D, start: Vector3, finish: Vector3, color: Color,
		radius: float, duration: float) -> void:
	var length := start.distance_to(finish)
	if length < 0.01:
		return
	var segment := Node3D.new()
	segment.look_at_from_position((start + finish) * 0.5, finish, Vector3.UP)
	var beam := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius * 0.25
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 4
	beam.mesh = mesh
	beam.rotation.x = -PI / 2.0
	beam.material_override = _glow_material(color, 0.95)
	segment.add_child(beam)
	parent.add_child(segment)
	var tween := segment.create_tween()
	tween.tween_property(beam.material_override, "albedo_color:a", 0.0, duration)
	tween.tween_callback(segment.queue_free)

## A small, optional visual for effects that persist as a condition or mark.
static func status_linger(parent: Node, at: Vector3, source_style := "wizard",
		element := "force", seconds := 2.0) -> void:
	var color := _source_color(source_style)
	match element:
		"fire": color = Color(1.0, 0.42, 0.12)
		"cold": color = Color(0.55, 0.86, 1.0)
		"lightning": color = Color(0.74, 0.9, 1.0)
		"radiant": color = Color(1.0, 0.84, 0.34)
		"necrotic": color = Color(0.67, 0.38, 0.9)
		"poison", "acid": color = Color(0.5, 0.95, 0.3)
		"psychic": color = Color(0.9, 0.52, 0.9)
		"thunder": color = Color(0.65, 0.84, 1.0)
	var aura := Node3D.new()
	aura.name = "StatusLinger"
	parent.add_child(aura)
	aura.global_position = at + Vector3(0.0, 0.95, 0.0)
	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.31
	ring_mesh.outer_radius = 0.35
	ring.mesh = ring_mesh
	ring.rotation.x = PI / 2.0
	ring.material_override = _glow_material(color, 0.62)
	aura.add_child(ring)
	if source_style == "warlock":
		for i in 4:
			var mote := MeshInstance3D.new()
			var mote_mesh := BoxMesh.new()
			mote_mesh.size = Vector3(0.07, 0.07, 0.07)
			mote.mesh = mote_mesh
			mote.material_override = _glow_material(color, 0.82)
			var angle := TAU * float(i) / 4.0
			mote.position = Vector3(cos(angle), 0.08, sin(angle)) * 0.39
			mote.rotation.y = angle
			aura.add_child(mote)
	elif source_style == "sorcerer":
		for i in 5:
			var angle := TAU * float(i) / 5.0
			var from := Vector3(cos(angle), randf_range(0.05, 0.25), sin(angle)) * 0.25
			var to := Vector3(cos(angle + 0.35), randf_range(0.1, 0.35), sin(angle + 0.35)) * 0.42
			_moving_spark(aura, from, to, color, 0.0, 0.34, 0.045)
	var spin := ring.create_tween().set_loops()
	spin.tween_property(ring, "rotation:y", TAU, 1.4)
	var duration := maxf(0.15, seconds)
	var fade := aura.create_tween()
	fade.tween_interval(maxf(0.0, duration - 0.28))
	fade.tween_property(ring.material_override, "albedo_color:a", 0.0, 0.28)
	fade.tween_callback(aura.queue_free)

## Uses the Wyrm warlock chain motif for pact-style binds.
static func pact_bind(parent: Node, at: Vector3, seconds := 1.5) -> void:
	wyrm_warlock_bind_impact(parent, at, seconds)

## Upright emerald rift framed by jagged jade facets and a dark inner void.
static func pact_rift(parent: Node, at: Vector3, seconds := 1.3) -> void:
	var rift := Node3D.new()
	rift.name = "PactRift"
	parent.add_child(rift)
	rift.global_position = at + Vector3(0.0, 0.95, 0.0)
	var rift_core := MeshInstance3D.new()
	var core_mesh := SphereMesh.new()
	core_mesh.radial_segments = 8
	core_mesh.rings = 4
	rift_core.mesh = core_mesh
	var core_material := _glow_material(Color(0.08, 0.035, 0.16), 0.9)
	rift_core.material_override = core_material
	rift_core.scale = Vector3(0.58, 0.92, 0.12)
	rift.add_child(rift_core)
	for i in 14:
		var facet := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.22, 0.085, 0.07)
		facet.mesh = mesh
		facet.material_override = _glow_material(Color(0.32, 1.0, 0.58), 0.94)
		var angle := TAU * float(i) / 14.0
		var radius := 0.72 + randf_range(-0.08, 0.08)
		facet.position = Vector3(cos(angle) * radius, sin(angle) * radius, 0.0)
		facet.rotation.z = angle + PI / 2.0
		rift.add_child(facet)
		var inward := Vector3(cos(angle) * 0.18, sin(angle) * 0.18, 0.0)
		_moving_spark(rift, facet.position, inward, Color(0.34, 1.0, 0.58),
			randf_range(0.0, 0.24), seconds * 0.7, 0.055)
	var spin := rift.create_tween()
	spin.tween_property(rift, "rotation:y", TAU * 0.08, seconds)
	var cleanup := rift.create_tween()
	cleanup.tween_interval(maxf(0.15, seconds - 0.25))
	cleanup.tween_property(rift, "scale", Vector3(0.5, 0.7, 0.8), 0.25)
	cleanup.tween_callback(rift.queue_free)

static func _impact_glyph(parent: Node3D, texture: Texture2D, color: Color) -> void:
	var glow := Sprite3D.new()
	glow.name = "ImpactGlyphGlow"
	glow.texture = texture
	glow.pixel_size = 0.008
	glow.modulate = Color(color, 0.7)
	glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glow.no_depth_test = true
	glow.shaded = false
	glow.render_priority = 3
	glow.position.y = 0.45
	glow.scale = Vector3.ONE * 1.2
	parent.add_child(glow)
	var glyph := Sprite3D.new()
	glyph.name = "ImpactGlyph"
	glyph.texture = texture
	glyph.pixel_size = 0.008
	glyph.modulate = Color(1.0, 1.0, 1.0, 0.0)
	glyph.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	glyph.no_depth_test = true
	glyph.shaded = false
	glyph.render_priority = 4
	glyph.position.y = 0.45
	glyph.scale = Vector3.ONE * 0.72
	parent.add_child(glyph)
	var light := OmniLight3D.new()
	light.name = "ImpactGlyphLight"
	light.light_color = color
	light.light_energy = 0.8
	light.light_specular = 0.0
	light.omni_range = 1.6
	light.position.y = 0.45
	parent.add_child(light)
	var reveal := parent.create_tween()
	reveal.set_parallel(true)
	reveal.tween_property(glyph, "modulate:a", 1.0, 0.08)
	reveal.tween_property(glyph, "scale", Vector3.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	reveal.tween_property(glow, "modulate:a", 0.0, 0.62).set_delay(0.1)
	reveal.tween_property(glow, "scale", Vector3.ONE * 1.65, 0.72).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	reveal.tween_property(glyph, "modulate:a", 0.0, 0.5).set_delay(0.18)
	reveal.tween_property(glyph, "scale", Vector3.ONE * 1.3, 0.68).set_delay(0.04).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	reveal.tween_property(light, "light_energy", 0.0, 0.42).set_delay(0.04)

## Wyrm warlock casting focus: a hovering emerald, rune diamonds, and thin orbit lines.
static func wyrm_warlock_source(parent: Node, at: Vector3) -> void:
	var source := Node3D.new()
	source.name = "WyrmWarlockSource"
	parent.add_child(source)
	source.global_position = at + Vector3(0.38, 1.62, 0.0)
	var jade := Color(0.28, 1.0, 0.55)
	var violet := Color(0.45, 0.22, 0.82)
	var heart := _gem(source, "WyrmSourceHeart", Vector3(0.15, 0.31, 0.15), jade, 1.45)
	heart.position.y = 0.12
	var crown := _gem(source, "WyrmSourceCrown", Vector3(0.08, 0.17, 0.08), Color(0.58, 1.0, 0.7), 1.3)
	crown.position.y = 0.48
	var orbit := MeshInstance3D.new()
	var orbit_mesh := TorusMesh.new()
	orbit_mesh.inner_radius = 0.008
	orbit_mesh.outer_radius = 0.5
	orbit_mesh.ring_segments = 48
	orbit_mesh.rings = 5
	orbit.mesh = orbit_mesh
	orbit.material_override = _glow_material(Color(0.24, 1.0, 0.52), 0.75)
	orbit.rotation.x = deg_to_rad(66.0)
	source.add_child(orbit)
	var orbit2 := MeshInstance3D.new()
	var orbit_mesh2 := TorusMesh.new()
	orbit_mesh2.inner_radius = 0.006
	orbit_mesh2.outer_radius = 0.39
	orbit_mesh2.ring_segments = 40
	orbit_mesh2.rings = 4
	orbit2.mesh = orbit_mesh2
	orbit2.material_override = _glow_material(violet, 0.68)
	orbit2.rotation = Vector3(deg_to_rad(24.0), 0.0, deg_to_rad(68.0))
	source.add_child(orbit2)
	for i in 4:
		var angle := TAU * float(i) / 4.0 + PI * 0.25
		var rune := _gem(source, "WyrmRune", Vector3(0.075, 0.13, 0.025), jade, 1.15)
		rune.position = Vector3(cos(angle) * 0.62, sin(angle) * 0.35, 0.0)
		rune.rotation.z = angle
		var drift := rune.create_tween().set_loops()
		drift.tween_property(rune, "position:y", rune.position.y + 0.09, 0.34)
		drift.tween_property(rune, "position:y", rune.position.y - 0.09, 0.34)
	var spin := source.create_tween().set_loops()
	spin.tween_property(orbit, "rotation:y", TAU, 0.72)
	spin.parallel().tween_property(orbit2, "rotation:z", orbit2.rotation.z - TAU, 1.05)
	var pulse := source.create_tween()
	pulse.tween_property(source, "scale", Vector3.ONE * 1.08, 0.16).set_trans(Tween.TRANS_BACK)
	pulse.tween_property(source, "scale", Vector3.ONE * 0.01, 0.25).set_delay(0.25)
	pulse.tween_callback(source.queue_free)

## Compact faceted projectile, with a violet wake and orbiting emerald fragments.
static func wyrm_warlock_bolt(parent: Node, origin: Vector3, destination: Vector3,
		on_impact: Callable = Callable()) -> Node3D:
	var shot := Node3D.new()
	shot.name = "WyrmWarlockBolt"
	parent.add_child(shot)
	var start := origin + Vector3(0.0, 1.48, 0.0)
	var finish := destination + Vector3(0.0, 0.95, 0.0)
	shot.look_at_from_position(start, finish, Vector3.UP)
	var heart := _gem(shot, "WyrmBoltHeart", Vector3(0.13, 0.24, 0.13), Color(0.32, 1.0, 0.57), 1.5)
	heart.rotation.x = PI * 0.5
	for i in 7:
		var shard := _gem(shot, "WyrmBoltShard", Vector3(0.035, randf_range(0.07, 0.15), 0.035),
			Color(0.28, 1.0, 0.54) if i % 3 else Color(0.53, 0.28, 0.88), 1.0)
		var angle := TAU * float(i) / 7.0
		shard.position = Vector3(cos(angle) * 0.13, sin(angle) * 0.13, 0.13 + float(i % 3) * 0.13)
		shard.rotation.x = angle
		shard.rotation.z = angle * 0.7
	var wake := MeshInstance3D.new()
	var wake_mesh := TorusMesh.new()
	wake_mesh.inner_radius = 0.012
	wake_mesh.outer_radius = 0.2
	wake_mesh.ring_segments = 24
	wake_mesh.rings = 4
	wake.mesh = wake_mesh
	wake.material_override = _glow_material(Color(0.33, 1.0, 0.59), 0.78)
	wake.position.z = 0.22
	shot.add_child(wake)
	var wake2 := MeshInstance3D.new()
	wake2.mesh = wake_mesh.duplicate()
	wake2.material_override = _glow_material(Color(0.51, 0.24, 0.88), 0.62)
	wake2.position.z = 0.48
	wake2.scale = Vector3(0.7, 0.7, 0.7)
	shot.add_child(wake2)
	var spin := shot.create_tween().set_loops()
	spin.tween_property(heart, "rotation:y", TAU, 0.24)
	spin.parallel().tween_property(wake, "rotation:z", TAU, 0.3)
	var travel := shot.create_tween()
	travel.tween_property(shot, "global_position", finish, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	travel.tween_callback(func():
		if is_instance_valid(shot):
			shot.queue_free()
		if on_impact.is_valid():
			on_impact.call(finish)
	)
	return shot

## Emerald runic chains wind around a creature and cinch on a bright front-facing sigil.
static func wyrm_warlock_bind_impact(parent: Node, at: Vector3, seconds := 1.7) -> void:
	var bind := Node3D.new()
	bind.name = "WyrmWarlockBindImpact"
	parent.add_child(bind)
	bind.position = at + Vector3(0.0, 0.94, 0.0)
	bind.scale = Vector3.ONE * 0.08
	var jade := Color(0.28, 1.0, 0.55)
	var violet := Color(0.46, 0.23, 0.82)
	for strand in 3:
		var links := Node3D.new()
		links.name = "RunicChain_%d" % strand
		bind.add_child(links)
		var count := 18
		for i in count:
			var angle := TAU * float(i) / float(count)
			var y := -0.58 + float(i) / float(count - 1) * 1.16
			var coil := angle + float(strand) * TAU / 3.0 + y * 1.05
			var link := MeshInstance3D.new()
			var mesh := TorusMesh.new()
			mesh.inner_radius = 0.018
			mesh.outer_radius = 0.07
			mesh.ring_segments = 10
			mesh.rings = 5
			link.mesh = mesh
			link.material_override = _glow_material(jade if i % 4 else Color(0.7, 1.0, 0.78), 0.92)
			link.position = Vector3(cos(coil) * 0.43, y, sin(coil) * 0.31)
			link.rotation = Vector3(PI * 0.5 + (PI * 0.5 if i % 2 else 0.0), coil + PI * 0.5, 0.0)
			links.add_child(link)
		var rotation := links.create_tween().set_loops()
		rotation.tween_property(links, "rotation:y", TAU if strand % 2 == 0 else -TAU, 1.25 + 0.2 * strand)
	var seal := _gem(bind, "WyrmBindSeal", Vector3(0.14, 0.24, 0.08), jade, 1.5)
	seal.position = Vector3(0.0, 0.08, 0.36)
	seal.rotation.x = PI * 0.5
	var seal_core := _gem(bind, "WyrmBindSealCore", Vector3(0.05, 0.09, 0.04), Color(0.88, 1.0, 0.92), 1.2)
	seal_core.position = seal.position + Vector3(0.0, 0.0, 0.055)
	seal_core.rotation = seal.rotation
	for i in 10:
		var shard := _gem(bind, "BindImpactShard", Vector3(0.035, randf_range(0.08, 0.19), 0.035),
			jade if i % 3 else violet, 1.0)
		var angle := TAU * float(i) / 10.0
		shard.position = Vector3(cos(angle) * 0.62, randf_range(-0.45, 0.55), sin(angle) * 0.42)
		var drift := shard.create_tween()
		drift.set_parallel(true)
		drift.tween_property(shard, "position", shard.position * 1.45, 0.34).set_trans(Tween.TRANS_QUAD)
		drift.tween_property(shard, "scale", Vector3.ZERO, 0.34)
	var snap := bind.create_tween()
	snap.tween_property(bind, "scale", Vector3.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var fade := bind.create_tween()
	fade.tween_interval(maxf(0.2, seconds - 0.32))
	fade.tween_property(bind, "scale", Vector3(0.94, 0.94, 0.94), 0.12)
	fade.tween_property(bind, "scale", Vector3.ONE * 0.04, 0.2)
	fade.tween_callback(bind.queue_free)

static func _gem(parent: Node3D, node_name: String, size: Vector3, color: Color,
		emission_energy := 1.0) -> MeshInstance3D:
	var gem := MeshInstance3D.new()
	gem.name = node_name
	gem.mesh = _octahedron_mesh(size)
	gem.material_override = _glow_material(color, 0.96)
	(gem.material_override as StandardMaterial3D).emission_energy_multiplier = emission_energy
	parent.add_child(gem)
	return gem

static func _octahedron_mesh(size: Vector3) -> ArrayMesh:
	var points := [
		Vector3(0.0, size.y, 0.0), Vector3(size.x, 0.0, 0.0), Vector3(0.0, 0.0, size.z),
		Vector3(-size.x, 0.0, 0.0), Vector3(0.0, 0.0, -size.z), Vector3(0.0, -size.y, 0.0),
	]
	var faces := [[0, 1, 2], [0, 2, 3], [0, 3, 4], [0, 4, 1],
		[5, 2, 1], [5, 3, 2], [5, 4, 3], [5, 1, 4]]
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for face in faces:
		var a: Vector3 = points[face[0]]
		var b: Vector3 = points[face[1]]
		var c: Vector3 = points[face[2]]
		var normal := (b - a).cross(c - a).normalized()
		if normal.dot((a + b + c) / 3.0) < 0.0:
			var swap := b
			b = c
			c = swap
			normal = -normal
		vertices.append_array(PackedVector3Array([a, b, c]))
		normals.append_array(PackedVector3Array([normal, normal, normal]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

## Sorcerer source motif: one large crystal and smaller crystals orbiting its vertical axis.
static func sorcerer_crystal_source(parent: Node, at: Vector3, seconds := 0.95) -> void:
	var source := Node3D.new()
	source.name = "SorcererCrystalSource"
	parent.add_child(source)
	source.global_position = at + Vector3(0.52, 1.1, 0.35)
	var fire := Color(1.0, 0.34, 0.055)
	var gold := Color(1.0, 0.78, 0.19)
	var core := _gem(source, "SorcererCrystalCore", Vector3(0.19, 0.38, 0.18), fire, 1.25)
	core.rotation.z = deg_to_rad(9.0)
	var inner := _gem(source, "SorcererCrystalHeart", Vector3(0.09, 0.22, 0.09), gold, 1.2)
	inner.position.y = 0.02
	var orbiters := Node3D.new()
	orbiters.name = "SorcererCrystalOrbit"
	source.add_child(orbiters)
	for i in 4:
		var angle := TAU * float(i) / 4.0
		var crystal := _gem(orbiters, "SorcererOrbitCrystal_%02d" % i, Vector3(0.075, 0.16, 0.075),
			gold if i % 2 == 0 else Color(1.0, 0.46, 0.09), 1.3)
		crystal.position = Vector3(cos(angle) * 0.38, 0.035 if i % 2 == 0 else -0.035, sin(angle) * 0.38)
		crystal.rotation.z = angle * 0.3
	var core_spin := core.create_tween()
	core_spin.tween_property(core, "rotation:y", TAU, seconds * 0.92).set_trans(Tween.TRANS_LINEAR)
	var orbit_spin := orbiters.create_tween()
	orbit_spin.tween_property(orbiters, "rotation:y", TAU, seconds * 0.88).set_trans(Tween.TRANS_LINEAR)
	for i in 11:
		var angle := TAU * float(i) / 11.0
		var shard := _gem(source, "SorcererSourceTrail_%02d" % i, Vector3(0.03, randf_range(0.05, 0.1), 0.03),
			fire if i % 3 else gold, 0.82)
		var start := Vector3(cos(angle) * 0.3, 0.0, sin(angle) * 0.3)
		var tangent := Vector3(-sin(angle), randf_range(-0.25, 0.25), cos(angle)) * 0.19
		shard.position = start
		shard.rotation = Vector3(angle * 0.35, angle, angle * 0.2)
		var trail := shard.create_tween()
		trail.set_parallel(true)
		var delay := float(i) * 0.022
		trail.tween_property(shard, "position", start + tangent, seconds * 0.56).set_delay(delay)
		trail.tween_property(shard, "scale", Vector3.ZERO, seconds * 0.56).set_delay(delay + 0.08)
	var fade := source.create_tween()
	fade.tween_interval(maxf(0.08, seconds - 0.24))
	fade.tween_property(source, "scale", Vector3.ONE * 0.03, 0.22).set_trans(Tween.TRANS_QUAD)
	fade.tween_callback(source.queue_free)

## A stationary figure-eight chain dims and brightens while tiny matching crystals scatter around it.
static func sorcerer_figure_eight_impact(parent: Node, at: Vector3, seconds := 0.68) -> void:
	var impact := Node3D.new()
	impact.name = "SorcererFigureEightImpact"
	parent.add_child(impact)
	impact.global_position = at + Vector3(0.0, 1.02, 0.0)
	var chain_glow := _glow_material(Color(1.0, 0.43, 0.08), 0.95)
	chain_glow.emission_energy_multiplier = 0.35
	var chain_mesh := TorusMesh.new()
	chain_mesh.inner_radius = 0.012
	chain_mesh.outer_radius = 0.062
	chain_mesh.ring_segments = 10
	chain_mesh.rings = 5
	var link_count := 40
	for i in link_count:
		var t := TAU * float(i) / float(link_count)
		var point := Vector3(0.42 * sin(2.0 * t), 0.72 * sin(t), 0.32 + 0.22 * cos(t))
		var tangent := Vector2(0.84 * cos(2.0 * t), 0.72 * cos(t)).normalized()
		var link := MeshInstance3D.new()
		link.name = "SorcererChainLink_%02d" % i
		link.mesh = chain_mesh
		link.material_override = chain_glow
		link.position = point
		link.rotation.z = atan2(tangent.y, tangent.x)
		if i % 2 == 1:
			link.rotation.x = 0.22
		impact.add_child(link)
	var pulse := impact.create_tween().set_loops()
	pulse.tween_property(chain_glow, "emission_energy_multiplier", 1.55, 0.24).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(chain_glow, "emission_energy_multiplier", 0.32, 0.38).set_trans(Tween.TRANS_SINE)
	var fire := Color(1.0, 0.31, 0.025)
	var gold := Color(1.0, 0.68, 0.08)
	for i in 60:
		var t := TAU * float(i) / 60.0
		var spread := 0.12 + 0.18 * float(i % 4)
		var point := Vector3(0.42 * sin(2.0 * t), 0.72 * sin(t), 0.32 + 0.22 * cos(t))
		var tangent := Vector2(0.84 * cos(2.0 * t), 0.72 * cos(t)).normalized()
		var normal := Vector2(-tangent.y, tangent.x)
		var shard := _gem(impact, "SorcererImpactShard_%02d" % i, Vector3(0.022, randf_range(0.045, 0.085), 0.022),
			gold if i % 4 == 0 else fire, 0.72)
		shard.position = point + Vector3(normal.x * spread, normal.y * spread, randf_range(0.12, 0.28))
		shard.rotation.z = t + PI * 0.25
		var drift := shard.create_tween()
		drift.set_parallel(true)
		drift.tween_property(shard, "position", shard.position + Vector3(normal.x * 0.22, normal.y * 0.22, 0.0), 0.45)
		drift.tween_property(shard, "scale", Vector3.ZERO, 0.45).set_delay(0.22)
	var fade := impact.create_tween()
	fade.tween_interval(maxf(0.0, seconds - 0.26))
	fade.tween_property(impact, "scale", Vector3.ONE * 0.92, 0.1)
	fade.tween_property(impact, "scale", Vector3.ONE * 0.02, 0.16)
	fade.tween_callback(impact.queue_free)

static func sorcerer_sequence(parent: Node, origin: Vector3, destination: Vector3) -> void:
	sorcerer_crystal_source(parent, origin)
	var sequence := parent.create_tween()
	sequence.tween_interval(0.28)
	sequence.tween_callback(func():
		if is_instance_valid(parent):
			sorcerer_figure_eight_impact(parent, destination)
	)

static func _moving_spark(parent: Node3D, start: Vector3, finish: Vector3, color: Color,
		delay: float, travel_seconds: float, radius: float) -> void:
	var texture := _get_mote_texture()
	var spark := Sprite3D.new()
	spark.texture = texture
	spark.pixel_size = radius / 16.0
	spark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	spark.no_depth_test = true
	spark.shaded = false
	spark.render_priority = 2
	spark.position = start
	spark.scale = Vector3.ONE * 0.35
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.albedo_texture = texture
	material.albedo_color = Color(color, 0.0)
	material.emission_enabled = true
	material.emission = color.lightened(0.2)
	material.emission_energy_multiplier = randf_range(0.45, 0.9)
	spark.material_override = material
	spark.rotation.z = randf_range(-PI, PI)
	parent.add_child(spark)
	var peak_alpha := randf_range(0.28, 0.62)
	var fade_delay := delay + travel_seconds * randf_range(0.38, 0.72)
	var tween := spark.create_tween()
	tween.set_parallel(true)
	tween.tween_property(spark, "position", finish, travel_seconds).set_delay(delay).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(spark, "scale", Vector3.ONE * randf_range(0.72, 1.25), 0.16).set_delay(delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(material, "albedo_color:a", peak_alpha, randf_range(0.08, 0.18)).set_delay(delay)
	tween.tween_property(material, "albedo_color:a", 0.0, randf_range(0.24, 0.48)).set_delay(fade_delay)
	tween.set_parallel(false)
	tween.tween_callback(spark.queue_free)


static func _get_mote_texture() -> Texture2D:
	if _mote_texture != null:
		return _mote_texture
	const TEXTURE_SIZE := 32
	var image := Image.create(TEXTURE_SIZE, TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	for y in TEXTURE_SIZE:
		for x in TEXTURE_SIZE:
			var p := Vector2((float(x) + 0.5) / TEXTURE_SIZE * 2.0 - 1.0,
				(float(y) + 0.5) / TEXTURE_SIZE * 2.0 - 1.0)
			var radius := p.length()
			var cell_hash: float = sin(float(x * 127 + y * 311)) * 43758.5453
			var grain: float = cell_hash - floor(cell_hash)
			var lobes := 0.72 + 0.28 * sin(atan2(p.y, p.x) * 5.0 + 0.9)
			var edge := clampf(1.0 - radius, 0.0, 1.0)
			var alpha := pow(edge, 1.65) * clampf((0.25 + grain * 0.95) * lobes, 0.0, 1.0)
			if grain < 0.12:
				alpha *= 0.18
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	_mote_texture = ImageTexture.create_from_image(image)
	return _mote_texture

static func _load_shader(file_name: String) -> Shader:
	var path := "res://addons/seahill_vfx/shaders/%s" % file_name
	if not ResourceLoader.exists(path):
		path = "res://assets/shaders/%s" % file_name
	return load(path) as Shader

