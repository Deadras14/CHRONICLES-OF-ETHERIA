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

	var gender := str(app.get("appearance_type", "male")).to_lower()
	var resolved := CharacterModelRegistry.resolve(class_id, gender, str(app.get("model_variant", "")))
	var variant := str(resolved.get("variant", "knight"))
	var model_path := str(resolved.get("path", ClassCatalog.get_model_path(variant)))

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
				CharacterModelRegistry.apply_modular_head_if_needed(new_model, resolved)
				_polish_character_materials(new_model, class_id)

	var allocated := {}
	for stat_key in ["str", "agi", "vit", "int", "dex", "luk"]:
		allocated[stat_key] = maxi(0, int(char_data.get("stat_" + stat_key, 5)) - 5)
	player.set_allocated_primary_stats(allocated)
	player.set_character_identity(
		str(char_data.get("name", "Adventurer")),
		maxi(int(char_data.get("level", 1)), 1),
		str(cdef.get("display_name", class_id.capitalize()))
	)


static func _apply_customization(model: Node3D, class_id: String, app: Dictionary, default_app: Dictionary) -> void:
	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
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
	var rim_col := Color(0.0, 0.0, 0.0)
	var rim_energy := 0.0
	match class_id:
		"warrior":
			rough = 0.40
			metal = 0.38
			rim_col = Color(0.95, 0.78, 0.40)
			rim_energy = 0.10
		"mage":
			rough = 0.66
			metal = 0.10
			rim_col = Color(0.38, 0.65, 1.0)
			rim_energy = 0.14
		"cleric":
			rough = 0.64
			metal = 0.16
			rim_col = Color(1.0, 0.90, 0.52)
			rim_energy = 0.14
		"archer":
			rough = 0.54
			metal = 0.18
			rim_col = Color(0.36, 0.78, 0.48)
			rim_energy = 0.08
		"thief":
			rough = 0.50
			metal = 0.22
			rim_col = Color(0.58, 0.40, 0.92)
			rim_energy = 0.10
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
				if rim_energy > 0.0:
					dup.emission_enabled = true
					dup.emission = rim_col
					dup.emission_energy_multiplier = rim_energy
				mi.set_surface_override_material(s, dup)
