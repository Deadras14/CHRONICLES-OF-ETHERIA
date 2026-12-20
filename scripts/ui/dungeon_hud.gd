class_name DungeonHud
extends Control

## FIELDWARD-styled Dungeon Tracker & Boss Health Bar overlay.

signal exit_dungeon_requested()

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

var _title_lbl: Label
var _obj_lbl: Label
var _boss_box: PanelContainer
var _boss_name_lbl: Label
var _boss_phase_lbl: Label
var _boss_bar: ProgressBar
var _warn_banner: PanelContainer
var _warn_lbl: Label
var _complete_banner: PanelContainer
var _complete_lbl: Label


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()


func _build_ui() -> void:
	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	# Top-center: Boss Health Bar
	_boss_box = PanelContainer.new()
	_boss_box.visible = false
	_boss_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_box.offset_left = -260
	_boss_box.offset_right = 260
	_boss_box.offset_top = 18
	_boss_box.offset_bottom = 112
	_boss_box.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	add_child(_boss_box)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 3)
	_boss_box.add_child(bv)

	_boss_name_lbl = Label.new()
	_boss_name_lbl.text = "THE CATACOMB WARDEN (IGNIS)"
	_boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		_boss_name_lbl.add_theme_font_override("font", f_title)
	_boss_name_lbl.add_theme_font_size_override("font_size", 15)
	_boss_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.25))
	bv.add_child(_boss_name_lbl)

	_boss_phase_lbl = Label.new()
	_boss_phase_lbl.text = "Phase I — Ancient Guardian"
	_boss_phase_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_boss_phase_lbl.add_theme_font_override("font", f_body)
	_boss_phase_lbl.add_theme_font_size_override("font_size", 12)
	_boss_phase_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	bv.add_child(_boss_phase_lbl)

	_boss_bar = ProgressBar.new()
	_boss_bar.show_percentage = true
	_boss_bar.custom_minimum_size = Vector2(0, 18)
	_boss_bar.add_theme_stylebox_override("fill", EtheriaAuthTheme.make_bar_style(Color(0.84, 0.22, 0.26, 0.96)))
	bv.add_child(_boss_bar)

	# Boss Attack Telegraph Warning Banner
	_warn_banner = PanelContainer.new()
	_warn_banner.visible = false
	_warn_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_warn_banner.offset_left = -210
	_warn_banner.offset_right = 210
	_warn_banner.offset_top = 124
	_warn_banner.offset_bottom = 166
	var wsb := StyleBoxFlat.new()
	wsb.bg_color = Color(0.28, 0.04, 0.06, 0.90)
	wsb.border_color = Color(1.0, 0.35, 0.22, 0.95)
	wsb.set_border_width_all(2)
	wsb.set_corner_radius_all(6)
	_warn_banner.add_theme_stylebox_override("panel", wsb)
	add_child(_warn_banner)

	_warn_lbl = Label.new()
	_warn_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		_warn_lbl.add_theme_font_override("font", f_title)
	_warn_lbl.add_theme_font_size_override("font_size", 14)
	_warn_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.35))
	_warn_banner.add_child(_warn_lbl)

	# Left-side: Dungeon Objectives Tracker
	var tracker := PanelContainer.new()
	tracker.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tracker.offset_left = 18
	tracker.offset_top = 162
	tracker.offset_right = 335
	tracker.offset_bottom = 350
	tracker.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	add_child(tracker)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	tracker.add_child(tv)

	_title_lbl = Label.new()
	_title_lbl.text = "THE FORGOTTEN CATACOMBS (Rec. Lv. 5)"
	if f_title != null:
		_title_lbl.add_theme_font_override("font", f_title)
	_title_lbl.add_theme_font_size_override("font_size", 13)
	_title_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	tv.add_child(_title_lbl)

	_obj_lbl = Label.new()
	if f_body != null:
		_obj_lbl.add_theme_font_override("font", f_body)
	_obj_lbl.add_theme_font_size_override("font_size", 12)
	_obj_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	tv.add_child(_obj_lbl)

	var exit_btn := Button.new()
	exit_btn.text = "EXIT DUNGEON"
	EtheriaAuthTheme.style_secondary_button(exit_btn)
	exit_btn.custom_minimum_size = Vector2(0, 32)
	exit_btn.pressed.connect(func() -> void: exit_dungeon_requested.emit())
	tv.add_child(exit_btn)

	# Completion Banner
	_complete_banner = PanelContainer.new()
	_complete_banner.visible = false
	_complete_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_complete_banner.offset_left = -220
	_complete_banner.offset_right = 220
	_complete_banner.offset_top = 100
	_complete_banner.offset_bottom = 185
	_complete_banner.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	add_child(_complete_banner)

	_complete_lbl = Label.new()
	_complete_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		_complete_lbl.add_theme_font_override("font", f_title)
	_complete_lbl.add_theme_font_size_override("font_size", 16)
	_complete_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	_complete_banner.add_child(_complete_lbl)


func update_instance_state(inst: Dictionary) -> void:
	if inst.is_empty():
		visible = false
		return
	visible = true
	var stg := int(inst.get("stage", 0))
	var boss_dead := bool(inst.get("boss_defeated", false))
	var mems: Array = inst.get("members", [1])
	_obj_lbl.text = (
		"Party Members: %d  •  Instance: %s\n"
		+ "%s 1. Clear Crypt Hall\n"
		+ "%s 2. Clear Bone Gallery\n"
		+ "%s 3. Defeat Elite Skeleton Warden\n"
		+ "%s 4. Slay The Catacomb Warden (Ignis)"
	) % [
		mems.size(), str(inst.get("instance_id", "")),
		"[DONE]" if stg >= 1 else "[ ]",
		"[DONE]" if stg >= 2 else "[ ]",
		"[DONE]" if stg >= 3 else "[ ]",
		"[DONE]" if boss_dead else "[ ]",
	]
	_boss_box.visible = stg >= 3 and not boss_dead


func update_boss_phase(phase: int, phase_title: String) -> void:
	if _boss_phase_lbl != null:
		_boss_phase_lbl.text = phase_title
		_boss_phase_lbl.add_theme_color_override("font_color", Color(0.76, 0.48, 1.0) if phase == 2 else (Color(1.0, 0.30, 0.28) if phase >= 3 else EtheriaAuthTheme.COL_GOLD_BRIGHT))


func show_boss_warning(warning_text: String, duration: float = 0.8) -> void:
	if _warn_banner == null or _warn_lbl == null:
		return
	_warn_lbl.text = warning_text
	_warn_banner.visible = true
	var tw := create_tween()
	tw.tween_interval(maxf(duration, 0.5))
	tw.tween_callback(func() -> void:
		if is_instance_valid(_warn_banner):
			_warn_banner.visible = false
	)


func update_boss_hp(bname: String, cur_hp: int, max_hp: int) -> void:
	_boss_box.visible = cur_hp > 0
	_boss_name_lbl.text = bname.to_upper()
	_boss_bar.max_value = maxi(max_hp, 1)
	_boss_bar.value = cur_hp


func show_completion(rewards: Array[String]) -> void:
	_boss_box.visible = false
	_complete_lbl.text = "DUNGEON CLEARED!\nRewards: %s" % ", ".join(rewards)
	_complete_banner.visible = true
