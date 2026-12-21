class_name ForgottenCatacombs
extends Node3D

## First Playable MMORPG Dungeon: The Forgotten Catacombs.
## Built from KayKit Dungeon Pack 1.1 FREE modular GLTFs and Quaternius Monsters.
## Connected 9-area layout: Entrance -> Main Corridor -> Room 1 -> Trap Corridor
## -> Room 2 -> Elite Chamber -> Treasure Room -> Boss Chamber -> Exit.

signal monster_defeated(monster: DungeonMonster)
signal boss_hp_changed(boss_name: String, cur_hp: int, max_hp: int)
signal boss_phase_changed(phase: int, phase_title: String)
signal boss_telegraph_warning(warning_text: String, duration: float)
signal trap_damaged_player(amount: int, trap_name: String)

const GLTF_DIR := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/"
const FLOOR_TILE := GLTF_DIR + "floor_tile_large.gltf"
const FLOOR_ROCKS := GLTF_DIR + "floor_tile_large_rocks.gltf"
const WALL_SOLID := GLTF_DIR + "wall.gltf"
const WALL_ARCHED := GLTF_DIR + "wall_arched.gltf"
const WALL_GATED := GLTF_DIR + "wall_gated.gltf"
const PILLAR := GLTF_DIR + "pillar_decorated.gltf"
const TORCH_MOUNT := GLTF_DIR + "torch_mounted.gltf"
const CANDLE_TRIPLE := GLTF_DIR + "candle_triple.gltf"
const SPIKE_FLOOR := GLTF_DIR + "floor_tile_big_spikes.gltf"
const CHEST_GOLD := GLTF_DIR + "chest_gold.gltf"
const RUBBLE := GLTF_DIR + "rubble_large.gltf"

var _scene_cache: Dictionary = {}
var _gates: Dictionary = {} # stage_num -> Node3D
var _monsters: Array[DungeonMonster] = []
var _traps: Array[Dictionary] = [] # {pos: Vector3, warn_mesh: MeshInstance3D, active: bool}
var _trap_timer: float = 0.0
var _trap_tick_cd: float = 0.0
var _player_ref: Node3D
var _boss: DungeonMonster


func _ready() -> void:
	_build_atmosphere()
	_build_architecture()
	_build_dungeon_ruins_details()
	_build_traps_and_interactables()
	_build_catacomb_npcs()
	_spawn_encounters()


func set_player(p: Node3D) -> void:
	_player_ref = p
	for m in _monsters:
		if is_instance_valid(m):
			m.set_player_target(p)


func get_spawn_position() -> Vector3:
	return Vector3(0.0, 0.25, 9.0)


func unlock_stage(stage: int) -> void:
	if _gates.has(stage):
		var g: Node3D = _gates[stage]
		if is_instance_valid(g):
			var tw := g.create_tween()
			tw.tween_property(g, "position:y", -4.5, 0.65).set_ease(Tween.EASE_IN)
			tw.tween_callback(func() -> void:
				if is_instance_valid(g):
					g.visible = false
					var col := g.get_node_or_null("GateBody/GateCol") as CollisionShape3D
					if col != null:
						col.disabled = true
			)
	# Unlock treasure room (key 99) when boss (stage 4) is defeated
	if stage >= 4 and stage != 99 and _gates.has(99):
		unlock_stage(99)


func _process(delta: float) -> void:
	_trap_timer += delta
	_trap_tick_cd = maxf(_trap_tick_cd - delta, 0.0)
	var cycle := fmod(_trap_timer, 3.6)
	var is_hot := cycle >= 1.6 and cycle <= 2.6
	var is_warn := cycle >= 0.8 and cycle < 1.6

	for trap_entry in _traps:
		var wm: MeshInstance3D = trap_entry["warn_mesh"]
		if wm != null and wm.material_override is StandardMaterial3D:
			var sm := wm.material_override as StandardMaterial3D
			sm.albedo_color = Color(1.0, 0.18, 0.12, 0.72) if is_hot else (Color(1.0, 0.65, 0.15, 0.48) if is_warn else Color(0.35, 0.12, 0.12, 0.18))
		if is_hot and _trap_tick_cd <= 0.0 and _player_ref != null and is_instance_valid(_player_ref):
			var ppos := _player_ref.global_position
			var tpos: Vector3 = trap_entry["pos"]
			if absf(ppos.x - tpos.x) <= 1.8 and absf(ppos.z - tpos.z) <= 1.8:
				_trap_tick_cd = 1.1
				trap_damaged_player.emit(18, "Catacomb Spike Trap")


