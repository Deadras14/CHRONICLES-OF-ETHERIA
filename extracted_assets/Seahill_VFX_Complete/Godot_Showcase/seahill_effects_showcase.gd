extends Node3D
const Effects = preload("res://addons/seahill_vfx/seahill_effects_vfx.gd")
const VFX = preload("res://addons/seahill_vfx/vfx.gd")
const Presets = preload("res://addons/seahill_vfx/spell_presets.gd")
const TutorialSpotlight = preload("res://addons/seahill_vfx/effects/tutorial_spotlight/tutorial_spotlight.gd")
const TravelWaypoint = preload("res://addons/seahill_vfx/effects/travel_waypoint/travel_waypoint.gd")
const EnemySelectionRing = preload("res://addons/seahill_vfx/effects/enemy_selection/enemy_selection_ring.gd")
const MovementPath = preload("res://addons/seahill_vfx/effects/movement_path/movement_path.gd")
const UIFocus = preload("res://addons/seahill_vfx/effects/ui_focus/ui_focus.gd")
var choice: OptionButton
var preview: Node3D
var replay_timer: Timer
var slow := false
var caster_dummy: Node3D
var target_dummy: Node3D
var species_preview: Node3D
var waypoint_portal: Node3D
var path_effect: Node3D
var ui_focus_preview: Control
var path_preview_clock := 0.0
var movement_preview_route := PackedVector3Array()
var _path_preview_refresh := 0.0
var _path_preview_was_fading := false
var world_env: WorldEnvironment
var key_light: DirectionalLight3D
var ground: MeshInstance3D
var camera: Camera3D
var kit_environment: Environment
var game_environment: Environment
var game_conditions := false
var moving_target := false
var target_home := Vector3(2, 0, 0)
var target_clock := 0.0
var _base_hold := 2.5
var _tour_timer: Timer
var _tour_step := -1
var _entries: Array[Dictionary] = []

# The studio frame: 9.434 metres back along (0, 0.53, 0.848), aimed at the board
# centre. Small effects are framed from here so the look stays as approved; an
# area spell that covers 13 metres is judged from far enough out to see whole,
# because a clipped shell cannot tell you whether it matches the rules.
const BOARD_DIR := Vector3(0, 0.52999, 0.84799)
const BOARD_FOCUS := Vector3(0, 0, 0.5)
const BOARD_MIN_DISTANCE := 9.434
## One metre per tile, and the plane is wide enough that a full 100-foot line
## still lands on floor. The board is the measuring stick for an area spell.
const BOARD_TILES := 44.0
## A replay gap shorter than a composition's own hold stacks a second copy of the
#  same spell on top of the first, which reads as busy rather than long.
const DEFAULT_HOLD := 2.4
const HOLD_SECONDS := {
	"fireball": 2.0,
	"lightning_bolt": 1.8,
	"concentration": 7.2,
}
const TOUR_STEP := 2.6
var _tour := false

# JadeFrost's outdoor lighting, copied from scripts/world/level_stage.gd so the
# kit can be judged under the light it ships in rather than a studio dark.
const GAME_BG := Color(0.26, 0.32, 0.42)
const GAME_AMBIENT := Color(0.42, 0.50, 0.64)
const GAME_SUN := Color(1.0, 0.92, 0.76)
const SNOW_TILE := Color(0.72, 0.77, 0.86)
const SNOW_GROUT := Color(0.55, 0.61, 0.72)
const STUDIO_TILE := Color(0.085, 0.13, 0.16)
const STUDIO_GROUT := Color(0.025, 0.05, 0.07)

