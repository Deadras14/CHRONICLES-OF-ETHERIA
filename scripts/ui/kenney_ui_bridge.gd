class_name KenneyUIBridge
extends RefCounted

## Centralized Chronicles of Etheria × Kenney UI Pack 2.0 Dark-Fantasy Theme System.
## Uses verified CC0 Kenney UI Pack 2.0 9-slice buttons, panels, bars, sliders, tabs,
## checkmarks, and directional arrows tinted into Chronicles of Etheria's dark obsidian,
## midnight navy, antique gold/brass, crimson HP, sapphire MP, emerald confirm, and violet palette.
## License: CC0 (preserved at res://assets/ui/kenney_ui/License.txt).

const BASE_GREY := "res://assets/ui/kenney_ui/PNG/Grey/Default/"
const BASE_YELLOW := "res://assets/ui/kenney_ui/PNG/Yellow/Default/"
const BASE_RED := "res://assets/ui/kenney_ui/PNG/Red/Default/"
const BASE_BLUE := "res://assets/ui/kenney_ui/PNG/Blue/Default/"
const BASE_GREEN := "res://assets/ui/kenney_ui/PNG/Green/Default/"

const TEX_BTN_RECT_BORDER := BASE_BLUE + "button_rectangle_depth_border.png"
const TEX_BTN_RECT_FLAT := BASE_BLUE + "button_rectangle_depth_flat.png"
const TEX_BTN_RECT_GLOSS := BASE_BLUE + "button_rectangle_depth_gloss.png"
const TEX_BTN_RECT_DISABLED := BASE_GREY + "button_rectangle_depth_line.png"
const TEX_BTN_GOLD_NORMAL := BASE_YELLOW + "button_rectangle_depth_border.png"
const TEX_BTN_GOLD_HOVER := BASE_YELLOW + "button_rectangle_depth_gloss.png"
const TEX_BTN_GOLD_PRESSED := BASE_YELLOW + "button_rectangle_depth_flat.png"
const TEX_BTN_GREEN_NORMAL := BASE_GREEN + "button_rectangle_depth_border.png"
const TEX_BTN_GREEN_HOVER := BASE_GREEN + "button_rectangle_depth_gloss.png"
const TEX_BTN_GREEN_PRESSED := BASE_GREEN + "button_rectangle_depth_flat.png"
const TEX_BTN_CRIMSON_NORMAL := BASE_RED + "button_rectangle_depth_border.png"
const TEX_BTN_CRIMSON_HOVER := BASE_RED + "button_rectangle_depth_gloss.png"
const TEX_BTN_CRIMSON_PRESSED := BASE_RED + "button_rectangle_depth_flat.png"
const TEX_BTN_ROUND_BORDER := BASE_YELLOW + "button_round_depth_border.png"
const TEX_PANEL_IRON := BASE_GREY + "button_square_depth_flat.png"
const TEX_SLOT_NORMAL := BASE_GREY + "button_square_depth_line.png"
const TEX_SLOT_HOVER := BASE_BLUE + "button_square_depth_gloss.png"
const TEX_SLOT_SELECTED := BASE_YELLOW + "button_square_depth_border.png"
const TEX_SLIDE_TRACK := BASE_GREY + "slide_horizontal_grey.png"
const TEX_SLIDE_FILL_GOLD := BASE_YELLOW + "slide_horizontal_color.png"
const TEX_SLIDE_FILL_RED := BASE_RED + "slide_horizontal_color.png"
const TEX_SLIDE_FILL_BLUE := BASE_BLUE + "slide_horizontal_color.png"
const TEX_SLIDE_FILL_GREEN := BASE_GREEN + "slide_horizontal_color.png"
const TEX_ICON_CHECK := BASE_GREEN + "icon_checkmark.png"
const TEX_ICON_CROSS := BASE_RED + "icon_cross.png"
const TEX_ARROW_N := BASE_YELLOW + "arrow_decorative_n.png"
const TEX_ARROW_S := BASE_YELLOW + "arrow_decorative_s.png"
const TEX_ARROW_E := BASE_YELLOW + "arrow_decorative_e.png"
const TEX_ARROW_W := BASE_YELLOW + "arrow_decorative_w.png"

