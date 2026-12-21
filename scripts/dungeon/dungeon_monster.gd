class_name DungeonMonster
extends CharacterBody3D

## Reusable Quaternius-backed Dungeon Monster & Boss AI for The Forgotten Catacombs.
## Implements is_alive() and take_damage() so SkillController works seamlessly.

signal hp_changed(current_hp: int, max_hp: int)
signal mp_changed(current_mp: int, max_mp: int)
signal skill_used(skill_name: String, monster: DungeonMonster)
signal buff_changed(buff_name: String)
signal died(monster: DungeonMonster)
signal dealt_damage(amount: int, source_name: String)
signal boss_phase_changed(new_phase: int, phase_title: String)
signal boss_telegraph_started(warning_text: String, duration: float)
signal status_effects_changed(active_effects: Array)
signal status_effect_applied_to_player(effect_id: String, duration: float, tick_damage: int, source_name: String)

const MONSTER_SCENES := {
	"slime": "res://extracted_assets/FBX/Slime.fbx",
	"skeleton": "res://extracted_assets/FBX/Skeleton.fbx",
	"bat": "res://extracted_assets/FBX/Bat.fbx",
	"dragon": "res://extracted_assets/FBX/Dragon.fbx",
	"rat": "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Rat.fbx",
	"frog": "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Frog.fbx",
	"snake": "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Snake.fbx",
	"snake_angry": "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Snake_angry.fbx",
	"spider": "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Spider.fbx",
	"wasp": "res://extracted_assets/Easy Animated Enemy Pack - Jan 2019/FBX/Wasp.fbx",
}

const ANIM_MAP := {
	"slime": {"idle": "Armature|Slime_Idle", "move": "Armature|Slime_Walk", "attack": "Armature|Slime_Attack", "death": "Armature|Slime_Death"},
	"skeleton": {"idle": "SkeletonArmature|Skeleton_Idle", "move": "SkeletonArmature|Skeleton_Running", "attack": "SkeletonArmature|Skeleton_Attack", "spawn": "SkeletonArmature|Skeleton_Spawn", "death": "SkeletonArmature|Skeleton_Death"},
	"bat": {"idle": "BatArmature|Bat_Flying", "move": "BatArmature|Bat_Flying", "attack": "BatArmature|Bat_Attack", "attack2": "BatArmature|Bat_Attack2", "hit": "BatArmature|Bat_Hit", "death": "BatArmature|Bat_Death"},
	"dragon": {"idle": "DragonArmature|Dragon_Flying", "move": "DragonArmature|Dragon_Flying", "attack": "DragonArmature|Dragon_Attack", "attack2": "DragonArmature|Dragon_Attack2", "hit": "DragonArmature|Dragon_Hit", "death": "DragonArmature|Dragon_Death"},
	"rat": {"idle": "Armature|Rat_Idle", "move": "Armature|Rat_Walk", "run": "Armature|Rat_Run", "jump": "Armature|Rat_Jump", "attack": "Armature|Rat_Attack", "death": "Armature|Rat_Death"},
	"frog": {"idle": "Armature|Frog_Idle", "move": "Armature|Frog_Jump", "jump": "Armature|Frog_Jump", "attack": "Armature|Frog_Attack", "death": "Armature|Frog_Death"},
	"snake": {"idle": "SnakeArmature|Snake_Idle", "move": "SnakeArmature|Snake_Walk", "jump": "SnakeArmature|Snake_Jump", "attack": "SnakeArmature|Snake_Attack"},
	"snake_angry": {"idle": "SnakeArmature|Snake_Idle", "move": "SnakeArmature|Snake_Walk", "jump": "SnakeArmature|Snake_Jump", "attack": "SnakeArmature|Snake_Attack"},
	"spider": {"idle": "HumanArmature|Spider_Idle", "move": "HumanArmature|Spider_Walk", "jump": "HumanArmature|Spider_Jump", "attack": "HumanArmature|Spider_Attack", "death": "HumanArmature|Spider_Death"},
	"wasp": {"idle": "Armature|Wasp_Flying", "move": "Armature|Wasp_Flying", "attack": "Armature|Wasp_Attack", "death": "Armature|Wasp_Death"},
}

@export var monster_id: String = "tiny_slime"
@export var monster_type: String = "slime"
@export var target_name: String = "Dungeon Slime"
@export var monster_level: int = 1
@export var classification: String = "normal"
@export var ai_personality: String = "aggressive"
@export var zone_id: String = "beginner_meadow"
@export var encounter_stage: int = 1
@export var is_elite: bool = false
@export var is_boss: bool = false
@export var max_hp: int = 90
@export var max_mp: int = 40
@export var attack_damage: int = 8
@export var phys_def: int = 2
@export var magic_atk: int = 6
@export var magic_def: int = 2
@export var xp_reward: int = 24
@export var gold_reward: int = 8
@export var move_speed: float = 2.6
@export var aggro_range: float = 11.0
@export var attack_range: float = 2.2
@export var attack_cooldown: float = 1.8
@export var combat_disengage_delay: float = 8.0
@export var hp_regen_pct_per_sec: float = 0.02
@export var mp_regen_pct_per_sec: float = 0.03
@export var nameplate_visible_distance: float = 28.0
@export var patrol_radius: float = 4.5
@export var investigate_range: float = 14.5

