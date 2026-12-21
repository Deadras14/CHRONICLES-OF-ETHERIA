extends SceneTree

const PLAYER_SCRIPT := "res://scripts/player/player_controller.gd"
const PRESENTATION_SCRIPT := "res://scripts/player/player_presentation.gd"
const CAMERA_RIG_SCRIPT := "res://scripts/player/player_camera_rig.gd"
const INPUT_SCRIPT := "res://scripts/player/player_input.gd"
const INPUT_STATE_SCRIPT := "res://scripts/player/player_input_state.gd"
const REPLICATION_STATE_SCRIPT := "res://scripts/player/player_replication_state.gd"
const ID_ALLOCATOR_SCRIPT := "res://scripts/networking/network_id_allocator.gd"
const HUD_SCRIPT := "res://scripts/ui/player_hud.gd"
const MAIN_SCRIPT := "res://scripts/main.gd"

const PHASE1_SCRIPTS: Array[String] = [
	PLAYER_SCRIPT, PRESENTATION_SCRIPT, CAMERA_RIG_SCRIPT, INPUT_SCRIPT,
	INPUT_STATE_SCRIPT, REPLICATION_STATE_SCRIPT, ID_ALLOCATOR_SCRIPT,
	HUD_SCRIPT, MAIN_SCRIPT,
]

const PLAYER_SCENE := "res://scenes/player/player.tscn"
const HUD_SCENE := "res://scenes/ui/player_hud.tscn"
const ARENA_SCENE := "res://scenes/world/player_test_arena.tscn"
const MAIN_SCENE := "res://scenes/main/main.tscn"

const PHASE1_SCENES: Array[String] = [PLAYER_SCENE, HUD_SCENE, ARENA_SCENE, MAIN_SCENE]

const REQUIRED_INPUT_ACTIONS: Array[String] = [
	"move_forward", "move_backward", "move_left", "move_right", "sprint", "jump",
	"camera_zoom_in", "camera_zoom_out", "ui_cancel",
]

const EXPECTED_ANIMATIONS: Array[String] = [
	"Idle", "Walking_A", "Running_A", "Jump_Start", "Jump_Idle", "Jump_Land",
]

const LOOPING_ANIMATIONS: Array[String] = ["Idle", "Walking_A", "Running_A", "Jump_Idle"]

const ARENA_STATIC_BODIES: Array[String] = [
	"Ground", "WallNorth", "WallSouth", "WallEast", "WallWest", "Pillar", "Crate", "LowWall",
]

var _failures: PackedStringArray = []
var _checks: int = 0
var _test_root: Node3D
var _arena: Node3D


func _initialize() -> void:
	print("=== PHASE 1 AUTOMATED VALIDATION — PLAYER FOUNDATION ===")
	_run.call_deferred()


func _run() -> void:
	_test_root = Node3D.new()
	_test_root.name = "Phase1TestRoot"
	root.add_child(_test_root)
	await _check_script_parsing()
	await _check_resources_and_scenes()
	await _check_hud()
	await _check_presentation_and_model()
	await _check_movement_collision_physics()
	await _check_camera()
	await _check_input_handling()
	await _check_networking_architecture()
	await _check_main_integration()
	if _test_root != null and is_instance_valid(_test_root):
		_test_root.queue_free()
		await process_frame
		await process_frame
	_report()


func _check(condition: bool, message: String) -> bool:
	_checks += 1
	if not condition:
		_failures.append(message)
		print("  [FAIL] " + message)
	return condition


func _step_physics(frames: int) -> void:
	for _i in frames:
		await physics_frame


func _step_idle(frames: int) -> void:
	for _i in frames:
		await process_frame


func _step_server(player: PlayerController, command: PlayerInputState, frames: int) -> void:
	for _i in frames:
		player.set_server_input(command)
		await physics_frame


func _step_local(player: PlayerController, frames: int) -> void:
	for _i in frames:
		await physics_frame


func _reset_server_player(player: PlayerController, position: Vector3) -> void:
	player.global_position = position
	player.velocity = Vector3.ZERO
	var empty := PlayerInputState.new()
	await _step_server(player, empty, 16)


func _create_arena() -> void:
	if _arena != null and is_instance_valid(_arena):
		return
	var packed := load(ARENA_SCENE) as PackedScene
	_arena = packed.instantiate() as Node3D
	_test_root.add_child(_arena)
	await physics_frame
	await physics_frame


func _free_arena() -> void:
	if _arena != null and is_instance_valid(_arena):
		_arena.queue_free()
		await process_frame
		await process_frame
	_arena = null


func _spawn_player(position: Vector3, parent: Node = null) -> PlayerController:
	var target_parent: Node = parent if parent != null else _arena
	var packed := load(PLAYER_SCENE) as PackedScene
	var player := packed.instantiate() as PlayerController
	target_parent.add_child(player)
	player.global_position = position
	return player


func _find_slot_visibility(slot: BoneAttachment3D) -> Dictionary:
	var visible_names: Array[String] = []
	var hidden_names: Array[String] = []
	if slot != null:
		for child in slot.get_children():
			if child is MeshInstance3D:
				var mesh_instance := child as MeshInstance3D
				if mesh_instance.visible:
					visible_names.append(String(mesh_instance.name))
				else:
					hidden_names.append(String(mesh_instance.name))
	return {"visible": visible_names, "hidden": hidden_names}


func _check_script_parsing() -> void:
	print("\n[1] GDScript parsing and loading")
	for path: String in PHASE1_SCRIPTS:
		var script := load(path) as Script
		if not _check(script != null, "Script failed to load: " + path):
			continue
		_check(script.can_instantiate(), "Script cannot be instantiated: " + path)
	_check(
		str(ProjectSettings.get_setting("application/run/main_scene", "")) == "res://scenes/ui/login/login_screen.tscn",
		"Project should launch through the login screen"
	)
	print("  scripts_checked=%d" % PHASE1_SCRIPTS.size())


