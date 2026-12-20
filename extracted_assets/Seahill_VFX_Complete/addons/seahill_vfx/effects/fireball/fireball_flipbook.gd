class_name FireballFlipbook
extends Node3D
## Caster-to-target Fireball sequence with per-cast randomness: a soft glowing
## orb and turbulent GPU ember trail, followed by multi-layered randomized
## flipbook bursts, streaked impact sparks, and a warm floor flash light.

const FLIPBOOK_TEX := preload("res://addons/seahill_vfx/effects/fireball/fireball_flipbook.webp")
const FLIGHT_TIME := 0.36
const BLAST_DURATION := 0.95

var _elapsed: float = 0.0
var _flight: float = FLIGHT_TIME
var _total_life: float = FLIGHT_TIME + BLAST_DURATION + 0.55
var _start_local: Vector3
var _end_local: Vector3
var _arc_height: float = 0.45
var _projectile: Node3D
var _trail_particles: GPUParticles3D
var _impact_sparks: GPUParticles3D
var _impact_triggered: bool = false
var _flash_light: OmniLight3D


func _arc_pos(t: float) -> Vector3:
	var clamped := clampf(t, 0.0, 1.0)
	return _start_local.lerp(_end_local, clamped) + Vector3.UP * (sin(clamped * PI) * _arc_height)


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < _flight:
		var t := clampf(_elapsed / _flight, 0.0, 1.0)
		if _projectile != null:
			_projectile.position = _arc_pos(t)
		if _flash_light != null:
			_flash_light.position = _arc_pos(t)
			_flash_light.light_energy = 2.4
			_flash_light.omni_range = 5.0
	else:
		if not _impact_triggered:
			_impact_triggered = true
			if _projectile != null:
				_projectile.visible = false
			if _trail_particles != null:
				_trail_particles.emitting = false
			if _impact_sparks != null:
				_impact_sparks.emitting = true
		if _flash_light != null:
			_flash_light.position = Vector3.UP * 1.15
			_flash_light.omni_range = 7.2
			var blast_t := clampf((_elapsed - _flight) / 0.78, 0.0, 1.0)
			_flash_light.light_energy = 5.0 * pow(1.0 - blast_t, 2.0)

	if _elapsed >= _total_life:
		queue_free()


func _make_soft_glow_texture() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 0.85, 0.5, 0.45), Color(1.0, 0.4, 0.0, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.38, 1.0])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.width = 64
	tex.height = 64
	return tex


func _make_spark_material(tex: Texture2D, color: Color, align_velocity: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED if not align_velocity else BaseMaterial3D.BILLBOARD_DISABLED
	mat.albedo_texture = tex
	mat.albedo_color = color
	mat.vertex_color_use_as_albedo = true
	return mat


func _make_color_ramp() -> GradientTexture1D:
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(1.0, 0.96, 0.75, 1.0),
		Color(1.0, 0.55, 0.14, 0.85),
		Color(0.85, 0.22, 0.04, 0.0),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	return ramp


func _make_scale_curve() -> CurveTexture:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.6))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	var tex := CurveTexture.new()
	tex.curve = curve
	return tex


func _add_flipbook_layer(
	offset: Vector3,
	p_size: float,
	p_duration: float,
	p_delay: float,
	p_intensity: float,
	p_tint: Color,
	p_distortion: float,
	p_camera_offset: float
) -> void:
	var layer := FlipbookVFX.new()
	layer.flipbook_texture = FLIPBOOK_TEX
	layer.cols = 8
	layer.rows = 8
	layer.duration = p_duration
	layer.delay = p_delay
	layer.effect_size = p_size
	layer.intensity = p_intensity
	layer.tint = p_tint
	layer.roll_angle = randf_range(-0.08, 0.08)
	layer.seed = randf_range(0.0, 50.0)
	layer.distortion = p_distortion
	layer.edge_softness = 0.14
	layer.camera_offset = p_camera_offset
	layer.billboard = true
	layer.auto_free = false
	layer.position = offset
	add_child(layer)