var current_hp: int = 90
static var _monster_scene_cache: Dictionary = {}
var current_mp: int = 40
var ai_state: String = "IDLE"
var _alive: bool = true
var _spawn_pos: Vector3 = Vector3.ZERO
var _model: Node3D
var _anim: AnimationPlayer
var _bar_pivot: Node3D
var _hp_bar_bg: MeshInstance3D
var _hp_bar_mesh: MeshInstance3D
var _mp_bar_bg: MeshInstance3D
var _mp_bar_mesh: MeshInstance3D
var _bar_inner_w: float = 1.01
var _name_label: Label3D
var _is_targeted: bool = false
var _last_nameplate_text: String = ""
var _last_hp_ratio: float = -1.0
var _last_mp_ratio: float = -1.0
var _time_since_combat: float = 999.0
var _status_effects: Dictionary = {} # effect_id -> {id, remaining, tick_interval, tick_accum, tick_damage, move_mult, def_mult, stacks, max_stacks}
var _player_ref: Node3D
var _atk_timer: float = 0.0
var _patrol_phase: float = 0.0
var _mp_regen_accum: float = 0.0
var _hp_regen_accum: float = 0.0
var _stun_timer: float = 0.0
var _detect_timer: float = 0.0
var _patrol_target: Vector3 = Vector3.ZERO
var _patrol_wait: float = 1.5
var _ai_throttle_accum: float = 0.0
var _skill_ids: Array = []
var _skill_cooldowns: Dictionary = {}
var _active_buff: String = ""
var _buff_timer: float = 0.0
var _custom_tint: Color = Color(0.92, 0.95, 1.0)
var _has_custom_tint: bool = false
var _audio_combat: AudioStreamPlayer3D
var _audio_ambient: AudioStreamPlayer3D
var _idle_sfx_cd: float = 4.0
var _move_sfx_cd: float = 0.0
var _detect_sfx_played: bool = false
var _boss_pattern_idx: int = 0
var _boss_phase: int = 1
var _telegraph_active: bool = false
var _base_speed: float = 2.6
var _base_cooldown: float = 1.8


func configure(cfg: Dictionary) -> void:
	monster_id = str(cfg.get("monster_id", cfg.get("type", "slime"))).to_lower()
	monster_type = str(cfg.get("type", "slime")).to_lower()
	target_name = str(cfg.get("name", monster_type.capitalize()))
	monster_level = maxi(int(cfg.get("level", 1)), 1)
	classification = str(cfg.get("classification", "boss" if bool(cfg.get("boss", false)) else ("elite" if bool(cfg.get("elite", false)) else "normal")))
	ai_personality = str(cfg.get("personality", "boss" if bool(cfg.get("boss", false)) else "aggressive"))
	zone_id = str(cfg.get("zone", "beginner_meadow"))
	encounter_stage = int(cfg.get("stage", 1))
	is_elite = bool(cfg.get("elite", classification == "elite"))
	is_boss = bool(cfg.get("boss", classification == "boss"))
	max_hp = int(cfg.get("hp", 90))
	current_hp = max_hp
	max_mp = maxi(int(cfg.get("mp", 40 + monster_level * 8)), 10)
	current_mp = max_mp
	attack_damage = int(cfg.get("atk", 8))
	phys_def = int(cfg.get("def", 2))
	magic_atk = int(cfg.get("matk", attack_damage))
	magic_def = int(cfg.get("mdef", 2))
	xp_reward = int(cfg.get("xp_reward", 24 + monster_level * 14))
	gold_reward = int(cfg.get("gold_reward", 8 + monster_level * 4))
	move_speed = float(cfg.get("speed", 2.6))
	_base_speed = move_speed
	_base_cooldown = attack_cooldown
	aggro_range = float(cfg.get("aggro", 14.0 if is_boss else 10.5))
	attack_range = float(cfg.get("range", 4.2 if is_boss else 2.2))
	patrol_radius = float(cfg.get("patrol_radius", 5.5 if is_elite else 4.2))
	investigate_range = aggro_range + 3.5
	if cfg.has("skills") and cfg["skills"] is Array:
		_skill_ids = (cfg["skills"] as Array).duplicate()
	if cfg.has("tint") and cfg["tint"] is Color:
		_custom_tint = cfg["tint"]
		_has_custom_tint = true
	position = cfg.get("pos", Vector3.ZERO)
	_spawn_pos = position


func _ready() -> void:
	add_to_group("practice_targets")
	add_to_group("dungeon_monsters")
	current_hp = max_hp
	current_mp = max_mp
	_patrol_phase = randf() * TAU
	_build_collision_and_visuals()


func set_player_target(p: Node3D) -> void:
	_player_ref = p


func is_alive() -> bool:
	return _alive and current_hp > 0


func apply_stun(duration: float) -> void:
	apply_status_effect("stun", duration)


func apply_status_effect(effect_id: String, duration: float, tick_damage: int = 0, tick_interval: float = 1.0) -> bool:
	if not _alive or duration <= 0.0:
		return false
	var eid := effect_id.to_lower().strip_edges()
	var eff_dur := duration
	# Bosses have 50% crowd-control duration resistance
	if is_boss and eid in ["stun", "freeze", "root"]:
		eff_dur *= 0.5
	var existing: Dictionary = _status_effects.get(eid, {})
	var stacks := mini(int(existing.get("stacks", 0)) + 1, 3 if eid in ["poison", "burn"] else 1)
	var move_mult := 0.55 if eid == "slow" else (0.0 if eid in ["stun", "freeze", "root"] else 1.0)
	var def_mult := 0.70 if eid == "armor_reduction" else 1.0
	_status_effects[eid] = {
		"id": eid,
		"remaining": maxf(float(existing.get("remaining", 0.0)), eff_dur),
		"tick_interval": maxf(tick_interval, 0.25),
		"tick_accum": float(existing.get("tick_accum", 0.0)),
		"tick_damage": maxi(int(existing.get("tick_damage", 0)), tick_damage),
		"move_mult": move_mult,
		"def_mult": def_mult,
		"stacks": stacks,
		"max_stacks": 3 if eid in ["poison", "burn"] else 1,
	}
	if eid in ["stun", "freeze"]:
		_stun_timer = maxf(_stun_timer, eff_dur)
		ai_state = "STUN"
		velocity.x = 0.0
		velocity.z = 0.0
	_refresh_nameplate()
	status_effects_changed.emit(get_active_status_effects())
	return true


func has_status_effect(effect_id: String) -> bool:
	return _status_effects.has(effect_id.to_lower().strip_edges())


func get_active_status_effects() -> Array:
	return _status_effects.keys()


