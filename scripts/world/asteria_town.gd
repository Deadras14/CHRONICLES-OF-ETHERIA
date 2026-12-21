class_name AsteriaTown
extends Node3D

## Starting settlement: Town of Asteria.
## Composes town square, central fountain landmark, inn/houses, market,
## blacksmith/training yard, road, entrance gate, vegetation, and NPC placeholders
## with solid static colliders using verified KayKit & StylizedFantasy assets.

const FLOOR_TILE := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/floor_tile_large.gltf"
const PILLAR_DECOR := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/pillar_decorated.gltf"
const BANNER_BLUE := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/banner_triple_blue.gltf"
const CRATES_STACKED := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/crates_stacked.gltf"
const BARREL_DECOR := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/barrel_large_decorated.gltf"

const HOUSE_MED := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/house_medium_01.glb"
const HOUSE_SMALL := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/house_small_01.glb"
const WELL_01 := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/well_01.glb"
const MARKET_STALL := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/market_stall_fruit_01.glb"
const LAMP_POST := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/lamp_post_01.glb"
const TREE_APPLE := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/tree_apple_01.glb"
const FENCE_WOOD := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/fence_wood_01.glb"
const CART := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/cart_01.glb"
const BARREL := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/barrel_01.glb"
const CRATE_APPLES := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/crate_apples_01.glb"
const TORCH := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/torch_stand.glb"
const WALL_ARCH := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/wall_arch.glb"
const CHEST := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/chest_closed.glb"
const SWORD_PROP := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/sword.glb"
const SHIELD_PROP := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/shield.glb"
const BOTTLE_A := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/bottle_A_green.gltf"
const BOTTLE_B := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/bottle_B_green.gltf"
const BOTTLE_C := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/bottle_C_green.gltf"

var _scene_cache: Dictionary = {}
var _crystal: MeshInstance3D
var _time: float = 0.0


func _ready() -> void:
	_build_plaza_and_roads()
	_build_fountain_landmark()
	_build_entrance_gate()
	_build_buildings_and_districts()
	_build_vegetation()
	_build_npc_placeholders()


func _process(delta: float) -> void:
	_time += delta
	if _crystal != null:
		_crystal.rotation.y += delta * 0.6
		_crystal.position.y = 3.25 + sin(_time * 1.8) * 0.14


func _build_plaza_and_roads() -> void:
	# Main stone town square (24x24m)
	for gx in range(-3, 4):
		for gz in range(-3, 4):
			_spawn_asset(FLOOR_TILE, Vector3(gx * 4.0, 0.01, gz * 4.0))

	# South entrance road leading into Asteria & North frontier road
	for rz in range(4, 11):
		_spawn_asset(FLOOR_TILE, Vector3(0.0, 0.01, rz * 4.0))
	for rz in range(-10, -3):
		_spawn_asset(FLOOR_TILE, Vector3(0.0, 0.01, rz * 4.0))


