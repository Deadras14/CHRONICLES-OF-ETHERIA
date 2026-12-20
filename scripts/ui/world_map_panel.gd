class_name WorldMapPanel
extends Control
## Illustrated Interactive Fantasy World Map of Etheria.
## Supports pan/drag, zoom (0.65x-2.4x), reset view, category filters,
## compact non-overlapping icon markers with hover/click tooltips, player facing,
## legend, and the 10-region progression selector.

const CLASSIC_THEME_PATH := "res://assets/ui/classic_dark_fantasy/Classic Dark Fantasy RPG UI Kit/godot_theme/classic_rpg_theme.tres"
const MARKER_DIR := "res://assets/ui/map_quest_markers/Map-and-Quest-Markers-Free-Sampler/png/no-tile/64px/"
const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

const MARKER_ICONS := {
	"★": "village.png",
	"⚒": "blacksmith.png",
	"◈": "shop.png",
	"✚": "healer.png",
	"⌂": "tavern.png",
	"✦": "waypoint.png",
	"!": "quest-available.png",
	"◎": "compass.png",
	"☠": "dungeon.png",
	"❖": "treasure-spot.png",
	"⚔": "boss.png",
}

const WORLD_MARKERS: Array[Dictionary] = [
	{"id": "save_asteria", "label": "Asteria Sanctuary (Save Point)", "cat": "discovery", "pos": Vector3(0, 0, 0), "color": Color(0.35, 0.85, 1.0), "sym": "✦"},
	{"id": "npc_aurelion", "label": "Grand Elder Aurelion (Village Elder)", "cat": "npc", "pos": Vector3(0, 0, -7.2), "color": Color(0.96, 0.82, 0.36), "sym": "★"},
	{"id": "npc_rhea", "label": "Guard Captain Rhea (Watch)", "cat": "npc", "pos": Vector3(-3.2, 0, 14.5), "color": Color(0.96, 0.82, 0.36), "sym": "★"},
	{"id": "npc_eldrin", "label": "Scholar Eldrin (Historian)", "cat": "npc", "pos": Vector3(6.5, 0, -7.2), "color": Color(0.96, 0.82, 0.36), "sym": "★"},
	{"id": "npc_doran", "label": "Blacksmith Doran (Forge)", "cat": "npc", "pos": Vector3(8.5, 0, 10.2), "color": Color(0.96, 0.82, 0.36), "sym": "⚒"},
	{"id": "npc_pip", "label": "Merchant Pip (Market)", "cat": "npc", "pos": Vector3(7.2, 0, 1.5), "color": Color(0.96, 0.82, 0.36), "sym": "◈"},
	{"id": "npc_lyra", "label": "Alchemist Lyra (Healer)", "cat": "npc", "pos": Vector3(-6.2, 0, 4.2), "color": Color(0.96, 0.82, 0.36), "sym": "✚"},
	{"id": "npc_mara", "label": "Innkeeper Mara (Inn)", "cat": "npc", "pos": Vector3(-9.2, 0, -3.2), "color": Color(0.96, 0.82, 0.36), "sym": "⌂"},
	{"id": "npc_kaelen", "label": "Kaelen, the Veiled Wanderer", "cat": "npc", "pos": Vector3(-11.0, 0, 9.5), "color": Color(0.96, 0.82, 0.36), "sym": "★"},
	{"id": "npc_seraphina", "label": "Teleport Guide Seraphina (Waypoint Travel)", "cat": "npc", "pos": Vector3(4.2, 0, 14.5), "color": Color(0.35, 0.88, 1.0), "sym": "✦"},
	{"id": "portal_meadow", "label": "Travel Gate: Beginner Meadow (Lv. 1-3)", "cat": "activity", "pos": Vector3(-12.5, 0, 17.5), "color": Color(0.35, 0.88, 1.0), "sym": "◎"},
	{"id": "npc_elwen", "label": "Meadow Caretaker Elwen (Beginner Meadow Lv.1-3)", "cat": "npc", "pos": Vector3(-15.5, 0, 21.0), "color": Color(0.45, 0.92, 0.55), "sym": "!"},
	{"id": "npc_bram", "label": "Farmer Bram (Whispering Fields Lv.3-5)", "cat": "npc", "pos": Vector3(19.5, 0, 12.0), "color": Color(0.94, 0.76, 0.42), "sym": "!"},
	{"id": "npc_kael", "label": "Ranger Kael (Forest Outskirts Lv.5-7)", "cat": "npc", "pos": Vector3(-18.5, 0, -9.5), "color": Color(0.42, 0.88, 0.62), "sym": "!"},
	{"id": "npc_thalen", "label": "Forest Guardian Thalen (Ancient Forest Lv.7-10)", "cat": "npc", "pos": Vector3(-10.5, 0, -31.0), "color": Color(0.98, 0.74, 0.32), "sym": "!"},
	{"id": "dung_catacombs", "label": "The Forgotten Catacombs (Lv. 8-10)", "cat": "activity", "pos": Vector3(-22.0, 0, -34.0), "color": Color(0.94, 0.32, 0.42), "sym": "☠"},
	{"id": "lore_core", "label": "Ancient Core Inscription", "cat": "discovery", "pos": Vector3(-6.5, 0, -26.0), "color": Color(0.68, 0.48, 0.98), "sym": "❖"},
	{"id": "elite_warden", "label": "[Elite] Void-Touched Warden", "cat": "activity", "pos": Vector3(-32.0, 0, -24.0), "color": Color(1.0, 0.58, 0.22), "sym": "⚔"},
]

