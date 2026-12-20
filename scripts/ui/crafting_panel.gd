class_name CraftingPanel
extends Control

## Unified FIELDWARD-styled Crafting Station UI for Blacksmithing (Blacksmith Doran)
## and Alchemy (Alchemist Lyra).

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

var _prof: ProfessionManager
var _inv: InventoryManager
var _station_id: String = "blacksmith"
var _selected_recipe_id: String = ""
var _req_seq: int = 1

var _title_lbl: Label
var _rank_lbl: Label
var _recipe_list: VBoxContainer
var _item_icon: TextureRect
var _item_name_lbl: Label
var _item_meta_lbl: Label
var _mats_lbl: Label
var _craft_btn: Button
var _feedback_lbl: Label


func bind_managers(pm: ProfessionManager, inv: InventoryManager) -> void:
	_prof = pm
	_inv = inv
	if _prof != null and not _prof.professions_changed.is_connected(refresh):
		_prof.professions_changed.connect(refresh)
	if _inv != null and not _inv.inventory_changed.is_connected(refresh):
		_inv.inventory_changed.connect(refresh)
	refresh()


func open_station(station_id: String) -> void:
	_station_id = station_id
	_selected_recipe_id = ""
	visible = true
	refresh()


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(900, 560)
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
	var f_body := EtheriaAuthTheme.font_body()

	var hdr := HBoxContainer.new()
	main_vbox.add_child(hdr)

	_title_lbl = Label.new()
	_title_lbl.text = "BLACKSMITH FORGE"
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_title != null:
		_title_lbl.add_theme_font_override("font", f_title)
	_title_lbl.add_theme_font_size_override("font_size", 22)
	_title_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	hdr.add_child(_title_lbl)

	_rank_lbl = Label.new()
	if f_body != null:
		_rank_lbl.add_theme_font_override("font", f_body)
	_rank_lbl.add_theme_font_size_override("font_size", 14)
	_rank_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	hdr.add_child(_rank_lbl)

	var close_btn := Button.new()
	close_btn.text = "X"
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.custom_minimum_size = Vector2(36, 36)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	main_vbox.add_child(body)

	# Left: Recipe List
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(320, 0)
	left_col.add_theme_constant_override("separation", 8)
	body.add_child(left_col)

	var rec_hdr := Label.new()
	rec_hdr.text = "AVAILABLE RECIPES"
	if f_title != null:
		rec_hdr.add_theme_font_override("font", f_title)
	rec_hdr.add_theme_font_size_override("font_size", 14)
	rec_hdr.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	left_col.add_child(rec_hdr)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left_col.add_child(scroll)

	_recipe_list = VBoxContainer.new()
	_recipe_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_recipe_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_recipe_list)

	# Right: Crafting Workspace
	var right_panel := PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var r_sb := StyleBoxFlat.new()
	r_sb.bg_color = Color(0.04, 0.06, 0.11, 0.90)
	r_sb.border_color = EtheriaAuthTheme.COL_GOLD
	r_sb.set_border_width_all(1)
	r_sb.set_corner_radius_all(8)
	right_panel.add_theme_stylebox_override("panel", r_sb)
	body.add_child(right_panel)

	var r_margin := MarginContainer.new()
	r_margin.add_theme_constant_override("margin_left", 20)
	r_margin.add_theme_constant_override("margin_right", 20)
	r_margin.add_theme_constant_override("margin_top", 18)
	r_margin.add_theme_constant_override("margin_bottom", 18)
	right_panel.add_child(r_margin)

	var r_vbox := VBoxContainer.new()
	r_vbox.add_theme_constant_override("separation", 12)
	r_margin.add_child(r_vbox)

	var item_hdr := HBoxContainer.new()
	item_hdr.add_theme_constant_override("separation", 14)
	r_vbox.add_child(item_hdr)

	var icon_box := PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(72, 72)
	var ib_sb := StyleBoxFlat.new()
	ib_sb.bg_color = Color(0.07, 0.09, 0.16, 1.0)
	ib_sb.border_color = EtheriaAuthTheme.COL_GOLD
	ib_sb.set_border_width_all(2)
	ib_sb.set_corner_radius_all(8)
	icon_box.add_theme_stylebox_override("panel", ib_sb)
	item_hdr.add_child(icon_box)

	_item_icon = TextureRect.new()
	_item_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_item_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_box.add_child(_item_icon)

	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.alignment = BoxContainer.ALIGNMENT_CENTER
	item_hdr.add_child(title_col)

	_item_name_lbl = Label.new()
	if f_title != null:
		_item_name_lbl.add_theme_font_override("font", f_title)
	_item_name_lbl.add_theme_font_size_override("font_size", 20)
	title_col.add_child(_item_name_lbl)

	_item_meta_lbl = Label.new()
	if f_body != null:
		_item_meta_lbl.add_theme_font_override("font", f_body)
	_item_meta_lbl.add_theme_font_size_override("font_size", 13)
	_item_meta_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	title_col.add_child(_item_meta_lbl)

	r_vbox.add_child(HSeparator.new())

	_mats_lbl = Label.new()
	if f_body != null:
		_mats_lbl.add_theme_font_override("font", f_body)
	_mats_lbl.add_theme_font_size_override("font_size", 14)
	_mats_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	r_vbox.add_child(_mats_lbl)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r_vbox.add_child(spacer)

	_craft_btn = Button.new()
	_craft_btn.text = "CRAFT ITEM"
	EtheriaAuthTheme.style_primary_button(_craft_btn)
	_craft_btn.custom_minimum_size = Vector2(0, 44)
	_craft_btn.pressed.connect(_on_craft_pressed)
	r_vbox.add_child(_craft_btn)

	_feedback_lbl = Label.new()
	_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_feedback_lbl.add_theme_font_override("font", f_body)
	_feedback_lbl.add_theme_font_size_override("font_size", 14)
	main_vbox.add_child(_feedback_lbl)


