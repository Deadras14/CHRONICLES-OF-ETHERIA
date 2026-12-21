class_name WorldMonsterSpawner
extends Node3D
## Manages open-world monster ecology (Normal, Aggressive, Rare Roaming, Elite)
## and the shared First Frontier World Boss: The Void Titan (Lv. 18).

signal world_boss_spawned(boss: DungeonMonster, run_id: String)
signal monster_defeated(monster: DungeonMonster, slot_id: String)
signal world_boss_hp_changed(boss_name: String, cur_hp: int, max_hp: int, phase: int)
signal world_boss_telegraph(warning_text: String, duration: float)
signal world_boss_defeated(run_id: String, eligible_char_ids: Array[int])
signal monster_damage_player(amount: int, source_name: String)
signal monster_respawned(slot_id: String, monster: DungeonMonster)

const ZONE_SPAWN_SLOTS: Array[Dictionary] = [
	# Area A — Beginner Meadow (Lv. 1-3, Normal: 30s)
	{"slot": "meadow_slime_1", "group": "grp_meadow", "monster_id": "tiny_slime", "pos": Vector3(-20.0, 0.0, 22.0)},
	{"slot": "meadow_slime_2", "group": "grp_meadow", "monster_id": "tiny_slime", "pos": Vector3(-25.0, 0.0, 26.0)},
	{"slot": "meadow_frog_1", "group": "grp_meadow", "monster_id": "meadow_frog", "pos": Vector3(-23.0, 0.0, 19.0)},
	{"slot": "meadow_rat_1", "group": "grp_meadow", "monster_id": "field_rat", "pos": Vector3(-18.0, 0.0, 29.0)},
	# Area B — Whispering Fields (Lv. 3-5, Normal: 30s / Strong-Rare: 60s)
	{"slot": "fields_snake_1", "group": "grp_fields", "monster_id": "field_serpent", "pos": Vector3(23.0, 0.0, 14.0)},
	{"slot": "fields_spider_1", "group": "grp_fields", "monster_id": "briar_spider", "pos": Vector3(28.0, 0.0, 8.0)},
	{"slot": "fields_wasp_rare", "group": "grp_fields", "monster_id": "gilded_wasp", "pos": Vector3(33.0, 0.0, 12.0)},
	# Area C — Forest Outskirts (Lv. 5-7, Normal: 30s)
	{"slot": "outskirts_bat_1", "group": "grp_outskirts", "monster_id": "dusk_bat", "pos": Vector3(-24.0, 0.0, -11.0)},
	{"slot": "outskirts_adder_1", "group": "grp_outskirts", "monster_id": "venom_adder", "pos": Vector3(-29.0, 0.0, -16.0)},
	{"slot": "outskirts_spider_1", "group": "grp_outskirts", "monster_id": "forest_spider", "pos": Vector3(-21.0, 0.0, -21.0)},
	# Area D — Ancient Forest (Lv. 7-10, Normal: 30s / Elite: 180s)
	{"slot": "ancient_wasp_1", "group": "grp_ancient", "monster_id": "ancient_wasp", "pos": Vector3(-14.0, 0.0, -36.0)},
	{"slot": "ancient_warden_elite", "group": "grp_ancient", "monster_id": "moss_warden", "pos": Vector3(-22.0, 0.0, -40.0)},
	{"slot": "ancient_wyrm_elite", "group": "grp_ancient", "monster_id": "ancient_wyrmling", "pos": Vector3(12.0, 0.0, -38.0)},
]

const VOID_TITAN_POS := Vector3(28.0, 0.0, -34.0)

var _slot_monsters: Dictionary = {} # slot_id -> DungeonMonster
var _respawn_timers: Dictionary = {} # slot_id -> float
var _player_ref: Node3D

var _world_boss: DungeonMonster
var _boss_run_id: String = ""
var _boss_seq: int = 1
var _boss_respawn: float = 0.0
var _boss_contributions: Dictionary = {} # char_id -> int damage
var _boss_claimed: Dictionary = {} # "run_id:char_id" -> true


func _ready() -> void:
	for sdef in ZONE_SPAWN_SLOTS:
		_spawn_slot(sdef)
	spawn_world_boss()


func set_player_target(p: Node3D) -> void:
	_player_ref = p
	for m in _slot_monsters.values():
		if is_instance_valid(m):
			(m as DungeonMonster).set_player_target(p)
	if _world_boss != null and is_instance_valid(_world_boss):
		_world_boss.set_player_target(p)


func _process(delta: float) -> void:
	for slot_id in _respawn_timers.keys().duplicate():
		var rem := float(_respawn_timers[slot_id]) - delta
		if rem <= 0.0:
			_respawn_timers.erase(slot_id)
			for sdef in ZONE_SPAWN_SLOTS:
				if str(sdef["slot"]) == slot_id:
					_spawn_slot(sdef, true)
					break
		else:
			_respawn_timers[slot_id] = rem

	if _boss_respawn > 0.0:
		_boss_respawn -= delta
		if _boss_respawn <= 0.0:
			spawn_world_boss()


