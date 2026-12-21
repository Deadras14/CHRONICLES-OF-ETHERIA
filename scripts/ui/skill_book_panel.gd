class_name SkillBookPanel
extends Control
## FIELDWARD-styled Skill & Ability Window displaying class skill icons,
## mana costs, cooldowns, required levels, and actual SkillData effects.


var _panel: PanelContainer
var _skill_ctrl: SkillController
var _player_level: int = 1
var _list_vbox: VBoxContainer
var _det_icon: TextureRect
var _det_name: Label
var _det_meta: Label
var _det_desc: Label


func bind_controller(sc: SkillController, player_level: int = 1) -> void:
	_skill_ctrl = sc
	_player_level = player_level
	refresh()


func set_player_level(lv: int) -> void:
	_player_level = lv
	refresh()


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.74)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_panel = PanelContainer.new()
	EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(780, 500), get_viewport_rect().size)
	_panel.add_theme_stylebox_override("panel", KenneyUIBridge.make_iron_panel_style())
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	_panel.add_child(vbox)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "SKILLS & ABILITIES"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE (V)"
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.custom_minimum_size = Vector2(105, 34)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	vbox.add_child(EtheriaAuthTheme.make_gold_divider())

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	vbox.add_child(cols)

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_vbox)

	var det := PanelContainer.new()
	det.custom_minimum_size = Vector2(260, 0)
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.05, 0.07, 0.14, 0.90)
	dsb.border_color = EtheriaAuthTheme.COL_GOLD_DIM
	dsb.set_border_width_all(1)
	dsb.set_corner_radius_all(6)
	dsb.set_content_margin_all(12)
	det.add_theme_stylebox_override("panel", dsb)
	cols.add_child(det)

	var dvbox := VBoxContainer.new()
	dvbox.add_theme_constant_override("separation", 8)
	det.add_child(dvbox)

	_det_icon = TextureRect.new()
	_det_icon.custom_minimum_size = Vector2(76, 76)
	_det_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_det_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_det_icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	dvbox.add_child(_det_icon)

	_det_name = Label.new()
	_det_name.text = "Select a Skill"
	_det_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		_det_name.add_theme_font_override("font", f_title)
	_det_name.add_theme_font_size_override("font_size", 15)
	_det_name.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	dvbox.add_child(_det_name)

	_det_meta = Label.new()
	_det_meta.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_det_meta.add_theme_font_override("font", f_body)
	_det_meta.add_theme_font_size_override("font_size", 12)
	_det_meta.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	dvbox.add_child(_det_meta)

	_det_desc = Label.new()
	_det_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_det_desc.add_theme_font_override("font", f_body)
	_det_desc.add_theme_font_size_override("font_size", 13)
	_det_desc.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	dvbox.add_child(_det_desc)


func open_panel() -> void:
	if _panel != null:
		EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(780, 500), get_viewport_rect().size)
	refresh()
	visible = true
	if _panel != null:
		EtheriaAuthTheme.animate_panel_open(_panel)


func refresh() -> void:
	if _list_vbox == null or _skill_ctrl == null:
		return
	for c in _list_vbox.get_children():
		c.queue_free()
	var skills: Array[SkillData] = []
	if _skill_ctrl._stm != null:
		skills = SkillTreeCatalog.get_tree_for_class(_skill_ctrl._class_id)
	else:
		skills = _skill_ctrl.get_skills()
	var active_idx := 0
	for i in range(skills.size()):
		var sk: SkillData = skills[i]
		var card := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.06, 0.08, 0.14, 0.90) if sk.is_passive else Color(0.07, 0.09, 0.16, 0.90)
		sb.border_color = Color(0.45, 0.72, 0.95, 0.7) if sk.is_passive else EtheriaAuthTheme.COL_GOLD_DIM
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		sb.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", sb)
		_list_vbox.add_child(card)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		card.add_child(row)

		var ico := TextureRect.new()
		ico.custom_minimum_size = Vector2(56, 56)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		if not sk.icon_path.is_empty() and ResourceLoader.exists(sk.icon_path):
			ico.texture = load(sk.icon_path) as Texture2D
		row.add_child(ico)

		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)

		var nl := Label.new()
		if sk.is_passive:
			nl.text = "[PASSIVE] %s  (Always Active)" % sk.skill_name
			nl.add_theme_color_override("font_color", Color(0.55, 0.85, 1.0))
		else:
			active_idx += 1
			nl.text = "[%d] %s  (Rank %d)" % [active_idx, sk.skill_name, maxi(1, floori(float(_player_level) / 5.0) + 1)]
			nl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
		nl.add_theme_font_size_override("font_size", 14)
		info.add_child(nl)

		var ml := Label.new()
		if sk.is_passive:
			ml.text = "Passive Bonus: +%d %s/Rank  •  Cannot be equipped to hotbar" % [sk.passive_bonus_per_rank, sk.passive_stat.replace("_", " ").capitalize()]
			ml.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
		else:
			ml.text = "Active  •  Mana: %d  •  Cooldown: %.1fs  •  %s" % [sk.mana_cost, sk.cooldown, sk.targeting_type.replace("_", " ").capitalize()]
			ml.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
		ml.add_theme_font_size_override("font_size", 12)
		info.add_child(ml)

		var sel_btn := Button.new()
		sel_btn.text = "INSPECT"
		EtheriaAuthTheme.style_secondary_button(sel_btn)
		sel_btn.custom_minimum_size = Vector2(88, 32)
		var skill_ref := sk
		sel_btn.pressed.connect(func() -> void: _show_detail(skill_ref))
		row.add_child(sel_btn)

	if not skills.is_empty():
		_show_detail(skills[0])


func _show_detail(sk: SkillData) -> void:
	if sk == null:
		return
	if not sk.icon_path.is_empty() and ResourceLoader.exists(sk.icon_path):
		_det_icon.texture = load(sk.icon_path) as Texture2D
	_det_name.text = sk.skill_name
	var parts: Array[String] = [
		"Mana Cost: %d" % sk.mana_cost,
		"Cooldown: %.1fs" % sk.cooldown,
		"Type: %s" % sk.kind.capitalize(),
	]
	if sk.damage > 0:
		parts.append("Base Damage: %d" % sk.damage)
	if sk.heal_amount > 0:
		parts.append("Base Heal: +%d HP" % sk.heal_amount)
	if sk.buff_duration > 0.0:
		parts.append("Duration: %.1fs" % sk.buff_duration)
	if sk.range_dist > 0.0:
		parts.append("Range: %.1fm" % sk.range_dist)
	_det_meta.text = "\n".join(parts)
	_det_desc.text = sk.description
