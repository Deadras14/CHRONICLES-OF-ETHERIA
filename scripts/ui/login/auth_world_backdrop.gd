class_name AuthWorldBackdrop
extends Control

## Cinematic 3D dark-fantasy backdrop shared between Login and Registration screens.
## Uses existing KayKit Adventurers, KayKit Dungeon Pack, and StylizedFantasy assets.

const KNIGHT_SCENE := "res://assets/characters/kaykit_adventurers/Characters/gltf/Knight.glb"
const FLOOR_TILE := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/floor_tile_large.gltf"
const FLOOR_DECOR := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/floor_tile_small_decorated.gltf"
const PILLAR_DECOR := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/pillar_decorated.gltf"
const COLUMN_GLTF := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/column.gltf"
const WALL_ARCHED := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/wall_arched.gltf"
const WALL_WINDOW := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/wall_archedwindow_open.gltf"
const WALL_DOORWAY := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/wall_doorway.gltf"
const WALL_SOLID := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/wall.gltf"
const WALL_GATED := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/wall_gated.gltf"
const STAIRS_WIDE := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/stairs_wide.gltf"
const BARRIER_COL := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/barrier_column.gltf"
const BANNER_BLUE := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/banner_patternA_blue.gltf"
const BANNER_TRIPLE := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/banner_triple_blue.gltf"
const RUBBLE_LARGE := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/rubble_large.gltf"
const TORCH_STAND := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/torch_stand.glb"

const VISIBLE_KNIGHT_GEAR: Array[String] = ["1H_Sword", "Badge_Shield"]

var _camera: Camera3D
var _base_camera_pos := Vector3(0.55, 2.35, 8.2)
var _camera_target := Vector3(0.0, 2.45, -3.5)
var _time: float = 0.0
var _torch_lights: Array[OmniLight3D] = []
var _torch_base_energies: Array[float] = []
var _rune_ring: MeshInstance3D
var _crystal: MeshInstance3D
var _sub_viewport: SubViewport


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_viewport()


func _process(delta: float) -> void:
	_time += delta
	if _camera != null:
		var sway_x := sin(_time * 0.28) * 0.18
		var sway_y := cos(_time * 0.21) * 0.07
		_camera.position = _base_camera_pos + Vector3(sway_x, sway_y, sin(_time * 0.17) * 0.09)
		_camera.look_at(_camera_target, Vector3.UP)
	for i in _torch_lights.size():
		var light := _torch_lights[i]
		if is_instance_valid(light):
			var flicker := 1.0 + sin(_time * 7.3 + float(i) * 2.1) * 0.10 + sin(_time * 13.7 + float(i) * 4.3) * 0.05
			light.light_energy = _torch_base_energies[i] * flicker
	if _rune_ring != null:
		_rune_ring.rotation.y += delta * 0.14
	if _crystal != null and _crystal.has_meta("pivot_ref"):
		var piv := _crystal.get_meta("pivot_ref") as Node3D
		if piv != null:
			piv.rotation.y += delta * 0.42
			piv.position.y = float(piv.get_meta("base_y", 4.9)) + sin(_time * 1.4) * 0.18


func _build_viewport() -> void:
	var container := SubViewportContainer.new()
	container.set_anchors_preset(Control.PRESET_FULL_RECT)
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)

	_sub_viewport = SubViewport.new()
	_sub_viewport.own_world_3d = true
	_sub_viewport.handle_input_locally = false
	_sub_viewport.msaa_3d = Viewport.MSAA_4X
	_sub_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(_sub_viewport)

	var world := Node3D.new()
	world.name = "FantasyWorld"
	_sub_viewport.add_child(world)

	_setup_environment(world)
	_setup_camera(world)
	_setup_lighting(world)
	_build_courtyard(world)
	_build_citadel_background(world)
	_build_hero_character(world)
	_build_magical_particles(world)
	_build_edge_vignette()


