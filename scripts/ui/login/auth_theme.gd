class_name EtheriaAuthTheme
extends RefCounted

## Shared modern dark-fantasy visual design system for Login & Registration screens.
## Uses FIELDWARD Fantasy RPG UI textures & fonts as the asset foundation.

const FONT_TITLE_PATH := "res://fieldward/fieldward/fonts/Cinzel-Bold.ttf"
const FONT_BODY_PATH := "res://fieldward/fieldward/fonts/EBGaramond-Medium.ttf"
const FONT_BODY_BOLD_PATH := "res://fieldward/fieldward/fonts/EBGaramond-Bold.ttf"

const TEX_PANEL_FRAME := "res://fieldward/fieldward/ui/camp_panel_green_normal.png"
const TEX_CARD_FRAME := "res://fieldward/fieldward/ui/camp_card_normal.png"
const TEX_BTN_DARK_NORMAL := "res://fieldward/fieldward/ui/camp_button_dark_normal.png"
const TEX_BTN_DARK_HOVER := "res://fieldward/fieldward/ui/camp_button_dark_hover.png"
const TEX_BTN_DARK_PRESSED := "res://fieldward/fieldward/ui/camp_button_dark_pressed.png"
const TEX_BTN_DARK_DISABLED := "res://fieldward/fieldward/ui/camp_button_dark_disabled.png"
const TEX_BTN_GREEN_NORMAL := "res://fieldward/fieldward/ui/camp_button_green_normal.png"
const TEX_BTN_GREEN_HOVER := "res://fieldward/fieldward/ui/camp_button_green_hover.png"
const TEX_BTN_GREEN_PRESSED := "res://fieldward/fieldward/ui/camp_button_green_pressed.png"
const TEX_BTN_GREEN_DISABLED := "res://fieldward/fieldward/ui/camp_button_green_disabled.png"
const TEX_CHECK_ON := "res://fieldward/fieldward/ui/camp_check_on_normal.png"
const TEX_CHECK_OFF := "res://fieldward/fieldward/ui/camp_check_off_normal.png"

# Modern dark-fantasy palette: midnight navy, charcoal, antique gold, sapphire, violet
const COL_BG_DEEP := Color(0.035, 0.047, 0.094, 1.0)
const COL_PANEL_BG := Color(0.055, 0.075, 0.145, 0.94)
const COL_CARD_BG := Color(0.042, 0.058, 0.115, 0.90)
const COL_GOLD := Color(0.922, 0.769, 0.486, 1.0)
const COL_GOLD_BRIGHT := Color(0.985, 0.875, 0.625, 1.0)
const COL_GOLD_DIM := Color(0.62, 0.50, 0.30, 0.65)
const COL_SAPPHIRE := Color(0.42, 0.65, 1.0, 1.0)
const COL_SAPPHIRE_SOFT := Color(0.68, 0.78, 0.92, 1.0)
const COL_VIOLET := Color(0.58, 0.46, 0.92, 1.0)
const COL_TEXT_PRIMARY := Color(0.955, 0.925, 0.845, 1.0)
const COL_TEXT_MUTED := Color(0.62, 0.67, 0.78, 1.0)
const COL_STATUS_OK := Color(0.34, 0.82, 0.55, 1.0)
const COL_STATUS_WARN := Color(0.95, 0.75, 0.36, 1.0)
const COL_STATUS_ERR := Color(0.96, 0.38, 0.38, 1.0)


static func font_title() -> Font:
	return load(FONT_TITLE_PATH) as Font


static func font_body() -> Font:
	return load(FONT_BODY_PATH) as Font


static func font_body_bold() -> Font:
	return load(FONT_BODY_BOLD_PATH) as Font


static func make_glass_panel_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_PANEL_BG
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.85, 0.70, 0.42, 0.42)
	sb.corner_radius_top_left = 12
	sb.corner_radius_top_right = 12
	sb.corner_radius_bottom_right = 12
	sb.corner_radius_bottom_left = 12
	sb.shadow_color = Color(0.01, 0.02, 0.06, 0.65)
	sb.shadow_size = 24
	sb.shadow_offset = Vector2(0, 8)
	sb.content_margin_left = 30
	sb.content_margin_right = 30
	sb.content_margin_top = 28
	sb.content_margin_bottom = 26
	return sb


static func make_fieldward_panel_overlay() -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(TEX_PANEL_FRAME) as Texture2D
	sb.texture_margin_left = 46
	sb.texture_margin_top = 46
	sb.texture_margin_right = 46
	sb.texture_margin_bottom = 46
	sb.modulate_color = Color(0.92, 0.88, 0.98, 0.92)
	return sb


