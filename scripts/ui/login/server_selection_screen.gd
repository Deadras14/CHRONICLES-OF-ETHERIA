extends CanvasLayer

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")
const AuthWorldBackdrop := preload("res://scripts/ui/login/auth_world_backdrop.gd")
const RegionCatalog := preload("res://scripts/ui/login/region_catalog.gd")

const LOGIN_SCENE_PATH := "res://scenes/ui/login/login_screen.tscn"
const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"
const GAME_VERSION := "v0.1.0-alpha"

signal realm_selected(region: Dictionary)

var _root: Control
var _brand: Dictionary = {}
var _status_banner: Dictionary = {}
var _footer: Dictionary = {}
var _right_margin: MarginContainer
var _account_label: Label
var _list_vbox: VBoxContainer
var _enter_button: Button
var _refresh_button: Button
var _sign_out_button: Button

var _regions: Array[Dictionary] = []
var _row_panels: Array[PanelContainer] = []
var _selected_index: int = 0
var _busy: bool = false


func _ready() -> void:
	_regions = RegionCatalog.load_regions(true)
	_build_ui()
	_populate_account_info()
	_render_region_rows()
	_select_region(0)
	_update_responsive_layout()
	get_viewport().size_changed.connect(_update_responsive_layout)
	_fade_in()
	_check_auth_health()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var base_bg := ColorRect.new()
	base_bg.color = EtheriaAuthTheme.COL_BG_DEEP
	base_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(base_bg)

	var split := HBoxContainer.new()
	split.set_anchors_preset(Control.PRESET_FULL_RECT)
	split.add_theme_constant_override("separation", 0)
	_root.add_child(split)

	# --- LEFT 60%: Cinematic 3D Fantasy World ---
	var left_pane := Control.new()
	left_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_pane.size_flags_stretch_ratio = 1.5
	left_pane.clip_contents = true
	split.add_child(left_pane)

	left_pane.add_child(AuthWorldBackdrop.new())
	_brand = EtheriaAuthTheme.make_brand_overlay(left_pane)

	var seam := ColorRect.new()
	seam.color = Color(0.86, 0.71, 0.43, 0.48)
	seam.custom_minimum_size = Vector2(2, 0)
	seam.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(seam)

	# --- RIGHT 40%: Regional Server Selection Panel ---
	var right_pane := Control.new()
	right_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_pane.size_flags_stretch_ratio = 1.0
	split.add_child(right_pane)

	var panel_grad := Gradient.new()
	panel_grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	panel_grad.colors = PackedColorArray([
		Color(0.055, 0.072, 0.145, 0.98),
		Color(0.036, 0.048, 0.098, 0.99),
		Color(0.025, 0.034, 0.074, 1.0),
	])
	var panel_tex := GradientTexture2D.new()
	panel_tex.gradient = panel_grad
	panel_tex.fill_from = Vector2(0.5, 0.0)
	panel_tex.fill_to = Vector2(0.5, 1.0)

	var right_bg := TextureRect.new()
	right_bg.texture = panel_tex
	right_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	right_bg.stretch_mode = TextureRect.STRETCH_SCALE
	right_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	right_pane.add_child(right_bg)

	_right_margin = MarginContainer.new()
	_right_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_right_margin.add_theme_constant_override("margin_left", 36)
	_right_margin.add_theme_constant_override("margin_right", 36)
	_right_margin.add_theme_constant_override("margin_top", 22)
	_right_margin.add_theme_constant_override("margin_bottom", 20)
	right_pane.add_child(_right_margin)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 10)
	outer_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_margin.add_child(outer_vbox)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var card_sb := EtheriaAuthTheme.make_glass_panel_style()
	card_sb.content_margin_top = 18
	card_sb.content_margin_bottom = 16
	card_sb.content_margin_left = 22
	card_sb.content_margin_right = 22
	card.add_theme_stylebox_override("panel", card_sb)
	outer_vbox.add_child(card)

	var card_vbox := VBoxContainer.new()
	card_vbox.add_theme_constant_override("separation", 10)
	card_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(card_vbox)

	# Header + Sign Out row
	var top_bar := HBoxContainer.new()
	card_vbox.add_child(top_bar)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	var hdr_col := VBoxContainer.new()
	hdr_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_col.add_theme_constant_override("separation", 2)
	top_bar.add_child(hdr_col)

	var title := Label.new()
	title.text = "SELECT YOUR REALM"
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	hdr_col.add_child(title)

	_account_label = Label.new()
	_account_label.text = "Adventurer Session"
	if f_body != null:
		_account_label.add_theme_font_override("font", f_body)
	_account_label.add_theme_font_size_override("font_size", 14)
	_account_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
	hdr_col.add_child(_account_label)

	_sign_out_button = Button.new()
	_sign_out_button.text = "Sign Out"
	EtheriaAuthTheme.style_link_button(_sign_out_button)
	_sign_out_button.pressed.connect(_on_sign_out_pressed)
	top_bar.add_child(_sign_out_button)

	card_vbox.add_child(EtheriaAuthTheme.make_gold_divider("ASIA-FIRST REALMS"))

	# Scrollable server region list
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_vbox.add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 7)
	scroll.add_child(_list_vbox)

	_status_banner = EtheriaAuthTheme.make_status_banner()
	card_vbox.add_child(_status_banner["panel"] as PanelContainer)

	# Action buttons
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	card_vbox.add_child(btn_row)

	_refresh_button = Button.new()
	_refresh_button.text = "REFRESH"
	EtheriaAuthTheme.style_secondary_button(_refresh_button)
	_refresh_button.custom_minimum_size = Vector2(115, 46)
	_refresh_button.pressed.connect(_on_refresh_pressed)
	btn_row.add_child(_refresh_button)

	_enter_button = Button.new()
	_enter_button.text = "ENTER REALM"
	EtheriaAuthTheme.style_primary_button(_enter_button)
	_enter_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enter_button.custom_minimum_size = Vector2(0, 46)
	_enter_button.pressed.connect(_on_enter_pressed)
	btn_row.add_child(_enter_button)

	var footer_sep := ColorRect.new()
	footer_sep.color = Color(0.84, 0.70, 0.42, 0.22)
	footer_sep.custom_minimum_size = Vector2(0, 1)
	outer_vbox.add_child(footer_sep)

	_footer = EtheriaAuthTheme.make_footer(GAME_VERSION)
	outer_vbox.add_child(_footer["row"] as HBoxContainer)