func _setup_environment(world: Node3D) -> void:
	var env_node := WorldEnvironment.new()
	var env := Environment.new()

	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.025, 0.035, 0.085, 1.0)
	sky_mat.sky_horizon_color = Color(0.11, 0.16, 0.34, 1.0)
	sky_mat.ground_bottom_color = Color(0.02, 0.03, 0.06, 1.0)
	sky_mat.ground_horizon_color = Color(0.08, 0.11, 0.24, 1.0)
	sky_mat.sky_curve = 0.22
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.15

	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.28, 0.38, 0.65, 1.0)
	env.ambient_light_energy = 0.55

	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08

	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_strength = 0.9
	env.glow_bloom = 0.18
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env.fog_enabled = true
	env.fog_light_color = Color(0.11, 0.16, 0.36, 1.0)
	env.fog_light_energy = 0.85
	env.fog_density = 0.024
	env.fog_sky_affect = 0.25
	env.fog_height = -0.2
	env.fog_height_density = 0.18

	env_node.environment = env
	world.add_child(env_node)


func _setup_camera(world: Node3D) -> void:
	_camera = Camera3D.new()
	_camera.fov = 44.0
	_camera.near = 0.1
	_camera.far = 160.0
	_camera.position = _base_camera_pos
	_camera.current = true
	world.add_child(_camera)
	_camera.look_at(_camera_target, Vector3.UP)


func _setup_lighting(world: Node3D) -> void:
	# Cool sapphire moonlight key
	var key := DirectionalLight3D.new()
	key.position = Vector3(-6.0, 9.0, 6.0)
	key.rotation_degrees = Vector3(-36.0, -32.0, 0.0)
	key.light_color = Color(0.62, 0.78, 1.0, 1.0)
	key.light_energy = 1.85
	key.shadow_enabled = true
	key.shadow_blur = 1.8
	world.add_child(key)

	# Warm antique-gold rim light from back-right separating the Knight silhouette
	var rim := DirectionalLight3D.new()
	rim.position = Vector3(5.0, 5.0, -7.0)
	rim.rotation_degrees = Vector3(-22.0, 148.0, 0.0)
	rim.light_color = Color(1.0, 0.80, 0.48, 1.0)
	rim.light_energy = 1.35
	rim.shadow_enabled = false
	world.add_child(rim)

	# Subtle violet-sapphire hero fill
	var fill := OmniLight3D.new()
	fill.position = Vector3(-2.6, 2.2, 2.8)
	fill.light_color = Color(0.54, 0.42, 0.96, 1.0)
	fill.light_energy = 2.0
	fill.omni_range = 10.0
	fill.omni_attenuation = 1.4
	world.add_child(fill)

	# Soft arcane backlight glowing behind the Knight
	var back_glow := OmniLight3D.new()
	back_glow.position = Vector3(0.0, 2.6, -3.2)
	back_glow.light_color = Color(0.32, 0.56, 1.0, 1.0)
	back_glow.light_energy = 3.8
	back_glow.omni_range = 14.0
	back_glow.omni_attenuation = 1.3
	world.add_child(back_glow)