static func make_input_style(focused: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.032, 0.044, 0.09, 0.94) if not focused else Color(0.045, 0.065, 0.13, 0.98)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.92, 0.77, 0.49, 0.90) if focused else Color(0.42, 0.49, 0.68, 0.45)
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_right = 6
	sb.corner_radius_bottom_left = 6
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	if focused:
		sb.shadow_color = Color(0.35, 0.56, 1.0, 0.28)
		sb.shadow_size = 8
	return sb


static func style_line_edit(edit: LineEdit, placeholder: String, secret: bool = false) -> void:
	edit.placeholder_text = placeholder
	edit.secret = secret
	edit.custom_minimum_size = Vector2(0, 46)
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var f_body := font_body()
	if f_body != null:
		edit.add_theme_font_override("font", f_body)
	edit.add_theme_font_size_override("font_size", 17)
	edit.add_theme_color_override("font_color", COL_TEXT_PRIMARY)
	edit.add_theme_color_override("font_placeholder_color", Color(0.52, 0.58, 0.72, 0.8))
	edit.add_theme_color_override("caret_color", COL_GOLD_BRIGHT)
	edit.add_theme_color_override("selection_color", Color(0.28, 0.46, 0.86, 0.55))
	edit.add_theme_stylebox_override("normal", make_input_style(false))
	edit.add_theme_stylebox_override("focus", make_input_style(true))
	edit.add_theme_stylebox_override("read_only", make_input_style(false))


static func _make_fw_button_sb(tex_path: String, margin: float, modulate: Color) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = load(tex_path) as Texture2D
	sb.texture_margin_left = margin
	sb.texture_margin_top = margin
	sb.texture_margin_right = margin
	sb.texture_margin_bottom = margin
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.modulate_color = modulate
	return sb


static func style_primary_button(btn: Button) -> void:
	btn.custom_minimum_size = Vector2(0, 52)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var f_title := font_title()
	if f_title != null:
		btn.add_theme_font_override("font", f_title)
	btn.add_theme_font_size_override("font_size", 15)
	btn.add_theme_color_override("font_color", Color(0.99, 0.95, 0.85, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.98, 0.92, 1.0))
	btn.add_theme_color_override("font_pressed_color", COL_GOLD_BRIGHT)
	btn.add_theme_color_override("font_disabled_color", Color(0.65, 0.65, 0.68, 0.6))
	btn.add_theme_color_override("font_outline_color", Color(0.05, 0.08, 0.14, 0.85))
	btn.add_theme_constant_override("outline_size", 2)
	# FIELDWARD ornate green-gold frame subtly deepened for modern dark-fantasy contrast
	btn.add_theme_stylebox_override("normal", _make_fw_button_sb(TEX_BTN_GREEN_NORMAL, 28.0, Color(0.76, 0.88, 1.08, 1.0)))
	btn.add_theme_stylebox_override("hover", _make_fw_button_sb(TEX_BTN_GREEN_HOVER, 28.0, Color(0.94, 1.04, 1.18, 1.0)))
	btn.add_theme_stylebox_override("pressed", _make_fw_button_sb(TEX_BTN_GREEN_PRESSED, 28.0, Color(0.68, 0.78, 0.96, 1.0)))
	btn.add_theme_stylebox_override("focus", _make_fw_button_sb(TEX_BTN_GREEN_HOVER, 28.0, Color(0.90, 0.98, 1.15, 1.0)))
	btn.add_theme_stylebox_override("disabled", _make_fw_button_sb(TEX_BTN_GREEN_DISABLED, 28.0, Color(0.65, 0.70, 0.78, 0.75)))


static func style_secondary_button(btn: Button) -> void:
	btn.custom_minimum_size = Vector2(0, 48)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var f_title := font_title()
	if f_title != null:
		btn.add_theme_font_override("font", f_title)
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_color_override("font_color", COL_GOLD)
	btn.add_theme_color_override("font_hover_color", COL_GOLD_BRIGHT)
	btn.add_theme_color_override("font_pressed_color", COL_TEXT_PRIMARY)
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.56, 0.62, 0.6))
	btn.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08, 0.85))
	btn.add_theme_constant_override("outline_size", 2)
	btn.add_theme_stylebox_override("normal", _make_fw_button_sb(TEX_BTN_DARK_NORMAL, 26.0, Color(0.84, 0.88, 1.04, 1.0)))
	btn.add_theme_stylebox_override("hover", _make_fw_button_sb(TEX_BTN_DARK_HOVER, 26.0, Color(1.0, 1.0, 1.12, 1.0)))
	btn.add_theme_stylebox_override("pressed", _make_fw_button_sb(TEX_BTN_DARK_PRESSED, 26.0, Color(0.75, 0.80, 0.94, 1.0)))
	btn.add_theme_stylebox_override("focus", _make_fw_button_sb(TEX_BTN_DARK_HOVER, 26.0, Color(0.95, 0.98, 1.08, 1.0)))
	btn.add_theme_stylebox_override("disabled", _make_fw_button_sb(TEX_BTN_DARK_DISABLED, 26.0, Color(0.65, 0.68, 0.75, 0.75)))


