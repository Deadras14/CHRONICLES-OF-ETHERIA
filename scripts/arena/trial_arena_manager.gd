class_name TrialArenaManager
extends Node3D

## Dedicated local Class Trial Arena: builds the training grounds, spawns the
## selected character using PlayerController, wires SkillController + PracticeTargets,
## and renders the FIELDWARD-styled Arena HUD.

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")
const PlayerScene := preload("res://scenes/player/player.tscn")
const CHAR_SELECT_SCENE := "res://scenes/characters/character_selection_screen.tscn"

const FLOOR_TILE := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/floor_tile_large.gltf"
const WALL_ARCHED := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/wall_arched.gltf"
const PILLAR_DECOR := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/pillar_decorated.gltf"
const TORCH_STAND := "res://extracted_assets/StylizedFantasy_FreeSampler/GLB/torch_stand.glb"

var _player: PlayerController
var _skill_ctrl: SkillController
var _targets: Array[PracticeTarget] = []
var _character_data: Dictionary = {}
var _class_id: String = "warrior"

# HUD controls
var _hud_layer: CanvasLayer
var _hp_bar: ProgressBar
var _hp_label: Label
var _buff_label: Label
var _target_panel: PanelContainer
var _target_name_label: Label
var _target_hp_bar: ProgressBar
var _feedback_label: Label
var _tooltip: SkillTooltipPanel
var _hotbar_map: Dictionary = {}


func _ready() -> void:
	var gateway := get_node_or_null("/root/AuthGateway")
	if gateway != null and not gateway.selected_character.is_empty():
		_character_data = gateway.selected_character.duplicate(true)
	else:
		_character_data = {
			"name": "Trial Adventurer",
			"class_id": "warrior",
			"class_name": "Warrior",
			"appearance": ClassCatalog.get_class_def("warrior").get("default_appearance", {}),
		}
	_class_id = str(_character_data.get("class_id", "warrior")).to_lower()

	_build_environment()
	_build_arena_geometry()
	_spawn_targets()
	_spawn_player()
	_build_hud()
	_bind_controller()

	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_1:
			_skill_ctrl.activate_slot(0)
		elif ke.keycode == KEY_2:
			_skill_ctrl.activate_slot(1)
		elif ke.keycode == KEY_3:
			_skill_ctrl.activate_slot(2)
		elif ke.keycode == KEY_4:
			_skill_ctrl.activate_slot(3)
		elif ke.keycode == KEY_ESCAPE:
			_return_to_character_selection()


func _build_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.07, 0.14)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.40, 0.58)
	env.ambient_light_energy = 0.75
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.12, 0.24)
	env.fog_density = 0.012
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_hdr_threshold = 1.0
	env.glow_bloom = 0.12
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	sun.light_color = Color(0.96, 0.92, 0.84)
	sun.light_energy = 1.45
	sun.shadow_enabled = true
	add_child(sun)


func _build_arena_geometry() -> void:
	# Ground collider
	var floor_body := StaticBody3D.new()
	var floor_col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(34.0, 1.0, 34.0)
	floor_col.shape = box
	floor_col.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_col)
	add_child(floor_body)

	# Tiled stone courtyard floor
	var floor_scene := load(FLOOR_TILE) as PackedScene
	if floor_scene != null:
		for gx in range(-3, 4):
			for gz in range(-3, 4):
				var tile := floor_scene.instantiate() as Node3D
				tile.position = Vector3(gx * 4.0, 0.0, gz * 4.0)
				add_child(tile)

	# Perimeter walls + collision bounds
	var wall_scene := load(WALL_ARCHED) as PackedScene
	var pillar_scene := load(PILLAR_DECOR) as PackedScene
	var torch_scene := load(TORCH_STAND) as PackedScene

	var bounds := [
		[Vector3(0.0, 0.0, -14.0), Vector3(28.0, 4.0, 1.0)],
		[Vector3(0.0, 0.0, 14.0), Vector3(28.0, 4.0, 1.0)],
		[Vector3(-14.0, 0.0, 0.0), Vector3(1.0, 4.0, 28.0)],
		[Vector3(14.0, 0.0, 0.0), Vector3(1.0, 4.0, 28.0)],
	]
	for b in bounds:
		var wb := StaticBody3D.new()
		var wc := CollisionShape3D.new()
		var wbox := BoxShape3D.new()
		wbox.size = b[1]
		wc.shape = wbox
		wc.position = b[0] + Vector3(0.0, 2.0, 0.0)
		wb.add_child(wc)
		add_child(wb)

	if wall_scene != null:
		for i in range(-3, 4):
			var w_n := wall_scene.instantiate() as Node3D
			w_n.position = Vector3(i * 4.0, 0.0, -14.0)
			add_child(w_n)
			var w_s := wall_scene.instantiate() as Node3D
			w_s.position = Vector3(i * 4.0, 0.0, 14.0)
			w_s.rotation_degrees.y = 180.0
			add_child(w_s)

	var corners := [
		Vector3(-10.0, 0.0, -10.0),
		Vector3(10.0, 0.0, -10.0),
		Vector3(-10.0, 0.0, 10.0),
		Vector3(10.0, 0.0, 10.0),
	]
	for c in corners:
		if pillar_scene != null:
			var pil := pillar_scene.instantiate() as Node3D
			pil.position = c
			add_child(pil)
		if torch_scene != null:
			var torch := torch_scene.instantiate() as Node3D
			torch.position = c * 0.78
			add_child(torch)
			var tl := OmniLight3D.new()
			tl.position = c * 0.78 + Vector3(0.0, 2.1, 0.0)
			tl.light_color = Color(1.0, 0.68, 0.34)
			tl.light_energy = 2.0
			tl.omni_range = 9.0
			add_child(tl)


