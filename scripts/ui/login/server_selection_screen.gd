extends CanvasLayer

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")
const AuthWorldBackdrop := preload("res://scripts/ui/login/auth_world_backdrop.gd")
const RegionCatalog := preload("res://scripts/ui/login/region_catalog.gd")

const LOGIN_SCENE_PATH := "res://scenes/ui/login/login_screen.tscn"
const CHARACTER_SELECT_SCENE_PATH := "res://scenes/ui/loading/cinematic_loading_screen.tscn"
const GAME_VERSION := "v0.1.0-alpha"
const AUTO_REFRESH_SEC := 12.0

signal realm_selected(region: Dictionary)

var _root: Control
var _brand: Dictionary = {}
var _status_banner: Dictionary = {}
var _footer: Dictionary = {}
var _right_margin: MarginContainer
var _account_label: Label
var _region_header_lbl: Label
var _list_vbox: VBoxContainer
var _selected_card: PanelContainer
var _selected_name_lbl: Label
var _selected_meta_lbl: Label
var _selected_status_lbl: Label
var _enter_button: Button
var _refresh_button: Button
var _back_button: Button

var _servers: Array[Dictionary] = []
var _row_panels: Array[PanelContainer] = []
var _selected_index: int = 0
var _busy: bool = false
var _refresh_timer: Timer


func _ready() -> void:
	_servers = RegionCatalog.load_fallback_servers()
	_build_ui()
	_populate_account_info()
	_render_server_rows()
	_select_server(0)
	_update_responsive_layout()
	get_viewport().size_changed.connect(_update_responsive_layout)
	_fade_in()
	_bind_gateway()
	_fetch_live_servers()
	_check_auth_health()

	_refresh_timer = Timer.new()
	_refresh_timer.wait_time = AUTO_REFRESH_SEC
	_refresh_timer.autostart = true
	_refresh_timer.timeout.connect(_fetch_live_servers)
	add_child(_refresh_timer)