func _render_region_rows() -> void:
	for child in _list_vbox.get_children():
		child.queue_free()
	_row_panels.clear()

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	for i in _regions.size():
		var reg := _regions[i]
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		panel.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton:
				var mb := ev as InputEventMouseButton
				if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
					_select_region(i)
		)
		_list_vbox.add_child(panel)
		_row_panels.append(panel)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(hbox)

		# Country / Flag Crest Badge
		var badge := PanelContainer.new()
		badge.custom_minimum_size = Vector2(44, 34)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var b_sb := StyleBoxFlat.new()
		b_sb.bg_color = Color(0.08, 0.13, 0.24, 1.0) if bool(reg["recommended"]) else Color(0.05, 0.07, 0.13, 1.0)
		b_sb.border_color = EtheriaAuthTheme.COL_GOLD if bool(reg["recommended"]) else Color(0.45, 0.52, 0.70, 0.45)
		b_sb.set_border_width_all(1)
		b_sb.set_corner_radius_all(5)
		badge.add_theme_stylebox_override("panel", b_sb)
		hbox.add_child(badge)

		var code_lbl := Label.new()
		code_lbl.text = str(reg["code"])
		code_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		code_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if f_title != null:
			code_lbl.add_theme_font_override("font", f_title)
		code_lbl.add_theme_font_size_override("font_size", 12)
		code_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD if bool(reg["recommended"]) else EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
		badge.add_child(code_lbl)

		# Left info column: Region + Server Name
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(info)

		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 6)
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(top_row)

		var reg_lbl := Label.new()
		reg_lbl.text = str(reg["region_name"])
		if f_title != null:
			reg_lbl.add_theme_font_override("font", f_title)
		reg_lbl.add_theme_font_size_override("font_size", 12)
		reg_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
		top_row.add_child(reg_lbl)

		if bool(reg["recommended"]):
			var rec_lbl := Label.new()
			rec_lbl.text = "RECOMMENDED"
			if f_title != null:
				rec_lbl.add_theme_font_override("font", f_title)
			rec_lbl.add_theme_font_size_override("font_size", 9)
			rec_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
			top_row.add_child(rec_lbl)

		var srv_lbl := Label.new()
		srv_lbl.text = str(reg["server_name"])
		if f_body != null:
			srv_lbl.add_theme_font_override("font", f_body)
		srv_lbl.add_theme_font_size_override("font_size", 13)
		srv_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
		info.add_child(srv_lbl)

		# Right status column: Status + Latency + Pop
		var right_col := VBoxContainer.new()
		right_col.alignment = BoxContainer.ALIGNMENT_CENTER
		right_col.add_theme_constant_override("separation", 1)
		right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(right_col)

		var st := str(reg["status"])
		var st_lbl := Label.new()
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if f_title != null:
			st_lbl.add_theme_font_override("font", f_title)
		st_lbl.add_theme_font_size_override("font_size", 10)
		match st:
			"online":
				st_lbl.text = "ONLINE"
				st_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_STATUS_OK)
			"maintenance":
				st_lbl.text = "MAINTENANCE"
				st_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_STATUS_WARN)
			"local_dev":
				st_lbl.text = "LOCAL DEV"
				st_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE)
			"offline":
				st_lbl.text = "OFFLINE"
				st_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_STATUS_ERR)
			_:
				st_lbl.text = "PLANNED"
				st_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
		right_col.add_child(st_lbl)

		var lat := int(reg["latency_ms"])
		var lat_str := "%d ms" % lat if lat >= 0 else "-- ms"
		var meta_lbl := Label.new()
		meta_lbl.text = "%s • Pop: %s" % [lat_str, str(reg["population"])]
		meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if f_body != null:
			meta_lbl.add_theme_font_override("font", f_body)
		meta_lbl.add_theme_font_size_override("font_size", 12)
		meta_lbl.add_theme_color_override("font_color", Color(0.58, 0.64, 0.76, 0.85))
		right_col.add_child(meta_lbl)


