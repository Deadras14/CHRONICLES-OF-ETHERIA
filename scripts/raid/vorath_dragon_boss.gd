class_name VorathDragonBoss
extends CharacterBody3D
## VORATH, THE ANCIENT VOID DRAGON — First World Boss & 5-20 Player Raid Boss.
## Uses the imported Quaternius Animated Dragon (CC0) with custom obsidian scales,
## glowing violet void energy, ancient golden markings, 4 authoritative phases,
## 6 avoidable telegraph mechanics, interrupt/stagger, threat table, and spatial audio.

signal hp_changed(current_hp: int, max_hp: int)
signal phase_changed(new_phase: int, phase_title: String, banner_text: String)
signal telegraph_started(attack_id: String, attack_name: String, warning_text: String, duration: float, interruptible: bool)
signal attack_executed(attack_id: String, hit_count: int, total_damage: int)
signal boss_staggered(duration: float, interrupter_name: String)
signal reinforcement_spawned(add_node: Node3D)
signal boss_died(boss: VorathDragonBoss)

const DRAGON_MODEL_PATH := "res://extracted_assets/FBX/Dragon.fbx"
const ANIM_IDLE := "DragonArmature|Dragon_Flying"
const ANIM_ATTACK := "DragonArmature|Dragon_Attack"
const ANIM_ATTACK2 := "DragonArmature|Dragon_Attack2"
const ANIM_HIT := "DragonArmature|Dragon_Hit"
const ANIM_DEATH := "DragonArmature|Dragon_Death"

enum BossState { INTRO, IDLE, CHASE, WINDUP, RECOVERY, STAGGERED, TRANSFORMING, DEAD }

@export var boss_id: String = "vorath_ancient_void_dragon"
@export var target_name: String = "Vorath, the Ancient Void Dragon"
@export var difficulty: String = "normal"
@export var participant_count: int = 10
@export var arena_center: Vector3 = Vector3(0.0, 0.0, -36.0)
@export var arena_radius: float = 26.0

var max_hp: int = 207500
var current_hp: int = 207500
var current_phase: int = 1
var state: BossState = BossState.INTRO
var enrage_remaining: float = 600.0
var is_enraged: bool = false
var is_boss: bool = true

var _model_root: Node3D
var _anim_player: AnimationPlayer
var _aura_light: OmniLight3D
var _gold_ring: MeshInstance3D
var _vfx_root: Node3D
var _telegraph_root: Node3D
var _sfx_player: AudioStreamPlayer3D

var _state_timer: float = 1.6
var _cooldowns: Dictionary = {}
var _active_attack_id: String = ""
var _active_attack_target_pos: Vector3 = Vector3.ZERO
var _active_meteor_points: Array[Vector3] = []
var _active_safe_zones: Array[Vector3] = []
var _threat_table: Dictionary = {} # node_instance_id -> {node: Node3D, threat: float, name: String}
var _current_target: Node3D
var _spawned_phase3_adds: bool = false
var _attack_cycle_idx: int = 0


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1
	add_to_group("raid_boss")
	add_to_group("combat_targets")

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 2.4
	cap.height = 6.0
	col.shape = cap
	col.position = Vector3(0, 3.0, 0)
	add_child(col)

	_vfx_root = Node3D.new()
	_vfx_root.name = "BossVFXRoot"
	add_child(_vfx_root)

	_telegraph_root = Node3D.new()
	_telegraph_root.name = "BossTelegraphRoot"
	add_child(_telegraph_root)

	_build_dragon_visuals()
	_build_spatial_audio()
	configure_encounter(difficulty, participant_count)
	_play_anim(ANIM_ATTACK2)
	_play_roar_sfx(0.82)


func configure_encounter(diff: String, players: int) -> void:
	difficulty = diff.to_lower()
	participant_count = clampi(players, 1, 20)
	var cfg: Dictionary = RaidConfig.DIFFICULTIES.get(difficulty, RaidConfig.DIFFICULTIES["normal"])
	max_hp = RaidConfig.compute_scaled_hp(difficulty, participant_count)
	current_hp = max_hp
	current_phase = 1
	enrage_remaining = float(cfg["enrage_sec"])
	is_enraged = false
	state = BossState.INTRO
	_state_timer = 1.6
	_spawned_phase3_adds = false
	_cooldowns.clear()
	hp_changed.emit(current_hp, max_hp)
	var p1: Dictionary = RaidConfig.VORATH_PHASES[1]
	phase_changed.emit(1, str(p1["title"]), str(p1["banner"]))


