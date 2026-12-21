class_name SkillController
extends Node

## Executes class-specific practice skills in the Class Trial Arena,
## enforcing cooldowns, playing character animations, spawning 3D VFX/projectiles,
## applying damage to PracticeTargets, and handling healing/buffs.

signal skill_executed(skill: SkillData, feedback_text: String)
signal cooldowns_changed(remaining: Dictionary, totals: Dictionary)
signal player_hp_changed(current_hp: int, max_hp: int)
signal buff_changed(buff_name: String, remaining_sec: float)
signal target_damaged(target: Node3D, amount: int)

var _player: PlayerController
var _world: Node3D
var _class_id: String = "warrior"
var _skills: Array[SkillData] = []
var _tree_skills: Array[SkillData] = []
var _stm: SkillTreeManager
var _cooldowns: Dictionary = {}
var _totals: Dictionary = {}
var _hp: int = 100
var _max_hp: int = 100
var _buff_name: String = ""
var _buff_remaining: float = 0.0
var _regen_accum_hp: float = 0.0
var _regen_accum_sp: float = 0.0
var _seen_death_ids: Dictionary = {}
var _seen_res_ids: Dictionary = {}
var _last_xp_lost: int = 0
var _auto_attack_target: Node3D
var _basic_attack_cooldown: float = 0.0
var _queued_skill_id: String = ""
var _queued_skill_target: Node3D
const BASIC_ATTACK_INTERVAL := 0.92
const BASIC_ATTACK_RANGE := {"warrior": 3.25, "thief": 3.25, "archer": 8.0, "mage": 6.5, "cleric": 5.0}


func setup(player: PlayerController, world: Node3D, class_id: String) -> Array[SkillData]:
	_player = player
	_world = world
	_class_id = class_id.to_lower()
	_skills = ClassSkillRegistry.get_skills_for_class(_class_id)
	_tree_skills = SkillTreeCatalog.get_tree_for_class(_class_id)
	_cooldowns.clear()
	_totals.clear()
	for s in _skills:
		_cooldowns[s.skill_id] = 0.0
		_totals[s.skill_id] = s.cooldown
	for ts in _tree_skills:
		if not _cooldowns.has(ts.skill_id):
			_cooldowns[ts.skill_id] = 0.0
			_totals[ts.skill_id] = ts.cooldown
	# Start at 75/100 HP in practice arena so Cleric Heal immediately shows a real visible HP increase
	_max_hp = 100
	_hp = 75 if _class_id == "cleric" else 100
	if _player != null and not _player.attack_requested.is_connected(_on_player_attack_requested):
		_player.attack_requested.connect(_on_player_attack_requested)
	player_hp_changed.emit(_hp, _max_hp)
	cooldowns_changed.emit(_cooldowns, _totals)
	return _skills


func activate_basic_attack() -> void:
	if _player == null or _player.is_dead():
		return
	_on_player_attack_requested()
	if not _is_valid_combat_target(_auto_attack_target) and _basic_attack_cooldown <= 0.01:
		var anim := "Spellcasting" if _class_id in ["mage", "cleric"] else "1H_Melee_Attack_Chop"
		if _player.get_presentation() != null:
			_player.get_presentation().play_skill_action(anim, 0.06, 0.65)
		_basic_attack_cooldown = BASIC_ATTACK_INTERVAL


func _on_player_attack_requested() -> void:
	if _player == null or _player.is_dead():
		return
	_queued_skill_id = ""
	_queued_skill_target = null
	_auto_attack_target = _get_selected_target()
	if not _is_valid_combat_target(_auto_attack_target) and _player.has_method("get_locked_combat_target"):
		_auto_attack_target = _player.get_locked_combat_target()
	if not _is_valid_combat_target(_auto_attack_target):
		_auto_attack_target = _find_basic_attack_target()
	if _is_valid_combat_target(_auto_attack_target):
		_update_auto_attack()


func _is_valid_combat_target(target: Node3D) -> bool:
	return target != null and is_instance_valid(target) and target.has_method("is_alive") and target.has_method("take_damage") and target.is_alive()


func _get_selected_target() -> Node3D:
	if not is_inside_tree():
		return null
	for hud in get_tree().get_nodes_in_group("world_hud"):
		if hud.has_method("get_active_monster_target"):
			return hud.call("get_active_monster_target") as Node3D
	return null


func _find_basic_attack_target() -> Node3D:
	if _player == null or not is_inside_tree():
		return null
	var attack_range := float(BASIC_ATTACK_RANGE.get(_class_id, 3.25))
	var forward := _get_player_forward()
	var flat_forward := Vector2(forward.x, forward.z).normalized()
	var nearest: Node3D
	var nearest_dist := attack_range + 0.7
	for group_name in ["practice_targets", "dungeon_monsters", "combat_targets"]:
		for candidate in get_tree().get_nodes_in_group(group_name):
			if not candidate is Node3D:
				continue
			var target := candidate as Node3D
			if not _is_valid_combat_target(target):
				continue
			var offset := target.global_position - _player.global_position
			var distance := Vector2(offset.x, offset.z).length()
			if distance > nearest_dist:
				continue
			var direction := Vector2(offset.x, offset.z).normalized()
			if distance > 0.1 and flat_forward.dot(direction) < 0.2:
				continue
			if _has_line_of_sight(_player.global_position + Vector3.UP, target.global_position + Vector3.UP, target):
				nearest = target
				nearest_dist = distance
	return nearest


