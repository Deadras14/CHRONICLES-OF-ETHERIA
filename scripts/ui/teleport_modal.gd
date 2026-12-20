class_name TeleportModal
extends Control
## Teleport Guide Seraphina destination selection & confirmation UI.
## Only allows travel to discovered/unlocked implemented playable maps.

signal travel_confirmed(dest_map_id: String)

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

var _list_vbox: VBoxContainer
var _confirm_box: PanelContainer
var _confirm_lbl: Label
var _pending_map_id: String = ""
var _char_level: int = 1
var _discovered_maps: Dictionary = {"asteria": true, "beginner_meadow": true}


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func open_teleport(char_level: int, discovered: Dictionary = {}) -> void:
	_char_level = maxi(char_level, 1)
	for k in discovered.keys():
		_discovered_maps[str(k)] = true
	_refresh_list()
	if _confirm_box != null:
		_confirm_box.visible = false
	visible = true


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 440)
	panel.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)
	var title := Label.new()
	title.text = "TELEPORT GUIDE SERAPHINA — WAYPOINT TRAVEL"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(86, 32)
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 6)
	scroll.add_child(_list_vbox)

	_confirm_box = PanelContainer.new()
	_confirm_box.visible = false
	_confirm_box.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	vbox.add_child(_confirm_box)

	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 10)
	_confirm_box.add_child(ch)

	_confirm_lbl = Label.new()
	_confirm_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_lbl.add_theme_font_size_override("font_size", 13)
	_confirm_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	ch.add_child(_confirm_lbl)

	var yes_btn := Button.new()
	yes_btn.text = "CONFIRM TRAVEL"
	yes_btn.custom_minimum_size = Vector2(140, 34)
	EtheriaAuthTheme.style_primary_button(yes_btn)
	yes_btn.pressed.connect(func() -> void:
		if not _pending_map_id.is_empty():
			visible = false
			travel_confirmed.emit(_pending_map_id)
	)
	ch.add_child(yes_btn)


func _refresh_list() -> void:
	if _list_vbox == null:
		return
	for c in _list_vbox.get_children():
		c.queue_free()
	for mid in ["asteria", "beginner_meadow", "whispering_fields", "forest_outskirts", "ancient_forest", "forgotten_catacombs"]:
		var m := WorldRegionRegistry.get_map(mid)
		var chk := WorldRegionRegistry.can_travel_to(mid, _char_level)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_list_vbox.add_child(row)

		var lbl := Label.new()
		var disc := "Discovered" if _discovered_maps.has(mid) else "Unlocked"
		lbl.text = "%s  •  %s  (%s)" % [str(m["name"]), str(m["rec_level"]), disc]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 13)
		lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY if bool(chk["ok"]) else EtheriaAuthTheme.COL_TEXT_MUTED)
		row.add_child(lbl)

		var tbtn := Button.new()
		tbtn.custom_minimum_size = Vector2(130, 32)
		if bool(chk["ok"]):
			tbtn.text = "TRAVEL"
			EtheriaAuthTheme.style_primary_button(tbtn)
			var dest_id: String = str(mid)
			var dest_name := str(m["name"])
			var rec := str(m["rec_level"])
			tbtn.pressed.connect(func() -> void:
				_pending_map_id = dest_id
				_confirm_lbl.text = "Confirm travel to %s (%s)?" % [dest_name, rec]
				_confirm_box.visible = true
			)
		else:
			tbtn.text = str(chk["reason"])
			tbtn.disabled = true
			EtheriaAuthTheme.style_secondary_button(tbtn)
		row.add_child(tbtn)
