extends SceneTree

const SHOT_DIR := "res://docs/testing/screenshots"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate() as MainScene
	root.add_child(main)
	for _i in 10:
		await process_frame
	var player := main.get_local_player()
	player.set_device_input_enabled(false)
	var rig := player.get_camera_rig()
	rig.set_orbit(0.0, deg_to_rad(20.0))
	rig.set_distance(5.5, true)
	player.set_local_input_state(PlayerInputState.new())
	await create_timer(0.5).timeout
	await _save_shot("phase1_player_idle.png")

	var run_state := PlayerInputState.new()
	run_state.move = Vector2(0.0, -1.0)
	run_state.sprint = true
	player.set_local_input_state(run_state)
	await create_timer(0.9).timeout
	await _save_shot("phase1_player_sprint.png")

	var jump_state := PlayerInputState.new()
	jump_state.jump = true
	player.set_local_input_state(jump_state)
	await create_timer(0.1).timeout
	jump_state.jump = false
	player.set_local_input_state(jump_state)
	await create_timer(0.28).timeout
	await _save_shot("phase1_player_jump.png")
	print("capture_final_position=", player.global_position, " state=", player.get_presentation().get_current_state(), " on_floor=", player.is_on_floor())
	quit(0)


func _save_shot(file_name: String) -> void:
	await process_frame
	var image := root.get_texture().get_image()
	var save_path := ProjectSettings.globalize_path(SHOT_DIR + "/" + file_name)
	var save_error := image.save_png(save_path)
	print("saved=", save_path, " error=", save_error, " size=", image.get_size())
