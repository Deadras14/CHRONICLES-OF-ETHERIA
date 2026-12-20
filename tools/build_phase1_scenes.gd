extends SceneTree

const PLAYER_SCRIPT := "res://scripts/player/player_controller.gd"
const PRESENTATION_SCRIPT := "res://scripts/player/player_presentation.gd"
const CAMERA_RIG_SCRIPT := "res://scripts/player/player_camera_rig.gd"
const PLAYER_INPUT_SCRIPT := "res://scripts/player/player_input.gd"
const HUD_SCRIPT := "res://scripts/ui/player_hud.gd"
const MAIN_SCRIPT := "res://scripts/main.gd"
const KNIGHT_SCENE := "res://assets/characters/kaykit_adventurers/Characters/gltf/Knight.glb"
const PLAYER_SCENE := "res://scenes/player/player.tscn"
const HUD_SCENE := "res://scenes/ui/player_hud.tscn"
const ARENA_SCENE := "res://scenes/world/player_test_arena.tscn"
const MAIN_SCENE := "res://scenes/main/main.tscn"


func _init() -> void:
	var failed := false
	if not _build_hud():
		failed = true
	if not _build_player():
		failed = true
	if not _build_arena():
		failed = true
	if not _build_main():
		failed = true
	if failed:
		push_error("Phase 1 scene build failed")
		quit(1)
	else:
		print("Phase 1 scenes built successfully")
		quit(0)


func _save_scene(root: Node, path: String) -> bool:
	var packed := PackedScene.new()
	var pack_error := packed.pack(root)
	if pack_error != OK:
		push_error("Failed to pack %s: %s" % [path, error_string(pack_error)])
		root.free()
		return false
	var save_error := ResourceSaver.save(packed, path)
	if save_error != OK:
		push_error("Failed to save %s: %s" % [path, error_string(save_error)])
		root.free()
		return false
	print("Saved %s" % path)
	root.free()
	return true


func _add_owned(parent: Node, child: Node, owner_root: Node) -> void:
	parent.add_child(child)
	child.owner = owner_root


func _build_hud() -> bool:
	var hud := CanvasLayer.new()
	hud.name = "PlayerHUD"
	hud.layer = 10
	hud.set_script(load(HUD_SCRIPT))

	var root_control := Control.new()
	root_control.name = "Root"
	root_control.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_owned(hud, root_control, hud)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.anchor_left = 0.0
	panel.anchor_top = 1.0
	panel.anchor_right = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 24.0
	panel.offset_top = -224.0
	panel.offset_right = 404.0
	panel.offset_bottom = -24.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.05, 0.06, 0.1, 0.88)
	panel_style.border_color = Color(0.56, 0.47, 0.3, 0.9)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(10)
	panel.add_theme_stylebox_override("panel", panel_style)
	_add_owned(root_control, panel, hud)

	var margin := MarginContainer.new()
	margin.name = "Margin"
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 14)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_owned(panel, margin, hud)

	var content := VBoxContainer.new()
	content.name = "Content"
	content.add_theme_constant_override("separation", 8)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_add_owned(margin, content, hud)

	var header := HBoxContainer.new()
	header.name = "Header"
	header.add_theme_constant_override("separation", 8)
	_add_owned(content, header, hud)

	var name_label := Label.new()
	name_label.name = "NameLabel"
	name_label.text = "Wanderer"
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_font_size_override("font_size", 20)
	name_label.add_theme_color_override("font_color", Color(0.96, 0.93, 0.84))
	_add_owned(header, name_label, hud)

	var level_label := Label.new()
	level_label.name = "LevelLabel"
	level_label.text = "Lv. 1"
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	level_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	level_label.add_theme_font_size_override("font_size", 16)
	level_label.add_theme_color_override("font_color", Color(0.95, 0.8, 0.45))
	_add_owned(header, level_label, hud)

	var class_label := Label.new()
	class_label.name = "ClassLabel"
	class_label.text = "Swordsman"
	class_label.add_theme_font_size_override("font_size", 14)
	class_label.add_theme_color_override("font_color", Color(0.68, 0.75, 0.85))
	_add_owned(content, class_label, hud)

	_add_vital_row(content, hud, "HitPoints", "HP", Color(0.72, 0.18, 0.2), "100 / 100", 100, 100)
	_add_vital_row(content, hud, "SkillPoints", "SP", Color(0.18, 0.42, 0.82), "50 / 50", 50, 50)

	var hint_label := Label.new()
	hint_label.name = "HintLabel"
	hint_label.text = "WASD Move  ·  Shift Run  ·  Space Jump  ·  Mouse Look  ·  Wheel Zoom  ·  Esc Release Mouse  ·  Click Recapture"
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.custom_minimum_size = Vector2(352, 0)
	hint_label.add_theme_font_size_override("font_size", 11)
	hint_label.add_theme_color_override("font_color", Color(0.58, 0.62, 0.7))
	_add_owned(content, hint_label, hud)

	return _save_scene(hud, HUD_SCENE)