func is_alive() -> bool:
	return state != BossState.DEAD and current_hp > 0


func get_current_target_name() -> String:
	if _current_target != null and is_instance_valid(_current_target):
		if _current_target.has_method("get_display_name"):
			return str(_current_target.call("get_display_name"))
		return _current_target.name
	return "Unengaged"


func record_threat(attacker: Node3D, amount: float, is_taunt: bool = false) -> void:
	if attacker == null or not is_instance_valid(attacker):
		return
	var key := attacker.get_instance_id()
	var prev := float(_threat_table.get(key, {}).get("threat", 0.0))
	var added := amount * (2.5 if is_taunt else 1.0)
	if is_taunt:
		var top_threat := _get_highest_threat_value()
		prev = maxf(prev, top_threat + 150.0)
	_threat_table[key] = {"node": attacker, "threat": prev + added, "name": attacker.name}
	_select_highest_threat_target()


func take_damage(amount: int, attacker: Node3D = null, is_crit: bool = false) -> int:
	if not is_alive() or amount <= 0:
		return 0
	var dmg := amount
	if state == BossState.STAGGERED:
		dmg = int(round(float(dmg) * 1.35)) # Stagger vulnerability window
	current_hp = maxi(0, current_hp - dmg)
	if attacker != null:
		record_threat(attacker, float(dmg), false)
	hp_changed.emit(current_hp, max_hp)

	# Hit reaction flash
	if _aura_light != null:
		_aura_light.light_energy = 5.5 if is_crit else 3.8

	var next_phase := RaidConfig.compute_phase(current_hp, max_hp)
	if next_phase > current_phase and current_hp > 0:
		_enter_phase(next_phase)

	if current_hp <= 0:
		_die()
	return dmg


func apply_interrupt(interrupter: Node3D = null) -> bool:
	if state != BossState.WINDUP or _active_attack_id.is_empty():
		return false
	var atk: Dictionary = RaidConfig.VORATH_ATTACKS.get(_active_attack_id, {})
	if not bool(atk.get("interruptible", false)):
		return false
	_clear_telegraphs()
	_active_attack_id = ""
	state = BossState.STAGGERED
	_state_timer = 3.5
	_play_anim(ANIM_HIT)
	_play_roar_sfx(1.25)
	var iname: String = String(interrupter.name) if interrupter != null else "Raider"
	boss_staggered.emit(3.5, iname)
	return true


func _enter_phase(new_phase: int) -> void:
	current_phase = new_phase
	var pdef: Dictionary = RaidConfig.VORATH_PHASES.get(new_phase, RaidConfig.VORATH_PHASES[1])
	var col: Color = pdef["aura_color"]
	if _aura_light != null:
		_aura_light.light_color = col
		_aura_light.light_energy = 5.0
	if new_phase >= 3 and not _spawned_phase3_adds:
		_spawned_phase3_adds = true
		_spawn_phase3_reinforcements()
	if new_phase == 4:
		_clear_telegraphs()
		state = BossState.TRANSFORMING
		_state_timer = 2.0
		_spawn_transformation_vfx()
		_play_anim(ANIM_ATTACK2)
		_play_roar_sfx(0.68)
	phase_changed.emit(new_phase, str(pdef["title"]), str(pdef["banner"]))