func _ready() -> void:
	world_env = get_node_or_null("WorldEnvironment")
	key_light = get_node_or_null("KeyLight")
	ground = get_node_or_null("Ground")
	camera = get_node_or_null("Camera3D")
	kit_environment = world_env.environment if world_env != null else null
	preview = Node3D.new()
	preview.name = "Preview"
	add_child(preview)
	caster_dummy = _make_dummy(Vector3(-2, 0, 0), Color(0.28, 0.48, 0.56))
	target_dummy = _make_dummy(Vector3(2, 0, 0), Color(0.5, 0.35, 0.4))
	species_preview = _make_species_preview()
	waypoint_portal = _make_waypoint_portal()
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 18)
	canvas.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	var title := Label.new()
	title.text = "SEAHILL VFX  |  Interactive preview"
	column.add_child(title)
	choice = OptionButton.new()
	choice.custom_minimum_size.x = 280
	_entries = _build_sorted_entries()
	for entry in _entries:
		choice.add_item(String(entry["label"]))
	column.add_child(choice)
	# Choosing a row has to play it. The list used to only move its own label, so
	# the board kept showing whatever was played last: pick Chill Touch after the
	# button-focus demo and you get the demo, under a name that never cast.
	choice.item_selected.connect(func(_index): play_selected())
	var play_button := Button.new()
	play_button.text = "Play / replay"
	play_button.pressed.connect(play_selected)
	column.add_child(play_button)
	var controls := HBoxContainer.new()
	column.add_child(controls)
	var loop_button := CheckButton.new()
	loop_button.text = "Loop"
	controls.add_child(loop_button)
	var slow_button := CheckButton.new()
	slow_button.text = "Slow motion"
	controls.add_child(slow_button)
	replay_timer = Timer.new()
	replay_timer.wait_time = _base_hold
	replay_timer.ignore_time_scale = true
	replay_timer.timeout.connect(func(): if choice.selected not in [_spotlight_index(), _waypoint_index(), _enemy_selection_index(), _movement_path_index(), _ui_focus_index()]: play_selected())
	add_child(replay_timer)
	loop_button.toggled.connect(func(enabled):
		if enabled:
			_apply_replay_interval()
			replay_timer.start()
		else: replay_timer.stop())
	slow_button.toggled.connect(func(enabled):
		slow = enabled
		Engine.time_scale = 0.35 if enabled else 1.0
		_apply_replay_interval()
		if not replay_timer.is_stopped(): replay_timer.start())
	# Two previews that decide whether an effect is actually good: the game's own
	# lighting, and a target that walks. Additive glow that reads on the studio
	# floor disappears on snow, and a position-baked effect that looked fine on a
	# dummy standing still misses the moment it moves.
	var fidelity := HBoxContainer.new()
	column.add_child(fidelity)
	var game_light := CheckButton.new()
	game_light.text = "JadeFrost light"
	game_light.tooltip_text = "Snow floor, filmic tonemap, glow, fog and the game's sun energy. Effects must survive this."
	fidelity.add_child(game_light)
	var mover := CheckButton.new()
	mover.text = "Moving target"
	mover.tooltip_text = "The far dummy strafes. Anything that is not attached to it visibly falls behind."
	fidelity.add_child(mover)
	game_light.toggled.connect(_set_game_conditions)
	mover.toggled.connect(func(enabled):
		moving_target = enabled
		if not enabled:
			target_dummy.position = target_home)
	var hint := Label.new()
	hint.text = """Effects are visual only. Focus and movement path animate continuously. Left and right step the list, space replays, T walks every row. Each row is framed wide enough to show its whole area."""
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(280, 0)
	column.add_child(hint)
	# The scene's material carries the shader's own defaults, which were tuned for
	# a 12 metre plane. Repaint the studio floor so one tile is one metre now that
	# the board is wide enough to hold a 100-foot line.
	_set_floor(STUDIO_TILE, STUDIO_GROUT, BOARD_TILES, 0.3, 0.8)
	ui_focus_preview = _make_ui_focus_preview()
	var preview_movement_path := OS.get_cmdline_user_args().has("--movement-path-preview")
	choice.select(_movement_path_index() if preview_movement_path else _spotlight_index())
	play_selected()
	if OS.get_cmdline_user_args().has("--tour"):
		# A capture pass cannot click a control drawn inside a WebGL canvas, so the
		# board walks itself and prints the row it plays.
		_set_tour(true)


## Step the board through every row and say which one is up.
func _tour_next() -> void:
	_tour_step = (_tour_step + 1) % choice.item_count
	var label := choice.get_item_text(_tour_step)
	choice.select(_tour_step)
	print("TOUR %d %s" % [_tour_step, label])
	play_selected()
	if _tour_timer != null:
		_tour_timer.wait_time = _hold_for(label) * (1.0 / Engine.time_scale)


