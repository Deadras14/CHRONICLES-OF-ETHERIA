extends CanvasLayer

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")
const AuthWorldBackdrop := preload("res://scripts/ui/login/auth_world_backdrop.gd")

signal logged_in(account_id: int, username: String, token: String)

const REGISTER_SCENE_PATH := "res://scenes/ui/login/register_screen.tscn"
const SERVER_SELECT_SCENE_PATH := "res://scenes/ui/login/server_selection_screen.tscn"
const MAIN_SCENE_PATH := "res://scenes/main/main.tscn"
const PREFS_PATH := "user://auth_prefs.cfg"
const GAME_VERSION := "v0.1.0-alpha"

# Exposed UI references (preserved for compatibility & tests)
var login_username_field: LineEdit
var login_password_field: LineEdit
var login_button: Button
var register_button: Button
var status_label: Label
var remember_check: CheckBox
var show_password_button: Button
var forgot_button: Button

var _root: Control
var _brand: Dictionary = {}
var _status_banner: Dictionary = {}
var _footer: Dictionary = {}
var _forgot_overlay: Control
var _credits_modal: EtheriaCreditsModal
var _right_margin: MarginContainer
var _card_panel: PanelContainer
var _busy: bool = false
var _auth_gateway: Variant
var _pending_user: String = ""


func _ready() -> void:
	_build_ui()
	_load_remembered_account()
	_setup_auth_gateway()
	_update_responsive_layout()
	get_viewport().size_changed.connect(_update_responsive_layout)
	_fade_in()
	_ping_server()
	_build_audio_controls()
	var am := get_node_or_null("/root/AudioManager")
	if am != null and am.has_method("play_login_music"):
		am.play_login_music(1.4)
	if login_username_field != null and login_username_field.text.is_empty():
		login_username_field.grab_focus()
	elif login_password_field != null:
		login_password_field.grab_focus()