static func style_link_button(btn: Button) -> void:
	btn.flat = true
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var f_body := font_body()
	if f_body != null:
		btn.add_theme_font_override("font", f_body)
	btn.add_theme_font_size_override("font_size", 15)
	btn.add_theme_color_override("font_color", COL_GOLD)
	btn.add_theme_color_override("font_hover_color", COL_GOLD_BRIGHT)
	btn.add_theme_color_override("font_pressed_color", COL_SAPPHIRE)
	btn.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func style_checkbox(cb: CheckBox) -> void:
	cb.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var f_body := font_body()
	if f_body != null:
		cb.add_theme_font_override("font", f_body)
	cb.add_theme_font_size_override("font_size", 15)
	cb.add_theme_color_override("font_color", COL_TEXT_MUTED)
	cb.add_theme_color_override("font_hover_color", COL_TEXT_PRIMARY)
	cb.add_theme_color_override("font_pressed_color", COL_TEXT_PRIMARY)
	cb.add_theme_color_override("font_focus_color", COL_TEXT_PRIMARY)
	cb.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var on_tex := load(TEX_CHECK_ON) as Texture2D
	var off_tex := load(TEX_CHECK_OFF) as Texture2D
	if on_tex != null:
		cb.add_theme_icon_override("checked", _scaled_icon(on_tex, 18))
		cb.add_theme_icon_override("checked_disabled", _scaled_icon(on_tex, 18))
	if off_tex != null:
		cb.add_theme_icon_override("unchecked", _scaled_icon(off_tex, 18))
		cb.add_theme_icon_override("unchecked_disabled", _scaled_icon(off_tex, 18))
	cb.add_theme_constant_override("h_separation", 8)


static func _scaled_icon(tex: Texture2D, target_px: int) -> Texture2D:
	var img := tex.get_image()
	if img == null:
		return tex
	img.resize(target_px, target_px, Image.INTERPOLATE_LANCZOS)
	return ImageTexture.create_from_image(img)


static func make_field_label(text: String) -> Label:
	var lbl := Label.new()
	lbl.text = text
	var f_title := font_title()
	if f_title != null:
		lbl.add_theme_font_override("font", f_title)
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", Color(0.84, 0.75, 0.56, 0.92))
	return lbl


static func make_gold_divider(label_text: String = "") -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var left_line := ColorRect.new()
	left_line.color = COL_GOLD_DIM
	left_line.custom_minimum_size = Vector2(0, 1)
	left_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(left_line)

	if label_text.is_empty():
		var gem := _GoldDiamond.new()
		gem.custom_minimum_size = Vector2(10, 10)
		gem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(gem)
	else:
		var lbl := Label.new()
		lbl.text = label_text
		var f_title := font_title()
		if f_title != null:
			lbl.add_theme_font_override("font", f_title)
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", Color(0.75, 0.64, 0.44, 0.85))
		row.add_child(lbl)

	var right_line := ColorRect.new()
	right_line.color = COL_GOLD_DIM
	right_line.custom_minimum_size = Vector2(0, 1)
	right_line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(right_line)

	return row


