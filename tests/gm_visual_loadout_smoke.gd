extends SceneTree

func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var player_scene := load("res://scenes/player/player.tscn") as PackedScene
	assert(player_scene != null, "player scene is missing")
	var player := player_scene.instantiate() as PlayerController
	root.add_child(player)
	CharacterAppearanceHelper.apply_to_player(player, {"name": "Founder", "class_id": "mage", "level": 100})
	await process_frame

	var inv := InventoryManager.new()
	root.add_child(inv)
	inv.setup({
		"class_id": "mage", "level": 100, "account_role": "game_master",
		"inventory_items": [{"slot_index": 15, "item_id": "cosmetic_devil_wings", "quantity": 1}],
	}, player)
	assert(inv.capacity == 64, "GM inventory did not load the backend capacity")
	assert(str(inv.get_slot(15).get("item_id", "")) == "cosmetic_devil_wings", "Devil Wings bag item did not load")
	assert(inv.apply_gm_legendary_loadout("game_master"), "GM equipment did not apply")
	var equipped := inv.get_equipped()
	for slot in ["main_hand", "off_hand", "head", "chest", "legs", "hands", "feet", "belt", "cape", "necklace", "ring_1", "ring_2"]:
		assert(equipped.has(slot), "missing equipped slot %s" % slot)
		assert(int(equipped[slot].get("enhancement_level", 0)) == 10, "%s is not +10" % slot)

	var model := player.get_node("Visual/Model") as Node3D
	var skeleton := EquipmentAppearanceManager._find_skeleton(model)
	assert(skeleton != null, "character skeleton is missing")
	var right_hand := skeleton.find_child("handslot_r", true, false)
	var staff_mesh := right_hand.find_child("2H_Staff", true, false) as MeshInstance3D if right_hand != null else null
	assert(staff_mesh != null and staff_mesh.visible, "equipped legendary staff mesh is not visible")
	var left_hand := skeleton.find_child("handslot_l", true, false)
	var book_mesh := left_hand.find_child("Spellbook_open", true, false) as MeshInstance3D if left_hand != null else null
	assert(book_mesh != null and book_mesh.visible, "equipped legendary grimoire mesh is not visible")
	var report := EquipmentAppearanceManager.apply_equipped_appearance(model, equipped)
	for slot in ["head", "chest", "hands", "feet"]:
		assert(report["attached_slots"].has(slot), "equipped %s has no visible armor attachment" % slot)
	assert(report["enhanced_vfx_slots"].size() >= 6, "Legendary +10 glow effects did not attach")

	var presentation := player.get_node("Visual") as PlayerPresentation
	assert(presentation.equip_cosmetic_wings(), "Devil Wings asset did not equip")
	assert(presentation.find_child("EquippedCosmeticWings", true, false) != null, "Devil Wings are not visible under the character rig")
	print("GM_VISUAL_LOADOUT_PASS: 12 +10 slots, armor glow, and wings attached")
	quit(0)