func _spawn_targets() -> void:
	var cfgs := [
		{"name": "Melee Dummy Alpha", "pos": Vector3(0.0, 0.0, -4.2), "hp": 120, "barrel": false},
		{"name": "Melee Dummy Beta", "pos": Vector3(-3.2, 0.0, -4.5), "hp": 120, "barrel": false},
		{"name": "Ranged Target East", "pos": Vector3(4.5, 0.0, -7.8), "hp": 100, "barrel": true},
		{"name": "Ranged Target North", "pos": Vector3(-0.5, 0.0, -9.5), "hp": 140, "barrel": true},
	]
	for c in cfgs:
		var t := PracticeTarget.new()
		t.target_name = str(c["name"])
		t.max_hp = int(c["hp"])
		t.use_barrel = bool(c["barrel"])
		t.position = c["pos"]
		add_child(t)
		_targets.append(t)


func _spawn_player() -> void:
	_player = PlayerScene.instantiate() as PlayerController
	_player.local_player = true
	_player.position = Vector3(0.0, 0.1, 3.5)
	add_child(_player)

	var cdef := ClassCatalog.get_class_def(_class_id)
	var app: Dictionary = _character_data.get("appearance", {})
	if app.is_empty():
		app = cdef.get("default_appearance", {})
	var variant := str(app.get("model_variant", cdef.get("default_appearance", {}).get("model_variant", "knight")))
	var model_path := ClassCatalog.get_model_path(variant)

	# Swap PlayerPresentation model if class uses a different KayKit variant
	var visual := _player.get_node_or_null("Visual") as PlayerPresentation
	if visual != null and ResourceLoader.exists(model_path):
		var old_model := visual.get_node_or_null("Model")
		if old_model != null:
			old_model.name = "OldModel"
			old_model.queue_free()
		var new_scene := load(model_path) as PackedScene
		if new_scene != null:
			var new_model := new_scene.instantiate() as Node3D
			new_model.name = "Model"
			new_model.scale = Vector3.ONE * 0.85
			new_model.rotation.y = PI
			visual.add_child(new_model)
			visual.set("_initialized", false)
			visual.setup()
			var eq_data: Variant = _character_data.get("equipped_items", {})
			if eq_data is Dictionary and not (eq_data as Dictionary).is_empty():
				EquipmentVfxController.apply_equipment_vfx(new_model, eq_data as Dictionary)

	_player.set_character_identity(
		str(_character_data.get("name", "Adventurer")),
		int(_character_data.get("level", 1)),
		str(cdef.get("display_name", _class_id.capitalize()))
	)


func _bind_controller() -> void:
	_skill_ctrl = SkillController.new()
	add_child(_skill_ctrl)
	var skills := _skill_ctrl.setup(_player, self, _class_id)
	_skill_ctrl.skill_executed.connect(_on_skill_executed)
	_skill_ctrl.cooldowns_changed.connect(_on_cooldowns_changed)
	_skill_ctrl.player_hp_changed.connect(_on_player_hp_changed)
	_skill_ctrl.buff_changed.connect(_on_buff_changed)
	_skill_ctrl.target_damaged.connect(_on_target_damaged)
	_populate_hotbar(skills)
	_on_player_hp_changed(_skill_ctrl.get_hp(), _skill_ctrl.get_max_hp())