func _select_region(idx: int) -> void:
	if _regions.is_empty():
		return
	_selected_index = clampi(idx, 0, _regions.size() - 1)
	for i in _row_panels.size():
		var is_sel := i == _selected_index
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.12, 0.22, 0.94) if is_sel else Color(0.032, 0.045, 0.095, 0.82)
		sb.border_color = EtheriaAuthTheme.COL_GOLD if is_sel else Color(0.36, 0.44, 0.62, 0.32)
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 7
		sb.content_margin_bottom = 7
		_row_panels[i].add_theme_stylebox_override("panel", sb)

	var sel := _regions[_selected_index]
	var st := str(sel["status"])
	var can_connect := bool(sel["has_endpoint"]) and (st == "online" or st == "local_dev")
	_enter_button.disabled = not can_connect
	if st == "planned":
		EtheriaAuthTheme.set_status_banner(_status_banner, "%s is a planned launch region (not yet deployed). Select Local Dedicated Server to test locally." % str(sel["server_name"]), "info")
	elif st == "maintenance":
		EtheriaAuthTheme.set_status_banner(_status_banner, "%s is currently under maintenance." % str(sel["server_name"]), "warn")
	elif st == "offline":
		EtheriaAuthTheme.set_status_banner(_status_banner, "%s is offline." % str(sel["server_name"]), "error")
	else:
		(_status_banner["panel"] as PanelContainer).visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_DOWN:
				_select_region(_selected_index + 1)
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_UP:
				_select_region(_selected_index - 1)
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_ENTER or ke.keycode == KEY_KP_ENTER:
				if not _enter_button.disabled:
					_on_enter_pressed()
				get_viewport().set_input_as_handled()


func _populate_account_info() -> void:
	var gw := get_node_or_null("/root/AuthGateway")
	if gw != null and gw.is_authenticated():
		_account_label.text = "Signed in as %s" % str(gw.get("username"))
	else:
		_account_label.text = "Adventurer Session (Local)"


func _check_auth_health() -> void:
	var gw := get_node_or_null("/root/AuthGateway")
	if gw == null:
		EtheriaAuthTheme.set_server_status(_footer, false)
		return
	if not gw.health_checked.is_connected(_on_auth_health):
		gw.health_checked.connect(_on_auth_health)
	gw.check_health()


func _on_auth_health(online: bool, detail: String) -> void:
	EtheriaAuthTheme.set_server_status(_footer, online, detail if online else "")


func _on_refresh_pressed() -> void:
	_regions = RegionCatalog.load_regions(true)
	_render_region_rows()
	_select_region(_selected_index)
	_check_auth_health()


func _on_enter_pressed() -> void:
	if _busy or _regions.is_empty():
		return
	var sel := _regions[_selected_index]
	var st := str(sel["status"])
	if not bool(sel["has_endpoint"]) or (st != "online" and st != "local_dev"):
		return
	_busy = true
	_enter_button.disabled = true
	_enter_button.text = "CONNECTING..."
	realm_selected.emit(sel)
	# Pass selected host/port via environment for main.tscn auto-connect (never passes password/session token)
	OS.set_environment("ETHERIA_SERVER_ADDRESS", str(sel["ip"]))
	OS.set_environment("ETHERIA_SERVER_PORT", str(sel["port"]))
	var gw := get_node_or_null("/root/AuthGateway")
	if gw != null and not str(gw.get("username")).is_empty():
		OS.set_environment("ETHERIA_PLAYER_NAME", str(gw.get("username")))
	OS.set_environment("ETHERIA_CONNECT", "1")
	_transition_to(MAIN_SCENE_PATH)


func _on_sign_out_pressed() -> void:
	if _busy:
		return
	_busy = true
	var gw := get_node_or_null("/root/AuthGateway")
	if gw != null and gw.is_authenticated():
		gw.logout()
	_transition_to(LOGIN_SCENE_PATH)


func _update_responsive_layout() -> void:
	var vp_size := get_viewport().get_visible_rect().size
	EtheriaAuthTheme.update_brand_scale(_brand, vp_size.x)
	if _right_margin != null:
		var side_pad := int(clampf(vp_size.x * 0.028, 18.0, 52.0))
		var vert_pad := int(clampf(vp_size.y * 0.024, 14.0, 34.0))
		_right_margin.add_theme_constant_override("margin_left", side_pad)
		_right_margin.add_theme_constant_override("margin_right", side_pad)
		_right_margin.add_theme_constant_override("margin_top", vert_pad)
		_right_margin.add_theme_constant_override("margin_bottom", int(maxf(12.0, vert_pad * 0.72)))


func _fade_in() -> void:
	if _root == null:
		return
	_root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _transition_to(scene_path: String) -> void:
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if is_inside_tree():
		get_tree().change_scene_to_file(scene_path)