func _check_resources_and_scenes() -> void:
	print("\n[2] Scenes, resources, and input map")
	for path: String in PHASE1_SCENES:
		_check(ResourceLoader.exists(path), "Scene missing: " + path)
		var packed := load(path) as PackedScene
		if not _check(packed != null, "Scene failed to load: " + path):
			continue
		_check(packed.can_instantiate(), "Scene cannot be instantiated: " + path)

	var main_instance := (load(MAIN_SCENE) as PackedScene).instantiate()
	_check(main_instance is MainScene, "Main scene root must use MainScene script")
	_check(main_instance.get_node_or_null("World") != null, "Main scene must contain World")
	_check(main_instance.get_node_or_null("UILayer") is CanvasLayer, "Main scene must contain the UI canvas layer")
	_check(main_instance.get_node_or_null("World/PlayerSpawn") is Marker3D, "Main scene must contain World/PlayerSpawn")
	main_instance.free()

	var player_instance := (load(PLAYER_SCENE) as PackedScene).instantiate()
	_check(player_instance is PlayerController, "Player scene root must be PlayerController")
	_check(player_instance.get_node_or_null("CollisionShape3D") is CollisionShape3D, "Player needs CollisionShape3D")
	_check(player_instance.get_node_or_null("Visual") is PlayerPresentation, "Player needs Visual presentation node")
	_check(player_instance.get_node_or_null("Visual/Model") is Node3D, "Player needs Visual/Model")
	_check(player_instance.get_node_or_null("PlayerInput") is PlayerInput, "Player needs PlayerInput node")
	_check(player_instance.get_node_or_null("CameraRig") is PlayerCameraRig, "Player needs CameraRig node")
	_check(player_instance.get_node_or_null("CameraRig/Camera3D") is Camera3D, "Player needs CameraRig/Camera3D")
	_check(player_instance.get_node_or_null("AnimationPlayer") == null, "AnimationPlayer must live inside the KayKit model")
	player_instance.free()

	var hud_instance := (load(HUD_SCENE) as PackedScene).instantiate()
	_check(hud_instance is PlayerHud, "HUD scene root must be PlayerHud")
	_check(hud_instance.get_node_or_null("Root/Panel/Margin/Content/Header/NameLabel") is Label, "HUD name label missing")
	_check(hud_instance.get_node_or_null("Root/Panel/Margin/Content/ClassLabel") is Label, "HUD class label missing")
	_check(hud_instance.get_node_or_null("Root/Panel/Margin/Content/HitPoints/Bar") is ProgressBar, "HUD HP bar missing")
	_check(hud_instance.get_node_or_null("Root/Panel/Margin/Content/SkillPoints/Bar") is ProgressBar, "HUD SP bar missing")
	hud_instance.free()

	var arena_instance := (load(ARENA_SCENE) as PackedScene).instantiate()
	_check(arena_instance.name == "PlayerTestArena", "Arena root must be named PlayerTestArena")
	for body_name: String in ARENA_STATIC_BODIES:
		var body := arena_instance.get_node_or_null(body_name) as StaticBody3D
		if not _check(body != null, "Arena missing StaticBody3D: " + body_name):
			continue
		_check(body.collision_layer == 1, "Arena body %s must be on world layer 1" % body_name)
		var mesh_node := body.get_node_or_null("Mesh") as MeshInstance3D
		var collision_node := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
		_check(mesh_node != null and mesh_node.mesh is BoxMesh, "%s missing BoxMesh visual" % body_name)
		_check(collision_node != null and collision_node.shape is BoxShape3D, "%s missing BoxShape3D collision" % body_name)
	var ground := arena_instance.get_node_or_null("Ground") as StaticBody3D
	if ground != null:
		var ground_shape_node := ground.get_node("CollisionShape3D") as CollisionShape3D
		var ground_shape := ground_shape_node.shape as BoxShape3D
		_check(ground_shape != null and ground_shape.size.is_equal_approx(Vector3(40.0, 1.0, 40.0)), "Ground box should be 40x1x40")
		_check(is_equal_approx(ground.position.y, -0.5), "Ground top surface must sit at y=0")
	_check(arena_instance.get_node_or_null("PlayerSpawn") is Marker3D, "Arena needs PlayerSpawn marker")
	_check(arena_instance.get_node_or_null("SunLight") is DirectionalLight3D, "Arena needs directional light")
	_check(arena_instance.get_node_or_null("WorldEnvironment") is WorldEnvironment, "Arena needs WorldEnvironment")
	arena_instance.free()

	for action: String in REQUIRED_INPUT_ACTIONS:
		if not _check(InputMap.has_action(action), "Missing input action: " + action):
			continue
		_check(InputMap.action_get_events(action).size() > 0, "Input action has no binding: " + action)
	_check(_action_uses_key("move_forward", KEY_W), "move_forward must map to W")
	_check(_action_uses_key("move_backward", KEY_S), "move_backward must map to S")
	_check(_action_uses_key("move_left", KEY_A), "move_left must map to A")
	_check(_action_uses_key("move_right", KEY_D), "move_right must map to D")
	_check(_action_uses_key("sprint", KEY_SHIFT), "sprint must map to Shift")
	_check(_action_uses_key("jump", KEY_SPACE), "jump must map to Space")
	_check(_action_uses_key("ui_cancel", KEY_ESCAPE), "ui_cancel must map to Escape")
	print("  scenes_checked=%d input_actions_checked=%d" % [PHASE1_SCENES.size(), REQUIRED_INPUT_ACTIONS.size()])


func _action_uses_key(action: String, physical_keycode: Key) -> bool:
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event := event as InputEventKey
			if key_event.physical_keycode == physical_keycode or key_event.keycode == physical_keycode:
				return true
	return false


func _check_hud() -> void:
	print("\n[3] HUD binding and data updates")
	var hud := (load(HUD_SCENE) as PackedScene).instantiate() as PlayerHud
	_test_root.add_child(hud)
	var player := _spawn_player(Vector3.ZERO, _test_root)
	await process_frame
	_check(hud.get_bound_player() == null, "HUD should start unbound")
	hud.bind_player(player)
	_check(hud.get_bound_player() == player, "HUD should bind to player")
	_check(hud.get_displayed_name() == "Wanderer", "HUD name should default to Wanderer, got " + hud.get_displayed_name())
	_check(hud.get_displayed_level() == "Lv. 1", "HUD level should default to Lv. 1, got " + hud.get_displayed_level())
	_check(hud.get_displayed_class() == "Swordsman", "HUD class should default to Swordsman, got " + hud.get_displayed_class())
	_check(hud.get_displayed_hit_points_text() == "100 / 100", "HUD HP should start at 100 / 100, got " + hud.get_displayed_hit_points_text())
	_check(hud.get_displayed_skill_points_text() == "50 / 50", "HUD SP should start at 50 / 50, got " + hud.get_displayed_skill_points_text())
	_check(hud.get_hit_points_bar() != null and is_equal_approx(hud.get_hit_points_bar().max_value, 100.0), "HP bar max should be 100")
	_check(hud.get_hit_points_bar() != null and is_equal_approx(hud.get_hit_points_bar().value, 100.0), "HP bar value should be 100")
	_check(hud.get_skill_points_bar() != null and is_equal_approx(hud.get_skill_points_bar().max_value, 50.0), "SP bar max should be 50")
	_check(hud.get_skill_points_bar() != null and is_equal_approx(hud.get_skill_points_bar().value, 50.0), "SP bar value should be 50")

	player.set_vitals(73, 120, 34, 60)
	_check(hud.get_displayed_hit_points_text() == "73 / 120", "HUD HP should update to 73 / 120, got " + hud.get_displayed_hit_points_text())
	_check(hud.get_displayed_skill_points_text() == "34 / 60", "HUD SP should update to 34 / 60, got " + hud.get_displayed_skill_points_text())
	_check(is_equal_approx(hud.get_hit_points_bar().max_value, 120.0) and is_equal_approx(hud.get_hit_points_bar().value, 73.0), "HP bar should update to 73/120")
	_check(is_equal_approx(hud.get_skill_points_bar().max_value, 60.0) and is_equal_approx(hud.get_skill_points_bar().value, 34.0), "SP bar should update to 34/60")

	player.set_character_identity("Aria", 7, "Ranger")
	_check(hud.get_displayed_name() == "Aria", "HUD name should update to Aria")
	_check(hud.get_displayed_level() == "Lv. 7", "HUD level should update to Lv. 7, got " + hud.get_displayed_level())
	_check(hud.get_displayed_class() == "Ranger", "HUD class should update to Ranger")

	player.set_vitals(-5, 100, 999, 60)
	_check(player.get_hit_points() == 0 and player.get_skill_points() == 60, "Vitals must clamp into valid ranges")
	_check(hud.get_displayed_hit_points_text() == "0 / 100", "Clamped HP text should be 0 / 100, got " + hud.get_displayed_hit_points_text())
	_check(hud.get_displayed_skill_points_text() == "60 / 60", "Clamped SP text should be 60 / 60, got " + hud.get_displayed_skill_points_text())

	hud.queue_free()
	player.queue_free()
	await process_frame
	await process_frame
	print("  HUD labels and bars update from player signals")