var _panel: PanelContainer
var _player: PlayerController
var _social: SocialManager
var _viewport_clip: Control
var _map_content: Control
var _player_marker: Control
var _player_dir_lbl: Label
var _coords_lbl: Label
var _tooltip_lbl: Label
var _regions_vbox: VBoxContainer
var _event_dot: Button
var _boss_dot: Button
var _marker_nodes: Array[Dictionary] = [] # {btn: Button, cat: String, pos: Vector3, label: String}
var _discovered_landmarks: Dictionary = {}

var _zoom: float = 1.0
var _pan: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _filters: Dictionary = {"player": true, "npc": true, "activity": true, "discovery": true}


func bind_context(player: PlayerController, social: SocialManager = null) -> void:
	_player = player
	_social = social


func _ready() -> void:
	if ResourceLoader.exists(CLASSIC_THEME_PATH):
		theme = load(CLASSIC_THEME_PATH) as Theme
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

	_panel = PanelContainer.new()
	EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(1040, 620), get_viewport_rect().size)
	_panel.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(vbox)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	# Header
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 8)
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "WORLD MAP OF ETHERIA"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	hdr.add_child(title)

	_coords_lbl = Label.new()
	_coords_lbl.text = "Asteria & First Frontier"
	if f_body != null:
		_coords_lbl.add_theme_font_override("font", f_body)
	_coords_lbl.add_theme_font_size_override("font_size", 13)
	_coords_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	hdr.add_child(_coords_lbl)

	var close_btn := Button.new()
	close_btn.text = "CLOSE (M)"
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.custom_minimum_size = Vector2(105, 32)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	# Filter & Zoom Toolbar
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	vbox.add_child(bar)

	for fdef in [
		{"id": "player", "label": "Player"},
		{"id": "npc", "label": "NPCs"},
		{"id": "activity", "label": "Activities"},
		{"id": "discovery", "label": "Discovery"},
	]:
		var fid := str(fdef["id"])
		var cb := CheckBox.new()
		cb.text = str(fdef["label"])
		cb.button_pressed = true
		cb.toggled.connect(func(on: bool) -> void:
			_filters[fid] = on
			_apply_filters()
		)
		bar.add_child(cb)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)

	for zdef in [
		{"label": "ZOOM +", "fn": func() -> void: set_zoom(_zoom + 0.25)},
		{"label": "ZOOM -", "fn": func() -> void: set_zoom(_zoom - 0.25)},
		{"label": "RESET", "fn": func() -> void: reset_view()},
	]:
		var zb := Button.new()
		zb.text = str(zdef["label"])
		zb.custom_minimum_size = Vector2(78, 28)
		EtheriaAuthTheme.style_secondary_button(zb)
		zb.pressed.connect(zdef["fn"])
		bar.add_child(zb)

	vbox.add_child(EtheriaAuthTheme.make_gold_divider())

	# Main Content: Map Canvas + Region Selection Panel
	var hbox := HBoxContainer.new()
	hbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hbox.add_theme_constant_override("separation", 12)
	vbox.add_child(hbox)

	var map_frame := PanelContainer.new()
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(0.05, 0.08, 0.14, 0.98)
	msb.border_color = EtheriaAuthTheme.COL_GOLD_DIM
	msb.set_border_width_all(1)
	msb.set_corner_radius_all(8)
	map_frame.add_theme_stylebox_override("panel", msb)
	hbox.add_child(map_frame)

	_viewport_clip = Control.new()
	_viewport_clip.custom_minimum_size = Vector2(520, 410)
	_viewport_clip.clip_contents = true
	_viewport_clip.gui_input.connect(_on_map_gui_input)
	map_frame.add_child(_viewport_clip)

	_map_content = Control.new()
	_map_content.size = Vector2(520, 410)
	_viewport_clip.add_child(_map_content)

	_build_illustrated_terrain()
	_build_markers()

	# Right: Region Navigation Panel (10 Regions)
	var right_scroll := ScrollContainer.new()
	right_scroll.custom_minimum_size = Vector2(360, 0)
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hbox.add_child(right_scroll)

	_regions_vbox = VBoxContainer.new()
	_regions_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_regions_vbox.add_theme_constant_override("separation", 6)
	right_scroll.add_child(_regions_vbox)

	for ch in StoryCatalog.CHAPTERS:
		var impl := bool(ch.get("implemented", false))
		var card := PanelContainer.new()
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(0.07, 0.11, 0.20, 0.94) if impl else Color(0.045, 0.055, 0.10, 0.65)
		csb.border_color = EtheriaAuthTheme.COL_GOLD if impl else Color(0.3, 0.34, 0.45, 0.35)
		csb.set_border_width_all(1)
		csb.set_corner_radius_all(6)
		csb.set_content_margin_all(8)
		card.add_theme_stylebox_override("panel", csb)
		_regions_vbox.add_child(card)

		var rl := Label.new()
		var state_txt := "PLAYABLE (Lv. %s) • Active Region" % str(ch["bracket"]) if impl else "UNDISCOVERED • COMING LATER (Lv. %s)" % str(ch["bracket"])
		rl.text = "%d. %s\n%s" % [int(ch["chapter"]), str(ch["region"]), state_txt]
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if f_body != null:
			rl.add_theme_font_override("font", f_body)
		rl.add_theme_font_size_override("font_size", 12)
		rl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT if impl else EtheriaAuthTheme.COL_TEXT_MUTED)
		card.add_child(rl)

	# Bottom Tooltip + Legend Bar
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	vbox.add_child(foot)

	_tooltip_lbl = Label.new()
	_tooltip_lbl.text = "Hover or click a map icon for details • Drag to pan, scroll or +/- to zoom."
	_tooltip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_body != null:
		_tooltip_lbl.add_theme_font_override("font", f_body)
	_tooltip_lbl.add_theme_font_size_override("font_size", 12)
	_tooltip_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	foot.add_child(_tooltip_lbl)

	var leg := Label.new()
	leg.text = "Legend: ▲ Player  ★ NPC  ⚒ Forge  ☠ Dungeon  ⚔ Elite/Boss  ✦ Landmark"
	leg.add_theme_font_size_override("font_size", 11)
	leg.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	foot.add_child(leg)


