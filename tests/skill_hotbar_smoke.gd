extends SceneTree

const STARTER_SKILLS := {
	"warrior": "warrior_basic",
	"mage": "mage_bolt",
	"archer": "archer_quick_shot",
	"thief": "thief_dagger_strike",
	"cleric": "cleric_heal",
}

class TestTarget extends StaticBody3D:
	var hp: int = 1000

	func _ready() -> void:
		add_to_group("dungeon_monsters")
		collision_layer = 1
		var shape_node := CollisionShape3D.new()
		var shape := SphereShape3D.new()
		shape.radius = 0.6
		shape_node.shape = shape
		shape_node.position.y = 1.0
		add_child(shape_node)

	func is_alive() -> bool:
		return hp > 0

	func take_damage(amount: int, _color: Color = Color.WHITE) -> void:
		hp -= amount


func _unlock_skill(manager: SkillTreeManager, class_id: String, skill: SkillData, depth: int = 0) -> bool:
	if manager.get_rank(skill.skill_id) > 0:
		return true
	if depth > 20:
		return false
	if not skill.prereq_skill_id.is_empty():
		for prereq in SkillTreeCatalog.get_tree_for_class(class_id):
			if prereq.skill_id == skill.prereq_skill_id:
				if not _unlock_skill(manager, class_id, prereq, depth + 1):
					return false
				break
	return bool(manager.upgrade_skill(skill.skill_id).get("ok", false))


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	for class_id in STARTER_SKILLS:
		var manager := SkillTreeManager.new()
		root.add_child(manager)
		manager.setup(class_id, 100)
		var starter_id := str(STARTER_SKILLS[class_id])
		assert(manager.get_rank(starter_id) == 1, "%s starter skill did not unlock" % class_id)
		var active := manager.get_unlocked_active_skills(6)
		assert(not active.is_empty(), "%s hotbar has no active skills" % class_id)
		var starter_found := false
		for skill in active:
			starter_found = starter_found or skill.skill_id == starter_id
		assert(starter_found, "%s starter skill is missing from hotbar" % class_id)
		assert(active.size() == 1, "%s hotbar shows skills that were not learned" % class_id)
		manager.queue_free()

	var arena := Node3D.new()
	root.add_child(arena)
	var player := (load("res://scenes/player/player.tscn") as PackedScene).instantiate() as PlayerController
	arena.add_child(player)
	var enemy := TestTarget.new()
	arena.add_child(enemy)
	await physics_frame
	var controller := SkillController.new()
	arena.add_child(controller)
	for class_id in STARTER_SKILLS:
		var setup_mgr := SkillTreeManager.new()
		arena.add_child(setup_mgr)
		setup_mgr.setup(class_id, 100)
		var damaging_skill: SkillData
		for skill in SkillTreeCatalog.get_tree_for_class(class_id):
			if skill.damage > 0 and _unlock_skill(setup_mgr, class_id, skill):
				damaging_skill = skill
				break
		controller.setup(player, arena, class_id)
		controller.set_skill_tree_manager(setup_mgr)
		var active := setup_mgr.get_unlocked_active_skills(6)
		if damaging_skill != null:
			assert(active.has(damaging_skill), "%s acquired active skill did not appear" % class_id)
			enemy.hp = 1000
			enemy.global_position = player.global_position + player.get_forward_direction() * 2.4
			assert(controller.get_skills().has(damaging_skill), "%s hotbar did not refresh after skill upgrade" % class_id)
			assert(controller.activate_skill(damaging_skill.skill_id), "%s skill failed to activate" % class_id)
			await create_timer(0.65).timeout
			assert(enemy.hp < 1000, "%s skill did not damage a monster" % class_id)
		setup_mgr.queue_free()
	print("SKILL_HOTBAR_SMOKE_PASS: learned skills appear and acquired damage skills work")
	quit(0)
