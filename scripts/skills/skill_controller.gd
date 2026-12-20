class_name SkillController
extends Node

## Executes class-specific practice skills in the Class Trial Arena,
## enforcing cooldowns, playing character animations, spawning 3D VFX/projectiles,
## applying damage to PracticeTargets, and handling healing/buffs.

signal skill_executed(skill: SkillData, feedback_text: String)
signal cooldowns_changed(remaining: Dictionary, totals: Dictionary)
signal player_hp_changed(current_hp: int, max_hp: int)
signal buff_changed(buff_name: String, remaining_sec: float)
signal target_damaged(target: PracticeTarget, amount: int)

var _player: PlayerController
var _world: Node3D
var _class_id: String = "warrior"
var _skills: Array[SkillData] = []
var _cooldowns: Dictionary = {}
var _totals: Dictionary = {}
var _hp: int = 100
var _max_hp: int = 100
var _buff_name: String = ""
var _buff_remaining: float = 0.0
var _anim_lock_token: int = 0


func setup(player: PlayerController, world: Node3D, class_id: String) -> Array[SkillData]:
	_player = player
	_world = world
	_class_id = class_id.to_lower()
	_skills = ClassSkillRegistry.get_skills_for_class(_class_id)
	_cooldowns.clear()
	_totals.clear()
	for s in _skills:
		_cooldowns[s.skill_id] = 0.0
		_totals[s.skill_id] = s.cooldown
	# Start at 75/100 HP in practice arena so Cleric Heal immediately shows a real visible HP increase
	_max_hp = 100
	_hp = 75 if _class_id == "cleric" else 100
	player_hp_changed.emit(_hp, _max_hp)
	cooldowns_changed.emit(_cooldowns, _totals)
	return _skills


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


func activate_skill(skill_id: String) -> bool:
	var skill := _find_skill(skill_id)
	if skill == null or _player == null or _world == null:
		return false
	if float(_cooldowns.get(skill_id, 0.0)) > 0.01:
		return false

	_cooldowns[skill_id] = skill.cooldown
	_totals[skill_id] = skill.cooldown
	cooldowns_changed.emit(_cooldowns, _totals)

	_play_skill_animation(skill)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx(skill.sfx_id)

	var origin := _player.global_position
	var forward := _get_player_forward()
	var is_arrow := _class_id == "archer"
	var feedback := "%s activated!" % skill.skill_name

	match skill.kind:
		"melee", "aoe_melee":
			SkillVfxFactory.spawn_slash_arc(_world, origin, forward, skill.accent_color, skill.radius)
			SkillVfxFactory.spawn_ground_impact(_world, origin + forward * 1.4, skill.accent_color, skill.secondary_color, skill.radius * 0.8)
			var hits := _damage_targets_in_range(origin + forward * 1.2, skill.radius, skill.damage, skill.accent_color)
			if hits > 0:
				feedback = "%s hit %d target(s) for %d DMG" % [skill.skill_name, hits, skill.damage]
		"nova":
			SkillVfxFactory.spawn_ground_impact(_world, origin, skill.accent_color, skill.secondary_color, skill.radius)
			var hits := _damage_targets_in_range(origin, skill.radius, skill.damage, skill.accent_color)
			if hits > 0:
				feedback = "%s struck %d target(s) for %d DMG" % [skill.skill_name, hits, skill.damage]
		"target_aoe":
			var center := _find_target_point_ahead(origin, forward, skill.range_dist)
			SkillVfxFactory.spawn_ground_impact(_world, center, skill.accent_color, skill.secondary_color, skill.radius)
			var hits := _damage_targets_in_range(center, skill.radius, skill.damage, skill.accent_color)
			if hits > 0:
				feedback = "%s blasted %d target(s) for %d DMG" % [skill.skill_name, hits, skill.damage]
		"projectile":
			var spawn_pos := origin + Vector3(0.0, 1.1, 0.0) + forward * 0.7
			var target_dist := _get_ray_hit_distance(origin, forward, skill.range_dist)
			SkillVfxFactory.spawn_projectile(_world, spawn_pos, forward, skill.accent_color, skill.secondary_color, skill.speed, target_dist, is_arrow, func(hit_pos: Vector3) -> void:
				var hits := _damage_targets_in_range(hit_pos - Vector3(0.0, 1.0, 0.0), maxf(skill.radius, 1.6), skill.damage, skill.accent_color)
				if hits > 0:
					skill_executed.emit(skill, "%s hit %d target(s) for %d DMG" % [skill.skill_name, hits, skill.damage])
			)
		"multi_projectile":
			var spawn_pos := origin + Vector3(0.0, 1.1, 0.0)
			for ang in [-14.0, 0.0, 14.0]:
				var dir := forward.rotated(Vector3.UP, deg_to_rad(ang))
				var dist := _get_ray_hit_distance(origin, dir, skill.range_dist)
				SkillVfxFactory.spawn_projectile(_world, spawn_pos + dir * 0.7, dir, skill.accent_color, skill.secondary_color, skill.speed, dist, is_arrow, func(hit_pos: Vector3) -> void:
					_damage_targets_in_range(hit_pos - Vector3(0.0, 1.0, 0.0), 1.6, skill.damage, skill.accent_color)
				)
		"dash":
			var step_dir := -forward if skill.skill_id == "archer_evasive_step" else forward
			_player.velocity += step_dir * 13.0
			SkillVfxFactory.spawn_buff_aura(_world, origin, skill.accent_color, skill.secondary_color, 0.8, false)
			if skill.damage > 0:
				var hits := _damage_targets_in_range(origin + forward * 2.0, skill.radius + 1.0, skill.damage, skill.accent_color)
				if hits > 0:
					feedback = "%s struck %d target(s) for %d DMG" % [skill.skill_name, hits, skill.damage]
		"heal":
			var before := _hp
			_hp = mini(_hp + skill.heal_amount, _max_hp)
			player_hp_changed.emit(_hp, _max_hp)
			SkillVfxFactory.spawn_buff_aura(_world, origin, skill.accent_color, skill.secondary_color, 1.4, false)
			feedback = "%s restored +%d HP (%d/%d)" % [skill.skill_name, _hp - before, _hp, _max_hp]
		"buff":
			_buff_name = skill.skill_name
			_buff_remaining = skill.buff_duration
			buff_changed.emit(_buff_name, _buff_remaining)
			if skill.heal_amount > 0:
				_hp = mini(_hp + skill.heal_amount, _max_hp)
				player_hp_changed.emit(_hp, _max_hp)
			SkillVfxFactory.spawn_buff_aura(_world, origin, skill.accent_color, skill.secondary_color, 1.6, skill.skill_id == "thief_smoke_veil")
			feedback = "%s active for %.1fs" % [skill.skill_name, skill.buff_duration]

	skill_executed.emit(skill, feedback)
	return true