func _build_atmosphere() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.035, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.28, 0.44)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.06, 0.08, 0.16)
	env.fog_density = 0.018
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.ssao_enabled = true
	env.ssao_radius = 1.0
	env.ssao_intensity = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_hdr_threshold = 1.0
	we.environment = env
	add_child(we)

	var dir_light := DirectionalLight3D.new()
	dir_light.rotation_degrees = Vector3(-55.0, 25.0, 0.0)
	dir_light.light_color = Color(0.55, 0.66, 0.92)
	dir_light.light_energy = 0.78
	dir_light.shadow_enabled = true
	add_child(dir_light)

	# Atmospheric dust particles
	var dust := GPUParticles3D.new()
	dust.amount = 36
	dust.lifetime = 4.5
	dust.position = Vector3(0.0, 2.5, -42.0)
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(14.0, 2.5, 48.0)
	proc.direction = Vector3(0.0, 0.2, 0.0)
	proc.initial_velocity_min = 0.05
	proc.initial_velocity_max = 0.22
	proc.gravity = Vector3.ZERO
	dust.process_material = proc
	var q := QuadMesh.new()
	q.size = Vector2(0.08, 0.08)
	var qmat := StandardMaterial3D.new()
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.albedo_color = Color(0.75, 0.84, 1.0, 0.42)
	q.material = qmat
	dust.draw_pass_1 = q
	add_child(dust)


func _build_architecture() -> void:
	# Walkable dungeon floor collider spanning all connected chambers (z = +14 to z = -94)
	_add_box_collider(Vector3(0.0, -1.0, -40.0), Vector3(30.0, 2.0, 112.0))
	# Treasure room floor extension (x = 12..28, z = -62..-44)
	_add_box_collider(Vector3(20.0, -1.0, -53.0), Vector3(18.0, 2.0, 20.0))

	# Tiled floor visuals
	for z_idx in range(-22, 4):
		var z := float(z_idx) * 4.0
		var half_w := 12 if z <= -64.0 else (8 if (z >= -24.0 and z <= -10.0) or (z >= -64.0 and z <= -36.0) else 4)
		for x_idx in range(-half_w, half_w + 1, 4):
			var tile := FLOOR_ROCKS if (abs(x_idx + z_idx) % 5 == 0) else FLOOR_TILE
			_spawn_gltf(tile, Vector3(float(x_idx), 0.0, z))

	# Treasure Room floor tiles
	for x_t in [12.0, 16.0, 20.0, 24.0]:
		for z_t in [-56.0, -52.0, -48.0]:
			_spawn_gltf(FLOOR_TILE, Vector3(x_t, 0.0, z_t))

	# Perimeter walls with solid collision
	# Entrance South wall (z = 12)
	_add_wall_segment(Vector3(0.0, 0.0, 12.0), Vector3(16.0, 5.0, 1.4), true)
	# Boss North wall (z = -92)
	_add_wall_segment(Vector3(0.0, 0.0, -92.0), Vector3(28.0, 6.0, 1.6), true)
	# Main West wall (x = -14 for boss, x = -10 for rooms, x = -5 for corridors)
	_add_wall_segment(Vector3(-5.0, 0.0, -4.0), Vector3(1.4, 5.0, 16.0), false)
	_add_wall_segment(Vector3(5.0, 0.0, -4.0), Vector3(1.4, 5.0, 16.0), false)
	_add_wall_segment(Vector3(-10.0, 0.0, -17.0), Vector3(1.4, 5.0, 14.0), false)
	_add_wall_segment(Vector3(10.0, 0.0, -17.0), Vector3(1.4, 5.0, 14.0), false)
	_add_wall_segment(Vector3(-5.0, 0.0, -30.0), Vector3(1.4, 5.0, 12.0), false)
	_add_wall_segment(Vector3(5.0, 0.0, -30.0), Vector3(1.4, 5.0, 12.0), false)
	_add_wall_segment(Vector3(-10.0, 0.0, -50.0), Vector3(1.4, 5.0, 28.0), false)
	_add_wall_segment(Vector3(10.0, 0.0, -41.0), Vector3(1.4, 5.0, 10.0), false)
	_add_wall_segment(Vector3(10.0, 0.0, -61.0), Vector3(1.4, 5.0, 8.0), false)
	_add_wall_segment(Vector3(26.0, 0.0, -52.0), Vector3(1.4, 5.0, 16.0), false)
	_add_wall_segment(Vector3(18.0, 0.0, -45.0), Vector3(16.0, 5.0, 1.4), true)
	_add_wall_segment(Vector3(18.0, 0.0, -59.0), Vector3(16.0, 5.0, 1.4), true)
	_add_wall_segment(Vector3(-14.0, 0.0, -78.0), Vector3(1.6, 6.0, 28.0), false)
	_add_wall_segment(Vector3(14.0, 0.0, -78.0), Vector3(1.6, 6.0, 28.0), false)

	# Decorative pillars & warm torches (few OmniLights for M-series Mac performance)
	for z_p in [6.0, -4.0, -16.0, -28.0, -42.0, -56.0, -70.0, -84.0]:
		_spawn_gltf(PILLAR, Vector3(-4.0 if z_p > -64.0 else -9.0, 0.0, z_p))
		_spawn_gltf(PILLAR, Vector3(4.0 if z_p > -64.0 else 9.0, 0.0, z_p))
		_spawn_gltf(TORCH_MOUNT, Vector3(-3.5 if z_p > -64.0 else -8.4, 2.2, z_p))
		_spawn_gltf(TORCH_MOUNT, Vector3(3.5 if z_p > -64.0 else 8.4, 2.2, z_p))

	for lx in [-6.0, 6.0]:
		var bl := OmniLight3D.new()
		bl.position = Vector3(lx, 4.2, -78.0)
		bl.light_color = Color(1.0, 0.52, 0.24)
		bl.light_energy = 2.6
		bl.omni_range = 18.0
		add_child(bl)

	# Lockable Stage Gates
	_create_gate(1, Vector3(0.0, 0.0, -24.0), false)
	_create_gate(2, Vector3(0.0, 0.0, -50.0), false)
	_create_gate(3, Vector3(0.0, 0.0, -64.0), false)
	_create_gate(99, Vector3(10.0, 0.0, -52.0), true)


