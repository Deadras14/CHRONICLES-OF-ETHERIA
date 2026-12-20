extends CanvasLayer

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")
const AuthWorldBackdrop := preload("res://scripts/ui/login/auth_world_backdrop.gd")

signal registration_success(account_id: int, username: String, token: String)

const API_BASE_URL := "http://localhost:8080"
const LOGIN_SCENE_PATH := "res://scenes/ui/login/login_screen.tscn"
const GAME_VERSION := "v0.1.0-alpha"

var username_input: LineEdit
var email_input: LineEdit
var password_input: LineEdit
var confirm_input: LineEdit
var show_password_check: CheckBox
var terms_check: CheckBox
var register_button: Button
var back_button: Button
var status_label: Label

var _root: Control
var _brand: Dictionary = {}
var _status_banner: Dictionary = {}
var _footer: Dictionary = {}
var _right_margin: MarginContainer
var _req_len_label: Label
var _req_match_label: Label
var _req_email_label: Label
var _busy: bool = false


func _ready() -> void:
	_build_ui()
	_update_requirements()
	_update_responsive_layout()
	get_viewport().size_changed.connect(_update_responsive_layout)
	_fade_in()
	_ping_server()
	if username_input != null:
		username_input.grab_focus()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	var base_bg := ColorRect.new()
	base_bg.color = EtheriaAuthTheme.COL_BG_DEEP
	base_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(base_bg)

	# Same seamless 60 / 40 split layout as Login Screen
	var split := HBoxContainer.new()
	split.set_anchors_preset(Control.PRESET_FULL_RECT)
	split.add_theme_constant_override("separation", 0)
	_root.add_child(split)

	# --- LEFT 60%: Cinematic 3D Fantasy World ---
	var left_pane := Control.new()
	left_pane.name = "WorldPane"
	left_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_pane.size_flags_stretch_ratio = 1.5
	left_pane.clip_contents = true
	split.add_child(left_pane)

	var backdrop := AuthWorldBackdrop.new()
	left_pane.add_child(backdrop)

	_brand = EtheriaAuthTheme.make_brand_overlay(left_pane)

	# Gold divider seam
	var seam := ColorRect.new()
	seam.color = Color(0.86, 0.71, 0.43, 0.48)
	seam.custom_minimum_size = Vector2(2, 0)
	seam.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(seam)

	# --- RIGHT 40%: Matching Registration Form Panel ---
	var right_pane := Control.new()
	right_pane.name = "RegisterPane"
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

	var glow_grad := Gradient.new()
	glow_grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	glow_grad.colors = PackedColorArray([
		Color(0.32, 0.36, 0.78, 0.22),
		Color(0.20, 0.28, 0.60, 0.08),
		Color(0.0, 0.0, 0.0, 0.0),
	])
	var glow_tex := GradientTexture2D.new()
	glow_tex.gradient = glow_grad
	glow_tex.fill = GradientTexture2D.FILL_RADIAL
	glow_tex.fill_from = Vector2(0.5, 0.45)
	glow_tex.fill_to = Vector2(1.0, 0.45)

	var ambient_glow := TextureRect.new()
	ambient_glow.texture = glow_tex
	ambient_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ambient_glow.stretch_mode = TextureRect.STRETCH_SCALE
	ambient_glow.set_anchors_preset(Control.PRESET_FULL_RECT)
	ambient_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_pane.add_child(ambient_glow)

	_right_margin = MarginContainer.new()
	_right_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	_right_margin.add_theme_constant_override("margin_left", 40)
	_right_margin.add_theme_constant_override("margin_right", 40)
	_right_margin.add_theme_constant_override("margin_top", 22)
	_right_margin.add_theme_constant_override("margin_bottom", 20)
	right_pane.add_child(_right_margin)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 10)
	outer_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_margin.add_child(outer_vbox)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer_vbox.add_child(scroll)

	var center_col := VBoxContainer.new()
	center_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_col.alignment = BoxContainer.ALIGNMENT_CENTER
	scroll.add_child(center_col)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var card_sb := EtheriaAuthTheme.make_glass_panel_style()
	card_sb.content_margin_top = 18
	card_sb.content_margin_bottom = 16
	card_sb.content_margin_left = 26
	card_sb.content_margin_right = 26
	card.add_theme_stylebox_override("panel", card_sb)
	center_col.add_child(card)

	var form_vbox := VBoxContainer.new()
	form_vbox.add_theme_constant_override("separation", 8)
	form_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_child(form_vbox)

	# Header
	var header_box := VBoxContainer.new()
	header_box.add_theme_constant_override("separation", 2)
	form_vbox.add_child(header_box)

	var title := Label.new()
	title.text = "BEGIN YOUR LEGEND"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var f_title := EtheriaAuthTheme.font_title()
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.7))
	title.add_theme_constant_override("shadow_offset_y", 2)
	header_box.add_child(title)

	var sub := Label.new()
	sub.text = "Forge your account and step into Etheria"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var f_body := EtheriaAuthTheme.font_body()
	if f_body != null:
		sub.add_theme_font_override("font", f_body)
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
	header_box.add_child(sub)

	form_vbox.add_child(EtheriaAuthTheme.make_gold_divider())

	# Username
	var user_group := VBoxContainer.new()
	user_group.add_theme_constant_override("separation", 3)
	form_vbox.add_child(user_group)
	user_group.add_child(EtheriaAuthTheme.make_field_label("USERNAME"))
	username_input = LineEdit.new()
	EtheriaAuthTheme.style_line_edit(username_input, "Choose a hero name", false)
	username_input.custom_minimum_size = Vector2(0, 38)
	username_input.text_submitted.connect(func(_t: String) -> void: email_input.grab_focus())
	user_group.add_child(username_input)

	# Email
	var email_group := VBoxContainer.new()
	email_group.add_theme_constant_override("separation", 3)
	form_vbox.add_child(email_group)
	email_group.add_child(EtheriaAuthTheme.make_field_label("EMAIL ADDRESS"))
	email_input = LineEdit.new()
	EtheriaAuthTheme.style_line_edit(email_input, "you@realm.com", false)
	email_input.custom_minimum_size = Vector2(0, 38)
	email_input.text_changed.connect(func(_t: String) -> void: _update_requirements())
	email_input.text_submitted.connect(func(_t: String) -> void: password_input.grab_focus())
	email_group.add_child(email_input)

	# Password + compact Show Passwords toggle on the label row
	var pass_group := VBoxContainer.new()
	pass_group.add_theme_constant_override("separation", 3)
	form_vbox.add_child(pass_group)
	var pass_hdr := HBoxContainer.new()
	pass_group.add_child(pass_hdr)
	pass_hdr.add_child(EtheriaAuthTheme.make_field_label("PASSWORD"))
	var pass_spacer := Control.new()
	pass_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pass_hdr.add_child(pass_spacer)
	show_password_check = CheckBox.new()
	show_password_check.text = "Show"
	EtheriaAuthTheme.style_checkbox(show_password_check)
	show_password_check.add_theme_font_size_override("font_size", 13)
	show_password_check.toggled.connect(_on_show_password_toggled)
	pass_hdr.add_child(show_password_check)
	password_input = LineEdit.new()
	EtheriaAuthTheme.style_line_edit(password_input, "Create a password (min 6 characters)", true)
	password_input.custom_minimum_size = Vector2(0, 38)
	password_input.text_changed.connect(func(_t: String) -> void: _update_requirements())
	password_input.text_submitted.connect(func(_t: String) -> void: confirm_input.grab_focus())
	pass_group.add_child(password_input)

	# Confirm Password
	var conf_group := VBoxContainer.new()
	conf_group.add_theme_constant_override("separation", 3)
	form_vbox.add_child(conf_group)
	conf_group.add_child(EtheriaAuthTheme.make_field_label("CONFIRM PASSWORD"))
	confirm_input = LineEdit.new()
	EtheriaAuthTheme.style_line_edit(confirm_input, "Re-enter your password", true)
	confirm_input.custom_minimum_size = Vector2(0, 38)
	confirm_input.text_changed.connect(func(_t: String) -> void: _update_requirements())
	confirm_input.text_submitted.connect(func(_t: String) -> void: _on_register_pressed())
	conf_group.add_child(confirm_input)

	# Live Password Requirements compact strip
	var req_panel := PanelContainer.new()
	var req_sb := StyleBoxFlat.new()
	req_sb.bg_color = Color(0.03, 0.042, 0.088, 0.78)
	req_sb.border_width_left = 1
	req_sb.border_width_top = 1
	req_sb.border_width_right = 1
	req_sb.border_width_bottom = 1
	req_sb.border_color = Color(0.42, 0.50, 0.72, 0.30)
	req_sb.corner_radius_top_left = 6
	req_sb.corner_radius_top_right = 6
	req_sb.corner_radius_bottom_right = 6
	req_sb.corner_radius_bottom_left = 6
	req_sb.content_margin_left = 10
	req_sb.content_margin_right = 10
	req_sb.content_margin_top = 5
	req_sb.content_margin_bottom = 5
	req_panel.add_theme_stylebox_override("panel", req_sb)
	form_vbox.add_child(req_panel)

	var req_grid := GridContainer.new()
	req_grid.columns = 2
	req_grid.add_theme_constant_override("h_separation", 12)
	req_grid.add_theme_constant_override("v_separation", 2)
	req_panel.add_child(req_grid)

	_req_len_label = _make_req_label(f_body)
	_req_match_label = _make_req_label(f_body)
	_req_email_label = _make_req_label(f_body)
	req_grid.add_child(_req_email_label)
	req_grid.add_child(_req_match_label)
	req_grid.add_child(_req_len_label)

	# Terms acceptance
	terms_check = CheckBox.new()
	terms_check.text = "I accept the Terms of Service & Privacy Policy"
	EtheriaAuthTheme.style_checkbox(terms_check)
	terms_check.add_theme_font_size_override("font_size", 14)
	form_vbox.add_child(terms_check)

	# Status banner
	_status_banner = EtheriaAuthTheme.make_status_banner()
	status_label = _status_banner["label"] as Label
	form_vbox.add_child(_status_banner["panel"] as PanelContainer)

	# Buttons
	register_button = Button.new()
	register_button.text = "CREATE ACCOUNT"
	EtheriaAuthTheme.style_primary_button(register_button)
	register_button.custom_minimum_size = Vector2(0, 44)
	register_button.pressed.connect(_on_register_pressed)
	form_vbox.add_child(register_button)

	back_button = Button.new()
	back_button.text = "BACK TO LOGIN"
	EtheriaAuthTheme.style_secondary_button(back_button)
	back_button.custom_minimum_size = Vector2(0, 40)
	back_button.pressed.connect(_on_back_pressed)
	form_vbox.add_child(back_button)

	# Footer
	var footer_sep := ColorRect.new()
	footer_sep.color = Color(0.84, 0.70, 0.42, 0.22)
	footer_sep.custom_minimum_size = Vector2(0, 1)
	outer_vbox.add_child(footer_sep)

	_footer = EtheriaAuthTheme.make_footer(GAME_VERSION)
	outer_vbox.add_child(_footer["row"] as HBoxContainer)