func clear_status_effects() -> void:
	if _status_effects.is_empty():
		return
	_status_effects.clear()
	_stun_timer = 0.0
	_refresh_nameplate()
	status_effects_changed.emit([])


func set_targeted(targeted: bool) -> void:
	if _is_targeted == targeted:
		return
	_is_targeted = targeted
	_refresh_nameplate()
	_update_nameplate_visibility()


func _format_category_label() -> String:
	match classification.to_lower():
		"boss", "field_mvp":
			return "Field MVP"
		"mini_boss", "miniboss":
			return "Mini-boss"
		"elite":
			return "Elite"
		"strong", "rare":
			return "Strong"
		_:
			return "Normal"


func _refresh_nameplate() -> void:
	if _name_label == null:
		return
	var badge := ""
	if is_boss:
		badge = "[BOSS] "
	elif is_elite:
		badge = "[ELITE] "
	elif classification in ["rare", "strong", "mini_boss"]:
		badge = "[%s] " % _format_category_label().to_upper()
	var line1 := "%sLv.%d  %s" % [badge, monster_level, target_name]
	var lines: Array[String] = [line1]
	if _is_targeted or current_hp < max_hp or current_mp < max_mp:
		lines.append("HP %d/%d  •  MP %d/%d" % [current_hp, max_hp, current_mp, max_mp])
	if not _status_effects.is_empty():
		var tags: Array[String] = []
		for eid in _status_effects.keys():
			tags.append("[%s]" % str(eid).to_upper())
		lines.append(" ".join(tags))
	var txt := "\n".join(lines)
	if txt != _last_nameplate_text:
		_last_nameplate_text = txt
		_name_label.text = txt


func _update_nameplate_visibility() -> void:
	var vis := _alive and current_hp > 0
	if vis and not _is_targeted and _player_ref != null and is_instance_valid(_player_ref):
		var max_d := 45.0 if is_boss else nameplate_visible_distance
		vis = global_position.distance_squared_to(_player_ref.global_position) <= max_d * max_d
	if _name_label != null and _name_label.visible != vis:
		_name_label.visible = vis
	if _bar_pivot != null:
		if _bar_pivot.visible != vis:
			_bar_pivot.visible = vis
		if vis and is_inside_tree() and get_viewport() != null:
			var cam := get_viewport().get_camera_3d()
			if cam != null:
				_bar_pivot.global_basis = cam.global_basis


func _process_status_effects(delta: float) -> void:
	if _status_effects.is_empty():
		return
	var expired: Array[String] = []
	for eid in _status_effects.keys().duplicate():
		var eff: Dictionary = _status_effects[eid]
		eff["remaining"] = float(eff.get("remaining", 0.0)) - delta
		var tdmg := int(eff.get("tick_damage", 0))
		if tdmg > 0 and _alive:
			eff["tick_accum"] = float(eff.get("tick_accum", 0.0)) + delta
			var iv := float(eff.get("tick_interval", 1.0))
			if float(eff["tick_accum"]) >= iv:
				eff["tick_accum"] = float(eff["tick_accum"]) - iv
				var stacks := maxi(int(eff.get("stacks", 1)), 1)
				var col := Color(0.32, 0.92, 0.35) if eid == "poison" else Color(1.0, 0.52, 0.16)
				take_damage(tdmg * stacks, col)
		if float(eff["remaining"]) <= 0.0:
			expired.append(str(eid))
		else:
			_status_effects[eid] = eff
	if not expired.is_empty():
		for eid in expired:
			_status_effects.erase(eid)
		_refresh_nameplate()
		status_effects_changed.emit(get_active_status_effects())


func _effective_move_speed() -> float:
	var mult := 1.0
	for eff in _status_effects.values():
		mult = minf(mult, float(eff.get("move_mult", 1.0)))
	return move_speed * mult


func _effective_def_multiplier() -> float:
	var mult := 1.0
	for eff in _status_effects.values():
		mult = minf(mult, float(eff.get("def_mult", 1.0)))
	return mult


func mark_respawned() -> void:
	ai_state = "RESPAWN"
	current_hp = max_hp
	current_mp = max_mp
	_time_since_combat = 999.0
	clear_status_effects()
	_update_3d_bars()
	_refresh_nameplate()
	play_respawn_sfx()


