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
	is_showcase: bool = false,
	muzzle_pos: Vector3 = Vector3.INF,
	caster_node: Node3D = null,
	travel_time: float = -1.0
) -> void:
	if parent == null or not is_instance_valid(parent) or skill == null:
		return
	var muzzle := muzzle_pos if muzzle_pos != Vector3.INF else (origin + Vector3(0.0, 1.05, 0.0))
	CombatVfxDirector.play_skill(parent, skill, origin, muzzle, target_pos, caster_node, travel_time)
	if is_showcase and skill.heal_amount > 0:
		VFX.heal(parent, origin, skill.heal_amount)


static func show_hit_feedback(parent: Node3D, at: Vector3, amount: int, critical: bool = false) -> void:
	if parent != null and is_instance_valid(parent):
		VFX.hit(parent, at, amount, critical)


static func _flat_dir(a: Vector3, b: Vector3) -> Vector3:
	var d := Vector3(b.x - a.x, 0.0, b.z - a.z)
	if d.length_squared() < 0.0001:
		return Vector3.FORWARD
	return d.normalized()