func _perform_basic_attack() -> void:
	if _player == null or _player.is_dead() or not _is_valid_combat_target(_auto_attack_target):
		_auto_attack_target = null
		return
	var offset := _auto_attack_target.global_position - _player.global_position
	var attack_range := float(BASIC_ATTACK_RANGE.get(_class_id, 3.25))
	if Vector2(offset.x, offset.z).length() > attack_range + 0.7:
		return
	var equipped: Dictionary = {}
	var inventory := get_tree().get_first_node_in_group("inventory_manager") if is_inside_tree() else null
	if inventory != null and inventory.has_method("get_equipped"):
		equipped = inventory.call("get_equipped")
	var stat_result := StatCalculator.compute_stats(_class_id, _player.get_character_level(), equipped, _player.get_allocated_primary_stats())
	var total_stats: Dictionary = stat_result.get("total", {})
	var attack_stat := int(total_stats.get("magic_attack", 12)) if _class_id in ["mage", "cleric"] else int(total_stats.get("attack", 12))
	var damage := maxi(int(round(float(attack_stat) * randf_range(0.82, 1.18))), 1)
	var crit_rate := clampf(float(total_stats.get("crit_rate", 5)), 0.0, 75.0)
	if randf() * 100.0 < crit_rate:
		damage = maxi(int(round(float(damage) * float(total_stats.get("crit_damage", 150)) / 100.0)), 1)
	var hit_color := Color(0.55, 0.78, 1.0) if _class_id == "mage" else (Color(0.55, 1.0, 0.62) if _class_id == "cleric" else Color(1.0, 0.83, 0.42))
	_auto_attack_target.take_damage(damage, hit_color)
	target_damaged.emit(_auto_attack_target, damage)
	var animation := "Spellcasting" if _class_id in ["mage", "cleric"] else "1H_Melee_Attack_Chop"
	if _player.get_presentation() != null:
		_player.get_presentation().play_skill_action(animation, 0.06, 0.65)
	_spawn_floating_number(_auto_attack_target.global_position + Vector3.UP, str(damage), hit_color)
	_trigger_camera_shake(0.035, 0.08)
	_basic_attack_cooldown = BASIC_ATTACK_INTERVAL
	if not _is_valid_combat_target(_auto_attack_target):
		_auto_attack_target = null
		_stop_auto_attack_movement()


func _update_auto_attack() -> void:
	if not _is_valid_combat_target(_auto_attack_target) or _player == null:
		_auto_attack_target = null
		_stop_auto_attack_movement()
		return
	var offset := _auto_attack_target.global_position - _player.global_position
	var flat_offset := Vector3(offset.x, 0.0, offset.z)
	_player.face_toward_position(_auto_attack_target.global_position)
	var attack_range := float(BASIC_ATTACK_RANGE.get(_class_id, 3.25))
	var input := _player.get_player_input()
	if flat_offset.length() > attack_range:
		if input != null:
			input.set_auto_move_world_dir(flat_offset.normalized())
		return
	if input != null:
		input.set_auto_move_world_dir(Vector3.ZERO)
	if _basic_attack_cooldown <= 0.0:
		_perform_basic_attack()


func _stop_auto_attack_movement() -> void:
	if _player == null:
		return
	var input := _player.get_player_input()
	if input != null:
		input.set_auto_move_world_dir(Vector3.ZERO)


func set_skill_tree_manager(stm: SkillTreeManager) -> void:
	if _stm != null and _stm.skill_tree_updated.is_connected(refresh_from_skill_tree):
		_stm.skill_tree_updated.disconnect(refresh_from_skill_tree)
	_stm = stm
	if _stm != null and not _stm.skill_tree_updated.is_connected(refresh_from_skill_tree):
		_stm.skill_tree_updated.connect(refresh_from_skill_tree)
	refresh_from_skill_tree()


func refresh_from_skill_tree() -> void:
	if _stm == null:
		return
	_skills = _stm.get_unlocked_active_skills(6)
	for skill in _skills:
		if not _cooldowns.has(skill.skill_id):
			_cooldowns[skill.skill_id] = 0.0
			_totals[skill.skill_id] = skill.cooldown
	cooldowns_changed.emit(_cooldowns, _totals)


