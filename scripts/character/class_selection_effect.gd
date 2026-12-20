class_name ClassSelectionEffect
extends Node3D

## Reusable class-specific 3D VFX controller for the Character Selection lobby.
## Combines GPUParticles3D, glowing StandardMaterial3D rings/rays, and Tween timing
## while keeping particle counts optimized and cleaning up cleanly on switch/exit.

@export_enum("warrior", "mage", "archer", "thief", "cleric") var class_id: String = "warrior"

var _ring_mesh: MeshInstance3D
var _ring_mat: StandardMaterial3D
var _secondary_mesh: MeshInstance3D
var _secondary_mat: StandardMaterial3D
var _particles_main: GPUParticles3D
var _particles_accent: GPUParticles3D
var _accent_light: OmniLight3D
var _tween: Tween
var _built: bool = false

static var _cached_glow_tex: Texture2D


func _ready() -> void:
	_build_vfx()
	play_effect()


func _exit_tree() -> void:
	stop_effect()


func play_effect() -> void:
	if not _built:
		_build_vfx()
	stop_effect()

	if _particles_main != null:
		_particles_main.restart()
		_particles_main.emitting = true
	if _particles_accent != null:
		_particles_accent.restart()
		_particles_accent.emitting = true

	_tween = create_tween()
	_tween.set_parallel(true)

	match class_id:
		"warrior":
			# Delayed ground-impact shockwave & energy pulse at weapon strike (~0.25s)
			_ring_mesh.scale = Vector3.ONE * 0.25
			_ring_mat.albedo_color.a = 0.0
			_accent_light.light_energy = 0.0
			_tween.tween_property(_ring_mesh, "scale", Vector3.ONE * 1.45, 0.55).set_delay(0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_tween.tween_property(_ring_mat, "albedo_color:a", 0.92, 0.10).set_delay(0.22)
			_tween.tween_property(_ring_mat, "albedo_color:a", 0.0, 0.55).set_delay(0.45)
			_tween.tween_property(_accent_light, "light_energy", 4.2, 0.12).set_delay(0.22)
			_tween.tween_property(_accent_light, "light_energy", 0.8, 0.70).set_delay(0.40)
		"mage":
			# Expanding arcane magic circle beneath feet + orbiting cyan/violet motes
			_ring_mesh.scale = Vector3.ONE * 0.35
			_ring_mat.albedo_color.a = 0.0
			_secondary_mesh.scale = Vector3.ONE * 0.35
			_secondary_mat.albedo_color.a = 0.0
			_tween.tween_property(_ring_mesh, "scale", Vector3.ONE * 1.25, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_tween.tween_property(_ring_mat, "albedo_color:a", 0.88, 0.30)
			_tween.tween_property(_secondary_mesh, "scale", Vector3.ONE * 1.05, 0.50).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			_tween.tween_property(_secondary_mat, "albedo_color:a", 0.75, 0.35)
			_tween.tween_property(_accent_light, "light_energy", 3.2, 0.35)
		"archer":
			# Crisp emerald/gold target lock ring + wind particles
			_ring_mesh.scale = Vector3.ONE * 1.55
			_ring_mat.albedo_color.a = 0.0
			_secondary_mesh.scale = Vector3.ONE * 0.55
			_secondary_mat.albedo_color.a = 0.0
			_tween.tween_property(_ring_mesh, "scale", Vector3.ONE * 1.05, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_tween.tween_property(_ring_mat, "albedo_color:a", 0.85, 0.20)
			_tween.tween_property(_secondary_mesh, "scale", Vector3.ONE * 1.20, 0.45)
			_tween.tween_property(_secondary_mat, "albedo_color:a", 0.68, 0.25)
			_tween.tween_property(_accent_light, "light_energy", 1.7, 0.30)
		"thief":
			# Quick violet shadow burst & dark smoke veil around feet
			_ring_mesh.scale = Vector3.ONE * 0.4
			_ring_mat.albedo_color.a = 0.85
			_secondary_mesh.scale = Vector3.ONE * 0.85
			_secondary_mat.albedo_color.a = 0.24
			_tween.tween_property(_ring_mesh, "scale", Vector3.ONE * 1.30, 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			_tween.tween_property(_ring_mat, "albedo_color:a", 0.18, 0.75).set_delay(0.25)
			_tween.tween_property(_secondary_mesh, "scale", Vector3.ONE * 1.28, 0.45)
			_tween.tween_property(_secondary_mat, "albedo_color:a", 0.0, 0.65).set_delay(0.20)
			_tween.tween_property(_accent_light, "light_energy", 1.7, 0.15)
		"cleric":
			# Radiant golden blessing circle + soft ascending light column
			_ring_mesh.scale = Vector3.ONE * 0.4
			_ring_mat.albedo_color.a = 0.0
			_secondary_mesh.scale = Vector3(0.45, 0.2, 0.45)
			_secondary_mat.albedo_color.a = 0.0
			_tween.tween_property(_ring_mesh, "scale", Vector3.ONE * 1.22, 0.50).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			_tween.tween_property(_ring_mat, "albedo_color:a", 0.88, 0.35)
			_tween.tween_property(_secondary_mesh, "scale", Vector3.ONE, 0.55)
			_tween.tween_property(_secondary_mat, "albedo_color:a", 0.10, 0.40)
			_tween.tween_property(_secondary_mat, "albedo_color:a", 0.04, 1.0).set_delay(0.65)
			_tween.tween_property(_accent_light, "light_energy", 1.6, 0.35)


func stop_effect() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if _particles_main != null:
		_particles_main.emitting = false
	if _particles_accent != null:
		_particles_accent.emitting = false


func _process(delta: float) -> void:
	if _ring_mesh != null:
		_ring_mesh.rotation.y += delta * 0.45
	if _secondary_mesh != null:
		_secondary_mesh.rotation.y -= delta * 0.65


func _build_vfx() -> void:
	if _built:
		return
	_built = true

	var primary_col := Color(1.0, 0.55, 0.18, 1.0)
	var secondary_col := Color(1.0, 0.80, 0.30, 1.0)
	match class_id:
		"warrior":
			primary_col = Color(1.0, 0.42, 0.14, 1.0)
			secondary_col = Color(1.0, 0.78, 0.28, 1.0)
		"mage":
			primary_col = Color(0.28, 0.74, 1.0, 1.0)
			secondary_col = Color(0.62, 0.40, 1.0, 1.0)
		"archer":
			primary_col = Color(0.26, 0.88, 0.52, 1.0)
			secondary_col = Color(0.95, 0.82, 0.34, 1.0)
		"thief":
			primary_col = Color(0.62, 0.32, 0.96, 1.0)
			secondary_col = Color(0.22, 0.28, 0.65, 1.0)
		"cleric":
			primary_col = Color(1.0, 0.86, 0.42, 1.0)
			secondary_col = Color(1.0, 0.97, 0.82, 1.0)

	# 1. Ground ring / magic circle
	_ring_mesh = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.92
	torus.outer_radius = 1.04
	torus.rings = 36
	torus.ring_segments = 6
	_ring_mesh.mesh = torus
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring_mat.albedo_color = Color(primary_col.r, primary_col.g, primary_col.b, 0.85)
	_ring_mesh.material_override = _ring_mat
	_ring_mesh.position = Vector3(0.0, 0.04, 0.0)
	add_child(_ring_mesh)

	# 2. Secondary class-specific mesh (inner glyph ring, shadow silhouette, or divine light ray cylinder)
	_secondary_mesh = MeshInstance3D.new()
	_secondary_mat = StandardMaterial3D.new()
	_secondary_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_secondary_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_secondary_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_secondary_mat.cull_mode = BaseMaterial3D.CULL_DISABLED

	if class_id == "cleric":
		var ray := CylinderMesh.new()
		ray.top_radius = 0.95
		ray.bottom_radius = 1.15
		ray.height = 4.4
		ray.cap_top = false
		ray.cap_bottom = false
		_secondary_mesh.mesh = ray
		_secondary_mesh.position = Vector3(0.0, 2.2, 0.0)
		_secondary_mat.albedo_color = Color(secondary_col.r, secondary_col.g, secondary_col.b, 0.10)
	elif class_id == "thief":
		var aura := CylinderMesh.new()
		aura.top_radius = 0.88
		aura.bottom_radius = 0.52
		aura.height = 0.72
		aura.cap_top = false
		aura.cap_bottom = false
		_secondary_mesh.mesh = aura
		_secondary_mesh.position = Vector3(0.0, 0.36, 0.0)
		_secondary_mat.albedo_color = Color(primary_col.r, primary_col.g, primary_col.b, 0.24)
	else:
		var inner := TorusMesh.new()
		inner.inner_radius = 0.58
		inner.outer_radius = 0.65
		inner.rings = 24
		inner.ring_segments = 6
		_secondary_mesh.mesh = inner
		_secondary_mesh.position = Vector3(0.0, 0.06, 0.0)
		_secondary_mat.albedo_color = Color(secondary_col.r, secondary_col.g, secondary_col.b, 0.72)
	_secondary_mesh.material_override = _secondary_mat
	add_child(_secondary_mesh)

	# 3. Accent OmniLight3D
	_accent_light = OmniLight3D.new()
	_accent_light.position = Vector3(0.0, 1.25, 0.45)
	_accent_light.light_color = primary_col
	_accent_light.light_energy = 2.5
	_accent_light.omni_range = 4.8
	add_child(_accent_light)

	# 4. Primary GPUParticles3D (optimized 28 particles)
	_particles_main = _create_gpu_particles(28, primary_col, class_id == "warrior")
	add_child(_particles_main)

	# 5. Accent GPUParticles3D (optimized 18 particles)
	_particles_accent = _create_gpu_particles(18, secondary_col, false)
	add_child(_particles_accent)


func _create_gpu_particles(count: int, tint: Color, burst_outward: bool) -> GPUParticles3D:
	var gpu := GPUParticles3D.new()
	gpu.amount = count
	gpu.lifetime = 1.6
	gpu.explosiveness = 0.65 if burst_outward else 0.15
	gpu.emitting = false

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_height = 0.25
	pm.emission_ring_radius = 0.85
	pm.emission_ring_inner_radius = 0.25
	if burst_outward:
		pm.direction = Vector3(0.0, 0.55, 0.0)
		pm.spread = 75.0
		pm.initial_velocity_min = 1.1
		pm.initial_velocity_max = 2.2
		pm.gravity = Vector3(0.0, -1.2, 0.0)
	else:
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 24.0
		pm.initial_velocity_min = 0.55
		pm.initial_velocity_max = 1.25
		pm.gravity = Vector3(0.0, 0.12, 0.0)
	pm.scale_min = 0.5
	pm.scale_max = 1.15
	pm.color = tint
	gpu.process_material = pm

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.albedo_texture = _get_glow_tex()
	mat.albedo_color = tint
	mat.vertex_color_use_as_albedo = true
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.disable_fog = true

	var qm := QuadMesh.new()
	qm.size = Vector2(0.18, 0.18)
	qm.material = mat
	gpu.draw_pass_1 = qm
	return gpu


static func _get_glow_tex() -> Texture2D:
	if _cached_glow_tex != null:
		return _cached_glow_tex
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 0.95),
		Color(1.0, 1.0, 1.0, 0.40),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 48
	tex.height = 48
	_cached_glow_tex = tex
	return tex
