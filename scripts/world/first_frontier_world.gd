class_name FirstFrontierWorld
extends Node3D

## First explorable MMORPG region: Etheria — The First Frontier.
## Hosts the Town of Asteria, surrounding frontier grasslands, river & mountain
## landmarks, world boundaries, atmospheric lighting/particles, and PlayerSpawn.

const WORLD_HALF_EXTENT := 62.0

var _particles: GPUParticles3D
var _gathering_nodes: Dictionary = {} # node_id -> GatheringNode
var _spawner: WorldMonsterSpawner


func _ready() -> void:
	_build_atmosphere()
	_build_terrain_and_bounds()
	_build_frontier_landmarks()
	_build_gathering_nodes()
	_build_exploration_landmarks()
	_build_kaykit_forest_biome()
	_build_stylized_nature_details()
	_build_zone_npcs()
	_build_travel_portals()
	_spawner = WorldMonsterSpawner.new()
	_spawner.name = "WorldMonsterSpawner"
	add_child(_spawner)
	_build_ambient_particles()


func get_monster_spawner() -> WorldMonsterSpawner:
	return _spawner


func _build_atmosphere() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.14, 0.28, 0.58)
	sky_mat.sky_horizon_color = Color(0.56, 0.72, 0.90)
	sky_mat.ground_bottom_color = Color(0.12, 0.16, 0.14)
	sky_mat.ground_horizon_color = Color(0.42, 0.56, 0.64)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = true
	env.fog_light_color = Color(0.58, 0.72, 0.88)
	env.fog_density = 0.0055
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_hdr_threshold = 1.0
	env.glow_bloom = 0.10
	env.ssao_enabled = true
	env.ssao_radius = 1.1
	env.ssao_intensity = 1.2
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 38.0, 0.0)
	sun.light_color = Color(1.0, 0.95, 0.84)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)


func _build_terrain_and_bounds() -> void:
	# Solid walkable ground plane (140x140m)
	var ground_body := StaticBody3D.new()
	ground_body.name = "FrontierGround"
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(140.0, 2.0, 140.0)
	col.shape = box
	col.position = Vector3(0.0, -1.0, 0.0)
	ground_body.add_child(col)
	add_child(ground_body)

	var grass := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(140.0, 140.0)
	grass.mesh = plane
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.22, 0.42, 0.25)
	gmat.roughness = 0.92
	grass.material_override = gmat
	add_child(grass)

	# Walkable NavigationRegion3D for QuestAutoNavigator / NavigationAgent3D
	var nav_reg := NavigationRegion3D.new()
	nav_reg.name = "FrontierNavRegion"
	var nav_mesh := NavigationMesh.new()
	nav_mesh.agent_radius = 0.55
	nav_mesh.agent_max_climb = 0.4
	nav_mesh.cell_size = 0.4
	nav_mesh.cell_height = 0.25
	nav_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav_mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_ROOT_NODE_CHILDREN
	nav_mesh.set_vertices(PackedVector3Array([
		Vector3(-58.0, 0.05, -58.0),
		Vector3(58.0, 0.05, -58.0),
		Vector3(58.0, 0.05, 58.0),
		Vector3(-58.0, 0.05, 58.0),
	]))
	nav_mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	nav_reg.navigation_mesh = nav_mesh
	add_child(nav_reg)
	nav_reg.call_deferred("bake_navigation_mesh", false)

	# Dirt/Stone Frontier Roads & Grassland Variation Patches
	for rdef in [
		{"pos": Vector3(0.0, 0.015, -36.0), "size": Vector2(5.2, 34.0), "col": Color(0.44, 0.38, 0.29)},
		{"pos": Vector3(-11.0, 0.014, -30.0), "size": Vector2(22.0, 3.8), "col": Color(0.40, 0.36, 0.28)},
		{"pos": Vector3(-26.0, 0.012, 8.0), "size": Vector2(26.0, 22.0), "col": Color(0.18, 0.36, 0.21)},
		{"pos": Vector3(26.0, 0.012, -16.0), "size": Vector2(28.0, 26.0), "col": Color(0.20, 0.38, 0.22)},
	]:
		var patch := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = rdef["size"]
		patch.mesh = pm
		patch.position = rdef["pos"]
		var pmat := StandardMaterial3D.new()
		pmat.albedo_color = rdef["col"]
		pmat.roughness = 0.94
		patch.material_override = pmat
		add_child(patch)

	# Perimeter world boundaries so players cannot walk off the edge
	var walls := [
		[Vector3(0.0, 4.0, -WORLD_HALF_EXTENT), Vector3(130.0, 10.0, 2.0)],
		[Vector3(0.0, 4.0, WORLD_HALF_EXTENT), Vector3(130.0, 10.0, 2.0)],
		[Vector3(-WORLD_HALF_EXTENT, 4.0, 0.0), Vector3(2.0, 10.0, 130.0)],
		[Vector3(WORLD_HALF_EXTENT, 4.0, 0.0), Vector3(2.0, 10.0, 130.0)],
	]
	for w in walls:
		var wb := StaticBody3D.new()
		var wc := CollisionShape3D.new()
		var wbox := BoxShape3D.new()
		wbox.size = w[1]
		wc.shape = wbox
		wc.position = w[0]
		wb.add_child(wc)
		add_child(wb)