func _build_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 10
	add_child(_hud_layer)

	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.add_child(root)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	# Top-left: Player vitals & class badge
	var top_left := PanelContainer.new()
	top_left.set_anchors_preset(Control.PRESET_TOP_LEFT)
	top_left.offset_left = 20
	top_left.offset_top = 18
	top_left.offset_right = 330
	top_left.offset_bottom = 135
	top_left.add_theme_stylebox_override("panel", _make_hud_panel_style())
	root.add_child(top_left)

	var tl_vbox := VBoxContainer.new()
	tl_vbox.add_theme_constant_override("separation", 5)
	top_left.add_child(tl_vbox)

	var cdef := ClassCatalog.get_class_def(_class_id)
	var char_lbl := Label.new()
	char_lbl.text = "%s  •  %s (TRIAL)" % [str(_character_data.get("name", "Adventurer")), str(cdef.get("display_name", _class_id.capitalize()))]
	if f_title != null:
		char_lbl.add_theme_font_override("font", f_title)
	char_lbl.add_theme_font_size_override("font_size", 14)
	char_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	tl_vbox.add_child(char_lbl)

	_hp_bar = ProgressBar.new()
	_hp_bar.min_value = 0
	_hp_bar.max_value = 100
	_hp_bar.value = 100
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(0, 18)
	tl_vbox.add_child(_hp_bar)

	_hp_label = Label.new()
	_hp_label.text = "HP: 100 / 100"
	if f_body != null:
		_hp_label.add_theme_font_override("font", f_body)
	_hp_label.add_theme_font_size_override("font_size", 13)
	_hp_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	tl_vbox.add_child(_hp_label)

	_buff_label = Label.new()
	_buff_label.text = "No active buff"
	if f_body != null:
		_buff_label.add_theme_font_override("font", f_body)
	_buff_label.add_theme_font_size_override("font_size", 12)
	_buff_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	tl_vbox.add_child(_buff_label)

	# Top-center: Target health bar
	_target_panel = PanelContainer.new()
	_target_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_target_panel.offset_left = 430
	_target_panel.offset_right = -430
	_target_panel.offset_top = 18
	_target_panel.offset_bottom = 86
	_target_panel.visible = false
	_target_panel.add_theme_stylebox_override("panel", _make_hud_panel_style())
	root.add_child(_target_panel)

	var t_vbox := VBoxContainer.new()
	t_vbox.add_theme_constant_override("separation", 4)
	_target_panel.add_child(t_vbox)

	_target_name_label = Label.new()
	_target_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		_target_name_label.add_theme_font_override("font", f_title)
	_target_name_label.add_theme_font_size_override("font_size", 13)
	_target_name_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	t_vbox.add_child(_target_name_label)

	_target_hp_bar = ProgressBar.new()
	_target_hp_bar.show_percentage = false
	_target_hp_bar.custom_minimum_size = Vector2(0, 14)
	t_vbox.add_child(_target_hp_bar)

	# Top-right: Controls & Return button
	var top_right := VBoxContainer.new()
	top_right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	top_right.offset_left = -330
	top_right.offset_top = 18
	top_right.offset_right = -20
	top_right.offset_bottom = 115
	top_right.add_theme_constant_override("separation", 8)
	root.add_child(top_right)

	var ret_btn := Button.new()
	ret_btn.text = "RETURN TO CHARACTER SELECTION"
	EtheriaAuthTheme.style_secondary_button(ret_btn)
	ret_btn.custom_minimum_size = Vector2(280, 42)
	ret_btn.pressed.connect(_return_to_character_selection)
	top_right.add_child(ret_btn)

	var hint_lbl := Label.new()
	hint_lbl.text = "WASD Move • Shift Sprint • Space Jump\nKeys 1-4 Skills • ESC Return"
	hint_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if f_body != null:
		hint_lbl.add_theme_font_override("font", f_body)
	hint_lbl.add_theme_font_size_override("font_size", 12)
	hint_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
	top_right.add_child(hint_lbl)

	# Bottom-center: Feedback + Skill Hotbar
	var bot_vbox := VBoxContainer.new()
	bot_vbox.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_vbox.offset_left = 180
	bot_vbox.offset_right = -180
	bot_vbox.offset_top = -125
	bot_vbox.offset_bottom = -18
	bot_vbox.alignment = BoxContainer.ALIGNMENT_END
	bot_vbox.add_theme_constant_override("separation", 8)
	root.add_child(bot_vbox)

	_feedback_label = Label.new()
	_feedback_label.text = "Class Trial Arena Ready — Press 1-4 to test skills"
	_feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_feedback_label.add_theme_font_override("font", f_body)
	_feedback_label.add_theme_font_size_override("font_size", 14)
	_feedback_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	bot_vbox.add_child(_feedback_label)

	var hotbar_panel := PanelContainer.new()
	hotbar_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hotbar_panel.add_theme_stylebox_override("panel", _make_hud_panel_style())
	bot_vbox.add_child(hotbar_panel)

	var hbox := HBoxContainer.new()
	hbox.name = "HotbarHBox"
	hbox.add_theme_constant_override("separation", 10)
	hotbar_panel.add_child(hbox)
	_hotbar_map["_container"] = hbox

	_tooltip = SkillTooltipPanel.new()
	root.add_child(_tooltip)