func _build_illustrated_terrain() -> void:
	# Grassland base
	var grass := ColorRect.new()
	grass.color = Color(0.11, 0.21, 0.16, 1.0)
	grass.size = Vector2(520, 410)
	grass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_content.add_child(grass)

	# Forested highlands (West & East)
	for fp in [Rect2(15, 25, 110, 150), Rect2(385, 30, 120, 180), Rect2(20, 260, 120, 130)]:
		var fr := ColorRect.new()
		fr.color = Color(0.08, 0.16, 0.13, 0.85)
		fr.position = fp.position
		fr.size = fp.size
		fr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_map_content.add_child(fr)

	# Northern Frontier River at Z = -42
	var river_y := _world_to_map(Vector3(0, 0, -42)).y
	var river := ColorRect.new()
	river.color = Color(0.14, 0.42, 0.68, 0.92)
	river.position = Vector2(0, river_y - 10)
	river.size = Vector2(520, 22)
	river.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_content.add_child(river)

	# North-South Stone Road (X = 0)
	var road_x := _world_to_map(Vector3(0, 0, 0)).x
	var road := ColorRect.new()
	road.color = Color(0.46, 0.42, 0.34, 0.82)
	road.position = Vector2(road_x - 8, 16)
	road.size = Vector2(16, 375)
	road.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_content.add_child(road)

	# Asteria Town Square Footprint
	var town_tl := _world_to_map(Vector3(-16, 0, -16))
	var town_br := _world_to_map(Vector3(16, 0, 16))
	var town_rect := ColorRect.new()
	town_rect.color = Color(0.62, 0.54, 0.38, 0.48)
	town_rect.position = town_tl
	town_rect.size = town_br - town_tl
	town_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_content.add_child(town_rect)

	var town_lbl := Label.new()
	town_lbl.text = "ASTERIA"
	town_lbl.position = town_tl + Vector2(6, 4)
	town_lbl.add_theme_font_size_override("font_size", 11)
	town_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	_map_content.add_child(town_lbl)


