class_name WorldMapPanel
extends Control
## Illustrated Interactive Fantasy World Map of Etheria.
## Supports pan/drag, zoom (0.65x-2.4x), reset view, category filters,
## compact non-overlapping icon markers with hover/click tooltips, player facing,
## legend, and the 10-region progression selector.

# Unified Kenney UI Pack 2.0 Dark-Fantasy Theme (replaces legacy Classic Dark Fantasy theme)
const MARKER_DIR := "res://assets/ui/map_quest_markers/Map-and-Quest-Markers-Free-Sampler/png/no-tile/64px/"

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

signal navigate_requested(target_pos: Vector3, label: String)

var _panel: PanelContainer
var _map_body: BoxContainer
var _legend_lbl: Label
var _region_column: VBoxContainer
var _player: PlayerController
var _social: SocialManager
var _nav: QuestAutoNavigator
var _qm: QuestManager
var _viewport_clip: Control
var _map_content: Control
var _fog_rect: TextureRect
var _player_marker: Control
var _nav_route_line: Line2D
var _quest_dest_marker: Button
var _coords_lbl: Label
var _tooltip_lbl: Label
var _nav_button: Button
var _regions_vbox: VBoxContainer
var _region_detail_lbl: Label
var _selected_region_id: String = "first_frontier"
var _selected_marker_pos: Vector3 = Vector3.ZERO
var _selected_marker_label: String = ""
var _has_selected_marker: bool = false
var _event_dot: Button
var _boss_dot: Button
var _marker_nodes: Array[Dictionary] = [] # {btn: Button, cat: String, pos: Vector3, label: String}
var _discovered_landmarks: Dictionary = {}
var _explored_points: Array[Vector3] = []

const WORLD_MIN_X := -55.0
const WORLD_MAX_X := 55.0
const WORLD_MIN_Z := -55.0
const WORLD_MAX_Z := 45.0
const MAP_W := 520.0
const MAP_H := 410.0
const MIN_ZOOM := 0.5
const MAX_ZOOM := 3.0

var _zoom: float = 1.0
var _pan: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _drag_start_pos: Vector2 = Vector2.ZERO
var _drag_moved: bool = false
var _zoom_lbl: Label
var _cancel_nav_btn: Button
var _show_path: bool = true
var _keep_open_on_click: bool = false
var _touch_points: Dictionary = {}
var _prev_pinch_dist: float = 0.0
var _filters: Dictionary = {"player": true, "npc": true, "activity": true, "discovery": true}


func bind_context(player: PlayerController, social: SocialManager = null) -> void:
	_player = player
	_social = social


func bind_navigator(nav: QuestAutoNavigator, qm: QuestManager = null) -> void:
	_nav = nav
	if qm != null:
		_qm = qm
	if _nav != null:
		if not _nav.path_updated.is_connected(_on_nav_path_updated):
			_nav.path_updated.connect(_on_nav_path_updated)
		if not _nav.state_changed.is_connected(_on_nav_state_changed):
			_nav.state_changed.connect(_on_nav_state_changed)
		if not navigate_requested.is_connected(_on_map_navigate_requested):
			navigate_requested.connect(_on_map_navigate_requested)
	refresh_markers()


func _on_map_navigate_requested(target_pos: Vector3, label: String) -> void:
	if _nav != null:
		_nav.navigate_to_position(target_pos, label)


func _on_nav_state_changed(_st: int, _txt: String, _dest: Dictionary) -> void:
	refresh_markers()


func _on_nav_path_updated(points: PackedVector3Array, _dest_pos: Vector3) -> void:
	if _nav_route_line == null:
		return
	_nav_route_line.clear_points()
	if points.size() < 2 or _nav == null or _nav.get_state() != QuestAutoNavigator.NavState.NAVIGATING:
		_nav_route_line.visible = false
		return
	for pt in points:
		_nav_route_line.add_point(_world_to_map(pt))
	_nav_route_line.visible = _show_path