func _check_presentation_and_model() -> void:
	print("\n[4] KayKit model, animation tree, and state presentation")
	var player := _spawn_player(Vector3.ZERO, _test_root)
	await process_frame
	await process_frame
	var presentation := player.get_presentation()
	_check(presentation != null and presentation.is_initialized(), "Presentation must initialize from KayKit model")
	if presentation == null or not presentation.is_initialized():
		player.free()
		return
	var animation_player := presentation.get_animation_player()
	var animation_tree := presentation.get_animation_tree()
	var playback := presentation.get_state_playback()
	var skeleton := presentation.get_node("Model/Rig/Skeleton3D") as Skeleton3D
	_check(animation_player != null, "Knight AnimationPlayer missing")
	_check(animation_tree != null, "AnimationTree must be created")
	_check(animation_tree != null and animation_tree.active, "AnimationTree must be active")
	_check(animation_tree != null and animation_tree.tree_root is AnimationNodeStateMachine, "AnimationTree root must be a state machine")
	_check(playback != null, "Animation state machine playback missing")
	_check(skeleton != null, "Knight Skeleton3D missing")
	if animation_player == null or playback == null or skeleton == null:
		player.free()
		return

	var animation_names := animation_player.get_animation_list()
	for animation_name: String in EXPECTED_ANIMATIONS:
		_check(animation_names.has(animation_name), "Knight missing animation: " + animation_name)
	_check(not animation_names.has("Falling"), "Expected KayKit Knight to have no dedicated Falling clip; verify fallback documentation")
	_check(presentation.get_missing_expected_animations().is_empty(), "Presentation reports missing expected animations")
	_check(presentation.get_state_animation("Idle") == "Idle", "Idle state must use Idle clip")
	_check(presentation.get_state_animation("Walk") == "Walking_A", "Walk state must use Walking_A clip")
	_check(presentation.get_state_animation("Run") == "Running_A", "Run state must use Running_A clip")
	_check(presentation.get_state_animation("Jump") == "Jump_Start", "Jump state must use Jump_Start clip")
	_check(presentation.get_state_animation("Fall") == "Jump_Idle", "Fall state must use Jump_Idle fallback clip")
	_check(presentation.get_state_animation("Land") == "Jump_Land", "Land state must use Jump_Land clip")

	for animation_name: String in LOOPING_ANIMATIONS:
		var animation := animation_player.get_animation(animation_name)
		_check(animation != null and animation.loop_mode == Animation.LOOP_LINEAR, "%s must loop linearly" % animation_name)

	_check(playback.get_current_node() == "Idle", "State machine should start at Idle, got " + str(playback.get_current_node()))
	_check(skeleton.get_bone_count() == 41, "Knight skeleton should have 41 bones, got %d" % skeleton.get_bone_count())

	var pose_before := skeleton.get_bone_pose_rotation(10)
	await _step_idle(12)
	var pose_after := skeleton.get_bone_pose_rotation(10)
	_check(pose_before != pose_after, "Skeleton pose should animate while Idle clip is active")

	var transitions: Array[Array] = [
		["Walk", [2.0, 0.0, true]],
		["Run", [6.0, 0.0, true]],
		["Jump", [0.0, 5.0, false]],
		["Fall", [0.0, -5.0, false]],
	]
	for transition in transitions:
		var state_name: String = transition[0]
		var values: Array = transition[1]
		presentation.update_state(float(values[0]), float(values[1]), bool(values[2]), 0.016)
		await _step_idle(2)
		_check(presentation.get_current_state() == state_name, "Expected presentation state %s, got %s" % [state_name, presentation.get_current_state()])
		_check(playback.get_current_node() == state_name, "State machine should travel to %s, got %s" % [state_name, str(playback.get_current_node())])

	presentation.notify_landed()
	await _step_idle(2)
	_check(presentation.get_current_state() == "Land", "Landing must enter Land state, got " + presentation.get_current_state())
	_check(playback.get_current_node() == "Land", "State machine should travel to Land")
	presentation.update_state(0.0, 0.0, true, 0.5)
	await _step_idle(2)
	_check(presentation.get_current_state() == "Idle", "Land lock should expire back to Idle, got " + presentation.get_current_state())
	_check(playback.get_current_node() == "Idle", "State machine should return to Idle")
	presentation.update_state(0.0, 0.0, true, 0.016)
	_check(presentation.get_current_state() == "Idle", "Idle should remain selected at rest")

	var left_slot := skeleton.find_child("handslot_l", true, false) as BoneAttachment3D
	var right_slot := skeleton.find_child("handslot_r", true, false) as BoneAttachment3D
	_check(left_slot != null and right_slot != null, "Knight handslot attachments missing")
	var left_visibility := _find_slot_visibility(left_slot)
	var right_visibility := _find_slot_visibility(right_slot)
	var left_visible: Array = left_visibility.get("visible", [])
	var right_visible: Array = right_visibility.get("visible", [])
	_check(left_visible.size() == 1 and left_visible.has("Round_Shield"), "Left hand should only show Round_Shield, visible=%s" % str(left_visible))
	_check(right_visible.size() == 1 and right_visible.has("1H_Sword"), "Right hand should only show 1H_Sword, visible=%s" % str(right_visible))
	_check((left_visibility.get("hidden", []) as Array).size() == 4, "Left hand should hide four unused weapon meshes")
	_check((right_visibility.get("hidden", []) as Array).size() == 1, "Right hand should hide one unused weapon mesh")

	var model := presentation.get_node("Model") as Node3D
	var visual_node := player.get_node("Visual") as Node3D
	var camera_rig := player.get_node("CameraRig") as Node3D
	_check(model != null and model.transform.basis.z.normalized().dot(Vector3(0.0, 0.0, -1.0)) > 0.999, "KayKit model faces +Z and must be rotated to face -Z")
	_check(model != null and is_equal_approx(model.transform.basis.x.length(), 0.85), "Model visual scale X must be 0.85")
	_check(model != null and is_equal_approx(model.transform.basis.y.length(), 0.85), "Model visual scale Y must be 0.85")
	_check(visual_node.get_parent() == player and camera_rig.get_parent() == player, "CameraRig must not be a child of Visual; camera and facing stay independent")
	_check(player.get_facing_forward().dot(Vector3(0.0, 0.0, -1.0)) > 0.999, "Initial player facing should be -Z")

	player.queue_free()
	await process_frame
	await process_frame
	print("  AnimationTree states, loop modes, weapons, and model orientation verified")