func _physics_process(delta: float) -> void:
	if state == BossState.DEAD:
		return

	# Tick attack cooldowns
	for k in _cooldowns.keys():
		_cooldowns[k] = maxf(0.0, float(_cooldowns[k]) - delta)

	# Decay aura pulse
	if _aura_light != null:
		_aura_light.light_energy = lerpf(_aura_light.light_energy, 2.4 if not is_enraged else 4.2, delta * 3.0)
	if _gold_ring != null:
		_gold_ring.rotate_y(delta * (1.2 if current_phase == 4 else 0.55))

	# Enrage countdown
	if state != BossState.INTRO:
		enrage_remaining = maxf(0.0, enrage_remaining - delta)
		if enrage_remaining <= 0.0 and not is_enraged:
			is_enraged = true
			phase_changed.emit(current_phase, "VORATH ENRAGED", "ENRAGED! Vorath's Void energy surges uncontrollably!")

	_select_highest_threat_target()
	if _current_target == null:
		_acquire_nearest_player()

	match state:
		BossState.INTRO, BossState.RECOVERY, BossState.STAGGERED, BossState.TRANSFORMING:
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = BossState.IDLE
				_play_anim(ANIM_IDLE)
		BossState.IDLE, BossState.CHASE:
			if _current_target != null and is_instance_valid(_current_target):
				_face_target(_current_target.global_position, delta * 4.5)
				var dist := global_position.distance_to(_current_target.global_position)
				var next_atk := _pick_ready_attack(dist)
				if not next_atk.is_empty():
					_begin_attack(next_atk)
				elif dist > 6.5:
					state = BossState.CHASE
					var dir := (_current_target.global_position - global_position)
					dir.y = 0.0
					if dir.length() > 0.1:
						velocity = dir.normalized() * 4.2
						move_and_slide()
						_play_anim(ANIM_IDLE)
		BossState.WINDUP:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_execute_active_attack()


func force_trigger_attack(attack_id: String, target_pos: Vector3 = Vector3.ZERO) -> bool:
	if not RaidConfig.VORATH_ATTACKS.has(attack_id) or not is_alive():
		return false
	_active_attack_target_pos = target_pos if target_pos != Vector3.ZERO else (global_position + -global_transform.basis.z * 6.0)
	_begin_attack(attack_id)
	return true


func _pick_ready_attack(dist_to_target: float) -> String:
	var pdef: Dictionary = RaidConfig.VORATH_PHASES.get(current_phase, RaidConfig.VORATH_PHASES[1])
	var pool: Array = pdef.get("attacks", ["claw_strike"])
	if pool.is_empty():
		return ""
	for i in range(pool.size()):
		var aid := str(pool[(_attack_cycle_idx + i) % pool.size()])
		if float(_cooldowns.get(aid, 0.0)) > 0.0:
			continue
		var atk: Dictionary = RaidConfig.VORATH_ATTACKS[aid]
		var shape := str(atk["shape"])
		if shape == "cone" and dist_to_target > float(atk["range"]) + 2.0:
			continue
		_attack_cycle_idx = (_attack_cycle_idx + i + 1) % pool.size()
		return aid
	return ""


func _begin_attack(attack_id: String) -> void:
	var atk: Dictionary = RaidConfig.VORATH_ATTACKS[attack_id]
	_active_attack_id = attack_id
	state = BossState.WINDUP
	var windup := float(atk["windup"])
	_state_timer = windup
	_cooldowns[attack_id] = float(atk["cooldown"])
	if _current_target != null and is_instance_valid(_current_target):
		_active_attack_target_pos = _current_target.global_position
		_face_target(_active_attack_target_pos, 1.0)
	else:
		_active_attack_target_pos = global_position + -global_transform.basis.z * 7.0

	_build_telegraph_visual(attack_id, atk)
	telegraph_started.emit(
		attack_id,
		str(atk["name"]),
		str(atk["warning"]),
		windup,
		bool(atk.get("interruptible", false))
	)


