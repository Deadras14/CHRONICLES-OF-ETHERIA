extends CanvasLayer

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")
const PreviewStageScene := preload("res://scenes/characters/character_preview_stage.tscn")

const CREATION_SCENE_PATH := "res://scenes/characters/character_creation_screen.tscn"
const SERVER_SELECT_SCENE_PATH := "res://scenes/ui/login/server_selection_screen.tscn"
const LOGIN_SCENE_PATH := "res://scenes/ui/login/login_screen.tscn"
const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"

var _root: Control
var _preview: CharacterPreviewStage
var _roster_vbox: VBoxContainer
var _slot_buttons: Array[PanelContainer] = []
var _realm_label: Label
var _char_name_label: Label
var _char_meta_label: Label
var _stats_grid: GridContainer
var _dates_label: Label
var _status_banner: Dictionary = {}
var _enter_button: Button
var _create_button: Button
var _delete_button: Button
var _delete_modal: Control
var _delete_prompt_label: Label

var _characters: Array[Dictionary] = []
var _max_slots: int = 6
var _selected_index: int = -1
var _busy: bool = false
var _gateway: Node


func _ready() -> void:
	_gateway = get_node_or_null("/root/AuthGateway")
	_build_ui()
	_connect_gateway()
	_fade_in()
	_load_characters()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var base_bg := ColorRect.new()
	base_bg.color = EtheriaAuthTheme.COL_BG_DEEP
	base_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(base_bg)

	# Fullscreen 3D Character Preview Stage behind HUD panels
	_preview = PreviewStageScene.instantiate() as CharacterPreviewStage
	_root.add_child(_preview)

	# Subtle side scrims for crisp text readability
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	_root.add_child(margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 12)
	main_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(main_vbox)

	# --- TOP BAR ---
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	main_vbox.add_child(top_bar)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 2)
	top_bar.add_child(title_col)

	var hdr := Label.new()
	hdr.text = "CHRONICLES OF ETHERIA  •  CHARACTER LOBBY"
	if f_title != null:
		hdr.add_theme_font_override("font", f_title)
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	hdr.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.92))
	hdr.add_theme_constant_override("outline_size", 4)
	title_col.add_child(hdr)

	_realm_label = Label.new()
	_realm_label.text = _format_realm_header()
	if f_body != null:
		_realm_label.add_theme_font_override("font", f_body)
	_realm_label.add_theme_font_size_override("font_size", 14)
	_realm_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	title_col.add_child(_realm_label)

	var change_realm_btn := Button.new()
	change_realm_btn.text = "Change Realm"
	EtheriaAuthTheme.style_link_button(change_realm_btn)
	change_realm_btn.pressed.connect(func() -> void: _transition_to(SERVER_SELECT_SCENE_PATH))
	top_bar.add_child(change_realm_btn)

	var sign_out_btn := Button.new()
	sign_out_btn.text = "Sign Out"
	EtheriaAuthTheme.style_link_button(sign_out_btn)
	sign_out_btn.pressed.connect(_on_sign_out_pressed)
	top_bar.add_child(sign_out_btn)

	# --- MIDDLE 3-COLUMN AREA (LEFT ROSTER | CENTER PREVIEW | RIGHT DETAILS) ---
	var mid_hbox := HBoxContainer.new()
	mid_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_hbox.add_theme_constant_override("separation", 16)
	mid_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_child(mid_hbox)

	# LEFT: Character Roster
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(290, 0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", _panel_style())
	mid_hbox.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_vbox)

	var roster_title := Label.new()
	roster_title.text = "ADVENTURER ROSTER"
	if f_title != null:
		roster_title.add_theme_font_override("font", f_title)
	roster_title.add_theme_font_size_override("font_size", 14)
	roster_title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	left_vbox.add_child(roster_title)
	left_vbox.add_child(EtheriaAuthTheme.make_gold_divider())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_vbox.add_child(scroll)

	_roster_vbox = VBoxContainer.new()
	_roster_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_roster_vbox.add_theme_constant_override("separation", 7)
	scroll.add_child(_roster_vbox)

	var left_create_btn := Button.new()
	left_create_btn.text = "+ NEW CHARACTER"
	EtheriaAuthTheme.style_secondary_button(left_create_btn)
	left_create_btn.custom_minimum_size = Vector2(0, 42)
	left_create_btn.pressed.connect(_on_create_pressed)
	left_vbox.add_child(left_create_btn)

	# CENTER: Transparent spacer over 3D preview + rotation controls
	var center_col := VBoxContainer.new()
	center_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mid_hbox.add_child(center_col)

	var center_spacer := Control.new()
	center_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_col.add_child(center_spacer)

	var rot_row := HBoxContainer.new()
	rot_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rot_row.add_theme_constant_override("separation", 10)
	center_col.add_child(rot_row)

	var rot_left := Button.new()
	rot_left.text = "<  ROTATE"
	EtheriaAuthTheme.style_secondary_button(rot_left)
	rot_left.custom_minimum_size = Vector2(115, 34)
	rot_left.pressed.connect(func() -> void: _preview.rotate_by(deg_to_rad(-35.0)))
	rot_row.add_child(rot_left)

	var rot_right := Button.new()
	rot_right.text = "ROTATE  >"
	EtheriaAuthTheme.style_secondary_button(rot_right)
	rot_right.custom_minimum_size = Vector2(115, 34)
	rot_right.pressed.connect(func() -> void: _preview.rotate_by(deg_to_rad(35.0)))
	rot_row.add_child(rot_right)

	# RIGHT: Character Details & Stats
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(290, 0)
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _panel_style())
	mid_hbox.add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 8)
	right_panel.add_child(right_vbox)

	_char_name_label = Label.new()
	_char_name_label.text = "No Character Selected"
	_char_name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_title != null:
		_char_name_label.add_theme_font_override("font", f_title)
	_char_name_label.add_theme_font_size_override("font_size", 18)
	_char_name_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	right_vbox.add_child(_char_name_label)

	_char_meta_label = Label.new()
	_char_meta_label.text = "Create an adventurer to begin"
	_char_meta_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_char_meta_label.add_theme_font_override("font", f_body)
	_char_meta_label.add_theme_font_size_override("font_size", 14)
	_char_meta_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	right_vbox.add_child(_char_meta_label)

	right_vbox.add_child(EtheriaAuthTheme.make_gold_divider("ATTRIBUTES"))

	_stats_grid = GridContainer.new()
	_stats_grid.columns = 2
	_stats_grid.add_theme_constant_override("h_separation", 14)
	_stats_grid.add_theme_constant_override("v_separation", 6)
	right_vbox.add_child(_stats_grid)

	var right_spacer := Control.new()
	right_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_child(right_spacer)

	_dates_label = Label.new()
	_dates_label.text = ""
	_dates_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_dates_label.add_theme_font_override("font", f_body)
	_dates_label.add_theme_font_size_override("font_size", 13)
	_dates_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
	right_vbox.add_child(_dates_label)

	# --- BOTTOM BAR ---
	_status_banner = EtheriaAuthTheme.make_status_banner()
	main_vbox.add_child(_status_banner["panel"] as PanelContainer)

	var bot_row := HBoxContainer.new()
	bot_row.add_theme_constant_override("separation", 12)
	main_vbox.add_child(bot_row)

	_delete_button = Button.new()
	_delete_button.text = "DELETE CHARACTER"
	EtheriaAuthTheme.style_secondary_button(_delete_button)
	_delete_button.custom_minimum_size = Vector2(185, 48)
	_delete_button.pressed.connect(_on_delete_pressed)
	bot_row.add_child(_delete_button)

	_create_button = Button.new()
	_create_button.text = "CREATE CHARACTER"
	EtheriaAuthTheme.style_secondary_button(_create_button)
	_create_button.custom_minimum_size = Vector2(195, 48)
	_create_button.pressed.connect(_on_create_pressed)
	bot_row.add_child(_create_button)

	var bot_spacer := Control.new()
	bot_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bot_row.add_child(bot_spacer)

	_enter_button = Button.new()
	_enter_button.text = "ENTER WORLD"
	EtheriaAuthTheme.style_primary_button(_enter_button)
	_enter_button.custom_minimum_size = Vector2(240, 50)
	_enter_button.pressed.connect(_on_enter_world_pressed)
	bot_row.add_child(_enter_button)

	_build_delete_modal()