func _build_courtyard(world: Node3D) -> void:
	var arch_root := Node3D.new()
	arch_root.name = "Courtyard"
	world.add_child(arch_root)

	# Stone floor courtyard grid
	for gx in range(-3, 4):
		for gz in range(-4, 2):
			_spawn_gltf(arch_root, FLOOR_TILE, Vector3(gx * 4.0, 0.0, gz * 4.0))

	# Elevated central circular dais under the Knight
	var dais := MeshInstance3D.new()
	var dais_mesh := CylinderMesh.new()
	dais_mesh.top_radius = 1.85
	dais_mesh.bottom_radius = 2.15
	dais_mesh.height = 0.22
	dais_mesh.radial_segments = 16
	dais.mesh = dais_mesh
	var dais_mat := StandardMaterial3D.new()
	dais_mat.albedo_color = Color(0.16, 0.19, 0.27, 1.0)
	dais_mat.roughness = 0.72
	dais_mat.metallic = 0.18
	dais.material_override = dais_mat
	dais.position = Vector3(0.0, 0.11, 0.0)
	arch_root.add_child(dais)

	# Antique-gold dais rim trim
	var dais_rim := MeshInstance3D.new()
	var rim_mesh := TorusMesh.new()
	rim_mesh.inner_radius = 1.80
	rim_mesh.outer_radius = 1.92
	rim_mesh.rings = 32
	rim_mesh.ring_segments = 8
	dais_rim.mesh = rim_mesh
	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.86, 0.68, 0.34, 1.0)
	gold_mat.metallic = 0.75
	gold_mat.roughness = 0.32
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(0.75, 0.56, 0.22, 1.0)
	gold_mat.emission_energy_multiplier = 0.25
	dais_rim.material_override = gold_mat
	dais_rim.position = Vector3(0.0, 0.22, 0.0)
	arch_root.add_child(dais_rim)

	# Glowing sapphire rune ring rotating slowly on the dais
	_rune_ring = MeshInstance3D.new()
	var rune_mesh := TorusMesh.new()
	rune_mesh.inner_radius = 1.28
	rune_mesh.outer_radius = 1.38
	rune_mesh.rings = 48
	rune_mesh.ring_segments = 6
	_rune_ring.mesh = rune_mesh
	var rune_mat := StandardMaterial3D.new()
	rune_mat.albedo_color = Color(0.45, 0.72, 1.0, 0.9)
	rune_mat.emission_enabled = true
	rune_mat.emission = Color(0.32, 0.58, 1.0, 1.0)
	rune_mat.emission_energy_multiplier = 2.4
	rune_mat.roughness = 0.15
	_rune_ring.material_override = rune_mat
	_rune_ring.position = Vector3(0.0, 0.23, 0.0)
	arch_root.add_child(_rune_ring)

	# Flanking colonnade pillars leading back to the sanctuary gate
	var pillar_positions := [
		Vector3(-4.2, 0.05, -2.8),
		Vector3(4.2, 0.05, -2.8),
		Vector3(-4.2, 0.05, -6.8),
		Vector3(4.2, 0.05, -6.8),
	]
	for p in pillar_positions:
		_spawn_gltf(arch_root, PILLAR_DECOR, p, Vector3.ZERO, Vector3(1.15, 1.45, 1.15))

	# Outer low balustrades for depth
	_spawn_gltf(arch_root, BARRIER_COL, Vector3(-4.2, 0.05, 0.8), Vector3(0, 90, 0))
	_spawn_gltf(arch_root, BARRIER_COL, Vector3(4.2, 0.05, 0.8), Vector3(0, 90, 0))

	# Subtle rubble near edges for lived-in ancient atmosphere
	_spawn_gltf(arch_root, RUBBLE_LARGE, Vector3(-5.8, 0.05, -1.2), Vector3(0, 35, 0), Vector3(0.85, 0.85, 0.85))
	_spawn_gltf(arch_root, RUBBLE_LARGE, Vector3(5.6, 0.05, -1.8), Vector3(0, -40, 0), Vector3(0.75, 0.75, 0.75))

	# Warm flickering torches flanking the hero walkway
	_add_torch(arch_root, Vector3(-2.75, 0.05, -2.25))
	_add_torch(arch_root, Vector3(2.75, 0.05, -2.25))


