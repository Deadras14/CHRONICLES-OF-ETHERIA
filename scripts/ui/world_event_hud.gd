class_name WorldEventHud
extends Control
## FIELDWARD-styled Public Event Tracker and Open-World Boss HUD.

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

var _evt_box: PanelContainer
var _evt_title: Label
var _evt_desc: Label
var _evt_bar: ProgressBar
var _evt_meta: Label

var _wb_box: PanelContainer
var _wb_name: Label
var _wb_phase: Label
var _wb_bar: ProgressBar
var _wb_warn: PanelContainer
var _wb_warn_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()


func _build_ui() -> void:
	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	# Public Event Card (left, below character frame)
	_evt_box = PanelContainer.new()
	_evt_box.visible = false
	_evt_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_evt_box.offset_left = 18
	_evt_box.offset_top = 198
	_evt_box.offset_right = 335
	_evt_box.offset_bottom = 332
	_evt_box.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	add_child(_evt_box)

	var ev := VBoxContainer.new()
	ev.add_theme_constant_override("separation", 4)
	_evt_box.add_child(ev)

	_evt_title = Label.new()
	if f_title != null:
		_evt_title.add_theme_font_override("font", f_title)
	_evt_title.add_theme_font_size_override("font_size", 13)
	_evt_title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	ev.add_child(_evt_title)

	_evt_desc = Label.new()
	_evt_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_evt_desc.add_theme_font_override("font", f_body)
	_evt_desc.add_theme_font_size_override("font_size", 11)
	_evt_desc.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	ev.add_child(_evt_desc)

	_evt_bar = ProgressBar.new()
	_evt_bar.show_percentage = false
	_evt_bar.custom_minimum_size = Vector2(0, 12)
	_evt_bar.add_theme_stylebox_override("fill", EtheriaAuthTheme.make_bar_style(Color(0.58, 0.42, 0.94, 0.95)))
	ev.add_child(_evt_bar)

	_evt_meta = Label.new()
	if f_body != null:
		_evt_meta.add_theme_font_override("font", f_body)
	_evt_meta.add_theme_font_size_override("font_size", 11)
	_evt_meta.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	ev.add_child(_evt_meta)

	# World Boss Bar (top-center)
	_wb_box = PanelContainer.new()
	_wb_box.visible = false
	_wb_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_wb_box.offset_left = -260
	_wb_box.offset_right = 260
	_wb_box.offset_top = 18
	_wb_box.offset_bottom = 112
	_wb_box.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	add_child(_wb_box)

	var wbv := VBoxContainer.new()
	wbv.add_theme_constant_override("separation", 3)
	_wb_box.add_child(wbv)

	_wb_name = Label.new()
	_wb_name.text = "WORLD BOSS: THE VOID TITAN (LV. 18)"
	_wb_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		_wb_name.add_theme_font_override("font", f_title)
	_wb_name.add_theme_font_size_override("font_size", 15)
	_wb_name.add_theme_color_override("font_color", Color(0.82, 0.56, 1.0))
	wbv.add_child(_wb_name)

	_wb_phase = Label.new()
	_wb_phase.text = "Phase I — Dormant Guardian"
	_wb_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_wb_phase.add_theme_font_override("font", f_body)
	_wb_phase.add_theme_font_size_override("font_size", 12)
	_wb_phase.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	wbv.add_child(_wb_phase)

	_wb_bar = ProgressBar.new()
	_wb_bar.show_percentage = true
	_wb_bar.custom_minimum_size = Vector2(0, 18)
	_wb_bar.add_theme_stylebox_override("fill", EtheriaAuthTheme.make_bar_style(Color(0.55, 0.24, 0.88, 0.96)))
	wbv.add_child(_wb_bar)

	_wb_warn = PanelContainer.new()
	_wb_warn.visible = false
	_wb_warn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_wb_warn.offset_left = -210
	_wb_warn.offset_right = 210
	_wb_warn.offset_top = 124
	_wb_warn.offset_bottom = 164
	var wsb := StyleBoxFlat.new()
	wsb.bg_color = Color(0.18, 0.05, 0.28, 0.92)
	wsb.border_color = Color(0.80, 0.45, 1.0, 0.95)
	wsb.set_border_width_all(2)
	wsb.set_corner_radius_all(6)
	_wb_warn.add_theme_stylebox_override("panel", wsb)
	add_child(_wb_warn)

	_wb_warn_lbl = Label.new()
	_wb_warn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		_wb_warn_lbl.add_theme_font_override("font", f_title)
	_wb_warn_lbl.add_theme_font_size_override("font_size", 14)
	_wb_warn_lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.42))
	_wb_warn.add_child(_wb_warn_lbl)


func update_event(snap: Dictionary) -> void:
	if snap.is_empty():
		_evt_box.visible = false
		return
	_evt_box.visible = true
	_evt_title.text = "PUBLIC EVENT: %s" % str(snap.get("title", "")).to_upper()
	_evt_desc.text = "%s (%s)" % [str(snap.get("location_name", "")), str(snap.get("objective_label", ""))]
	var prog := int(snap.get("progress", 0))
	var goal := maxi(int(snap.get("goal", 1)), 1)
	_evt_bar.max_value = goal
	_evt_bar.value = prog
	var st := str(snap.get("state", "active")).to_upper()
	var plist: Array = snap.get("participants", [])
	_evt_meta.text = "%s • %d/%d • %ds • Participants: %d" % [st, prog, goal, int(snap.get("time_remaining", 0)), plist.size()]


func update_world_boss(bname: String, cur_hp: int, max_hp: int, phase: int) -> void:
	_wb_box.visible = cur_hp > 0
	_wb_name.text = "WORLD BOSS: %s" % bname.to_upper()
	_wb_bar.max_value = maxi(max_hp, 1)
	_wb_bar.value = cur_hp
	var pt := "Phase I — Dormant Guardian"
	if phase == 2:
		pt = "Phase II — Void Awakening"
	elif phase >= 3:
		pt = "Phase III — Cataclysm"
	_wb_phase.text = pt


func show_boss_warning(wt: String, dur: float = 0.8) -> void:
	_wb_warn_lbl.text = wt
	_wb_warn.visible = true
	var tw := create_tween()
	tw.tween_interval(maxf(dur, 0.5))
	tw.tween_callback(func() -> void:
		if is_instance_valid(_wb_warn):
			_wb_warn.visible = false
	)