func _populate_hotbar(skills: Array[SkillData]) -> void:
	var hbox := _hotbar_map.get("_container") as HBoxContainer
	if hbox == null:
		return
	for i in skills.size():
		var s := skills[i]
		var slot := SkillSlotButton.new()
		slot.setup(s, str(i + 1), false)
		var idx := i
		slot.slot_pressed.connect(func(_sid: String) -> void:
			_skill_ctrl.activate_slot(idx)
		)
		slot.slot_hovered.connect(func(sk: SkillData, anchor: Control) -> void:
			if _tooltip != null:
				_tooltip.show_for_skill(sk, anchor)
		)
		slot.slot_unhovered.connect(func() -> void:
			if _tooltip != null:
				_tooltip.hide_tooltip()
		)
		hbox.add_child(slot)
		_hotbar_map[s.skill_id] = {"slot": slot, "skill": s}


func _on_skill_executed(skill: SkillData, feedback_text: String) -> void:
	if _feedback_label != null:
		_feedback_label.text = feedback_text
	if skill != null and _hotbar_map.has(skill.skill_id):
		var slot := _hotbar_map[skill.skill_id].get("slot") as SkillSlotButton
		if slot != null:
			slot.play_activation_flash()


func _on_cooldowns_changed(remaining: Dictionary, totals: Dictionary) -> void:
	for sid in _hotbar_map.keys():
		if sid == "_container":
			continue
		var entry: Dictionary = _hotbar_map[sid]
		var slot := entry.get("slot") as SkillSlotButton
		var skill := entry.get("skill") as SkillData
		if slot == null or skill == null:
			continue
		var rem := float(remaining.get(sid, 0.0))
		var tot := float(totals.get(sid, skill.cooldown))
		slot.set_cooldown(rem, tot)


func _on_player_hp_changed(cur: int, mx: int) -> void:
	if _hp_bar != null:
		_hp_bar.max_value = mx
		_hp_bar.value = cur
	if _hp_label != null:
		_hp_label.text = "HP: %d / %d" % [cur, mx]


func _on_buff_changed(buff_name: String, remaining_sec: float) -> void:
	if _buff_label == null:
		return
	if buff_name.is_empty() or remaining_sec <= 0.05:
		_buff_label.text = "No active buff"
	else:
		_buff_label.text = "Buff: %s (%.1fs)" % [buff_name, remaining_sec]


func _on_target_damaged(target: PracticeTarget, _amount: int) -> void:
	if _target_panel == null or target == null:
		return
	_target_panel.visible = true
	_target_name_label.text = "%s — %d / %d HP" % [target.target_name, target.current_hp, target.max_hp]
	_target_hp_bar.max_value = target.max_hp
	_target_hp_bar.value = target.current_hp


func _make_hud_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.14, 0.84)
	sb.border_color = EtheriaAuthTheme.COL_GOLD_DIM
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(12)
	return sb


func _return_to_character_selection() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if ResourceLoader.exists(CHAR_SELECT_SCENE):
		get_tree().change_scene_to_file(CHAR_SELECT_SCENE)