func _process(delta: float) -> void:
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


func _get_player_forward() -> Vector3:
	if _player == null:
		return Vector3.FORWARD
	var yaw := _player.get_visual_yaw()
	return Vector3(sin(yaw), 0.0, cos(yaw)).normalized()


func _damage_targets_in_range(center: Vector3, radius: float, amount: int, hit_color: Color) -> int:
	if amount <= 0:
		return 0
	var hit_count := 0
	for node in get_tree().get_nodes_in_group("practice_targets"):
		var target := node as PracticeTarget
		if target == null or not target.is_alive():
			continue
		var flat_a := Vector2(center.x, center.z)
		var flat_b := Vector2(target.global_position.x, target.global_position.z)
		if flat_a.distance_to(flat_b) <= radius + 0.7:
			target.take_damage(amount, hit_color)
			target_damaged.emit(target, amount)
			hit_count += 1
	return hit_count


func _find_target_point_ahead(origin: Vector3, forward: Vector3, max_range: float) -> Vector3:
	var best_pos := origin + forward * minf(max_range * 0.5, 6.0)
	var best_dist := max_range
	for node in get_tree().get_nodes_in_group("practice_targets"):
		var target := node as PracticeTarget
		if target == null or not target.is_alive():
			continue
		var d := origin.distance_to(target.global_position)
		if d <= best_dist:
			best_dist = d
			best_pos = target.global_position
	return best_pos


func _get_ray_hit_distance(origin: Vector3, dir: Vector3, max_range: float) -> float:
	var best := max_range
	for node in get_tree().get_nodes_in_group("practice_targets"):
		var target := node as PracticeTarget
		if target == null or not target.is_alive():
			continue
		var to_t := target.global_position - origin
		to_t.y = 0.0
		var proj := to_t.dot(Vector3(dir.x, 0.0, dir.z).normalized())
		if proj > 0.5 and proj < best:
			var perp := (to_t - Vector3(dir.x, 0.0, dir.z).normalized() * proj).length()
			if perp <= 1.35:
				best = proj
	return best


func _play_skill_animation(skill: SkillData) -> void:
	if _player == null:
		return
	var visual := _player.get_node_or_null("Visual")
	var model := visual.get_node_or_null("Model") if visual != null else null
	var anim_player := model.get_node_or_null("AnimationPlayer") as AnimationPlayer if model != null else null
	if anim_player == null or not anim_player.has_animation(skill.animation_name):
		return
	var anim := anim_player.get_animation(skill.animation_name)
	var dur := 0.85
	if anim != null:
		anim.loop_mode = Animation.LOOP_NONE
		dur = clampf(anim.length, 0.45, 1.35)
	var tree := model.get_node_or_null("AnimationTree") as AnimationTree
	if tree == null and visual != null:
		tree = visual.get_node_or_null("AnimationTree") as AnimationTree
	if tree != null:
		tree.active = false
	anim_player.play(skill.animation_name, 0.1)
	_anim_lock_token += 1
	var token := _anim_lock_token
	get_tree().create_timer(dur).timeout.connect(_on_skill_anim_finished.bind(token))


func _on_skill_anim_finished(token: int) -> void:
	if token != _anim_lock_token or _player == null or not is_instance_valid(_player):
		return
	var visual := _player.get_node_or_null("Visual")
	if visual == null:
		return
	var tree := visual.get_node_or_null("AnimationTree") as AnimationTree
	if tree != null:
		tree.active = true


func _find_skill(skill_id: String) -> SkillData:
	for s in _skills:
		if s.skill_id == skill_id:
			return s
	return null