func refresh() -> void:
	if _recipe_list == null:
		return

	var prof_id := "blacksmithing" if _station_id == "blacksmith" else "alchemy"
	_title_lbl.text = "BLACKSMITH DORAN'S FORGE — CRAFTING" if _station_id == "blacksmith" else "ALCHEMIST LYRA'S CAULDRON — ALCHEMY"
	var st := _prof.get_profession_state(prof_id) if _prof != null else {"rank_index": 0, "xp": 0}
	_rank_lbl.text = "%s: %s (XP %d)" % [prof_id.capitalize(), ProfessionCatalog.get_rank_name(int(st["rank_index"])), int(st["xp"])]

	for c in _recipe_list.get_children():
		c.queue_free()

	var recipes := ProfessionCatalog.get_recipes_for_station(_station_id)
	for rec in recipes:
		var rid := str(rec["recipe_id"])
		if _selected_recipe_id.is_empty():
			_selected_recipe_id = rid
		var out_item := ItemCatalog.get_item(str(rec["output_item_id"]))
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.custom_minimum_size = Vector2(0, 36)
		EtheriaAuthTheme.style_secondary_button(btn)
		btn.text = "%s [%s]" % [str(rec["name"]), ProfessionCatalog.get_rank_name(int(rec["required_rank"]))]
		if out_item != null:
			btn.add_theme_color_override("font_color", ItemCatalog.get_rarity_color(out_item.rarity))
		btn.pressed.connect(func() -> void:
			_selected_recipe_id = rid
			_refresh_detail()
		)
		_recipe_list.add_child(btn)

	_refresh_detail()


func _refresh_detail() -> void:
	var rec := ProfessionCatalog.get_recipe(_selected_recipe_id)
	if rec.is_empty():
		_item_icon.texture = null
		_item_name_lbl.text = "Select a Recipe"
		_item_meta_lbl.text = ""
		_mats_lbl.text = ""
		_craft_btn.disabled = true
		return

	var out_item := ItemCatalog.get_item(str(rec["output_item_id"]))
	if out_item != null:
		_item_icon.texture = load(out_item.icon_path) as Texture2D if ResourceLoader.exists(out_item.icon_path) else null
		_item_name_lbl.text = "%s x%d" % [out_item.item_name, int(rec["output_quantity"])]
		_item_name_lbl.add_theme_color_override("font_color", ItemCatalog.get_rarity_color(out_item.rarity))
	else:
		_item_name_lbl.text = str(rec["name"])

	var pid := str(rec["profession_id"])
	var req_rank := int(rec["required_rank"])
	_item_meta_lbl.text = "Requires %s %s  •  +%d Profession XP" % [
		ProfessionCatalog.get_rank_name(req_rank), pid.capitalize(), int(rec["xp_reward"])
	]

	var prof_state := _prof.get_profession_state(pid) if _prof != null else {"rank_index": 0}
	var rank_ok := int(prof_state["rank_index"]) >= req_rank
	var mats_ok := true
	var lines: Array[String] = ["Required Materials:"]
	for m in rec["materials"]:
		var mid := str(m["item_id"])
		var need := int(m["quantity"])
		var have := _inv.get_item_count(mid) if _inv != null else 0
		if have < need:
			mats_ok = false
		var mi := ItemCatalog.get_item(mid)
		lines.append("  • %s: %d / %d%s" % [mi.item_name if mi != null else mid, have, need, " (OK)" if have >= need else " (Missing)"])
	_mats_lbl.text = "\n".join(lines)
	_craft_btn.disabled = not (rank_ok and mats_ok)


func _on_craft_pressed() -> void:
	if _prof == null or _selected_recipe_id.is_empty():
		return
	_req_seq += 1
	var req_id := "craft_%d_%d" % [Time.get_ticks_msec(), _req_seq]
	var res := _prof.craft_recipe(_selected_recipe_id, _station_id, req_id)
	var ok := bool(res.get("ok", false))
	var msg := str(res.get("message", ""))
	if _feedback_lbl != null:
		_feedback_lbl.text = msg
		_feedback_lbl.add_theme_color_override("font_color", Color(0.45, 0.95, 0.55) if ok else Color(1.0, 0.48, 0.42))
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx("create" if ok else "click")
	refresh()