func _ready() -> void:
	KenneyUIBridge.apply_theme(self)
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_refresh_responsive_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and is_node_ready():
		call_deferred("_refresh_responsive_layout")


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
	_panel.add_theme_stylebox_override("panel", KenneyUIBridge.make_iron_panel_style())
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
	close_btn.text = ""
	close_btn.icon = load(KenneyUIBridge.CLASSIC_UI_DIR + "controls_widgets/glyph_close.png") as Texture2D
	close_btn.tooltip_text = "Close map (M)"
	close_btn.custom_minimum_size = Vector2(40, 36)
	KenneyUIBridge.style_button(close_btn, "danger")
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	# Filter & Zoom Toolbar
	var toolbar_scroll := ScrollContainer.new()
	toolbar_scroll.custom_minimum_size.y = 38
	toolbar_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	toolbar_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(toolbar_scroll)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	toolbar_scroll.add_child(bar)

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

	var path_cb := CheckBox.new()
	path_cb.text = "Path"
	path_cb.button_pressed = true
	path_cb.toggled.connect(func(on: bool) -> void:
		_show_path = on
		if _nav_route_line != null:
			_nav_route_line.visible = on and _nav != null and _nav.get_state() == QuestAutoNavigator.NavState.NAVIGATING
	)
	bar.add_child(path_cb)

	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp)

	_zoom_lbl = Label.new()
	_zoom_lbl.text = "1.00x"
	_zoom_lbl.add_theme_font_size_override("font_size", 12)
	_zoom_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	bar.add_child(_zoom_lbl)

	for zdef in [
		{"icon": "glyph_plus.png", "tip": "Zoom in", "fn": func() -> void: set_zoom(_zoom + 0.25)},
		{"icon": "glyph_minus.png", "tip": "Zoom out", "fn": func() -> void: set_zoom(_zoom - 0.25)},
		{"icon": "glyph_info.png", "tip": "Reset map view", "fn": func() -> void: reset_view()},
	]:
		var zb := Button.new()
		zb.text = ""
		zb.icon = load(KenneyUIBridge.CLASSIC_UI_DIR + "controls_widgets/" + str(zdef["icon"])) as Texture2D
		zb.tooltip_text = str(zdef["tip"])
		zb.custom_minimum_size = Vector2(38, 34)
		KenneyUIBridge.style_button(zb, "default")
		zb.pressed.connect(zdef["fn"])
		bar.add_child(zb)

	_cancel_nav_btn = Button.new()
	_cancel_nav_btn.text = "STOP NAV"
	_cancel_nav_btn.custom_minimum_size = Vector2(82, 28)
	EtheriaAuthTheme.style_secondary_button(_cancel_nav_btn)
	_cancel_nav_btn.pressed.connect(func() -> void:
		if _nav != null:
			_nav.cancel_navigation("Cancelled from World Map")
		refresh_markers()
	)
	bar.add_child(_cancel_nav_btn)

	vbox.add_child(EtheriaAuthTheme.make_gold_divider())

	# Main Content: Map Canvas + Region Selection Panel
	_map_body = HBoxContainer.new()
	_map_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_body.add_theme_constant_override("separation", 12)
	vbox.add_child(_map_body)

	var map_frame := PanelContainer.new()
	map_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var msb := StyleBoxFlat.new()
	msb.bg_color = Color(0.05, 0.08, 0.14, 0.98)
	msb.border_color = EtheriaAuthTheme.COL_GOLD_DIM
	msb.set_border_width_all(1)
	msb.set_corner_radius_all(8)
	map_frame.add_theme_stylebox_override("panel", msb)
	_map_body.add_child(map_frame)

	_viewport_clip = Control.new()
	_viewport_clip.custom_minimum_size = Vector2(0, 0)
	_viewport_clip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_viewport_clip.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_viewport_clip.clip_contents = true
	_viewport_clip.gui_input.connect(_on_map_gui_input)
	map_frame.add_child(_viewport_clip)

	_map_content = Control.new()
	_map_content.size = Vector2(520, 410)
	_viewport_clip.add_child(_map_content)

	_build_illustrated_terrain()
	_build_markers()

	# Right: 10-Region World Registry + Selected Region Details
	_region_column = VBoxContainer.new()
	_region_column.custom_minimum_size = Vector2(260, 0)
	_region_column.add_theme_constant_override("separation", 6)
	_map_body.add_child(_region_column)

	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_region_column.add_child(right_scroll)

	_regions_vbox = VBoxContainer.new()
	_regions_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_regions_vbox.add_theme_constant_override("separation", 5)
	right_scroll.add_child(_regions_vbox)

	for rid: String in WorldRegionRegistry.list_region_ids():
		var reg := WorldRegionRegistry.get_region(rid)
		var impl := bool(reg.get("playable", false))
		var card := PanelContainer.new()
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(0.07, 0.11, 0.20, 0.94) if impl else Color(0.045, 0.055, 0.10, 0.65)
		csb.border_color = EtheriaAuthTheme.COL_GOLD if impl else Color(0.3, 0.34, 0.45, 0.35)
		csb.set_border_width_all(1)
		csb.set_corner_radius_all(6)
		csb.set_content_margin_all(7)
		card.add_theme_stylebox_override("panel", csb)
		var rid_copy := rid
		card.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton:
				var mb := ev as InputEventMouseButton
				if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
					_select_region(rid_copy)
		)
		_regions_vbox.add_child(card)

		var rl := Label.new()
		var st_str := "PLAYABLE (Lv. %s)" % str(reg.get("recommended_level", "1-10")) if impl else "%s (Lv. %s)" % [str(reg.get("status", "LOCKED")), str(reg.get("recommended_level", ""))]
		rl.text = "%d. %s\n%s" % [int(reg.get("number", 1)), str(reg.get("display_name", rid)), st_str]
		rl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if f_body != null:
			rl.add_theme_font_override("font", f_body)
		rl.add_theme_font_size_override("font_size", 12)
		rl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT if impl else EtheriaAuthTheme.COL_TEXT_MUTED)
		card.add_child(rl)

	var detail_card := PanelContainer.new()
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.05, 0.075, 0.14, 0.94)
	dsb.border_color = EtheriaAuthTheme.COL_GOLD_DIM
	dsb.set_border_width_all(1)
	dsb.set_corner_radius_all(6)
	dsb.set_content_margin_all(8)
	detail_card.add_theme_stylebox_override("panel", dsb)
	_region_column.add_child(detail_card)

	_region_detail_lbl = Label.new()
	_region_detail_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_region_detail_lbl.add_theme_font_override("font", f_body)
	_region_detail_lbl.add_theme_font_size_override("font_size", 12)
	_region_detail_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	detail_card.add_child(_region_detail_lbl)
	_select_region("first_frontier")

	# Bottom Tooltip + Navigate + Legend Bar
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	vbox.add_child(foot)

	_tooltip_lbl = Label.new()
	_tooltip_lbl.text = "Click a map marker for details & navigation • Drag to pan, scroll or +/- to zoom."
	_tooltip_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tooltip_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_tooltip_lbl.add_theme_font_override("font", f_body)
	_tooltip_lbl.add_theme_font_size_override("font_size", 12)
	_tooltip_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	foot.add_child(_tooltip_lbl)

	_nav_button = Button.new()
	_nav_button.text = "NAVIGATE HERE"
	_nav_button.disabled = true
	EtheriaAuthTheme.style_primary_button(_nav_button)
	_nav_button.custom_minimum_size = Vector2(138, 30)
	_nav_button.pressed.connect(func() -> void:
		if _has_selected_marker:
			navigate_requested.emit(_selected_marker_pos, _selected_marker_label)
			visible = false
	)
	foot.add_child(_nav_button)

	_legend_lbl = Label.new()
	_legend_lbl.text = "Legend: Player • NPC • Forge • Shop • Healer • Dungeon • Boss • Waypoint"
	_legend_lbl.add_theme_font_size_override("font_size", 11)
	_legend_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	foot.add_child(_legend_lbl)