func _effective_damage(skill: SkillData) -> int:
	var base_dmg := _stm.get_rank_scaled_damage(skill) if _stm != null else skill.damage
	if base_dmg <= 0 or _player == null:
		return base_dmg
	var equipped: Dictionary = {}
	if is_inside_tree() and get_tree() != null:
		var inv := get_tree().get_first_node_in_group("inventory_manager")
		if inv != null and inv.has_method("get_equipped"):
			equipped = inv.get_equipped()
	var st := StatCalculator.compute_stats(_class_id, _player.get_character_level(), equipped, _player.get_allocated_primary_stats())
	var tot: Dictionary = st.get("total", {})
	var passive_bonuses := _stm.get_passive_stat_bonuses() if _stm != null else {}
	var is_magic := _class_id in ["mage", "cleric"]
	var off_stat := int(tot.get("magic_attack", 10)) + int(passive_bonuses.get("magic_attack", 0)) if is_magic else int(tot.get("attack", 10)) + int(passive_bonuses.get("attack", 0))
	var raw_dmg := float(base_dmg) + float(off_stat) * 1.15
	var crit_rate := clampf(float(tot.get("crit_rate", 5)) + float(passive_bonuses.get("crit_rate", 0)), 0.0, 75.0)
	var crit_mult := (float(tot.get("crit_damage", 150)) + float(passive_bonuses.get("crit_damage", 0))) / 100.0
	if randf() * 100.0 < crit_rate:
		raw_dmg *= crit_mult
	return maxi(int(round(raw_dmg)), 1)


func get_skills() -> Array[SkillData]:
	return _skills


func get_hp() -> int:
	return _hp


func get_max_hp() -> int:
	return _max_hp


func get_remaining_cooldown(skill_id: String) -> float:
	return float(_cooldowns.get(skill_id, 0.0))


func activate_slot(slot_index: int) -> bool:
	if slot_index < 0 or slot_index >= _skills.size():
		return false
	return activate_skill(_skills[slot_index].skill_id)


func _resolve_skill_target(skill: SkillData, origin: Vector3) -> Node3D:
	if _player == null:
		return null
	var target: Node3D = _player.get_locked_combat_target() if _player.has_method("get_locked_combat_target") else null
	if _is_valid_combat_target(target):
		return target
	var selected := _get_selected_target()
	if _is_valid_combat_target(selected):
		if _player.has_method("lock_combat_target"):
			_player.lock_combat_target(selected)
		return selected
	if skill.kind in ["melee", "aoe_melee", "projectile", "multi_projectile", "target_aoe", "nova"]:
		return _find_nearest_alive_monster(origin, maxf(skill.range_dist + 2.0, 5.0))
	return null


func _effective_skill_range(skill: SkillData) -> float:
	match skill.kind:
		"melee":
			return maxf(skill.range_dist, 3.25)
		"aoe_melee":
			return maxf(skill.range_dist, 4.2)
		"nova":
			return maxf(skill.radius, 4.5)
		"target_aoe":
			return maxf(skill.range_dist, 5.0)
		"projectile", "multi_projectile":
			return maxf(skill.range_dist, 6.0)
		"dash":
			return maxf(skill.range_dist, 4.5)
	return skill.range_dist


func _update_queued_skill() -> bool:
	if _queued_skill_id.is_empty():
		return false
	if _player == null or _player.is_dead() or _is_blocking_modal_open() or not _is_valid_combat_target(_queued_skill_target):
		_queued_skill_id = ""
		_queued_skill_target = null
		_stop_auto_attack_movement()
		return false
	var skill := _find_skill(_queued_skill_id)
	if skill == null:
		_queued_skill_id = ""
		_queued_skill_target = null
		_stop_auto_attack_movement()
		return false
	var flat_offset := Vector3(
		_queued_skill_target.global_position.x - _player.global_position.x,
		0.0,
		_queued_skill_target.global_position.z - _player.global_position.z
	)
	_player.face_toward_position(_queued_skill_target.global_position)
	var input := _player.get_player_input()
	if flat_offset.length() > _effective_skill_range(skill):
		if input != null:
			input.set_auto_move_world_dir(flat_offset.normalized())
		return true
	_stop_auto_attack_movement()
	var sid := _queued_skill_id
	_queued_skill_id = ""
	_queued_skill_target = null
	activate_skill(sid)
	return true