func _build_citadel_background(world: Node3D) -> void:
	var citadel := Node3D.new()
	citadel.name = "AncientCitadel"
	world.add_child(citadel)

	# Distant low sanctuary colonnade framing the castle skyline behind the Knight
	_spawn_gltf(citadel, WALL_DOORWAY, Vector3(-6.8, 0.05, -11.5), Vector3.ZERO, Vector3(1.15, 1.35, 1.1))
	_spawn_gltf(citadel, WALL_DOORWAY, Vector3(6.8, 0.05, -11.5), Vector3.ZERO, Vector3(1.15, 1.35, 1.1))
	_spawn_gltf(citadel, WALL_WINDOW, Vector3(-11.2, 0.05, -11.5), Vector3.ZERO, Vector3(1.15, 1.35, 1.1))
	_spawn_gltf(citadel, WALL_WINDOW, Vector3(11.2, 0.05, -11.5), Vector3.ZERO, Vector3(1.15, 1.35, 1.1))

	# Banners hanging on the colonnade pillars (kept clear of title/subtitle)
	_spawn_gltf(citadel, BANNER_TRIPLE, Vector3(-4.2, 1.85, -6.1), Vector3.ZERO, Vector3(0.78, 0.78, 0.78))
	_spawn_gltf(citadel, BANNER_TRIPLE, Vector3(4.2, 1.85, -6.1), Vector3.ZERO, Vector3(0.78, 0.78, 0.78))
	_spawn_gltf(citadel, BANNER_BLUE, Vector3(-4.2, 1.75, -2.1), Vector3.ZERO, Vector3(0.70, 0.70, 0.70))
	_spawn_gltf(citadel, BANNER_BLUE, Vector3(4.2, 1.75, -2.1), Vector3.ZERO, Vector3(0.70, 0.70, 0.70))

	# Floating faceted arcane crystal (double-pyramid octahedron) above the sanctuary center
	var crystal_pivot := Node3D.new()
	crystal_pivot.name = "ArcaneCrystalPivot"
	crystal_pivot.position = Vector3(0.0, 4.9, -11.5)
	citadel.add_child(crystal_pivot)

	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.albedo_color = Color(0.45, 0.72, 1.0, 1.0)
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color(0.32, 0.50, 1.0, 1.0)
	crystal_mat.emission_energy_multiplier = 2.0
	crystal_mat.roughness = 0.14
	crystal_mat.metallic = 0.45

	var upper_c := MeshInstance3D.new()
	var upper_m := CylinderMesh.new()
	upper_m.top_radius = 0.01
	upper_m.bottom_radius = 0.46
	upper_m.height = 0.85
	upper_m.radial_segments = 6
	upper_c.mesh = upper_m
	upper_c.material_override = crystal_mat
	upper_c.position = Vector3(0.0, 0.425, 0.0)
	crystal_pivot.add_child(upper_c)

	var lower_c := MeshInstance3D.new()
	var lower_m := CylinderMesh.new()
	lower_m.top_radius = 0.46
	lower_m.bottom_radius = 0.01
	lower_m.height = 0.85
	lower_m.radial_segments = 6
	lower_c.mesh = lower_m
	lower_c.material_override = crystal_mat
	lower_c.position = Vector3(0.0, -0.425, 0.0)
	crystal_pivot.add_child(lower_c)

	_crystal = upper_c # keep reference for type safety; animate pivot via metadata
	crystal_pivot.set_meta("base_y", 4.9)
	_crystal.set_meta("pivot_ref", crystal_pivot)

	var crystal_light := OmniLight3D.new()
	crystal_light.position = Vector3(0.0, 5.3, -10.8)
	crystal_light.light_color = Color(0.45, 0.62, 1.0, 1.0)
	crystal_light.light_energy = 5.5
	crystal_light.omni_range = 20.0
	citadel.add_child(crystal_light)

	# Distant fantasy castle skyline silhouettes wrapped in atmospheric fog
	var tower_specs := [
		{"pos": Vector3(-11.5, 0.0, -24.0), "r": 2.4, "h": 11.5, "spire": 6.5},
		{"pos": Vector3(-6.0, 0.0, -26.5), "r": 2.1, "h": 14.5, "spire": 7.5},
		{"pos": Vector3(0.2, 0.0, -28.5), "r": 3.0, "h": 17.5, "spire": 9.0},
		{"pos": Vector3(6.2, 0.0, -25.5), "r": 2.2, "h": 13.5, "spire": 6.8},
		{"pos": Vector3(11.8, 0.0, -23.0), "r": 2.5, "h": 11.0, "spire": 5.8},
	]
	var stone_dark := StandardMaterial3D.new()
	stone_dark.albedo_color = Color(0.11, 0.14, 0.24, 1.0)
	stone_dark.roughness = 0.9

	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.09, 0.12, 0.28, 1.0)
	roof_mat.roughness = 0.65
	roof_mat.metallic = 0.2

	var window_glow_mat := StandardMaterial3D.new()
	window_glow_mat.albedo_color = Color(1.0, 0.85, 0.55, 1.0)
	window_glow_mat.emission_enabled = true
	window_glow_mat.emission = Color(1.0, 0.78, 0.38, 1.0)
	window_glow_mat.emission_energy_multiplier = 2.8

	for spec in tower_specs:
		var t_pos: Vector3 = spec["pos"]
		var radius: float = spec["r"]
		var height: float = spec["h"]
		var spire_h: float = spec["spire"]

		var shaft := MeshInstance3D.new()
		var shaft_mesh := CylinderMesh.new()
		shaft_mesh.top_radius = radius * 0.92
		shaft_mesh.bottom_radius = radius
		shaft_mesh.height = height
		shaft_mesh.radial_segments = 8
		shaft.mesh = shaft_mesh
		shaft.material_override = stone_dark
		shaft.position = t_pos + Vector3(0.0, height * 0.5, 0.0)
		citadel.add_child(shaft)

		var spire := MeshInstance3D.new()
		var spire_mesh := CylinderMesh.new()
		spire_mesh.top_radius = 0.08
		spire_mesh.bottom_radius = radius * 1.18
		spire_mesh.height = spire_h
		spire_mesh.radial_segments = 8
		spire.mesh = spire_mesh
		spire.material_override = roof_mat
		spire.position = t_pos + Vector3(0.0, height + spire_h * 0.5 - 0.15, 0.0)
		citadel.add_child(spire)

		# Glowing castle windows for unmistakable city/castle life
		for wy_frac in [0.42, 0.64, 0.82]:
			var win := MeshInstance3D.new()
			var win_mesh := BoxMesh.new()
			win_mesh.size = Vector3(0.32, 0.62, 0.18)
			win.mesh = win_mesh
			win.material_override = window_glow_mat
			win.position = t_pos + Vector3(0.0, height * wy_frac, radius * 0.92)
			citadel.add_child(win)

	# Curtain walls connecting distant castle towers
	var curtain := MeshInstance3D.new()
	var curtain_mesh := BoxMesh.new()
	curtain_mesh.size = Vector3(28.0, 7.5, 2.0)
	curtain.mesh = curtain_mesh
	curtain.material_override = stone_dark
	curtain.position = Vector3(0.0, 3.75, -23.5)
	citadel.add_child(curtain)

	# Subtle moon disc high in the twilight sky behind the citadel
	var moon := MeshInstance3D.new()
	var moon_mesh := SphereMesh.new()
	moon_mesh.radius = 4.6
	moon_mesh.radial_segments = 24
	moon_mesh.rings = 16
	moon.mesh = moon_mesh
	var moon_mat := StandardMaterial3D.new()
	moon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	moon_mat.albedo_color = Color(0.76, 0.85, 1.0, 1.0)
	moon_mat.disable_fog = true
	moon.material_override = moon_mat
	moon.position = Vector3(7.5, 16.5, -52.0)
	world.add_child(moon)