func _execute_active_attack() -> void:
	if _active_attack_id.is_empty():
		state = BossState.IDLE
		return
	var aid := _active_attack_id
	var atk: Dictionary = RaidConfig.VORATH_ATTACKS[aid]
	var cfg: Dictionary = RaidConfig.DIFFICULTIES.get(difficulty, RaidConfig.DIFFICULTIES["normal"])
	var dmg_mult := float(cfg["dmg_mult"]) * (2.0 if is_enraged else 1.0)
	var final_dmg := int(round(float(atk["damage"]) * dmg_mult))

	_play_anim(ANIM_ATTACK if aid == "claw_strike" else ANIM_ATTACK2)
	_play_roar_sfx(0.95 if aid == "claw_strike" else 0.72)
	_spawn_attack_impact_vfx(aid, atk)

	# Real geometric collision & avoidance check against all players/raiders
	var hit_count := 0
	var total_dmg := 0
	var candidates := _collect_raider_nodes()
	for node in candidates:
		if not is_instance_valid(node):
			continue
		if _is_point_hit_by_attack(node.global_position, aid, atk):
			hit_count += 1
			total_dmg += final_dmg
			if node.has_method("apply_damage"):
				node.call("apply_damage", final_dmg, target_name)
			elif node.has_method("take_damage"):
				node.call("take_damage", final_dmg)

	_clear_telegraphs()
	_active_attack_id = ""
	state = BossState.RECOVERY
	_state_timer = float(atk.get("recovery", 1.0))
	attack_executed.emit(aid, hit_count, total_dmg)


func _is_point_hit_by_attack(pt: Vector3, aid: String, atk: Dictionary) -> bool:
	var flat_boss := Vector2(global_position.x, global_position.z)
	var flat_pt := Vector2(pt.x, pt.z)
	var shape := str(atk["shape"])
	var rng := float(atk["range"])
	match shape:
		"cone":
			var delta := flat_pt - flat_boss
			if delta.length() > rng:
				return false
			if delta.length() < 0.2:
				return true
			var fwd := -global_transform.basis.z
			var fwd2 := Vector2(fwd.x, fwd.z).normalized()
			var ang := rad_to_deg(acos(clampf(fwd2.dot(delta.normalized()), -1.0, 1.0)))
			return ang <= float(atk["angle_deg"]) * 0.5
		"ring":
			return flat_boss.distance_to(flat_pt) <= rng
		"circle":
			var c := Vector2(_active_attack_target_pos.x, _active_attack_target_pos.z)
			return c.distance_to(flat_pt) <= rng
		"meteors":
			for mp in _active_meteor_points:
				if Vector2(mp.x, mp.z).distance_to(flat_pt) <= rng:
					return true
			return false
		"arena_safe_zones":
			if flat_boss.distance_to(flat_pt) > rng:
				return false
			var safe_r := float(atk.get("safe_radius", 3.8))
			for sz in _active_safe_zones:
				if Vector2(sz.x, sz.z).distance_to(flat_pt) <= safe_r:
					return false # Safely protected inside Golden Sanctum Ring!
			return true
	return false


func _build_telegraph_visual(aid: String, atk: Dictionary) -> void:
	_clear_telegraphs()
	var shape := str(atk["shape"])
	var col: Color = atk["color"]
	var rng := float(atk["range"])
	_active_meteor_points.clear()
	_active_safe_zones.clear()

	match shape:
		"cone", "ring":
			var disc := _make_ground_disc(rng, col)
			disc.position = Vector3(0.0, 0.08, -rng * 0.35 if shape == "cone" else 0.0)
			_telegraph_root.add_child(disc)
		"circle":
			var disc := _make_ground_disc(rng, col)
			disc.position = Vector3(_active_attack_target_pos.x - global_position.x, 0.08, _active_attack_target_pos.z - global_position.z)
			_telegraph_root.add_child(disc)
		"meteors":
			var cnt := int(atk.get("meteor_count", 4))
			for i in range(cnt):
				var ang := float(i) * TAU / float(cnt) + 0.4
				var mp := global_position + Vector3(cos(ang) * 9.5, 0.0, sin(ang) * 9.5)
				_active_meteor_points.append(mp)
				var disc := _make_ground_disc(rng, col)
				disc.position = mp - global_position + Vector3(0, 0.08, 0)
				_telegraph_root.add_child(disc)
		"arena_safe_zones":
			var danger := _make_ground_disc(rng, col)
			danger.position = Vector3(0, 0.06, 0)
			_telegraph_root.add_child(danger)
			var safe_r := float(atk.get("safe_radius", 3.8))
			for i in range(2):
				var ang := float(i) * PI + 0.6
				var sz := global_position + Vector3(cos(ang) * 11.0, 0.0, sin(ang) * 11.0)
				_active_safe_zones.append(sz)
				var safe_disc := _make_ground_disc(safe_r, Color(1.0, 0.85, 0.25, 0.72))
				safe_disc.position = sz - global_position + Vector3(0, 0.12, 0)
				_telegraph_root.add_child(safe_disc)