func _build_delete_modal() -> void:
	_delete_modal = Control.new()
	_delete_modal.visible = false
	_delete_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_delete_modal)

	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_delete_modal.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_delete_modal.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(360, 0)
	card.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center.add_child(card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	var t := Label.new()
	t.text = "DELETE CHARACTER"
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		t.add_theme_font_override("font", f_title)
	t.add_theme_font_size_override("font_size", 18)
	t.add_theme_color_override("font_color", EtheriaAuthTheme.COL_STATUS_ERR)
	box.add_child(t)

	_delete_prompt_label = Label.new()
	_delete_prompt_label.text = "Are you sure you want to permanently delete this character?"
	_delete_prompt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_delete_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_delete_prompt_label.add_theme_font_override("font", f_body)
	_delete_prompt_label.add_theme_font_size_override("font_size", 15)
	_delete_prompt_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	box.add_child(_delete_prompt_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)

	var cancel_btn := Button.new()
	cancel_btn.text = "CANCEL"
	EtheriaAuthTheme.style_secondary_button(cancel_btn)
	cancel_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel_btn.pressed.connect(func() -> void: _delete_modal.visible = false)
	row.add_child(cancel_btn)

	var confirm_btn := Button.new()
	confirm_btn.text = "DELETE"
	EtheriaAuthTheme.style_primary_button(confirm_btn)
	confirm_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_btn.pressed.connect(_confirm_delete)
	row.add_child(confirm_btn)


func _panel_style() -> StyleBoxFlat:
	var sb := EtheriaAuthTheme.make_glass_panel_style()
	sb.bg_color = Color(0.045, 0.062, 0.125, 0.86)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	return sb


func _format_realm_header() -> String:
	if _gateway != null:
		var reg: Dictionary = _gateway.get("selected_region") if _gateway.get("selected_region") is Dictionary else {}
		var uname := str(_gateway.get("username"))
		var rname := str(reg.get("server_name", "Local Development"))
		if not uname.is_empty():
			return "Account: %s  •  Realm: %s" % [uname, rname]
	return "Realm: Local Development"


func _connect_gateway() -> void:
	if _gateway == null:
		return
	if not _gateway.characters_listed.is_connected(_on_characters_listed):
		_gateway.characters_listed.connect(_on_characters_listed)
	if not _gateway.character_deleted.is_connected(_on_character_deleted):
		_gateway.character_deleted.connect(_on_character_deleted)
	if not _gateway.world_entry_verified.is_connected(_on_world_entry_verified):
		_gateway.world_entry_verified.connect(_on_world_entry_verified)


func _load_characters() -> void:
	if _gateway == null or not _gateway.is_authenticated():
		_render_roster()
		_select_character(-1)
		EtheriaAuthTheme.set_status_banner(_status_banner, "Not signed in. Please log in to load your characters.", "warn")
		return
	_set_busy(true)
	EtheriaAuthTheme.set_status_banner(_status_banner, "Loading characters from server...", "info")
	_gateway.list_characters()


func _on_characters_listed(success: bool, chars: Array, max_slots: int, err: String) -> void:
	_set_busy(false)
	_max_slots = max_slots
	if not success:
		_characters.clear()
		_render_roster()
		_select_character(-1)
		EtheriaAuthTheme.set_status_banner(_status_banner, err, "error")
		return
	_characters.clear()
	for c in chars:
		if c is Dictionary:
			_characters.append(c as Dictionary)
	_render_roster()
	if _characters.is_empty():
		_select_character(-1)
		EtheriaAuthTheme.set_status_banner(_status_banner, "No characters yet. Click CREATE CHARACTER to forge your first hero.", "info")
	else:
		(_status_banner["panel"] as PanelContainer).visible = false
		_select_character(0)


func _render_roster() -> void:
	for child in _roster_vbox.get_children():
		child.queue_free()
	_slot_buttons.clear()

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	for i in _max_slots:
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var has_char := i < _characters.size()
		if has_char:
			panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			panel.gui_input.connect(func(ev: InputEvent) -> void:
				if ev is InputEventMouseButton:
					var mb := ev as InputEventMouseButton
					if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
						_select_character(i)
			)
		_roster_vbox.add_child(panel)
		_slot_buttons.append(panel)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 2)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(vbox)

		if has_char:
			var ch := _characters[i]
			var name_lbl := Label.new()
			name_lbl.text = str(ch.get("name", "Adventurer"))
			if f_title != null:
				name_lbl.add_theme_font_override("font", f_title)
			name_lbl.add_theme_font_size_override("font_size", 13)
			name_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
			vbox.add_child(name_lbl)

			var sub_lbl := Label.new()
			sub_lbl.text = "Lv. %d  %s" % [int(ch.get("level", 1)), str(ch.get("class_name", ch.get("class_id", "")))]
			if f_body != null:
				sub_lbl.add_theme_font_override("font", f_body)
			sub_lbl.add_theme_font_size_override("font_size", 13)
			sub_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
			vbox.add_child(sub_lbl)
		else:
			var empty_lbl := Label.new()
			empty_lbl.text = "Empty Slot %d" % (i + 1)
			if f_body != null:
				empty_lbl.add_theme_font_override("font", f_body)
			empty_lbl.add_theme_font_size_override("font_size", 13)
			empty_lbl.add_theme_color_override("font_color", Color(0.45, 0.50, 0.62, 0.7))
			vbox.add_child(empty_lbl)


