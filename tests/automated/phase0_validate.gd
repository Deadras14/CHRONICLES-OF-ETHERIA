extends SceneTree

const KAYKIT_ROOT := "res://assets/characters/kaykit_adventurers"
const CHARACTERS_DIR := KAYKIT_ROOT + "/Characters/gltf"
const ACCESSORIES_DIR := KAYKIT_ROOT + "/Assets/gltf"
const TEXTURES_DIR := KAYKIT_ROOT + "/Textures"

const EXPECTED_CHARACTERS := ["Barbarian", "Knight", "Mage", "Rogue", "Rogue_Hooded"]
const EXPECTED_ACCESSORIES := [
	"arrow", "arrow_bundle", "axe_1handed", "axe_2handed", "crossbow_1handed",
	"crossbow_2handed", "dagger", "mug_empty", "mug_full", "quiver",
	"shield_badge", "shield_badge_color", "shield_round", "shield_round_barbarian",
	"shield_round_color", "shield_spikes", "shield_spikes_color", "shield_square",
	"shield_square_color", "smokebomb", "spellbook_closed", "spellbook_open",
	"staff", "sword_1handed", "sword_2handed", "sword_2handed_color", "wand",
]
const EXPECTED_TEXTURES := ["barbarian_texture", "knight_texture", "mage_texture", "rogue_texture"]
const REQUIRED_ANIMATIONS := [
	"Idle", "Walking_A", "Walking_B", "Running_A", "Running_B", "T-Pose",
	"1H_Melee_Attack_Chop", "2H_Melee_Attack_Chop", "Spellcasting", "Death_A",
	"Hit_A", "Jump_Start", "Jump_Idle", "Jump_Land", "Block", "Dodge_Forward",
]
const REQUIRED_INPUT_ACTIONS := [
	"move_forward", "move_backward", "move_left", "move_right", "jump",
	"sprint", "interact", "attack", "toggle_inventory", "toggle_character",
	"camera_zoom_in", "camera_zoom_out", "ui_cancel",
]
const EXPECTED_ANIMATION_COUNT := 76
const EXPECTED_BONE_COUNT := 41

var _failures: PackedStringArray = []
var _checks := 0
var _character_reports: Array[String] = []
var _accessory_count := 0


func _initialize() -> void:
	print("=== PHASE 0 AUTOMATED VALIDATION ===")
	_check_engine()
	_check_project_settings()
	_check_main_scene()
	_check_input_map()
	_check_characters()
	_check_accessories()
	_check_textures()
	_check_originals_present()
	_report()


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures.append(message)
		print("  [FAIL] " + message)
	return condition


func _check_engine() -> void:
	print("\n[1] Engine version")
	var version: String = str(Engine.get_version_info()["string"])
	_check(version.begins_with("4.8"), "Expected Godot 4.8.x, got " + str(version))
	print("  engine=" + str(version))


func _check_project_settings() -> void:
	print("\n[2] Project settings")
	var renderer: String = str(ProjectSettings.get_setting("rendering/renderer/rendering_method", ""))
	_check(renderer == "forward_plus", "renderer/rendering_method must be forward_plus, got: " + renderer)
	var vw: int = int(ProjectSettings.get_setting("display/window/size/viewport_width", 0))
	var vh: int = int(ProjectSettings.get_setting("display/window/size/viewport_height", 0))
	_check(vw == 1280 and vh == 720, "Default viewport must be 1280x720, got %dx%d" % [vw, vh])
	var project_name: String = str(ProjectSettings.get_setting("application/config/name", ""))
	_check(project_name == "CHRONICLES OF ETHERIA", "Unexpected project name: " + project_name)
	print("  renderer=%s viewport=%dx%d name=%s" % [renderer, vw, vh, project_name])


func _check_main_scene() -> void:
	print("\n[3] Main scene")
	var main_path: String = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	_check(main_path != "", "application/run/main_scene is not configured")
	if main_path == "":
		return
	_check(ResourceLoader.exists(main_path), "Main scene missing: " + main_path)
	var packed := load(main_path) as PackedScene
	_check(packed != null, "Main scene failed to load as PackedScene")
	if packed == null:
		return
	var instance := packed.instantiate()
	_check(instance != null and instance.name == "LoginRoot", "Configured login scene root is not named LoginRoot")
	if instance != null:
		instance.free()
	print("  main_scene=" + main_path)


func _check_input_map() -> void:
	print("\n[4] Input map foundation")
	for action in REQUIRED_INPUT_ACTIONS:
		var exists := InputMap.has_action(action)
		_check(exists, "Missing input action: " + action)
		if exists:
			var events := InputMap.action_get_events(action)
			_check(events.size() > 0, "Input action has no events: " + action)
	print("  actions_checked=%d" % REQUIRED_INPUT_ACTIONS.size())