func _build_hero_character(world: Node3D) -> void:
	var knight_scene := load(KNIGHT_SCENE) as PackedScene
	if knight_scene == null:
		return
	var knight := knight_scene.instantiate() as Node3D
	if knight == null:
		return
	knight.name = "HeroKnight"
	knight.position = Vector3(0.0, 0.22, 0.0)
	knight.rotation = Vector3(0.0, deg_to_rad(18.0), 0.0)
	knight.scale = Vector3.ONE * 1.18
	world.add_child(knight)

	# Hide extra overlapping weapons/shields, keeping iconic sword & badge shield
	var skel := knight.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	if skel != null:
		for slot_name in ["handslot_l", "handslot_r"]:
			var slot := skel.find_child(slot_name, true, false) as BoneAttachment3D
			if slot == null:
				continue
			for child in slot.get_children():
				if child is MeshInstance3D:
					var mi := child as MeshInstance3D
					mi.visible = VISIBLE_KNIGHT_GEAR.has(String(mi.name))

	# Play natural breathing Idle animation
	var anim_player := knight.get_node_or_null("AnimationPlayer") as AnimationPlayer
	if anim_player != null and anim_player.has_animation("Idle"):
		var idle_anim := anim_player.get_animation("Idle")
		if idle_anim != null:
			idle_anim.loop_mode = Animation.LOOP_LINEAR
		anim_player.play("Idle")