func _select_character(idx: int) -> void:
	_selected_index = idx
	for i in _slot_buttons.size():
		var is_sel := i == _selected_index and i < _characters.size()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.09, 0.14, 0.26, 0.94) if is_sel else Color(0.032, 0.045, 0.095, 0.78)
		sb.border_color = EtheriaAuthTheme.COL_GOLD if is_sel else Color(0.36, 0.44, 0.62, 0.30)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		_slot_buttons[i].add_theme_stylebox_override("panel", sb)

	for c in _stats_grid.get_children():
		c.queue_free()

	if _selected_index < 0 or _selected_index >= _characters.size():
		_char_name_label.text = "No Character Selected"
		_char_meta_label.text = "Create an adventurer to enter Etheria"
		_dates_label.text = ""
		_preview.clear_character()
		_enter_button.disabled = true
		_delete_button.disabled = true
		return

	var ch := _characters[_selected_index]
	_char_name_label.text = str(ch.get("name", ""))
	_char_meta_label.text = "Lv. %d  %s  •  %s" % [
		int(ch.get("level", 1)),
		str(ch.get("class_name", "")),
		str(ch.get("role", "")),
	]

	var stats: Dictionary = ch.get("base_stats", {}) if ch.get("base_stats") is Dictionary else {}
	var f_body := EtheriaAuthTheme.font_body()
	for k in ["hp", "sp", "str", "agi", "vit", "int", "dex"]:
		var key_lbl := Label.new()
		key_lbl.text = k.to_upper()
		if f_body != null:
			key_lbl.add_theme_font_override("font", f_body)
		key_lbl.add_theme_font_size_override("font_size", 14)
		key_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
		_stats_grid.add_child(key_lbl)

		var val_lbl := Label.new()
		val_lbl.text = str(int(stats.get(k, 0)))
		if f_body != null:
			val_lbl.add_theme_font_override("font", f_body)
		val_lbl.add_theme_font_size_override("font_size", 14)
		val_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
		_stats_grid.add_child(val_lbl)

	var created := str(ch.get("created_at", "")).left(10)
	_dates_label.text = "Created: %s\nRegion: %s" % [created, str(ch.get("current_region", "ph-mnl")).to_upper()]

	var app: Dictionary = ch.get("appearance", {}) if ch.get("appearance") is Dictionary else {}
	_preview.show_character(str(ch.get("class_id", "warrior")), app)
	_enter_button.disabled = false
	_delete_button.disabled = false
	_create_button.disabled = _characters.size() >= _max_slots