func _check_movement_collision_physics() -> void:
	print("\n[5] Movement, gravity, jump, and collision")
	await _create_arena()
	var player := _spawn_player(Vector3(0.0, 0.05, 0.0))
	await process_frame
	player.set_authority_mode(PlayerController.AuthorityMode.SERVER_SIMULATION)
	var empty := PlayerInputState.new()
	await _reset_server_player(player, Vector3(0.0, 0.05, 0.0))

	_check(player.is_on_floor(), "Player should settle on the arena floor")
	_check(player.global_position.y > -0.05 and player.global_position.y < 0.15, "Settled player Y should be near 0, got %.3f" % player.global_position.y)
	_check(player.collision_layer == 2 and player.collision_mask == 1, "Player collision layer/mask should be 2/1")
	var shape_node := player.get_node("CollisionShape3D") as CollisionShape3D
	var capsule := shape_node.shape as CapsuleShape3D
	_check(capsule != null and is_equal_approx(capsule.radius, 0.4) and is_equal_approx(capsule.height, 2.0), "Player capsule should be radius 0.4, height 2.0")
	_check(is_equal_approx(shape_node.position.y, 1.0), "Capsule center must be at y=1.0 so feet rest on y=0")
	_check(player.authority_mode == PlayerController.AuthorityMode.SERVER_SIMULATION, "Server simulation mode should be active")

	await _reset_server_player(player, Vector3(0.0, 0.05, 0.0))
	var walk_start := player.global_position
	var walk_input := PlayerInputState.new()
	walk_input.move = Vector2(0.0, -1.0)
	walk_input.camera_yaw = 0.0
	await _step_server(player, walk_input, 60)
	var walked := player.global_position - walk_start
	_check(walked.z < -2.0, "Walk forward should move along -Z, moved %s" % str(walked))
	_check(absf(walked.x) < 0.15, "Walk forward should not drift on X, moved %.3f" % walked.x)
	_check(walked.y > -0.15 and walked.y < 0.2, "Walking should stay grounded, Y delta %.3f" % walked.y)
	_check(player.get_facing_forward().dot(Vector3(0.0, 0.0, -1.0)) > 0.99, "Walking forward should rotate visual toward -Z")
	_check(player.get_presentation().get_current_state() == "Walk", "Walking speed should select Walk state, got " + player.get_presentation().get_current_state())
	_check(not player.get_replication_state().sprinting, "Walking must not be flagged as sprinting")
	_check(player.get_replication_state().tick > 0, "Simulation tick should advance")

	await _reset_server_player(player, Vector3(0.0, 0.05, 0.0))
	var run_start := player.global_position
	var run_input := PlayerInputState.new()
	run_input.move = Vector2(0.0, -1.0)
	run_input.sprint = true
	run_input.camera_yaw = 0.0
	await _step_server(player, run_input, 60)
	var ran := player.global_position - run_start
	_check(ran.z < -4.5, "Sprint forward should move faster along -Z, moved %s" % str(ran))
	_check(ran.z < walked.z * 1.5, "Run distance should clearly exceed walk distance (walk=%.2f run=%.2f)" % [walked.z, ran.z])
	_check(Vector2(player.velocity.x, player.velocity.z).length() <= player.run_speed + 0.05, "Run speed must not exceed run_speed")
	_check(player.get_replication_state().sprinting, "Sprinting flag should be set in replication state")
	_check(player.get_presentation().get_current_state() == "Run", "Running speed should select Run state, got " + player.get_presentation().get_current_state())

	await _reset_server_player(player, Vector3(0.0, 0.05, 0.0))
	var cam_start := player.global_position
	var cam_forward := PlayerInputState.new()
	cam_forward.move = Vector2(0.0, -1.0)
	cam_forward.camera_yaw = -PI / 2.0
	await _step_server(player, cam_forward, 50)
	var cam_moved := player.global_position - cam_start
	_check(cam_moved.x > 1.8, "Camera-relative forward at yaw -90° should move +X, moved %s" % str(cam_moved))
	_check(absf(cam_moved.z) < 0.2, "Camera-relative forward at yaw -90° should not drift on Z, moved %.3f" % cam_moved.z)
	_check(player.get_facing_forward().dot(Vector3(1.0, 0.0, 0.0)) > 0.99, "Visual should face +X after camera-relative move")
	_check(absf(player.get_visual_yaw() - (-PI / 2.0)) < 0.05, "Visual yaw should approach -90° for +X movement, got %.3f" % player.get_visual_yaw())

	await _reset_server_player(player, Vector3(0.0, 0.05, 0.0))
	var strafe_start := player.global_position
	var strafe := PlayerInputState.new()
	strafe.move = Vector2(1.0, 0.0)
	strafe.camera_yaw = 0.0
	await _step_server(player, strafe, 50)
	var strafed := player.global_position - strafe_start
	_check(strafed.x > 1.8, "Strafe right at camera yaw 0 should move +X, moved %s" % str(strafed))
	_check(absf(strafed.z) < 0.2, "Strafe right at camera yaw 0 should not drift on Z, moved %.3f" % strafed.z)
	_check(player.get_facing_forward().dot(Vector3(1.0, 0.0, 0.0)) > 0.99, "Visual should turn to face +X while strafing right")

	await _reset_server_player(player, Vector3(0.0, 0.05, 0.0))
	var jump_start_y := player.global_position.y
	var jump_input := PlayerInputState.new()
	jump_input.jump = true
	player.set_server_input(jump_input)
	await physics_frame
	await physics_frame
	var max_y := player.global_position.y
	var landed := false
	var landed_state := ""
	for i in 150:
		player.set_server_input(empty)
		await physics_frame
		max_y = maxf(max_y, player.global_position.y)
		if i > 4 and player.is_on_floor():
			landed = true
			landed_state = player.get_presentation().get_current_state()
			break
	var measured_jump_height := max_y - jump_start_y
	_check(landed, "Jump should land within 150 physics frames")
	_check(measured_jump_height > 1.0 and measured_jump_height < 1.65, "Jump height should be near 1.3m, got %.3f" % measured_jump_height)
	_check(landed_state == "Land", "Landing should trigger Land presentation, got " + landed_state)
	_check(player.is_on_floor(), "Player should be on the floor after landing")
	_check(absf(player.global_position.y - jump_start_y) < 0.1, "Player should return to ground height after jump")
	await _step_server(player, empty, 20)
	_check(player.get_presentation().get_current_state() == "Idle", "Land state should clear to Idle after landing, got " + player.get_presentation().get_current_state())
	_check(player.get_replication_state().on_floor, "Replication state should report on_floor after landing")

	player.global_position = Vector3(0.0, 2.5, 0.0)
	player.velocity = Vector3.ZERO
	await _step_server(player, empty, 8)
	_check(not player.is_on_floor(), "Player should be airborne when dropped from 2.5m")
	_check(player.global_position.y < 2.45, "Gravity should pull player downward, y=%.3f" % player.global_position.y)
	await _step_server(player, empty, 120)
	_check(player.is_on_floor(), "Gravity drop should land on the arena floor")
	_check(absf(player.global_position.y) < 0.12, "Player should settle near y=0 after falling, got %.3f" % player.global_position.y)

	await _reset_server_player(player, Vector3(0.0, 0.05, 18.0))
	var wall_input := PlayerInputState.new()
	wall_input.move = Vector2(0.0, 1.0)
	wall_input.sprint = true
	wall_input.camera_yaw = 0.0
	await _step_server(player, wall_input, 90)
	_check(player.global_position.z > 19.3 and player.global_position.z <= 19.68, "South wall should stop player near z=19.6, got %.3f" % player.global_position.z)
	_check(player.is_on_floor(), "Player should stay grounded while pushing into a wall")

	await _reset_server_player(player, Vector3(5.0, 0.05, -2.0))
	var pillar_input := PlayerInputState.new()
	pillar_input.move = Vector2(0.0, -1.0)
	pillar_input.sprint = true
	pillar_input.camera_yaw = 0.0
	await _step_server(player, pillar_input, 60)
	_check(player.global_position.z >= -3.72 and player.global_position.z <= -3.45, "Pillar front face at z=-4 should stop capsule near z=-3.6, got %.3f" % player.global_position.z)

	var local_player := _spawn_player(Vector3(0.0, 0.05, 4.0))
	await process_frame
	local_player.assign_network_id(NetworkIdAllocator.new().allocate())
	local_player.acquire_local_authority()
	local_player.set_device_input_enabled(false)
	var local_rig := local_player.get_camera_rig()
	var local_camera := local_rig.get_camera() if local_rig != null else null
	var local_input_node := local_player.get_player_input()
	_check(local_player.is_local_player(), "Local player should enter LOCAL_PREDICTION mode")
	_check(local_player.get_network_id() == 1, "Local player should use allocator-assigned ID 1, got %d" % local_player.get_network_id())
	_check(local_rig != null and local_rig.is_camera_active() and local_camera != null and local_camera.current, "Local player camera must be active and current")
	_check(local_input_node != null and local_input_node.is_input_enabled(), "Local player input must be enabled")
	await _step_local(local_player, 16)
	var local_start := local_player.global_position
	var local_move := PlayerInputState.new()
	local_move.move = Vector2(0.0, -1.0)
	local_player.set_local_input_state(local_move)
	await _step_local(local_player, 50)
	var local_moved := local_player.global_position - local_start
	_check(local_moved.z < -1.8, "Local prediction should move forward from device-independent input, moved %s" % str(local_moved))
	_check(local_player.get_presentation().get_current_state() == "Walk", "Local prediction should select Walk state, got " + local_player.get_presentation().get_current_state())
	var local_jump := PlayerInputState.new()
	local_jump.jump = true
	local_player.set_local_input_state(local_jump)
	await physics_frame
	await physics_frame
	_check(local_player.get_local_input_state().jump == false, "Local jump edge should be consumed after one simulation step")
	_check(local_player.velocity.y > 1.0 or local_player.global_position.y > 0.2, "Local jump edge should launch the player upward")
	local_player.release_local_authority()
	_check(local_player.is_remote_presentation(), "Released local player should switch to REMOTE_PRESENTATION")
	_check(not local_rig.is_camera_active() and not local_camera.current, "Released player camera must be deactivated")
	_check(not local_input_node.is_input_enabled(), "Released player input must be disabled")

	local_player.queue_free()
	player.queue_free()
	await process_frame
	await process_frame
	await _free_arena()
	print("  Walk/run speeds, camera-relative movement, jump, gravity, wall and obstacle collision verified")


