class_name SettingsPanel
extends Control
## Persistent FIELDWARD-styled Settings interface (Graphics, Display, Audio, Camera, UI Scale).

signal settings_applied(cfg: Dictionary)

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")
const CFG_PATH := "user://etheria_settings.cfg"

const RESOLUTIONS := [
	Vector2i(1920, 1080),
	Vector2i(1600, 900),
	Vector2i(1366, 768),
	Vector2i(1280, 720),
]

var _panel: PanelContainer
var _res_opt: OptionButton
var _disp_opt: OptionButton
var _qual_opt: OptionButton
var _music_slider: HSlider
var _sfx_slider: HSlider
var _amb_slider: HSlider
var _cam_slider: HSlider
var _scale_opt: OptionButton
var _status_lbl: Label
var _chk_char: CheckBox
var _chk_map: CheckBox
var _chk_chat: CheckBox
var _chk_quest: CheckBox
var _chk_hotbar: CheckBox
var _chk_compact: CheckBox

var _data: Dictionary = {
	"resolution_idx": 1,
	"display_mode": 0,
	"graphics_quality": 2,
	"music_vol": 0.75,
	"sfx_vol": 0.85,
	"ambient_vol": 0.65,
	"camera_sens": 1.0,
	"ui_scale": 1.0,
	"show_char_panel": true,
	"show_minimap": true,
	"show_chat": true,
	"show_quest_tracker": true,
	"show_hotbar": true,
	"compact_hud": false,
}


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	load_settings()
	_build_ui()
	_sync_controls_from_data()
	apply_settings(false)


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.75)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(620, 500), get_viewport_rect().size)
	_panel.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_panel.add_child(vbox)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "SYSTEM SETTINGS"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.custom_minimum_size = Vector2(96, 34)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	vbox.add_child(EtheriaAuthTheme.make_gold_divider())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(grid)

	_res_opt = _add_option_row(grid, "Resolution", ["1920 x 1080", "1600 x 900", "1366 x 768", "1280 x 720"], f_body)
	_disp_opt = _add_option_row(grid, "Display Mode", ["Windowed", "Fullscreen", "Borderless"], f_body)
	_qual_opt = _add_option_row(grid, "Graphics Quality", ["Low", "Medium", "High"], f_body)
	_scale_opt = _add_option_row(grid, "UI Scale", ["85%", "100%", "115%"], f_body)

	_music_slider = _add_slider_row(grid, "Music Volume", 0.0, 1.0, 0.05, f_body)
	_sfx_slider = _add_slider_row(grid, "SFX Volume", 0.0, 1.0, 0.05, f_body)
	_amb_slider = _add_slider_row(grid, "Ambient Volume", 0.0, 1.0, 0.05, f_body)
	_cam_slider = _add_slider_row(grid, "Camera Sensitivity", 0.4, 2.0, 0.1, f_body)

	_chk_char = _add_check_row(grid, "Show Character Panel", f_body)
	_chk_map = _add_check_row(grid, "Show Minimap", f_body)
	_chk_chat = _add_check_row(grid, "Show Chat Window", f_body)
	_chk_quest = _add_check_row(grid, "Show Quest Tracker", f_body)
	_chk_hotbar = _add_check_row(grid, "Show Skill Hotbar", f_body)
	_chk_compact = _add_check_row(grid, "Compact HUD Mode", f_body)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	vbox.add_child(foot)

	_status_lbl = Label.new()
	_status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_body != null:
		_status_lbl.add_theme_font_override("font", f_body)
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_STATUS_OK)
	foot.add_child(_status_lbl)

	var reset_btn := Button.new()
	reset_btn.text = "RESTORE DEFAULT"
	EtheriaAuthTheme.style_secondary_button(reset_btn)
	reset_btn.custom_minimum_size = Vector2(145, 38)
	reset_btn.pressed.connect(restore_default_layout)
	foot.add_child(reset_btn)

	var apply_btn := Button.new()
	apply_btn.text = "APPLY & SAVE"
	EtheriaAuthTheme.style_primary_button(apply_btn)
	apply_btn.custom_minimum_size = Vector2(150, 38)
	apply_btn.pressed.connect(func() -> void:
		_read_controls_to_data()
		apply_settings(true)
	)
	foot.add_child(apply_btn)


func _add_option_row(grid: GridContainer, label_text: String, items: Array[String], f_body: Font) -> OptionButton:
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_body != null:
		lbl.add_theme_font_override("font", f_body)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	grid.add_child(lbl)

	var opt := OptionButton.new()
	opt.custom_minimum_size = Vector2(220, 34)
	for it in items:
		opt.add_item(it)
	grid.add_child(opt)
	return opt