func _add_vital_row(parent: Control, owner_root: Node, row_name: String, caption: String, fill_color: Color, value_text: String, current_value: float, max_value: float) -> void:
	var row := HBoxContainer.new()
	row.name = row_name
	row.add_theme_constant_override("separation", 8)
	_add_owned(parent, row, owner_root)

	var caption_label := Label.new()
	caption_label.name = "Caption"
	caption_label.text = caption
	caption_label.custom_minimum_size = Vector2(28, 0)
	caption_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	caption_label.add_theme_font_size_override("font_size", 14)
	caption_label.add_theme_color_override("font_color", Color(0.82, 0.84, 0.9))
	_add_owned(row, caption_label, owner_root)

	var bar := ProgressBar.new()
	bar.name = "Bar"
	bar.custom_minimum_size = Vector2(180, 22)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.min_value = 0.0
	bar.max_value = max_value
	bar.value = current_value
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", _make_bar_style(Color(0.12, 0.13, 0.18, 1.0)))
	bar.add_theme_stylebox_override("fill", _make_bar_style(fill_color))
	_add_owned(row, bar, owner_root)

	var value_label := Label.new()
	value_label.name = "Value"
	value_label.text = value_text
	value_label.custom_minimum_size = Vector2(82, 0)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	value_label.add_theme_font_size_override("font_size", 13)
	value_label.add_theme_color_override("font_color", Color(0.84, 0.86, 0.9))
	_add_owned(row, value_label, owner_root)


func _make_bar_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(4)
	return style


func _build_player() -> bool:
	var root := CharacterBody3D.new()
	root.name = "Player"
	root.collision_layer = 2
	root.collision_mask = 1
	root.set_script(load(PLAYER_SCRIPT))

	var collision_node := CollisionShape3D.new()
	collision_node.name = "CollisionShape3D"
	collision_node.position = Vector3(0.0, 1.0, 0.0)
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 2.0
	collision_node.shape = capsule
	_add_owned(root, collision_node, root)

	var visual := Node3D.new()
	visual.name = "Visual"
	visual.set_script(load(PRESENTATION_SCRIPT))
	_add_owned(root, visual, root)

	var knight_scene := load(KNIGHT_SCENE) as PackedScene
	if knight_scene == null:
		push_error("Failed to load Knight model scene")
		root.free()
		return false
	var model := knight_scene.instantiate() as Node3D
	model.name = "Model"
	model.transform = Transform3D(Basis(Vector3.UP, PI).scaled(Vector3(0.85, 0.85, 0.85)), Vector3.ZERO)
	_add_owned(visual, model, root)

	var player_input := Node.new()
	player_input.name = "PlayerInput"
	player_input.set_script(load(PLAYER_INPUT_SCRIPT))
	_add_owned(root, player_input, root)

	var camera_rig := Node3D.new()
	camera_rig.name = "CameraRig"
	camera_rig.set_script(load(CAMERA_RIG_SCRIPT))
	_add_owned(root, camera_rig, root)

	var camera := Camera3D.new()
	camera.name = "Camera3D"
	camera.current = false
	camera.fov = 70.0
	camera.near = 0.05
	camera.far = 500.0
	_add_owned(camera_rig, camera, root)

	return _save_scene(root, PLAYER_SCENE)