# Unified Chronicles of Etheria Dark-Fantasy Palette
const COL_OBSIDIAN := Color(0.055, 0.068, 0.118, 0.96)
const COL_NAVY_CARD := Color(0.085, 0.108, 0.185, 0.94)
const COL_GOLD := Color(0.922, 0.769, 0.486, 1.0)
const COL_GOLD_BRIGHT := Color(0.985, 0.875, 0.625, 1.0)
const COL_CRIMSON_HP := Color(0.84, 0.22, 0.26, 1.0)
const COL_SAPPHIRE_MP := Color(0.24, 0.56, 0.95, 1.0)
const COL_EMERALD_OK := Color(0.24, 0.76, 0.46, 1.0)
const COL_VIOLET_SKILL := Color(0.58, 0.36, 0.92, 1.0)
const COL_TEXT_PRIMARY := Color(0.955, 0.930, 0.860, 1.0)
const COL_TEXT_MUTED := Color(0.66, 0.71, 0.82, 1.0)

static var _cached_global_theme: Theme = null


static func make_dark_fantasy_button_style(hovered: bool = false, pressed: bool = false, variant: String = "default") -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	var tex_path := TEX_BTN_RECT_FLAT if pressed else (TEX_BTN_RECT_GLOSS if hovered else TEX_BTN_RECT_BORDER)
	match variant:
		"gold":
			tex_path = TEX_BTN_GOLD_PRESSED if pressed else (TEX_BTN_GOLD_HOVER if hovered else TEX_BTN_GOLD_NORMAL)
		"confirm":
			tex_path = TEX_BTN_GREEN_PRESSED if pressed else (TEX_BTN_GREEN_HOVER if hovered else TEX_BTN_GREEN_NORMAL)
		"danger":
			tex_path = TEX_BTN_CRIMSON_PRESSED if pressed else (TEX_BTN_CRIMSON_HOVER if hovered else TEX_BTN_CRIMSON_NORMAL)
	if ResourceLoader.exists(tex_path):
		sb.texture = load(tex_path) as Texture2D
	sb.texture_margin_left = 12.0
	sb.texture_margin_top = 10.0
	sb.texture_margin_right = 12.0
	sb.texture_margin_bottom = 12.0
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 7.0
	sb.content_margin_bottom = 9.0
	match variant:
		"gold": sb.modulate_color = Color(0.92, 0.80, 0.50, 1.0)
		"confirm": sb.modulate_color = Color(0.62, 0.92, 0.70, 1.0)
		"danger": sb.modulate_color = Color(0.94, 0.58, 0.60, 1.0)
		"violet": sb.modulate_color = Color(0.76, 0.58, 1.0, 1.0)
		_: sb.modulate_color = Color(0.45, 0.58, 0.82, 0.96)
	return sb


static func make_iron_panel_style() -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	if ResourceLoader.exists(TEX_PANEL_IRON):
		sb.texture = load(TEX_PANEL_IRON) as Texture2D
	sb.modulate_color = Color(0.11, 0.14, 0.22, 0.96)
	sb.texture_margin_left = 16.0
	sb.texture_margin_top = 16.0
	sb.texture_margin_right = 16.0
	sb.texture_margin_bottom = 18.0
	sb.content_margin_left = 20.0
	sb.content_margin_top = 16.0
	sb.content_margin_right = 20.0
	sb.content_margin_bottom = 18.0
	return sb


static func make_inventory_slot_style(selected: bool = false, hovered: bool = false) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	var path := TEX_SLOT_SELECTED if selected else (TEX_SLOT_HOVER if hovered else TEX_SLOT_NORMAL)
	if ResourceLoader.exists(path):
		sb.texture = load(path) as Texture2D
	sb.modulate_color = Color(1.0, 0.88, 0.45, 1.0) if selected else (Color(0.68, 0.84, 1.0, 0.96) if hovered else Color(0.24, 0.29, 0.42, 0.94))
	sb.texture_margin_left = 10.0
	sb.texture_margin_top = 10.0
	sb.texture_margin_right = 10.0
	sb.texture_margin_bottom = 10.0
	return sb


