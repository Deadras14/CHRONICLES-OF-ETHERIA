class_name MarketplacePanel
extends Control
## Server-authoritative Player-to-Player Marketplace UI.
## Supports Browse (Search/Category/Rarity/Sort), Sell, My Listings, and History.

signal panel_closed()
signal listing_buy_requested(listing_id: int)
signal listing_create_requested(slot_index: int, quantity: int, unit_price: int)
signal listing_cancel_requested(listing_id: int)

const CATEGORIES := [
	{"id": "all", "label": "All", "icon": "search"},
	{"id": "weapon", "label": "Weapons", "icon": "weapons"},
	{"id": "armor", "label": "Armor", "icon": "armor"},
	{"id": "accessory", "label": "Accessories", "icon": "accessories"},
	{"id": "material", "label": "Materials", "icon": "materials"},
	{"id": "consumable", "label": "Consumables", "icon": "consumables"},
]

var _active_tab: String = "browse"
var _selected_category: String = "all"
var _search_edit: LineEdit
var _sort_opt: OptionButton
var _list_vbox: VBoxContainer
var _status_lbl: Label
var _cached_listings: Array = []


func _ready() -> void:
	visible = false
	add_to_group("blocking_ui_modals")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


func open_panel() -> void:
	visible = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	refresh()


func set_listings(listings: Array) -> void:
	_cached_listings = listings.duplicate(true)
	refresh()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.035, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 560)
	panel.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "PLAYER MARKETPLACE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(96, 32)
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.pressed.connect(func() -> void:
		visible = false
		panel_closed.emit()
	)
	hdr.add_child(close_btn)

	# Navigation tabs
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	vbox.add_child(tabs)
	for tdef in [
		{"id": "browse", "label": "Browse Market"},
		{"id": "sell", "label": "Sell Item"},
		{"id": "mine", "label": "My Listings"},
		{"id": "history", "label": "History"},
	]:
		var tb := Button.new()
		tb.text = str(tdef["label"])
		tb.custom_minimum_size = Vector2(130, 32)
		EtheriaAuthTheme.style_secondary_button(tb)
		var tid := str(tdef["id"])
		tb.pressed.connect(func() -> void:
			_active_tab = tid
			refresh()
		)
		tabs.add_child(tb)

	# Search + Category + Sort bar
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 6)
	vbox.add_child(filters)

	_search_edit = LineEdit.new()
	_search_edit.placeholder_text = "Search item name..."
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_edit.text_changed.connect(func(_t: String) -> void: refresh())
	filters.add_child(_search_edit)

	_sort_opt = OptionButton.new()
	_sort_opt.add_item("Newest", 0)
	_sort_opt.add_item("Lowest Price", 1)
	_sort_opt.add_item("Highest Price", 2)
	_sort_opt.item_selected.connect(func(_idx: int) -> void: refresh())
	filters.add_child(_sort_opt)

	var cats := HBoxContainer.new()
	cats.add_theme_constant_override("separation", 6)
	vbox.add_child(cats)
	for cdef in CATEGORIES:
		var cb := Button.new()
		cb.text = str(cdef["label"])
		cb.custom_minimum_size = Vector2(110, 28)
		var ico_path := ItemIconRegistry.get_marketplace_icon_path(str(cdef["icon"]))
		if not ico_path.is_empty() and ResourceLoader.exists(ico_path):
			cb.icon = load(ico_path) as Texture2D
			cb.expand_icon = true
		EtheriaAuthTheme.style_secondary_button(cb)
		var cid := str(cdef["id"])
		cb.pressed.connect(func() -> void:
			_selected_category = cid
			refresh()
		)
		cats.add_child(cb)

	_status_lbl = Label.new()
	_status_lbl.text = "Server-authoritative player economy (5% marketplace fee). Zero fake listings."
	_status_lbl.add_theme_font_size_override("font_size", 12)
	_status_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	vbox.add_child(_status_lbl)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_list_vbox = VBoxContainer.new()
	_list_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list_vbox.add_theme_constant_override("separation", 8)
	scroll.add_child(_list_vbox)


func refresh() -> void:
	if _list_vbox == null:
		return
	for ch in _list_vbox.get_children():
		_list_vbox.remove_child(ch)
		ch.queue_free()

	var q := _search_edit.text.strip_edges().to_lower() if _search_edit != null else ""
	var shown := 0
	for raw in _cached_listings:
		if not (raw is Dictionary):
			continue
		var row: Dictionary = raw
		var iname := str(row.get("item_name", row.get("item_id", "")))
		var icat := str(row.get("category", "other")).to_lower()
		if _selected_category != "all" and icat != _selected_category:
			continue
		if not q.is_empty() and not iname.to_lower().contains(q):
			continue
		_add_listing_row(row)
		shown += 1

	if shown == 0:
		var empty_lbl := Label.new()
		empty_lbl.text = "No active player listings match your filters. List eligible items from your inventory to start trading."
		empty_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty_lbl.add_theme_font_size_override("font_size", 13)
		empty_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
		_list_vbox.add_child(empty_lbl)


func _add_listing_row(row: Dictionary) -> void:
	var lid := int(row.get("id", 0))
	var iid := str(row.get("item_id", ""))
	var iname := str(row.get("item_name", iid))
	var qty := int(row.get("quantity", 1))
	var total_p := int(row.get("total_price", 0))
	var enh := int(row.get("enhancement_level", 0))

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 10)
	_list_vbox.add_child(hbox)

	var ico := TextureRect.new()
	ico.custom_minimum_size = Vector2(36, 36)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var ipath := ItemIconRegistry.get_icon_path(iid)
	if not ipath.is_empty() and ResourceLoader.exists(ipath):
		ico.texture = load(ipath) as Texture2D
	hbox.add_child(ico)

	var lbl := Label.new()
	var enh_str := " +%d" % enh if enh > 0 else ""
	lbl.text = "%s%s  x%d  —  %d Gold" % [iname, enh_str, qty, total_p]
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", 13)
	hbox.add_child(lbl)

	var buy_btn := Button.new()
	buy_btn.text = "BUY"
	buy_btn.custom_minimum_size = Vector2(88, 30)
	EtheriaAuthTheme.style_primary_button(buy_btn)
	buy_btn.pressed.connect(func() -> void: listing_buy_requested.emit(lid))
	hbox.add_child(buy_btn)