func _select_region(region_id: String) -> void:
	_selected_region_id = region_id
	var reg := WorldRegionRegistry.get_region(region_id)
	if _region_detail_lbl == null or reg.is_empty():
		return
	var impl := bool(reg.get("playable", false))
	var pts: Array = reg.get("travel_points", [])
	var disc_txt := "Discovered Landmarks: %d" % _discovered_landmarks.size() if impl else "Status: %s" % str(reg.get("status", "LOCKED"))
	_region_detail_lbl.text = "%s (Lv. %s)\n%s\n%s\nTravel Points: %s" % [
		str(reg.get("display_name", region_id)),
		str(reg.get("recommended_level", "")),
		str(reg.get("description", "")),
		disc_txt,
		", ".join(pts),
	]


func _build_illustrated_terrain() -> void:
	var art := TextureRect.new()
	art.texture = WorldMapArtGenerator.get_asteria_map_texture()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_SCALE
	art.size = Vector2(520, 410)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_content.add_child(art)

	# Zone geography labels (non-overlapping with marker icons)
	var zone_labels := [
		{"text": "NORTHERN FRONTIER RIVER", "pos": Vector3(0, 0, -45), "col": Color(0.75, 0.90, 1.0, 0.85)},
		{"text": "FORGOTTEN CATACOMBS", "pos": Vector3(-24, 0, -39), "col": Color(0.95, 0.55, 0.62, 0.90)},
		{"text": "ANCIENT FOREST", "pos": Vector3(-8, 0, -25), "col": Color(0.68, 0.92, 0.72, 0.85)},
		{"text": "FOREST OUTSKIRTS", "pos": Vector3(-26, 0, -10), "col": Color(0.68, 0.92, 0.72, 0.82)},
		{"text": "TOWN OF ASTERIA", "pos": Vector3(-7, 0, -13), "col": EtheriaAuthTheme.COL_GOLD_BRIGHT},
		{"text": "WHISPERING FIELDS", "pos": Vector3(22, 0, 16), "col": Color(0.96, 0.86, 0.58, 0.85)},
		{"text": "BEGINNER MEADOW", "pos": Vector3(-20, 0, 27), "col": Color(0.72, 0.95, 0.68, 0.85)},
	]
	for zl in zone_labels:
		var lbl := Label.new()
		lbl.text = str(zl["text"])
		lbl.position = _world_to_map(zl["pos"]) - Vector2(45, 8)
		lbl.add_theme_font_size_override("font_size", 10)
		lbl.add_theme_color_override("font_color", zl["col"])
		lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.04, 0.08, 0.92))
		lbl.add_theme_constant_override("outline_size", 3)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_map_content.add_child(lbl)

	# Dynamic Exploration Fog
	_fog_rect = TextureRect.new()
	_fog_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_fog_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_fog_rect.size = Vector2(520, 410)
	_fog_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map_content.add_child(_fog_rect)
	_refresh_fog()