func _build_frontier_landmarks() -> void:
	# Stylized river running along the northern frontier (Z = -42)
	var river := MeshInstance3D.new()
	var rmesh := PlaneMesh.new()
	rmesh.size = Vector2(140.0, 10.0)
	river.mesh = rmesh
	river.position = Vector3(0.0, 0.04, -42.0)
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.18, 0.56, 0.84, 0.88)
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.roughness = 0.12
	river.material_override = rmat
	add_child(river)

	# Stone bridge crossing the river at X = 0, Z = -42
	var bridge := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(6.5, 0.4, 12.0)
	bridge.mesh = bmesh
	bridge.position = Vector3(0.0, 0.15, -42.0)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.42, 0.44, 0.50)
	bridge.material_override = bmat
	add_child(bridge)

	# Distant low-poly mountain ring
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.24, 0.28, 0.38)
	mmat.roughness = 0.95
	for i in 16:
		var ang := float(i) * (TAU / 16.0)
		var dist := 78.0 + float(i % 3) * 8.0
		var mtn := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 1.5
		cone.bottom_radius = 16.0 + float(i % 4) * 3.0
		cone.height = 24.0 + float(i % 5) * 6.0
		cone.radial_segments = 6
		mtn.mesh = cone
		mtn.material_override = mmat
		mtn.position = Vector3(cos(ang) * dist, cone.height * 0.42, sin(ang) * dist)
		add_child(mtn)


func _build_ambient_particles() -> void:
	_particles = GPUParticles3D.new()
	_particles.amount = 36
	_particles.lifetime = 5.0
	_particles.position = Vector3(0.0, 2.5, 0.0)
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pmat.emission_box_extents = Vector3(28.0, 3.0, 28.0)
	pmat.direction = Vector3(0.2, 0.5, 0.1)
	pmat.initial_velocity_min = 0.2
	pmat.initial_velocity_max = 0.6
	pmat.gravity = Vector3.ZERO
	pmat.scale_min = 0.05
	pmat.scale_max = 0.12
	pmat.color = Color(0.85, 0.95, 1.0, 0.65)
	_particles.process_material = pmat

	var sphere := SphereMesh.new()
	sphere.radius = 0.45
	sphere.height = 0.9
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.85, 0.95, 1.0, 0.65)
	sphere.material = smat
	_particles.draw_pass_1 = sphere
	add_child(_particles)


