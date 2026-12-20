class_name ClassSelectionEffect
extends Node3D

## Premium multi-layered 3D class presentation controller for Character Selection.
## Combines custom spatial shaders (ground sigils & volumetric energy veils),
## orbiting low-poly crystals/afterimages, stylized GPUParticles3D, and subtle lighting.

@export_enum("warrior", "mage", "archer", "thief", "cleric") var class_id: String = "warrior"

const SIGIL_SHADER_PATH := "res://assets/shaders/class_ground_sigil.gdshader"
const VEIL_SHADER_PATH := "res://assets/shaders/class_energy_veil.gdshader"

var _sigil_mesh: MeshInstance3D
var _sigil_mat: ShaderMaterial
var _veil_outer: MeshInstance3D
var _veil_outer_mat: ShaderMaterial
var _veil_inner: MeshInstance3D
var _veil_inner_mat: ShaderMaterial
var _orbit_pivot: Node3D
var _orbit_nodes: Array[MeshInstance3D] = []
var _afterimages: Array[MeshInstance3D] = []
var _particles_main: GPUParticles3D
var _particles_accent: GPUParticles3D
var _accent_light: OmniLight3D
var _tween: Tween
var _built: bool = false
var _elapsed: float = 0.0


func _ready() -> void:
	_build_vfx()
	play_effect()


func _exit_tree() -> void:
	stop_effect()