func _bind_gateway() -> void:
	var gw := get_node_or_null("/root/AuthGateway")
	if gw == null:
		return
	if not gw.servers_loaded.is_connected(_on_servers_loaded):
		gw.servers_loaded.connect(_on_servers_loaded)
	if not gw.server_selected_result.is_connected(_on_server_selected_result):
		gw.server_selected_result.connect(_on_server_selected_result)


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
	left_pane.size_flags_stretch_ratio = 1.45
	left_pane.clip_contents = true
	split.add_child(left_pane)

	left_pane.add_child(AuthWorldBackdrop.new())
	_brand = EtheriaAuthTheme.make_brand_overlay(left_pane)

	var seam := ColorRect.new()
	seam.color = Color(0.86, 0.71, 0.43, 0.48)
	seam.custom_minimum_size = Vector2(2, 0)
	seam.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(seam)

	# --- RIGHT 40%: Asia — Philippines Server Selection ---
	var right_pane := Control.new()
	right_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_pane.size_flags_stretch_ratio = 1.05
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
	_right_margin.add_theme_constant_override("margin_left", 32)
	_right_margin.add_theme_constant_override("margin_right", 32)
	_right_margin.add_theme_constant_override("margin_top", 18)
	_right_margin.add_theme_constant_override("margin_bottom", 16)
	right_pane.add_child(_right_margin)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 8)
	outer_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_margin.add_child(outer_vbox)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var card_sb := EtheriaAuthTheme.make_glass_panel_style()
	card_sb.content_margin_top = 16
	card_sb.content_margin_bottom = 14
	card_sb.content_margin_left = 20
	card_sb.content_margin_right = 20
	card.add_theme_stylebox_override("panel", card_sb)
	outer_vbox.add_child(card)

	var card_vbox := VBoxContainer.new()
	card_vbox.add_theme_constant_override("separation", 8)
	card_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(card_vbox)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	# HEADER: SELECT YOUR SERVER + Region: Asia — Philippines
	var top_bar := HBoxContainer.new()
	card_vbox.add_child(top_bar)

	var hdr_col := VBoxContainer.new()
	hdr_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr_col.add_theme_constant_override("separation", 2)
	top_bar.add_child(hdr_col)

	var title := Label.new()
	title.text = "SELECT YOUR SERVER"
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	hdr_col.add_child(title)

	_region_header_lbl = Label.new()
	_region_header_lbl.text = "Region: Asia — Philippines"
	if f_title != null:
		_region_header_lbl.add_theme_font_override("font", f_title)
	_region_header_lbl.add_theme_font_size_override("font_size", 12)
	_region_header_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	hdr_col.add_child(_region_header_lbl)

	_account_label = Label.new()
	_account_label.text = "Adventurer Session"
	if f_body != null:
		_account_label.add_theme_font_override("font", f_body)
	_account_label.add_theme_font_size_override("font_size", 13)
	_account_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
	hdr_col.add_child(_account_label)

	card_vbox.add_child(EtheriaAuthTheme.make_gold_divider("ASIA — PHILIPPINES"))

	# Scrollable server list
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card_vbox.add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 7)
	scroll.add_child(_list_vbox)

	# Selected Server Summary Card
	_selected_card = PanelContainer.new()
	var sel_sb := StyleBoxFlat.new()
	sel_sb.bg_color = Color(0.05, 0.08, 0.16, 0.92)
	sel_sb.border_color = EtheriaAuthTheme.COL_GOLD
	sel_sb.set_border_width_all(1)
	sel_sb.set_corner_radius_all(6)
	sel_sb.content_margin_left = 12
	sel_sb.content_margin_right = 12
	sel_sb.content_margin_top = 8
	sel_sb.content_margin_bottom = 8
	_selected_card.add_theme_stylebox_override("panel", sel_sb)
	card_vbox.add_child(_selected_card)

	var sel_vbox := VBoxContainer.new()
	sel_vbox.add_theme_constant_override("separation", 2)
	_selected_card.add_child(sel_vbox)

	_selected_name_lbl = Label.new()
	_selected_name_lbl.text = "SELECTED SERVER"
	if f_title != null:
		_selected_name_lbl.add_theme_font_override("font", f_title)
	_selected_name_lbl.add_theme_font_size_override("font_size", 13)
	_selected_name_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	sel_vbox.add_child(_selected_name_lbl)

	_selected_meta_lbl = Label.new()
	_selected_meta_lbl.text = "Region: Asia — Philippines • Players: 0 / 500"
	if f_body != null:
		_selected_meta_lbl.add_theme_font_override("font", f_body)
	_selected_meta_lbl.add_theme_font_size_override("font_size", 13)
	_selected_meta_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	sel_vbox.add_child(_selected_meta_lbl)

	_selected_status_lbl = Label.new()
	_selected_status_lbl.text = "Status: OFFLINE • Ping: -- ms"
	if f_body != null:
		_selected_status_lbl.add_theme_font_override("font", f_body)
	_selected_status_lbl.add_theme_font_size_override("font_size", 12)
	_selected_status_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
	sel_vbox.add_child(_selected_status_lbl)

	# Population Legend
	var legend_row := HBoxContainer.new()
	legend_row.alignment = BoxContainer.ALIGNMENT_CENTER
	legend_row.add_theme_constant_override("separation", 12)
	card_vbox.add_child(legend_row)
	_add_legend_item(legend_row, Color(0.28, 0.85, 0.48), "GREEN — Few players", f_body)
	_add_legend_item(legend_row, Color(0.96, 0.64, 0.22), "ORANGE — Moderate", f_body)
	_add_legend_item(legend_row, Color(0.94, 0.28, 0.28), "RED — High / Full", f_body)

	_status_banner = EtheriaAuthTheme.make_status_banner()
	card_vbox.add_child(_status_banner["panel"] as PanelContainer)

	# Action buttons: BACK | REFRESH | SELECT SERVER
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	card_vbox.add_child(btn_row)

	_back_button = Button.new()
	_back_button.text = "BACK"
	EtheriaAuthTheme.style_secondary_button(_back_button)
	_back_button.custom_minimum_size = Vector2(88, 44)
	_back_button.pressed.connect(_on_back_pressed)
	btn_row.add_child(_back_button)

	_refresh_button = Button.new()
	_refresh_button.text = "REFRESH"
	EtheriaAuthTheme.style_secondary_button(_refresh_button)
	_refresh_button.custom_minimum_size = Vector2(100, 44)
	_refresh_button.pressed.connect(_on_refresh_pressed)
	btn_row.add_child(_refresh_button)

	_enter_button = Button.new()
	_enter_button.text = "SELECT SERVER"
	EtheriaAuthTheme.style_primary_button(_enter_button)
	_enter_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enter_button.custom_minimum_size = Vector2(0, 44)
	_enter_button.pressed.connect(_on_enter_pressed)
	btn_row.add_child(_enter_button)

	var footer_sep := ColorRect.new()
	footer_sep.color = Color(0.84, 0.70, 0.42, 0.22)
	footer_sep.custom_minimum_size = Vector2(0, 1)
	outer_vbox.add_child(footer_sep)

	_footer = EtheriaAuthTheme.make_footer(GAME_VERSION)
	outer_vbox.add_child(_footer["row"] as HBoxContainer)