func _build_gathering_nodes() -> void:
	for nd in ProfessionCatalog.GATHERING_NODES:
		var gn := GatheringNode.new()
		gn.name = "GatheringNode_" + str(nd["node_id"])
		gn.setup_node(nd)
		add_child(gn)
		_gathering_nodes[str(nd["node_id"])] = gn

	# Ancient Core Inscription Lore Monument
	var lore_stone := Interactable.new()
	lore_stone.interaction_prompt = "Inspect Ancient Core Inscription"
	lore_stone.position = Vector3(-6.5, 0.0, -26.0)
	var lcol := CollisionShape3D.new()
	var lbox := BoxShape3D.new()
	lbox.size = Vector3(2.2, 2.2, 2.2)
	lcol.shape = lbox
	lcol.position = Vector3(0.0, 1.0, 0.0)
	lore_stone.add_child(lcol)
	var lmesh := MeshInstance3D.new()
	var pillar := BoxMesh.new()
	pillar.size = Vector3(0.9, 2.2, 0.5)
	lmesh.mesh = pillar
	lmesh.position = Vector3(0.0, 1.1, 0.0)
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.24, 0.28, 0.36)
	lmat.emission_enabled = true
	lmat.emission = Color(0.32, 0.72, 1.0)
	lmat.emission_energy_multiplier = 0.8
	lmesh.material_override = lmat
	lore_stone.add_child(lmesh)
	add_child(lore_stone)

	# Dungeon Entrance Portal: The Forgotten Catacombs
	var portal := Interactable.new()
	portal.interaction_prompt = "Enter The Forgotten Catacombs (Lv. 5)"
	portal.position = Vector3(-22.0, 0.0, -34.0)
	var pcol := CollisionShape3D.new()
	var psph := SphereShape3D.new()
	psph.radius = 2.0
	pcol.shape = psph
	pcol.position = Vector3(0.0, 1.0, 0.0)
	portal.add_child(pcol)

	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.15
	tor.outer_radius = 1.45
	ring.mesh = tor
	ring.position = Vector3(0.0, 1.4, 0.0)
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(0.55, 0.25, 0.95)
	ring.material_override = rmat
	portal.add_child(ring)

	var lbl := Label3D.new()
	lbl.text = "THE FORGOTTEN CATACOMBS\n[Dungeon • Rec. Lv. 5]"
	lbl.position = Vector3(0.0, 3.1, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 30
	lbl.outline_size = 7
	lbl.modulate = Color(0.75, 0.55, 1.0)
	portal.add_child(lbl)
	add_child(portal)

func _build_exploration_landmarks() -> void:
	var lms := [
		{"id": "lm_sunken_bridge_shrine", "prompt": "Discover Sunken Bridge Shrine", "pos": Vector3(-14.0, 0.0, -30.0), "color": Color(0.35, 0.85, 1.0)},
		{"id": "lm_whispering_cairn", "prompt": "Discover Whispering Cairn", "pos": Vector3(18.0, 0.0, -24.0), "color": Color(0.76, 0.50, 0.98)},
		{"id": "lm_hidden_frontier_cache", "prompt": "Discover Hidden Frontier Cache", "pos": Vector3(-36.0, 0.0, 22.0), "color": Color(0.96, 0.78, 0.32)},
	]
	for lm in lms:
		var inter := Interactable.new()
		inter.name = str(lm["id"])
		inter.interaction_prompt = str(lm["prompt"])
		inter.position = lm["pos"]
		var col := CollisionShape3D.new()
		var sph := SphereShape3D.new()
		sph.radius = 2.0
		col.shape = sph
		col.position = Vector3(0.0, 1.0, 0.0)
		inter.add_child(col)
		var mesh := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.8, 1.4, 0.8)
		mesh.mesh = prism
		mesh.position = Vector3(0.0, 0.9, 0.0)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = lm["color"]
		mat.emission_enabled = true
		mat.emission = lm["color"]
		mat.emission_energy_multiplier = 1.1
		mesh.material_override = mat
		inter.add_child(mesh)
		add_child(inter)


func get_gathering_node(node_id: String) -> GatheringNode:
	return _gathering_nodes.get(node_id, null) as GatheringNode


