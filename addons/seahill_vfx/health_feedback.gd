extends Node
## Optional bridge for actors that emit hp_changed(current, maximum).
## Set initial values before adding this node to an actor. No gameplay changes.
const VFX = preload("res://addons/seahill_vfx/vfx.gd")
var current_hp := 0
var maximum_hp := 0
var effect_parent: Node
var _actor: Node3D

func configure(actor: Node3D, parent_for_effects: Node, initial_hp: int, max_hp: int) -> void:
	_actor = actor
	effect_parent = parent_for_effects
	current_hp = initial_hp
	maximum_hp = max_hp
	if not actor.hp_changed.is_connected(_on_hp_changed):
		actor.hp_changed.connect(_on_hp_changed)

func _on_hp_changed(current: int, maximum: int) -> void:
	var delta := current - current_hp
	current_hp = current
	maximum_hp = maximum
	if not is_instance_valid(_actor) or not is_instance_valid(effect_parent): return
	if delta < 0:
		VFX.hit(effect_parent, _actor.global_position, -delta)
	elif delta > 0:
		VFX.heal(effect_parent, _actor.global_position, delta)