func _create_gate(stage_key: int, pos: Vector3, sideways: bool) -> void:
	var gate := Node3D.new()
	gate.position = pos
	if sideways:
		gate.rotation.y = PI * 0.5
	add_child(gate)
	_spawn_gltf(WALL_GATED, Vector3.ZERO, Vector3.ZERO, Vector3(2.2, 1.4, 1.0), gate)

	var body := StaticBody3D.new()
	body.name = "GateBody"
	var col := CollisionShape3D.new()
	col.name = "GateCol"
	var b := BoxShape3D.new()
	b.size = Vector3(8.5, 5.0, 1.4)
	col.shape = b
	col.position = Vector3(0.0, 2.5, 0.0)
	body.add_child(col)
	gate.add_child(body)
	_gates[stage_key] = gate


func _build_traps_and_interactables() -> void:
	# 1. Entrance Checkpoint
	var cp := Interactable.new()
	cp.interaction_prompt = "Activate Catacomb Checkpoint"
	cp.position = Vector3(-2.8, 0.5, 8.5)
	var ccol := CollisionShape3D.new()
	var csph := SphereShape3D.new()
	csph.radius = 1.6
	ccol.shape = csph
	cp.add_child(ccol)
	_spawn_gltf(CANDLE_TRIPLE, Vector3(0.0, 0.0, 0.0), Vector3.ZERO, Vector3.ONE * 1.4, cp)
	add_child(cp)

	# 2. Spike Floor Traps in Trap Corridor (z = -28, z = -33)
	for tz in [-28.0, -33.0]:
		var tpos := Vector3(0.0, 0.02, tz)
		_spawn_gltf(SPIKE_FLOOR, tpos)
		var warn := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2(3.6, 3.6)
		warn.mesh = plane
		warn.position = tpos + Vector3(0.0, 0.06, 0.0)
		var sm := StandardMaterial3D.new()
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.albedo_color = Color(0.35, 0.12, 0.12, 0.25)
		warn.material_override = sm
		add_child(warn)
		_traps.append({"pos": tpos, "warn_mesh": warn})

	# 3. Ancient Treasure Chest (Treasure Room)
	var chest := Interactable.new()
	chest.interaction_prompt = "Open Ancient Treasure Chest"
	chest.position = Vector3(20.0, 0.0, -52.0)
	var ch_col := CollisionShape3D.new()
	var ch_sph := SphereShape3D.new()
	ch_sph.radius = 1.8
	ch_col.shape = ch_sph
	ch_col.position = Vector3(0.0, 0.8, 0.0)
	chest.add_child(ch_col)
	_spawn_gltf(CHEST_GOLD, Vector3.ZERO, Vector3(0.0, -PI * 0.5, 0.0), Vector3.ONE * 1.25, chest)
	add_child(chest)

	# 4. Exit Portals (Entrance + Boss Sanctum)
	for ez in [10.5, -89.0]:
		var exit_p := Interactable.new()
		exit_p.interaction_prompt = "Exit The Forgotten Catacombs"
		exit_p.position = Vector3(0.0, 0.8, ez)
		var ecol := CollisionShape3D.new()
		var esph := SphereShape3D.new()
		esph.radius = 1.8
		ecol.shape = esph
		exit_p.add_child(ecol)
		var portal_ring := MeshInstance3D.new()
		var tor := TorusMesh.new()
		tor.inner_radius = 0.85
		tor.outer_radius = 1.1
		portal_ring.mesh = tor
		portal_ring.rotation.x = PI * 0.5
		var pmat := StandardMaterial3D.new()
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.albedo_color = Color(0.35, 0.88, 1.0)
		portal_ring.material_override = pmat
		exit_p.add_child(portal_ring)
		add_child(exit_p)