func _check_camera() -> void:
		print("\n[6] Third-person camera orbit, zoom, follow, and collision")
		await _create_arena()
		var player: PlayerController = _spawn_player(Vector3(0.0, 0.05, 6.0))
		await process_frame
		player.assign_network_id(NetworkIdAllocator.new().allocate())
		player.acquire_local_authority()
		player.set_device_input_enabled(false)
		var rig: Node3D = player.get_camera_rig()
		var camera: Camera3D = rig.get_camera()
		_check(rig != null and camera != null, "Camera rig and Camera3D must exist")
		if rig == null or camera == null:
			player.free()
			await _free_arena()
			return
		_check(rig.get_parent() == player, "CameraRig must be attached to the player root, not the visual")
		_check(is_equal_approx(rig.min_distance, 3.2) and is_equal_approx(rig.max_distance, 9.5), "Camera zoom limits should be 3.2m to 9.5m")
		rig.smooth_rotation = false

		rig.set_orbit(0.0, deg_to_rad(20.0))
		rig.set_distance(5.5, true)
		await _step_local(player, 20)
		await _step_idle(3)
		var pivot: Vector3 = rig.get_pivot_position()
		var camera_distance: float = camera.global_position.distance_to(pivot)
		_check(absf(camera_distance - 5.5) < 0.3, "Camera should sit near configured 5.5m distance, got %.3f" % camera_distance)
		_check(camera.global_position.z > player.global_position.z + 3.0, "Default camera yaw 0 should place camera behind player on +Z")
		_check(camera.global_position.y > pivot.y, "Default elevation should place camera above the pivot")
		var look_direction: Vector3 = -camera.global_transform.basis.z
		var pivot_direction: Vector3 = (pivot - camera.global_position).normalized()
		_check(look_direction.dot(pivot_direction) > 0.999, "Camera should look at the follow pivot")

		var strafe := PlayerInputState.new()
		strafe.move = Vector2(1.0, 0.0)
		player.set_local_input_state(strafe)
		await _step_local(player, 30)
		await _step_idle(3)
		_check(absf(rig.get_yaw()) < 0.0001, "Camera yaw must remain independent from character facing")
		_check(absf(player.rotation.y) < 0.0001, "Player root must stay unrotated while visual turns")
		_check(player.get_visual_yaw() < -0.7, "Visual should turn toward +X, yaw=%.3f" % player.get_visual_yaw())
		_check(absf(camera.global_position.x - player.global_position.x) < 0.25, "Camera should follow player X position (camera %.2f player %.2f)" % [camera.global_position.x, player.global_position.x])
		_check(camera.global_position.z > player.global_position.z + 3.0, "Camera should remain on the +Z side of the player after strafing")
		player.set_local_input_state(PlayerInputState.new())
		await _step_local(player, 20)

		rig.set_orbit(0.0, deg_to_rad(20.0))
		rig.orbit(Vector2(100.0, 0.0))
		_check(absf(rig.get_yaw() - (-0.25)) < 0.0001, "Mouse X orbit should change yaw by -100*sensitivity=-0.25, got %.4f" % rig.get_yaw())
		rig.orbit(Vector2(0.0, 100000.0))
		_check(is_equal_approx(rig.get_pitch(), deg_to_rad(rig.max_pitch_degrees)), "Pitch should clamp to max %.1f°" % rig.max_pitch_degrees)
		rig.orbit(Vector2(0.0, -100000.0))
		_check(is_equal_approx(rig.get_pitch(), deg_to_rad(rig.min_pitch_degrees)), "Pitch should clamp to min %.1f°" % rig.min_pitch_degrees)
		rig.set_orbit(0.0, deg_to_rad(20.0))

		rig.set_distance(5.5, true)
		rig.zoom_by(-100.0)
		_check(is_equal_approx(rig.get_target_distance(), rig.min_distance), "Zoom in should clamp to min distance 2.5m")
		rig.zoom_by(100.0)
		_check(is_equal_approx(rig.get_target_distance(), rig.max_distance), "Zoom out should clamp to max distance 9.0m")
		rig.set_distance(5.5, true)
		await _step_local(player, 10)

		player.global_position = Vector3(0.0, 0.05, 18.5)
		player.velocity = Vector3.ZERO
		await _step_local(player, 8)
		await _step_idle(2)
		rig.set_orbit(0.0, deg_to_rad(20.0))
		rig.set_distance(5.5, true)
		await _step_idle(3)
		var wall_pivot: Vector3 = rig.get_pivot_position()
		var wall_camera_distance: float = camera.global_position.distance_to(wall_pivot)
		_check(camera.global_position.z < 20.0, "Camera collision should keep camera in front of south wall (z<20), got z=%.3f" % camera.global_position.z)
		_check(wall_camera_distance < 3.0, "Camera collision should shorten distance from 5.5m, got %.3f" % wall_camera_distance)
		_check(wall_camera_distance >= 0.5, "Camera collision should stay at least 0.5m from the pivot, got %.3f" % wall_camera_distance)

		player.queue_free()
		await process_frame
		await process_frame
		await _free_arena()
		print("  Orbit, pitch clamp, zoom clamp, follow independence, and wall pull-in verified")