func play_effect() -> void:
	if not _built:
		_build_vfx()
	stop_effect()
	_elapsed = 0.0

	if _particles_main != null:
		_particles_main.restart()
		_particles_main.emitting = true
	if _particles_accent != null:
		_particles_accent.restart()
		_particles_accent.emitting = true

	_tween = create_tween()
	_tween.set_parallel(true)

	# Controlled fade-in of ground sigil
	_sigil_mesh.scale = Vector3.ONE * 0.45
	_sigil_mat.set_shader_parameter("alpha_mult", 0.0)
	_tween.tween_property(_sigil_mesh, "scale", Vector3.ONE, 0.48).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(func(v: float) -> void:
		if _sigil_mat != null:
			_sigil_mat.set_shader_parameter("alpha_mult", v)
	, 0.0, 0.92, 0.36)

	# Controlled fade-in of outer & inner energy veils
	if _veil_outer_mat != null:
		var target_alpha := _get_outer_veil_target_alpha()
		_veil_outer_mat.set_shader_parameter("alpha_mult", 0.0)
		_tween.tween_method(func(v: float) -> void:
			if _veil_outer_mat != null:
				_veil_outer_mat.set_shader_parameter("alpha_mult", v)
		, 0.0, target_alpha, 0.42)

	if _veil_inner_mat != null:
		var inner_alpha := _get_inner_veil_target_alpha()
		_veil_inner_mat.set_shader_parameter("alpha_mult", 0.0)
		_tween.tween_method(func(v: float) -> void:
			if _veil_inner_mat != null:
				_veil_inner_mat.set_shader_parameter("alpha_mult", v)
		, 0.0, inner_alpha, 0.38)

	# Subtle balanced lighting (never over-exposing the character)
	if _accent_light != null:
		_accent_light.light_energy = 0.0
		_tween.tween_property(_accent_light, "light_energy", 1.35, 0.35)

	# Mage orbiting crystals & Thief fading shadow silhouettes
	for node in _orbit_nodes:
		node.scale = Vector3.ONE * 0.01
		_tween.tween_property(node, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	for i in _afterimages.size():
		var wisp := _afterimages[i]
		var mat := wisp.material_override as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = 0.28
			_tween.tween_property(mat, "albedo_color:a", 0.05, 0.95).set_delay(0.12 * i)


func stop_effect() -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = null
	if _particles_main != null:
		_particles_main.emitting = false
	if _particles_accent != null:
		_particles_accent.emitting = false


func _process(delta: float) -> void:
	_elapsed += delta
	if _orbit_pivot != null:
		_orbit_pivot.rotation.y += delta * 1.15
		for i in _orbit_nodes.size():
			var c := _orbit_nodes[i]
			c.rotation.y += delta * 2.0
			c.position.y = 1.05 + sin(_elapsed * 2.4 + float(i) * 1.57) * 0.16


func _build_vfx() -> void:
	if _built:
		return
	_built = true

	var palette := _get_class_palette(class_id)
	var primary_col: Color = palette["primary"]
	var secondary_col: Color = palette["secondary"]
	var sigil_style: int = palette["sigil_style"]

	# 1. Detailed procedural ground sigil
	_sigil_mesh = MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.85, 2.85)
	_sigil_mesh.mesh = plane
	_sigil_mesh.position = Vector3(0.0, 0.03, 0.0)

	_sigil_mat = ShaderMaterial.new()
	_sigil_mat.shader = load(SIGIL_SHADER_PATH) as Shader
	_sigil_mat.set_shader_parameter("primary_color", primary_col)
	_sigil_mat.set_shader_parameter("secondary_color", secondary_col)
	_sigil_mat.set_shader_parameter("alpha_mult", 0.9)
	_sigil_mat.set_shader_parameter("spin_speed", 0.55 if class_id != "thief" else 1.1)
	_sigil_mat.set_shader_parameter("sigil_style", sigil_style)
	_sigil_mesh.material_override = _sigil_mat
	add_child(_sigil_mesh)

	# 2. Outer volumetric energy veil (light ray / wind ribbon / shadow mist / golden aura)
	_veil_outer = MeshInstance3D.new()
	var outer_cyl := CylinderMesh.new()
	outer_cyl.cap_top = false
	outer_cyl.cap_bottom = false
	outer_cyl.radial_segments = 32
	outer_cyl.rings = 4
	match class_id:
		"cleric":
			outer_cyl.top_radius = 0.85
			outer_cyl.bottom_radius = 1.05
			outer_cyl.height = 3.2
			_veil_outer.position = Vector3(0.0, 1.55, 0.0)
		"archer":
			outer_cyl.top_radius = 1.08
			outer_cyl.bottom_radius = 0.72
			outer_cyl.height = 2.1
			_veil_outer.position = Vector3(0.0, 1.05, 0.0)
		"thief":
			outer_cyl.top_radius = 0.95
			outer_cyl.bottom_radius = 0.62
			outer_cyl.height = 1.15
			_veil_outer.position = Vector3(0.0, 0.55, 0.0)
		"mage":
			outer_cyl.top_radius = 0.92
			outer_cyl.bottom_radius = 0.80
			outer_cyl.height = 2.25
			_veil_outer.position = Vector3(0.0, 1.12, 0.0)
		_:
			outer_cyl.top_radius = 0.88
			outer_cyl.bottom_radius = 0.88
			outer_cyl.height = 1.85
			_veil_outer.position = Vector3(0.0, 0.92, 0.0)
	_veil_outer.mesh = outer_cyl

	_veil_outer_mat = ShaderMaterial.new()
	_veil_outer_mat.shader = load(VEIL_SHADER_PATH) as Shader
	_veil_outer_mat.set_shader_parameter("primary_color", primary_col)
	_veil_outer_mat.set_shader_parameter("secondary_color", secondary_col)
	_veil_outer_mat.set_shader_parameter("alpha_mult", _get_outer_veil_target_alpha())
	_veil_outer_mat.set_shader_parameter("scroll_speed", 0.95 if class_id == "archer" else 0.55)
	_veil_outer_mat.set_shader_parameter("streak_freq", 7.0 if class_id == "cleric" else 5.0)
	_veil_outer_mat.set_shader_parameter("twist", 2.4 if class_id == "archer" else (1.8 if class_id == "thief" else 0.4))
	_veil_outer.material_override = _veil_outer_mat
	add_child(_veil_outer)

	# 3. Inner layered aura veil (for Cleric multi-layered healing aura & Mage layered energy)
	if class_id == "cleric" or class_id == "mage":
		_veil_inner = MeshInstance3D.new()
		var inner_cyl := CylinderMesh.new()
		inner_cyl.cap_top = false
		inner_cyl.cap_bottom = false
		inner_cyl.top_radius = 0.52
		inner_cyl.bottom_radius = 0.68
		inner_cyl.height = 2.45 if class_id == "cleric" else 1.85
		_veil_inner.mesh = inner_cyl
		_veil_inner.position = Vector3(0.0, inner_cyl.height * 0.5, 0.0)

		_veil_inner_mat = ShaderMaterial.new()
		_veil_inner_mat.shader = load(VEIL_SHADER_PATH) as Shader
		_veil_inner_mat.set_shader_parameter("primary_color", secondary_col)
		_veil_inner_mat.set_shader_parameter("secondary_color", primary_col)
		_veil_inner_mat.set_shader_parameter("alpha_mult", _get_inner_veil_target_alpha())
		_veil_inner_mat.set_shader_parameter("scroll_speed", -0.75)
		_veil_inner_mat.set_shader_parameter("streak_freq", 8.0)
		_veil_inner_mat.set_shader_parameter("twist", -1.2)
		_veil_inner.material_override = _veil_inner_mat
		add_child(_veil_inner)

	# 4. Class-specific 3D accents: Mage orbiting crystals or Thief shadow silhouettes
	if class_id == "mage":
		_orbit_pivot = Node3D.new()
		add_child(_orbit_pivot)
		var crystal_mesh := PrismMesh.new()
		crystal_mesh.size = Vector3(0.11, 0.24, 0.11)
		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.albedo_color = secondary_col
		for i in 4:
			var ang := float(i) * PI * 0.5
			var c := MeshInstance3D.new()
			c.mesh = crystal_mesh
			c.material_override = cmat
			c.position = Vector3(cos(ang) * 0.92, 1.05, sin(ang) * 0.92)
			c.rotation.z = deg_to_rad(14.0)
			_orbit_pivot.add_child(c)
			_orbit_nodes.append(c)
	elif class_id == "thief":
		var wisp_mesh := CapsuleMesh.new()
		wisp_mesh.radius = 0.28
		wisp_mesh.height = 1.25
		for i in 2:
			var wisp := MeshInstance3D.new()
			wisp.mesh = wisp_mesh
			var wmat := StandardMaterial3D.new()
			wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
			wmat.albedo_color = Color(primary_col.r, primary_col.g, primary_col.b, 0.24)
			wisp.material_override = wmat
			var side := -1.0 if i == 0 else 1.0
			wisp.position = Vector3(side * 0.55, 0.72, -0.35)
			wisp.rotation.z = side * deg_to_rad(10.0)
			add_child(wisp)
			_afterimages.append(wisp)

	# 5. Subtle single OmniLight3D
	_accent_light = OmniLight3D.new()
	_accent_light.position = Vector3(0.0, 1.15, 0.55)
	_accent_light.light_color = primary_col
	_accent_light.light_energy = 1.35
	_accent_light.omni_range = 4.2
	add_child(_accent_light)

	# 6. Stylized GPUParticles3D (diamond sparks / leaves / dust — no generic sphere blobs)
	_particles_main = _create_stylized_particles(24, primary_col, class_id == "warrior", class_id == "archer")
	add_child(_particles_main)

	_particles_accent = _create_stylized_particles(14, secondary_col, false, false)
	add_child(_particles_accent)


