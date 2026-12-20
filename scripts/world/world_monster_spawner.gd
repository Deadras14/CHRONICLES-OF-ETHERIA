class_name WorldMonsterSpawner
extends Node3D
## Manages open-world monster ecology (Normal, Aggressive, Rare Roaming, Elite)
## and the shared First Frontier World Boss: The Void Titan (Lv. 18).

signal world_boss_spawned(boss: DungeonMonster, run_id: String)
signal world_boss_hp_changed(boss_name: String, cur_hp: int, max_hp: int, phase: int)
signal world_boss_telegraph(warning_text: String, duration: float)
signal world_boss_defeated(run_id: String, eligible_char_ids: Array[int])
signal monster_damage_player(amount: int, source_name: String)

const SPAWN_DEFS: Array[Dictionary] = [
	{"slot": "nw_slime", "type": "slime", "name": "Frontier Slime", "hp": 80, "atk": 7, "respawn": 18.0, "pos": Vector3(-24.0, 0.0, -10.0)},
	{"slot": "ne_rat", "type": "rat", "name": "Plague Rat", "hp": 75, "atk": 8, "speed": 3.0, "respawn": 18.0, "pos": Vector3(22.0, 0.0, -12.0)},
	{"slot": "sw_spider", "type": "spider", "name": "Briar Spider", "hp": 110, "atk": 11, "speed": 3.1, "respawn": 20.0, "pos": Vector3(-28.0, 0.0, 14.0)},
	{"slot": "bridge_bat", "type": "bat", "name": "Dusk Bat", "hp": 95, "atk": 12, "speed": 3.4, "respawn": 20.0, "pos": Vector3(12.0, 0.0, -24.0)},
	{"slot": "ridge_snake", "type": "snake_angry", "name": "Venomous Adder", "hp": 115, "atk": 14, "speed": 3.2, "respawn": 22.0, "pos": Vector3(-16.0, 0.0, -40.0)},
	{"slot": "rare_wasp", "type": "wasp", "name": "[Rare] Gilded Frontier Wasp", "hp": 180, "atk": 16, "speed": 3.6, "respawn": 30.0, "pos": Vector3(34.0, 0.0, 8.0)},
	{"slot": "elite_knight", "type": "skeleton", "name": "[Elite] Void-Touched Warden", "elite": true, "hp": 340, "atk": 22, "speed": 3.1, "respawn": 45.0, "pos": Vector3(-32.0, 0.0, -24.0)},
]

const VOID_TITAN_POS := Vector3(28.0, 0.0, -32.0)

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
	for cfg in SPAWN_DEFS:
		_spawn_slot(cfg)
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
			for cfg in SPAWN_DEFS:
				if str(cfg["slot"]) == slot_id:
					_spawn_slot(cfg)
					break
		else:
			_respawn_timers[slot_id] = rem

	if _boss_respawn > 0.0:
		_boss_respawn -= delta
		if _boss_respawn <= 0.0:
			spawn_world_boss()


func _spawn_slot(cfg: Dictionary) -> void:
	var slot_id := str(cfg["slot"])
	var m := DungeonMonster.new()
	m.configure(cfg)
	add_child(m)
	if _player_ref != null:
		m.set_player_target(_player_ref)
	m.dealt_damage.connect(func(amt: int, src: String) -> void: monster_damage_player.emit(amt, src))
	m.died.connect(func(_dead_m: DungeonMonster) -> void:
		_slot_monsters.erase(slot_id)
		_respawn_timers[slot_id] = float(cfg.get("respawn", 20.0))
	)
	_slot_monsters[slot_id] = m


func spawn_world_boss() -> DungeonMonster:
	if _world_boss != null and is_instance_valid(_world_boss) and _world_boss.is_alive():
		return _world_boss
	_boss_run_id = "wb_run_%d" % _boss_seq
	_boss_seq += 1
	_boss_contributions.clear()

	var boss := DungeonMonster.new()
	boss.configure({
		"type": "dragon",
		"name": "The Void Titan (Lv. 18)",
		"boss": true,
		"hp": 1600,
		"atk": 30,
		"speed": 3.0,
		"aggro": 18.0,
		"range": 5.0,
		"pos": VOID_TITAN_POS,
	})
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
		var elig: Array[int] = []
		for cid in _boss_contributions.keys():
			if int(_boss_contributions[cid]) > 0:
				elig.append(int(cid))
		world_boss_defeated.emit(_boss_run_id, elig)
		_world_boss = null
		_boss_respawn = 90.0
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