func _build_markers() -> void:
	for mk in WORLD_MARKERS:
		var btn := _create_marker_button(str(mk["sym"]), mk["color"], str(mk["label"]), mk["pos"])
		_map_content.add_child(btn)
		_marker_nodes.append({"btn": btn, "cat": str(mk["cat"]), "pos": mk["pos"], "label": str(mk["label"])})

	_event_dot = _create_marker_button("⚡", Color(0.75, 0.45, 1.0), "Active Public Event", Vector3.ZERO)
	_event_dot.visible = false
	_map_content.add_child(_event_dot)

	_boss_dot = _create_marker_button("♛", Color(1.0, 0.25, 0.35), "World Boss: The Void Titan", Vector3.ZERO)
	_boss_dot.visible = false
	_map_content.add_child(_boss_dot)

	_player_marker = Control.new()
	_player_marker.size = Vector2(20, 20)
	_player_dir_lbl = Label.new()
	_player_dir_lbl.text = "▲"
	_player_dir_lbl.add_theme_font_size_override("font_size", 16)
	_player_dir_lbl.add_theme_color_override("font_color", Color(0.25, 0.95, 1.0))
	_player_marker.add_child(_player_dir_lbl)
	_map_content.add_child(_player_marker)


func _create_marker_button(sym: String, col: Color, full_label: String, wpos: Vector3) -> Button:
	var btn := Button.new()
	var icon_file := str(MARKER_ICONS.get(sym, "map-pin.png"))
	var icon_path := MARKER_DIR + icon_file
	if ResourceLoader.exists(icon_path):
		btn.icon = load(icon_path) as Texture2D
		btn.expand_icon = true
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.text = ""
	else:
		btn.text = sym
	btn.custom_minimum_size = Vector2(26, 26)
	btn.size = Vector2(26, 26)
	btn.position = _world_to_map(wpos) - Vector2(13, 13)
	btn.tooltip_text = full_label
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.16, 0.88)
	sb.border_color = col
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(11)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_color_override("font_color", col)
	btn.add_theme_font_size_override("font_size", 11)
	var lbl_copy := full_label
	var pos_copy := wpos
	btn.mouse_entered.connect(func() -> void: _show_marker_info(lbl_copy, pos_copy))
	btn.pressed.connect(func() -> void: _show_marker_info(lbl_copy, pos_copy))
	return btn