## Left and right pick a row, space replays the current one. The keyboard path is
## read in _input because an OptionButton that holds focus swallows those keys
## from _unhandled_key_input, and a walkthrough should not depend on focus.
func _input(event: InputEvent) -> void:
	if event is not InputEventKey or not event.pressed:
		return
	# T is the tour switch. A browser build cannot be handed a command line, so the
	# same walkthrough has to be reachable from the keyboard.
	if event.keycode == KEY_T:
		_set_tour(not _tour)
		return
	if _tour:
		return
	# While the list is open the popup is doing the navigating; do not move it twice.
	if choice.get_popup().visible:
		return
	if event.keycode == KEY_SPACE:
		play_selected()
	elif event.keycode == KEY_LEFT:
		choice.select((choice.selected - 1 + choice.item_count) % choice.item_count)
		play_selected()
	elif event.keycode == KEY_RIGHT:
		choice.select((choice.selected + 1) % choice.item_count)
		play_selected()


## Start or stop the self-walkthrough. Turning it off leaves the board showing the
## row that was last played rather than leaving a hole where the effect was.
func _set_tour(enabled: bool) -> void:
	_tour = enabled
	if enabled:
		if _tour_timer == null:
			_tour_timer = Timer.new()
			_tour_timer.one_shot = false
			_tour_timer.wait_time = TOUR_STEP
			_tour_timer.timeout.connect(_tour_next)
			add_child(_tour_timer)
		_tour_timer.start()
		_tour_next()
	elif _tour_timer != null:
		_tour_timer.stop()


## The gap a loop waits before replaying, stretched by slow motion because the
## timer deliberately ignores time_scale.
func _apply_replay_interval() -> void:
	replay_timer.wait_time = _base_hold * (1.0 / Engine.time_scale)


func _hold_for(spell_name: String) -> float:
	var key := spell_name.replace(" ", "_").to_lower()
	return float(HOLD_SECONDS.get(key, DEFAULT_HOLD)) + 0.6


## Pull the board back until an effect fits in frame. Framing is set on every
## play rather than restored, so no row can inherit another row's camera.
func _frame_board(focus: Vector3, span: float) -> void:
	if camera == null:
		return
	var dist := maxf(BOARD_MIN_DISTANCE, span * 0.95 + 5.0)
	camera.position = focus + BOARD_DIR * dist
	camera.look_at(focus, Vector3.UP)

func play_selected() -> void:
	var index := choice.selected
	if index < 0 or index >= _entries.size():
		return
	var entry := _entries[index]
	var entry_id: String = entry["id"]
	var origin := Vector3(-2, 0, 0)
	var target := Vector3(2, 0, 0)
	_clear_preview()
	# Every play starts from a clean board: the dummies back on their marks, the
	# camera at the studio frame. Rows that need something else set it themselves,
	# so none of them can inherit the state of the row played before.
	_frame_board(BOARD_FOCUS, 4.0)
	_base_hold = DEFAULT_HOLD
	caster_dummy.visible = true
	target_dummy.visible = true
	caster_dummy.position = origin
	target_dummy.position = target
	species_preview.visible = false
	waypoint_portal.visible = false
	if entry_id == "spotlight":
		caster_dummy.visible = false
		target_dummy.visible = false
		species_preview.visible = true
		var spotlight := TutorialSpotlight.create()
		spotlight.name = "TutorialSpeciesSpotlight"
		spotlight.radius = 0.88
		spotlight.height = 3.2
		preview.add_child(spotlight)
		spotlight.global_position = species_preview.global_position
		return
	if entry_id == "waypoint":
		caster_dummy.visible = false
		target_dummy.visible = false
		waypoint_portal.visible = true
		var guide := TravelWaypoint.create()
		guide.name = "TravelWaypoint"
		guide.length = 5.2
		guide.width = 1.5
		preview.add_child(guide)
		guide.global_position = Vector3(0.0, 0.0, 2.45)
		guide.look_at(Vector3(0.0, 0.0, -2.7), Vector3.UP)
		return
	if entry_id == "enemy_selection":
		caster_dummy.visible = false
		target_dummy.visible = true
		target_dummy.position = Vector3.ZERO
		var selection := EnemySelectionRing.create()
		selection.name = "EnemySelectionRing"
		preview.add_child(selection)
		selection.global_position = target_dummy.global_position
		return
	if entry_id == "ui_focus":
		ui_focus_preview.visible = true
		return
	if entry_id == "movement_path":
		caster_dummy.visible = true
		target_dummy.visible = true
		caster_dummy.position = Vector3(-3.0, 0.0, 2.45)
		target_dummy.position = Vector3(2.35, 0.0, -2.35)
		movement_preview_route = _make_movement_preview_route()
		path_effect = MovementPath.create()
		path_effect.name = "MovementPathPreview"
		path_effect.width = 0.70
		preview.add_child(path_effect)
		path_effect.set_path(movement_preview_route)
		path_preview_clock = 0.0
		_path_preview_refresh = 0.0
		_path_preview_was_fading = false
		return
	caster_dummy.position = origin
	match entry_id:
		"damage": VFX.hit(preview, target, 7, true)
		"healing": VFX.heal(preview, target, 4)
		"arrow": Effects.projectile(preview, origin, target, "arrow", 0.6)
		_:
			var key := entry_id
			if key in ["chill_touch", "cure_wounds", "divine_smite"]:
				origin = target + Vector3(-0.85, 0, 0)
				caster_dummy.position = origin
			# Area presets are given the radius the rules actually damage, so the
			# preview covers the same ground a real cast would.
			var preview_size := 3.0
			if key in ["burning_hands", "thunderwave"]:
				preview_size = origin.distance_to(target) + 0.35
			elif key == "fireball":
				preview_size = 6.1 # 20-foot-radius Sphere
				# The scorch mark spreads wider than the shell and both sit on the
				# point aimed, so the frame has to hold the burned record as well
				# as the fire, or the preview shows a clipped circle and teaches
				# nothing about whether the area is right.
				_frame_board(target, preview_size * 2.3)
			elif key == "lightning_bolt":
				# The board's full run. A real cast passes the Line's length
				# (30.5 m for 100 feet), which is what the stroke now follows; the
				# preview keeps it to 9 so one board can hold the whole cast, and
				# the kink spacing scales with whatever length it is handed.
				preview_size = 9.0
				_frame_board(origin + Vector3(preview_size * 0.5, 0, 0), preview_size + 4.0)
			_base_hold = _hold_for(key)
			target_dummy.position = target
			target_home = target
			target_clock = 0.0
			Presets.play(preview, key, origin, target, preview_size, true, "wizard", target_dummy)