func _refresh_fog() -> void:
	if _fog_rect == null:
		return
	var pts: Array[Vector3] = [Vector3.ZERO]
	for dl in _discovered_landmarks.values():
		if dl is Dictionary and dl.has("pos"):
			pts.append(dl["pos"] as Vector3)
	for ep in _explored_points:
		pts.append(ep)
	_fog_rect.texture = WorldMapArtGenerator.build_exploration_fog_texture(pts)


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

	_nav_route_line = Line2D.new()
	_nav_route_line.width = 2.6
	_nav_route_line.default_color = Color(0.35, 0.92, 1.0, 0.88)
	_nav_route_line.visible = false
	_map_content.add_child(_nav_route_line)

	_quest_dest_marker = _create_marker_button("!", Color(1.0, 0.86, 0.25), "Quest Objective", Vector3.ZERO)
	_quest_dest_marker.visible = false
	_map_content.add_child(_quest_dest_marker)

	_player_marker = Control.new()
	_player_marker.size = Vector2(24, 24)
	var ptex_path := MARKER_DIR + "player.png"
	if ResourceLoader.exists(ptex_path):
		var pr := TextureRect.new()
		pr.texture = load(ptex_path) as Texture2D
		pr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pr.size = Vector2(24, 24)
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_player_marker.add_child(pr)
	else:
		var pl := Label.new()
		pl.text = "▲"
		pl.add_theme_font_size_override("font_size", 16)
		pl.add_theme_color_override("font_color", Color(0.25, 0.95, 1.0))
		_player_marker.add_child(pl)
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
	_selected_marker_pos = wpos
	_selected_marker_label = label_text
	_has_selected_marker = true
	if _nav_button != null:
		_nav_button.disabled = false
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
			if mb.pressed:
				_dragging = true
				_drag_start_pos = mb.position
				_drag_moved = false
			else:
				var was_click := _dragging and not _drag_moved
				_dragging = false
				if was_click:
					_handle_map_click(mb.position)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			set_zoom_at(_zoom + 0.20, mb.position)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			set_zoom_at(_zoom - 0.20, mb.position)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		if mm.position.distance_to(_drag_start_pos) > 6.0:
			_drag_moved = true
		if _drag_moved:
			_pan += mm.relative
			_apply_transform()
	elif event is InputEventMagnifyGesture:
		var mg := event as InputEventMagnifyGesture
		set_zoom_at(_zoom * mg.factor, mg.position)
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touch_points[st.index] = st.position
			if _touch_points.size() == 2:
				var pts := _touch_points.values()
				_prev_pinch_dist = (pts[0] as Vector2).distance_to(pts[1] as Vector2)
		else:
			_touch_points.erase(st.index)
			_prev_pinch_dist = 0.0
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_touch_points[sd.index] = sd.position
		if _touch_points.size() == 2:
			var pts := _touch_points.values()
			var d := (pts[0] as Vector2).distance_to(pts[1] as Vector2)
			var mid := ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
			if _prev_pinch_dist > 10.0 and d > 10.0:
				set_zoom_at(_zoom * (d / _prev_pinch_dist), mid)
			_prev_pinch_dist = d