func _build_collision_and_visuals() -> void:
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 1.4 if is_boss else (0.72 if is_elite else 0.55)
	cap.height = 3.2 if is_boss else 1.6
	col.shape = cap
	col.position = Vector3(0.0, cap.height * 0.5, 0.0)
	add_child(col)

	var path := str(MONSTER_SCENES.get(monster_type, MONSTER_SCENES["slime"]))
	var sc: PackedScene = _monster_scene_cache.get(path, null) as PackedScene
	if sc == null and ResourceLoader.exists(path):
		sc = load(path) as PackedScene
		if sc != null:
			_monster_scene_cache[path] = sc
	if sc != null:
		_model = sc.instantiate() as Node3D
		if _model != null:
			var scl := 2.35 if is_boss else (1.28 if is_elite else 1.0)
			_model.scale = Vector3.ONE * scl
			if monster_type == "bat":
				_model.position.y = 1.45
			elif monster_type == "wasp":
				_model.position.y = 1.15
			elif monster_type == "dragon":
				_model.position.y = 0.65
			add_child(_model)
			_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
			var enhance_tint := _custom_tint if _has_custom_tint else (Color(1.0, 0.25, 0.15) if is_boss else (Color(1.0, 0.72, 0.22) if is_elite else Color.WHITE))
			MonsterVisualOverhaul.enhance_monster_model(_model, monster_type, classification, enhance_tint)
			if ANIM_MAP.get(monster_type, {}).has("spawn"):
				_play_anim("spawn", false)
				get_tree().create_timer(0.85).timeout.connect(func() -> void:
					if _alive and is_instance_valid(self) and ai_state == "IDLE":
						_play_anim("idle", true)
				)
			else:
				_play_anim("idle", true)

	var bar_y := 4.4 if is_boss else (2.75 if monster_type == "bat" else 2.25)
	_name_label = Label3D.new()
	_name_label.position = Vector3(0.0, bar_y + 0.36, 0.0)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 34 if is_boss else 26
	_name_label.pixel_size = 0.0065
	_name_label.outline_size = 8
	_name_label.outline_modulate = Color(0.03, 0.04, 0.08, 0.96)
	_name_label.render_priority = 3
	_name_label.modulate = Color(1.0, 0.35, 0.22) if is_boss else (Color(1.0, 0.82, 0.28) if is_elite else (Color(0.45, 0.88, 1.0) if classification in ["rare", "strong"] else Color(0.96, 0.97, 1.0)))
	add_child(_name_label)
	_refresh_nameplate()

	# Compact 3D Overhead HP & MP Bars inside a single camera-aligned pivot
	_bar_pivot = Node3D.new()
	_bar_pivot.position = Vector3(0.0, bar_y, 0.0)
	add_child(_bar_pivot)

	var bar_w := 1.85 if is_boss else 1.12
	_bar_inner_w = bar_w - 0.05

	var bg_mat := StandardMaterial3D.new()
	bg_mat.albedo_color = Color(0.06, 0.08, 0.13, 0.88)
	bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	bg_mat.render_priority = 1

	_hp_bar_bg = MeshInstance3D.new()
	var qbg := QuadMesh.new()
	qbg.size = Vector2(bar_w, 0.12)
	_hp_bar_bg.mesh = qbg
	_hp_bar_bg.material_override = bg_mat
	_hp_bar_bg.position = Vector3(0.0, 0.06, 0.0)
	_bar_pivot.add_child(_hp_bar_bg)

	_hp_bar_mesh = MeshInstance3D.new()
	var qhp := QuadMesh.new()
	qhp.size = Vector2(_bar_inner_w, 0.085)
	_hp_bar_mesh.mesh = qhp
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.92, 0.22, 0.24)
	hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	hmat.render_priority = 2
	_hp_bar_mesh.material_override = hmat
	_hp_bar_mesh.position = Vector3(0.0, 0.06, 0.012)
	_bar_pivot.add_child(_hp_bar_mesh)

	_mp_bar_bg = MeshInstance3D.new()
	var qmbg := QuadMesh.new()
	qmbg.size = Vector2(bar_w, 0.08)
	_mp_bar_bg.mesh = qmbg
	_mp_bar_bg.material_override = bg_mat
	_mp_bar_bg.position = Vector3(0.0, -0.045, 0.0)
	_bar_pivot.add_child(_mp_bar_bg)

	_mp_bar_mesh = MeshInstance3D.new()
	var qmp := QuadMesh.new()
	qmp.size = Vector2(_bar_inner_w, 0.055)
	_mp_bar_mesh.mesh = qmp
	var mmat := StandardMaterial3D.new()
	mmat.albedo_color = Color(0.22, 0.62, 0.98)
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mmat.render_priority = 2
	_mp_bar_mesh.material_override = mmat
	_mp_bar_mesh.position = Vector3(0.0, -0.045, 0.012)
	_bar_pivot.add_child(_mp_bar_mesh)
	_update_3d_bars()

	_audio_combat = AudioStreamPlayer3D.new()
	_audio_combat.name = "MonsterCombatAudio3D"
	_audio_combat.bus = "SFX"
	_audio_combat.unit_size = 4.5
	_audio_combat.max_distance = 22.0
	add_child(_audio_combat)

	_audio_ambient = AudioStreamPlayer3D.new()
	_audio_ambient.name = "MonsterAmbientAudio3D"
	_audio_ambient.bus = "Ambient"
	_audio_ambient.unit_size = 3.5
	_audio_ambient.max_distance = 16.0
	add_child(_audio_ambient)


func _apply_tint(col: Color, rim_energy: float = 0.45) -> void:
	if _model == null:
		return
	for m in _model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if rim_energy <= 0.0:
			for s in mi.mesh.get_surface_count():
				var am := mi.get_active_material(s)
				if am is StandardMaterial3D:
					var dup := am.duplicate() as StandardMaterial3D
					dup.roughness = 0.60
					dup.metallic = 0.08
					mi.set_surface_override_material(s, dup)
		else:
			var mat := StandardMaterial3D.new()
			mat.albedo_color = col.lerp(Color.WHITE, 0.45)
			mat.roughness = 0.48
			mat.metallic = 0.22
			mat.emission_enabled = true
			mat.emission = col
			mat.emission_energy_multiplier = rim_energy
			mi.material_override = mat