func _spawn_encounters() -> void:
	var spawns := [
		# Stage 1: Crypt Hall (Slimes + Bat)
		{"type": "slime", "name": "Crypt Slime", "stage": 1, "hp": 85, "atk": 7, "pos": Vector3(-3.0, 0.0, -16.0)},
		{"type": "slime", "name": "Crypt Slime", "stage": 1, "hp": 85, "atk": 7, "pos": Vector3(3.0, 0.0, -18.0)},
		{"type": "bat", "name": "Catacomb Bat", "stage": 1, "hp": 75, "atk": 10, "speed": 3.4, "pos": Vector3(0.0, 0.0, -20.0)},
		# Stage 2: Bone Gallery (Skeletons + Bat)
		{"type": "skeleton", "name": "Risen Skeleton", "stage": 2, "hp": 135, "atk": 13, "speed": 3.0, "pos": Vector3(-3.5, 0.0, -42.0)},
		{"type": "skeleton", "name": "Risen Skeleton", "stage": 2, "hp": 135, "atk": 13, "speed": 3.0, "pos": Vector3(3.5, 0.0, -44.0)},
		{"type": "bat", "name": "Shadow Bat", "stage": 2, "hp": 85, "atk": 11, "speed": 3.6, "pos": Vector3(0.0, 0.0, -46.0)},
		# Stage 3: Elite Ossuary
		{"type": "skeleton", "name": "Elite Skeleton Warden", "stage": 3, "elite": true, "hp": 260, "atk": 20, "speed": 3.2, "pos": Vector3(0.0, 0.0, -57.0)},
		{"type": "skeleton", "name": "Crypt Guard", "stage": 3, "hp": 130, "atk": 12, "speed": 2.9, "pos": Vector3(-4.0, 0.0, -58.0)},
		# Stage 4: Final Boss Sanctum (Dragon — The Catacomb Warden)
		{"type": "dragon", "name": "The Catacomb Warden (Ignis)", "stage": 4, "boss": true, "hp": 600, "atk": 24, "speed": 3.1, "pos": Vector3(0.0, 0.0, -80.0)},
	]
	for cfg in spawns:
		var m := DungeonMonster.new()
		m.configure(cfg)
		add_child(m)
		m.died.connect(func(dead_m: DungeonMonster) -> void: monster_defeated.emit(dead_m))
		m.dealt_damage.connect(func(amt: int, src: String) -> void: trap_damaged_player.emit(amt, src))
		if m.is_boss:
			_boss = m
			m.hp_changed.connect(func(c: int, mx: int) -> void: boss_hp_changed.emit(m.target_name, c, mx))
			m.boss_phase_changed.connect(func(ph: int, pt: String) -> void: boss_phase_changed.emit(ph, pt))
			m.boss_telegraph_started.connect(func(wt: String, dur: float) -> void: boss_telegraph_warning.emit(wt, dur))
		_monsters.append(m)


func _add_wall_segment(pos: Vector3, box_size: Vector3, east_west: bool) -> void:
	_add_box_collider(pos + Vector3(0.0, box_size.y * 0.5, 0.0), box_size)
	var step := 4.0
	var length := box_size.x if east_west else box_size.z
	var count := maxi(int(round(length / step)), 1)
	var start := -length * 0.5 + step * 0.5
	for i in count:
		var offset := Vector3(start + float(i) * step, 0.0, 0.0) if east_west else Vector3(0.0, 0.0, start + float(i) * step)
		var rot := Vector3.ZERO if east_west else Vector3(0.0, PI * 0.5, 0.0)
		_spawn_gltf(WALL_ARCHED if i % 2 == 0 else WALL_SOLID, pos + offset, rot)


