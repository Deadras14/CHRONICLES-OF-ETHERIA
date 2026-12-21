class_name SkillSlotButton
extends PanelContainer

## Reusable FIELDWARD skill hotbar slot displaying a dominant 256x256 icon,
## skill name, keybind badge, dynamic cooldown sweep overlay & countdown,
## activation highlight flash, and hover tooltip integration.

signal slot_pressed(skill_id: String)
signal slot_hovered(skill: SkillData, slot: Control)
signal slot_unhovered()


var skill: SkillData
var slot_key: String = ""

var _btn: Button
var _icon_rect: TextureRect
var _cd_overlay: ColorRect
var _cd_label: Label
var _key_label: Label
var _name_label: Label
var _flash_rect: ColorRect
var _is_on_cooldown: bool = false


func setup(p_skill: SkillData, p_key_label: String = "", compact: bool = false, circular: bool = false) -> void:
	skill = p_skill
	slot_key = p_key_label
	_build_ui(compact, circular)


func _build_ui(compact: bool, circular: bool = false) -> void:
	for c in get_children():
		c.queue_free()

	custom_minimum_size = Vector2(68, 68) if circular else (Vector2(236, 56) if compact else Vector2(196, 70))
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.075, 0.14, 0.88)
	sb.border_color = EtheriaAuthTheme.COL_GOLD_DIM
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(34 if circular else 8)
	sb.set_content_margin_all(4 if circular else 6)
	add_theme_stylebox_override("panel", sb)

	var hbox: BoxContainer = VBoxContainer.new() if circular else HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER if circular else BoxContainer.ALIGNMENT_BEGIN
	hbox.add_theme_constant_override("separation", 0 if circular else 8)
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hbox)

	# Dominant square icon box with cooldown overlay & keybind badge
	var icon_sz := 52 if circular else (44 if compact else 56)
	var icon_box := Control.new()
	icon_box.custom_minimum_size = Vector2(icon_sz, icon_sz)
	icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(icon_box)

	_icon_rect = TextureRect.new()
	_icon_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if skill != null and not skill.icon_path.is_empty() and ResourceLoader.exists(skill.icon_path):
		_icon_rect.texture = load(skill.icon_path) as Texture2D
	icon_box.add_child(_icon_rect)

	_cd_overlay = ColorRect.new()
	_cd_overlay.color = Color(0.02, 0.03, 0.06, 0.76)
	_cd_overlay.anchor_left = 0.0
	_cd_overlay.anchor_right = 1.0
	_cd_overlay.anchor_bottom = 1.0
	_cd_overlay.anchor_top = 1.0
	_cd_overlay.visible = false
	_cd_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_box.add_child(_cd_overlay)

	_cd_label = Label.new()
	_cd_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cd_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cd_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cd_label.visible = false
	_cd_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cd_label.add_theme_font_size_override("font_size", 14)
	_cd_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	_cd_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_cd_label.add_theme_constant_override("outline_size", 3)
	icon_box.add_child(_cd_label)

	if not slot_key.is_empty():
		_key_label = Label.new()
		_key_label.text = slot_key
		_key_label.position = Vector2(2, 1)
		_key_label.add_theme_font_size_override("font_size", 10)
		_key_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
		_key_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_key_label.add_theme_constant_override("outline_size", 3)
		_key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_box.add_child(_key_label)

	if skill != null and skill.mana_cost > 0:
		var mana_lbl := Label.new()
		mana_lbl.text = "%d" % skill.mana_cost
		mana_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		mana_lbl.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		mana_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
		mana_lbl.add_theme_font_size_override("font_size", 9)
		mana_lbl.add_theme_color_override("font_color", Color(0.42, 0.84, 1.0))
		mana_lbl.add_theme_color_override("font_outline_color", Color.BLACK)
		mana_lbl.add_theme_constant_override("outline_size", 3)
		mana_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_box.add_child(mana_lbl)

	# Skill Name + Ready/Cooldown sublabel (hidden in minimalist circular hotbar mode)
	var txt_col := VBoxContainer.new()
	txt_col.visible = true
	txt_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	txt_col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	txt_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_child(txt_col)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	_name_label = Label.new()
	_name_label.text = skill.skill_name if skill != null else "Skill"
	_name_label.clip_text = true
	_name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if f_title != null:
		_name_label.add_theme_font_override("font", f_title)
	_name_label.add_theme_font_size_override("font_size", 8 if circular else 12)
	_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if circular else HORIZONTAL_ALIGNMENT_LEFT
	_name_label.text = skill.skill_name if skill != null else "Skill"
	_name_label.clip_text = true
	_name_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	txt_col.add_child(_name_label)

	var sub := Label.new()
	sub.name = "StateLabel"
	sub.text = "Ready"
	sub.visible = not circular
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if f_body != null:
		sub.add_theme_font_override("font", f_body)
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	txt_col.add_child(sub)

	_flash_rect = ColorRect.new()
	_flash_rect.color = Color(1.0, 0.88, 0.42, 0.0)
	_flash_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash_rect)

	_btn = Button.new()
	_btn.flat = true
	_btn.set_anchors_preset(Control.PRESET_FULL_RECT)
	_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_btn.pressed.connect(func() -> void:
		if skill != null and not _is_on_cooldown:
			play_activation_flash()
			slot_pressed.emit(skill.skill_id)
	)
	_btn.mouse_entered.connect(func() -> void:
		if skill != null:
			slot_hovered.emit(skill, self)
	)
	_btn.mouse_exited.connect(func() -> void:
		slot_unhovered.emit()
	)
	add_child(_btn)


func set_cooldown(remaining: float, total: float) -> void:
	if remaining > 0.05 and total > 0.0:
		_is_on_cooldown = true
		var ratio := clampf(remaining / total, 0.0, 1.0)
		_cd_overlay.visible = true
		_cd_overlay.anchor_top = 1.0 - ratio
		_cd_label.visible = true
		_cd_label.text = "%.1f" % remaining
		_icon_rect.modulate = Color(0.55, 0.55, 0.60, 1.0)
		if _btn != null:
			_btn.disabled = true
	else:
		_is_on_cooldown = false
		_cd_overlay.visible = false
		_cd_label.visible = false
		_icon_rect.modulate = Color.WHITE
		if _btn != null:
			_btn.disabled = false


func play_activation_flash() -> void:
	if _flash_rect == null:
		return
	_flash_rect.color.a = 0.42
	var tw := create_tween()
	tw.tween_property(_flash_rect, "color:a", 0.0, 0.25)