func activate_skill(skill_id: String) -> bool:
	var skill := _find_skill(skill_id)
	if skill == null or _player == null or _world == null:
		return false
	if skill.is_passive:
		skill_executed.emit(skill, "%s is a passive skill." % skill.skill_name)
		return false
	if _player.is_dead():
		skill_executed.emit(skill, "Cannot act while dead.")
		return false
	if float(_cooldowns.get(skill_id, 0.0)) > 0.01:
		return false
	if skill.mana_cost > 0 and _player.get_skill_points() < skill.mana_cost:
		skill_executed.emit(skill, "Insufficient Mana (%d needed)." % skill.mana_cost)
		return false

	var origin := _player.global_position
	var locked_target := _resolve_skill_target(skill, origin)
	var forward := _get_player_forward()
	if _is_valid_combat_target(locked_target):
		var flat_to_target := Vector3(
			locked_target.global_position.x - origin.x,
			0.0,
			locked_target.global_position.z - origin.z
		)
		var eff_range := _effective_skill_range(skill)
		if skill.kind in ["melee", "aoe_melee", "projectile", "multi_projectile", "target_aoe", "nova"] and flat_to_target.length() > eff_range:
			_queued_skill_id = skill_id
			_queued_skill_target = locked_target
			_auto_attack_target = null
			_player.face_toward_position(locked_target.global_position)
			var input := _player.get_player_input()
			if input != null:
				input.set_auto_move_world_dir(flat_to_target.normalized())
			return true
		if flat_to_target.length_squared() > 0.0001:
			forward = flat_to_target.normalized()
			_player.set_visual_yaw_immediate(atan2(-forward.x, -forward.z))

	_queued_skill_id = ""
	_queued_skill_target = null
	_stop_auto_attack_movement()

	if skill.mana_cost > 0:
		_player.set_vitals(
			_player.get_hit_points(),
			_player.get_max_hit_points(),
			maxi(_player.get_skill_points() - skill.mana_cost, 0),
			_player.get_max_skill_points()
		)

	_cooldowns[skill_id] = skill.cooldown
	_totals[skill_id] = skill.cooldown
	cooldowns_changed.emit(_cooldowns, _totals)

	_play_skill_animation(skill)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(skill.sfx_id)

	var pres := _player.get_presentation()
	var muzzle := pres.get_weapon_muzzle_position() if pres != null else (origin + Vector3(0.0, 1.05, 0.0))
	var feedback := "%s activated!" % skill.skill_name
	var sync_target := locked_target.global_position if _is_valid_combat_target(locked_target) else (origin + forward * minf(skill.range_dist, 4.0))

	var eff_dmg := _effective_damage(skill)
	if DarkMagicVfxRegistry.is_dark_magic_skill(skill.skill_id):
		if skill.kind in ["target_aoe", "nova", "aoe_melee"]:
			var dark_center := locked_target.global_position if _is_valid_combat_target(locked_target) else (origin + forward * minf(skill.range_dist * 0.5, 4.0))
			DarkMagicVfxRegistry.spawn_dark_area(_world, dark_center, maxf(skill.radius, 2.2), 2.0)
		elif skill.kind in ["projectile", "multi_projectile"]:
			var dark_end := (locked_target.global_position + Vector3(0, 0.8, 0)) if _is_valid_combat_target(locked_target) else (origin + forward * skill.range_dist)
			DarkMagicVfxRegistry.spawn_dark_projectile(_world, muzzle, dark_end, 0.32)
		else:
			DarkMagicVfxRegistry.spawn_dark_ball(_world, origin + forward * 1.4 + Vector3(0, 1.0, 0), 0.9, 1.8)
	match skill.kind:
		"melee", "aoe_melee":
			var is_aoe := skill.kind == "aoe_melee"
			var hit_range := maxf(skill.range_dist, 4.2) if is_aoe else maxf(skill.range_dist, 3.25)
			var hit_angle := maxf(skill.attack_angle_deg, 160.0) if is_aoe else skill.attack_angle_deg
			var target_pos := locked_target.global_position if _is_valid_combat_target(locked_target) else (origin + forward * minf(hit_range, 2.2))
			sync_target = target_pos
			SeahillVfxBridge.play_skill_vfx(_world, skill, origin, target_pos, false, muzzle, _player)
			var hits := _damage_targets_in_cone(origin, forward, hit_range, hit_angle, eff_dmg, skill.accent_color, not is_aoe, locked_target)
			if hits > 0:
				feedback = "%s hit %d target(s) for %d DMG" % [skill.skill_name, hits, eff_dmg]
				_trigger_camera_shake(0.08 if skill.kind == "melee" else 0.14, 0.14)
		"nova":
			var nova_rad := maxf(skill.radius, 4.5)
			SeahillVfxBridge.play_skill_vfx(_world, skill, origin, origin + forward * 1.5, false, muzzle, _player)
			var hits := _damage_targets_in_cone(origin, forward, nova_rad, 360.0, eff_dmg, skill.accent_color, false, locked_target)
			if hits > 0:
				feedback = "%s struck %d target(s) for %d DMG" % [skill.skill_name, hits, eff_dmg]
			_trigger_camera_shake(0.13, 0.16)
		"target_aoe":
			var center := _find_target_point_ahead(origin, forward, skill.range_dist)
			if _is_valid_combat_target(locked_target) and Vector2(locked_target.global_position.x - origin.x, locked_target.global_position.z - origin.z).length() <= _effective_skill_range(skill) + 1.5:
				center = locked_target.global_position
			var aoe_rad := maxf(skill.radius, 4.5)
			sync_target = center
			SeahillVfxBridge.play_skill_vfx(_world, skill, origin, center, false, muzzle, _player)
			var hits := _damage_targets_in_cone(center, forward, aoe_rad, 360.0, eff_dmg, skill.accent_color, false, locked_target)
			if hits > 0:
				feedback = "%s blasted %d target(s) for %d DMG" % [skill.skill_name, hits, eff_dmg]
				_trigger_camera_shake(0.11, 0.14)
		"projectile":
			var ray_res := _trace_projectile_ray(origin, forward, skill.range_dist)
			var hit_pos: Vector3 = ray_res["point"]
			var hit_target: Node3D = ray_res["target"] as Node3D
			var dist_to_hit: float = float(ray_res["dist"])
			if _is_valid_combat_target(locked_target):
				var td := Vector2(locked_target.global_position.x - origin.x, locked_target.global_position.z - origin.z).length()
				if td <= _effective_skill_range(skill) + 2.5:
					hit_target = locked_target
					hit_pos = locked_target.global_position + Vector3(0.0, 0.8, 0.0)
					dist_to_hit = td
			sync_target = hit_pos
			var travel_time := clampf(dist_to_hit / maxf(skill.speed, 10.0), 0.10, 0.45)
			SeahillVfxBridge.play_skill_vfx(_world, skill, origin, hit_pos, false, muzzle, _player, travel_time)
			get_tree().create_timer(travel_time).timeout.connect(func() -> void:
				if not is_inside_tree():
					return
				if hit_target != null and is_instance_valid(hit_target) and hit_target.has_method("is_alive") and hit_target.is_alive() and hit_target.has_method("take_damage"):
					hit_target.take_damage(eff_dmg, skill.accent_color)
					target_damaged.emit(hit_target, eff_dmg)
					if not hit_target.is_alive() and _player != null and _player.has_method("get_locked_combat_target") and _player.get_locked_combat_target() == hit_target:
						_player.clear_combat_target()
					var tname: String = str(hit_target.get("target_name")) if hit_target.get("target_name") != null else String(hit_target.name)
					skill_executed.emit(skill, "%s hit %s for %d DMG" % [skill.skill_name, tname, eff_dmg])
			)
		"multi_projectile":
			for ang in [-14.0, 0.0, 14.0]:
				var dir := forward.rotated(Vector3.UP, deg_to_rad(ang))
				var ray_res := _trace_projectile_ray(origin, dir, skill.range_dist)
				var hit_pos: Vector3 = ray_res["point"]
				var hit_target: Node3D = ray_res["target"] as Node3D
				var dist_to_hit: float = float(ray_res["dist"])
				if is_zero_approx(ang) and _is_valid_combat_target(locked_target):
					var td := Vector2(locked_target.global_position.x - origin.x, locked_target.global_position.z - origin.z).length()
					if td <= _effective_skill_range(skill) + 2.5:
						hit_target = locked_target
						hit_pos = locked_target.global_position + Vector3(0.0, 0.8, 0.0)
						dist_to_hit = td
				var travel_time := clampf(dist_to_hit / maxf(skill.speed, 10.0), 0.08, 0.45)
				SeahillVfxBridge.play_skill_vfx(_world, skill, origin, hit_pos, false)
				get_tree().create_timer(travel_time).timeout.connect(func() -> void:
					if not is_inside_tree():
						return
					if hit_target != null and is_instance_valid(hit_target) and hit_target.has_method("is_alive") and hit_target.is_alive() and hit_target.has_method("take_damage"):
						hit_target.take_damage(eff_dmg, skill.accent_color)
						target_damaged.emit(hit_target, eff_dmg)
				)
		"dash":
			var step_dir := -forward if skill.skill_id == "archer_evasive_step" else forward
			_player.velocity += step_dir * 13.0
			SeahillVfxBridge.play_skill_vfx(_world, skill, origin, origin + forward * 2.2, false)
			if eff_dmg > 0:
				var hits := _damage_targets_in_cone(origin, forward, skill.range_dist, 120.0, eff_dmg, skill.accent_color, true)
				if hits > 0:
					feedback = "%s struck %d target(s) for %d DMG" % [skill.skill_name, hits, eff_dmg]
		"heal":
			if _player.is_dead():
				return false
			var before_hp := _player.get_hit_points()
			var max_p_hp := _player.get_max_hit_points()
			var after_hp := mini(before_hp + skill.heal_amount, max_p_hp)
			_player.set_vitals(after_hp, max_p_hp, _player.get_skill_points(), _player.get_max_skill_points())
			_hp = after_hp
			_max_hp = max_p_hp
			player_hp_changed.emit(_hp, _max_hp)
			SeahillVfxBridge.play_skill_vfx(_world, skill, origin, origin, false)
			_spawn_floating_number(_player.global_position, "+%d HP" % (after_hp - before_hp), Color(0.35, 0.95, 0.45))
			feedback = "%s restored +%d HP (%d/%d)" % [skill.skill_name, after_hp - before_hp, after_hp, max_p_hp]
		"buff":
			_buff_name = skill.skill_name
			_buff_remaining = skill.buff_duration
			buff_changed.emit(_buff_name, _buff_remaining)
			if skill.heal_amount > 0 and not _player.is_dead():
				var b_hp := _player.get_hit_points()
				var mx_hp := _player.get_max_hit_points()
				var a_hp := mini(b_hp + skill.heal_amount, mx_hp)
				_player.set_vitals(a_hp, mx_hp, _player.get_skill_points(), _player.get_max_skill_points())
				_hp = a_hp
				_max_hp = mx_hp
				player_hp_changed.emit(_hp, _max_hp)
			SeahillVfxBridge.play_skill_vfx(_world, skill, origin, origin, false)
			feedback = "%s active for %.1fs" % [skill.skill_name, skill.buff_duration]
		"resurrect":
			SeahillVfxBridge.play_skill_vfx(_world, skill, origin, origin, false)
			feedback = "Select a fallen party member to resurrect."

	var nm := get_node_or_null("/root/NetworkManager")
	if nm != null and nm.has_method("broadcast_skill_vfx"):
		nm.broadcast_skill_vfx(_player.get_network_id(), skill.skill_id, origin, sync_target)

	skill_executed.emit(skill, feedback)
	return true