func _make_ground_disc(radius: float, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.06
	cyl.radial_segments = 24
	mi.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b)
	mat.emission_energy_multiplier = 1.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	return mi


func _spawn_attack_impact_vfx(aid: String, atk: Dictionary) -> void:
	var col: Color = atk["color"]
	var burst := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 2.6 if aid != "dragons_fury" else 7.0
	sphere.height = sphere.radius * 2.0
	burst.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(col.r, col.g, col.b)
	mat.emission_energy_multiplier = 2.8
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	burst.material_override = mat
	burst.position = Vector3(0, 2.2, -3.5 if aid in ["claw_strike", "void_breath"] else 0.0)
	_vfx_root.add_child(burst)
	var tw := create_tween()
	tw.tween_property(burst, "scale", Vector3(2.2, 1.6, 2.2), 0.38)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.38)
	tw.tween_callback(burst.queue_free)


func _spawn_transformation_vfx() -> void:
	var pillar := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 4.5
	cyl.bottom_radius = 6.5
	cyl.height = 18.0
	pillar.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.25, 1.0, 0.55)
	mat.emission_enabled = true
	mat.emission = Color(0.95, 0.72, 0.22)
	mat.emission_energy_multiplier = 3.2
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pillar.material_override = mat
	pillar.position = Vector3(0, 9.0, 0)
	_vfx_root.add_child(pillar)
	var tw := create_tween()
	tw.tween_property(pillar, "scale", Vector3(1.8, 1.2, 1.8), 1.4)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 1.4)
	tw.tween_callback(pillar.queue_free)


func _spawn_phase3_reinforcements() -> void:
	var parent_world := get_parent()
	if parent_world == null:
		return
	for i in range(2):
		var add := DungeonMonster.new()
		add.monster_type = "bat"
		add.target_name = "Corrupted Voidling"
		add.monster_level = 45
		add.max_hp = 1200
		add.current_hp = 1200
		add.attack_damage = 22
		add.position = global_position + Vector3(-6.0 if i == 0 else 6.0, 0.0, 4.0)
		parent_world.add_child(add)
		reinforcement_spawned.emit(add)


func _clear_telegraphs() -> void:
	if _telegraph_root == null:
		return
	for ch in _telegraph_root.get_children():
		ch.queue_free()


func _die() -> void:
	if state == BossState.DEAD:
		return
	state = BossState.DEAD
	current_hp = 0
	set_physics_process(false)
	collision_layer = 0
	collision_mask = 0
	remove_from_group("practice_targets")
	remove_from_group("dungeon_monsters")
	for c in find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).disabled = true
	_clear_telegraphs()
	_play_anim(ANIM_DEATH)
	_play_roar_sfx(0.55)
	_spawn_transformation_vfx()
	boss_died.emit(self)


func _build_dragon_visuals() -> void:
	_model_root = Node3D.new()
	_model_root.name = "VorathModelRoot"
	add_child(_model_root)

	if ResourceLoader.exists(DRAGON_MODEL_PATH):
		var packed := load(DRAGON_MODEL_PATH) as PackedScene
		if packed != null:
			var inst := packed.instantiate()
			inst.scale = Vector3(2.6, 2.6, 2.6)
			_model_root.add_child(inst)
			_anim_player = _find_anim_player(inst)
			_apply_vorath_obsidian_materials(inst)

	# Ancient golden rune halo around Vorath
	_gold_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 4.2
	torus.outer_radius = 4.55
	_gold_ring.mesh = torus
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.95, 0.78, 0.28, 0.80)
	gmat.emission_enabled = true
	gmat.emission = Color(1.0, 0.80, 0.25)
	gmat.emission_energy_multiplier = 2.0
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_gold_ring.material_override = gmat
	_gold_ring.position = Vector3(0, 0.25, 0)
	add_child(_gold_ring)

	# Glowing violet boss aura light
	_aura_light = OmniLight3D.new()
	_aura_light.light_color = Color(0.62, 0.22, 0.98)
	_aura_light.light_energy = 2.6
	_aura_light.omni_range = 18.0
	_aura_light.position = Vector3(0, 4.2, 0)
	add_child(_aura_light)