static func make_brand_overlay(parent: Control) -> Dictionary:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_TOP_WIDE)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 42)
	margin.add_theme_constant_override("margin_right", 32)
	margin.add_theme_constant_override("margin_top", 34)
	parent.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(vbox)

	# Subtle eyebrow accent
	var eyebrow_row := HBoxContainer.new()
	eyebrow_row.add_theme_constant_override("separation", 10)
	eyebrow_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(eyebrow_row)

	var bar := ColorRect.new()
	bar.color = COL_GOLD
	bar.custom_minimum_size = Vector2(28, 2)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	eyebrow_row.add_child(bar)

	var eyebrow := Label.new()
	eyebrow.text = "A  3D  FANTASY  MMORPG"
	var f_body := font_body_bold()
	if f_body != null:
		eyebrow.add_theme_font_override("font", f_body)
	eyebrow.add_theme_font_size_override("font_size", 12)
	eyebrow.add_theme_color_override("font_color", COL_SAPPHIRE_SOFT)
	eyebrow_row.add_child(eyebrow)

	var title_lbl := Label.new()
	title_lbl.text = "CHRONICLES OF ETHERIA"
	title_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.clip_text = false
	var f_title := font_title()
	if f_title != null:
		title_lbl.add_theme_font_override("font", f_title)
	title_lbl.add_theme_font_size_override("font_size", 38)
	title_lbl.add_theme_color_override("font_color", COL_GOLD)
	title_lbl.add_theme_color_override("font_shadow_color", Color(0.01, 0.02, 0.06, 0.92))
	title_lbl.add_theme_constant_override("shadow_offset_x", 0)
	title_lbl.add_theme_constant_override("shadow_offset_y", 4)
	title_lbl.add_theme_color_override("font_outline_color", Color(0.14, 0.10, 0.04, 0.85))
	title_lbl.add_theme_constant_override("outline_size", 3)
	vbox.add_child(title_lbl)

	var subtitle_lbl := Label.new()
	subtitle_lbl.text = "A WORLD BEYOND THE VEIL"
	subtitle_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_title != null:
		subtitle_lbl.add_theme_font_override("font", f_title)
	subtitle_lbl.add_theme_font_size_override("font_size", 15)
	subtitle_lbl.add_theme_color_override("font_color", Color(0.80, 0.87, 0.98, 0.96))
	subtitle_lbl.add_theme_color_override("font_shadow_color", Color(0.01, 0.02, 0.06, 0.92))
	subtitle_lbl.add_theme_constant_override("shadow_offset_x", 0)
	subtitle_lbl.add_theme_constant_override("shadow_offset_y", 2)
	subtitle_lbl.add_theme_color_override("font_outline_color", Color(0.02, 0.04, 0.10, 0.85))
	subtitle_lbl.add_theme_constant_override("outline_size", 3)
	vbox.add_child(subtitle_lbl)

	# Bottom-left subtle flavor badge balancing the vertical composition
	var bot_margin := MarginContainer.new()
	bot_margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_margin.offset_top = -54.0
	bot_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_margin.add_theme_constant_override("margin_left", 42)
	bot_margin.add_theme_constant_override("margin_bottom", 20)
	parent.add_child(bot_margin)

	var flavor := Label.new()
	flavor.text = "Sanctuary of the Dawn Spire  •  Realm I"
	flavor.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	if f_body != null:
		flavor.add_theme_font_override("font", f_body)
	flavor.add_theme_font_size_override("font_size", 14)
	flavor.add_theme_color_override("font_color", Color(0.68, 0.75, 0.88, 0.78))
	bot_margin.add_child(flavor)

	return {
		"margin": margin,
		"title": title_lbl,
		"subtitle": subtitle_lbl,
		"eyebrow": eyebrow,
		"flavor": flavor,
	}


static func update_brand_scale(brand: Dictionary, viewport_width: float) -> void:
	# Left side is 60% of viewport width; scale title cleanly so it NEVER clips.
	var left_w := viewport_width * 0.60
	var pad := clampf(left_w * 0.055, 24.0, 56.0)
	var margin := brand.get("margin") as MarginContainer
	if margin != null:
		margin.add_theme_constant_override("margin_left", int(pad))
		margin.add_theme_constant_override("margin_right", int(pad * 0.75))
		margin.add_theme_constant_override("margin_top", int(clampf(viewport_width * 0.025, 20.0, 44.0)))
	var title_lbl := brand.get("title") as Label
	if title_lbl != null:
		var usable_w := left_w - pad * 1.75
		# "CHRONICLES OF ETHERIA" (~21 wide Cinzel chars) fits comfortably around usable_w / 15.6
		var t_size := int(clampf(usable_w / 16.0, 24.0, 52.0))
		title_lbl.add_theme_font_size_override("font_size", t_size)
	var subtitle_lbl := brand.get("subtitle") as Label
	if subtitle_lbl != null:
		var s_size := int(clampf(left_w / 52.0, 12.0, 19.0))
		subtitle_lbl.add_theme_font_size_override("font_size", s_size)


static func make_status_banner() -> Dictionary:
	var panel := PanelContainer.new()
	panel.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.05, 0.06, 0.88)
	sb.border_width_left = 3
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = COL_STATUS_ERR
	sb.corner_radius_top_left = 5
	sb.corner_radius_top_right = 5
	sb.corner_radius_bottom_right = 5
	sb.corner_radius_bottom_left = 5
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var f_body := font_body()
	if f_body != null:
		lbl.add_theme_font_override("font", f_body)
	lbl.add_theme_font_size_override("font_size", 15)
	panel.add_child(lbl)

	return {"panel": panel, "label": lbl, "style": sb}