static func make_panel_style(elevated: bool = false, border_col: Color = Color(0.84, 0.68, 0.38, 0.72)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = COL_NAVY_CARD if elevated else COL_OBSIDIAN
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = border_col
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_right = 10
	sb.corner_radius_bottom_left = 10
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sb.shadow_color = Color(0.01, 0.02, 0.05, 0.55)
	sb.shadow_size = 12 if elevated else 18
	return sb


static func make_round_badge_style(accent: Color = Color(0.92, 0.77, 0.49, 0.95)) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	if ResourceLoader.exists(TEX_BTN_ROUND_BORDER):
		sb.texture = load(TEX_BTN_ROUND_BORDER) as Texture2D
	sb.texture_margin_left = 12.0
	sb.texture_margin_top = 12.0
	sb.texture_margin_right = 12.0
	sb.texture_margin_bottom = 12.0
	sb.modulate_color = accent
	return sb


static func make_progress_fill_style(kind: String = "gold") -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	var tex_path := TEX_SLIDE_FILL_GOLD
	match kind:
		"hp": tex_path = TEX_SLIDE_FILL_RED
		"mp": tex_path = TEX_SLIDE_FILL_BLUE
		"confirm", "exp_green": tex_path = TEX_SLIDE_FILL_GREEN
		"violet":
			tex_path = TEX_SLIDE_FILL_BLUE
			sb.modulate_color = Color(0.76, 0.46, 1.0, 1.0)
	if ResourceLoader.exists(tex_path):
		sb.texture = load(tex_path) as Texture2D
	sb.texture_margin_left = 6.0
	sb.texture_margin_right = 6.0
	sb.texture_margin_top = 4.0
	sb.texture_margin_bottom = 4.0
	return sb


static func make_progress_bg_style() -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	if ResourceLoader.exists(TEX_SLIDE_TRACK):
		sb.texture = load(TEX_SLIDE_TRACK) as Texture2D
	sb.texture_margin_left = 6.0
	sb.texture_margin_right = 6.0
	sb.texture_margin_top = 4.0
	sb.texture_margin_bottom = 4.0
	sb.modulate_color = Color(0.16, 0.19, 0.28, 0.92)
	return sb


static func style_button(btn: Button, variant: String = "default") -> void:
	if btn == null:
		return
	btn.add_theme_stylebox_override("normal", make_dark_fantasy_button_style(false, false, variant))
	btn.add_theme_stylebox_override("hover", make_dark_fantasy_button_style(true, false, variant))
	btn.add_theme_stylebox_override("pressed", make_dark_fantasy_button_style(false, true, variant))
	btn.add_theme_stylebox_override("focus", make_dark_fantasy_button_style(true, false, variant))
	var dis := StyleBoxTexture.new()
	if ResourceLoader.exists(TEX_BTN_RECT_DISABLED):
		dis.texture = load(TEX_BTN_RECT_DISABLED) as Texture2D
	dis.texture_margin_left = 14.0
	dis.texture_margin_top = 12.0
	dis.texture_margin_right = 14.0
	dis.texture_margin_bottom = 12.0
	btn.add_theme_stylebox_override("disabled", dis)
	btn.add_theme_color_override("font_color", COL_GOLD_BRIGHT if variant == "gold" else COL_TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", COL_GOLD_BRIGHT)
	btn.add_theme_color_override("font_disabled_color", Color(0.48, 0.50, 0.58, 0.72))


static func style_progress_bar(bar: ProgressBar, kind: String = "hp") -> void:
	if bar == null:
		return
	bar.add_theme_stylebox_override("background", make_progress_bg_style())
	bar.add_theme_stylebox_override("fill", make_progress_fill_style(kind))


static func build_global_theme() -> Theme:
	if _cached_global_theme != null:
		return _cached_global_theme
	var t := Theme.new()
	var body_font := EtheriaAuthTheme.font_body()
	if body_font != null:
		t.default_font = body_font
	t.default_font_size = 14

	# Unified Kenney Buttons
	t.set_stylebox("normal", "Button", make_dark_fantasy_button_style(false, false, "default"))
	t.set_stylebox("hover", "Button", make_dark_fantasy_button_style(true, false, "default"))
	t.set_stylebox("pressed", "Button", make_dark_fantasy_button_style(false, true, "default"))
	t.set_stylebox("focus", "Button", make_dark_fantasy_button_style(true, false, "default"))
	var dis := StyleBoxTexture.new()
	if ResourceLoader.exists(TEX_BTN_RECT_DISABLED):
		dis.texture = load(TEX_BTN_RECT_DISABLED) as Texture2D
	dis.texture_margin_left = 14.0
	dis.texture_margin_top = 12.0
	dis.texture_margin_right = 14.0
	dis.texture_margin_bottom = 12.0
	t.set_stylebox("disabled", "Button", dis)
	t.set_color("font_color", "Button", COL_TEXT_PRIMARY)
	t.set_color("font_hover_color", "Button", COL_GOLD_BRIGHT)
	t.set_color("font_disabled_color", "Button", Color(0.48, 0.50, 0.58, 0.72))

	# Unified Panels & TabContainers
	t.set_stylebox("panel", "PanelContainer", make_iron_panel_style())
	t.set_stylebox("panel", "Panel", make_panel_style(false))
	t.set_stylebox("panel", "TabContainer", make_panel_style(true))
	t.set_stylebox("tab_selected", "TabContainer", make_dark_fantasy_button_style(false, false, "gold"))
	t.set_stylebox("tab_unselected", "TabContainer", make_dark_fantasy_button_style(false, false, "default"))
	t.set_stylebox("tab_hovered", "TabContainer", make_dark_fantasy_button_style(true, false, "default"))
	t.set_color("font_selected_color", "TabContainer", COL_GOLD_BRIGHT)
	t.set_color("font_unselected_color", "TabContainer", COL_TEXT_MUTED)

	# Unified ProgressBars
	t.set_stylebox("background", "ProgressBar", make_progress_bg_style())
	t.set_stylebox("fill", "ProgressBar", make_progress_fill_style("gold"))

	# Unified LineEdits & Tooltips & ScrollBars
	var le_norm := make_panel_style(true, Color(0.36, 0.42, 0.56, 0.72))
	le_norm.content_margin_left = 10
	le_norm.content_margin_right = 10
	le_norm.content_margin_top = 6
	le_norm.content_margin_bottom = 6
	var le_focus := make_panel_style(true, COL_GOLD)
	le_focus.content_margin_left = 10
	le_focus.content_margin_right = 10
	le_focus.content_margin_top = 6
	le_focus.content_margin_bottom = 6
	t.set_stylebox("normal", "LineEdit", le_norm)
	t.set_stylebox("focus", "LineEdit", le_focus)
	t.set_color("font_color", "LineEdit", COL_TEXT_PRIMARY)
	t.set_color("font_placeholder_color", "LineEdit", COL_TEXT_MUTED)
	t.set_stylebox("panel", "TooltipPanel", make_panel_style(false, COL_GOLD))
	t.set_color("font_color", "TooltipLabel", COL_TEXT_PRIMARY)

	var sb_grab := StyleBoxFlat.new()
	sb_grab.bg_color = Color(0.84, 0.68, 0.38, 0.75)
	sb_grab.set_corner_radius_all(4)
	var sb_track := StyleBoxFlat.new()
	sb_track.bg_color = Color(0.05, 0.07, 0.13, 0.85)
	sb_track.set_corner_radius_all(4)
	t.set_stylebox("grabber", "VScrollBar", sb_grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", sb_grab)
	t.set_stylebox("scroll", "VScrollBar", sb_track)
	t.set_stylebox("grabber", "HScrollBar", sb_grab)
	t.set_stylebox("scroll", "HScrollBar", sb_track)

	# Unified Labels
	t.set_color("font_color", "Label", COL_TEXT_PRIMARY)
	_cached_global_theme = t
	return t


static func save_theme_resource(path: String = "res://assets/ui/etheria_kenney_theme.tres") -> Error:
	return ResourceSaver.save(build_global_theme(), path)


static func apply_theme(target: Node) -> void:
	if target == null:
		return
	var t := build_global_theme()
	if target is Control:
		(target as Control).theme = t
		return
	for ch in target.get_children():
		if ch is Control:
			(ch as Control).theme = t


static func get_arrow_texture(dir: String) -> Texture2D:
	var path := TEX_ARROW_E
	match dir.to_lower():
		"n", "up": path = TEX_ARROW_N
		"s", "down": path = TEX_ARROW_S
		"w", "left": path = TEX_ARROW_W
		_: path = TEX_ARROW_E
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


static func verify_assets() -> Dictionary:
	var paths := [
		TEX_BTN_RECT_BORDER,
		TEX_BTN_RECT_FLAT,
		TEX_BTN_RECT_GLOSS,
		TEX_BTN_ROUND_BORDER,
		TEX_SLIDE_TRACK,
		TEX_SLIDE_FILL_GOLD,
		TEX_SLIDE_FILL_RED,
		TEX_SLIDE_FILL_BLUE,
		TEX_SLIDE_FILL_GREEN,
		TEX_ICON_CHECK,
		TEX_ICON_CROSS,
		TEX_ARROW_N,
		TEX_ARROW_S,
		TEX_ARROW_E,
		TEX_ARROW_W,
	]
	var missing: Array[String] = []
	for p in paths:
		if not ResourceLoader.exists(p):
			missing.append(p)
	return {"ok": missing.is_empty(), "checked": paths.size(), "missing": missing}