func _is_preset_index(index: int) -> bool:
	return index >= 0 and index < _entries.size() and String(_entries[index]["kind"]) == "preset"


## Swap the whole board between the studio look and the shipped game's outdoor
## lighting. The kit's own defaults are restored from the scene resource, so
## turning this off returns the exact original state.
func _set_game_conditions(enabled: bool) -> void:
	game_conditions = enabled
	if enabled:
		if game_environment == null:
			game_environment = _make_game_environment()
		if world_env != null:
			world_env.environment = game_environment
		if key_light != null:
			key_light.light_color = GAME_SUN
			key_light.light_energy = 0.60
			key_light.rotation_degrees = Vector3(-45, 38, 0)
			key_light.shadow_enabled = true
			key_light.shadow_blur = 2.5
			key_light.shadow_opacity = 0.75
		# JadeFrost draws its map in 1 metre glyphs, so the game floor keeps one
		# tile per metre. The board doubles as the ruler an area spell is checked
		# against: a 20-foot Fireball has to cover six tiles.
		_set_floor(SNOW_TILE, SNOW_GROUT, BOARD_TILES, 0.34, 0.95)
	else:
		if world_env != null and kit_environment != null:
			world_env.environment = kit_environment
		if key_light != null:
			key_light.light_color = Color(1, 1, 1)
			key_light.light_energy = 1.25
			key_light.rotation = Vector3(-0.75, -0.45, 0)
			key_light.shadow_enabled = false
		_set_floor(STUDIO_TILE, STUDIO_GROUT, BOARD_TILES, 0.3, 0.8)


func _make_game_environment() -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = GAME_BG
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = GAME_AMBIENT
	env.ambient_light_energy = 0.38
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.88
	env.tonemap_white = 1.3
	env.ssao_enabled = true
	env.ssao_radius = 1.5
	env.ssao_intensity = 2.4
	env.ssao_power = 1.4
	env.ssao_detail = 0.5
	env.glow_enabled = true
	env.glow_bloom = 0.12
	env.glow_intensity = 0.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.30, 0.36, 0.46)
	env.fog_density = 0.015
	env.fog_sky_affect = 0.7
	# Fog depth is measured from the camera, and an area spell is framed from far
	# enough out to sit inside it. Begin past the widest framing so pulling the
	# board back does not put a haze over the effect being judged.
	env.fog_depth_begin = 34.0
	env.fog_depth_end = 68.0
	return env