func _process(delta: float) -> void:
	_basic_attack_cooldown = maxf(_basic_attack_cooldown - delta, 0.0)
	if not _update_queued_skill():
		if _is_valid_combat_target(_auto_attack_target):
			if _player == null or _player.is_dead() or _is_blocking_modal_open():
				_auto_attack_target = null
				_stop_auto_attack_movement()
			else:
				_update_auto_attack()
		else:
			_auto_attack_target = null
			_stop_auto_attack_movement()
	var changed := false
	for sid in _cooldowns.keys():
		var rem := float(_cooldowns[sid])
		if rem > 0.0:
			rem = maxf(rem - delta, 0.0)
			_cooldowns[sid] = rem
			changed = true
	if changed:
		cooldowns_changed.emit(_cooldowns, _totals)

	if _buff_remaining > 0.0:
		_buff_remaining = maxf(_buff_remaining - delta, 0.0)
		if _buff_remaining <= 0.0:
			_buff_name = ""
		buff_changed.emit(_buff_name, _buff_remaining)

	# Passive HP and Mana regeneration while alive.
	if _player != null and is_instance_valid(_player) and not _player.is_dead():
		var st := StatCalculator.compute_stats(_class_id, _player.get_character_level(), {}, _player.get_allocated_primary_stats())
		var tot: Dictionary = st.get("total", {})
		var cur_hp := _player.get_hit_points()
		var mx_hp := _player.get_max_hit_points()
		var cur_sp := _player.get_skill_points()
		var mx_sp := _player.get_max_skill_points()
		var changed_v := false
		if cur_hp < mx_hp:
			_regen_accum_hp += float(tot.get("hp_regen", 1.5)) * delta
			if _regen_accum_hp >= 1.0:
				var add_h := int(_regen_accum_hp)
				_regen_accum_hp -= float(add_h)
				cur_hp = mini(cur_hp + add_h, mx_hp)
				changed_v = true
		if cur_sp < mx_sp:
			_regen_accum_sp += float(tot.get("sp_regen", 3.0)) * delta
			if _regen_accum_sp >= 1.0:
				var add_s := int(_regen_accum_sp)
				_regen_accum_sp -= float(add_s)
				cur_sp = mini(cur_sp + add_s, mx_sp)
				changed_v = true
		if changed_v:
			_player.set_vitals(cur_hp, mx_hp, cur_sp, mx_sp)