func _check_characters() -> void:
	print("\n[5] Character models (GLB)")
	for character_name in EXPECTED_CHARACTERS:
		var path: String = "%s/%s.glb" % [CHARACTERS_DIR, character_name]
		if not _check(ResourceLoader.exists(path), "Character model missing or not imported: " + path):
			continue
		var packed := load(path) as PackedScene
		if not _check(packed != null, "Failed to load character scene: " + path):
			continue
		var instance := packed.instantiate()
		if not _check(instance != null, "Failed to instantiate character: " + character_name):
			continue
		var skeletons := _find_nodes_of_class(instance, "Skeleton3D")
		var anim_players := _find_nodes_of_class(instance, "AnimationPlayer")
		var meshes := _find_nodes_of_class(instance, "MeshInstance3D")
		_check(skeletons.size() == 1, "%s: expected 1 Skeleton3D, found %d" % [character_name, skeletons.size()])
		var bone_count := 0
		if skeletons.size() > 0:
			bone_count = (skeletons[0] as Skeleton3D).get_bone_count()
			_check(bone_count == EXPECTED_BONE_COUNT, "%s: expected %d bones, found %d" % [character_name, EXPECTED_BONE_COUNT, bone_count])
		_check(anim_players.size() >= 1, "%s: no AnimationPlayer found" % character_name)
		var anim_count := 0
		if anim_players.size() > 0:
			var player := anim_players[0] as AnimationPlayer
			var anim_list := player.get_animation_list()
			anim_count = anim_list.size()
			_check(anim_count == EXPECTED_ANIMATION_COUNT, "%s: expected %d animations, found %d" % [character_name, EXPECTED_ANIMATION_COUNT, anim_count])
			for anim_name in REQUIRED_ANIMATIONS:
				_check(anim_list.has(anim_name), "%s: missing animation %s" % [character_name, anim_name])
		_check(meshes.size() > 0, "%s: no MeshInstance3D found" % character_name)
		var textured_surfaces := _count_textured_surfaces(meshes)
		_check(textured_surfaces.missing == 0, "%s: %d mesh surfaces missing a base color texture" % [character_name, textured_surfaces.missing])
		var report := "%s: bones=%d animations=%d meshes=%d textured_surfaces=%d" % [
			character_name, bone_count, anim_count, meshes.size(), textured_surfaces.textured
		]
		_character_reports.append(report)
		print("  " + report)
		instance.free()


func _check_accessories() -> void:
	print("\n[6] Weapons and accessories (glTF)")
	for accessory_name in EXPECTED_ACCESSORIES:
		var path: String = "%s/%s.gltf" % [ACCESSORIES_DIR, accessory_name]
		if not _check(ResourceLoader.exists(path), "Accessory missing or not imported: " + path):
			continue
		var packed := load(path) as PackedScene
		if not _check(packed != null, "Failed to load accessory scene: " + path):
			continue
		var instance := packed.instantiate()
		if not _check(instance != null, "Failed to instantiate accessory: " + accessory_name):
			continue
		var meshes := _find_nodes_of_class(instance, "MeshInstance3D")
		_check(meshes.size() > 0, "%s: no MeshInstance3D found" % accessory_name)
		var textured_surfaces := _count_textured_surfaces(meshes)
		_check(textured_surfaces.textured > 0, "%s: no textured surface found" % accessory_name)
		_check(textured_surfaces.missing == 0, "%s: %d mesh surfaces missing a base color texture" % [accessory_name, textured_surfaces.missing])
		_accessory_count += 1
		instance.free()
	print("  accessories_loaded=%d/%d" % [_accessory_count, EXPECTED_ACCESSORIES.size()])


func _check_textures() -> void:
	print("\n[7] Source textures (PNG)")
	for texture_name in EXPECTED_TEXTURES:
		var path: String = "%s/%s.png" % [TEXTURES_DIR, texture_name]
		if not _check(ResourceLoader.exists(path), "Texture missing or not imported: " + path):
			continue
		var texture := load(path) as Texture2D
		if not _check(texture != null, "Failed to load texture: " + path):
			continue
		var size := texture.get_size()
		_check(int(size.x) == 1024 and int(size.y) == 1024, "%s: expected 1024x1024, got %s" % [texture_name, str(size)])
		print("  %s: %dx%d" % [texture_name, int(size.x), int(size.y)])


func _check_originals_present() -> void:
	print("\n[8] Original archive files preserved")
	for file_name in ["LICENSE.txt", "README.txt"]:
		var path: String = KAYKIT_ROOT + "/" + str(file_name)
		_check(FileAccess.file_exists(path), "Original documentation missing: " + path)
	for character_name in EXPECTED_CHARACTERS:
		var path: String = "%s/%s_texture.png" % [CHARACTERS_DIR, str(character_name).replace("_Hooded", "").to_lower()]
		_check(ResourceLoader.exists(path), "Character folder sidecar texture missing: " + path)
	for texture_name in EXPECTED_TEXTURES:
		var path: String = "%s/%s.png" % [ACCESSORIES_DIR, texture_name]
		_check(ResourceLoader.exists(path), "Accessory texture atlas missing: " + path)
	print("  license/readme and duplicate texture folders verified")


func _count_textured_surfaces(meshes: Array) -> Dictionary:
	var textured := 0
	var missing := 0
	for node in meshes:
		var mesh_instance := node as MeshInstance3D
		var mesh := mesh_instance.mesh
		if mesh == null:
			missing += 1
			continue
		for surface_index in mesh.get_surface_count():
			var material := mesh_instance.get_active_material(surface_index) as BaseMaterial3D
			if material != null and material.albedo_texture != null:
				textured += 1
			else:
				missing += 1
	return {"textured": textured, "missing": missing}


func _find_nodes_of_class(root: Node, class_name_string: String) -> Array:
	var result: Array = []
	if root.is_class(class_name_string):
		result.append(root)
	for child in root.get_children():
		result.append_array(_find_nodes_of_class(child, class_name_string))
	return result


func _report() -> void:
	print("\n=== SUMMARY ===")
	print("checks=%d failures=%d" % [_checks, _failures.size()])
	if _failures.size() > 0:
		print("RESULT: FAILED")
		for failure in _failures:
			print("  - " + failure)
		quit(1)
	else:
		print("RESULT: ALL TESTS PASSED")
		quit(0)
