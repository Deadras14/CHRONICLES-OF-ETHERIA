extends RefCounted
## Spell-specific visual compositions; no gameplay state or external assets.
const FX = preload("res://addons/seahill_vfx/seahill_effects_vfx.gd")
const GLOW = preload("res://addons/seahill_vfx/shaders/soft_glow.gdshader")
const SIGIL = preload("res://addons/seahill_vfx/shaders/cast_sigil.gdshader")
const BLAST = preload("res://addons/seahill_vfx/shaders/blast_shell.gdshader")
const HAZE = preload("res://addons/seahill_vfx/shaders/heat_haze.gdshader")
const STROKE = preload("res://addons/seahill_vfx/shaders/lightning_stroke.gdshader")
const CUT = preload("res://addons/seahill_vfx/shaders/stroke_cut.gdshader")
const SCORCH = preload("res://addons/seahill_vfx/shaders/ground_mark.gdshader")
const TETHER = preload("res://addons/seahill_vfx/shaders/tether_flow.gdshader")
const Anchor = preload("res://addons/seahill_vfx/effect_anchor.gd")
const CONCENTRATION_TEX = preload("res://addons/seahill_vfx/effects/concentration/concentration_flipbook.webp")

## Beat-composed spells: a new spell is a row in PRESETS plus a match arm here,
## not a new hand-written script. `subject` is the actor the effect has to keep
## pointing at, which only lingering effects need; pass null for anything whose
## position was decided at cast time.
static var _serial := 0


