class_name SkillTooltipPanel
extends PanelContainer

## Rich FIELDWARD-styled skill tooltip showing icon, name, type,
## cooldown, real damage/heal values (only when > 0), and description.

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

var _icon: TextureRect
var _name_lbl: Label
var _type_lbl: Label
var _stats_lbl: Label
var _desc_lbl: Label


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(280, 0)
	z_index = 40
	add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vbox)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(hdr)

	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(44, 44)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(_icon)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(title_col)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	_name_lbl = Label.new()
	if f_title != null:
		_name_lbl.add_theme_font_override("font", f_title)
	_name_lbl.add_theme_font_size_override("font_size", 14)
	_name_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	title_col.add_child(_name_lbl)

	_type_lbl = Label.new()
	if f_body != null:
		_type_lbl.add_theme_font_override("font", f_body)
	_type_lbl.add_theme_font_size_override("font_size", 12)
	_type_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	title_col.add_child(_type_lbl)

	_stats_lbl = Label.new()
	if f_body != null:
		_stats_lbl.add_theme_font_override("font", f_body)
	_stats_lbl.add_theme_font_size_override("font_size", 12)
	_stats_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	vbox.add_child(_stats_lbl)

	_desc_lbl = Label.new()
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_desc_lbl.add_theme_font_override("font", f_body)
	_desc_lbl.add_theme_font_size_override("font_size", 12)
	_desc_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	vbox.add_child(_desc_lbl)


func show_for_skill(skill: SkillData, anchor_control: Control) -> void:
	if skill == null:
		return
	if not skill.icon_path.is_empty() and ResourceLoader.exists(skill.icon_path):
		_icon.texture = load(skill.icon_path) as Texture2D
	_name_lbl.text = skill.skill_name
	_type_lbl.text = "%s  •  Cooldown: %.1fs" % [skill.targeting_type.replace("_", " ").capitalize(), skill.cooldown]

	var stat_parts: Array[String] = []
	stat_parts.append("Mana: %d" % skill.mana_cost)
	if skill.damage > 0:
		stat_parts.append("Damage: %d" % skill.damage)
	if skill.heal_amount > 0:
		stat_parts.append("Heal: +%d HP" % skill.heal_amount)
	if skill.buff_duration > 0.0:
		stat_parts.append("Duration: %.1fs" % skill.buff_duration)
	if skill.range_dist > 0.0 and skill.targeting_type != "self":
		stat_parts.append("Range: %.1fm" % skill.range_dist)
	_stats_lbl.text = "  •  ".join(stat_parts)
	_stats_lbl.visible = not stat_parts.is_empty()
	_desc_lbl.text = skill.description

	visible = true
	if anchor_control != null:
		var rect := anchor_control.get_global_rect()
		var vp := get_viewport_rect().size
		var tx := clampf(rect.position.x, 12.0, vp.x - size.x - 12.0)
		var ty := rect.position.y - size.y - 10.0
		if ty < 12.0:
			ty = rect.end.y + 10.0
		global_position = Vector2(tx, ty)


func hide_tooltip() -> void:
	visible = false