func _is_blocking_modal_open() -> bool:
	if get_tree() == null:
		return false
	for node in get_tree().get_nodes_in_group("blocking_ui_modals"):
		if node is Control and (node as Control).visible:
			return true
	return false


func apply_incoming_damage(raw_amount: int, source_type: String = "normal", _source_name: String = "Enemy", quest_mgr: QuestManager = null, death_id: String = "") -> Dictionary:
	if _player == null or _player.is_dead() or raw_amount <= 0:
		return {"ok": false, "damage": 0, "dead": _player != null and _player.is_dead()}
	var st := StatCalculator.compute_stats(_class_id, _player.get_character_level(), {}, _player.get_allocated_primary_stats())
	var def := int(st.get("defense", 0))
	if not _buff_name.is_empty():
		def += 12
	var mitigated := maxi(raw_amount - int(def / 3.0), 1)
	var new_hp := maxi(_player.get_hit_points() - mitigated, 0)
	_player.set_vitals(new_hp, _player.get_max_hit_points(), _player.get_skill_points(), _player.get_max_skill_points())
	_spawn_floating_number(_player.global_position, "-%d" % mitigated, Color(1.0, 0.28, 0.22))

	var xp_lost := 0
	if new_hp <= 0:
		var did := death_id if not death_id.is_empty() else "death_%d" % Time.get_ticks_msec()
		if not _seen_death_ids.has(did):
			_seen_death_ids[did] = true
			if quest_mgr != null:
				var cur_xp := quest_mgr.get_xp()
				var pct := 6 if source_type == "boss" else (4 if source_type == "elite" else 2)
				xp_lost = int((cur_xp * pct) / 100.0)
				if xp_lost > 0:
					quest_mgr._xp = maxi(cur_xp - xp_lost, 0)
					quest_mgr._emit_progression()
			_last_xp_lost = xp_lost
		_player.die(source_type)
	return {"ok": true, "damage": mitigated, "hp": new_hp, "dead": new_hp <= 0, "xp_lost": xp_lost}