func _make_req_label(font: Font) -> Label:
	var lbl := Label.new()
	if font != null:
		lbl.add_theme_font_override("font", font)
	lbl.add_theme_font_size_override("font_size", 13)
	return lbl


func _update_requirements() -> void:
	if email_input == null or password_input == null or confirm_input == null:
		return
	var email := email_input.text.strip_edges()
	var email_ok := email.contains("@") and email.contains(".") and email.length() >= 5
	var len_ok := password_input.text.length() >= 6
	var match_ok := not password_input.text.is_empty() and password_input.text == confirm_input.text

	_set_req(_req_email_label, email_ok, "Valid email address")
	_set_req(_req_len_label, len_ok, "Password at least 6 characters")
	_set_req(_req_match_label, match_ok, "Passwords match")


func _set_req(lbl: Label, ok: bool, text: String) -> void:
	if lbl == null:
		return
	lbl.text = ("✓  " if ok else "○  ") + text
	lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_STATUS_OK if ok else EtheriaAuthTheme.COL_TEXT_MUTED)


func _update_responsive_layout() -> void:
	var vp_size := get_viewport().get_visible_rect().size
	EtheriaAuthTheme.update_brand_scale(_brand, vp_size.x)
	if _right_margin != null:
		var side_pad := int(clampf(vp_size.x * 0.032, 20.0, 62.0))
		var vert_pad := int(clampf(vp_size.y * 0.022, 12.0, 34.0))
		_right_margin.add_theme_constant_override("margin_left", side_pad)
		_right_margin.add_theme_constant_override("margin_right", side_pad)
		_right_margin.add_theme_constant_override("margin_top", vert_pad)
		_right_margin.add_theme_constant_override("margin_bottom", int(maxf(12.0, vert_pad * 0.72)))