func _spawn_gltf(path: String, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE, parent: Node3D = self) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var sc := _scene_cache.get(path, null) as PackedScene
	if sc == null:
		sc = load(path) as PackedScene
		if sc != null:
			_scene_cache[path] = sc
	if sc == null:
		return null
	var inst := sc.instantiate() as Node3D
	if inst == null:
		return null
	inst.position = pos
	inst.rotation = rot
	inst.scale = scl
	parent.add_child(inst)
	return inst


func _build_catacomb_npcs() -> void:
	NpcVisualBuilder.build_npc("Archaeologist Veyra", Vector3(-2.6, 0.0, 1.5), deg_to_rad(30.0), self)
	NpcVisualBuilder.build_npc("Expedition Leader Garrick", Vector3(2.6, 0.0, 1.5), deg_to_rad(-30.0), self)


func _build_dungeon_ruins_details() -> void:
	const DR := "res://assets/environment/dungeon_ruins/glTF/"
	var ruins_root := Node3D.new()
	ruins_root.name = "DungeonRuinsDetails"
	add_child(ruins_root)

	var props: Array[Dictionary] = [
		# Entrance & Entry Chamber
		{"p": DR + "mdvl_dungeon_arch_01.glb", "pos": Vector3(0.0, 0.0, -4.0), "rot": Vector3.ZERO, "scl": Vector3.ONE * 1.2},
		{"p": DR + "mdvl_dungeon_pillar_01.glb", "pos": Vector3(-4.2, 0.0, -4.0), "rot": Vector3.ZERO, "scl": Vector3.ONE},
		{"p": DR + "mdvl_dungeon_pillar_01.glb", "pos": Vector3(4.2, 0.0, -4.0), "rot": Vector3.ZERO, "scl": Vector3.ONE},
		{"p": DR + "mdvl_dungeon_wall_torch_01.glb", "pos": Vector3(-4.0, 2.2, -8.0), "rot": Vector3(0, deg_to_rad(90), 0), "scl": Vector3.ONE},
		{"p": DR + "mdvl_dungeon_wall_torch_01.glb", "pos": Vector3(4.0, 2.2, -8.0), "rot": Vector3(0, deg_to_rad(-90), 0), "scl": Vector3.ONE},
		# Corridors & Combat Rooms (cell doors, bars, skulls, webs, rubble)
		{"p": DR + "mdvl_dungeon_door_cell_01.glb", "pos": Vector3(-5.5, 0.0, -14.0), "rot": Vector3(0, deg_to_rad(90), 0), "scl": Vector3.ONE},
		{"p": DR + "mdvl_dungeon_bars_01.glb", "pos": Vector3(5.5, 0.0, -14.0), "rot": Vector3(0, deg_to_rad(-90), 0), "scl": Vector3.ONE},
		{"p": DR + "mdvl_dungeon_web_01.glb", "pos": Vector3(-4.5, 2.6, -18.0), "rot": Vector3.ZERO, "scl": Vector3.ONE * 1.3},
		{"p": DR + "mdvl_dungeon_skull_01.glb", "pos": Vector3(3.4, 0.0, -20.0), "rot": Vector3(0, 0.7, 0), "scl": Vector3.ONE * 1.1},
		{"p": DR + "mdvl_dungeon_rubble_01.glb", "pos": Vector3(-3.8, 0.0, -24.0), "rot": Vector3(0, 1.2, 0), "scl": Vector3.ONE},
		# Boss & Reward Vault Chamber
		{"p": DR + "mdvl_dungeon_vault_01.glb", "pos": Vector3(0.0, 0.0, -34.0), "rot": Vector3.ZERO, "scl": Vector3.ONE * 1.35},
		{"p": DR + "mdvl_dungeon_vault_end_01.glb", "pos": Vector3(0.0, 0.0, -44.0), "rot": Vector3.ZERO, "scl": Vector3.ONE * 1.35},
		{"p": DR + "mdvl_dungeon_chest_01.glb", "pos": Vector3(0.0, 0.0, -41.5), "rot": Vector3.ZERO, "scl": Vector3.ONE * 1.15},
		{"p": DR + "mdvl_dungeon_flame_01.glb", "pos": Vector3(-3.8, 1.8, -38.0), "rot": Vector3.ZERO, "scl": Vector3.ONE},
		{"p": DR + "mdvl_dungeon_flame_01.glb", "pos": Vector3(3.8, 1.8, -38.0), "rot": Vector3.ZERO, "scl": Vector3.ONE},
	]
	for item in props:
		_spawn_gltf(str(item["p"]), item["pos"], item["rot"], item["scl"], ruins_root)


func _add_box_collider(center: Vector3, box_size: Vector3) -> void:
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = box_size
	col.shape = b
	col.position = center
	body.add_child(col)
	add_child(body)