func _physics_process(delta: float) -> void:
	if not _alive:
		return
	# Phase 47: Distance-based AI throttling for distant idle monsters (preserves full 60Hz combat nearby)
	if not is_boss and ai_state in ["IDLE", "PATROL"] and _player_ref != null and is_instance_valid(_player_ref):
		var d2 := global_position.distance_squared_to(_player_ref.global_position)
		if d2 > 1600.0: # > 40m away
			_ai_throttle_accum += delta
			if _ai_throttle_accum < 0.25:
				return
			delta = _ai_throttle_accum
			_ai_throttle_accum = 0.0
		elif d2 > 576.0: # 24m..40m away
			_ai_throttle_accum += delta
			if _ai_throttle_accum < 0.066:
				return
			delta = _ai_throttle_accum
			_ai_throttle_accum = 0.0
		else:
			_ai_throttle_accum = 0.0
	_atk_timer = maxf(_atk_timer - delta, 0.0)
	_idle_sfx_cd = maxf(_idle_sfx_cd - delta, 0.0)
	_move_sfx_cd = maxf(_move_sfx_cd - delta, 0.0)
	_time_since_combat += delta
	_update_nameplate_visibility()
	_process_status_effects(delta)
	if not _alive:
		return
	for sid in _skill_cooldowns.keys():
		_skill_cooldowns[sid] = maxf(float(_skill_cooldowns[sid]) - delta, 0.0)
	if _buff_timer > 0.0:
		_buff_timer -= delta
		if _buff_timer <= 0.0:
			_active_buff = ""
			buff_changed.emit("")
	if _time_since_combat >= combat_disengage_delay and current_mp < max_mp:
		_mp_regen_accum += delta * maxf(float(max_mp) * mp_regen_pct_per_sec, 1.0)
		if _mp_regen_accum >= 1.0:
			var gain := int(_mp_regen_accum)
			_mp_regen_accum -= float(gain)
			current_mp = mini(current_mp + gain, max_mp)
			_update_3d_bars()
			mp_changed.emit(current_mp, max_mp)

	if _stun_timer > 0.0:
		_stun_timer = maxf(_stun_timer - delta, 0.0)
		ai_state = "STUN"
		velocity = Vector3.ZERO
		return

	if (monster_type == "bat" or monster_type == "wasp") and _model != null:
		_patrol_phase += delta * 2.5
		_model.position.y = (1.45 if monster_type == "bat" else 1.15) + sin(_patrol_phase) * 0.22
	elif (monster_type == "slime" or monster_type == "frog") and _model != null:
		_patrol_phase += delta * (5.2 if ai_state in ["PATROL", "WANDER", "CHASE"] else 2.4)
		_model.position.y = absf(sin(_patrol_phase)) * (0.24 if ai_state in ["PATROL", "WANDER", "CHASE"] else 0.08)

	if _player_ref == null or not is_instance_valid(_player_ref):
		ai_state = "IDLE"
		return

	var to_player := _player_ref.global_position - global_position
	to_player.y = 0.0
	var dist := to_player.length()
	var home_dist := Vector2(global_position.x - _spawn_pos.x, global_position.z - _spawn_pos.z).length()

	# Performance: throttle distant monsters (> 28m) to 4 Hz AI updates
	if dist > 28.0:
		_ai_throttle_accum += delta
		if _ai_throttle_accum < 0.25:
			return
		_ai_throttle_accum = 0.0

	var target_in_safe_zone := MonsterSpawnRegistry.is_in_safe_zone("first_frontier", _player_ref.global_position)
	if not target_in_safe_zone and dist <= aggro_range and home_dist <= aggro_range * 2.1 and not _telegraph_active:
		_time_since_combat = 0.0
		if not _detect_sfx_played:
			_detect_sfx_played = true
			_detect_timer = 0.30
			ai_state = "DETECT"
			_play_monster_sfx("detect", false)
			return
		if _detect_timer > 0.0:
			_detect_timer = maxf(_detect_timer - delta, 0.0)
			ai_state = "DETECT"
			return
		if dist > 0.1:
			var dir := to_player / dist
			rotation.y = lerp_angle(rotation.y, atan2(dir.x, dir.z), clampf(delta * 7.0, 0.0, 1.0))
			var chosen := _choose_tactical_skill(dist) if _atk_timer <= 0.0 else {}
			if not chosen.is_empty():
				ai_state = "DEFEND" if str(chosen.get("kind", "")) == "buff" else "CAST_SKILL"
				velocity.x = 0.0
				velocity.z = 0.0
				_execute_monster_skill(chosen, dir, dist)
			elif dist > attack_range * 0.88:
				ai_state = "CHASE"
				var eff_spd := _effective_move_speed()
				velocity.x = dir.x * eff_spd
				velocity.z = dir.z * eff_spd
				_play_anim("move", true)
				if _move_sfx_cd <= 0.0:
					_move_sfx_cd = 1.05
					_play_monster_sfx("move", true)
			else:
				ai_state = "COMBAT"
				velocity.x = 0.0
				velocity.z = 0.0
				if _atk_timer <= 0.0:
					_perform_attack()
		move_and_slide()
	else:
		_detect_sfx_played = false
		# Out-of-combat HP regeneration (only after combat_disengage_delay)
		if _time_since_combat >= combat_disengage_delay and current_hp < max_hp:
			_hp_regen_accum += delta * maxf(float(max_hp) * hp_regen_pct_per_sec, 1.0)
			if _hp_regen_accum >= 1.0:
				var hgain := int(_hp_regen_accum)
				_hp_regen_accum -= float(hgain)
				current_hp = mini(current_hp + hgain, max_hp)
				_update_3d_bars()
				hp_changed.emit(current_hp, max_hp)

		# Return toward designated spawn area if far away
		var to_home := _spawn_pos - global_position
		to_home.y = 0.0
		if not _telegraph_active and to_home.length() > 3.2:
			ai_state = "RETURN"
			var hdir := to_home.normalized()
			rotation.y = lerp_angle(rotation.y, atan2(hdir.x, hdir.z), clampf(delta * 5.0, 0.0, 1.0))
			velocity.x = hdir.x * (move_speed * 0.75)
			velocity.z = hdir.z * (move_speed * 0.75)
			_play_anim("move", true)
			move_and_slide()
		else:
			if ai_state == "RETURN":
				# Full encounter reset upon safely returning to spawn territory
				current_hp = max_hp
				current_mp = max_mp
				clear_status_effects()
				_update_3d_bars()
				hp_changed.emit(current_hp, max_hp)
				mp_changed.emit(current_mp, max_mp)
				ai_state = "IDLE"
			# Active living world behavior: INVESTIGATE nearby presence, WANDER, or PATROL around spawn territory
			if dist <= investigate_range and dist > aggro_range and home_dist <= patrol_radius + 2.5:
				ai_state = "INVESTIGATE"
				var look_dir := to_player.normalized()
				rotation.y = lerp_angle(rotation.y, atan2(look_dir.x, look_dir.z), clampf(delta * 3.5, 0.0, 1.0))
				velocity = Vector3.ZERO
				_play_anim("idle", true)
			else:
				_patrol_wait -= delta
				if _patrol_wait <= 0.0:
					_patrol_wait = randf_range(2.0, 4.2)
					var ang := randf() * TAU
					var rad := randf_range(1.4, maxf(patrol_radius, 2.0))
					_patrol_target = _spawn_pos + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
				var to_patrol := _patrol_target - global_position
				to_patrol.y = 0.0
				if _patrol_target != Vector3.ZERO and to_patrol.length() > 0.35:
					ai_state = "WANDER" if monster_type in ["slime", "frog", "rat"] else "PATROL"
					var pdir := to_patrol.normalized()
					rotation.y = lerp_angle(rotation.y, atan2(pdir.x, pdir.z), clampf(delta * 4.0, 0.0, 1.0))
					var eff_p := _effective_move_speed() * (0.48 if ai_state == "WANDER" else 0.55)
					velocity.x = pdir.x * eff_p
					velocity.z = pdir.z * eff_p
					_play_anim("move", true)
					move_and_slide()
				else:
					ai_state = "IDLE"
					velocity = Vector3.ZERO
					if not _telegraph_active:
						_play_anim("idle", true)
						if _idle_sfx_cd <= 0.0:
							_idle_sfx_cd = randf_range(6.5, 11.0)
							_play_monster_sfx("idle", true)


