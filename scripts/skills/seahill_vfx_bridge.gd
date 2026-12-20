class_name SeahillVfxBridge
extends RefCounted

## Integration layer between Chronicles of Etheria's class skills/showcase
## and the CC0 Seahill VFX Godot 4 addon (res://addons/seahill_vfx/).

const VFX := preload("res://addons/seahill_vfx/vfx.gd")
const FX := preload("res://addons/seahill_vfx/seahill_effects_vfx.gd")
const Spells := preload("res://addons/seahill_vfx/spell_presets.gd")


static func play_class_intro(parent: Node3D, class_id: String, origin: Vector3) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var target := origin + Vector3(0.0, 0.0, 0.5)
	match class_id.to_lower():
		"warrior":
			Spells.play(parent, "shield", origin, target, 1.5, true, "paladin")
		"mage":
			Spells.play(parent, "mage_armor", origin, target, 1.5, true, "wizard")
		"archer":
			Spells.play(parent, "hunters_mark", origin, target, 1.5, true, "ranger")
		"thief":
			FX.cast_cue(parent, origin + Vector3.UP * 0.9, "warlock", Color(0.62, 0.28, 0.98))
		"cleric":
			Spells.play(parent, "bless", origin, target, 1.6, true, "cleric")


static func play_skill_vfx(
	parent: Node3D,
	skill: SkillData,
	origin: Vector3,
	target_pos: Vector3,
	is_showcase: bool = false
) -> void:
	if parent == null or not is_instance_valid(parent) or skill == null:
		return

	match skill.skill_id:
		# WARRIOR
		"warrior_basic":
			var fwd := _flat_dir(origin, target_pos)
			SkillVfxFactory.spawn_slash_arc(parent, origin, fwd, skill.accent_color, skill.radius)
			if not is_showcase:
				VFX.hit(parent, target_pos, skill.damage, false)
		"warrior_power_strike":
			Spells.play(parent, "divine_smite", origin, target_pos, 2.2, true, "paladin")
		"warrior_whirlwind":
			var fwd := _flat_dir(origin, target_pos)
			SkillVfxFactory.spawn_slash_arc(parent, origin, fwd, skill.accent_color, skill.radius)
			Spells.play(parent, "thunderwave", origin, target_pos, 2.4, true, "paladin")
		"warrior_shield_guard":
			Spells.play(parent, "shield", origin, origin + Vector3(0.0, 0.0, 0.4), 1.8, true, "paladin")

		# MAGE
		"mage_bolt":
			Spells.play(parent, "magic_missile", origin, target_pos, 1.6, true, "wizard")
		"mage_fireball":
			Spells.play(parent, "fireball", origin, target_pos, 2.4 if is_showcase else 3.0, true, "wizard")
		"mage_arcane_burst":
			Spells.play(parent, "faerie_fire", origin, target_pos, 2.2 if is_showcase else 3.0, true, "wizard")
		"mage_frost_nova":
			Spells.play(parent, "ray_of_frost", origin, target_pos, 2.2, true, "wizard")
			VFX.ground_burst(parent, origin, 2.4 if is_showcase else 3.6, Color(0.32, 0.90, 1.0))

		# ARCHER
		"archer_quick_shot":
			FX.projectile(parent, origin + Vector3.UP * 1.15, target_pos + Vector3.UP * 1.0, "arrow", 0.24)
		"archer_piercing_arrow":
			Spells.play(parent, "hunters_mark", origin, target_pos, 1.6, true, "ranger")
			FX.projectile(parent, origin + Vector3.UP * 1.15, target_pos + Vector3.UP * 1.0, "arrow", 0.20)
		"archer_multi_shot":
			var base_dir := _flat_dir(origin, target_pos)
			var dist := maxf(origin.distance_to(target_pos), 3.0)
			for ang in [-14.0, 0.0, 14.0]:
				var dir := base_dir.rotated(Vector3.UP, deg_to_rad(ang))
				FX.projectile(parent, origin + Vector3.UP * 1.15, origin + dir * dist + Vector3.UP * 1.0, "arrow", 0.24)
		"archer_evasive_step":
			FX.cast_cue(parent, origin + Vector3.UP * 0.9, "ranger", Color(0.28, 0.92, 0.56))
			VFX.ground_burst(parent, origin, 1.8, Color(0.32, 0.92, 0.58))

		# THIEF
		"thief_dagger_strike":
			var fwd := _flat_dir(origin, target_pos)
			SkillVfxFactory.spawn_slash_arc(parent, origin, fwd, skill.accent_color, skill.radius)
			Spells.play(parent, "chill_touch", origin, target_pos, 1.5, true, "warlock")
		"thief_shadow_dash":
			Spells.play(parent, "vicious_mockery", origin, target_pos, 1.6, true, "warlock")
		"thief_double_slash":
			var fwd := _flat_dir(origin, target_pos)
			SkillVfxFactory.spawn_slash_arc(parent, origin, fwd, skill.accent_color, skill.radius)
			Spells.play(parent, "chill_touch", origin, target_pos, 1.8, true, "warlock")
		"thief_smoke_veil":
			FX.cast_cue(parent, origin + Vector3.UP * 0.9, "warlock", Color(0.58, 0.28, 0.96))
			SkillVfxFactory.spawn_buff_aura(parent, origin, skill.accent_color, skill.secondary_color, 1.4, true)

		# CLERIC
		"cleric_heal":
			Spells.play(parent, "cure_wounds", origin, origin + Vector3(0.0, 0.0, 0.3), 1.8, true, "cleric")
			VFX.heal(parent, origin, skill.heal_amount)
		"cleric_divine_light":
			Spells.play(parent, "guiding_bolt", origin, target_pos, 2.0, true, "cleric")
		"cleric_holy_protection":
			Spells.play(parent, "shield_of_faith", origin, origin + Vector3(0.0, 0.0, 0.3), 2.0, true, "cleric")
		"cleric_blessing":
			Spells.play(parent, "bless", origin, origin + Vector3(0.0, 0.0, 0.3), 2.0, true, "cleric")
			if skill.heal_amount > 0:
				VFX.heal(parent, origin, skill.heal_amount)


static func show_hit_feedback(parent: Node3D, at: Vector3, amount: int, critical: bool = false) -> void:
	if parent != null and is_instance_valid(parent):
		VFX.hit(parent, at, amount, critical)


static func _flat_dir(a: Vector3, b: Vector3) -> Vector3:
	var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
	if d.length_squared() < 0.0001:
		return Vector3.FORWARD
	return d.normalized()