func _check_input_handling() -> void:
	print("\n[7] Runtime input handling")
	var player := _spawn_player(Vector3.ZERO, _test_root)
	await process_frame
	player.assign_network_id(NetworkIdAllocator.new().allocate())
	player.acquire_local_authority()
	var input_node := player.get_player_input()
	var rig: Node3D = player.get_camera_rig()
	_check(input_node != null and rig != null, "Player input and camera rig must exist")
	if input_node == null or rig == null:
		player.free()
		return
	_check(input_node.is_input_enabled(), "Local authority should enable input")
	_check(not input_node.is_mouse_captured(), "Local authority should leave the cursor available for UI; camera orbit starts with right mouse")
	rig.smooth_rotation = false
	rig.set_orbit(0.0, deg_to_rad(20.0))
	rig.set_distance(5.5, true)

	Input.action_press("move_forward")
	Input.action_press("sprint")
	Input.action_press("jump")
	var sampled := PlayerInputState.new()
	input_node.sample_input(sampled, rig)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	Input.action_release("jump")
	_check(sampled.move.y < -0.9 and absf(sampled.move.x) < 0.01, "move_forward action should sample as forward (-Y), got %s" % str(sampled.move))
	_check(sampled.sprint, "sprint action should sample as true")
	_check(sampled.jump, "jump action should sample as just-pressed true")
	_check(sampled.sequence == 1, "sample_input should produce sequence 1, got %d" % sampled.sequence)
	_check(is_equal_approx(sampled.camera_yaw, rig.get_yaw()), "sample_input should stamp the camera yaw")

	var orbit_press := InputEventMouseButton.new()
	orbit_press.button_index = MOUSE_BUTTON_RIGHT
	orbit_press.pressed = true
	input_node._unhandled_input(orbit_press)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(100.0, 0.0)
	input_node._unhandled_input(motion)
	_check(absf(rig.get_yaw() - (-0.25)) < 0.0001, "Right-button mouse motion should orbit yaw by -100*sensitivity, got %.4f" % rig.get_yaw())
	var orbit_release := InputEventMouseButton.new()
	orbit_release.button_index = MOUSE_BUTTON_RIGHT
	orbit_release.pressed = false
	input_node._unhandled_input(orbit_release)
	var yaw_after_orbit_release: float = rig.get_yaw()
	input_node._unhandled_input(motion)
	_check(is_equal_approx(rig.get_yaw(), yaw_after_orbit_release), "Mouse motion after right-button release must not orbit the camera")

	var wheel_up := InputEventMouseButton.new()
	wheel_up.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel_up.pressed = true
	input_node._unhandled_input(wheel_up)
	_check(is_equal_approx(rig.get_target_distance(), 5.5 - input_node.zoom_step), "Mouse wheel up should zoom in one step, target=%.3f" % rig.get_target_distance())
	var wheel_down := InputEventMouseButton.new()
	wheel_down.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel_down.pressed = true
	input_node._unhandled_input(wheel_down)
	_check(is_equal_approx(rig.get_target_distance(), 5.5), "Mouse wheel down should zoom back out one step, target=%.3f" % rig.get_target_distance())

	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.physical_keycode = KEY_ESCAPE
	escape.pressed = true
	input_node._unhandled_input(escape)
	_check(not input_node.is_mouse_captured(), "Escape should leave the cursor released")
	_check(input_node.is_input_enabled(), "Escape must not disable keyboard/player input")
	var yaw_after_release: float = rig.get_yaw()
	input_node._unhandled_input(motion)
	_check(is_equal_approx(rig.get_yaw(), yaw_after_release), "Mouse motion after Escape release must not orbit the camera")

	player.release_local_authority()
	_check(not input_node.is_input_enabled() and not input_node.is_mouse_captured(), "Releasing authority must disable input and release mouse capture")
	player.queue_free()
	await process_frame
	await process_frame
	print("  Action sampling, right-button orbit, wheel zoom, and Escape handling verified")