func _spawn_slot(sdef: Dictionary, is_respawn: bool = false) -> void:
	var slot_id := str(sdef["slot"])
	if _slot_monsters.has(slot_id) and is_instance_valid(_slot_monsters[slot_id]):
		return
	var pos: Vector3 = sdef["pos"]
	if MonsterSpawnRegistry.is_in_safe_zone("first_frontier", pos):
		pos = pos.normalized() * 19.5
	if _player_ref != null and is_instance_valid(_player_ref) and _player_ref.global_position.distance_to(pos) < 1.8:
		pos += Vector3(2.2, 0.0, 2.2)
	var cfg := MonsterCatalog.get_scaled_config(str(sdef["monster_id"]), pos, slot_id, float(sdef.get("respawn", -1.0)))
	cfg["patrol_radius"] = float(sdef.get("patrol_range", 4.5))
	var m := DungeonMonster.new()
	m.configure(cfg)
	add_child(m)
	if _player_ref != null:
		m.set_player_target(_player_ref)
	m.dealt_damage.connect(func(amt: int, src: String) -> void: monster_damage_player.emit(amt, src))
	m.died.connect(func(_dead_m: DungeonMonster) -> void:
		monster_defeated.emit(m, slot_id)
		_slot_monsters.erase(slot_id)
		if not _respawn_timers.has(slot_id):
			_respawn_timers[slot_id] = float(cfg.get("respawn", 30.0))
	)
	_slot_monsters[slot_id] = m
	if is_respawn:
		m.play_respawn_sfx()
		monster_respawned.emit(slot_id, m)


func get_slot_monsters() -> Dictionary:
	return _slot_monsters


func get_respawn_remaining(slot_id: String) -> float:
	return float(_respawn_timers.get(slot_id, 0.0))


func advance_respawn_timers(delta: float) -> void:
	_process(delta)


func spawn_world_boss() -> DungeonMonster:
	if _world_boss != null and is_instance_valid(_world_boss) and _world_boss.is_alive():
		return _world_boss
	_boss_run_id = "wb_run_%d" % _boss_seq
	_boss_seq += 1
	_boss_contributions.clear()

	var boss := DungeonMonster.new()
	var bcfg := MonsterCatalog.get_scaled_config("void_titan", VOID_TITAN_POS, "world_boss", 900.0)
	boss.configure(bcfg)
	boss.scale = Vector3.ONE * 1.55
	add_child(boss)
	if _player_ref != null:
		boss.set_player_target(_player_ref)

	boss.dealt_damage.connect(func(amt: int, src: String) -> void: monster_damage_player.emit(amt, src))
	boss.hp_changed.connect(func(c: int, mx: int) -> void:
		world_boss_hp_changed.emit(boss.target_name, c, mx, boss.get_boss_phase())
	)
	boss.boss_phase_changed.connect(func(ph: int, _pt: String) -> void:
		world_boss_hp_changed.emit(boss.target_name, boss.current_hp, boss.max_hp, ph)
	)
	boss.boss_telegraph_started.connect(func(wt: String, dur: float) -> void:
		world_boss_telegraph.emit(wt, dur)
	)
	boss.died.connect(func(_dead_m: DungeonMonster) -> void:
		monster_defeated.emit(boss, "world_boss")
		var elig: Array[int] = []
		for cid in _boss_contributions.keys():
			if int(_boss_contributions[cid]) > 0:
				elig.append(int(cid))
		world_boss_defeated.emit(_boss_run_id, elig)
		_world_boss = null
		_boss_respawn = float(bcfg.get("respawn", 900.0))
	)
	_world_boss = boss
	world_boss_spawned.emit(boss, _boss_run_id)
	return boss


func record_boss_contribution(char_id: int, damage: int) -> void:
	if char_id <= 0 or damage <= 0 or _world_boss == null or not _world_boss.is_alive():
		return
	_boss_contributions[char_id] = int(_boss_contributions.get(char_id, 0)) + damage


func is_boss_participant_eligible(char_id: int) -> bool:
	return int(_boss_contributions.get(char_id, 0)) > 0


func claim_world_boss_reward(char_id: int, inv: InventoryManager = null, quest_mgr: QuestManager = null) -> Dictionary:
	if _boss_run_id.is_empty():
		return {"ok": false, "message": "No active world boss run."}
	if not is_boss_participant_eligible(char_id):
		return {"ok": false, "message": "Did not participate in World Boss encounter."}
	var dedup := "%s:%d" % [_boss_run_id, char_id]
	if _boss_claimed.has(dedup):
		return {"ok": false, "message": "World Boss reward already claimed."}
	_boss_claimed[dedup] = true

	var rewards: Array[String] = ["+1200 XP", "+450 Gold"]
	if quest_mgr != null:
		quest_mgr.grant_rewards(1200, 450)
	if inv != null:
		if inv.can_add_item("mat_legendary_core", 1):
			inv.add_item("mat_legendary_core", 1)
			rewards.append("Void-Touched Ethereal Core")
		if inv.can_add_item("mat_protect_stone", 1):
			inv.add_item("mat_protect_stone", 1)
			rewards.append("Enhancement Protection Stone")
	return {"ok": true, "rewards": rewards, "run_id": _boss_run_id}


func get_world_boss() -> DungeonMonster:
	return _world_boss


func get_world_boss_run_id() -> String:
	return _boss_run_id


func get_active_monster_count() -> int:
	return _slot_monsters.size() + (1 if _world_boss != null and is_instance_valid(_world_boss) and _world_boss.is_alive() else 0)