func _add_legend_item(parent: HBoxContainer, col: Color, text: String, f_body: Font) -> void:
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", 4)
	parent.add_child(item)

	var dot := ColorRect.new()
	dot.color = col
	dot.custom_minimum_size = Vector2(8, 8)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	item.add_child(dot)

	var lbl := Label.new()
	lbl.text = text
	if f_body != null:
		lbl.add_theme_font_override("font", f_body)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
	item.add_child(lbl)


func _render_server_rows() -> void:
	for child in _list_vbox.get_children():
		child.queue_free()
	_row_panels.clear()

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	for i in _servers.size():
		var srv := _servers[i]
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var selectable := bool(srv.get("is_selectable", false))
		panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if selectable else Control.CURSOR_ARROW
		panel.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton:
				var mb := ev as InputEventMouseButton
				if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
					_select_server(i)
		)
		_list_vbox.add_child(panel)
		_row_panels.append(panel)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(hbox)

		# Server Number Crest Badge
		var badge := PanelContainer.new()
		badge.custom_minimum_size = Vector2(46, 36)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var b_sb := StyleBoxFlat.new()
		b_sb.bg_color = Color(0.08, 0.13, 0.24, 1.0) if selectable else Color(0.05, 0.06, 0.10, 0.9)
		b_sb.border_color = EtheriaAuthTheme.COL_GOLD if selectable else Color(0.42, 0.46, 0.56, 0.35)
		b_sb.set_border_width_all(1)
		b_sb.set_corner_radius_all(5)
		badge.add_theme_stylebox_override("panel", b_sb)
		hbox.add_child(badge)

		var num_lbl := Label.new()
		num_lbl.text = "S%d" % int(srv.get("server_number", i + 1))
		num_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		if f_title != null:
			num_lbl.add_theme_font_override("font", f_title)
		num_lbl.add_theme_font_size_override("font_size", 12)
		num_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD if selectable else EtheriaAuthTheme.COL_TEXT_MUTED)
		badge.add_child(num_lbl)

		# Left info column: Server Number + Name + Region
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 1)
		info.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(info)

		var top_row := HBoxContainer.new()
		top_row.add_theme_constant_override("separation", 6)
		top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		info.add_child(top_row)

		var name_lbl := Label.new()
		name_lbl.text = "SERVER %d — %s" % [int(srv.get("server_number", i + 1)), str(srv.get("server_name", "Asteria")).to_upper()]
		if f_title != null:
			name_lbl.add_theme_font_override("font", f_title)
		name_lbl.add_theme_font_size_override("font_size", 13)
		name_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY if selectable else EtheriaAuthTheme.COL_TEXT_MUTED)
		top_row.add_child(name_lbl)

		var loc_lbl := Label.new()
		loc_lbl.text = "%s (%s)" % [str(srv.get("region_display", "Asia — Philippines")), str(srv.get("location", "Philippines"))]
		if f_body != null:
			loc_lbl.add_theme_font_override("font", f_body)
		loc_lbl.add_theme_font_size_override("font_size", 12)
		loc_lbl.add_theme_color_override("font_color", Color(0.62, 0.68, 0.80, 0.85))
		info.add_child(loc_lbl)

		# Right status column: Population Color Dot + Status + Players + Ping
		var right_col := VBoxContainer.new()
		right_col.alignment = BoxContainer.ALIGNMENT_CENTER
		right_col.add_theme_constant_override("separation", 2)
		right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hbox.add_child(right_col)

		var st := str(srv.get("status", "offline")).to_lower()
		var is_full := bool(srv.get("is_full", false))
		var pop_col := RegionCatalog.population_color_to_godot(str(srv.get("population_color", "green")), st)

		var status_row := HBoxContainer.new()
		status_row.alignment = BoxContainer.ALIGNMENT_END
		status_row.add_theme_constant_override("separation", 5)
		status_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		right_col.add_child(status_row)

		var dot := ColorRect.new()
		dot.color = pop_col
		dot.custom_minimum_size = Vector2(9, 9)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		status_row.add_child(dot)

		var st_lbl := Label.new()
		if f_title != null:
			st_lbl.add_theme_font_override("font", f_title)
		st_lbl.add_theme_font_size_override("font_size", 10)
		if st == "maintenance":
			st_lbl.text = "MAINTENANCE"
			st_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_STATUS_WARN)
		elif st != "online":
			st_lbl.text = "OFFLINE"
			st_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_STATUS_ERR)
		elif is_full:
			st_lbl.text = "FULL"
			st_lbl.add_theme_color_override("font_color", pop_col)
		else:
			st_lbl.text = "ONLINE • %s" % str(srv.get("population_level", "LOW"))
			st_lbl.add_theme_color_override("font_color", pop_col)
		status_row.add_child(st_lbl)

		var online := int(srv.get("online_players", 0))
		var max_cap := int(srv.get("max_capacity", 500))
		var pct := int(srv.get("population_pct", 0))
		var lat := int(srv.get("latency_ms", -1))
		var lat_str := "%d ms" % lat if lat >= 0 else "-- ms"
		var meta_lbl := Label.new()
		meta_lbl.text = "%d / %d (%d%%) • %s" % [online, max_cap, pct, lat_str]
		meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if f_body != null:
			meta_lbl.add_theme_font_override("font", f_body)
		meta_lbl.add_theme_font_size_override("font_size", 12)
		meta_lbl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.86, 0.90))
		right_col.add_child(meta_lbl)