func _build_zone_npcs() -> void:
	var zone_npcs := [
		# Beginner Meadow (Lv. 1-3)
		{"name": "Meadow Caretaker Elwen", "pos": Vector3(-15.5, 0.0, 21.0), "yaw": deg_to_rad(-45.0)},
		{"name": "Field Researcher Tomas", "pos": Vector3(-17.2, 0.0, 17.5), "yaw": deg_to_rad(-25.0)},
		# Whispering Fields (Lv. 3-5)
		{"name": "Farmer Bram", "pos": Vector3(19.5, 0.0, 12.0), "yaw": deg_to_rad(110.0)},
		{"name": "Hunter Selene", "pos": Vector3(21.0, 0.0, 6.5), "yaw": deg_to_rad(85.0)},
		# Forest Outskirts (Lv. 5-7)
		{"name": "Ranger Kael", "pos": Vector3(-18.5, 0.0, -9.5), "yaw": deg_to_rad(-135.0)},
		{"name": "Herbalist Mira", "pos": Vector3(-21.0, 0.0, -6.5), "yaw": deg_to_rad(-115.0)},
		# Ancient Forest (Lv. 7-10)
		{"name": "Forest Guardian Thalen", "pos": Vector3(-10.5, 0.0, -31.0), "yaw": deg_to_rad(15.0)},
		{"name": "Ancient Scholar Erynd", "pos": Vector3(-7.0, 0.0, -33.0), "yaw": deg_to_rad(-20.0)},
	]
	for znpc in zone_npcs:
		NpcVisualBuilder.build_npc(str(znpc["name"]), znpc["pos"], float(znpc["yaw"]), self)


func _build_travel_portals() -> void:
	var portals := [
		{"id": "p_asteria_meadow", "src": "asteria", "dst": "beginner_meadow", "pos": Vector3(-12.5, 0.0, 17.5), "yaw": deg_to_rad(-35.0)},
		{"id": "p_meadow_fields", "src": "beginner_meadow", "dst": "whispering_fields", "pos": Vector3(14.0, 0.0, 14.0), "yaw": deg_to_rad(45.0)},
		{"id": "p_fields_outskirts", "src": "whispering_fields", "dst": "forest_outskirts", "pos": Vector3(-14.0, 0.0, -5.5), "yaw": deg_to_rad(-135.0)},
		{"id": "p_outskirts_ancient", "src": "forest_outskirts", "dst": "ancient_forest", "pos": Vector3(-12.0, 0.0, -25.0), "yaw": deg_to_rad(10.0)},
	]
	for p in portals:
		var tp := TravelPortal.new()
		tp.setup(str(p["id"]), str(p["src"]), str(p["dst"]), p["pos"], float(p["yaw"]))
		add_child(tp)