func _add_torch(parent: Node3D, pos: Vector3) -> void:
	_spawn_gltf(parent, TORCH_STAND, pos, Vector3.ZERO, Vector3(1.25, 1.25, 1.25))

	# Glowing flame core
	var flame := MeshInstance3D.new()
	var flame_mesh := SphereMesh.new()
	flame_mesh.radius = 0.14
	flame_mesh.height = 0.34
	flame.mesh = flame_mesh
	var flame_mat := StandardMaterial3D.new()
	flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	flame_mat.albedo_color = Color(1.0, 0.72, 0.28, 1.0)
	flame.material_override = flame_mat
	flame.position = pos + Vector3(0.0, 1.82, 0.0)
	parent.add_child(flame)

	var light := OmniLight3D.new()
	light.position = pos + Vector3(0.0, 2.05, 0.0)
	light.light_color = Color(1.0, 0.66, 0.28, 1.0)
	light.light_energy = 4.2
	light.omni_range = 8.5
	light.omni_attenuation = 1.5
	parent.add_child(light)
	_torch_lights.append(light)
	_torch_base_energies.append(4.2)

	# Small warm rising embers
	var embers := CPUParticles3D.new()
	embers.position = pos + Vector3(0.0, 1.85, 0.0)
	embers.amount = 14
	embers.lifetime = 1.6
	embers.randomness = 0.5
	embers.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	embers.emission_sphere_radius = 0.14
	embers.direction = Vector3(0.0, 1.0, 0.0)
	embers.spread = 22.0
	embers.gravity = Vector3(0.0, 0.4, 0.0)
	embers.initial_velocity_min = 0.4
	embers.initial_velocity_max = 1.1
	embers.scale_amount_min = 0.03
	embers.scale_amount_max = 0.07
	var em_mesh := QuadMesh.new()
	em_mesh.size = Vector2(0.09, 0.09)
	em_mesh.material = _make_glow_particle_material(Color(1.0, 0.72, 0.30, 0.9))
	embers.mesh = em_mesh
	parent.add_child(embers)


func _build_magical_particles(world: Node3D) -> void:
	# Sapphire drifting Veil motes
	var motes := CPUParticles3D.new()
	motes.name = "VeilMotes"
	motes.position = Vector3(0.0, 0.8, -3.5)
	motes.amount = 65
	motes.lifetime = 6.5
	motes.preprocess = 4.0
	motes.randomness = 0.6
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(6.5, 1.2, 5.5)
	motes.direction = Vector3(0.0, 1.0, 0.0)
	motes.spread = 28.0
	motes.gravity = Vector3(0.0, 0.06, 0.0)
	motes.initial_velocity_min = 0.15
	motes.initial_velocity_max = 0.45
	motes.scale_amount_min = 0.45
	motes.scale_amount_max = 1.25

	var mote_mesh := QuadMesh.new()
	mote_mesh.size = Vector2(0.14, 0.14)
	mote_mesh.material = _make_glow_particle_material(Color(0.55, 0.80, 1.0, 0.78))
	motes.mesh = mote_mesh
	world.add_child(motes)

	# Gold & violet sparse arcane sparks
	var sparks := CPUParticles3D.new()
	sparks.name = "ArcaneGoldSparks"
	sparks.position = Vector3(0.0, 0.5, -1.5)
	sparks.amount = 28
	sparks.lifetime = 5.0
	sparks.preprocess = 3.0
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	sparks.emission_box_extents = Vector3(4.5, 0.8, 3.5)
	sparks.direction = Vector3(0.0, 1.0, 0.0)
	sparks.spread = 35.0
	sparks.gravity = Vector3(0.0, 0.1, 0.0)
	sparks.initial_velocity_min = 0.2
	sparks.initial_velocity_max = 0.55
	sparks.scale_amount_min = 0.4
	sparks.scale_amount_max = 1.0

	var spark_mesh := QuadMesh.new()
	spark_mesh.size = Vector2(0.11, 0.11)
	spark_mesh.material = _make_glow_particle_material(Color(0.95, 0.80, 0.48, 0.80))
	sparks.mesh = spark_mesh
	world.add_child(sparks)