func _create_stylized_particles(count: int, tint: Color, burst_outward: bool, leaf_shape: bool) -> GPUParticles3D:
	var gpu := GPUParticles3D.new()
	gpu.amount = count
	gpu.lifetime = 1.7
	gpu.explosiveness = 0.55 if burst_outward else 0.12
	gpu.emitting = false

	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pmat.emission_ring_radius = 1.02
	pmat.emission_ring_inner_radius = 0.48
	pmat.emission_ring_height = 0.22
	pmat.emission_ring_axis = Vector3.UP

	if burst_outward:
		pmat.direction = Vector3(0.0, 0.55, 0.0)
		pmat.spread = 80.0
		pmat.initial_velocity_min = 0.9
		pmat.initial_velocity_max = 1.85
		pmat.gravity = Vector3(0.0, -0.7, 0.0)
	else:
		pmat.direction = Vector3(0.0, 1.0, 0.0)
		pmat.spread = 22.0
		pmat.initial_velocity_min = 0.45
		pmat.initial_velocity_max = 1.1
		pmat.gravity = Vector3(0.0, 0.18, 0.0)
		pmat.orbit_velocity_min = 0.28 if class_id == "archer" or class_id == "mage" else 0.08
		pmat.orbit_velocity_max = 0.55 if class_id == "archer" or class_id == "mage" else 0.22

	pmat.scale_min = 0.05
	pmat.scale_max = 0.11
	pmat.color = tint
	gpu.process_material = pmat

	var mesh: Mesh
	if leaf_shape:
		var q := BoxMesh.new()
		q.size = Vector3(0.6, 0.12, 0.32)
		mesh = q
	else:
		var p := PrismMesh.new()
		p.size = Vector3(0.32, 0.58, 0.32)
		mesh = p

	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.albedo_color = Color(tint.r, tint.g, tint.b, 0.85)
	mesh.material = smat
	gpu.draw_pass_1 = mesh
	return gpu


func _get_outer_veil_target_alpha() -> float:
	match class_id:
		"cleric":
			return 0.24
		"archer":
			return 0.28
		"thief":
			return 0.30
		"mage":
			return 0.22
		_:
			return 0.18


func _get_inner_veil_target_alpha() -> float:
	return 0.20 if class_id == "cleric" else 0.18


func _get_class_palette(cid: String) -> Dictionary:
	match cid:
		"warrior":
			return {"primary": Color(1.0, 0.62, 0.22), "secondary": Color(0.98, 0.32, 0.16), "sigil_style": 0}
		"mage":
			return {"primary": Color(0.28, 0.72, 1.0), "secondary": Color(0.68, 0.38, 1.0), "sigil_style": 1}
		"archer":
			return {"primary": Color(0.24, 0.90, 0.54), "secondary": Color(0.96, 0.84, 0.34), "sigil_style": 2}
		"thief":
			return {"primary": Color(0.62, 0.28, 0.98), "secondary": Color(0.28, 0.42, 0.96), "sigil_style": 3}
		"cleric":
			return {"primary": Color(1.0, 0.88, 0.40), "secondary": Color(1.0, 0.98, 0.86), "sigil_style": 4}
		_:
			return {"primary": Color(0.45, 0.75, 1.0), "secondary": Color(0.95, 0.82, 0.42), "sigil_style": 0}