func _check_networking_architecture() -> void:
	print("\n[8] Multiplayer-ready architecture")
	var allocator := NetworkIdAllocator.new()
	_check(allocator.allocate() == 1, "NetworkIdAllocator should allocate starting at 1")
	_check(allocator.allocate() == 2, "NetworkIdAllocator should allocate sequential IDs")
	_check(allocator.allocate() == 3, "NetworkIdAllocator should allocate unique IDs")
	allocator.reset()
	_check(allocator.allocate() == 1, "NetworkIdAllocator.reset should restart at 1")

	var input_state := PlayerInputState.new()
	input_state.move = Vector2(0.5, -1.0)
	input_state.sprint = true
	input_state.jump = true
	input_state.camera_yaw = 0.7
	input_state.sequence = 9
	var input_copy := input_state.duplicate_state()
	_check(input_copy.move.is_equal_approx(input_state.move) and input_copy.sprint and input_copy.jump and is_equal_approx(input_copy.camera_yaw, 0.7) and input_copy.sequence == 9, "PlayerInputState duplicate must copy all fields")
	input_state.move = Vector2.ZERO
	_check(input_copy.move.x == 0.5, "PlayerInputState duplicate must be independent")
	input_copy.reset()
	_check(input_copy.move == Vector2.ZERO and not input_copy.sprint and not input_copy.jump and input_copy.sequence == 0, "PlayerInputState.reset must clear all fields")

	var replication := PlayerReplicationState.new()
	replication.network_id = 77
	replication.position = Vector3(1.5, -2.25, 3.75)
	replication.velocity = Vector3(-0.5, 4.0, 2.0)
	replication.visual_yaw = 1.234
	replication.on_floor = false
	replication.sprinting = true
	replication.tick = 42
	var data := replication.to_dictionary()
	_check(data.size() == 7 and data.has("network_id") and data.has("position") and data.has("velocity") and data.has("visual_yaw") and data.has("on_floor") and data.has("sprinting") and data.has("tick"), "Replication dictionary must expose all seven fields")
	var roundtrip := PlayerReplicationState.from_dictionary(data)
	_check(roundtrip.network_id == 77 and roundtrip.position.is_equal_approx(replication.position) and roundtrip.velocity.is_equal_approx(replication.velocity), "Replication roundtrip must preserve id, position, and velocity")
	_check(is_equal_approx(roundtrip.visual_yaw, 1.234) and roundtrip.on_floor == false and roundtrip.sprinting and roundtrip.tick == 42, "Replication roundtrip must preserve yaw, floor, sprint, and tick")
	roundtrip.velocity = Vector3.ZERO
	_check(replication.velocity.is_equal_approx(Vector3(-0.5, 4.0, 2.0)), "Replication roundtrip must create an independent state")

	_check(PlayerController.AuthorityMode.has("LOCAL_PREDICTION"), "AuthorityMode.LOCAL_PREDICTION missing")
	_check(PlayerController.AuthorityMode.has("SERVER_SIMULATION"), "AuthorityMode.SERVER_SIMULATION missing")
	_check(PlayerController.AuthorityMode.has("REMOTE_PRESENTATION"), "AuthorityMode.REMOTE_PRESENTATION missing")

	var remote_a := _spawn_player(Vector3.ZERO, _test_root)
	var remote_b := _spawn_player(Vector3(2.0, 0.0, 0.0), _test_root)
	await process_frame
	_check(remote_a.get_network_id() == 0 and remote_b.get_network_id() == 0, "Spawned players must start without hardcoded network IDs")
	_check(remote_a.is_remote_presentation() and remote_b.is_remote_presentation(), "Fresh player instances must start in REMOTE_PRESENTATION")
	var remote_a_rig := remote_a.get_camera_rig()
	var remote_a_input := remote_a.get_player_input()
	_check(not remote_a_rig.is_camera_active() and not remote_a_rig.get_camera().current, "Remote player camera must start inactive")
	_check(not remote_a_input.is_input_enabled(), "Remote player input must start disabled")

	remote_a.acquire_local_authority()
	_check(remote_a.is_local_player(), "acquire_local_authority must enter LOCAL_PREDICTION")
	_check(remote_a.get_network_id() == int(remote_a.get_instance_id()) and remote_a.get_network_id() > 0, "Unassigned local authority must fall back to unique instance ID, got %d" % remote_a.get_network_id())
	_check(remote_a_rig.is_camera_active() and remote_a_rig.get_camera().current, "Local authority must activate its camera")
	_check(remote_a_input.is_input_enabled(), "Local authority must enable its input")

	var sample_state := PlayerInputState.new()
	var sequence_before := sample_state.sequence
	remote_a_input.sample_input(sample_state, remote_a_rig)
	_check(sample_state.sequence == sequence_before + 1, "PlayerInput.sample_input should increment sequence")
	_check(is_equal_approx(sample_state.camera_yaw, remote_a_rig.get_yaw()), "PlayerInput.sample_input should stamp camera yaw")

	remote_b.acquire_local_authority()
	_check(remote_b.is_local_player(), "Second local authority should enter LOCAL_PREDICTION")
	_check(remote_b.get_network_id() == int(remote_b.get_instance_id()), "Second unassigned local authority should use its own instance ID")
	_check(remote_b.get_network_id() != remote_a.get_network_id(), "Unassigned local player IDs must be unique")
	remote_a.release_local_authority()
	_check(remote_a.is_remote_presentation(), "release_local_authority must enter REMOTE_PRESENTATION")
	_check(not remote_a_rig.is_camera_active() and not remote_a_rig.get_camera().current, "Released player camera must deactivate")
	_check(not remote_a_input.is_input_enabled(), "Released player input must deactivate")

	var shared_allocator := NetworkIdAllocator.new()
	remote_a.assign_network_id(shared_allocator.allocate())
	remote_b.assign_network_id(shared_allocator.allocate())
	_check(remote_a.get_network_id() == 1 and remote_b.get_network_id() == 2, "Allocator should assign unique network IDs 1 and 2")
	remote_b.set_authority_mode(PlayerController.AuthorityMode.SERVER_SIMULATION)
	_check(remote_b.authority_mode == PlayerController.AuthorityMode.SERVER_SIMULATION, "Server simulation authority mode must stick")
	_check(not remote_b.get_player_input().is_input_enabled() and not remote_b.get_camera_rig().is_camera_active(), "Server simulation must not sample local input or camera")
	remote_b.set_authority_mode(PlayerController.AuthorityMode.REMOTE_PRESENTATION)
	_check(remote_b.is_remote_presentation(), "Player should be switchable back to remote presentation")

	var remote_target := _spawn_player(Vector3.ZERO, _test_root)
	await process_frame
	_check(remote_target.is_remote_presentation(), "Remote test player must start as REMOTE_PRESENTATION")
	var first_state := PlayerReplicationState.new()
	first_state.network_id = 77
	first_state.position = Vector3(1.0, 0.5, 1.0)
	first_state.visual_yaw = 0.5
	first_state.on_floor = true
	first_state.tick = 1
	remote_target.apply_replication_state(first_state)
	_check(remote_target.get_network_id() == 77, "Remote state should fill an unassigned network ID, got %d" % remote_target.get_network_id())
	_check(remote_target.global_position.distance_to(Vector3(1.0, 0.5, 1.0)) < 0.001, "First remote state should snap into place")

	var second_state := PlayerReplicationState.new()
	second_state.network_id = 77
	second_state.position = Vector3(3.0, 2.0, 2.0)
	second_state.velocity = Vector3(1.0, 0.5, 0.0)
	second_state.visual_yaw = 1.0
	second_state.on_floor = false
	second_state.sprinting = true
	second_state.tick = 2
	remote_target.apply_replication_state(second_state)
	await _step_physics(2)
	var interpolated_position := remote_target.global_position
	_check(interpolated_position.x > 1.0 and interpolated_position.x < 3.0, "Remote presentation should interpolate toward authoritative position, x=%.3f" % interpolated_position.x)
	_check(interpolated_position.y > 0.5 and interpolated_position.y < 2.0, "Remote interpolation should advance Y toward target, y=%.3f" % interpolated_position.y)
	await _step_physics(50)
	_check(remote_target.global_position.distance_to(second_state.position) < 0.05, "Remote presentation should converge to authoritative position, got %s" % str(remote_target.global_position))
	_check(absf(remote_target.global_position.y - 2.0) < 0.05, "Remote presentation must not apply local gravity, y=%.3f" % remote_target.global_position.y)
	_check(remote_target.velocity.is_equal_approx(second_state.velocity), "Remote presentation should mirror authoritative velocity, got %s" % str(remote_target.velocity))
	_check(is_equal_approx(remote_target.get_presentation().rotation.y, 1.0), "Remote presentation should apply authoritative visual yaw, got %.3f" % remote_target.get_presentation().rotation.y)
	_check(remote_target.get_remote_state().tick == 2 and remote_target.get_remote_state().network_id == 77, "Remote state should preserve tick and network ID")
	_check(remote_target.get_presentation().get_current_state() == "Jump", "Remote airborne state with upward velocity should present Jump, got " + remote_target.get_presentation().get_current_state())

	remote_a.queue_free()
	remote_b.queue_free()
	remote_target.queue_free()
	await process_frame
	await process_frame
	print("  IDs, state serialization, authority modes, local ownership, and remote presentation verified")