func _build_fountain_landmark() -> void:
	# Multi-tiered Fantasy Capital Fountain of Asteria (stone + gold trim + water + splash VFX + Ethereal Core)
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.28, 0.31, 0.38)
	stone_mat.roughness = 0.78

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.86, 0.68, 0.28)
	gold_mat.metallic = 0.72
	gold_mat.roughness = 0.28

	# Stepped octagonal outer plinth & basin
	for tier_def in [
		{"r_top": 3.45, "r_bot": 3.65, "h": 0.22, "y": 0.11, "mat": stone_mat},
		{"r_top": 3.00, "r_bot": 3.20, "h": 0.42, "y": 0.42, "mat": stone_mat},
		{"r_top": 3.06, "r_bot": 3.06, "h": 0.08, "y": 0.63, "mat": gold_mat},
		{"r_top": 1.35, "r_bot": 1.50, "h": 0.55, "y": 0.85, "mat": stone_mat},
		{"r_top": 1.42, "r_bot": 1.42, "h": 0.07, "y": 1.14, "mat": gold_mat},
	]:
		var m := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = float(tier_def["r_top"])
		cm.bottom_radius = float(tier_def["r_bot"])
		cm.height = float(tier_def["h"])
		cm.radial_segments = 16
		m.mesh = cm
		m.material_override = tier_def["mat"]
		m.position = Vector3(0.0, float(tier_def["y"]), 0.0)
		add_child(m)

	# Shimmering lower & upper water surfaces
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(0.18, 0.62, 0.94, 0.84)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.roughness = 0.08
	wmat.metallic = 0.15
	wmat.emission_enabled = true
	wmat.emission = Color(0.14, 0.52, 0.88)
	wmat.emission_energy_multiplier = 0.55
	for w_def in [
		{"r": 2.75, "y": 0.58},
		{"r": 1.18, "y": 1.12},
	]:
		var water := MeshInstance3D.new()
		var wcyl := CylinderMesh.new()
		wcyl.top_radius = float(w_def["r"])
		wcyl.bottom_radius = float(w_def["r"])
		wcyl.height = 0.08
		wcyl.radial_segments = 16
		water.mesh = wcyl
		water.material_override = wmat
		water.position = Vector3(0.0, float(w_def["y"]), 0.0)
		add_child(water)

	# Carved KayKit central pillar + 4 corner gilded bollards
	_spawn_asset(PILLAR_DECOR, Vector3(0.0, 0.95, 0.0), Vector3.ZERO, Vector3(0.85, 0.85, 0.85))
	for ang_idx in 4:
		var ang := float(ang_idx) * (PI * 0.5) + PI * 0.25
		_spawn_asset(TORCH, Vector3(cos(ang) * 3.85, 0.0, sin(ang) * 3.85))

	# Fountain water arc particles
	var splash := GPUParticles3D.new()
	splash.amount = 32
	splash.lifetime = 1.4
	splash.position = Vector3(0.0, 2.35, 0.0)
	var spmat := ParticleProcessMaterial.new()
	spmat.direction = Vector3(0.0, 1.0, 0.0)
	spmat.spread = 42.0
	spmat.initial_velocity_min = 1.8
	spmat.initial_velocity_max = 2.6
	spmat.gravity = Vector3(0.0, -5.2, 0.0)
	spmat.scale_min = 0.06
	spmat.scale_max = 0.12
	spmat.color = Color(0.68, 0.92, 1.0, 0.8)
	splash.process_material = spmat
	var drop := SphereMesh.new()
	drop.radius = 0.45
	drop.height = 0.9
	drop.material = wmat
	splash.draw_pass_1 = drop
	add_child(splash)

	# Floating Ethereal Core Crystal + soft cyan light
	_crystal = MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.65, 1.25, 0.65)
	_crystal.mesh = prism
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.45, 0.88, 1.0)
	cmat.emission_enabled = true
	cmat.emission = Color(0.32, 0.78, 1.0)
	cmat.emission_energy_multiplier = 1.85
	_crystal.material_override = cmat
	_crystal.position = Vector3(0.0, 3.35, 0.0)
	add_child(_crystal)

	var fl := OmniLight3D.new()
	fl.light_color = Color(0.42, 0.82, 1.0)
	fl.light_energy = 1.6
	fl.omni_range = 9.0
	fl.position = Vector3(0.0, 3.2, 0.0)
	add_child(fl)

	_add_box_collider(Vector3(0.0, 1.0, 0.0), Vector3(6.2, 2.0, 6.2))

	var save_pt := Interactable.new()
	save_pt.name = "AsteriaSavePoint"
	save_pt.interaction_prompt = "Activate Asteria Save Point"
	save_pt.position = Vector3(0.0, 0.8, 3.8)
	var sc_col := CollisionShape3D.new()
	var sc_box := BoxShape3D.new()
	sc_box.size = Vector3(2.5, 2.0, 2.5)
	sc_col.shape = sc_box
	save_pt.add_child(sc_col)
	add_child(save_pt)


func _build_entrance_gate() -> void:
	# South Town Entrance Gate at Z = 16
	_spawn_asset(WALL_ARCH, Vector3(0.0, 0.0, 16.0), Vector3.ZERO, Vector3(1.5, 1.5, 1.5))
	_spawn_asset(PILLAR_DECOR, Vector3(-3.8, 0.0, 16.0), Vector3.ZERO, Vector3(1.2, 1.3, 1.2))
	_spawn_asset(PILLAR_DECOR, Vector3(3.8, 0.0, 16.0), Vector3.ZERO, Vector3(1.2, 1.3, 1.2))
	_spawn_asset(BANNER_BLUE, Vector3(-3.8, 2.2, 15.2))
	_spawn_asset(BANNER_BLUE, Vector3(3.8, 2.2, 15.2))
	_add_box_collider(Vector3(-3.8, 1.5, 16.0), Vector3(1.6, 3.0, 1.6))
	_add_box_collider(Vector3(3.8, 1.5, 16.0), Vector3(1.6, 3.0, 1.6))

	# Lamp posts along the square
	for lp in [
		Vector3(-4.2, 0.0, 9.5), Vector3(4.2, 0.0, 9.5),
		Vector3(-6.5, 0.0, -5.5), Vector3(6.5, 0.0, -5.5),
	]:
		_spawn_asset(LAMP_POST, lp)
		_add_box_collider(lp + Vector3(0.0, 1.4, 0.0), Vector3(0.6, 2.8, 0.6))