func _apply_vorath_obsidian_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var obsidian := StandardMaterial3D.new()
		obsidian.albedo_color = Color(0.08, 0.07, 0.12)
		obsidian.metallic = 0.55
		obsidian.roughness = 0.32
		obsidian.emission_enabled = true
		obsidian.emission = Color(0.45, 0.14, 0.85)
		obsidian.emission_energy_multiplier = 0.75
		obsidian.rim_enabled = true
		obsidian.rim = 0.65
		obsidian.rim_tint = 0.85
		mi.material_override = obsidian
	for ch in node.get_children():
		_apply_vorath_obsidian_materials(ch)


func _build_spatial_audio() -> void:
	_sfx_player = AudioStreamPlayer3D.new()
	_sfx_player.name = "VorathSpatialAudio"
	_sfx_player.max_distance = 48.0
	_sfx_player.unit_size = 12.0
	add_child(_sfx_player)


func _play_roar_sfx(pitch: float = 0.85) -> void:
	if _sfx_player == null:
		return
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = 22050
	var samples := 8820 # ~0.4s low dragon roar burst
	var data := PackedByteArray()
	data.resize(samples * 2)
	for i in range(samples):
		var t := float(i) / 22050.0
		var env := sin(PI * float(i) / float(samples))
		var freq := 82.0 * pitch + 24.0 * sin(t * 28.0)
		var sig := (sin(TAU * freq * t) * 0.6 + sin(TAU * freq * 1.5 * t) * 0.3) * env * 0.55
		var s16 := clampi(int(sig * 32767.0), -32768, 32767)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	wav.data = data
	_sfx_player.stream = wav
	_sfx_player.play()


func _play_anim(anim_name: String) -> void:
	if _anim_player != null and _anim_player.has_animation(anim_name):
		if _anim_player.current_animation != anim_name:
			_anim_player.play(anim_name)


func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for ch in node.get_children():
		var found := _find_anim_player(ch)
		if found != null:
			return found
	return null


func _face_target(world_pos: Vector3, weight: float) -> void:
	var dir := world_pos - global_position
	dir.y = 0.0
	if dir.length() < 0.1:
		return
	var target_yaw := atan2(-dir.x, -dir.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(weight, 0.0, 1.0))


func _get_highest_threat_value() -> float:
	var best := 0.0
	for entry in _threat_table.values():
		best = maxf(best, float(entry.get("threat", 0.0)))
	return best


func _select_highest_threat_target() -> void:
	var best_val := -1.0
	var best_node: Node3D = null
	for k in _threat_table.keys():
		var entry: Dictionary = _threat_table[k]
		var n: Node3D = entry.get("node", null)
		if n == null or not is_instance_valid(n):
			continue
		if n.has_method("is_alive") and not bool(n.call("is_alive")):
			continue
		var th := float(entry.get("threat", 0.0))
		if th > best_val:
			best_val = th
			best_node = n
	if best_node != null:
		_current_target = best_node


func _acquire_nearest_player() -> void:
	var best_d := arena_radius + 8.0
	var best_n: Node3D = null
	for n in _collect_raider_nodes():
		if not is_instance_valid(n):
			continue
		var d := global_position.distance_to(n.global_position)
		if d < best_d:
			best_d = d
			best_n = n
	_current_target = best_n


func _collect_raider_nodes() -> Array[Node3D]:
	var out: Array[Node3D] = []
	if get_tree() == null:
		return out
	for n in get_tree().get_nodes_in_group("players"):
		if n is Node3D:
			out.append(n as Node3D)
	for n in get_tree().get_nodes_in_group("raid_players"):
		if n is Node3D and not out.has(n):
			out.append(n as Node3D)
	return out