func _select_server(idx: int) -> void:
	if _servers.is_empty():
		_enter_button.disabled = true
		return
	_selected_index = clampi(idx, 0, _servers.size() - 1)
	for i in _row_panels.size():
		var is_sel := i == _selected_index
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.08, 0.12, 0.22, 0.94) if is_sel else Color(0.032, 0.045, 0.095, 0.82)
		sb.border_color = EtheriaAuthTheme.COL_GOLD if is_sel else Color(0.36, 0.44, 0.62, 0.32)
		sb.set_border_width_all(2 if is_sel else 1)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		sb.content_margin_top = 7
		sb.content_margin_bottom = 7
		_row_panels[i].add_theme_stylebox_override("panel", sb)

	var sel := _servers[_selected_index]
	var st := str(sel.get("status", "offline")).to_lower()
	var is_full := bool(sel.get("is_full", false))
	var selectable := bool(sel.get("is_selectable", false))
	var online := int(sel.get("online_players", 0))
	var max_cap := int(sel.get("max_capacity", 500))
	var pct := int(sel.get("population_pct", 0))
	var lat := int(sel.get("latency_ms", -1))
	var lat_str := "%d ms" % lat if lat >= 0 else "-- ms"

	_selected_name_lbl.text = "SERVER %d — %s" % [int(sel.get("server_number", _selected_index + 1)), str(sel.get("server_name", "Asteria")).to_upper()]
	_selected_meta_lbl.text = "Region: %s • Players: %d / %d (%d%%)" % [str(sel.get("region_display", "Asia — Philippines")), online, max_cap, pct]
	_selected_status_lbl.text = "Status: %s • Population: %s • Ping: %s" % [
		"FULL" if is_full else st.to_upper(),
		str(sel.get("population_level", "LOW")),
		lat_str,
	]

	_enter_button.disabled = not selectable
	if st == "maintenance":
		var msg := str(sel.get("maintenance_message", ""))
		if msg.is_empty():
			msg = "%s is currently under maintenance." % str(sel.get("server_name", "Server"))
		EtheriaAuthTheme.set_status_banner(_status_banner, msg, "warn")
	elif st != "online":
		EtheriaAuthTheme.set_status_banner(_status_banner, "%s is currently OFFLINE (no active heartbeat)." % str(sel.get("server_name", "Server")), "error")
	elif is_full:
		EtheriaAuthTheme.set_status_banner(_status_banner, "%s is FULL (%d / %d). Direct connection disabled at 100%% capacity." % [str(sel.get("server_name", "Server")), online, max_cap], "error")
	else:
		(_status_banner["panel"] as PanelContainer).visible = false