func _build_buildings_and_districts() -> void:
	# INN & RESIDENTIAL QUARTER (West side)
	_spawn_asset(HOUSE_MED, Vector3(-13.5, 0.0, -4.0), Vector3(0.0, deg_to_rad(90.0), 0.0), Vector3(1.25, 1.25, 1.25))
	_add_box_collider(Vector3(-13.5, 2.5, -4.0), Vector3(6.8, 5.0, 7.2))

	_spawn_asset(HOUSE_SMALL, Vector3(-13.0, 0.0, 6.5), Vector3(0.0, deg_to_rad(90.0), 0.0), Vector3(1.2, 1.2, 1.2))
	_add_box_collider(Vector3(-13.0, 2.0, 6.5), Vector3(5.4, 4.0, 5.4))

	_spawn_asset(FENCE_WOOD, Vector3(-9.5, 0.0, 11.0))
	_spawn_asset(FENCE_WOOD, Vector3(-12.5, 0.0, 11.0))
	_spawn_asset(WELL_01, Vector3(-10.5, 0.0, 2.5))
	_add_box_collider(Vector3(-10.5, 1.0, 2.5), Vector3(1.8, 2.0, 1.8))

	# MERCHANT MARKET (East-North side)
	_spawn_asset(HOUSE_MED, Vector3(13.5, 0.0, -5.0), Vector3(0.0, deg_to_rad(-90.0), 0.0), Vector3(1.2, 1.2, 1.2))
	_add_box_collider(Vector3(13.5, 2.5, -5.0), Vector3(6.8, 5.0, 7.0))

	_spawn_asset(MARKET_STALL, Vector3(8.5, 0.0, 1.5), Vector3(0.0, deg_to_rad(-115.0), 0.0), Vector3(1.15, 1.15, 1.15))
	_add_box_collider(Vector3(8.5, 1.2, 1.5), Vector3(3.0, 2.4, 2.4))
	_spawn_asset(MARKET_STALL, Vector3(9.2, 0.0, -1.8), Vector3(0.0, deg_to_rad(-75.0), 0.0), Vector3(1.1, 1.1, 1.1))
	_add_box_collider(Vector3(9.2, 1.2, -1.8), Vector3(2.8, 2.4, 2.2))

	# TRAINING GROUNDS (North-West Asteria)
	_spawn_asset(FENCE_WOOD, Vector3(-8.5, 0.0, -12.5), Vector3(0.0, deg_to_rad(90.0), 0.0))
	_spawn_asset(TORCH, Vector3(-6.2, 0.0, -11.5))
	_spawn_asset(SHIELD_PROP, Vector3(-7.0, 0.9, -11.2))
	_spawn_asset(CRATE_APPLES, Vector3(6.8, 0.0, 3.8))
	_spawn_asset(BARREL, Vector3(7.4, 0.0, 4.8))
	_spawn_asset(CART, Vector3(9.8, 0.0, 7.5), Vector3(0.0, deg_to_rad(-35.0), 0.0))
	_add_box_collider(Vector3(9.8, 1.0, 7.5), Vector3(2.8, 2.0, 2.2))

	# BLACKSMITH & TRAINING AREA (North-East & North-West)
	_spawn_asset(HOUSE_SMALL, Vector3(12.5, 0.0, 11.0), Vector3(0.0, deg_to_rad(-110.0), 0.0), Vector3(1.15, 1.15, 1.15))
	_add_box_collider(Vector3(12.5, 2.0, 11.0), Vector3(5.2, 4.0, 5.2))
	_spawn_asset(TORCH, Vector3(9.2, 0.0, 10.2))
	_spawn_asset(CHEST, Vector3(9.8, 0.0, 11.6), Vector3(0.0, deg_to_rad(-90.0), 0.0))
	_spawn_asset(CRATES_STACKED, Vector3(-7.8, 0.0, -10.2))
	_add_box_collider(Vector3(-7.8, 1.0, -10.2), Vector3(2.0, 2.0, 2.0))
	_spawn_asset(BARREL_DECOR, Vector3(-5.8, 0.0, -10.5))
	_spawn_asset(SWORD_PROP, Vector3(8.5, 1.0, 10.6), Vector3(0.0, 0.0, deg_to_rad(30.0)))
	_spawn_asset(SHIELD_PROP, Vector3(8.2, 0.9, 11.2))

	# Blacksmith Forge Anvil Station
	var forge_inter := Interactable.new()
	forge_inter.interaction_prompt = "Craft at Blacksmith Forge"
	forge_inter.position = Vector3(8.6, 0.9, 10.8)
	var fcol := CollisionShape3D.new()
	var fsph := SphereShape3D.new()
	fsph.radius = 1.6
	fcol.shape = fsph
	forge_inter.add_child(fcol)
	add_child(forge_inter)

	# ALCHEMY STATION (South-West near Inn)
	_spawn_asset(BARREL, Vector3(-6.8, 0.0, 3.2))
	_spawn_asset(BOTTLE_A, Vector3(-6.6, 1.0, 3.1))
	_spawn_asset(BOTTLE_B, Vector3(-7.0, 1.0, 3.3))
	_spawn_asset(BOTTLE_C, Vector3(-6.8, 1.0, 3.0))
	var alch_inter := Interactable.new()
	alch_inter.interaction_prompt = "Brew at Alchemy Table"
	alch_inter.position = Vector3(-6.8, 0.9, 3.2)
	var acol := CollisionShape3D.new()
	var asph := SphereShape3D.new()
	asph.radius = 1.6
	acol.shape = asph
	alch_inter.add_child(acol)
	add_child(alch_inter)