static func set_status_banner(banner: Dictionary, msg: String, kind: String = "error") -> void:
	var panel := banner.get("panel") as PanelContainer
	var lbl := banner.get("label") as Label
	var sb := banner.get("style") as StyleBoxFlat
	if panel == null or lbl == null or sb == null:
		return
	var accent := COL_STATUS_ERR
	var bg := Color(0.14, 0.045, 0.055, 0.90)
	match kind:
		"info":
			accent = COL_GOLD
			bg = Color(0.10, 0.09, 0.055, 0.90)
		"success":
			accent = COL_STATUS_OK
			bg = Color(0.04, 0.12, 0.08, 0.90)
		"warn":
			accent = COL_STATUS_WARN
			bg = Color(0.13, 0.10, 0.04, 0.90)
	sb.bg_color = bg
	sb.border_color = accent
	lbl.text = msg
	lbl.add_theme_color_override("font_color", accent.lightened(0.28))
	panel.visible = true


static func make_footer(version_text: String = "v0.1.0-alpha") -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var dot := ColorRect.new()
	dot.color = COL_STATUS_WARN
	dot.custom_minimum_size = Vector2(8, 8)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(dot)

	var status_lbl := Label.new()
	status_lbl.text = "Server: Checking..."
	var f_body := font_body()
	if f_body != null:
		status_lbl.add_theme_font_override("font", f_body)
	status_lbl.add_theme_font_size_override("font_size", 14)
	status_lbl.add_theme_color_override("font_color", COL_TEXT_MUTED)
	row.add_child(status_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)

	var ver_lbl := Label.new()
	ver_lbl.text = version_text
	if f_body != null:
		ver_lbl.add_theme_font_override("font", f_body)
	ver_lbl.add_theme_font_size_override("font_size", 14)
	ver_lbl.add_theme_color_override("font_color", Color(0.55, 0.60, 0.72, 0.85))
	row.add_child(ver_lbl)

	return {"row": row, "dot": dot, "label": status_lbl, "version": ver_lbl}


static func set_server_status(footer: Dictionary, online: bool, detail: String = "") -> void:
	var dot := footer.get("dot") as ColorRect
	var lbl := footer.get("label") as Label
	if dot == null or lbl == null:
		return
	if online:
		dot.color = COL_STATUS_OK
		lbl.text = "Server: Online" + ("" if detail.is_empty() else " (" + detail + ")")
		lbl.add_theme_color_override("font_color", COL_STATUS_OK.lightened(0.18))
	else:
		dot.color = COL_STATUS_ERR
		lbl.text = "Server: Offline"
		lbl.add_theme_color_override("font_color", Color(0.86, 0.56, 0.56, 0.95))


class _GoldDiamond extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.45
		var pts := PackedVector2Array([
			c + Vector2(0, -r),
			c + Vector2(r, 0),
			c + Vector2(0, r),
			c + Vector2(-r, 0),
		])
		draw_colored_polygon(pts, Color(0.922, 0.769, 0.486, 1.0))


static func animate_panel_open(panel: Control) -> void:
	if panel == null:
		return
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.96, 0.96)
	panel.pivot_offset = panel.size * 0.5
	var tw := panel.create_tween()
	tw.set_parallel(true)
	tw.tween_property(panel, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


static func apply_responsive_modal_size(panel: Control, desired: Vector2, viewport_size: Vector2) -> void:
	if panel == null:
		return
	var max_w := maxf(viewport_size.x * 0.90, 480.0)
	var max_h := maxf(viewport_size.y * 0.88, 360.0)
	panel.custom_minimum_size = Vector2(minf(desired.x, max_w), minf(desired.y, max_h))


static func rarity_color(rarity: String) -> Color:
	match rarity.to_lower():
		"uncommon":
			return Color(0.32, 0.86, 0.45, 1.0)
		"rare":
			return Color(0.34, 0.66, 1.0, 1.0)
		"epic":
			return Color(0.76, 0.44, 0.96, 1.0)
		"legendary":
			return Color(0.98, 0.76, 0.24, 1.0)
		_:
			return Color(0.76, 0.80, 0.88, 1.0)


static func make_rarity_style(rarity: String, selected: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	var col := rarity_color(rarity)
	sb.bg_color = Color(0.06, 0.08, 0.15, 0.92) if not selected else Color(0.11, 0.15, 0.26, 0.98)
	sb.border_color = col if selected else Color(col.r, col.g, col.b, 0.55)
	sb.set_border_width_all(2 if selected else 1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(4)
	return sb


static func make_bar_style(fill_color: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill_color
	sb.set_corner_radius_all(3)
	return sb