func _build_ui() -> void:
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	# Fullscreen dark base so resize edges never flash gray
	var base_bg := ColorRect.new()
	base_bg.color = EtheriaAuthTheme.COL_BG_DEEP
	base_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(base_bg)

	# Main 60 / 40 split layout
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

	# Refined vertical antique-gold divider seam between 3D world and form panel
	var seam := ColorRect.new()
	seam.color = Color(0.86, 0.71, 0.43, 0.48)
	seam.custom_minimum_size = Vector2(2, 0)
	seam.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_child(seam)

	# --- RIGHT 40%: Modern Dark-Fantasy Login Panel ---
	var right_pane := Control.new()
	right_pane.name = "LoginPane"
	right_pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_pane.size_flags_stretch_ratio = 1.0
	split.add_child(right_pane)

	# Rich midnight-navy vertical gradient background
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

	# Subtle violet-sapphire ambient glow behind the form card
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
	_right_margin.add_theme_constant_override("margin_top", 28)
	_right_margin.add_theme_constant_override("margin_bottom", 24)
	right_pane.add_child(_right_margin)

	var outer_vbox := VBoxContainer.new()
	outer_vbox.add_theme_constant_override("separation", 14)
	outer_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right_margin.add_child(outer_vbox)

	# Scroll safety wrapper for compact displays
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

	# Ornate translucent login card with FIELDWARD gold frame accent
	_card_panel = PanelContainer.new()
	_card_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card_panel.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center_col.add_child(_card_panel)

	var form_vbox := VBoxContainer.new()
	form_vbox.add_theme_constant_override("separation", 14)
	form_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card_panel.add_child(form_vbox)

	# Header block
	var header_box := VBoxContainer.new()
	header_box.add_theme_constant_override("separation", 5)
	form_vbox.add_child(header_box)

	var welcome_lbl := Label.new()
	welcome_lbl.text = "WELCOME BACK, ADVENTURER"
	welcome_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	welcome_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var f_title := EtheriaAuthTheme.font_title()
	if f_title != null:
		welcome_lbl.add_theme_font_override("font", f_title)
	welcome_lbl.add_theme_font_size_override("font_size", 21)
	welcome_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	welcome_lbl.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.7))
	welcome_lbl.add_theme_constant_override("shadow_offset_y", 2)
	header_box.add_child(welcome_lbl)

	var sub_lbl := Label.new()
	sub_lbl.text = "Enter your credentials to cross the Veil"
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var f_body := EtheriaAuthTheme.font_body()
	if f_body != null:
		sub_lbl.add_theme_font_override("font", f_body)
	sub_lbl.add_theme_font_size_override("font_size", 15)
	sub_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
	header_box.add_child(sub_lbl)

	form_vbox.add_child(EtheriaAuthTheme.make_gold_divider())

	# Username / Email group
	var user_group := VBoxContainer.new()
	user_group.add_theme_constant_override("separation", 5)
	form_vbox.add_child(user_group)
	user_group.add_child(EtheriaAuthTheme.make_field_label("USERNAME OR EMAIL"))

	login_username_field = LineEdit.new()
	login_username_field.name = "UsernameField"
	EtheriaAuthTheme.style_line_edit(login_username_field, "Enter your username or email", false)
	login_username_field.text_submitted.connect(func(_t: String) -> void:
		if login_password_field != null:
			login_password_field.grab_focus()
	)
	user_group.add_child(login_username_field)

	# Password group with inline visibility toggle
	var pass_group := VBoxContainer.new()
	pass_group.add_theme_constant_override("separation", 5)
	form_vbox.add_child(pass_group)
	pass_group.add_child(EtheriaAuthTheme.make_field_label("PASSWORD"))

	var pass_row := HBoxContainer.new()
	pass_row.add_theme_constant_override("separation", 8)
	pass_group.add_child(pass_row)

	login_password_field = LineEdit.new()
	login_password_field.name = "PasswordField"
	EtheriaAuthTheme.style_line_edit(login_password_field, "Enter your password", true)
	login_password_field.text_submitted.connect(func(_t: String) -> void: _on_login_pressed())
	pass_row.add_child(login_password_field)

	show_password_button = Button.new()
	show_password_button.name = "TogglePasswordButton"
	show_password_button.text = "SHOW"
	show_password_button.toggle_mode = true
	show_password_button.custom_minimum_size = Vector2(68, 46)
	show_password_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if f_title != null:
		show_password_button.add_theme_font_override("font", f_title)
	show_password_button.add_theme_font_size_override("font_size", 10)
	show_password_button.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	show_password_button.add_theme_color_override("font_hover_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	show_password_button.add_theme_color_override("font_pressed_color", EtheriaAuthTheme.COL_SAPPHIRE)
	show_password_button.add_theme_stylebox_override("normal", EtheriaAuthTheme.make_input_style(false))
	show_password_button.add_theme_stylebox_override("hover", EtheriaAuthTheme.make_input_style(true))
	show_password_button.add_theme_stylebox_override("pressed", EtheriaAuthTheme.make_input_style(true))
	show_password_button.add_theme_stylebox_override("focus", EtheriaAuthTheme.make_input_style(true))
	show_password_button.toggled.connect(_on_show_password_toggled)
	pass_row.add_child(show_password_button)

	# Options row: Remember Account + Forgot Password
	var options_row := HBoxContainer.new()
	options_row.add_theme_constant_override("separation", 8)
	form_vbox.add_child(options_row)

	remember_check = CheckBox.new()
	remember_check.text = "Remember Account"
	EtheriaAuthTheme.style_checkbox(remember_check)
	options_row.add_child(remember_check)

	var opt_spacer := Control.new()
	opt_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	options_row.add_child(opt_spacer)

	forgot_button = Button.new()
	forgot_button.text = "Forgot Password?"
	EtheriaAuthTheme.style_link_button(forgot_button)
	forgot_button.pressed.connect(_on_forgot_pressed)
	options_row.add_child(forgot_button)

	# Status banner (hidden until active)
	_status_banner = EtheriaAuthTheme.make_status_banner()
	status_label = _status_banner["label"] as Label
	form_vbox.add_child(_status_banner["panel"] as PanelContainer)

	# Primary LOGIN button (FIELDWARD ornate texture)
	login_button = Button.new()
	login_button.name = "LoginButton"
	login_button.text = "LOGIN"
	EtheriaAuthTheme.style_primary_button(login_button)
	login_button.pressed.connect(_on_login_pressed)
	form_vbox.add_child(login_button)

	form_vbox.add_child(EtheriaAuthTheme.make_gold_divider("NEW TO ETHERIA"))

	# Secondary CREATE ACCOUNT button (FIELDWARD dark ornate texture)
	register_button = Button.new()
	register_button.name = "RegisterButton"
	register_button.text = "CREATE ACCOUNT"
	EtheriaAuthTheme.style_secondary_button(register_button)
	register_button.pressed.connect(_on_register_pressed)
	form_vbox.add_child(register_button)

	# Footer pinned at bottom of right pane
	var footer_sep := ColorRect.new()
	footer_sep.color = Color(0.84, 0.70, 0.42, 0.22)
	footer_sep.custom_minimum_size = Vector2(0, 1)
	outer_vbox.add_child(footer_sep)

	_footer = EtheriaAuthTheme.make_footer(GAME_VERSION)
	outer_vbox.add_child(_footer["row"] as HBoxContainer)

	var attr_row := HBoxContainer.new()
	attr_row.add_theme_constant_override("separation", 10)
	outer_vbox.add_child(attr_row)

	var dev_lbl := Label.new()
	dev_lbl.text = "Developed by Ralph Emerson Almarez"
	dev_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var f_attr := EtheriaAuthTheme.font_body()
	if f_attr != null:
		dev_lbl.add_theme_font_override("font", f_attr)
	dev_lbl.add_theme_font_size_override("font_size", 12)
	dev_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
	attr_row.add_child(dev_lbl)

	var credits_btn := Button.new()
	credits_btn.text = "Credits & About"
	EtheriaAuthTheme.style_link_button(credits_btn)
	credits_btn.pressed.connect(func() -> void:
		if _credits_modal != null:
			_credits_modal.visible = true
	)
	attr_row.add_child(credits_btn)

	_build_forgot_overlay(right_pane)
	_credits_modal = EtheriaCreditsModal.create_modal(_root)


func _build_forgot_overlay(parent: Control) -> void:
	_forgot_overlay = Control.new()
	_forgot_overlay.visible = false
	_forgot_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(_forgot_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_forgot_overlay.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_forgot_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(320, 0)
	card.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center.add_child(card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	card.add_child(box)

	var title := Label.new()
	title.text = "ACCOUNT RECOVERY"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var f_title := EtheriaAuthTheme.font_title()
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	box.add_child(title)

	box.add_child(EtheriaAuthTheme.make_gold_divider())

	# Forgot Password modal (clearly marked Pending Backend Integration)
	var desc := Label.new()
	desc.text = "Enter your account email to request a password reset link."
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var f_body := EtheriaAuthTheme.font_body()
	if f_body != null:
		desc.add_theme_font_override("font", f_body)
	desc.add_theme_font_size_override("font_size", 15)
	desc.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	box.add_child(desc)

	var email_edit := LineEdit.new()
	email_edit.name = "RecoveryEmailField"
	EtheriaAuthTheme.style_line_edit(email_edit, "you@realm.com", false)
	box.add_child(email_edit)

	var pending_badge := Label.new()
	pending_badge.text = "PENDING BACKEND INTEGRATION — /api/auth/forgot-password is not yet implemented in Phase 3."
	pending_badge.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pending_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		pending_badge.add_theme_font_override("font", f_body)
	pending_badge.add_theme_font_size_override("font_size", 13)
	pending_badge.add_theme_color_override("font_color", EtheriaAuthTheme.COL_STATUS_WARN)
	box.add_child(pending_badge)

	var rec_status := EtheriaAuthTheme.make_status_banner()
	box.add_child(rec_status["panel"] as PanelContainer)

	var rec_btn := Button.new()
	rec_btn.text = "REQUEST RECOVERY"
	EtheriaAuthTheme.style_primary_button(rec_btn)
	rec_btn.custom_minimum_size = Vector2(0, 44)
	rec_btn.pressed.connect(func() -> void:
		var mail := email_edit.text.strip_edges()
		if mail.is_empty() or not mail.contains("@") or not mail.contains("."):
			EtheriaAuthTheme.set_status_banner(rec_status, "Please enter a valid email address.", "error")
			return
		EtheriaAuthTheme.set_status_banner(rec_status, "Recovery endpoint not yet available on server. Contact your Realm administrator.", "warn")
	)
	box.add_child(rec_btn)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.custom_minimum_size = Vector2(0, 42)
	close_btn.pressed.connect(func() -> void: _forgot_overlay.visible = false)
	box.add_child(close_btn)


func _update_responsive_layout() -> void:
	var vp_size := get_viewport().get_visible_rect().size
	EtheriaAuthTheme.update_brand_scale(_brand, vp_size.x)
	if _right_margin != null:
		var side_pad := int(clampf(vp_size.x * 0.032, 20.0, 62.0))
		var vert_pad := int(clampf(vp_size.y * 0.032, 16.0, 42.0))
		_right_margin.add_theme_constant_override("margin_left", side_pad)
		_right_margin.add_theme_constant_override("margin_right", side_pad)
		_right_margin.add_theme_constant_override("margin_top", vert_pad)
		_right_margin.add_theme_constant_override("margin_bottom", int(maxf(14.0, vert_pad * 0.72)))


func _build_audio_controls() -> void:
	if _root == null:
		return
	var am := get_node_or_null("/root/AudioManager")
	if am == null:
		return
	var holder := VBoxContainer.new()
	holder.name = "LoginAudioControls"
	holder.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	holder.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	holder.offset_right = -18
	holder.offset_top = 14
	holder.offset_left = -250
	holder.add_theme_constant_override("separation", 6)
	_root.add_child(holder)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_END
	holder.add_child(btn_row)

	var toggle_btn := Button.new()
	toggle_btn.text = "AUDIO SETTINGS"
	toggle_btn.custom_minimum_size = Vector2(138, 30)
	EtheriaAuthTheme.style_secondary_button(toggle_btn)
	btn_row.add_child(toggle_btn)

	var panel := PanelContainer.new()
	panel.visible = false
	panel.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	holder.add_child(panel)
	toggle_btn.pressed.connect(func() -> void: panel.visible = not panel.visible)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 6)
	panel.add_child(pv)

	for sdef in [
		{"lbl": "Master Volume", "val": float(am.get("master_volume")), "fn": func(v: float) -> void: am.set_master_volume(v)},
		{"lbl": "Music Volume", "val": float(am.get("music_volume")), "fn": func(v: float) -> void: am.set_music_volume(v)},
		{"lbl": "SFX Volume", "val": float(am.get("sfx_volume")), "fn": func(v: float) -> void: am.set_sfx_volume(v)},
		{"lbl": "Ambient Volume", "val": float(am.get("ambient_volume")), "fn": func(v: float) -> void: am.set_ambient_volume(v)},
	]:
		var l := Label.new()
		l.text = str(sdef["lbl"])
		l.add_theme_font_size_override("font_size", 11)
		l.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
		pv.add_child(l)
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = float(sdef["val"])
		var fn: Callable = sdef["fn"]
		sl.value_changed.connect(fn)
		pv.add_child(sl)

	var mute_music_chk := CheckBox.new()
	mute_music_chk.text = "Mute Music"
	mute_music_chk.button_pressed = bool(am.get("music_muted"))
	mute_music_chk.toggled.connect(func(on: bool) -> void: am.set_music_muted(on))
	pv.add_child(mute_music_chk)

	var mute_all_chk := CheckBox.new()
	mute_all_chk.text = "Mute All Audio"
	mute_all_chk.button_pressed = bool(am.get("muted"))
	mute_all_chk.toggled.connect(func(on: bool) -> void: am.set_muted(on))
	pv.add_child(mute_all_chk)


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


func _load_remembered_account() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PREFS_PATH) == OK:
		var remember := bool(cfg.get_value("auth", "remember", false))
		var saved_user := str(cfg.get_value("auth", "username", ""))
		if remember_check != null:
			remember_check.button_pressed = remember
		if remember and login_username_field != null:
			login_username_field.text = saved_user


func _save_remembered_account(username: String) -> void:
	var cfg := ConfigFile.new()
	var remember := remember_check != null and remember_check.button_pressed
	cfg.set_value("auth", "remember", remember)
	cfg.set_value("auth", "username", username if remember else "")
	cfg.save(PREFS_PATH)


func _setup_auth_gateway() -> void:
	_auth_gateway = get_node_or_null("/root/AuthGateway")
	if _auth_gateway == null:
		var gw_script := load("res://scripts/authentication/auth_gateway.gd") as GDScript
		_auth_gateway = gw_script.new()
		_auth_gateway.name = "LocalAuthGateway"
		add_child(_auth_gateway)
	if not _auth_gateway.health_checked.is_connected(_on_gateway_health):
		_auth_gateway.health_checked.connect(_on_gateway_health)
	if not _auth_gateway.login_completed.is_connected(_on_gateway_login):
		_auth_gateway.login_completed.connect(_on_gateway_login)


func _ping_server() -> void:
	if _auth_gateway != null:
		_auth_gateway.check_health()


func _on_gateway_health(online: bool, detail: String) -> void:
	EtheriaAuthTheme.set_server_status(_footer, online, detail if online else "")


func _on_show_password_toggled(toggled: bool) -> void:
	if login_password_field != null:
		login_password_field.secret = not toggled
	if show_password_button != null:
		show_password_button.text = "HIDE" if toggled else "SHOW"


func _on_forgot_pressed() -> void:
	if _forgot_overlay != null:
		_forgot_overlay.visible = true


func _on_login_pressed() -> void:
	if _busy:
		return
	var user := login_username_field.text.strip_edges()
	var passw := login_password_field.text

	if user.is_empty():
		_show_error("Please enter your username or email.")
		login_username_field.grab_focus()
		return
	if passw.is_empty():
		_show_error("Please enter your password.")
		login_password_field.grab_focus()
		return

	_pending_user = user
	_set_busy(true)
	EtheriaAuthTheme.set_status_banner(_status_banner, "Connecting to Etheria authentication server...", "info")
	if _auth_gateway == null:
		_setup_auth_gateway()
	_auth_gateway.login(user, passw)


func _on_gateway_login(success: bool, data: Dictionary, error_message: String) -> void:
	if success:
		_save_remembered_account(_pending_user if not _pending_user.is_empty() else login_username_field.text.strip_edges())
		EtheriaAuthTheme.set_server_status(_footer, true, "HTTPS" if _auth_gateway.get_base_url().begins_with("https://") else "Local")
		EtheriaAuthTheme.set_status_banner(_status_banner, "Login successful! Selecting realm...", "success")
		logged_in.emit(int(data.get("account_id", 0)), str(data.get("username", "")), str(data.get("token", "")))
		await get_tree().create_timer(0.65).timeout
		if not is_inside_tree():
			return
		_busy = false
		_transition_to(SERVER_SELECT_SCENE_PATH)
		return
	_set_busy(false)
	if error_message.contains("Could not reach"):
		EtheriaAuthTheme.set_server_status(_footer, false)
	_show_error(error_message)


func _on_register_pressed() -> void:
	_transition_to(REGISTER_SCENE_PATH)


func _set_busy(busy: bool) -> void:
	_busy = busy
	if login_button != null:
		login_button.disabled = busy
		login_button.text = "SIGNING IN..." if busy else "LOGIN"
	if register_button != null:
		register_button.disabled = busy


func _show_error(msg: String) -> void:
	EtheriaAuthTheme.set_status_banner(_status_banner, msg, "error")
