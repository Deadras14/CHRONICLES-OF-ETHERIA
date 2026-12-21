extends CanvasLayer

const PreviewStageScene := preload("res://scenes/characters/character_preview_stage.tscn")

const SELECTION_SCENE_PATH := "res://scenes/characters/character_selection_screen.tscn"
const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"

var _root: Control
var _preview: CharacterPreviewStage
var _class_buttons: Array[Button] = []
var _class_desc_label: Label
var _class_note_label: Label
var _stats_grid: GridContainer
var _name_input: LineEdit
var _variant_option: OptionButton
var _weapon_option: OptionButton
var _headgear_check: CheckBox
var _cape_check: CheckBox
var _tint_option: OptionButton
var _status_banner: Dictionary = {}
var _create_button: Button
var _back_button: Button

var _classes: Array[Dictionary] = []
var _selected_class_idx: int = 0
var _selected_gender: String = "male"
var _appearance: Dictionary = {}
var _male_btn: Button
var _female_btn: Button
var _busy: bool = false
var _gateway: Node
var _created_character: Dictionary = {}


func _ready() -> void:
	KenneyUIBridge.apply_theme(self)
	_gateway = get_node_or_null("/root/AuthGateway")
	_classes = ClassCatalog.get_all_classes()
	_build_ui()
	if _gateway != null:
		if not _gateway.character_created.is_connected(_on_character_created):
			_gateway.character_created.connect(_on_character_created)
		if _gateway.has_signal("world_entry_verified") and not _gateway.world_entry_verified.is_connected(_on_world_entry_verified):
			_gateway.world_entry_verified.connect(_on_world_entry_verified)
	_select_class(0)
	_fade_in()
	if _name_input != null:
		_name_input.grab_focus()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var base_bg := ColorRect.new()
	base_bg.color = EtheriaAuthTheme.COL_BG_DEEP
	base_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(base_bg)

	_preview = PreviewStageScene.instantiate() as CharacterPreviewStage
	_root.add_child(_preview)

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

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	var hdr := Label.new()
	hdr.text = "CHRONICLES OF ETHERIA  •  FORGE YOUR ADVENTURER"
	if f_title != null:
		hdr.add_theme_font_override("font", f_title)
	hdr.add_theme_font_size_override("font_size", 20)
	hdr.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	hdr.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.92))
	hdr.add_theme_constant_override("outline_size", 4)
	main_vbox.add_child(hdr)

	var mid_hbox := HBoxContainer.new()
	mid_hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_hbox.add_theme_constant_override("separation", 16)
	mid_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_vbox.add_child(mid_hbox)

	# --- LEFT: Class Selection & Stats ---
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(300, 0)
	left_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", _panel_style())
	mid_hbox.add_child(left_panel)

	var left_vbox := VBoxContainer.new()
	left_vbox.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_vbox)

	var cls_hdr := Label.new()
	cls_hdr.text = "CHOOSE CLASS"
	if f_title != null:
		cls_hdr.add_theme_font_override("font", f_title)
	cls_hdr.add_theme_font_size_override("font_size", 14)
	cls_hdr.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	left_vbox.add_child(cls_hdr)
	left_vbox.add_child(EtheriaAuthTheme.make_gold_divider())

	for i in _classes.size():
		var cdef := _classes[i]
		var btn := Button.new()
		btn.text = "%s  —  %s" % [str(cdef["name"]).to_upper(), str(cdef["role"])]
		EtheriaAuthTheme.style_secondary_button(btn)
		btn.custom_minimum_size = Vector2(0, 38)
		btn.add_theme_font_size_override("font_size", 11)
		btn.pressed.connect(func() -> void: _select_class(i))
		left_vbox.add_child(btn)
		_class_buttons.append(btn)

	_class_desc_label = Label.new()
	_class_desc_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_class_desc_label.add_theme_font_override("font", f_body)
	_class_desc_label.add_theme_font_size_override("font_size", 14)
	_class_desc_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	left_vbox.add_child(_class_desc_label)

	_class_note_label = Label.new()
	_class_note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_class_note_label.add_theme_font_override("font", f_body)
	_class_note_label.add_theme_font_size_override("font_size", 12)
	_class_note_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	left_vbox.add_child(_class_note_label)

	left_vbox.add_child(EtheriaAuthTheme.make_gold_divider("BASE STATS"))

	_stats_grid = GridContainer.new()
	_stats_grid.columns = 2
	_stats_grid.add_theme_constant_override("h_separation", 14)
	_stats_grid.add_theme_constant_override("v_separation", 3)
	left_vbox.add_child(_stats_grid)

	# --- CENTER: Preview Spacer + Rotation ---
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

	# --- RIGHT: Name & Appearance Customization ---
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(310, 0)
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_theme_stylebox_override("panel", _panel_style())
	mid_hbox.add_child(right_panel)

	var right_vbox := VBoxContainer.new()
	right_vbox.add_theme_constant_override("separation", 9)
	right_panel.add_child(right_vbox)

	var app_hdr := Label.new()
	app_hdr.text = "IDENTITY & APPEARANCE"
	if f_title != null:
		app_hdr.add_theme_font_override("font", f_title)
	app_hdr.add_theme_font_size_override("font_size", 14)
	app_hdr.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	right_vbox.add_child(app_hdr)
	right_vbox.add_child(EtheriaAuthTheme.make_gold_divider())

	right_vbox.add_child(EtheriaAuthTheme.make_field_label("CHARACTER NAME (3-20 CHARS)"))
	_name_input = LineEdit.new()
	EtheriaAuthTheme.style_line_edit(_name_input, "Enter hero name", false)
	_name_input.custom_minimum_size = Vector2(0, 40)
	_name_input.text_submitted.connect(func(_t: String) -> void: _on_create_pressed())
	right_vbox.add_child(_name_input)

	right_vbox.add_child(EtheriaAuthTheme.make_field_label("APPEARANCE (MALE / FEMALE)"))
	var gender_row := HBoxContainer.new()
	gender_row.add_theme_constant_override("separation", 10)
	right_vbox.add_child(gender_row)
	_male_btn = Button.new()
	_male_btn.text = "MALE"
	_male_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_male_btn.custom_minimum_size = Vector2(0, 38)
	_male_btn.pressed.connect(func() -> void: set_appearance_type("male"))
	gender_row.add_child(_male_btn)
	_female_btn = Button.new()
	_female_btn.text = "FEMALE"
	_female_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_female_btn.custom_minimum_size = Vector2(0, 38)
	_female_btn.pressed.connect(func() -> void: set_appearance_type("female"))
	gender_row.add_child(_female_btn)
	_refresh_gender_buttons()

	right_vbox.add_child(EtheriaAuthTheme.make_field_label("MODEL STYLE"))
	_variant_option = OptionButton.new()
	_variant_option.custom_minimum_size = Vector2(0, 36)
	_variant_option.item_selected.connect(_on_appearance_changed)
	right_vbox.add_child(_variant_option)

	right_vbox.add_child(EtheriaAuthTheme.make_field_label("WEAPON LOADOUT"))
	_weapon_option = OptionButton.new()
	_weapon_option.custom_minimum_size = Vector2(0, 36)
	_weapon_option.item_selected.connect(_on_appearance_changed)
	right_vbox.add_child(_weapon_option)

	right_vbox.add_child(EtheriaAuthTheme.make_field_label("ARMOR TINT"))
	_tint_option = OptionButton.new()
	_tint_option.custom_minimum_size = Vector2(0, 36)
	for t in ClassCatalog.get_tint_options():
		_tint_option.add_item(str(t["label"]))
		_tint_option.set_item_metadata(_tint_option.item_count - 1, str(t["id"]))
	_tint_option.item_selected.connect(_on_appearance_changed)
	right_vbox.add_child(_tint_option)

	_headgear_check = CheckBox.new()
	_headgear_check.text = "Show Helmet / Hat"
	EtheriaAuthTheme.style_checkbox(_headgear_check)
	_headgear_check.toggled.connect(func(_b: bool) -> void: _sync_appearance_from_controls())
	right_vbox.add_child(_headgear_check)

	_cape_check = CheckBox.new()
	_cape_check.text = "Show Cape / Cloak"
	EtheriaAuthTheme.style_checkbox(_cape_check)
	_cape_check.toggled.connect(func(_b: bool) -> void: _sync_appearance_from_controls())
	right_vbox.add_child(_cape_check)

	var right_spacer := Control.new()
	right_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_vbox.add_child(right_spacer)

	_status_banner = EtheriaAuthTheme.make_status_banner()
	right_vbox.add_child(_status_banner["panel"] as PanelContainer)

	_create_button = Button.new()
	_create_button.text = "CREATE CHARACTER"
	EtheriaAuthTheme.style_primary_button(_create_button)
	_create_button.custom_minimum_size = Vector2(0, 48)
	_create_button.pressed.connect(_on_create_pressed)
	right_vbox.add_child(_create_button)

	_back_button = Button.new()
	_back_button.text = "BACK TO ROSTER"
	EtheriaAuthTheme.style_secondary_button(_back_button)
	_back_button.custom_minimum_size = Vector2(0, 42)
	_back_button.pressed.connect(_on_back_pressed)
	right_vbox.add_child(_back_button)