func _set_floor(tile: Color, grout: Color, tiles: float, blotch: float, texture_rough: float) -> void:
	var material := ground.material_override if ground != null else null
	if material is ShaderMaterial:
		material.set_shader_parameter("tile_color", tile)
		material.set_shader_parameter("grout_color", grout)
		material.set_shader_parameter("grid", tiles)
		material.set_shader_parameter("mottle", blotch)
		material.set_shader_parameter("rough", texture_rough)


func _build_sorted_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = [
		{"id": "damage", "label": "Damage", "kind": "builtin"},
		{"id": "healing", "label": "Healing", "kind": "builtin"},
		{"id": "arrow", "label": "Arrow", "kind": "builtin"},
	]
	for key in Presets.PRESETS:
		entries.append({"id": String(key), "label": String(key).replace("_", " ").capitalize(), "kind": "preset"})
	entries.append_array([
		{"id": "spotlight", "label": "Tutorial spotlight", "kind": "special"},
		{"id": "waypoint", "label": "Travel waypoint", "kind": "special"},
		{"id": "enemy_selection", "label": "Enemy selection ring", "kind": "special"},
		{"id": "movement_path", "label": "Movement path", "kind": "special"},
		{"id": "ui_focus", "label": "Tutorial button focus", "kind": "special"},
	])
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a["label"]).nocasecmp_to(String(b["label"])) < 0
	)
	return entries


func _index_of(id: String) -> int:
	for i in _entries.size():
		if String(_entries[i]["id"]) == id:
			return i
	return -1


func _spotlight_index() -> int:
	return _index_of("spotlight")


func _waypoint_index() -> int:
	return _index_of("waypoint")


func _enemy_selection_index() -> int:
	return _index_of("enemy_selection")


func _movement_path_index() -> int:
	return _index_of("movement_path")


func _ui_focus_index() -> int:
	return _index_of("ui_focus")


func _make_ui_focus_preview() -> Control:
	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.visible = false
	layer.add_child(overlay)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -270.0
	panel.offset_top = -88.0
	panel.offset_right = 270.0
	panel.offset_bottom = 88.0
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.035, 0.045, 0.075, 0.92)
	panel_style.border_color = Color(0.60, 0.43, 0.20, 0.9)
	panel_style.set_border_width_all(2)
	panel_style.set_corner_radius_all(10)
	panel_style.content_margin_left = 20.0
	panel_style.content_margin_right = 20.0
	panel_style.content_margin_top = 12.0
	panel_style.content_margin_bottom = 12.0
	panel.add_theme_stylebox_override("panel", panel_style)
	overlay.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)
	var heading := Label.new()
	heading.text = "SHAPE-AWARE TUTORIAL FOCUS"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_color_override("font_color", Color(1.0, 0.84, 0.57))
	column.add_child(heading)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 36)
	column.add_child(row)
	var samples := [
		["ARCANE", Vector2(112.0, 58.0), 14.0, UIFocus.Shape.ROUNDED_RECT],
		["✦", Vector2(72.0, 72.0), 36.0, UIFocus.Shape.CIRCLE],
		["CAST", Vector2(148.0, 58.0), 29.0, UIFocus.Shape.PILL],
	]
	for sample in samples:
		var button := Button.new()
		button.text = sample[0]
		button.custom_minimum_size = sample[1]
		button.add_theme_color_override("font_color", Color(1.0, 0.88, 0.68))
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.12, 0.085, 0.055, 1.0)
		style.border_color = Color(0.69, 0.50, 0.25, 1.0)
		style.set_border_width_all(2)
		style.set_corner_radius_all(int(sample[2]))
		button.add_theme_stylebox_override("normal", style)
		row.add_child(button)
		UIFocus.attach(button, sample[3])
	return overlay