func get_last_xp_lost() -> int:
	return _last_xp_lost


func heal_target(target_player: PlayerController, amount: int) -> Dictionary:
	if target_player == null or amount <= 0:
		return {"ok": false, "message": "Invalid target."}
	if target_player.is_dead():
		return {"ok": false, "message": "Cannot heal a dead player. Use Resurrection."}
	var before := target_player.get_hit_points()
	var after := mini(before + amount, target_player.get_max_hit_points())
	target_player.set_vitals(after, target_player.get_max_hit_points(), target_player.get_skill_points(), target_player.get_max_skill_points())
	_spawn_floating_number(target_player.global_position, "+%d HP" % (after - before), Color(0.35, 0.95, 0.45))
	return {"ok": true, "healed": after - before, "hp": after}


func resurrect_party_member(target_player: PlayerController, social_mgr: SocialManager, same_instance: bool = true, request_id: String = "") -> Dictionary:
	if _player == null or _player.is_dead():
		return {"ok": false, "message": "Caster cannot resurrect while dead."}
	if not request_id.is_empty() and _seen_res_ids.has(request_id):
		return {"ok": false, "message": "Duplicate resurrection request."}
	var skill := _find_skill("cleric_resurrection")
	if skill == null:
		return {"ok": false, "message": "Resurrection skill not available."}
	if float(_cooldowns.get("cleric_resurrection", 0.0)) > 0.01:
		return {"ok": false, "message": "Resurrection is on cooldown."}
	if _player.get_skill_points() < skill.mana_cost:
		return {"ok": false, "message": "Insufficient Mana (%d needed)." % skill.mana_cost}
	if target_player == null or target_player == _player:
		return {"ok": false, "message": "Invalid resurrection target."}
	if not target_player.is_dead():
		return {"ok": false, "message": "Target is already alive."}
	if not same_instance:
		return {"ok": false, "message": "Target is in a different dungeon instance."}
	if _player.global_position.distance_to(target_player.global_position) > skill.range_dist:
		return {"ok": false, "message": "Target is out of Resurrection range (max %.0fm)." % skill.range_dist}

	if social_mgr != null:
		var pty := social_mgr.get_party_for_character()
		var members: Array = pty.get("members", [])
		if members.is_empty() or not members.has(target_player.get_network_id()):
			return {"ok": false, "message": "Resurrection only works on party members."}

	if not request_id.is_empty():
		_seen_res_ids[request_id] = true
	_player.set_vitals(_player.get_hit_points(), _player.get_max_hit_points(), _player.get_skill_points() - skill.mana_cost, _player.get_max_skill_points())
	_cooldowns["cleric_resurrection"] = skill.cooldown
	_totals["cleric_resurrection"] = skill.cooldown
	cooldowns_changed.emit(_cooldowns, _totals)

	_play_skill_animation(skill)
	if _world != null:
		CombatVfxDirector._spawn_divine_column(_world, target_player.global_position, Color(1.0, 0.94, 0.52), 1.3)
	target_player.respawn_at(target_player.global_position, 0.50, 0.40)
	_spawn_floating_number(target_player.global_position, "RESURRECTED!", Color(1.0, 0.90, 0.35))
	return {"ok": true, "hp": target_player.get_hit_points(), "sp": target_player.get_skill_points()}