static func play(parent: Node, key: String, origin: Vector3, target: Vector3, size: float, hit: bool, cast_color: Color, subject: Node3D = null) -> void:
	var root := Node3D.new()
	# Casting the same spell twice before the first one expires used to leave the
	# second root nameless: Godot replaces a duplicate sibling name with
	# "@Node3D@12", which is invisible to the eye and useless in a leak report.
	_serial += 1
	root.name = "Spell_%s_%d" % [key, _serial]
	parent.add_child(root)
	root.global_position = target
	var hold := 2.2
	_cast_sigil(root, origin-target, cast_color)
	match key:
		"fire_bolt":
			_comet(root, origin-target+Vector3.UP, Vector3.UP, Color(1, 0.29, 0.025), 1, 0.34)
			if hit: _burst(root, Color(1, 0.35, 0.03), 14, 0.9, 0.34)
		"ray_of_frost":
			FX.ray(parent, origin, target, Color(0.4, 0.9, 1), 1, 0.1)
			if hit: _spikes(root, Color(0.65, 0.96, 1), 9, 0.65, 0.9)
		"poison_spray":
			_comet(root, origin-target+Vector3.UP, Vector3.UP, Color(0.45, 0.8, 0.12), 5, 0.32)
			if hit: _cloud(root, Color(0.42, 0.8, 0.1, 0.65), 9, 0.8)
		"ray_of_sickness":
			FX.ray(parent, origin, target, Color(0.52, 0.8, 0.12), 1, 0.08, "warlock")
			if hit: _cloud(root, Color(0.35, 0.7, 0.12, 0.6), 6, 1.1)
		"guiding_bolt":
			_comet(root, origin-target+Vector3.UP, Vector3.UP, Color(1, 0.84, 0.34), 1, 0.25)
			if hit:
				_star(root, Vector3.UP, Color(1, 0.9, 0.5), 0.75)
				_orbits(root, Color(1, 0.87, 0.45), 4, 1.3)
		"magic_missile":
			_comet(root, origin-target+Vector3.UP, Vector3.UP, Color(0.4, 0.85, 1), 3, 0.5)
			if hit: _burst(root, Color(0.6, 0.9, 1), 9, 0.5, 0.65)
		"scorching_ray":
			for i in 3: FX.ray(parent, origin + Vector3((i-1)*0.18, 0, 0), target + Vector3((i-1)*0.2, 0, 0), Color(1, 0.36, 0.07), 1, 0.12, "sorcerer")
			if hit: _burst(root, Color(1, 0.45, 0.08), 15, 0.8, 0.4)
		"sacred_flame":
			if hit:
				_column(root, Color(1, 0.9, 0.55, 0.8), 3.5, 0.28)
				_spikes(root, Color(1, 0.91, 0.6), 8, 0.6, 0.7)
		"burning_hands":
			FX.cone(parent, origin, target-origin, maxf(size, 0.1), Color(1, 0.35, 0.03), "caster_surge", "sorcerer")
			_fan(root, origin-target, target-origin, size, Color(1, 0.3, 0.025))
		"thunderwave":
			root.global_position = origin
			_ring(root, Vector3(0, 0.1, 0), Color(0.55, 0.85, 1), maxf(size, 1.0), 0.48)
			_ring(root, Vector3(0, 0.6, 0), Color(0.85, 0.97, 1), maxf(size, 1.0)*0.7, 0.35)
			_burst(root, Color(0.7, 0.9, 1), 16, maxf(size, 1.0), 0.4)
		"faerie_fire":
			for i in 16:
				var p := Vector3(randf_range(-size/2, size/2), randf_range(0.1, 1.5), randf_range(-size/2, size/2))
				_drop(root, p, Color(0.78, 0.4, 1), 0.45 + randf()*0.3)
			if hit: _orbits(root, Color(0.8, 0.45, 1), 6, 1.5)
		"chill_touch":
			if hit: _claws(root, Color(0.56, 0.3, 0.75), 5)
		"vicious_mockery":
			if hit: _glyphs(root, Color(1, 0.35, 0.72), ["!", "?", "!"], 1.4)
		"hold_person":
			if hit: _cage(root, Color(0.45, 0.8, 1), 6, 1.5)
		"command":
			if hit:
				_glyphs(root, Color(1, 0.82, 0.3), ["!"], 1.0)
				_ring(root, Vector3(0, 1.8, 0), Color(1, 0.8, 0.3), 0.8, 0.55)
		"suggestion":
			if hit:
				_orbits(root, Color(0.95, 0.45, 0.85), 5, 1.4)
				_glyphs(root, Color(1, 0.65, 0.9), ["~", "~"], 1.2)
		"healing_word":
			if hit:
				_glyphs(root, Color(0.5, 1, 0.7), ["+", "+", "+"], 1.1)
				_orbits(root, Color(0.5, 1, 0.75), 5, 1.0)
		"cure_wounds":
			if hit:
				_ring(root, Vector3(0, 0.1, 0), Color(0.4, 1, 0.6), 0.85, 0.8)
				_column(root, Color(0.5, 1, 0.7, 0.45), 1.8, 0.5)
				_glyphs(root, Color(0.7, 1, 0.8), ["+"], 1.0)
		"shield":
			if hit: _shield(root, Color(0.55, 0.85, 1, 0.48), 1.0)
		"shield_of_faith":
			if hit:
				_shield(root, Color(1, 0.8, 0.35, 0.3), 1.5)
				_orbits(root, Color(1, 0.85, 0.4), 5, 1.5)
		"mage_armor":
			if hit: _cage(root, Color(0.35, 0.7, 1), 4, 1.2)
		"bless":
			if hit:
				_column(root, Color(1, 0.87, 0.45, 0.35), 2.0, 0.35)
				_orbits(root, Color(1, 0.9, 0.5), 6, 1.3)
		"hunters_mark":
			if hit:
				_ring(root, Vector3(0, 0.12, 0), Color(0.55, 1, 0.3), 0.7, 1.2)
				_glyphs(root, Color(0.6, 1, 0.35), ["⌖"], 1.3)
		"divine_smite":
			if hit:
				_star(root, Vector3.UP, Color(1, 0.9, 0.5), 1.2)
				_burst(root, Color(1, 0.82, 0.3), 16, 1.2, 0.5)
		"fireball":
			# A point-aimed blast: the impact position was chosen when it was
			# thrown, so unlike a held spell it may bake its coordinates. The
			# four beats are cue, lob, detonation, scorch.
			# size is the spell's area radius in metres, as it is for every other
			# area preset: a 20-foot Fireball arrives as 6.1, and the shell has to
			# cover what the rules say it damages.
			var radius := maxf(size, 1.0)
			var flight := 0.42
			_lob(root, origin-target+Vector3.UP*1.3, Vector3.UP*radius*0.6, cast_color, flight, 0.95)
			_prelight(root, Vector3.UP*radius*0.4, cast_color, radius, flight)
			_blast(root, Color(1, 0.87, 0.55), cast_color, radius, flight)
			if hit:
				# Heat distortion over the mouth of the fire, and ash that is still
				# rising after the flame is gone. Both are the beats that make the blast
				# feel like it displaced the air rather than flashed over it, and both
				# are sized to the fire, not to the damage disc.
				_haze(root, Vector3.UP*radius*0.5, radius*0.6, flight + 0.04, 0.8)
				_ash(root, Vector3.UP*radius*0.6, radius*0.6, flight)
				_scorch(root, radius*2.1, 2.6, Vector3.ZERO, Color(0.045, 0.03, 0.026), Color(1, 0.4, 0.07), flight)
				# _ring takes a radius and scales a unit torus with outer_radius 1.0, so
				# its argument is the ring's radius and it draws twice as wide. The old
				# radius*2.4 put a 29-metre hoop around a spell that burns 12 - fourteen
				# times wider than any other ring row in the kit, and it told the player
				# the blast covered ground it does not damage. The shockwave belongs at the
				# edge of the area, where it doubles as the read of the radius.
				_ring(root, Vector3(0, 0.06, 0), Color(1, 0.66, 0.2), radius*1.05, 0.55, flight)
				_spikes(root, Color(1, 0.55, 0.12), 11, radius*1.15, 0.7, flight)
				_shards(root, Color(1, 0.5, 0.14), 10, radius*0.9, flight, 1.1)
			hold = 3.6
		"lightning_bolt":
			# An instantaneous line, so there is no travel beat to fake. The read
			# comes from the stroke crossing the whole board plus the ground
			# flash where it enters and leaves.
			# size is the Line's length in metres, in keeping with the area
			# presets: a 100-foot Lightning Bolt arrives as 30.5, and the stroke
			# has to run exactly as far as the Dexterity save is rolled for.
			var cast := origin.distance_to(target)
			var along := maxf(maxf(size, cast+1.0), 3.0)
			var axis := (target-origin).normalized() if cast > 0.01 else Vector3.FORWARD
			# Both ends are offsets from the impact position the root sits on. The
			# bolt leaves through the far side of the target, so the tail is the
			# end of the Line measured from the caster rather than a point that
			# stops at, or runs back from, the target.
			# The entry is above the caster, not beside it: the direction doc and the
			# core concept board both ask for a spine falling from the sky to the far
			# ground, and the level stroke at chest height is what made this read as a
			# laser. The drop scales with the run, so a short cast stays a line instead
			# of becoming a cloud-to-ground strike on one tile, and the ground
			# projection is unchanged, so exactly the length the save is rolled for is
			# still what is claimed.
			var drop := clampf(along * 0.26, 2.0, 8.0)
			var mouth := origin-target+Vector3.UP*drop
			var tail := Vector3(mouth.x+axis.x*along, 0.12, mouth.z+axis.z*along)
			# A crackle across the channel first. The reference asks for about a second
			# of ground charge before a cloud-to-ground strike; this is a discharge the
			# caster starts and the save is rolled on the same frame, so the telegraph
			# has to stay a beat rather than become a warning the player did not ask for.
			_discharge(root, mouth, tail, cast_color, 0.1, 0.1, 2, 0.0, 0.3, clampi(int(along/1.2), 12, 34))
			_bolt(root, mouth, tail, cast_color, 0.26, 0.4)
			# Sell it outside the geometry, but barely: measured at 0.16 the lift changed
			# 58.8% of the frame one frame after the cast, which is a strobe, not a
			# discharge. Held down to about four frames of a ninth of a white-out, this
			# reads as brightness without repainting the board. Porting note: gate it to the
			# local player's own cast, because a full-field flash per spell is a
			# photosensitivity problem the moment another caster is on screen.
			_screen_flash(root, Color(0.78, 0.88, 1.0), 0.09, 0.05)
			var pool := _glow(root, Vector3(tail.x, 0.03, tail.z), Color(0.6, 0.82, 1.0), 1.0)
			pool.rotation.x = -PI/2
			pool.scale = Vector3.ONE*0.2
			var spread := pool.create_tween()
			spread.tween_property(pool, "scale", Vector3.ONE*0.9, 0.24).set_trans(Tween.TRANS_EXPO)
			spread.tween_interval(0.4)
			spread.tween_callback(func(): pool.visible = false)
			_shards(root, Color(0.62, 0.86, 1.0), 9, 1.4, 0.03, 0.85)
			_burst(root, Color(0.72, 0.9, 1.0), 10, 1.15, 0.02)
			_scorch(root, 0.8, 1.6, Vector3(tail.x, 0, tail.z), Color(0.03, 0.04, 0.06), Color(0.55, 0.8, 1), 0.05)
			_ring(root, Vector3(0, 0.05, 0), Color(0.75, 0.9, 1), 2.6, 0.4)
			_ring(root, Vector3(tail.x, 0.05, tail.z), Color(0.75, 0.9, 1), 1.5, 0.25, 0.06)
			_star(root, Vector3.UP*1.1, Color(0.8, 0.92, 1), 1.1)
			hold = 3.0
		"concentration":
			if subject != null:
				Anchor.track(root, subject, Vector3.UP * 1.15)
			var conc_light := OmniLight3D.new()
			conc_light.light_color = Color(0.42, 0.82, 1.0)
			conc_light.light_energy = 2.6
			conc_light.omni_range = 5.0
			conc_light.position = origin - target + Vector3.UP * 1.1
			root.add_child(conc_light)
			var conc_pulse := conc_light.create_tween().set_loops()
			conc_pulse.tween_property(conc_light, "light_energy", 3.6, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			conc_pulse.tween_property(conc_light, "light_energy", 2.6, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			var conc_fade := conc_light.create_tween()
			conc_fade.tween_interval(6.2)
			conc_fade.tween_callback(conc_pulse.kill)
			conc_fade.tween_property(conc_light, "light_energy", 0.0, 0.8)
			for layer_i in 2:
				var flip := FlipbookVFX.new()
				flip.flipbook_texture = CONCENTRATION_TEX
				flip.cols = 8
				flip.rows = 8
				flip.duration = 2.6 if layer_i == 0 else 2.8
				flip.loop = true
				flip.loop_start = 0.36
				flip.loop_ping_pong = true
				flip.auto_free = false
				flip.effect_size = randf_range(2.6, 2.75) if layer_i == 0 else randf_range(2.75, 2.9)
				flip.intensity = 0.92 if layer_i == 0 else 0.38
				flip.tint = Color(0.76, 0.94, 1.0, 0.96) if layer_i == 0 else Color(0.42, 0.76, 1.0, 0.68)
				flip.roll_angle = randf_range(-0.02, 0.02)
				flip.seed = randf_range(0.0, 50.0)
				flip.distortion = 0.002 if layer_i == 0 else 0.005
				flip.edge_softness = 0.14
				flip.camera_offset = 0.44 if layer_i == 0 else -0.12
				flip.billboard = true
				flip.position = origin - target + Vector3(randf_range(-0.02, 0.02), 1.05, randf_range(-0.02, 0.02))
				root.add_child(flip)
				var breathe := flip.create_tween().set_loops()
				breathe.tween_property(flip, "scale", Vector3.ONE * 1.06, 0.85 + float(layer_i) * 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				breathe.tween_property(flip, "scale", Vector3.ONE, 0.85 + float(layer_i) * 0.1).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				flip.fade_out(0.8, 6.2)
			hold = 7.2
	var cleanup := root.create_tween()
	cleanup.tween_interval(hold)
	cleanup.tween_callback(root.queue_free)

static func _mat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = color
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 1.4
	return m

static func _mesh(root: Node3D, shape: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	n.mesh = shape
	n.material_override = _mat(color)
	n.position = pos
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(n)
	return n

static func _ball(root: Node3D, pos: Vector3, color: Color, radius: float) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = radius
	s.height = radius*2
	s.radial_segments = 8
	s.rings = 4
	return _mesh(root, s, pos, color)

static func _fade(n: Node3D, duration: float, delay := 0.0) -> void:
	var t := n.create_tween()
	t.tween_interval(delay)
	t.tween_property(n, "scale", Vector3.ZERO, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)

static func _glow(root: Node3D, pos: Vector3, color: Color, radius: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius * 2.0
	var n := MeshInstance3D.new()
	n.mesh = quad
	var mat := ShaderMaterial.new()
	mat.shader = GLOW
	mat.set_shader_parameter("tint", color)
	n.material_override = mat
	n.position = pos
	root.add_child(n)
	return n

static func _cast_sigil(root: Node3D, pos: Vector3, color: Color) -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(1.65, 1.65)
	var n := MeshInstance3D.new()
	n.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = SIGIL
	mat.set_shader_parameter("tint", color)
	n.material_override = mat
	n.position = pos + Vector3.UP*0.04
	root.add_child(n)
	n.scale = Vector3.ONE * 0.25
	var tween := n.create_tween().set_parallel(true)
	tween.tween_property(n, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(n, "rotation:y", 0.6, 0.75)
	tween.tween_method(func(value): mat.set_shader_parameter("phase", value), 0.0, 1.0, 0.7)

static func _comet(root: Node3D, start: Vector3, end: Vector3, color: Color, count: int, seconds: float) -> void:
	for i in count:
		var offset := Vector3((i-(count-1)*0.5)*0.28, i*0.14, 0)
		var carrier := Node3D.new()
		root.add_child(carrier)
		carrier.position = start + offset
		_ball(carrier, Vector3.ZERO, color.lightened(0.55), 0.11 if count == 1 else 0.075)
		var glow := _glow(carrier, Vector3.ZERO, color, 0.48 if count == 1 else 0.32)
		for j in 7:
			var spark := _ball(carrier, Vector3(randf_range(-0.15,0.15), randf_range(-0.15,0.15), randf_range(-0.15,0.15)), color, 0.035+randf()*0.035)
			var spin := spark.create_tween().set_loops(2)
			spin.tween_property(spark, "position", -spark.position, 0.1)
			spin.tween_property(spark, "position", spark.position, 0.1)
		for j in 6:
			var tail := _glow(carrier, (start-end).normalized()*float(j+1)*0.12, color, 0.23*(1.0-float(j)/8.0))
			tail.material_override.set_shader_parameter("opacity", 0.55-float(j)*0.065)
		var t := carrier.create_tween()
		t.tween_property(carrier, "position", end, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_property(carrier, "scale", Vector3.ZERO, 0.1)

static func _burst(root: Node3D, color: Color, count: int, radius: float, delay: float) -> void:
	var flash := _glow(root, Vector3.UP, color.lightened(0.25), radius*1.1)
	flash.visible = false
	var flash_tween := flash.create_tween()
	flash_tween.tween_interval(delay)
	flash_tween.tween_callback(func(): flash.visible = true)
	flash_tween.tween_property(flash, "scale", Vector3.ONE*1.35, 0.18)
	flash_tween.tween_property(flash, "scale", Vector3.ZERO, 0.18)
	for i in count:
		var a := TAU*i/count
		var n := _ball(root, Vector3.UP, color, 0.07 + randf()*0.07)
		n.visible = false
		var show := n.create_tween()
		show.tween_interval(delay)
		show.tween_callback(func(): n.visible = true)
		var end := Vector3(cos(a)*radius, 1.0 + randf_range(-0.3, 0.8), sin(a)*radius)
		var t := n.create_tween().set_parallel(true)
		t.tween_property(n, "position", end, 0.5).set_delay(delay)
		t.tween_property(n, "scale", Vector3.ZERO, 0.45).set_delay(delay+0.1)

static func _ring(root: Node3D, pos: Vector3, color: Color, radius: float, duration: float, delay := 0.0) -> void:
	var torus := TorusMesh.new()
	torus.inner_radius = 0.9
	torus.outer_radius = 1.0
	var n := _mesh(root, torus, pos, color)
	n.scale = Vector3.ONE*0.05
	n.visible = delay > 0.0
	var t := n.create_tween().set_parallel(true)
	if delay > 0.0:
		t.tween_callback(func(): n.visible = true).set_delay(delay)
	t.tween_property(n, "scale", Vector3.ONE*radius, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).set_delay(delay)
	t.tween_property(n.material_override, "albedo_color:a", 0.0, duration).set_delay(delay+duration*0.4)

static func _spikes(root: Node3D, color: Color, count: int, radius: float, duration: float, delay := 0.0) -> void:
	for i in count:
		# Jittered off the even division: a perfectly radial pattern reads as a
		# tool, and an explosion is not one.
		var a := TAU*i/count + randf_range(-0.6, 0.6)*TAU/count
		var reach := radius*randf_range(0.72, 1.14)
		var cone := CylinderMesh.new()
		cone.top_radius = 0
		cone.bottom_radius = 0.09
		cone.height = randf_range(0.45, 1.0)
		cone.radial_segments = 4
		var n := _mesh(root, cone, Vector3(cos(a)*reach, randf_range(0.18, 0.42), sin(a)*reach), color)
		n.rotation.z = randf_range(-0.5, 0.5)
		n.rotation.x = randf_range(-0.4, 0.4)
		n.scale = Vector3.ZERO
		var t := n.create_tween()
		if delay > 0.0:
			t.tween_interval(delay)
		t.tween_property(n, "scale", Vector3.ONE, 0.2)
		t.tween_interval(duration*0.5)
		t.tween_property(n, "scale", Vector3.ZERO, 0.3)

static func _column(root: Node3D, color: Color, height: float, width: float) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = width
	mesh.bottom_radius = width*0.65
	mesh.height = height
	mesh.radial_segments = 8
	var n := _mesh(root, mesh, Vector3(0, height/2, 0), color)
	_fade(n, 0.6, 0.2)

static func _cloud(root: Node3D, color: Color, count: int, duration: float) -> void:
	for i in count:
		var a := TAU*i/count
		var n := _ball(root, Vector3(cos(a)*0.25, 0.9+randf()*0.5, sin(a)*0.25), color, 0.16+randf()*0.15)
		var t := n.create_tween().set_parallel(true)
		t.tween_property(n, "position", n.position + Vector3(cos(a)*0.5, 0.65, sin(a)*0.5), duration)
		t.tween_property(n, "scale", Vector3.ZERO, duration).set_delay(0.2)

static func _orbits(root: Node3D, color: Color, count: int, duration: float) -> void:
	for i in count:
		var a := TAU*i/count
		var n := _ball(root, Vector3(cos(a)*0.5, 0.5+i*0.13, sin(a)*0.5), color, 0.07)
		var t := n.create_tween().set_parallel(true)
		t.tween_property(n, "position:y", n.position.y+0.8, duration)
		t.tween_property(n, "scale", Vector3.ZERO, 0.3).set_delay(duration-0.3)

static func _glyphs(root: Node3D, color: Color, chars: Array, duration: float) -> void:
	for i in chars.size():
		var label := Label3D.new()
		label.text = chars[i]
		label.font_size = 64
		label.pixel_size = 0.006
		label.modulate = color
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = Vector3((i-(chars.size()-1)*0.5)*0.35, 1.7, 0)
		root.add_child(label)
		var t := label.create_tween().set_parallel(true)
		t.tween_property(label, "position:y", 2.4, duration)
		t.tween_property(label, "modulate:a", 0.0, 0.35).set_delay(duration-0.35)

static func _shield(root: Node3D, color: Color, duration: float) -> void:
	var s := SphereMesh.new()
	s.radius = 0.75
	s.height = 1.8
	var n := _mesh(root, s, Vector3.UP*0.9, color)
	n.scale = Vector3.ONE*0.05
	var t := n.create_tween()
	t.tween_property(n, "scale", Vector3.ONE, 0.15)
	t.tween_interval(duration-0.3)
	t.tween_property(n, "scale", Vector3.ZERO, 0.2)

static func _cage(root: Node3D, color: Color, count: int, duration: float) -> void:
	for i in count:
		var a := TAU*i/count
		var bar := BoxMesh.new()
		bar.size = Vector3(0.08, 1.8, 0.08)
		var n := _mesh(root, bar, Vector3(cos(a)*0.55, 0.9, sin(a)*0.55), color)
		_fade(n, 0.3, duration-0.3)
	_ring(root, Vector3(0, 0.15, 0), color, 0.65, 0.6)

static func _star(root: Node3D, pos: Vector3, color: Color, radius: float) -> void:
	for i in 4:
		var bar := BoxMesh.new()
		bar.size = Vector3(0.09, radius*2, 0.09)
		var n := _mesh(root, bar, pos, color)
		n.rotation.z = PI*i/4
		_fade(n, 0.35, 0.2)

static func _claws(root: Node3D, color: Color, count: int) -> void:
	for i in count:
		var bar := BoxMesh.new()
		bar.size = Vector3(0.07, 1.1, 0.07)
		var n := _mesh(root, bar, Vector3((i-2)*0.18, 1.0, 0), color)
		n.rotation.z = -0.6
		var t := n.create_tween().set_parallel(true)
		t.tween_property(n, "position:y", 0.3, 0.45)
		t.tween_property(n, "scale", Vector3.ZERO, 0.35).set_delay(0.4)

static func _drop(root: Node3D, pos: Vector3, color: Color, duration: float) -> void:
	var n := _ball(root, pos+Vector3.UP*3, color, 0.08)
	var t := n.create_tween()
	t.tween_property(n, "position", pos, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.tween_property(n, "scale", Vector3.ZERO, 0.3)

static func _fan(root: Node3D, offset: Vector3, direction: Vector3, size: float, color: Color) -> void:
	var dir := Vector3(direction.x, 0, direction.z).normalized()
	if dir.length_squared() < 0.01: dir = Vector3.FORWARD
	var side := Vector3(-dir.z, 0, dir.x)
	for i in 7:
		var n := _ball(root, offset+Vector3.UP, color, 0.15)
		var end := offset+dir*size+side*((i-3)*size*0.18)+Vector3.UP*0.6
		var t := n.create_tween().set_parallel(true)
		t.tween_property(n, "position", end, 0.5)
		t.tween_property(n, "scale", Vector3.ZERO, 0.3).set_delay(0.4)

## A camera-facing ribbon along a polyline. UV.x runs across the strand and UV.y
## runs along it, which is the convention the stroke and tether shaders read.
## Built once per shape; a tether that follows an actor rebuilds it per frame.
static func _ribbon(points: PackedVector3Array, width: float, view: Vector3) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var idx := PackedInt32Array()
	var last := maxi(points.size()-1, 1)
	for i in points.size():
		var t := float(i)/float(last)
		var tangent: Vector3 = points[i+1]-points[i] if i+1 < points.size() else points[i]-points[i-1]
		var side := tangent.cross(view).normalized()
		if side.length_squared() < 0.01: side = Vector3.RIGHT
		var half := width*(0.5+0.5*sin(t*PI))+width*0.12
		verts.append(points[i]+side*half)
		verts.append(points[i]-side*half)
		uvs.append(Vector2(0.0, t))
		uvs.append(Vector2(1.0, t))
		if i+1 < points.size():
			var a := i*2
			idx.append(a)
			idx.append(a+1)
			idx.append(a+2)
			idx.append(a+1)
			idx.append(a+3)
			idx.append(a+2)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

## Direction from the effect toward the camera, for ribbons that cannot rebuild
## every frame. Falls back to the showcase's isometric view when there is none,
## which keeps headless renders from collapsing the strand to zero width.
static func _view(root: Node3D) -> Vector3:
	if not root.is_inside_tree():
		return Vector3(0.0, -0.55, 0.83).normalized()
	var camera := root.get_viewport().get_camera_3d()
	if camera == null:
		return Vector3(0.0, -0.55, 0.83).normalized()
	return (camera.global_position-root.global_position).normalized()

## A polyline between two points with the middle pushed off-axis, so a bolt is
## torn rather than straight. Both ends stay fixed.
static func _jagged(from: Vector3, to: Vector3, steps: int, jitter: float, view: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var axis := to-from
	if axis.length_squared() < 0.0001: axis = Vector3.FORWARD
	var side := axis.cross(view).normalized()
	if side.length_squared() < 0.01: side = Vector3.RIGHT
	var up := side.cross(axis).normalized()
	for i in steps+1:
		var t := float(i)/float(steps)
		var point := from.lerp(to, t)
		if i > 0 and i < steps:
			point += side*randf_range(-jitter, jitter)+up*randf_range(-jitter, jitter)*0.45
		out.append(point)
	return out

## A hanging line between two points, for anything that ties two actors
## together. The droop keeps it legible against a busy floor.
static func _sag(from: Vector3, to: Vector3, steps: int, droop: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in steps+1:
		var t := float(i)/float(steps)
		out.append(from.lerp(to, t)+Vector3.UP*(-droop*4.0*t*(1.0-t)))
	return out

static func _lob(root: Node3D, from: Vector3, to: Vector3, color: Color, seconds: float, arc: float) -> void:
	var carrier := Node3D.new()
	root.add_child(carrier)
	carrier.position = from
	_ball(carrier, Vector3.ZERO, color.lightened(0.7), 0.16)
	var halo := _glow(carrier, Vector3.ZERO, color, 0.6)
	halo.material_override.set_shader_parameter("opacity", 0.9)
	# The array holds the step counter on purpose: a lambda copies the locals it
	# captures, so a plain float here would restart on every call.
	var next := [0.0]
	var step := func(k: float):
		var at := from.lerp(to, k)+Vector3.UP*(arc*4.0*k*(1.0-k))
		carrier.position = at
		if k >= next[0]:
			next[0] += 0.07
			_fade(_ball(root, at, color.lightened(0.2), 0.06+randf()*0.04), 0.26)
	var t := carrier.create_tween()
	t.tween_method(step, 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	t.tween_property(carrier, "scale", Vector3.ZERO, 0.1)

## The detonation: one shell is what makes a blast read as a lens flare, so this
## stacks three that arrive a few frames apart on independent seeds, licks fire out of
## the base, and leaves hot ash rising behind the fade. A white core flash and a light
## lift the surrounding snow so the blast changes the room instead of only drawing over
## it.
static func _blast(root: Node3D, core: Color, rim: Color, radius: float, delay: float) -> void:
	# The flame fills most of the area, not all of it. The shockwave ring and the scorch
	# already cover the radius the save is rolled for, so the fire itself can stay about
	# three fifths of that. A shell that spans the whole damage disc is what made this
	# read as a balloon, and it dwarfed every other row in the kit.
	var ball := radius * 0.6
	var centre := Vector3.UP * radius * 0.4
	_shell(root, centre, core, rim, ball, delay, 0.34, 4, Vector3.ONE)
	# Secondary eruptions, smaller and off-centre. They are what keep the silhouette
	# changing after the first pop, which is the difference between a blast that
	# detonates and a blast that blinks.
	_shell(root, centre + Vector3(ball * 0.5, radius * 0.1, -ball * 0.34),
			core.lightened(0.1), rim, ball * 0.55, delay + 0.11, 0.5, 3, Vector3.ONE)
	_shell(root, centre + Vector3(-ball * 0.44, radius * 0.02, ball * 0.4),
			core, rim.darkened(0.12), ball * 0.44, delay + 0.19, 0.55, 3, Vector3.ONE)
	# Thick base, tapering reach: the tongues are the stylised-fire shape, and they are
	# the only part of the effect that still moving when the shell has dissolved.
	for i in 5:
		var a := TAU * float(i) / 5.0 + randf_range(-0.35, 0.35)
		var out := ball * randf_range(0.4, 0.72)
		_shell(root, Vector3(cos(a) * out, radius * 0.22, sin(a) * out), core, rim,
				ball * randf_range(0.18, 0.28), delay + 0.2 + float(i) * 0.05, 0.5, 3,
				Vector3(0.8, randf_range(1.7, 2.4), 0.8))
	var flash := _glow(root, centre, core.lightened(0.4), radius * 0.55)
	flash.visible = false
	flash.scale = Vector3.ONE * 0.2
	# One light, and it stops trying to light the whole map. The range was radius*5,
	# which on a 6.1 m fireball is a 30 m lamp - every dynamic light re-renders the
	# scene in the compatibility forward path, and the brief says to avoid them.
	var light := OmniLight3D.new()
	light.light_color = rim
	light.light_energy = 0.0
	light.light_specular = 0.0
	light.omni_range = radius * 1.5
	light.position = centre
	root.add_child(light)
	var grow := root.create_tween()
	grow.tween_interval(delay)
	grow.tween_callback(func(): flash.visible = true)
	pop(flash, 1.7, 0.14, 0.34, grow)
	var lamp := light.create_tween()
	lamp.tween_interval(delay)
	lamp.tween_property(light, "light_energy", 1.9, 0.05)
	lamp.tween_property(light, "light_energy", 0.0, 0.55).set_trans(Tween.TRANS_EXPO)


## One displaced, posterised fire shell. `stretch` lets a caller pull the same lumpy
## sphere into a flame tongue instead of a ball.
static func _shell(root: Node3D, at: Vector3, core: Color, rim: Color, radius: float,
		delay: float, lobe: float, steps: int, stretch: Vector3) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	# Deliberately coarse: the lobes are quantised, so a dense sphere would only add
	# vertices that land inside the same step and a rounder silhouette.
	mesh.radial_segments = 12
	mesh.rings = 6
	var mat := ShaderMaterial.new()
	mat.shader = BLAST
	mat.set_shader_parameter("core_color", core)
	mat.set_shader_parameter("rim_color", rim)
	mat.set_shader_parameter("lobes", lobe)
	mat.set_shader_parameter("bands", steps)
	mat.set_shader_parameter("churn", randf_range(2.1, 3.4))
	mat.set_shader_parameter("seed", randf() * 90.0)
	var n := MeshInstance3D.new()
	n.mesh = mesh
	n.material_override = mat
	n.position = at
	n.scale = stretch * 0.08
	n.visible = false
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(n)
	var t := root.create_tween()
	t.tween_interval(delay)
	t.tween_callback(func(): n.visible = true)
	# Pop, then burn: the shell reaches its radius fast and spends the rest of its life
	# dissolving upward, which is what a blast looks like. Growing all the way to the
	# fade made it a flash rather than a fire.
	t.tween_method(func(v: float):
		mat.set_shader_parameter("growth", v)
		n.scale = stretch * (0.08 + v * radius), 0.0, 1.0, 0.46).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	t.tween_method(func(v: float): mat.set_shader_parameter("opacity", v), 1.0, 0.0, 0.66).set_trans(Tween.TRANS_QUAD)
	t.tween_callback(func(): n.visible = false)
	return n


## The impact point lights up just before the shell arrives. Without this beat the
## detonation has no cause and reads as something appearing out of nowhere.
static func _prelight(root: Node3D, at: Vector3, color: Color, radius: float, delay: float) -> void:
	var seed_light := _glow(root, at, color.lightened(0.55), radius * 0.18)
	seed_light.visible = false
	seed_light.scale = Vector3.ONE * 0.25
	var t := root.create_tween()
	t.tween_interval(maxf(delay - 0.18, 0.0))
	t.tween_callback(func(): seed_light.visible = true)
	t.tween_property(seed_light, "scale", Vector3.ONE * 0.95, 0.18).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func(): seed_light.visible = false)
	# Embers falling inward, so the charge looks gathered rather than switched on.
	for i in 4:
		var a := TAU * float(i) / 4.0 + randf_range(0.0, 0.9)
		var mote := _ball(root, at + Vector3(cos(a), randf_range(0.4, 1.0), sin(a)) * radius * 0.8,
				color.lightened(0.3), 0.06)
		var pull := mote.create_tween()
		pull.tween_interval(maxf(delay - 0.26, 0.0))
		pull.tween_property(mote, "position", at, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		pull.tween_callback(mote.queue_free)


## Hot ash left above the blast. This is the "something left behind" beat: the fire is
## gone but the air is still occupied, which is what stops a short spell from feeling
## like it was cut off. Same shell shader with two dark bands, so smoke costs no new
## shader and no texture.
static func _ash(root: Node3D, at: Vector3, radius: float, delay: float) -> void:
	for i in 3:
		var puff := _shell(root, at + Vector3(randf_range(-1, 1), randf_range(0.1, 0.6),
				randf_range(-1, 1)) * radius * 0.34, Color(0.11, 0.1, 0.095),
				Color(0.22, 0.19, 0.17), radius * randf_range(0.2, 0.3),
				delay + 0.52 + float(i) * 0.15, 0.45, 2, Vector3.ONE)
		var drift := puff.create_tween()
		drift.tween_interval(delay + 0.5)
		drift.tween_property(puff, "position", puff.position + Vector3.UP * radius * 0.95
				+ Vector3(randf_range(-0.3, 0.3), 0.0, randf_range(-0.3, 0.3)), 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## The blast bends the background it sits in front of. Costs a screen-texture resolve
## while visible, so it is used once, on the largest impact in the kit.
static func _haze(root: Node3D, at: Vector3, radius: float, delay: float, seconds: float) -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * radius * 1.5
	var mat := ShaderMaterial.new()
	mat.shader = HAZE
	mat.set_shader_parameter("strength", 0.03)
	mat.set_shader_parameter("swirl", 6.5)
	var n := MeshInstance3D.new()
	n.mesh = quad
	n.material_override = mat
	n.position = at
	n.visible = false
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(n)
	# QuadMesh has no billboard flag in 4.7 - that lives on StandardMaterial3D, and this
	# is a ShaderMaterial - so the card is turned at the camera once, on the same
	# fixed-isometric assumption every _glow card in the kit already makes.
	n.look_at(n.global_position + _view(root))
	var t := root.create_tween()
	t.tween_interval(delay)
	t.tween_callback(func(): n.visible = true)
	t.tween_method(func(v: float): mat.set_shader_parameter("life", v), 1.0, 0.0, seconds).set_trans(Tween.TRANS_SINE)
	t.tween_callback(func(): n.visible = false)


## One or two frames of full-field light, parented to whatever camera exists. This is
## the beat that makes a strike land as an event instead of an animation, and it is
## almost free: one quad that is gone before the eye can find its edge.
static func _screen_flash(root: Node3D, color: Color, energy: float, seconds: float) -> void:
	var vp := root.get_viewport()
	var cam := vp.get_camera_3d() if vp != null else null
	if cam == null:
		return
	var dist := 0.6
	var half := tan(deg_to_rad(cam.fov * 0.5)) * dist
	var quad := QuadMesh.new()
	quad.size = Vector2(half * 2.2, half * 2.2)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(color.r, color.g, color.b, 0.0)
	mat.vertex_color_use_as_albedo = true
	var n := MeshInstance3D.new()
	n.mesh = quad
	n.material_override = mat
	n.position = Vector3(0.0, 0.0, -dist)
	cam.add_child(n)
	var t := n.create_tween()
	t.tween_property(mat, "albedo_color:a", energy, 0.016)
	t.tween_property(mat, "albedo_color:a", 0.0, seconds).set_trans(Tween.TRANS_EXPO)
	t.tween_callback(n.queue_free)


## Scale a mesh up and back down on an existing tween so a flash pops instead of easing.
static func pop(target: Node3D, up: float, attack: float, decay: float, into: Tween) -> void:
	into.tween_property(target, "scale", Vector3.ONE * up, attack).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	into.tween_property(target, "scale", Vector3.ZERO, decay).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)

## The burned record of an impact. This is the kit's only alpha-blended surface:
## additive light can only ever brighten, so without it every ground effect
## vanishes over snow.
static func _scorch(root: Node3D, radius: float, seconds: float, at: Vector3, mark: Color, ember: Color, delay := 0.0) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(radius, radius)
	var mat := ShaderMaterial.new()
	mat.shader = SCORCH
	mat.set_shader_parameter("mark_color", mark)
	mat.set_shader_parameter("ember_color", ember)
	mat.set_shader_parameter("spread", 0.9)
	mat.set_shader_parameter("seed", randf()*100.0)
	var n := MeshInstance3D.new()
	n.mesh = plane
	n.material_override = mat
	n.position = at+Vector3.UP*0.03
	n.visible = delay <= 0.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(n)
	var t := n.create_tween()
	if delay > 0.0:
		t.tween_interval(delay)
		t.tween_callback(func(): n.visible = true)
	t.tween_method(func(v: float): mat.set_shader_parameter("life", v), 1.0, 0.0, seconds)

## A strike: spine, branches and a re-strike, each of them redrawn several times while
## they are on screen. Real lightning never takes the same path twice, so replaying one
## drawing is what made the old bolt look like a bent wire.
static func _bolt(root: Node3D, from: Vector3, to: Vector3, color: Color, width: float, seconds: float, forks := 3) -> void:
	# The bolt is drawn to the length the rules cover, so the kink spacing and the
	# sideways throw of the forks have to follow it. Left fixed, a long cast reads
	# as a straight bar instead of lightning. The baseline is the showcase's run,
	# so a bolt that length looks exactly as it did before.
	var span := from.distance_to(to)
	var axis := (to - from).normalized()
	var lean := clampf(span / 9.0, 1.0, 2.2)
	var steps := clampi(int(span / 1.2), 12, 34)
	# Many small kinks read as lightning; a few large ones read as a bent bar. The
	# channel is 1.5 m wide for a 100-foot bolt, so the deviation is capped at a third
	# of it and the length is carried by the kink count instead.
	var jitter := minf(0.22 * lean, 0.5)
	# 0.3-0.4 s is the useful lifetime for a bolt. Past half a second lightning stops
	# reading as a discharge and starts reading as a ribbon, however well it is drawn.
	_discharge(root, from, to, color, width, minf(seconds, 0.38), 5, 0.0, jitter, steps)
	# Branches swing about the vertical axis and dive for the floor. They inherit the
	# length still ahead of them, but capped, because a fork that reaches 12 metres
	# stitches ground the spell does not damage - rotating the spine about its own
	# binormal instead threw one 7 metres into the air.
	for i in forks:
		var along := clampf(0.16 + float(i) * (0.66 / float(maxi(forks, 1))) + randf_range(-0.05, 0.05), 0.05, 0.9)
		var at := from.lerp(to, along)
		var swing := (TAU / 6.0) * (1.0 if i % 2 == 0 else -1.0) * randf_range(0.5, 1.1)
		var reach := minf(span * (1.0 - along) * randf_range(0.16, 0.3), 3.4)
		var dir := (axis.rotated(Vector3.UP, swing) + Vector3.DOWN * randf_range(0.3, 0.75)).normalized()
		var finish := at + dir * reach
		finish.y = maxf(finish.y, 0.06)
		_discharge(root, at, finish, color, width * 0.42, randf_range(0.2, 0.3), 3,
				randf_range(0.0, 0.07), jitter * 1.3, clampi(int(reach / 0.9), 4, 10))
	# The second return stroke. Lightning flickers because the channel discharges more
	# than once, and a thinner, brighter path a tenth of a second later is the cheapest
	# way to sell that the sky actually did something.
	_discharge(root, from, to, color.lightened(0.25), width * 0.55, 0.2, 3, 0.14, jitter * 1.35, steps)


## One stroke that is redrawn instead of faded. Three passes share the same path: a
## near-black cut that punches a hole in the floor, a wide dim halo, and a thin core. The
## additive layers sum along the middle, so the core goes white on its own while the
## edges keep the tint - the white-hot-centre-with-coloured-glow look, for free. At the
## isometric camera distance a thin core alone is a handful of pixels, which is why the
## halo carries the effect's screen presence at gameplay distance, and is sized to the
## Line's own width - 1.5 metres for a 100-foot bolt - so a bolder read costs no extra
## ground the spell does not damage.
static func _discharge(root: Node3D, from: Vector3, to: Vector3, color: Color, width: float, seconds: float, flickers: int, delay: float, jitter: float, steps: int) -> void:
	var view := _view(root)
	var cut := ShaderMaterial.new()
	cut.shader = CUT
	cut.set_shader_parameter("stroke_width", 0.75)
	cut.set_shader_parameter("flicker_seed", randf() * 100.0)
	var halo := ShaderMaterial.new()
	halo.shader = STROKE
	halo.set_shader_parameter("tint", color)
	halo.set_shader_parameter("stroke_width", 0.5)
	var core := ShaderMaterial.new()
	core.shader = STROKE
	core.set_shader_parameter("tint", color)
	core.set_shader_parameter("stroke_width", clampf(width * 1.8, 0.12, 0.45))
	# The cut sits a little further from the camera so the additive passes composite on
	# top of a hole in the floor rather than trying to out-shine it.
	var shade := MeshInstance3D.new()
	shade.material_override = cut
	shade.position = -view * 0.02
	var bloom := MeshInstance3D.new()
	bloom.material_override = halo
	var filament := MeshInstance3D.new()
	filament.material_override = core
	for n in [shade, bloom, filament]:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		root.add_child(n)
	var drawn := [-1]
	# Hard brightness steps rather than a smooth fade: a bolt flickers, and the frame it
	# drops out on is as much of the read as the path is. Kept off the floor, though -
	# steps that dip below about 0.6 make a 0.3 s effect readable only if the player
	# happens to be looking at the bright frames.
	var ladder := [1.0, 0.62, 0.95, 0.7, 0.85, 0.72]
	var hit := func(k: float):
		var frame := int(k * float(flickers))
		if frame != drawn[0]:
			drawn[0] = frame
			var points := _jagged(from, to, steps, jitter, view)
			shade.mesh = _ribbon(points, width * 2.0, view)
			bloom.mesh = _ribbon(points, width * 4.2, view)
			filament.mesh = _ribbon(points, width, view)
			var seed := randf() * 100.0
			for m in [cut, halo, core]:
				m.set_shader_parameter("flicker_seed", seed)
		var lit: float = ladder[mini(frame, ladder.size() - 1)]
		cut.set_shader_parameter("life", lit)
		halo.set_shader_parameter("life", lit * 0.7)
		core.set_shader_parameter("life", lit)
		shade.visible = lit > 0.05
		bloom.visible = lit > 0.05
		filament.visible = lit > 0.05
	var t := root.create_tween()
	if delay > 0.0:
		t.tween_interval(delay)
	t.tween_method(hit, 0.0, 1.0, seconds)
	t.tween_callback(func():
		for n in [shade, bloom, filament]:
			n.visible = false)

## The house signature the kit never had: chunky gem chips instead of round
## particles. Every concept board in assets/concepts/effects scatters faceted
## diamonds for its debris, which is what makes the art read as crafted rather
## than generated.
static func _shards(root: Node3D, color: Color, count: int, radius: float, delay: float, seconds := 0.9) -> void:
	for i in count:
		var gem := PrismMesh.new()
		var wide := 0.13+randf()*0.11
		# 4.7.2 exposes left_to_right as a float and has no top_to_bottom, so the
		# diamond's proportions have to come out of size, not a second taper.
		gem.size = Vector3(wide, wide*randf_range(1.7, 2.8), wide)
		gem.left_to_right = randf_range(0.05, 0.4)
		var a := TAU*i/count+randf_range(-0.55, 0.55)*TAU/count
		var n := _mesh(root, gem, Vector3(cos(a)*radius*0.3, randf_range(0.35, 1.5), sin(a)*radius*0.3), color.lightened(randf()*0.3))
		n.rotation = Vector3(randf()*TAU, randf()*TAU, randf()*TAU)
		n.scale = Vector3.ONE*randf_range(0.5, 0.9)
		n.visible = delay <= 0.0
		var t := n.create_tween()
		if delay > 0.0:
			t.tween_interval(delay)
			t.tween_callback(func(): n.visible = true)
		t.set_parallel(true)
		t.tween_property(n, "position", n.position+Vector3(cos(a)*radius, randf_range(0.5, 1.9), sin(a)*radius),
				seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(n, "rotation:x", n.rotation.x+randf_range(-5.0, 5.0), seconds)
		t.tween_property(n, "rotation:z", n.rotation.z+randf_range(-5.0, 5.0), seconds)
		t.tween_property(n, "scale", Vector3.ZERO, seconds).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

## A held spell's line of light. The far end follows the subject through a
## SeahillEffectAnchor, so walking away drags the tether instead of leaving it
## standing where the target used to be.
static func _tether(root: Node3D, from: Vector3, subject: Node3D, color: Color, seconds: float, struck: bool) -> void:
	var anchor: SeahillEffectAnchor = Anchor.track(root, subject, Vector3.UP*1.15) if subject != null else Anchor.pinned(root, Vector3.UP*1.15)
	var mat := ShaderMaterial.new()
	mat.shader = TETHER
	mat.set_shader_parameter("tint", color)
	mat.set_shader_parameter("strands", 3.0)
	var n := MeshInstance3D.new()
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(n)
	# Same two halves as a stroke: the line needs a dark edge to hold its shape
	# against snow, or it reads as a smear of nothing.
	var cut := ShaderMaterial.new()
	cut.shader = CUT
	cut.set_shader_parameter("cut_color", Color(0.03, 0.05, 0.09, 1.0))
	cut.set_shader_parameter("stroke_width", 0.85)
	cut.set_shader_parameter("strength", 0.5)
	cut.set_shader_parameter("life", 0.5)
	var shade := MeshInstance3D.new()
	shade.material_override = cut
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shade)
	var redraw := func(_delta: float):
		var view := _view(root)
		var strand := _sag(from, anchor.point()-root.global_position, 12, 0.26)
		n.mesh = _ribbon(strand, 0.11, view)
		shade.mesh = _ribbon(strand, 0.3, view)
		shade.position = -view*0.02
	anchor.on_frame = redraw
	redraw.call(0.0)
	# The far cap is parented to the anchor, so it travels for free.
	_glow(anchor, Vector3.ZERO, color, 0.26).material_override.set_shader_parameter("opacity", 0.75)
	_ball(root, from, color.lightened(0.6), 0.1)
	var fade := root.create_tween()
	fade.tween_method(func(v: float): mat.set_shader_parameter("opacity", v), 0.0, 1.0, 0.35)
	fade.tween_interval(maxf(seconds-1.0, 0.2))
	fade.tween_method(func(v: float): mat.set_shader_parameter("opacity", v), 1.0, 0.0, 0.65)
	if struck:
		var punch := root.create_tween()
		punch.tween_method(func(v: float): mat.set_shader_parameter("pulse", v), 1.0, 0.0, 0.6).set_delay(0.3)