func _build_vegetation() -> void:
	var tree_positions := [
		Vector3(-19.5, 0.0, -12.0), Vector3(-21.0, 0.0, 1.0), Vector3(-18.5, 0.0, 15.0),
		Vector3(19.5, 0.0, -11.0), Vector3(20.5, 0.0, 3.0), Vector3(18.5, 0.0, 16.5),
		Vector3(-9.5, 0.0, -18.5), Vector3(9.5, 0.0, -18.5),
		Vector3(-12.0, 0.0, 21.0), Vector3(12.0, 0.0, 21.0),
		Vector3(-28.0, 0.0, -24.0), Vector3(26.0, 0.0, -22.0),
		Vector3(-26.0, 0.0, 26.0), Vector3(28.0, 0.0, 28.0),
	]
	for tp in tree_positions:
		var s := randf_range(0.95, 1.35)
		_spawn_asset(TREE_APPLE, tp, Vector3(0.0, randf_range(0.0, TAU), 0.0), Vector3.ONE * s)
		_add_box_collider(tp + Vector3(0.0, 1.5, 0.0), Vector3(1.4, 3.0, 1.4))


func _build_npc_placeholders() -> void:
	var npcs := [
		{"name": "Innkeeper Mara", "model": "mage", "pos": Vector3(-9.2, 0.0, -3.2), "yaw": deg_to_rad(75.0)},
		{"name": "Merchant Pip", "model": "rogue_hooded", "pos": Vector3(7.2, 0.0, 1.5), "yaw": deg_to_rad(-100.0)},
		{"name": "Blacksmith Doran", "model": "knight", "pos": Vector3(8.5, 0.0, 10.2), "yaw": deg_to_rad(-120.0)},
		{"name": "Alchemist Lyra", "model": "mage", "pos": Vector3(-6.2, 0.0, 4.2), "yaw": deg_to_rad(45.0)},
		{"name": "Guard Captain Rhea", "model": "knight", "pos": Vector3(-3.2, 0.0, 14.5), "yaw": deg_to_rad(15.0)},
		{"name": "Training Instructor", "model": "barbarian", "pos": Vector3(-7.8, 0.0, 12.2), "yaw": deg_to_rad(30.0)},
		{"name": "Grand Elder Aurelion", "model": "mage", "pos": Vector3(0.0, 0.0, -7.2), "yaw": deg_to_rad(0.0)},
		{"name": "Scholar Eldrin", "model": "mage", "pos": Vector3(6.5, 0.0, -7.2), "yaw": deg_to_rad(-35.0)},
		{"name": "Kaelen, the Veiled Wanderer", "model": "rogue_hooded", "pos": Vector3(-11.0, 0.0, 9.5), "yaw": deg_to_rad(60.0)},
		{"name": "Teleport Guide Seraphina", "model": "mage", "pos": Vector3(4.2, 0.0, 14.5), "yaw": deg_to_rad(-20.0)},
	]
	for npc in npcs:
		NpcVisualBuilder.build_npc(str(npc["name"]), npc["pos"], float(npc["yaw"]), self)


func _spawn_asset(path: String, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, parent: Node3D = self) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var scene: PackedScene = _scene_cache.get(path, null) as PackedScene
	if scene == null:
		scene = load(path) as PackedScene
		if scene != null:
			_scene_cache[path] = scene
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation = rot
	inst.scale = scl
	parent.add_child(inst)
	return inst


func _add_box_collider(center: Vector3, box_size: Vector3) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = box_size
	col.shape = shape
	col.position = center
	body.add_child(col)
	add_child(body)