func _panel_style() -> StyleBoxFlat:
	var sb := EtheriaAuthTheme.make_glass_panel_style()
	sb.bg_color = Color(0.045, 0.062, 0.125, 0.88)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	return sb


func _select_class(idx: int) -> void:
	_selected_class_idx = clampi(idx, 0, _classes.size() - 1)
	var cdef := _classes[_selected_class_idx]
	_appearance = (cdef["default_appearance"] as Dictionary).duplicate(true)
	_appearance["appearance_type"] = _selected_gender
	_appearance["model_variant"] = ClassCatalog.get_preferred_variant_for_gender(str(cdef["id"]), _selected_gender)

	for i in _class_buttons.size():
		if i == _selected_class_idx:
			EtheriaAuthTheme.style_primary_button(_class_buttons[i])
			_class_buttons[i].custom_minimum_size = Vector2(0, 38)
			_class_buttons[i].add_theme_font_size_override("font_size", 11)
		else:
			EtheriaAuthTheme.style_secondary_button(_class_buttons[i])
			_class_buttons[i].custom_minimum_size = Vector2(0, 38)
			_class_buttons[i].add_theme_font_size_override("font_size", 11)

	_class_desc_label.text = str(cdef["description"])
	_class_note_label.text = str(cdef["asset_note"])

	for c in _stats_grid.get_children():
		c.queue_free()
	var stats: Dictionary = cdef.get("base_stats", {})
	var f_body := EtheriaAuthTheme.font_body()
	for k in ["hp", "sp", "str", "agi", "vit", "int", "dex"]:
		var kl := Label.new()
		kl.text = k.to_upper()
		if f_body != null:
			kl.add_theme_font_override("font", f_body)
		kl.add_theme_font_size_override("font_size", 13)
		kl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
		_stats_grid.add_child(kl)

		var vl := Label.new()
		vl.text = str(int(stats.get(k, 0)))
		if f_body != null:
			vl.add_theme_font_override("font", f_body)
		vl.add_theme_font_size_override("font_size", 13)
		vl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
		_stats_grid.add_child(vl)

	# Populate variant, weapon, tint, and toggles
	_variant_option.clear()
	var variants: Array = cdef.get("model_variants", [])
	var def_var := str(_appearance.get("model_variant", ""))
	var sel_var_idx := 0
	for i in variants.size():
		var v: Dictionary = variants[i]
		_variant_option.add_item(str(v["label"]))
		_variant_option.set_item_metadata(_variant_option.item_count - 1, str(v["id"]))
		if str(v["id"]) == def_var:
			sel_var_idx = i
	_variant_option.select(sel_var_idx)
	_variant_option.disabled = variants.size() <= 1

	_weapon_option.clear()
	var weapons: Array = cdef.get("weapon_styles", [])
	var def_wpn := str(_appearance.get("weapon_style", ""))
	var sel_wpn_idx := 0
	for i in weapons.size():
		var w: Dictionary = weapons[i]
		_weapon_option.add_item(str(w["label"]))
		_weapon_option.set_item_metadata(_weapon_option.item_count - 1, str(w["id"]))
		if str(w["id"]) == def_wpn:
			sel_wpn_idx = i
	_weapon_option.select(sel_wpn_idx)

	var def_tint := str(_appearance.get("outfit_tint", "default"))
	for ti in _tint_option.item_count:
		if str(_tint_option.get_item_metadata(ti)) == def_tint:
			_tint_option.select(ti)
			break

	_headgear_check.set_pressed_no_signal(bool(_appearance.get("show_headgear", true)))
	_cape_check.set_pressed_no_signal(bool(_appearance.get("show_cape", true)))

	_preview.show_character(str(cdef["id"]), _appearance)


