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
	if _player != null and not _player.attack_requested.is_connected(_on_player_attack_requested):
		_player.attack_requested.connect(_on_player_attack_requested)
	player_hp_changed.emit(_hp, _max_hp)
	cooldowns_changed.emit(_cooldowns, _totals)
	return _skills


func _on_player_attack_requested() -> void:
	activate_slot(0)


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
	var pres := _player.get_presentation()
	var muzzle := pres.get_weapon_muzzle_position() if pres != null else (origin + Vector3(0.0, 1.05, 0.0))
	var forward := _get_player_forward()
	var feedback := "%s activated!" % skill.skill_name
	var sync_target := origin + forward * minf(skill.range_dist, 4.0)

	match skill.kind:
		"melee", "aoe_melee":
			var target_pos := origin + forward * minf(skill.range_dist, 1.8)
			sync_target = target_pos
			SeahillVfxBridge.play_skill_vfx(_world, skill, origin, target_pos, false, muzzle, _player)
			var hits := _damage_targets_in_cone(origin, forward, skill.range_dist, skill.attack_angle_deg, skill.damage, skill.accent_color, true)
			if hits > 0:
				feedback = "%s hit %d target(s) for %d DMG" % [skill.skill_name, hits, skill.damage]
				_trigger_camera_shake(0.08 if skill.kind == "melee" else 0.14, 0.14)
		"nova":
			SeahillVfxBridge.play_skill_vfx(_world, skill, origin, origin + forward * 1.5, false, muzzle, _player)
			var hits := _damage_targets_in_cone(origin, forward, skill.radius, 360.0, skill.damage, skill.accent_color, true)
			if hits > 0:
				feedback = "%s struck %d target(s) for %d DMG" % [skill.skill_name, hits, skill.damage]
			_trigger_camera_shake(0.13, 0.16)
		"target_aoe":
			var center := _find_target_point_ahead(origin, forward, skill.range_dist)
			sync_target = center
			SeahillVfxBridge.play_skill_vfx(_world, skill, origin, center, false, muzzle, _player)
			var hits := _damage_targets_in_cone(center, forward, skill.radius, 360.0, skill.damage, skill.accent_color, false)
			if hits > 0:
				feedback = "%s blasted %d target(s) for %d DMG" % [skill.skill_name, hits, skill.damage]
				_trigger_camera_shake(0.11, 0.14)
		"projectile":
			var ray_res := _trace_projectile_ray(origin, forward, skill.range_dist)
			var hit_pos: Vector3 = ray_res["point"]
			sync_target = hit_pos
			var hit_target: PracticeTarget = ray_res["target"] as PracticeTarget
			var travel_time := clampf(float(ray_res["dist"]) / maxf(skill.speed, 10.0), 0.10, 0.45)
			SeahillVfxBridge.play_skill_vfx(_world, skill, origin, hit_pos, false, muzzle, _player, travel_time)
			get_tree().create_timer(travel_time).timeout.connect(func() -> void:
				if not is_inside_tree():
					return
				if hit_target != null and is_instance_valid(hit_target) and hit_target.is_alive():
					hit_target.take_damage(skill.damage, skill.accent_color)
					target_damaged.emit(hit_target, skill.damage)
					skill_executed.emit(skill, "%s hit %s for %d DMG" % [skill.skill_name, hit_target.target_name, skill.damage])
			)
		"multi_projectile":
			for ang in [-14.0, 0.0, 14.0]:
				var dir := forward.rotated(Vector3.UP, deg_to_rad(ang))
				var ray_res := _trace_projectile_ray(origin, dir, skill.range_dist)
				var hit_pos: Vector3 = ray_res["point"]
				var hit_target: PracticeTarget = ray_res["target"] as PracticeTarget
				var travel_time := clampf(float(ray_res["dist"]) / maxf(skill.speed, 10.0), 0.08, 0.45)
				SeahillVfxBridge.play_skill_vfx(_world, skill, origin, hit_pos, false)
				get_tree().create_timer(travel_time).timeout.connect(func() -> void:
					if not is_inside_tree():
						return
					if hit_target != null and is_instance_valid(hit_target) and hit_target.is_alive():
						hit_target.take_damage(skill.damage, skill.accent_color)
						target_damaged.emit(hit_target, skill.damage)
				)
		"dash":
			var step_dir := -forward if skill.skill_id == "archer_evasive_step" else forward
			_player.velocity += step_dir * 13.0
			SeahillVfxBridge.play_skill_vfx(_world, skill, origin, origin + forward * 2.2, false)
			if skill.damage > 0:
				var hits := _damage_targets_in_cone(origin, forward, skill.range_dist, 120.0, skill.damage, skill.accent_color, true)
				if hits > 0:
					feedback = "%s struck %d target(s) for %d DMG" % [skill.skill_name, hits, skill.damage]
		"heal":
			var before := _hp
			_hp = mini(_hp + skill.heal_amount, _max_hp)
			player_hp_changed.emit(_hp, _max_hp)
			SeahillVfxBridge.play_skill_vfx(_world, skill, origin, origin, false)
			feedback = "%s restored +%d HP (%d/%d)" % [skill.skill_name, _hp - before, _hp, _max_hp]
		"buff":
			_buff_name = skill.skill_name
			_buff_remaining = skill.buff_duration
			buff_changed.emit(_buff_name, _buff_remaining)
			if skill.heal_amount > 0:
				_hp = mini(_hp + skill.heal_amount, _max_hp)
				player_hp_changed.emit(_hp, _max_hp)
			SeahillVfxBridge.play_skill_vfx(_world, skill, origin, origin, false)
			feedback = "%s active for %.1fs" % [skill.skill_name, skill.buff_duration]

	var nm := get_node_or_null("/root/NetworkManager")
	if nm != null and nm.has_method("broadcast_skill_vfx"):
		nm.broadcast_skill_vfx(_player.get_network_id(), skill.skill_id, origin, sync_target)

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
	check_los: bool
) -> int:
	if amount <= 0:
		return 0
	var fwd_flat := Vector2(forward.x, forward.z).normalized()
	var cos_half := -1.0 if angle_deg >= 359.0 else cos(deg_to_rad(angle_deg * 0.5))
	var hit_count := 0
	var eye := origin + Vector3(0.0, 1.0, 0.0)

	for node in get_tree().get_nodes_in_group("practice_targets"):
		var target := node as PracticeTarget
		if target == null or not target.is_alive():
			continue
		var delta_flat := Vector2(target.global_position.x - origin.x, target.global_position.z - origin.z)
		var dist := delta_flat.length()
		if dist > max_range + 0.7:
			continue
		if angle_deg < 359.0 and dist > 0.05:
			var dir_flat := delta_flat / dist
			if fwd_flat.dot(dir_flat) < cos_half:
				continue
		if check_los and not _has_line_of_sight(eye, target.global_position + Vector3(0.0, 0.85, 0.0), target):
			continue
		target.take_damage(amount, hit_color)
		target_damaged.emit(target, amount)
		hit_count += 1
	return hit_count


func _find_target_point_ahead(origin: Vector3, forward: Vector3, max_range: float) -> Vector3:
	var best_pos := origin + forward * minf(max_range * 0.5, 6.0)
	var best_dist := max_range
	var fwd_flat := Vector2(forward.x, forward.z).normalized()
	var cos_half := cos(deg_to_rad(60.0))
	var eye := origin + Vector3(0.0, 1.0, 0.0)
	for node in get_tree().get_nodes_in_group("practice_targets"):
		var target := node as PracticeTarget
		if target == null or not target.is_alive():
			continue
		var delta_flat := Vector2(target.global_position.x - origin.x, target.global_position.z - origin.z)
		var d := delta_flat.length()
		if d <= best_dist and d > 0.1:
			if fwd_flat.dot(delta_flat / d) >= cos_half and _has_line_of_sight(eye, target.global_position + Vector3(0.0, 0.85, 0.0), target):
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
				var col := hit.get("collider", null) as PracticeTarget
				return {"point": Vector3(pos.x, origin.y, pos.z), "dist": start.distance_to(pos), "target": col}

	return {"point": origin + flat_dir * max_range, "dist": max_range, "target": null}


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
	return null