func _has_line_of_sight(target_node: Node3D) -> bool:
	if target_node == null or not is_inside_tree():
		return false
	var space := get_world_3d().direct_space_state
	if space == null:
		return true
	var from := global_position + Vector3(0.0, 1.0, 0.0)
	var to := target_node.global_position + Vector3(0.0, 1.0, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return true
	var col_obj: Object = hit.get("collider")
	return col_obj == target_node


func get_boss_phase() -> int:
	return _boss_phase


func _perform_attack() -> void:
	_atk_timer = attack_cooldown
	if is_boss:
		_boss_pattern_idx = (_boss_pattern_idx + 1) % 3
		if _boss_phase == 1:
			if _boss_pattern_idx == 1:
				_telegraph_attack("attack2", 0.75, 4.6, int(round(attack_damage * 1.35)), Color(1.0, 0.65, 0.18), "⚠ GROUND SLAM INCOMING!")
				return
		elif _boss_phase == 2:
			if _boss_pattern_idx == 1:
				_telegraph_attack("attack2", 0.65, 5.2, int(round(attack_damage * 1.50)), Color(0.62, 0.25, 0.96), "⚠ VOID AWAKENING NOVA!")
				return
			elif _boss_pattern_idx == 2:
				_telegraph_attack("attack2", 0.60, 4.5, int(round(attack_damage * 1.35)), Color(0.45, 0.20, 0.85), "⚠ VOID CLEAVE!")
				return
		else: # Phase 3 — Final Stand
			if _boss_pattern_idx >= 1:
				_telegraph_attack("attack2", 0.55, 5.8, int(round(attack_damage * 1.75)), Color(1.0, 0.22, 0.24), "⚠ FINAL STAND: CATACLYSM!")
				return

	_play_anim("attack", false)
	_play_monster_sfx("attack", false)
	get_tree().create_timer(0.22).timeout.connect(func() -> void:
		if not _alive or not is_instance_valid(self):
			return
		var forward := Vector3(sin(rotation.y), 0.0, cos(rotation.y)).normalized()
		if get_parent() is Node3D:
			var vfx_col := _custom_tint if _has_custom_tint else Color(1.0, 0.52, 0.22)
			MonsterVfxLibrary.play_attack_vfx(get_parent() as Node3D, monster_type, global_position, forward, vfx_col, attack_range, false)
		if _player_ref != null and is_instance_valid(_player_ref):
			var d := Vector2(_player_ref.global_position.x - global_position.x, _player_ref.global_position.z - global_position.z).length()
			if d <= attack_range + 0.6 and _has_line_of_sight(_player_ref):
				dealt_damage.emit(attack_damage, target_name)
	)


func _telegraph_attack(anim_key: String, warn_sec: float, hit_radius: float, dmg: int, col: Color, warn_text: String = "⚠ BOSS ATTACK!") -> void:
	_telegraph_active = true
	_play_anim("idle", true)
	boss_telegraph_started.emit(warn_text, warn_sec)
	if get_parent() is Node3D:
		CombatVfxDirector._spawn_rune_circle(get_parent() as Node3D, global_position, col, Color.WHITE, hit_radius * 1.4, warn_sec + 0.25, 0.0)
		DarkMagicVfxRegistry.spawn_dark_area(get_parent() as Node3D, global_position, hit_radius, warn_sec + 0.6)
	get_tree().create_timer(warn_sec).timeout.connect(func() -> void:
		_telegraph_active = false
		if not _alive or not is_instance_valid(self):
			return
		_play_anim(anim_key, false)
		if get_parent() is Node3D:
			CombatVfxDirector._spawn_shockwave_ring(get_parent() as Node3D, global_position, col, hit_radius, 0.45, 0.0)
		if _player_ref != null and is_instance_valid(_player_ref):
			var d := Vector2(_player_ref.global_position.x - global_position.x, _player_ref.global_position.z - global_position.z).length()
			if d <= hit_radius and _has_line_of_sight(_player_ref):
				dealt_damage.emit(dmg, target_name)
	)


func take_damage(amount: int, hit_color: Color = Color(1.0, 0.45, 0.2)) -> void:
	if not _alive:
		return
	if current_hp <= 0:
		_die()
		return
	if amount <= 0:
		return
	_time_since_combat = 0.0
	var def_base := int(round(float(phys_def) * _effective_def_multiplier()))
	var def_mit := def_base + (int(round(float(def_base) * 0.6)) if _active_buff in ["Bone Shield", "Draconic Scales"] else 0)
	var final_dmg := maxi(amount - int(round(float(def_mit) * 0.35)), 1)
	current_hp = maxi(current_hp - final_dmg, 0)
	_update_3d_bars()
	_refresh_nameplate()
	hp_changed.emit(current_hp, max_hp)
	_spawn_damage_popup(final_dmg, hit_color)

	if is_boss and current_hp > 0:
		var pct := float(current_hp) / float(maxi(max_hp, 1))
		if _boss_phase < 2 and pct <= 0.65:
			_boss_phase = 2
			move_speed = _base_speed * 1.20
			attack_cooldown = _base_cooldown * 0.85
			if get_parent() is Node3D:
				CombatVfxDirector._spawn_shockwave_ring(get_parent() as Node3D, global_position, Color(0.62, 0.25, 0.96), 5.0, 0.6, 0.0)
			boss_phase_changed.emit(2, "Phase II — Void Awakening")
		elif _boss_phase < 3 and pct <= 0.30:
			_boss_phase = 3
			move_speed = _base_speed * 1.35
			attack_cooldown = _base_cooldown * 0.72
			if get_parent() is Node3D:
				CombatVfxDirector._spawn_shockwave_ring(get_parent() as Node3D, global_position, Color(1.0, 0.22, 0.24), 5.5, 0.65, 0.0)
			boss_phase_changed.emit(3, "Phase III — Final Stand")

	if current_hp <= 0:
		_die()
	else:
		ai_state = "STAGGER"
		_play_monster_sfx("damage", false)
		if ANIM_MAP.get(monster_type, {}).has("hit"):
			_play_anim("hit", false)
		elif _model != null:
			var base_scl := Vector3.ONE * (2.35 if is_boss else (1.28 if is_elite else 1.0))
			var tw := _model.create_tween()
			tw.tween_property(_model, "scale", Vector3(base_scl.x * 1.14, base_scl.y * 0.84, base_scl.z * 1.14), 0.06)
			tw.tween_property(_model, "scale", base_scl, 0.12)


func _die() -> void:
	if not _alive:
		return
	ai_state = "DEATH"
	_alive = false
	current_hp = 0
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	remove_from_group("practice_targets")
	remove_from_group("dungeon_monsters")
	for c in find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).disabled = true
	if _bar_pivot != null:
		_bar_pivot.visible = false
	if _name_label != null:
		_name_label.visible = false
	var played_death := _play_anim_death()
	_fade_death_visuals(not played_death)
	_play_monster_sfx("death", false)
	if get_parent() is Node3D:
		MonsterVfxLibrary.play_death_vfx(get_parent() as Node3D, monster_type, global_position, _custom_tint)
	died.emit(self)
	if is_inside_tree():
		get_tree().create_timer(1.4).timeout.connect(func() -> void:
			if is_instance_valid(self):
				queue_free()
		)