func set_appearance_type(gender: String) -> void:
	var g := gender.to_lower().strip_edges()
	if g != "male" and g != "female":
		return
	_selected_gender = g
	_refresh_gender_buttons()
	if not _classes.is_empty():
		var cdef := _classes[_selected_class_idx]
		if g == "female" and not ClassCatalog.has_dedicated_female_model(str(cdef["id"])):
			_class_note_label.text = str(cdef["asset_note"]) + " (Uses compatible KayKit modular appearance.)"
		else:
			_class_note_label.text = str(cdef["asset_note"])
	_sync_appearance_from_controls()


func _refresh_gender_buttons() -> void:
	if _male_btn == null or _female_btn == null:
		return
	if _selected_gender == "male":
		EtheriaAuthTheme.style_primary_button(_male_btn)
		EtheriaAuthTheme.style_secondary_button(_female_btn)
	else:
		EtheriaAuthTheme.style_secondary_button(_male_btn)
		EtheriaAuthTheme.style_primary_button(_female_btn)


func _on_appearance_changed(_idx: int) -> void:
	_sync_appearance_from_controls()


func _sync_appearance_from_controls() -> void:
	if _classes.is_empty():
		return
	var cdef := _classes[_selected_class_idx]
	_appearance["appearance_type"] = _selected_gender
	if _variant_option.selected >= 0:
		_appearance["model_variant"] = str(_variant_option.get_item_metadata(_variant_option.selected))
	if _weapon_option.selected >= 0:
		_appearance["weapon_style"] = str(_weapon_option.get_item_metadata(_weapon_option.selected))
	if _tint_option.selected >= 0:
		_appearance["outfit_tint"] = str(_tint_option.get_item_metadata(_tint_option.selected))
	_appearance["show_headgear"] = _headgear_check.button_pressed
	_appearance["show_cape"] = _cape_check.button_pressed
	_preview.show_character(str(cdef["id"]), _appearance)


