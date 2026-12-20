class_name DungeonHud
extends Control

## FIELDWARD-styled Dungeon Tracker & Boss Health Bar overlay.

signal exit_dungeon_requested()

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

var _title_lbl: Label
var _obj_lbl: Label
var _boss_box: PanelContainer
var _boss_name_lbl: Label
var _boss_bar: ProgressBar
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
	_boss_box.offset_left = -240
	_boss_box.offset_right = 240
	_boss_box.offset_top = 18
	_boss_box.offset_bottom = 86
	_boss_box.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	add_child(_boss_box)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	_boss_box.add_child(bv)

	_boss_name_lbl = Label.new()
	_boss_name_lbl.text = "IGNIS, THE CATACOMB WYRM"
	_boss_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		_boss_name_lbl.add_theme_font_override("font", f_title)
	_boss_name_lbl.add_theme_font_size_override("font_size", 15)
	_boss_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.42, 0.25))
	bv.add_child(_boss_name_lbl)

	_boss_bar = ProgressBar.new()
	_boss_bar.show_percentage = true
	_boss_bar.custom_minimum_size = Vector2(0, 18)
	bv.add_child(_boss_bar)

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
	_obj_lbl.text = (
		"%s 1. Clear Crypt Hall\n"
		+ "%s 2. Clear Bone Gallery\n"
		+ "%s 3. Defeat Elite Skeleton Warden\n"
		+ "%s 4. Slay Ignis, the Catacomb Wyrm"
	) % [
		"[DONE]" if stg >= 1 else "[ ]",
		"[DONE]" if stg >= 2 else "[ ]",
		"[DONE]" if stg >= 3 else "[ ]",
		"[DONE]" if boss_dead else "[ ]",
	]
	_boss_box.visible = stg >= 3 and not boss_dead


func update_boss_hp(bname: String, cur_hp: int, max_hp: int) -> void:
	_boss_box.visible = cur_hp > 0
	_boss_name_lbl.text = bname.to_upper()
	_boss_bar.max_value = maxi(max_hp, 1)
	_boss_bar.value = cur_hp


func show_completion(rewards: Array[String]) -> void:
	_boss_box.visible = false
	_complete_lbl.text = "DUNGEON CLEARED!\nRewards: %s" % ", ".join(rewards)
	_complete_banner.visible = true