func _on_create_pressed() -> void:
	if _busy:
		return
	if _characters.size() >= _max_slots:
		EtheriaAuthTheme.set_status_banner(_status_banner, "Maximum %d characters reached." % _max_slots, "warn")
		return
	_transition_to(CREATION_SCENE_PATH)


func _on_delete_pressed() -> void:
	if _busy or _selected_index < 0 or _selected_index >= _characters.size():
		return
	var ch := _characters[_selected_index]
	_delete_prompt_label.text = "Permanently delete '%s' (Lv. %d %s)? This cannot be undone." % [
		str(ch.get("name", "")),
		int(ch.get("level", 1)),
		str(ch.get("class_name", "")),
	]
	_delete_modal.visible = true


func _confirm_delete() -> void:
	_delete_modal.visible = false
	if _selected_index < 0 or _selected_index >= _characters.size() or _gateway == null:
		return
	var char_id := int(_characters[_selected_index].get("id", 0))
	_set_busy(true)
	EtheriaAuthTheme.set_status_banner(_status_banner, "Deleting character...", "info")
	_gateway.delete_character(char_id)


func _on_character_deleted(success: bool, _deleted_id: int, err: String) -> void:
	_set_busy(false)
	if not success:
		EtheriaAuthTheme.set_status_banner(_status_banner, err, "error")
		return
	EtheriaAuthTheme.set_status_banner(_status_banner, "Character deleted.", "success")
	_load_characters()


