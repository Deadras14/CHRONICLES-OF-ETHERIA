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

	player.set_character_identity(
		str(char_data.get("name", "Adventurer")),
		maxi(int(char_data.get("level", 1)), 1),
		str(cdef.get("display_name", class_id.capitalize()))
	)