func _build_kaykit_forest_biome() -> void:
	const FN := "res://assets/environment/forest_nature/Assets/gltf/"
	var forest_root := Node3D.new()
	forest_root.name = "KayKitForestBiome"
	add_child(forest_root)

	var cache: Dictionary = {}
	var placements: Array[Dictionary] = [
		# Beginner Meadow perimeter (leaves center combat area & Asteria r < 19.5m clear)
		{"p": FN + "Tree_1_A_Color1.gltf", "pos": Vector3(-31.0, 0.0, 20.0), "scl": 1.3, "col": true},
		{"p": FN + "Tree_1_B_Color1.gltf", "pos": Vector3(-33.0, 0.0, 31.0), "scl": 1.25, "col": true},
		{"p": FN + "Bush_1_A_Color1.gltf", "pos": Vector3(-26.5, 0.0, 18.0), "scl": 1.1, "col": false},
		{"p": FN + "Bush_2_A_Color1.gltf", "pos": Vector3(-16.0, 0.0, 32.0), "scl": 1.0, "col": false},
		{"p": FN + "Grass_1_A_Color1.gltf", "pos": Vector3(-21.5, 0.0, 24.5), "scl": 1.2, "col": false},
		{"p": FN + "Grass_2_A_Color1.gltf", "pos": Vector3(-24.0, 0.0, 27.5), "scl": 1.2, "col": false},
		{"p": FN + "Rock_1_A_Color1.gltf", "pos": Vector3(-29.0, 0.0, 25.0), "scl": 1.0, "col": true},
		# Forest Outskirts transition (west / northwest)
		{"p": FN + "Tree_2_A_Color1.gltf", "pos": Vector3(-33.0, 0.0, -9.0), "scl": 1.45, "col": true},
		{"p": FN + "Tree_2_B_Color1.gltf", "pos": Vector3(-35.0, 0.0, -19.0), "scl": 1.5, "col": true},
		{"p": FN + "Tree_2_C_Color1.gltf", "pos": Vector3(-25.0, 0.0, -25.0), "scl": 1.4, "col": true},
		{"p": FN + "Bush_3_A_Color1.gltf", "pos": Vector3(-27.0, 0.0, -12.0), "scl": 1.2, "col": false},
		{"p": FN + "Rock_2_A_Color1.gltf", "pos": Vector3(-32.0, 0.0, -14.0), "scl": 1.2, "col": true},
		# Ancient Forest (dense canopy, gnarled bare trees & boulders in north)
		{"p": FN + "Tree_3_A_Color1.gltf", "pos": Vector3(-28.0, 0.0, -35.0), "scl": 1.75, "col": true},
		{"p": FN + "Tree_4_A_Color1.gltf", "pos": Vector3(-18.0, 0.0, -47.0), "scl": 1.85, "col": true},
		{"p": FN + "Tree_3_B_Color1.gltf", "pos": Vector3(-4.0, 0.0, -45.0), "scl": 1.7, "col": true},
		{"p": FN + "Tree_4_B_Color1.gltf", "pos": Vector3(8.0, 0.0, -46.0), "scl": 1.8, "col": true},
		{"p": FN + "Tree_Bare_1_A_Color1.gltf", "pos": Vector3(-26.0, 0.0, -44.0), "scl": 1.6, "col": true},
		{"p": FN + "Tree_Bare_2_A_Color1.gltf", "pos": Vector3(17.0, 0.0, -42.0), "scl": 1.65, "col": true},
		{"p": FN + "Bush_4_A_Color1.gltf", "pos": Vector3(-16.0, 0.0, -34.0), "scl": 1.3, "col": false},
		{"p": FN + "Rock_1_C_Color1.gltf", "pos": Vector3(-10.0, 0.0, -41.0), "scl": 1.4, "col": true},
		{"p": FN + "Rock_2_C_Color1.gltf", "pos": Vector3(6.0, 0.0, -35.0), "scl": 1.35, "col": true},
	]
	for i in range(placements.size()):
		var pl: Dictionary = placements[i]
		var pos: Vector3 = pl["pos"]
		if MonsterSpawnRegistry.is_in_safe_zone("first_frontier", pos):
			continue
		var path := str(pl["p"])
		if not ResourceLoader.exists(path):
			continue
		var sc: PackedScene = cache.get(path, null) as PackedScene
		if sc == null:
			sc = load(path) as PackedScene
			if sc != null:
				cache[path] = sc
		if sc == null:
			continue
		var inst := sc.instantiate() as Node3D
		if inst == null:
			continue
		inst.position = pos
		inst.rotation.y = float(i) * 1.17
		inst.scale = Vector3.ONE * float(pl["scl"])
		forest_root.add_child(inst)
		if bool(pl["col"]):
			var body := StaticBody3D.new()
			body.position = pos
			var col := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.65
			cyl.height = 3.2
			col.shape = cyl
			col.position = Vector3(0.0, 1.6, 0.0)
			body.add_child(col)
			forest_root.add_child(body)


