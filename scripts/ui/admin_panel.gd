class_name AdminPanel
extends Control
## Role-gated Developer & Game Master Administrative Panel (F9).
## Never opens for normal 'player' accounts; separates GM tools from Developer-only tools.

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

var _adm: AdminToolsManager
var _inv: InventoryManager
var _stm: SkillTreeManager
var _qm: QuestManager
var _player: PlayerController

var _hdr_lbl: Label
var _info_lbl: Label
var _dev_box: VBoxContainer
var _log_lbl: Label


func bind_context(adm: AdminToolsManager, inv: InventoryManager, stm: SkillTreeManager, qm: QuestManager, player: PlayerController) -> void:
	_adm = adm
	_inv = inv
	_stm = stm
	_qm = qm
	_player = player
	refresh()


func open_panel() -> void:
	if _adm == null or not _adm.has_permission("inspect_player"):
		visible = false
		return
	refresh()
	visible = true


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 480)
	panel.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	_hdr_lbl = Label.new()
	_hdr_lbl.text = "ADMINISTRATION CONSOLE"
	_hdr_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hdr_lbl.add_theme_font_size_override("font_size", 18)
	_hdr_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	hdr.add_child(_hdr_lbl)

	var close_btn := Button.new()
	close_btn.text = "CLOSE (F9)"
	close_btn.custom_minimum_size = Vector2(100, 32)
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	_info_lbl = Label.new()
	_info_lbl.add_theme_font_size_override("font_size", 13)
	_info_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	vbox.add_child(_info_lbl)

	var gm_hdr := Label.new()
	gm_hdr.text = "GAME MASTER & SUPPORT TOOLS"
	gm_hdr.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	vbox.add_child(gm_hdr)

	var gm_row := HBoxContainer.new()
	gm_row.add_theme_constant_override("separation", 8)
	vbox.add_child(gm_row)

	var gear_btn := Button.new()
	gear_btn.text = "GRANT +10 LEGENDARY GEAR"
	EtheriaAuthTheme.style_primary_button(gear_btn)
	gear_btn.pressed.connect(func() -> void:
		if _adm != null and _player != null:
			_adm.apply_test_loadout(_inv, _player.get_character_class())
			refresh()
	)
	gm_row.add_child(gear_btn)

	var skill_btn := Button.new()
	skill_btn.text = "MAX CLASS SKILLS"
	EtheriaAuthTheme.style_primary_button(skill_btn)
	skill_btn.pressed.connect(func() -> void:
		if _adm != null:
			_adm.apply_max_skills(_stm)
			refresh()
	)
	gm_row.add_child(skill_btn)

	_dev_box = VBoxContainer.new()
	_dev_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_dev_box)

	var dev_hdr := Label.new()
	dev_hdr.text = "DEVELOPER DIAGNOSTICS & AUDIT (DEVELOPER ONLY)"
	dev_hdr.add_theme_color_override("font_color", Color(0.95, 0.55, 0.35))
	_dev_box.add_child(dev_hdr)

	_log_lbl = Label.new()
	_log_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_lbl.add_theme_font_size_override("font_size", 12)
	_log_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	_dev_box.add_child(_log_lbl)


func refresh() -> void:
	if _adm == null or _hdr_lbl == null:
		return
	var r := _adm.get_role().to_upper()
	_hdr_lbl.text = "%s CONSOLE" % r
	var lv := _qm.get_level() if _qm != null else 1
	var cls := _player.get_character_class().capitalize() if _player != null else "Warrior"
	_info_lbl.text = "Role: %s  •  Class: %s  •  Level: %d  •  SP: %d" % [r, cls, lv, _stm.get_unspent_points() if _stm != null else 0]
	var is_dev := _adm.has_permission("view_audit_logs")
	_dev_box.visible = is_dev
	if is_dev:
		var entries := _adm.get_audit_entries()
		_log_lbl.text = "Audit Entries: %d  |  FPS: %d  |  Active Nodes: %d" % [entries.size(), Engine.get_frames_per_second(), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)]