func _check_main_integration() -> void:
	print("\n[9] Main scene integration")
	var main_scene := load(MAIN_SCENE) as PackedScene
	var main := main_scene.instantiate() as MainScene
	_test_root.add_child(main)
	await process_frame
	await process_frame
	var player: PlayerController = main.get_local_player()
	_check(player != null, "Main scene should spawn a local player")
	if player == null:
		main.queue_free()
		await process_frame
		return
	_check(player.is_local_player(), "Main-spawned player should have local authority")
	_check(player.get_network_id() == 1, "Main allocator should assign first player ID 1, got %d" % player.get_network_id())
	_check(main.get_spawned_player_count() == 1, "Main scene should spawn exactly one local player")
	_check(main.spawn_local_player() == player and main.get_spawned_player_count() == 1, "spawn_local_player should be idempotent")
	var spawn := main.get_node("World/PlayerSpawn") as Marker3D
	_check(spawn != null, "Main scene needs World/PlayerSpawn")
	_check(player.get_parent() == main.get_node("World"), "Player should be parented to World")
	var rig: Node3D = player.get_camera_rig()
	_check(rig != null and rig.is_camera_active() and rig.get_camera().current, "Main local player camera must be active")
	_check(player.get_player_input().is_input_enabled(), "Main local player input must be enabled")
	await _step_physics(24)
	await _step_idle(2)
	if spawn != null:
		_check(absf(player.global_position.x - spawn.global_position.x) < 0.05 and absf(player.global_position.z - spawn.global_position.z) < 0.1, "Player should spawn at PlayerSpawn X/Z, got %s" % str(player.global_position))
	_check(player.is_on_floor(), "Main-spawned player should settle onto the arena floor")
	_check(absf(player.global_position.y) < 0.12, "Main-spawned player should stand at floor height, y=%.3f" % player.global_position.y)

	var hud := main.get_node_or_null("WorldHud") as WorldHud
	_check(hud != null and hud._player == player, "World HUD must bind to the spawned player")
	if hud != null:
		_check(hud._name_label != null and hud._name_label.text == "Wanderer", "World HUD name should be Wanderer")
		_check(hud._meta_label != null and hud._meta_label.text.contains("Lv. 1"), "World HUD level should be Lv. 1")
		_check(hud._hp_label != null and hud._hp_label.text == "HP: %d / %d" % [player.get_hit_points(), player.get_max_hit_points()], "World HUD HP should match player vitals")
		player.set_vitals(64, 100, 21, 50)
		_check(hud._hp_label != null and hud._hp_label.text == "HP: 64 / 100", "World HUD HP should update from player signal")
		player.set_character_identity("Aria", 5, "Knight")
		_check(hud._name_label != null and hud._name_label.text == "Aria", "World HUD name should update from player signal")
		_check(hud._meta_label != null and hud._meta_label.text.contains("Lv. 5") and hud._meta_label.text.contains("Knight"), "World HUD level and class should update from player signal")

	main.queue_free()
	await process_frame
	await process_frame
	print("  Headless main scene spawned, settled, camera/HUD bound, and updated correctly")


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
