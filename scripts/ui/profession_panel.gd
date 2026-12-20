class_name ProfessionPanel
extends Control

## FIELDWARD-styled Profession Window showing Mining, Herbalism, Blacksmithing,
## and Alchemy ranks, XP progress bars, descriptions, and unlocked recipes.

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

var _prof: ProfessionManager
var _cards_vbox: VBoxContainer


func bind_manager(pm: ProfessionManager) -> void:
	_prof = pm
	if _prof != null and not _prof.professions_changed.is_connected(refresh):
		_prof.professions_changed.connect(refresh)
	refresh()


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.76)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(860, 560)
	panel.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	panel.add_child(margin)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 12)
	margin.add_child(main_vbox)

	var f_title := EtheriaAuthTheme.font_title()
	var hdr := HBoxContainer.new()
	main_vbox.add_child(hdr)

	var title := Label.new()
	title.text = "PROFESSIONS & GATHERING MASTERY"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "X"
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.custom_minimum_size = Vector2(36, 36)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	main_vbox.add_child(scroll)

	_cards_vbox = VBoxContainer.new()
	_cards_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards_vbox.add_theme_constant_override("separation", 12)
	scroll.add_child(_cards_vbox)


func refresh() -> void:
	if _cards_vbox == null:
		return
	for c in _cards_vbox.get_children():
		c.queue_free()

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	for pid in ["mining", "herbalism", "blacksmithing", "alchemy"]:
		var pdef: Dictionary = ProfessionCatalog.PROFESSIONS[pid]
		var st := _prof.get_profession_state(pid) if _prof != null else {"xp": 0, "rank_index": 0}
		var rank_idx := int(st["rank_index"])
		var xp := int(st["xp"])
		var rank_name := ProfessionCatalog.get_rank_name(rank_idx)
		var next_xp := ProfessionCatalog.get_next_rank_xp(rank_idx)
		var cur_req := int(ProfessionCatalog.RANKS[rank_idx]["required_xp"])

		var card := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.04, 0.06, 0.11, 0.90)
		sb.border_color = EtheriaAuthTheme.COL_GOLD_DIM
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(8)
		sb.set_content_margin_all(14)
		card.add_theme_stylebox_override("panel", sb)
		_cards_vbox.add_child(card)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 14)
		card.add_child(hbox)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(56, 56)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var ipath := str(pdef["icon_path"])
		if ResourceLoader.exists(ipath):
			icon.texture = load(ipath) as Texture2D
		hbox.add_child(icon)

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.add_theme_constant_override("separation", 4)
		hbox.add_child(col)

		var top_row := HBoxContainer.new()
		col.add_child(top_row)

		var name_lbl := Label.new()
		name_lbl.text = "%s  —  %s" % [str(pdef["name"]), rank_name.to_upper()]
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if f_title != null:
			name_lbl.add_theme_font_override("font", f_title)
		name_lbl.add_theme_font_size_override("font_size", 17)
		name_lbl.add_theme_color_override("font_color", pdef.get("color", EtheriaAuthTheme.COL_GOLD_BRIGHT))
		top_row.add_child(name_lbl)

		var xp_lbl := Label.new()
		xp_lbl.text = "MAX RANK" if rank_idx >= ProfessionCatalog.MAX_RANK_INDEX else "XP: %d / %d" % [xp, next_xp]
		if f_body != null:
			xp_lbl.add_theme_font_override("font", f_body)
		xp_lbl.add_theme_font_size_override("font_size", 13)
		xp_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
		top_row.add_child(xp_lbl)

		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 10)
		bar.max_value = 1.0 if rank_idx >= ProfessionCatalog.MAX_RANK_INDEX else float(maxi(next_xp - cur_req, 1))
		bar.value = 1.0 if rank_idx >= ProfessionCatalog.MAX_RANK_INDEX else float(maxi(xp - cur_req, 0))
		col.add_child(bar)

		var desc_lbl := Label.new()
		desc_lbl.text = str(pdef["description"])
		if f_body != null:
			desc_lbl.add_theme_font_override("font", f_body)
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
		col.add_child(desc_lbl)

		# Unlocked recipes / nodes summary
		var unlocked: Array[String] = []
		if pid in ["blacksmithing", "alchemy"]:
			for rec in ProfessionCatalog.get_recipes_for_profession(pid):
				if rank_idx >= int(rec["required_rank"]):
					unlocked.append(str(rec["name"]))
		else:
			for nd in ProfessionCatalog.GATHERING_NODES:
				if str(nd["profession_id"]) == pid and rank_idx >= int(nd["required_rank"]):
					var nm := str(nd["name"])
					if not unlocked.has(nm):
						unlocked.append(nm)

		var unl_lbl := Label.new()
		unl_lbl.text = "Unlocked: %s" % (", ".join(unlocked) if not unlocked.is_empty() else "None")
		unl_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if f_body != null:
			unl_lbl.add_theme_font_override("font", f_body)
		unl_lbl.add_theme_font_size_override("font_size", 12)
		unl_lbl.add_theme_color_override("font_color", Color(0.65, 0.85, 0.98))
		col.add_child(unl_lbl)
