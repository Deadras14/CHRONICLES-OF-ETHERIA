class_name KenneyUIBridge
extends RefCounted

## Selective Kenney UI Pack 2.0 Dark-Fantasy Bridge.
## Tints CC0 Kenney UI Pack 2.0 9-slice buttons, arrows, and badges into
## Chronicles of Etheria's antique gold & midnight obsidian palette.
## License: CC0 (preserved at res://assets/ui/kenney_ui/License.txt).

const BASE_GREY := "res://assets/ui/kenney_ui/PNG/Grey/Default/"
const BASE_YELLOW := "res://assets/ui/kenney_ui/PNG/Yellow/Default/"
const BASE_RED := "res://assets/ui/kenney_ui/PNG/Red/Default/"
const BASE_BLUE := "res://assets/ui/kenney_ui/PNG/Blue/Default/"
const BASE_GREEN := "res://assets/ui/kenney_ui/PNG/Green/Default/"

const TEX_BTN_RECT_BORDER := BASE_GREY + "button_rectangle_depth_border.png"
const TEX_BTN_RECT_FLAT := BASE_GREY + "button_rectangle_depth_flat.png"
const TEX_BTN_ROUND_BORDER := BASE_GREY + "button_round_depth_border.png"
const TEX_ARROW_N := BASE_YELLOW + "arrow_decorative_n.png"
const TEX_ARROW_S := BASE_YELLOW + "arrow_decorative_s.png"
const TEX_ARROW_E := BASE_YELLOW + "arrow_decorative_e.png"
const TEX_ARROW_W := BASE_YELLOW + "arrow_decorative_w.png"


static func make_dark_fantasy_button_style(hovered: bool = false, pressed: bool = false) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	var tex_path := TEX_BTN_RECT_FLAT if pressed else TEX_BTN_RECT_BORDER
	if ResourceLoader.exists(tex_path):
		sb.texture = load(tex_path) as Texture2D
	sb.texture_margin_left = 10.0
	sb.texture_margin_top = 10.0
	sb.texture_margin_right = 10.0
	sb.texture_margin_bottom = 12.0
	sb.content_margin_left = 12.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 6.0
	sb.content_margin_bottom = 8.0
	if pressed:
		sb.modulate_color = Color(0.14, 0.17, 0.28, 0.96)
	elif hovered:
		sb.modulate_color = Color(0.32, 0.28, 0.20, 0.96)
	else:
		sb.modulate_color = Color(0.16, 0.19, 0.30, 0.94)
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
		TEX_BTN_ROUND_BORDER,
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