func _show_marker_info(label_text: String, wpos: Vector3) -> void:
	if _tooltip_lbl == null:
		return
	var dist_txt := ""
	if _player != null and is_instance_valid(_player):
		dist_txt = "  •  Distance: %.0fm" % _player.global_position.distance_to(wpos)
	_tooltip_lbl.text = "%s  (%.0f, %.0f)%s" % [label_text, wpos.x, wpos.z, dist_txt]


func _on_map_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_zoom(_zoom + 0.15)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_zoom(_zoom - 0.15)
	elif event is InputEventMouseMotion and _dragging:
		_pan += (event as InputEventMouseMotion).relative
		_apply_transform()


func set_zoom(z: float) -> void:
	_zoom = clampf(z, 0.65, 2.4)
	_apply_transform()


func get_zoom() -> float:
	return _zoom


func get_pan() -> Vector2:
	return _pan


func reset_view() -> void:
	_zoom = 1.0
	_pan = Vector2.ZERO
	_apply_transform()


func _apply_transform() -> void:
	if _map_content == null:
		return
	_map_content.pivot_offset = _map_content.size * 0.5
	_map_content.scale = Vector2(_zoom, _zoom)
	_map_content.position = _pan


func _apply_filters() -> void:
	for mn in _marker_nodes:
		var b: Button = mn["btn"]
		b.visible = bool(_filters.get(str(mn["cat"]), true))
	if _player_marker != null:
		_player_marker.visible = bool(_filters.get("player", true))
	if _event_dot != null and _event_dot.visible:
		_event_dot.visible = bool(_filters.get("activity", true))
	for dl in _discovered_landmarks.values():
		var b: Button = dl["btn"]
		b.visible = bool(_filters.get("discovery", true))


func open_map() -> void:
	if _panel != null:
		EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(1040, 620), get_viewport_rect().size)
	refresh_markers()
	visible = true
	if _panel != null:
		EtheriaAuthTheme.animate_panel_open(_panel)


func refresh_markers() -> void:
	if _player != null and is_instance_valid(_player) and _player_marker != null:
		var p := _player.global_position
		_player_marker.position = _world_to_map(p) - Vector2(10, 10)
		_player_marker.pivot_offset = Vector2(10, 10)
		_player_marker.rotation = -_player.rotation.y
		if _coords_lbl != null:
			_coords_lbl.text = "Asteria & First Frontier • Pos: (%.0f, %.0f)" % [p.x, p.z]


func set_active_event_marker(active: bool, pos: Vector3 = Vector3.ZERO, title: String = "") -> void:
	if _event_dot == null:
		return
	_event_dot.visible = active and bool(_filters.get("activity", true))
	if active:
		_event_dot.position = _world_to_map(pos) - Vector2(11, 11)
		_event_dot.tooltip_text = "Public Event: %s" % title


func set_world_boss_marker(active: bool, pos: Vector3 = Vector3.ZERO) -> void:
	if _boss_dot == null:
		return
	_boss_dot.visible = active and bool(_filters.get("activity", true))
	if active:
		_boss_dot.position = _world_to_map(pos) - Vector2(11, 11)


func discover_landmark(landmark_id: String, label: String, pos: Vector3) -> void:
	if _discovered_landmarks.has(landmark_id) or _map_content == null:
		return
	var btn := _create_marker_button("✦", Color(0.38, 0.94, 0.62), "Discovered: %s" % label, pos)
	_map_content.add_child(btn)
	_discovered_landmarks[landmark_id] = {"label": label, "pos": pos, "btn": btn}


func get_discovered_landmark_count() -> int:
	return _discovered_landmarks.size()


func _world_to_map(pos: Vector3) -> Vector2:
	var nx := clampf((pos.x + 55.0) / 110.0, 0.04, 0.96)
	var nz := clampf((pos.z + 55.0) / 100.0, 0.04, 0.96)
	return Vector2(nx * 520.0, nz * 410.0)