func _setup(origin: Vector3, target: Vector3, _size: float) -> void:
	_start_local = (origin - target) + Vector3.UP * 1.15
	_end_local = Vector3.UP * 1.0
	_arc_height = randf_range(0.35, 0.65)
	var glow_tex := _make_soft_glow_texture()
	var ramp_tex := _make_color_ramp()
	var scale_tex := _make_scale_curve()

	# Beat 1: soft glowing orb + turbulent GPU ember trail.
	_projectile = Node3D.new()
	_projectile.position = _start_local
	add_child(_projectile)

	var orb_mat := StandardMaterial3D.new()
	orb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	orb_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	orb_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	orb_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	orb_mat.albedo_texture = glow_tex
	orb_mat.albedo_color = Color(1.0, 0.72, 0.28, 1.0)
	var orb_quad := QuadMesh.new()
	orb_quad.size = Vector2(0.75, 0.75)
	var orb_node := MeshInstance3D.new()
	orb_node.mesh = orb_quad
	orb_node.material_override = orb_mat
	orb_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_projectile.add_child(orb_node)

	var trail_proc := ParticleProcessMaterial.new()
	trail_proc.direction = Vector3(0.0, 0.3, 0.0)
	trail_proc.spread = 32.0
	trail_proc.initial_velocity_min = 0.3
	trail_proc.initial_velocity_max = 1.1
	trail_proc.gravity = Vector3(0.0, 0.5, 0.0)
	trail_proc.turbulence_enabled = true
	trail_proc.turbulence_noise_strength = 1.4
	trail_proc.turbulence_noise_scale = 2.5
	trail_proc.scale_min = 0.6
	trail_proc.scale_max = 1.3
	trail_proc.scale_curve = scale_tex
	trail_proc.color_ramp = ramp_tex

	var trail_quad := QuadMesh.new()
	trail_quad.size = Vector2(0.24, 0.24)
	trail_quad.material = _make_spark_material(glow_tex, Color.WHITE, false)

	_trail_particles = GPUParticles3D.new()
	_trail_particles.amount = 52
	_trail_particles.lifetime = 0.34
	_trail_particles.local_coords = false
	_trail_particles.process_material = trail_proc
	_trail_particles.draw_pass_1 = trail_quad
	_projectile.add_child(_trail_particles)

	# Beat 2a: 2 upright 3/4-grounded flipbook layers wrapping both in front of and behind the target.
	_add_flipbook_layer(
		Vector3(randf_range(-0.08, 0.08), 1.60, randf_range(-0.08, 0.08)),
		randf_range(4.2, 4.6),
		BLAST_DURATION,
		_flight,
		1.10,
		Color(1.0, 0.88, 0.65, 0.96),
		0.014,
		0.48
	)
	_add_flipbook_layer(
		Vector3(randf_range(-0.18, 0.18), 1.72, randf_range(-0.18, 0.18)),
		randf_range(4.5, 5.0),
		BLAST_DURATION + 0.12,
		_flight + 0.05,
		0.62,
		Color(1.0, 0.54, 0.16, 0.72),
		0.024,
		-0.15
	)

	# Beat 2b: velocity-streaked glowing sparks spraying outward with turbulence.
	var burst_proc := ParticleProcessMaterial.new()
	burst_proc.particle_flag_align_y = true
	burst_proc.direction = Vector3(0.0, 0.65, 0.0)
	burst_proc.spread = 180.0
	burst_proc.initial_velocity_min = 2.4
	burst_proc.initial_velocity_max = 6.2
	burst_proc.gravity = Vector3(0.0, -4.5, 0.0)
	burst_proc.damping_min = 1.8
	burst_proc.damping_max = 3.2
	burst_proc.turbulence_enabled = true
	burst_proc.turbulence_noise_strength = 1.8
	burst_proc.turbulence_noise_scale = 2.0
	burst_proc.scale_min = 0.5
	burst_proc.scale_max = 1.25
	burst_proc.scale_curve = scale_tex
	burst_proc.color_ramp = ramp_tex

	var burst_quad := QuadMesh.new()
	burst_quad.size = Vector2(0.10, 0.34)
	burst_quad.material = _make_spark_material(glow_tex, Color.WHITE, true)

	_impact_sparks = GPUParticles3D.new()
	_impact_sparks.position = Vector3.UP * 1.0
	_impact_sparks.amount = 44
	_impact_sparks.lifetime = 0.55
	_impact_sparks.one_shot = true
	_impact_sparks.explosiveness = 0.92
	_impact_sparks.emitting = false
	_impact_sparks.process_material = burst_proc
	_impact_sparks.draw_pass_1 = burst_quad
	add_child(_impact_sparks)

	# Shared warm light: travels under the orb in flight, then flashes on the ground at impact.
	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(1.0, 0.52, 0.14)
	_flash_light.light_energy = 2.4
	_flash_light.omni_range = 5.0
	_flash_light.position = _start_local
	add_child(_flash_light)


static func spawn(parent: Node, origin: Vector3, target: Vector3, size: float = 6.1) -> Node3D:
	var root := new()
	root.name = "Flipbook_fireball"
	parent.add_child(root)
	if root.is_inside_tree():
		root.global_position = target
	else:
		root.position = target
	root._setup(origin, target, size)
	return root