func _spawn_floating_number(pos: Vector3, text_val: String, col: Color) -> void:
	if _world == null or not is_instance_valid(_world):
		return
	var lbl := Label3D.new()
	lbl.text = text_val
	lbl.position = pos + Vector3(0.0, 2.2, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 32
	lbl.outline_size = 6
	lbl.modulate = col
	_world.add_child(lbl)
	var tw := lbl.create_tween().set_parallel(true)
	tw.tween_property(lbl, "position:y", lbl.position.y + 0.9, 0.65)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.chain().tween_callback(lbl.queue_free)


func _get_player_forward() -> Vector3:
	if _player == null:
		return Vector3.FORWARD
	return _player.get_forward_direction()


func _has_line_of_sight(from_pos: Vector3, to_pos: Vector3, target_node: Node) -> bool:
	if _world == null or _world.get_world_3d() == null:
		return true
	var space := _world.get_world_3d().direct_space_state
	if space == null:
		return true
	var query := PhysicsRayQueryParameters3D.create(from_pos, to_pos)
	if _player != null:
		query.exclude = [_player.get_rid()]
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return true
	var collider: Object = hit.get("collider", null)
	return collider == target_node


func _damage_targets_in_cone(
	origin: Vector3,
	forward: Vector3,
	max_range: float,
	angle_deg: float,
	amount: int,
	hit_color: Color,
	check_los: bool,
	guaranteed_target: Node3D = null
) -> int:
	if amount <= 0:
		return 0
	var fwd_flat := Vector2(forward.x, forward.z).normalized()
	var cos_half := -1.0 if angle_deg >= 359.0 else cos(deg_to_rad(angle_deg * 0.5))
	var hit_count := 0
	var eye := origin + Vector3(0.0, 1.0, 0.0)

	var seen_targets: Dictionary = {}
	var candidates: Array = []
	for g in ["practice_targets", "dungeon_monsters"]:
		for node in get_tree().get_nodes_in_group(g):
			if node is Node3D and not seen_targets.has(node.get_instance_id()):
				seen_targets[node.get_instance_id()] = true
				candidates.append(node)
	if guaranteed_target != null and is_instance_valid(guaranteed_target) and not seen_targets.has(guaranteed_target.get_instance_id()):
		candidates.append(guaranteed_target)

	for node in candidates:
		var target := node as Node3D
		if target == null or not target.has_method("is_alive") or not target.has_method("take_damage") or not target.is_alive():
			continue
		var is_guaranteed := target == guaranteed_target
		var delta_flat := Vector2(target.global_position.x - origin.x, target.global_position.z - origin.z)
		var dist := delta_flat.length()
		if dist > max_range + 0.9:
			continue
		if not is_guaranteed and angle_deg < 359.0 and dist > 0.05:
			var dir_flat := delta_flat / dist
			if fwd_flat.dot(dir_flat) < cos_half:
				continue
		if check_los and not is_guaranteed and not _has_line_of_sight(eye, target.global_position + Vector3(0.0, 0.85, 0.0), target):
			continue
		target.take_damage(amount, hit_color)
		target_damaged.emit(target, amount)
		if not target.is_alive() and _player != null and _player.has_method("get_locked_combat_target"):
			if _player.get_locked_combat_target() == target:
				_player.clear_combat_target()
		hit_count += 1
	return hit_count


func _find_target_point_ahead(origin: Vector3, forward: Vector3, max_range: float) -> Vector3:
	var best_pos := origin + forward * minf(max_range * 0.5, 6.0)
	var best_dist := max_range
	var fwd_flat := Vector2(forward.x, forward.z).normalized()
	var cos_half := cos(deg_to_rad(75.0))
	for g in ["practice_targets", "dungeon_monsters"]:
		for node in get_tree().get_nodes_in_group(g):
			var target := node as Node3D
			if target == null or not target.has_method("is_alive") or not target.is_alive():
				continue
			var delta_flat := Vector2(target.global_position.x - origin.x, target.global_position.z - origin.z)
			var d := delta_flat.length()
			if d <= best_dist and d > 0.1:
				if fwd_flat.dot(delta_flat / d) >= cos_half:
					best_dist = d
					best_pos = target.global_position
	return best_pos


func _trace_projectile_ray(origin: Vector3, dir: Vector3, max_range: float) -> Dictionary:
	var flat_dir := Vector3(dir.x, 0.0, dir.z).normalized()
	var start := origin + Vector3(0.0, 1.05, 0.0) + flat_dir * 0.75
	var end := start + flat_dir * max_range

	if _world != null and _world.get_world_3d() != null:
		var space := _world.get_world_3d().direct_space_state
		if space != null:
			var query := PhysicsRayQueryParameters3D.create(start, end)
			if _player != null:
				query.exclude = [_player.get_rid()]
			var hit := space.intersect_ray(query)
			if not hit.is_empty():
				var pos: Vector3 = hit["position"]
				var col := hit.get("collider", null) as Node3D
				var valid_target: Node3D = col if (col != null and col.has_method("is_alive") and col.has_method("take_damage")) else null
				return {"point": Vector3(pos.x, origin.y, pos.z), "dist": start.distance_to(pos), "target": valid_target}

	return {"point": origin + flat_dir * max_range, "dist": max_range, "target": null}


func _find_nearest_alive_monster(origin: Vector3, max_range: float) -> Node3D:
	if not is_inside_tree():
		return null
	var best: Node3D = null
	var best_d := max_range
	for g in ["practice_targets", "dungeon_monsters"]:
		for node in get_tree().get_nodes_in_group(g):
			var target := node as Node3D
			if target == null or not target.has_method("is_alive") or not target.has_method("take_damage") or not target.is_alive():
				continue
			var d := Vector2(target.global_position.x - origin.x, target.global_position.z - origin.z).length()
			if d <= best_d:
				best_d = d
				best = target
	return best


func _play_skill_animation(skill: SkillData) -> void:
	if _player == null:
		return
	var pres := _player.get_presentation()
	if pres != null:
		pres.play_skill_action(skill.animation_name, 0.10, 1.35)


func _trigger_camera_shake(strength: float, duration: float) -> void:
	if _player == null:
		return
	var rig := _player.get_camera_rig()
	if rig != null:
		rig.add_shake(strength, duration)


func _find_skill(skill_id: String) -> SkillData:
	for s in _skills:
		if s.skill_id == skill_id:
			return s
	for ts in _tree_skills:
		if ts.skill_id == skill_id:
			return ts
	return null