func _process(delta: float) -> void:
	if choice == null:
		return
	# A strafe is the test a standing dummy cannot give: an effect aimed at a
	# position visibly falls behind, while an attached one goes with the target.
	if moving_target and _is_preset_index(choice.selected):
		target_clock += delta
		target_dummy.position = target_home + Vector3(sin(target_clock * 1.1) * 2.1, 0.0, sin(target_clock * 0.55) * 1.1)
	if choice.selected != _movement_path_index() or not is_instance_valid(path_effect):
		return
	path_preview_clock += delta
	if movement_preview_route.size() < 2:
		return
	const TRAVEL_SECONDS := 5.0
	const CYCLE_SECONDS := 6.25
	const FADE_SECONDS := 0.5
	var phase := fposmod(path_preview_clock, CYCLE_SECONDS)
	var progress := clampf(phase / TRAVEL_SECONDS, 0.0, 1.0)
	var segment_lengths := PackedFloat32Array()
	var route_length := 0.0
	for i in range(1, movement_preview_route.size()):
		var segment_length := movement_preview_route[i - 1].distance_to(movement_preview_route[i])
		segment_lengths.append(segment_length)
		route_length += segment_length
	var distance := progress * route_length
	var segment_index := 0
	while segment_index < segment_lengths.size() - 1 and distance > segment_lengths[segment_index]:
		distance -= segment_lengths[segment_index]
		segment_index += 1
	var local_progress := distance / maxf(segment_lengths[segment_index], 0.001)
	var actor_position := movement_preview_route[segment_index].lerp(movement_preview_route[segment_index + 1], local_progress)
	caster_dummy.position = actor_position
	target_dummy.position = movement_preview_route[movement_preview_route.size() - 1]
	if phase >= TRAVEL_SECONDS:
		if not _path_preview_was_fading:
			path_effect.call("fade_out", FADE_SECONDS)
			_path_preview_was_fading = true
		if phase >= TRAVEL_SECONDS + FADE_SECONDS:
			path_effect.call("clear_path")
			caster_dummy.position = movement_preview_route[0]
		return
	if _path_preview_was_fading:
		# The actor resets only after the old cue has disappeared. The next
		# replay always starts at the route origin and moves toward its goal.
		path_effect.call("set_path", movement_preview_route)
		_path_preview_refresh = 0.0
		_path_preview_was_fading = false
		return
	_path_preview_refresh += delta
	if _path_preview_refresh < 0.12:
		return
	_path_preview_refresh = 0.0
	var remaining_route := PackedVector3Array([actor_position])
	if segment_index + 1 < movement_preview_route.size():
		if local_progress < 0.999:
			remaining_route.append(movement_preview_route[segment_index + 1])
		for i in range(segment_index + 2, movement_preview_route.size()):
			remaining_route.append(movement_preview_route[i])
	path_effect.call("set_path", remaining_route)


func _make_movement_preview_route() -> PackedVector3Array:
	# A smooth, readable navigation arc with a clear source and destination.
	var start := Vector3(-3.0, 0.0, 2.45)
	var control_a := Vector3(-2.0, 0.0, 0.0)
	var control_b := Vector3(0.15, 0.0, -0.85)
	var finish := Vector3(2.35, 0.0, -2.35)
	var route := PackedVector3Array()
	for i in range(25):
		var t := float(i) / 24.0
		var one_minus_t := 1.0 - t
		var point := start * pow(one_minus_t, 3.0) \
			+ control_a * (3.0 * pow(one_minus_t, 2.0) * t) \
			+ control_b * (3.0 * one_minus_t * pow(t, 2.0)) \
			+ finish * pow(t, 3.0)
		route.append(point)
	return route

func _clear_preview() -> void:
	path_effect = null
	if is_instance_valid(ui_focus_preview):
		ui_focus_preview.visible = false
	for child in preview.get_children():
		child.queue_free()