func _add_slider_row(grid: GridContainer, label_text: String, min_v: float, max_v: float, step_v: float, f_body: Font) -> HSlider:
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_body != null:
		lbl.add_theme_font_override("font", f_body)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	grid.add_child(lbl)

	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.custom_minimum_size = Vector2(220, 26)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(sl)
	return sl


func _add_check_row(grid: GridContainer, label_text: String, f_body: Font) -> CheckBox:
	var lbl := Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_body != null:
		lbl.add_theme_font_override("font", f_body)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	grid.add_child(lbl)

	var cb := CheckBox.new()
	cb.text = "Enabled"
	grid.add_child(cb)
	return cb


func restore_default_layout() -> void:
	_data["ui_scale"] = 1.0
	_data["show_char_panel"] = true
	_data["show_minimap"] = true
	_data["show_chat"] = true
	_data["show_quest_tracker"] = true
	_data["show_hotbar"] = true
	_data["compact_hud"] = false
	_sync_controls_from_data()
	apply_settings(true)


func open_modal() -> void:
	if _panel != null:
		EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(620, 500), get_viewport_rect().size)
	_sync_controls_from_data()
	visible = true
	if _panel != null:
		EtheriaAuthTheme.animate_panel_open(_panel)


func _sync_controls_from_data() -> void:
	if _res_opt == null:
		return
	_res_opt.selected = clampi(int(_data["resolution_idx"]), 0, RESOLUTIONS.size() - 1)
	_disp_opt.selected = clampi(int(_data["display_mode"]), 0, 2)
	_qual_opt.selected = clampi(int(_data["graphics_quality"]), 0, 2)
	var sc := float(_data["ui_scale"])
	_scale_opt.selected = 0 if sc < 0.92 else (2 if sc > 1.08 else 1)
	_music_slider.value = float(_data["music_vol"])
	_sfx_slider.value = float(_data["sfx_vol"])
	_amb_slider.value = float(_data["ambient_vol"])
	_cam_slider.value = float(_data["camera_sens"])
	if _chk_char != null:
		_chk_char.button_pressed = bool(_data["show_char_panel"])
		_chk_map.button_pressed = bool(_data["show_minimap"])
		_chk_chat.button_pressed = bool(_data["show_chat"])
		_chk_quest.button_pressed = bool(_data["show_quest_tracker"])
		_chk_hotbar.button_pressed = bool(_data["show_hotbar"])
		_chk_compact.button_pressed = bool(_data["compact_hud"])


func _read_controls_to_data() -> void:
	_data["resolution_idx"] = _res_opt.selected
	_data["display_mode"] = _disp_opt.selected
	_data["graphics_quality"] = _qual_opt.selected
	_data["ui_scale"] = 0.85 if _scale_opt.selected == 0 else (1.15 if _scale_opt.selected == 2 else 1.0)
	_data["music_vol"] = _music_slider.value
	_data["sfx_vol"] = _sfx_slider.value
	_data["ambient_vol"] = _amb_slider.value
	_data["camera_sens"] = _cam_slider.value
	if _chk_char != null:
		_data["show_char_panel"] = _chk_char.button_pressed
		_data["show_minimap"] = _chk_map.button_pressed
		_data["show_chat"] = _chk_chat.button_pressed
		_data["show_quest_tracker"] = _chk_quest.button_pressed
		_data["show_hotbar"] = _chk_hotbar.button_pressed
		_data["compact_hud"] = _chk_compact.button_pressed


func apply_settings(save_to_disk: bool = true) -> void:
	var vp := get_viewport()
	if vp != null:
		var q := int(_data["graphics_quality"])
		vp.msaa_3d = Viewport.MSAA_DISABLED if q == 0 else (Viewport.MSAA_2X if q == 1 else Viewport.MSAA_4X)
		vp.content_scale_factor = float(_data["ui_scale"])

	if DisplayServer.get_name() != "headless":
		var dm := int(_data["display_mode"])
		if dm == 1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, dm == 2)
			var ridx := clampi(int(_data["resolution_idx"]), 0, RESOLUTIONS.size() - 1)
			DisplayServer.window_set_size(RESOLUTIONS[ridx])

	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		if audio.has_method("set_music_volume"):
			audio.set_music_volume(float(_data["music_vol"]))
		if audio.has_method("set_sfx_volume"):
			audio.set_sfx_volume(float(_data["sfx_vol"]))

	if save_to_disk:
		var cfg := ConfigFile.new()
		for k in _data.keys():
			cfg.set_value("settings", str(k), _data[k])
		cfg.save(CFG_PATH)
		if _status_lbl != null:
			_status_lbl.text = "Settings saved and applied."

	settings_applied.emit(_data.duplicate())


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(CFG_PATH) == OK:
		for k in _data.keys():
			if cfg.has_section_key("settings", str(k)):
				_data[k] = cfg.get_value("settings", str(k), _data[k])


func get_settings_data() -> Dictionary:
	return _data.duplicate()