func _on_create_pressed() -> void:
	if _busy:
		return
	var cname := _name_input.text.strip_edges()
	if cname.length() < 3 or cname.length() > 20:
		EtheriaAuthTheme.set_status_banner(_status_banner, "Character name must be 3–20 characters.", "error")
		_name_input.grab_focus()
		return
	if _gateway == null or not _gateway.is_authenticated():
		EtheriaAuthTheme.set_status_banner(_status_banner, "Not signed in. Please log in first.", "error")
		return
	_sync_appearance_from_controls()
	var cdef := _classes[_selected_class_idx]
	var reg: Dictionary = _gateway.get("selected_region") if _gateway.get("selected_region") is Dictionary else {}
	var region_id := str(reg.get("id", "ph-mnl"))
	var target_slot := int(_gateway.get_meta("pending_create_slot", 0))
	_set_busy(true)
	EtheriaAuthTheme.set_status_banner(_status_banner, "Forging character...", "info")
	_gateway.create_character(cname, str(cdef["id"]), _appearance, region_id, target_slot)


func _on_character_created(success: bool, ch: Dictionary, err: String) -> void:
	if _gateway != null and _gateway.has_meta("pending_create_slot"):
		_gateway.remove_meta("pending_create_slot")
	if not success:
		_set_busy(false)
		EtheriaAuthTheme.set_status_banner(_status_banner, err, "error")
		return
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx("create")
	_created_character = ch.duplicate(true)
	var char_id := int(_created_character.get("id", 0))
	if _gateway != null and char_id > 0 and _gateway.has_method("enter_world"):
		_gateway.set("selected_character", _created_character)
		EtheriaAuthTheme.set_status_banner(_status_banner, "Character created! Entering world...", "success")
		_gateway.enter_world(char_id)
		return
	_set_busy(false)
	EtheriaAuthTheme.set_status_banner(_status_banner, "Character created! Entering world...", "success")
	await get_tree().create_timer(0.35).timeout
	if is_inside_tree():
		var loader := WorldLoadingScreen.new()
		get_tree().root.add_child(loader)
		loader.start_world_load(MAIN_SCENE_PATH, _created_character)


func _on_world_entry_verified(success: bool, handoff_data: Dictionary, err: String) -> void:
	if not success:
		_set_busy(false)
		EtheriaAuthTheme.set_status_banner(_status_banner, err, "error")
		await get_tree().create_timer(0.6).timeout
		if is_inside_tree():
			_transition_to(SELECTION_SCENE_PATH)
		return
	if _gateway != null and not _created_character.is_empty():
		_created_character = _gateway.merge_authoritative_character_state(_created_character, handoff_data)
		_gateway.set("selected_character", _created_character)
		var reg: Dictionary = _gateway.get("selected_region") if _gateway.get("selected_region") is Dictionary else {}
		if bool(reg.get("has_endpoint", false)) and not str(reg.get("ip", "")).is_empty():
			OS.set_environment("ETHERIA_SERVER_ADDRESS", str(reg["ip"]))
			OS.set_environment("ETHERIA_SERVER_PORT", str(reg["port"]))
			OS.set_environment("ETHERIA_CONNECT", "1")
		else:
			OS.set_environment("ETHERIA_SERVER_ADDRESS", "")
			OS.set_environment("ETHERIA_CONNECT", "0")
		OS.set_environment("ETHERIA_PLAYER_NAME", str(handoff_data.get("name", _created_character.get("name", "Adventurer"))))
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.fade_out_music(0.55)
	await get_tree().create_timer(0.35).timeout
	if is_inside_tree():
		var loader := WorldLoadingScreen.new()
		get_tree().root.add_child(loader)
		loader.start_world_load(MAIN_SCENE_PATH, _created_character)


func _on_back_pressed() -> void:
	if _busy:
		return
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx("click")
	_transition_to(SELECTION_SCENE_PATH)


func _set_busy(busy: bool) -> void:
	_busy = busy
	if _create_button != null:
		_create_button.disabled = busy
		_create_button.text = "CREATING..." if busy else "CREATE CHARACTER"
	if _back_button != null:
		_back_button.disabled = busy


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