func _play_anim_death() -> bool:
	if _anim != null:
		var aname := str(ANIM_MAP.get(monster_type, {}).get("death", ""))
		if not aname.is_empty() and _anim.has_animation(aname):
			var anim := _anim.get_animation(aname)
			if anim != null:
				anim.loop_mode = Animation.LOOP_NONE
			_anim.play(aname, 0.08)
			return true
	return UAL2AnimationRegistry.play_death_animation(_model, _anim)


func _fade_death_visuals(include_collapse_tilt: bool = false) -> void:
	if _name_label != null:
		_name_label.visible = false
	if _model == null or not is_instance_valid(_model):
		return
	var tween := create_tween().set_parallel(true)
	if include_collapse_tilt:
		tween.tween_property(_model, "rotation_degrees:x", -84.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_property(_model, "position:y", _model.position.y - 0.55, 0.8).set_delay(0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(_model, "scale", _model.scale * 0.72, 0.8).set_delay(0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	for node in _model.find_children("*", "GeometryInstance3D", true, false):
		var geometry := node as GeometryInstance3D
		if geometry != null:
			tween.tween_property(geometry, "transparency", 1.0, 0.8).set_delay(0.35)


func _choose_tactical_skill(dist: float) -> Dictionary:
	if _skill_ids.is_empty():
		return {}
	var hp_pct := float(current_hp) / float(maxi(max_hp, 1))
	for sid_v in _skill_ids:
		var sid := str(sid_v)
		if float(_skill_cooldowns.get(sid, 0.0)) > 0.0:
			continue
		var sk := MonsterSkillCatalog.get_skill(sid)
		if sk.is_empty():
			continue
		var mcost := int(sk.get("mana_cost", 0))
		if current_mp < mcost:
			continue
		var cond := str(sk.get("condition", "always"))
		var srange := float(sk.get("range", 2.5))
		match cond:
			"low_hp_buff":
				if hp_pct <= 0.55 and _active_buff.is_empty():
					return sk
			"low_hp_heal":
				if hp_pct <= 0.60 and dist <= srange + 0.5:
					return sk
			"ranged_gap":
				if dist > attack_range * 0.90 and dist <= srange:
					return sk
			"melee_range":
				if dist <= srange + 0.35:
					return sk
			_:
				if dist <= srange + 0.35:
					return sk
	return {}


func _execute_monster_skill(sk: Dictionary, dir: Vector3, dist: float) -> void:
	var sid := str(sk.get("id", ""))
	var mcost := int(sk.get("mana_cost", 0))
	var cd := float(sk.get("cooldown", 4.5))
	var kind := str(sk.get("kind", "melee"))
	var col: Color = sk.get("color", Color(1.0, 0.6, 0.2))
	var sname := str(sk.get("name", "Special Attack"))

	current_mp = maxi(current_mp - mcost, 0)
	_skill_cooldowns[sid] = cd
	_atk_timer = attack_cooldown
	_update_3d_bars()
	mp_changed.emit(current_mp, max_mp)
	skill_used.emit(sname, self)
	var anim_key := str(sk.get("anim", "attack"))
	if kind in ["aoe", "ranged"] and anim_key == "attack" and ANIM_MAP.get(monster_type, {}).has("attack2"):
		anim_key = "attack2"
	_play_anim(anim_key, false)
	_play_monster_sfx("skill", false)

	var dmg := int(round(float(attack_damage) * float(sk.get("dmg_mult", 1.3))))
	if kind in ["aoe", "dash", "ranged"] and get_parent() is Node3D:
		MonsterVfxLibrary.play_telegraph_vfx(get_parent() as Node3D, global_position, col, float(sk.get("range", 3.5)), 0.24)
	if kind == "buff":
		_active_buff = str(sk.get("buff_name", sname))
		_buff_timer = float(sk.get("buff_dur", 5.0))
		buff_changed.emit(_active_buff)
		if get_parent() is Node3D:
			CombatVfxDirector._spawn_rune_circle(get_parent() as Node3D, global_position, col, Color.WHITE, 1.8, 0.9, 0.0)
		return

	get_tree().create_timer(0.22).timeout.connect(func() -> void:
		if not _alive or not is_instance_valid(self):
			return
		var srange := float(sk.get("range", 3.5))
		if get_parent() is Node3D:
			MonsterVfxLibrary.play_attack_vfx(get_parent() as Node3D, monster_type, global_position, dir, col, srange, true)
		match kind:
			"heal":
				var heal_amt := maxi(int(round(float(max_hp) * float(sk.get("heal_pct", 0.14)))), 8)
				current_hp = mini(current_hp + heal_amt, max_hp)
				_update_3d_bars()
				hp_changed.emit(current_hp, max_hp)
				if _player_ref != null and is_instance_valid(_player_ref) and dist <= srange + 0.5 and _has_line_of_sight(_player_ref):
					dealt_damage.emit(dmg, "%s (%s)" % [target_name, sname])
			"dash":
				velocity = dir * (move_speed * 2.4)
				if _player_ref != null and is_instance_valid(_player_ref) and dist <= float(sk.get("range", 4.5)) + 0.6 and _has_line_of_sight(_player_ref):
					dealt_damage.emit(dmg, "%s (%s)" % [target_name, sname])
			"ranged":
				if _player_ref != null and is_instance_valid(_player_ref) and dist <= float(sk.get("range", 6.0)) + 0.5 and _has_line_of_sight(_player_ref):
					dealt_damage.emit(dmg, "%s (%s)" % [target_name, sname])
			"aoe":
				if _player_ref != null and is_instance_valid(_player_ref) and dist <= srange + 0.5 and _has_line_of_sight(_player_ref):
					dealt_damage.emit(dmg, "%s (%s)" % [target_name, sname])
			_:
				if _player_ref != null and is_instance_valid(_player_ref) and dist <= float(sk.get("range", 2.5)) + 0.5 and _has_line_of_sight(_player_ref):
					dealt_damage.emit(dmg, "%s (%s)" % [target_name, sname])
	)


func _update_3d_bars() -> void:
	if current_hp <= 0:
		if _bar_pivot != null:
			_bar_pivot.visible = false
		if _name_label != null:
			_name_label.visible = false
		return
	if _hp_bar_mesh != null:
		var hp_ratio := clampf(float(current_hp) / float(maxi(max_hp, 1)), 0.02, 1.0)
		if not is_equal_approx(hp_ratio, _last_hp_ratio):
			_last_hp_ratio = hp_ratio
			_hp_bar_mesh.scale.x = hp_ratio
			_hp_bar_mesh.position.x = -_bar_inner_w * (1.0 - hp_ratio) * 0.5
	if _mp_bar_mesh != null:
		var mp_ratio := clampf(float(current_mp) / float(maxi(max_mp, 1)), 0.02, 1.0)
		if not is_equal_approx(mp_ratio, _last_mp_ratio):
			_last_mp_ratio = mp_ratio
			_mp_bar_mesh.scale.x = mp_ratio
			_mp_bar_mesh.position.x = -_bar_inner_w * (1.0 - mp_ratio) * 0.5
	_refresh_nameplate()


func use_skill(skill_id: String) -> bool:
	var sk := MonsterSkillCatalog.get_skill(skill_id)
	if sk.is_empty() or not _alive:
		return false
	var mcost := int(sk.get("mana_cost", 0))
	if current_mp < mcost or float(_skill_cooldowns.get(skill_id, 0.0)) > 0.0:
		return false
	var dir := Vector3.FORWARD
	var dist := 2.0
	if _player_ref != null and is_instance_valid(_player_ref):
		var delta_v := _player_ref.global_position - global_position
		delta_v.y = 0.0
		dist = delta_v.length()
		if dist > 0.05:
			dir = delta_v / dist
	_execute_monster_skill(sk, dir, dist)
	return true


func play_respawn_sfx() -> void:
	_play_monster_sfx("respawn", false)
	if get_parent() is Node3D:
		MonsterVfxLibrary.play_respawn_vfx(get_parent() as Node3D, monster_type, global_position, _custom_tint)


func _play_monster_sfx(event_name: String, is_ambient: bool) -> void:
	var stream := MonsterAudioBank.get_stream(monster_type, event_name)
	if stream == null:
		return
	var player_node := _audio_ambient if is_ambient else _audio_combat
	if player_node == null or not is_inside_tree():
		return
	player_node.stream = stream
	player_node.pitch_scale = randf_range(0.92, 1.08)
	player_node.play()


func _play_anim(key: String, loop: bool) -> void:
	if _anim == null:
		return
	var aname := str(ANIM_MAP.get(monster_type, {}).get(key, ""))
	if aname.is_empty() or not _anim.has_animation(aname):
		return
	var anim := _anim.get_animation(aname)
	if anim != null:
		anim.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	if _anim.current_animation != aname or not loop:
		_anim.play(aname, 0.12)


func _spawn_damage_popup(amount: int, col: Color) -> void:
	if not is_inside_tree():
		return
	var lbl := Label3D.new()
	lbl.text = "-%d" % amount
	lbl.position = Vector3(0.0, 3.6 if is_boss else 2.2, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 34
	lbl.outline_size = 6
	lbl.modulate = col
	add_child(lbl)
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y + 0.9, 0.55)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.55)
	tw.chain().tween_callback(lbl.queue_free)