func screen_to_map_local(vp_pos: Vector2) -> Vector2:
	var pivot := Vector2(MAP_W * 0.5, MAP_H * 0.5)
	return pivot + (vp_pos - _base_map_offset() - _pan - pivot) / maxf(_zoom, 0.01)


func map_local_to_world(map_local: Vector2) -> Vector3:
	var nx := map_local.x / MAP_W
	var nz := map_local.y / MAP_H
	var wx := WORLD_MIN_X + nx * (WORLD_MAX_X - WORLD_MIN_X)
	var wz := WORLD_MIN_Z + nz * (WORLD_MAX_Z - WORLD_MIN_Z)
	return Vector3(wx, 0.0, wz)


func screen_to_world(vp_pos: Vector2) -> Vector3:
	return map_local_to_world(screen_to_map_local(vp_pos))


func _handle_map_click(vp_pos: Vector2) -> void:
	var map_pt := screen_to_map_local(vp_pos)
	if map_pt.x < 0.0 or map_pt.x > MAP_W or map_pt.y < 0.0 or map_pt.y > MAP_H:
		if _tooltip_lbl != null:
			_tooltip_lbl.text = "Destination outside map boundaries."
		return
	var wpos := map_local_to_world(map_pt)
	if absf(wpos.x) > 55.0 or wpos.z < WORLD_MIN_Z or wpos.z > WORLD_MAX_Z:
		if _tooltip_lbl != null:
			_tooltip_lbl.text = "Destination unreachable (outside playable bounds)."
		return
	# Snap to nearest navigable point if NavigationServer3D map is active
	if _player != null and is_instance_valid(_player) and _player.is_inside_tree():
		var nav_map := _player.get_world_3d().navigation_map
		if NavigationServer3D.map_get_iteration_id(nav_map) > 0:
			var closest := NavigationServer3D.map_get_closest_point(nav_map, wpos)
			if Vector2(closest.x - wpos.x, closest.z - wpos.z).length() > 14.0:
				if _tooltip_lbl != null:
					_tooltip_lbl.text = "Destination unreachable."
				return
			wpos = Vector3(closest.x, 0.0, closest.z)
	var lbl := "Map Waypoint (%.0f, %.0f)" % [wpos.x, wpos.z]
	_show_marker_info(lbl, wpos)
	navigate_requested.emit(wpos, lbl)
	if not _keep_open_on_click:
		visible = false


func set_zoom(z: float) -> void:
	var center := _viewport_clip.size * 0.5 if _viewport_clip != null else Vector2(MAP_W * 0.5, MAP_H * 0.5)
	set_zoom_at(z, center)


func set_zoom_at(z: float, vp_focus: Vector2) -> void:
	var pivot := Vector2(MAP_W * 0.5, MAP_H * 0.5)
	var before := screen_to_map_local(vp_focus)
	_zoom = clampf(z, MIN_ZOOM, MAX_ZOOM)
	_pan = vp_focus - _base_map_offset() - pivot - (before - pivot) * _zoom
	_apply_transform()


func _clamp_pan() -> void:
	var vp_sz := _viewport_clip.size if _viewport_clip != null and _viewport_clip.size.x > 10.0 else Vector2(MAP_W, MAP_H)
	var max_x := maxf((MAP_W * _zoom - vp_sz.x) * 0.5, 0.0)
	var max_y := maxf((MAP_H * _zoom - vp_sz.y) * 0.5, 0.0)
	_pan.x = clampf(_pan.x, -max_x, max_x)
	_pan.y = clampf(_pan.y, -max_y, max_y)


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
	_clamp_pan()
	_map_content.pivot_offset = Vector2(MAP_W * 0.5, MAP_H * 0.5)
	_map_content.scale = Vector2(_zoom, _zoom)
	_map_content.position = _base_map_offset() + _pan
	if _zoom_lbl != null:
		_zoom_lbl.text = "%.2fx" % _zoom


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
	call_deferred("_fit_map_to_viewport")
	if _panel != null:
		EtheriaAuthTheme.animate_panel_open(_panel)


