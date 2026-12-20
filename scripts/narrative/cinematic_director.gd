class_name CinematicDirector
extends CanvasLayer
## Non-blocking, skippable local cinematic presentation director for chapter intros,
## boss reveals, and Core memory echoes. Never disrupts other multiplayer clients.

signal cinematic_finished(cinematic_id: String)

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

var _top_bar: ColorRect
var _bot_bar: ColorRect
var _title_lbl: Label
var _sub_lbl: Label
var _skip_btn: Button
var _active_id: String = ""
var _tween: Tween


func _ready() -> void:
	layer = 40
	_build_ui()


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_top_bar = ColorRect.new()
	_top_bar.color = Color(0.02, 0.02, 0.04, 0.92)
	_top_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_top_bar.offset_bottom = 0
	_top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_top_bar)

	_bot_bar = ColorRect.new()
	_bot_bar.color = Color(0.02, 0.02, 0.04, 0.92)
	_bot_bar.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_bot_bar.offset_top = 0
	_bot_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_bot_bar)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_CENTER_TOP)
	center.offset_left = -360
	center.offset_right = 360
	center.offset_top = 90
	center.offset_bottom = 220
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(vbox)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	_title_lbl = Label.new()
	_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		_title_lbl.add_theme_font_override("font", f_title)
	_title_lbl.add_theme_font_size_override("font_size", 28)
	_title_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	_title_lbl.modulate.a = 0.0
	vbox.add_child(_title_lbl)

	_sub_lbl = Label.new()
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_sub_lbl.add_theme_font_override("font", f_body)
	_sub_lbl.add_theme_font_size_override("font_size", 15)
	_sub_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	_sub_lbl.modulate.a = 0.0
	vbox.add_child(_sub_lbl)

	_skip_btn = Button.new()
	_skip_btn.text = "SKIP [ESC]"
	_skip_btn.visible = false
	_skip_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_skip_btn.offset_left = -150
	_skip_btn.offset_right = -24
	_skip_btn.offset_top = -54
	_skip_btn.offset_bottom = -18
	EtheriaAuthTheme.style_secondary_button(_skip_btn)
	_skip_btn.pressed.connect(skip)
	root.add_child(_skip_btn)


func _unhandled_input(event: InputEvent) -> void:
	if not _active_id.is_empty() and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		skip()


func play_sequence(cinematic_id: String, title_text: String, subtitle_text: String, duration: float = 3.5) -> void:
	if _top_bar == null:
		_build_ui()
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_active_id = cinematic_id
	_title_lbl.text = title_text
	_sub_lbl.text = subtitle_text
	_skip_btn.visible = true

	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(_top_bar, "offset_bottom", 64.0, 0.45)
	_tween.tween_property(_bot_bar, "offset_top", -64.0, 0.45)
	_tween.tween_property(_title_lbl, "modulate:a", 1.0, 0.55)
	_tween.tween_property(_sub_lbl, "modulate:a", 1.0, 0.65)
	_tween.chain().tween_interval(maxf(duration - 1.0, 0.8))
	_tween.chain().set_parallel(true)
	_tween.tween_property(_top_bar, "offset_bottom", 0.0, 0.4)
	_tween.tween_property(_bot_bar, "offset_top", 0.0, 0.4)
	_tween.tween_property(_title_lbl, "modulate:a", 0.0, 0.35)
	_tween.tween_property(_sub_lbl, "modulate:a", 0.0, 0.35)
	_tween.chain().tween_callback(func() -> void:
		var finished_id := _active_id
		_active_id = ""
		_skip_btn.visible = false
		cinematic_finished.emit(finished_id)
	)


func is_playing() -> bool:
	return not _active_id.is_empty()


func skip() -> void:
	if _active_id.is_empty():
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_top_bar.offset_bottom = 0.0
	_bot_bar.offset_top = 0.0
	_title_lbl.modulate.a = 0.0
	_sub_lbl.modulate.a = 0.0
	_skip_btn.visible = false
	var finished_id := _active_id
	_active_id = ""
	cinematic_finished.emit(finished_id)