func _build_arena() -> bool:
	var root := Node3D.new()
	root.name = "PlayerTestArena"

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.055, 0.075, 0.12)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.62, 0.7, 0.85)
	environment.ambient_light_energy = 0.6
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC

	var world_environment := WorldEnvironment.new()
	world_environment.name = "WorldEnvironment"
	world_environment.environment = environment
	_add_owned(root, world_environment, root)

	var sun := DirectionalLight3D.new()
	sun.name = "SunLight"
	sun.rotation = Vector3(deg_to_rad(-52.0), deg_to_rad(-35.0), 0.0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80.0
	_add_owned(root, sun, root)

	_add_static_box(root, "Ground", Vector3(40.0, 1.0, 40.0), Vector3(0.0, -0.5, 0.0), Color(0.21, 0.28, 0.25))
	_add_static_box(root, "WallNorth", Vector3(42.0, 4.0, 1.0), Vector3(0.0, 2.0, -20.5), Color(0.3, 0.34, 0.42))
	_add_static_box(root, "WallSouth", Vector3(42.0, 4.0, 1.0), Vector3(0.0, 2.0, 20.5), Color(0.3, 0.34, 0.42))
	_add_static_box(root, "WallWest", Vector3(1.0, 4.0, 42.0), Vector3(-20.5, 2.0, 0.0), Color(0.3, 0.34, 0.42))
	_add_static_box(root, "WallEast", Vector3(1.0, 4.0, 42.0), Vector3(20.5, 2.0, 0.0), Color(0.3, 0.34, 0.42))
	_add_static_box(root, "Pillar", Vector3(2.0, 4.0, 2.0), Vector3(5.0, 2.0, -5.0), Color(0.45, 0.42, 0.38))
	_add_static_box(root, "Crate", Vector3(1.6, 1.6, 1.6), Vector3(-5.0, 0.8, -4.0), Color(0.48, 0.33, 0.2))
	_add_static_box(root, "LowWall", Vector3(6.0, 1.0, 1.2), Vector3(0.0, 0.5, -10.0), Color(0.35, 0.38, 0.46))

	var spawn := Marker3D.new()
	spawn.name = "PlayerSpawn"
	spawn.position = Vector3(0.0, 0.1, 6.0)
	_add_owned(root, spawn, root)

	return _save_scene(root, ARENA_SCENE)


func _add_static_box(parent: Node, body_name: String, size: Vector3, position: Vector3, color: Color) -> void:
	var body := StaticBody3D.new()
	body.name = body_name
	body.position = position
	body.collision_layer = 1
	body.collision_mask = 0
	_add_owned(parent, body, _scene_owner(parent))

	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Mesh"
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh_instance.mesh = box_mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.92
	material.metallic = 0.0
	mesh_instance.material_override = material
	_add_owned(body, mesh_instance, _scene_owner(parent))

	var collision_node := CollisionShape3D.new()
	collision_node.name = "CollisionShape3D"
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	collision_node.shape = box_shape
	_add_owned(body, collision_node, _scene_owner(parent))


func _scene_owner(node: Node) -> Node:
	var current := node
	while current.owner == null and current.get_parent() != null:
		current = current.get_parent()
	return current.owner if current.owner != null else current


func _build_main() -> bool:
	var root := Node3D.new()
	root.name = "Main"
	root.set_script(load(MAIN_SCRIPT))

	var arena_scene := load(ARENA_SCENE) as PackedScene
	if arena_scene == null:
		push_error("Failed to load arena scene")
		root.free()
		return false
	var world := arena_scene.instantiate()
	world.name = "World"
	_add_owned(root, world, root)

	var ui_layer := CanvasLayer.new()
	ui_layer.name = "UILayer"
	ui_layer.layer = 5
	_add_owned(root, ui_layer, root)

	var hud_scene := load(HUD_SCENE) as PackedScene
	if hud_scene == null:
		push_error("Failed to load HUD scene")
		root.free()
		return false
	var hud := hud_scene.instantiate()
	hud.name = "PlayerHUD"
	_add_owned(ui_layer, hud, root)

	return _save_scene(root, MAIN_SCENE)