func _fade_in() -> void:
	if _root == null:
		return
	_root.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _transition_to(scene_path: String) -> void:
	if _busy:
		return
	_busy = true
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	if is_inside_tree():
		get_tree().change_scene_to_file(scene_path)


func _ping_server() -> void:
	var http := HTTPRequest.new()
	http.timeout = 2.0
	add_child(http)
	http.request_completed.connect(_on_ping_response.bind(http))
	var err := http.request(API_BASE_URL + "/")
	if err != OK:
		EtheriaAuthTheme.set_server_status(_footer, false)
		http.queue_free()


func _on_ping_response(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	if result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 500:
		EtheriaAuthTheme.set_server_status(_footer, true, "Local")
	else:
		EtheriaAuthTheme.set_server_status(_footer, false)


func _on_show_password_toggled(toggled: bool) -> void:
	if password_input != null:
		password_input.secret = not toggled
	if confirm_input != null:
		confirm_input.secret = not toggled


func _on_register_pressed() -> void:
	if _busy:
		return
	var user := username_input.text.strip_edges()
	var email := email_input.text.strip_edges()
	var passw := password_input.text
	var conf := confirm_input.text

	if user.is_empty() or email.is_empty() or passw.is_empty() or conf.is_empty():
		_show_error("All fields are required.")
		return
	if not email.contains("@") or not email.contains("."):
		_show_error("Please enter a valid email address.")
		email_input.grab_focus()
		return
	if passw.length() < 6:
		_show_error("Password must be at least 6 characters.")
		password_input.grab_focus()
		return
	if passw != conf:
		_show_error("Passwords do not match.")
		confirm_input.grab_focus()
		return
	if not terms_check.button_pressed:
		_show_error("You must accept the Terms of Service and Privacy Policy.")
		return

	_set_busy(true)
	EtheriaAuthTheme.set_status_banner(_status_banner, "Creating your adventurer account...", "info")

	var http := HTTPRequest.new()
	http.timeout = 8.0
	add_child(http)
	http.request_completed.connect(_on_register_response.bind(http))

	var payload := JSON.stringify({"username": user, "email": email, "password": passw})
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := http.request(API_BASE_URL + "/api/auth/register", headers, HTTPClient.METHOD_POST, payload)
	if err != OK:
		_set_busy(false)
		_show_error("Could not start registration request.")
		http.queue_free()


func _on_register_response(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS:
		_set_busy(false)
		_show_error("Could not reach the authentication server. Please ensure the server is running.")
		EtheriaAuthTheme.set_server_status(_footer, false)
		return
	var resp_text := body.get_string_from_utf8()
	var json := JSON.new()
	if json.parse(resp_text) == OK:
		var data: Variant = json.get_data()
		if data is Dictionary and data.has("account_id"):
			EtheriaAuthTheme.set_server_status(_footer, true, "Local")
			EtheriaAuthTheme.set_status_banner(_status_banner, "Account created! Returning to login...", "success")
			registration_success.emit(int(data.get("account_id", 0)), str(data.get("username", "")), str(data.get("token", "")))
			await get_tree().create_timer(0.85).timeout
			if not is_inside_tree():
				return
			_busy = false
			_transition_to(LOGIN_SCENE_PATH)
			return
		elif data is Dictionary and data.has("error"):
			_set_busy(false)
			_show_error(str(data.error))
			return
	_set_busy(false)
	_show_error("Registration failed (Code: %d)" % response_code)


func _on_back_pressed() -> void:
	_transition_to(LOGIN_SCENE_PATH)


func _set_busy(busy: bool) -> void:
	_busy = busy
	if register_button != null:
		register_button.disabled = busy
		register_button.text = "CREATING..." if busy else "CREATE ACCOUNT"
	if back_button != null:
		back_button.disabled = busy


func _show_error(msg: String) -> void:
	EtheriaAuthTheme.set_status_banner(_status_banner, msg, "error")