func _make_species_preview() -> Node3D:
	var animal := Node3D.new()
	animal.name = "MossbackSpecies"
	animal.position = Vector3(0.5, 0, 0)
	animal.visible = false
	add_child(animal)
	var fur := _species_material(Color(0.48, 0.34, 0.23))
	var moss := _species_material(Color(0.21, 0.35, 0.22))
	var pale := _species_material(Color(0.72, 0.55, 0.34))
	var dark := _species_material(Color(0.09, 0.075, 0.06))
	_add_species_part(animal, CapsuleMesh.new(), Vector3(0.0, 0.48, 0.0), Vector3(0.66, 0.39, 0.42), Vector3(0, 0, PI * 0.5), fur)
	_add_species_part(animal, SphereMesh.new(), Vector3(0.49, 0.71, 0.0), Vector3(0.34, 0.31, 0.29), Vector3.ZERO, fur)
	_add_species_part(animal, SphereMesh.new(), Vector3(0.24, 0.62, 0.0), Vector3(0.46, 0.20, 0.34), Vector3.ZERO, pale)
	_add_species_part(animal, SphereMesh.new(), Vector3(0.73, 0.65, 0.0), Vector3(0.09, 0.065, 0.075), Vector3.ZERO, dark)
	for side in [-1.0, 1.0]:
		var ear := CylinderMesh.new()
		ear.top_radius = 0.015
		ear.bottom_radius = 0.105
		ear.height = 0.28
		_add_species_part(animal, ear, Vector3(0.4, 0.99, side * 0.16), Vector3.ONE, Vector3(0, 0, -0.25), fur)
		_add_species_part(animal, SphereMesh.new(), Vector3(0.57, 0.76, side * 0.20), Vector3(0.045, 0.05, 0.035), Vector3.ZERO, dark)
		for leg_x in [-0.38, 0.36]:
			_add_species_part(animal, CapsuleMesh.new(), Vector3(leg_x, 0.2, side * 0.23), Vector3(0.14, 0.26, 0.14), Vector3.ZERO, fur)
	# Irregular mossy plates suggest a distinctive species silhouette without
	# distracting from the tutorial focus effect.
	for i in 7:
		var plate := SphereMesh.new()
		var angle := -0.82 + float(i) * 0.27
		var plate_pos := Vector3(-0.10 + cos(angle) * 0.30, 0.73 + sin(angle) * 0.12, sin(float(i) * 2.4) * 0.25)
		_add_species_part(animal, plate, plate_pos, Vector3(randf_range(0.16, 0.25), randf_range(0.09, 0.14), randf_range(0.16, 0.23)), Vector3(0, 0, angle * 0.28), moss)
	return animal


func _add_species_part(parent: Node3D, mesh: Mesh, at: Vector3, size: Vector3, rotate: Vector3, material: Material) -> void:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.scale = size
	part.rotation = rotate
	part.material_override = material
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)


func _species_material(tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.roughness = 0.92
	return material


func _make_waypoint_portal() -> Node3D:
	var gate := Node3D.new()
	gate.name = "WaypointDestinationGate"
	gate.position = Vector3(0, 0, -2.7)
	gate.visible = false
	add_child(gate)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.18, 0.22, 0.22)
	stone.roughness = 0.91
	for side in [-1.0, 1.0]:
		var pier := MeshInstance3D.new()
		var pier_mesh := BoxMesh.new()
		pier_mesh.size = Vector3(0.34, 2.15, 0.44)
		pier.mesh = pier_mesh
		pier.position = Vector3(side * 0.9, 1.075, 0.0)
		pier.material_override = stone
		pier.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gate.add_child(pier)
	var cap := MeshInstance3D.new()
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(2.12, 0.34, 0.48)
	cap.mesh = cap_mesh
	cap.position.y = 2.12
	cap.material_override = stone
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gate.add_child(cap)
	var portal := MeshInstance3D.new()
	var portal_mesh := QuadMesh.new()
	portal_mesh.size = Vector2(1.42, 1.82)
	portal.mesh = portal_mesh
	portal.position = Vector3(0.0, 1.05, 0.1)
	var portal_material := StandardMaterial3D.new()
	portal_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	portal_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	portal_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	portal_material.albedo_color = Color(0.24, 0.92, 0.74, 0.2)
	portal_material.emission_enabled = true
	portal_material.emission = Color(0.16, 0.9, 0.74)
	portal_material.emission_energy_multiplier = 1.1
	portal.material_override = portal_material
	portal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gate.add_child(portal)
	return gate


func _make_dummy(at: Vector3, color: Color) -> Node3D:
	var actor := Node3D.new()
	add_child(actor)
	actor.position = at
	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.27
	mesh.height = 1.55
	body.mesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.8
	body.material_override = material
	body.position = Vector3.UP*0.78
	actor.add_child(body)
	var head := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.22
	sphere.height = 0.44
	head.mesh = sphere
	head.material_override = material
	head.position = Vector3.UP*1.68
	actor.add_child(head)
	return actor

func _exit_tree() -> void:
	Engine.time_scale = 1.0
