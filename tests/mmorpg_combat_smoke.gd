extends SceneTree

class DummyTarget:
	extends Node3D
	var hp: int = 180

	func is_alive() -> bool:
		return hp > 0

	func take_damage(amount: int, _color: Color = Color.WHITE) -> void:
		hp = maxi(hp - amount, 0)


class FakeWorldHud:
	extends Node
	var active_target: Node3D

	func get_active_monster_target() -> Node3D:
		return active_target


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	world.name = "CombatWorld"
	root.add_child(world)
	var player := PlayerController.new()
	player.name = "TestPlayer"
	world.add_child(player)
	await process_frame

	var target := DummyTarget.new()
	target.name = "PracticeTarget"
	target.position = Vector3(0.0, 0.0, -2.0)
	target.add_to_group("practice_targets")
	world.add_child(target)
	var selected_target := DummyTarget.new()
	selected_target.name = "SelectedTarget"
	selected_target.position = Vector3(0.0, 0.0, 2.0)
	selected_target.add_to_group("practice_targets")
	world.add_child(selected_target)
	var hud := FakeWorldHud.new()
	hud.active_target = selected_target
	hud.add_to_group("world_hud")
	root.add_child(hud)

	var combat := SkillController.new()
	combat.name = "SkillController"
	root.add_child(combat)
	combat.setup(player, world, "warrior")
	var starting_hp := selected_target.hp
	player.attack_requested.emit()
	assert(selected_target.hp < starting_hp, "basic attack must damage the selected in-range enemy without an acquired skill")
	assert(target.hp == 180, "basic attack must honor the selected enemy instead of hitting another nearby target")
	var hp_after_first_hit := selected_target.hp
	combat._process(1.0)
	assert(selected_target.hp < hp_after_first_hit, "basic attack must repeat against its active target after the attack delay")
	print("MMORPG_COMBAT_SMOKE_PASS: basic attack, repeat interval, target damage, and learned-skill separation")
	combat.queue_free()
	hud.queue_free()
	world.queue_free()
	await process_frame
	quit(0)
