class_name LightningBolt
extends Node3D
## Lightning Bolt presentation: horizontal caster-to-target lightning discharge,
## target electrical burst, double-strobing flash light, and electric sparks.

const FLIPBOOK_TEX := preload("res://addons/seahill_vfx/effects/lightning_bolt/lightning_bolt_flipbook.webp")
const DURATION := 1.05

var _elapsed: float = 0.0
var _flash_light: OmniLight3D


func _process(delta: float) -> void:
	_elapsed += delta
	if _flash_light != null:
		# Double-strobe electric flash matching the two strike pulses in the flipbook.
		var strobe := 0.0
		if _elapsed < 0.28:
			strobe = 5.5 * (1.0 - _elapsed / 0.28)
		elif _elapsed >= 0.34 and _elapsed < 0.68:
			strobe = 4.2 * (1.0 - (_elapsed - 0.34) / 0.34)
		_flash_light.light_energy = strobe

	if _elapsed >= 1.35:
		queue_free()


func _make_spark_material(tex: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_DISABLED
	mat.albedo_texture = tex
	mat.vertex_color_use_as_albedo = true
	return mat


func _setup(origin: Vector3, target: Vector3) -> void:
	var flat_delta := Vector3(target.x - origin.x, 0.0, target.z - origin.z)
	var dist := maxf(flat_delta.length(), 2.0)
	var dir := flat_delta.normalized() if flat_delta.length_squared() > 0.001 else Vector3.RIGHT
	var z_axis := dir.cross(Vector3.UP).normalized()
	if z_axis.length_squared() < 0.001:
		z_axis = Vector3.BACK

	# Layer 1: horizontal caster-to-target lightning line (crossed 3D quads).
	var bolt_line := Node3D.new()
	bolt_line.name = "BoltLine"
	bolt_line.position = (origin - target) + Vector3.UP * 1.15
	bolt_line.basis = Basis(dir, Vector3.UP, z_axis)
	add_child(bolt_line)

	var pitches := [-22.0, -72.0]
	for i in pitches.size():
		var line_fx := FlipbookVFX.new()
		line_fx.flipbook_texture = FLIPBOOK_TEX
		line_fx.cols = 8
		line_fx.rows = 8
		line_fx.duration = DURATION + float(i) * 0.08
		line_fx.effect_size = dist * 1.25
		line_fx.intensity = 1.25 if i == 0 else 0.75
		line_fx.tint = Color(0.88, 0.96, 1.0, 0.98) if i == 0 else Color(0.55, 0.84, 1.0, 0.78)
		line_fx.seed = randf_range(0.0, 50.0)
		line_fx.distortion = 0.006 if i == 0 else 0.012
		line_fx.edge_softness = 0.10
		line_fx.billboard = false
		line_fx.auto_free = false
		line_fx.position = Vector3(dist * 0.52, 0.0, 0.0)
		line_fx.rotation_degrees = Vector3(pitches[i], 0.0, 45.0)
		bolt_line.add_child(line_fx)

	# Layer 2: crackling electrical burst centered on the target.
	var target_burst := FlipbookVFX.new()
	target_burst.flipbook_texture = FLIPBOOK_TEX
	target_burst.cols = 8
	target_burst.rows = 8
	target_burst.duration = DURATION
	target_burst.delay = 0.04
	target_burst.effect_size = 2.8
	target_burst.intensity = 0.95
	target_burst.tint = Color(0.82, 0.95, 1.0, 0.92)
	target_burst.roll_angle = randf_range(-0.15, 0.15)
	target_burst.seed = randf_range(0.0, 50.0)
	target_burst.distortion = 0.012
	target_burst.edge_softness = 0.22
	target_burst.camera_offset = 0.44
	target_burst.billboard = true
	target_burst.auto_free = false
	target_burst.position = Vector3.UP * 1.15
	add_child(target_burst)

	# Electric radial sparks.
	var grad := Gradient.new()
	grad.colors = PackedColorArray([Color(1.0, 1.0, 1.0, 1.0), Color(0.65, 0.9, 1.0, 0.5), Color(0.35, 0.7, 1.0, 0.0)])
	grad.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	var glow_tex := GradientTexture2D.new()
	glow_tex.gradient = grad
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.5)
	glow_tex.fill_to = Vector2(0.5, 0.0)
	glow_tex.width = 64
	glow_tex.height = 64

	var burst_proc := ParticleProcessMaterial.new()
	burst_proc.particle_flag_align_y = true
	burst_proc.direction = Vector3(0.0, 0.5, 0.0)
	burst_proc.spread = 180.0
	burst_proc.initial_velocity_min = 3.0
	burst_proc.initial_velocity_max = 7.0
	burst_proc.gravity = Vector3(0.0, -4.0, 0.0)
	burst_proc.damping_min = 2.0
	burst_proc.damping_max = 3.5
	burst_proc.scale_min = 0.5
	burst_proc.scale_max = 1.2

	var spark_quad := QuadMesh.new()
	spark_quad.size = Vector2(0.08, 0.36)
	spark_quad.material = _make_spark_material(glow_tex)

	var sparks := GPUParticles3D.new()
	sparks.position = Vector3.UP * 1.0
	sparks.amount = 36
	sparks.lifetime = 0.45
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.process_material = burst_proc
	sparks.draw_pass_1 = spark_quad
	add_child(sparks)

	_flash_light = OmniLight3D.new()
	_flash_light.light_color = Color(0.62, 0.86, 1.0)
	_flash_light.light_energy = 5.5
	_flash_light.omni_range = 8.5
	_flash_light.position = (origin - target) * 0.5 + Vector3.UP * 1.3
	add_child(_flash_light)


static func spawn(parent: Node, origin: Vector3, target: Vector3, _size: float = 9.0) -> Node3D:
	var bolt := new()
	bolt.name = "Flipbook_lightning_bolt"
	parent.add_child(bolt)
	if bolt.is_inside_tree():
		bolt.global_position = target
	else:
		bolt.position = target
	bolt._setup(origin, target)
	return bolt
