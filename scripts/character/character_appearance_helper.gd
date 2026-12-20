class_name CharacterAppearanceHelper
extends RefCounted

## Applies a backend character dictionary (name, level, class_id, appearance)
## to a live PlayerController instance, swapping its KayKit model variant safely.


static func apply_to_player(player: PlayerController, char_data: Dictionary) -> void:
	if player == null or char_data.is_empty():
		return
	var class_id := str(char_data.get("class_id", "warrior")).to_lower()
	var cdef := ClassCatalog.get_class_def(class_id)
	var app: Dictionary = char_data.get("appearance", {})
	if app.is_empty():
		app = cdef.get("default_appearance", {})

	var variant := str(app.get("model_variant", cdef.get("default_appearance", {}).get("model_variant", "knight")))
	var model_path := ClassCatalog.get_model_path(variant)

	var visual := player.get_node_or_null("Visual") as PlayerPresentation
	if visual != null and ResourceLoader.exists(model_path):
		var old_model := visual.get_node_or_null("Model")
		if old_model != null:
			old_model.name = "OldModel"
			old_model.queue_free()
		var new_scene := load(model_path) as PackedScene
		if new_scene != null:
			var new_model := new_scene.instantiate() as Node3D
			if new_model != null:
				new_model.name = "Model"
				new_model.scale = Vector3.ONE * 0.85
				new_model.rotation.y = PI
				visual.add_child(new_model)
				visual.set("_initialized", false)
				visual.setup()
				_apply_customization(new_model, class_id, app, cdef.get("default_appearance", {}))
				_polish_character_materials(new_model, class_id)

	player.set_character_identity(
		str(char_data.get("name", "Adventurer")),
		maxi(int(char_data.get("level", 1)), 1),
		str(cdef.get("display_name", class_id.capitalize()))
	)


static func _apply_customization(model: Node3D, class_id: String, app: Dictionary, default_app: Dictionary) -> void:
	var skel := model.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	if skel == null:
		return
	var show_head := bool(app.get("show_headgear", default_app.get("show_headgear", true)))
	var show_cape := bool(app.get("show_cape", default_app.get("show_cape", true)))
	var head_attach := skel.find_child("head", true, false)
	if head_attach != null:
		head_attach.visible = show_head
	var chest_attach := skel.find_child("chest", true, false)
	if chest_attach != null:
		chest_attach.visible = show_cape

	var weapon_style := str(app.get("weapon_style", default_app.get("weapon_style", "")))
	var visible_r: Array = []
	var visible_l: Array = []
	match class_id:
		"warrior":
			if weapon_style == "greatsword":
				visible_r = ["2H_Sword"]
			elif weapon_style == "axe_shield":
				visible_r = ["1H_Axe"]
				visible_l = ["Round_Shield", "Barbarian_Round_Shield"]
			else:
				visible_r = ["1H_Sword"]
				visible_l = ["Round_Shield"]
		"mage":
			visible_r = ["1H_Wand"] if weapon_style == "wand_tome" else ["2H_Staff"]
			visible_l = ["Spellbook_open", "Spellbook"] if weapon_style == "wand_tome" else []
		"archer":
			visible_r = ["1H_Crossbow"] if weapon_style == "hand_crossbow" else ["2H_Crossbow"]
		"thief":
			visible_r = ["Knife"]
			visible_l = ["Knife_Offhand"] if weapon_style != "single_dagger" else []
		"cleric":
			visible_r = ["2H_Staff"] if weapon_style == "holy_staff" else ["1H_Wand"]
			visible_l = ["Spellbook_open", "Spellbook"] if weapon_style != "holy_staff" else []

	for slot_pair in [["handslot_r", visible_r], ["handslot_l", visible_l]]:
		var attach := skel.find_child(slot_pair[0], true, false)
		if attach == null:
			continue
		var allowed: Array = slot_pair[1]
		for child in attach.get_children():
			if child is MeshInstance3D:
				child.visible = allowed.has(String(child.name))


static func _polish_character_materials(model: Node3D, class_id: String) -> void:
	var rough := 0.58
	var metal := 0.12
	match class_id:
		"warrior":
			rough = 0.42
			metal = 0.35
		"mage", "cleric":
			rough = 0.68
			metal = 0.08
		"archer", "thief":
			rough = 0.55
			metal = 0.18
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var mat := mi.get_active_material(s)
			if mat is StandardMaterial3D:
				var dup := mat.duplicate() as StandardMaterial3D
				dup.roughness = rough
				dup.metallic = metal
				mi.set_surface_override_material(s, dup)
