class_name LegendaryAcquisitionModal
extends Control

## Celebratory modal presentation when a player acquires a Legendary item.

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

var _card: PanelContainer
var _icon: TextureRect
var _name_lbl: Label
var _rarity_lbl: Label
var _stats_lbl: Label
var _desc_lbl: Label


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.01, 0.03, 0.84)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(460, 400)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.04, 0.09, 0.97)
	sb.border_color = Color(1.0, 0.82, 0.24, 1.0)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(12)
	sb.shadow_color = Color(1.0, 0.72, 0.15, 0.45)
	sb.shadow_size = 24
	_card.add_theme_stylebox_override("panel", sb)
	center.add_child(_card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	_card.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 12)
	margin.add_child(vbox)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	_rarity_lbl = Label.new()
	_rarity_lbl.text = "LEGENDARY ACQUISITION"
	_rarity_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		_rarity_lbl.add_theme_font_override("font", f_title)
	_rarity_lbl.add_theme_font_size_override("font_size", 18)
	_rarity_lbl.add_theme_color_override("font_color", Color(1.0, 0.85, 0.28))
	vbox.add_child(_rarity_lbl)

	var icon_frame := PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(116, 116)
	icon_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var if_sb := StyleBoxFlat.new()
	if_sb.bg_color = Color(0.10, 0.08, 0.04, 0.95)
	if_sb.border_color = Color(1.0, 0.80, 0.20)
	if_sb.set_border_width_all(2)
	if_sb.set_corner_radius_all(10)
	icon_frame.add_theme_stylebox_override("panel", if_sb)
	vbox.add_child(icon_frame)

	var vfx_box := SubViewportContainer.new()
	vfx_box.stretch = true
	vfx_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_frame.add_child(vfx_box)

	var svp := SubViewport.new()
	svp.own_world_3d = true
	svp.transparent_bg = true
	svp.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	vfx_box.add_child(svp)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 0.35, 2.3)
	cam.fov = 38.0
	svp.add_child(cam)
	LootDropVfx.spawn_world_loot_drop(svp, Vector3.ZERO, "legendary", false, 0.0)

	_icon = TextureRect.new()
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_frame.add_child(_icon)

	_name_lbl = Label.new()
	_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		_name_lbl.add_theme_font_override("font", f_title)
	_name_lbl.add_theme_font_size_override("font_size", 24)
	_name_lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.25))
	vbox.add_child(_name_lbl)

	_desc_lbl = Label.new()
	_desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_desc_lbl.add_theme_font_override("font", f_body)
	_desc_lbl.add_theme_font_size_override("font_size", 13)
	_desc_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	vbox.add_child(_desc_lbl)

	_stats_lbl = Label.new()
	_stats_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_stats_lbl.add_theme_font_override("font", f_body)
	_stats_lbl.add_theme_font_size_override("font_size", 14)
	_stats_lbl.add_theme_color_override("font_color", Color(0.55, 0.95, 0.65))
	vbox.add_child(_stats_lbl)

	var confirm := Button.new()
	confirm.text = "CLAIM LEGENDARY"
	EtheriaAuthTheme.style_primary_button(confirm)
	confirm.custom_minimum_size = Vector2(220, 44)
	confirm.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	confirm.pressed.connect(func() -> void: visible = false)
	vbox.add_child(confirm)


func show_item(item: ItemData, enhancement_level: int = 0) -> void:
	if item == null:
		return
	_name_lbl.text = item.item_name + ((" +%d" % enhancement_level) if enhancement_level > 0 else "")
	_rarity_lbl.text = "%s RELIC ACQUIRED" % ItemCatalog.get_rarity_label(item.rarity).to_upper()
	_desc_lbl.text = item.description
	_icon.texture = load(item.icon_path) as Texture2D if ResourceLoader.exists(item.icon_path) else null

	var eff := EnhancementRules.compute_enhanced_stats(item.stats, enhancement_level)
	var lines: Array[String] = []
	for k in eff.keys():
		lines.append("%s +%d" % [str(k).to_upper(), int(eff[k])])
	_stats_lbl.text = "  •  ".join(lines)

	visible = true
	if _card != null:
		_card.pivot_offset = _card.custom_minimum_size * 0.5
		_card.scale = Vector2(0.86, 0.86)
		_card.modulate = Color(1, 1, 1, 0)
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_card, "modulate", Color.WHITE, 0.22)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx("create")