func _make_glow_particle_material(tint: Color) -> StandardMaterial3D:
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.28, 0.65, 1.0])
	grad.colors = PackedColorArray([
		Color(tint.r, tint.g, tint.b, tint.a),
		Color(tint.r, tint.g, tint.b, tint.a * 0.42),
		Color(tint.r, tint.g, tint.b, tint.a * 0.08),
		Color(tint.r, tint.g, tint.b, 0.0),
	])

	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 64
	tex.height = 64

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.albedo_texture = tex
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = false
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.disable_fog = true
	return mat


func _build_edge_vignette() -> void:
	# Top dark atmospheric scrim so the title is ALWAYS crisp and readable
	var top_grad := Gradient.new()
	top_grad.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	top_grad.colors = PackedColorArray([
		Color(0.02, 0.03, 0.07, 0.82),
		Color(0.02, 0.03, 0.07, 0.28),
		Color(0.02, 0.03, 0.07, 0.0),
	])
	var top_tex := GradientTexture2D.new()
	top_tex.gradient = top_grad
	top_tex.fill_from = Vector2(0.5, 0.0)
	top_tex.fill_to = Vector2(0.5, 1.0)

	var top_scrim := TextureRect.new()
	top_scrim.texture = top_tex
	top_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	top_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	top_scrim.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_scrim.anchor_bottom = 0.34
	top_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(top_scrim)

	# Bottom subtle dark scrim for grounded framing
	var bot_grad := Gradient.new()
	bot_grad.offsets = PackedFloat32Array([0.0, 1.0])
	bot_grad.colors = PackedColorArray([
		Color(0.02, 0.03, 0.07, 0.0),
		Color(0.02, 0.03, 0.07, 0.65),
	])
	var bot_tex := GradientTexture2D.new()
	bot_tex.gradient = bot_grad
	bot_tex.fill_from = Vector2(0.5, 0.0)
	bot_tex.fill_to = Vector2(0.5, 1.0)

	var bot_scrim := TextureRect.new()
	bot_scrim.texture = bot_tex
	bot_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bot_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	bot_scrim.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_scrim.anchor_top = 0.80
	bot_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bot_scrim)

	# Right blend scrim easing into the login panel
	var right_grad := Gradient.new()
	right_grad.offsets = PackedFloat32Array([0.0, 1.0])
	right_grad.colors = PackedColorArray([
		Color(0.03, 0.04, 0.09, 0.0),
		Color(0.035, 0.048, 0.095, 0.90),
	])
	var right_tex := GradientTexture2D.new()
	right_tex.gradient = right_grad
	right_tex.fill_from = Vector2(0.0, 0.5)
	right_tex.fill_to = Vector2(1.0, 0.5)

	var right_scrim := TextureRect.new()
	right_scrim.texture = right_tex
	right_scrim.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	right_scrim.stretch_mode = TextureRect.STRETCH_SCALE
	right_scrim.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	right_scrim.anchor_left = 0.78
	right_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(right_scrim)


func _spawn_gltf(parent: Node3D, path: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Node3D:
	var scene := load(path) as PackedScene
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = scl
	parent.add_child(inst)
	return inst