func refresh_markers() -> void:
	if _player != null and is_instance_valid(_player) and _player_marker != null:
		var p := _player.global_position
		_player_marker.position = _world_to_map(p) - Vector2(12, 12)
		_player_marker.pivot_offset = Vector2(12, 12)
		_player_marker.rotation = -_player.rotation.y
		if _coords_lbl != null:
			var coord_txt := "Asteria & First Frontier • Pos: (%.0f, %.0f)" % [p.x, p.z]
			if _nav != null:
				var d := _nav.get_distance_to_destination()
				var dinfo := _nav.get_destination_info()
				if d >= 0.0 and bool(dinfo.get("valid", false)):
					coord_txt += " • Dest: %s (%.0fm)" % [str(dinfo.get("target_name", "")), d]
			_coords_lbl.text = coord_txt
		if _quest_dest_marker != null:
			var dest_valid := false
			if _nav != null and bool(_nav.get_destination_info().get("valid", false)):
				var di := _nav.get_destination_info()
				_quest_dest_marker.position = _world_to_map(di["pos"]) - Vector2(11, 11)
				_quest_dest_marker.tooltip_text = "Objective: %s" % str(di.get("objective_label", di.get("target_name", "")))
				dest_valid = true
			elif _qm != null and not _qm.get_tracked_quest_id().is_empty():
				var q := QuestCatalog.get_quest(_qm.get_tracked_quest_id())
				var di2 := QuestDestinationResolver.resolve_quest(q, _qm)
				if bool(di2.get("valid", false)):
					_quest_dest_marker.position = _world_to_map(di2["pos"]) - Vector2(11, 11)
					_quest_dest_marker.tooltip_text = "Objective: %s" % str(di2.get("objective_label", di2.get("target_name", "")))
					dest_valid = true
			_quest_dest_marker.visible = dest_valid
		if _nav_route_line != null and (_nav == null or _nav.get_state() != QuestAutoNavigator.NavState.NAVIGATING):
			_nav_route_line.visible = false
		var added := false
		if _explored_points.is_empty() or _explored_points[-1].distance_to(p) > 8.0:
			_explored_points.append(p)
			added = true
		if added:
			_refresh_fog()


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
	_refresh_fog()
	_select_region(_selected_region_id)


func get_discovered_landmark_count() -> int:
	return _discovered_landmarks.size()


func _world_to_map(pos: Vector3) -> Vector2:
	var nx := clampf((pos.x - WORLD_MIN_X) / (WORLD_MAX_X - WORLD_MIN_X), 0.0, 1.0)
	var nz := clampf((pos.z - WORLD_MIN_Z) / (WORLD_MAX_Z - WORLD_MIN_Z), 0.0, 1.0)
	return Vector2(16.0 + nx * (MAP_W - 32.0), 16.0 + nz * (MAP_H - 32.0))


func _base_map_offset() -> Vector2:
	if _viewport_clip == null:
		return Vector2.ZERO
	return (_viewport_clip.size - Vector2(MAP_W, MAP_H)) * 0.5


func _fit_map_to_viewport() -> void:
	if _viewport_clip == null or _viewport_clip.size.x <= 1.0 or _viewport_clip.size.y <= 1.0:
		return
	_zoom = clampf(minf(_viewport_clip.size.x / MAP_W, _viewport_clip.size.y / MAP_H), MIN_ZOOM, 1.0)
	_pan = Vector2.ZERO
	_apply_transform()


func _refresh_responsive_layout() -> void:
	if _panel == null:
		return
	var view_size := get_viewport_rect().size
	EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(1040, 620), view_size)
	var compact := view_size.x < 980.0
	if _map_body != null:
		_map_body.vertical = compact
	if _region_column != null:
		_region_column.custom_minimum_size = Vector2(0.0 if compact else 260.0, minf(126.0, view_size.y * 0.20) if compact else 0.0)
	if _viewport_clip != null:
		_viewport_clip.custom_minimum_size = Vector2(
			maxf(300.0, minf(520.0, view_size.x * (0.82 if compact else 0.52))),
			maxf(180.0, minf(410.0, view_size.y * (0.34 if compact else 0.55)))
		)
	if _coords_lbl != null:
		_coords_lbl.visible = view_size.x >= 700.0
	if _legend_lbl != null:
		_legend_lbl.visible = view_size.x >= 900.0
	if _nav_button != null:
		_nav_button.text = "GO" if view_size.x < 700.0 else "NAVIGATE HERE"
	if visible:
		call_deferred("_fit_map_to_viewport")