func _fetch_live_servers() -> void:
	var gw := get_node_or_null("/root/AuthGateway")
	if gw == null:
		return
	gw.fetch_servers()


func _on_servers_loaded(success: bool, data: Dictionary, err: String) -> void:
	if not success:
		EtheriaAuthTheme.set_status_banner(_status_banner, err if not err.is_empty() else "Failed to refresh server list.", "warn")
		return
	var raw_list: Variant = data.get("servers", [])
	if raw_list is Array:
		var parsed := RegionCatalog.normalize_server_list(raw_list as Array)
		if not parsed.is_empty():
			_servers = parsed
			_measure_pings()
			_render_server_rows()
			_select_server(_selected_index)


func _measure_pings() -> void:
	for i in _servers.size():
		var srv := _servers[i]
		if str(srv.get("status", "offline")) != "online":
			srv["latency_ms"] = -1
			continue
		var host := str(srv.get("host", ""))
		var port := int(srv.get("port", 0))
		if host.is_empty() or port <= 0:
			srv["latency_ms"] = -1
			continue
		var t0 := Time.get_ticks_msec()
		var udp := PacketPeerUDP.new()
		if udp.connect_to_host(host, port) == OK:
			srv["latency_ms"] = maxi(Time.get_ticks_msec() - t0, 1)
			udp.close()
		else:
			srv["latency_ms"] = -1


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if ke.keycode == KEY_DOWN:
				_select_server(_selected_index + 1)
				get_viewport().set_input_as_handled()
			elif ke.keycode == KEY_UP:
				_select_server(_selected_index - 1)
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
		_account_label.text = "Adventurer Session"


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
	_fetch_live_servers()
	_check_auth_health()


func _on_enter_pressed() -> void:
	if _busy or _servers.is_empty():
		return
	var sel := _servers[_selected_index]
	if not bool(sel.get("is_selectable", false)):
		return
	_busy = true
	_enter_button.disabled = true
	_enter_button.text = "CONNECTING..."
	var gw := get_node_or_null("/root/AuthGateway")
	if gw != null and gw.is_authenticated():
		gw.select_server(str(sel.get("server_id", "")), 0)
		return
	realm_selected.emit(sel)
	if gw != null:
		gw.set("selected_region", sel)
		gw.set("selected_server", sel)
	_transition_to(CHARACTER_SELECT_SCENE_PATH)


func _on_server_selected_result(success: bool, data: Dictionary, err: String) -> void:
	if not success:
		_busy = false
		_enter_button.text = "SELECT SERVER"
		_select_server(_selected_index)
		EtheriaAuthTheme.set_status_banner(_status_banner, err if not err.is_empty() else "Could not reserve server slot.", "error")
		return
	var sel := _servers[_selected_index].duplicate()
	sel["host"] = str(data.get("host", sel.get("host", "")))
	sel["port"] = int(data.get("port", sel.get("port", 7777)))
	sel["online_players"] = int(data.get("online_players", sel.get("online_players", 0)))
	realm_selected.emit(sel)
	var gw := get_node_or_null("/root/AuthGateway")
	if gw != null:
		gw.set("selected_region", sel)
		gw.set("selected_server", sel)
	_transition_to(CHARACTER_SELECT_SCENE_PATH)


func _on_back_pressed() -> void:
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
		var side_pad := int(clampf(vp_size.x * 0.024, 16.0, 44.0))
		var vert_pad := int(clampf(vp_size.y * 0.020, 12.0, 28.0))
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