func _on_enter_world_pressed() -> void:
	if _busy or _selected_index < 0 or _selected_index >= _characters.size() or _gateway == null:
		return
	var ch := _characters[_selected_index]
	var char_id := int(ch.get("id", 0))
	_set_busy(true)
	EtheriaAuthTheme.set_status_banner(_status_banner, "Verifying character ownership...", "info")
	_gateway.enter_world(char_id)


func _on_world_entry_verified(success: bool, handoff_data: Dictionary, err: String) -> void:
	if not success:
		_set_busy(false)
		EtheriaAuthTheme.set_status_banner(_status_banner, err, "error")
		return
	if _selected_index >= 0 and _selected_index < _characters.size() and _gateway != null:
		_gateway.set("selected_character", _characters[_selected_index])
		var reg: Dictionary = _gateway.get("selected_region") if _gateway.get("selected_region") is Dictionary else {}
		if bool(reg.get("has_endpoint", false)) and not str(reg.get("ip", "")).is_empty():
			OS.set_environment("ETHERIA_SERVER_ADDRESS", str(reg["ip"]))
			OS.set_environment("ETHERIA_SERVER_PORT", str(reg["port"]))
			OS.set_environment("ETHERIA_CONNECT", "1")
		OS.set_environment("ETHERIA_PLAYER_NAME", str(handoff_data.get("name", "Adventurer")))
	EtheriaAuthTheme.set_status_banner(_status_banner, "Entering world as %s..." % str(handoff_data.get("name", "")), "success")
	await get_tree().create_timer(0.45).timeout
	if is_inside_tree():
		_transition_to(MAIN_SCENE_PATH)


func _on_sign_out_pressed() -> void:
	if _busy:
		return
	if _gateway != null and _gateway.is_authenticated():
		_gateway.logout()
	_transition_to(LOGIN_SCENE_PATH)


func _set_busy(busy: bool) -> void:
	_busy = busy
	if _enter_button != null:
		_enter_button.disabled = busy or _selected_index < 0
	if _delete_button != null:
		_delete_button.disabled = busy or _selected_index < 0
	if _create_button != null:
		_create_button.disabled = busy or _characters.size() >= _max_slots


func _fade_in() -> void:
	if _root == null:
		return
	_root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _transition_to(scene_path: String) -> void:
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if is_inside_tree():
		get_tree().change_scene_to_file(scene_path)