func _build_stylized_nature_details() -> void:
	const SN := "res://assets/environment/stylized_nature/glTF/"
	var nature_root := Node3D.new()
	nature_root.name = "StylizedNatureMegaKitBiome"
	add_child(nature_root)

	var cache: Dictionary = {}
	var placements: Array[Dictionary] = [
		# Beginner Meadow (flowers, clovers, flowering bushes, stepping stones)
		{"p": SN + "Flower_3_Group.gltf", "pos": Vector3(-19.5, 0.0, 22.5), "scl": 1.15, "col": false},
		{"p": SN + "Flower_4_Group.gltf", "pos": Vector3(-23.0, 0.0, 20.5), "scl": 1.1, "col": false},
		{"p": SN + "Clover_1.gltf", "pos": Vector3(-18.0, 0.0, 26.0), "scl": 1.2, "col": false},
		{"p": SN + "Clover_2.gltf", "pos": Vector3(-25.5, 0.0, 24.0), "scl": 1.2, "col": false},
		{"p": SN + "Bush_Common_Flowers.gltf", "pos": Vector3(-27.5, 0.0, 21.5), "scl": 1.1, "col": false},
		{"p": SN + "Grass_Common_Short.gltf", "pos": Vector3(-20.5, 0.0, 29.0), "scl": 1.15, "col": false},
		{"p": SN + "RockPath_Round_Small_1.gltf", "pos": Vector3(-14.5, 0.01, 20.0), "scl": 1.0, "col": false},
		# Whispering Fields (east frontier trees, tall wispy grass, boulders)
		{"p": SN + "CommonTree_1.gltf", "pos": Vector3(28.0, 0.0, 14.0), "scl": 1.35, "col": true},
		{"p": SN + "CommonTree_3.gltf", "pos": Vector3(31.0, 0.0, 4.0), "scl": 1.4, "col": true},
		{"p": SN + "Grass_Common_Tall.gltf", "pos": Vector3(24.0, 0.0, 10.5), "scl": 1.2, "col": false},
		{"p": SN + "Grass_Wispy_Tall.gltf", "pos": Vector3(26.5, 0.0, 7.5), "scl": 1.25, "col": false},
		{"p": SN + "Rock_Medium_1.gltf", "pos": Vector3(29.5, 0.0, 9.5), "scl": 1.1, "col": true},
		{"p": SN + "Pebble_Round_2.gltf", "pos": Vector3(22.0, 0.0, 13.5), "scl": 1.1, "col": false},
		# Forest Outskirts (pines, ferns, forest mushrooms)
		{"p": SN + "Pine_1.gltf", "pos": Vector3(-29.5, 0.0, -7.0), "scl": 1.45, "col": true},
		{"p": SN + "Pine_3.gltf", "pos": Vector3(-31.5, 0.0, -16.5), "scl": 1.5, "col": true},
		{"p": SN + "Fern_1.gltf", "pos": Vector3(-24.0, 0.0, -10.5), "scl": 1.2, "col": false},
		{"p": SN + "Plant_1_Big.gltf", "pos": Vector3(-26.0, 0.0, -15.0), "scl": 1.15, "col": false},
		{"p": SN + "Mushroom_Common.gltf", "pos": Vector3(-28.0, 0.0, -11.5), "scl": 1.35, "col": false},
		{"p": SN + "Rock_Medium_2.gltf", "pos": Vector3(-30.5, 0.0, -12.5), "scl": 1.15, "col": true},
		# Ancient Forest (twisted ancient trees, dead trees, shelf mushrooms, moss rocks)
		{"p": SN + "TwistedTree_1.gltf", "pos": Vector3(-22.0, 0.0, -39.0), "scl": 1.65, "col": true},
		{"p": SN + "TwistedTree_3.gltf", "pos": Vector3(4.0, 0.0, -39.0), "scl": 1.7, "col": true},
		{"p": SN + "DeadTree_2.gltf", "pos": Vector3(-14.0, 0.0, -45.0), "scl": 1.5, "col": true},
		{"p": SN + "DeadTree_4.gltf", "pos": Vector3(13.5, 0.0, -41.0), "scl": 1.55, "col": true},
		{"p": SN + "Mushroom_Laetiporus.gltf", "pos": Vector3(-19.5, 0.0, -36.5), "scl": 1.4, "col": false},
		{"p": SN + "Rock_Medium_3.gltf", "pos": Vector3(10.0, 0.0, -37.5), "scl": 1.25, "col": true},
	]
	for i in range(placements.size()):
		var pl: Dictionary = placements[i]
		var pos: Vector3 = pl["pos"]
		if MonsterSpawnRegistry.is_in_safe_zone("first_frontier", pos):
			continue
		var path := str(pl["p"])
		if not ResourceLoader.exists(path):
			continue
		var sc: PackedScene = cache.get(path, null) as PackedScene
		if sc == null:
			sc = load(path) as PackedScene
			if sc != null:
				cache[path] = sc
		if sc == null:
			continue
		var inst := sc.instantiate() as Node3D
		if inst == null:
			continue
		inst.position = pos
		inst.rotation.y = float(i) * 0.93
		inst.scale = Vector3.ONE * float(pl["scl"])
		nature_root.add_child(inst)
		if bool(pl["col"]):
			var body := StaticBody3D.new()
			body.position = pos
			var col := CollisionShape3D.new()
			var cyl := CylinderShape3D.new()
			cyl.radius = 0.6
			cyl.height = 3.0
			col.shape = cyl
			col.position = Vector3(0.0, 1.5, 0.0)
			body.add_child(col)
			nature_root.add_child(body)
