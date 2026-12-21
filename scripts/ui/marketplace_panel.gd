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
var _inventory: InventoryManager
var _quest_manager: QuestManager
var _character_id: int = 0
var _request_seq: int = 0


func bind_context(inventory: InventoryManager, quest_manager: QuestManager, character_id: int) -> void:
	_inventory = inventory
	_quest_manager = quest_manager
	_character_id = character_id
	if _inventory != null and not _inventory.inventory_changed.is_connected(_on_inventory_changed):
		_inventory.inventory_changed.connect(_on_inventory_changed)
	if visible:
		refresh()


func _on_inventory_changed() -> void:
	if visible and _active_tab == "sell":
		refresh()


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
	panel.add_theme_stylebox_override("panel", KenneyUIBridge.make_iron_panel_style())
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
	_request_seq += 1
	var seq := _request_seq
	for ch in _list_vbox.get_children():
		_list_vbox.remove_child(ch)
		ch.queue_free()

	if _active_tab == "sell":
		_render_sell_form()
		return
	var gw := get_node_or_null("/root/AuthGateway")
	if gw == null or not gw.has_method("api_request") or str(gw.get("session_token")).is_empty():
		_set_status("Sign in to use the player marketplace.", true)
		return
	if _quest_manager != null:
		gw.api_request(HTTPClient.METHOD_GET, "/api/progression/quests?character_id=%d" % _character_id, {},
			func(ok: bool, _code: int, data: Dictionary) -> void:
				if ok and seq == _request_seq:
					_quest_manager.set_authoritative_gold(int(data.get("gold", _quest_manager.get_gold())))
		)
	if _active_tab == "history":
		gw.api_request(HTTPClient.METHOD_GET, "/api/marketplace/history?character_id=%d" % _character_id, {},
			func(ok: bool, _code: int, data: Dictionary) -> void:
				if seq != _request_seq:
					return
				if not ok:
					_set_status(str(data.get("error", "Could not load trade history.")), true)
					return
				_render_history(data.get("transactions", []))
		)
		return
	var q := _search_edit.text.strip_edges() if _search_edit != null else ""
	var sort_id := _sort_opt.get_selected_id() if _sort_opt != null else 0
	var sort_by := "price_asc" if sort_id == 1 else ("price_desc" if sort_id == 2 else "")
	var path := "/api/marketplace/listings?q=%s&category=%s&sort=%s" % [q.uri_encode(), _selected_category.uri_encode(), sort_by.uri_encode()]
	if _active_tab == "mine":
		path += "&seller_character_id=%d" % _character_id
	gw.api_request(HTTPClient.METHOD_GET, path, {}, func(ok: bool, _code: int, data: Dictionary) -> void:
		if seq != _request_seq:
			return
		if not ok:
			_set_status(str(data.get("error", "Could not load marketplace listings.")), true)
			return
		_cached_listings = data.get("listings", [])
		_render_listings()
	)


func _render_listings() -> void:
	if _list_vbox == null:
		return
	for child in _list_vbox.get_children():
		_list_vbox.remove_child(child)
		child.queue_free()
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


func _render_history(rows: Array) -> void:
	for child in _list_vbox.get_children():
		_list_vbox.remove_child(child)
		child.queue_free()
	if rows.is_empty():
		_set_status("No marketplace transactions yet.", false)
		return
	for entry in rows:
		if not entry is Dictionary:
			continue
		var item_id := str(entry.get("item_id", "item"))
		var item := ItemCatalog.get_item(item_id)
		var label := Label.new()
		label.text = "%s %s x%d for %d gold (fee %d)" % [str(entry.get("role", "trade")).capitalize(), item.item_name if item != null else item_id, int(entry.get("quantity", 1)), int(entry.get("total_price", 0)), int(entry.get("fee_amount", 0))]
		label.add_theme_font_size_override("font_size", 13)
		_list_vbox.add_child(label)


func _render_sell_form() -> void:
	var title := Label.new()
	title.text = "Choose an item, quantity, and unit price. Listed items leave your inventory until sold or cancelled."
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_list_vbox.add_child(title)
	if _inventory == null:
		_set_status("Inventory is unavailable.", true)
		return
	for slot_index in _inventory.capacity:
		var slot := _inventory.get_slot(slot_index)
		if slot.is_empty():
			continue
		var iid := str(slot.get("item_id", ""))
		var item := ItemCatalog.get_item(iid)
		if item == null or item.category == "quest" or item.category == "cosmetic":
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_list_vbox.add_child(row)
		var label := Label.new()
		label.text = "%s x%d" % [item.item_name, int(slot.get("quantity", 1))]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var quantity := SpinBox.new()
		quantity.min_value = 1
		quantity.max_value = int(slot.get("quantity", 1))
		quantity.value = quantity.max_value
		quantity.custom_minimum_size.x = 90
		row.add_child(quantity)
		var price := SpinBox.new()
		price.min_value = 1
		price.max_value = 100000000
		price.value = 100
		price.custom_minimum_size.x = 130
		row.add_child(price)
		var list_btn := Button.new()
		list_btn.text = "LIST"
		list_btn.custom_minimum_size.x = 72
		EtheriaAuthTheme.style_primary_button(list_btn)
		list_btn.pressed.connect(func() -> void: _create_listing(slot_index, int(quantity.value), int(price.value), item))
		row.add_child(list_btn)


func _create_listing(slot_index: int, quantity: int, unit_price: int, item: ItemData) -> void:
	if item == null:
		return
	var body := {
		"character_id": _character_id,
		"slot_index": slot_index,
		"quantity": quantity,
		"unit_price": unit_price,
		"item_name": item.item_name,
		"category": item.category,
		"rarity": item.rarity,
		"min_level": item.min_level,
	}
	_post_market("/api/marketplace/list", body, func(data: Dictionary) -> void:
		_set_status("Listing created. Item is held by the marketplace until sale or cancellation.", false)
		if _inventory != null:
			_inventory.reload_from_server()
		_active_tab = "mine"
		refresh()
	)


func _buy_listing(listing_id: int) -> void:
	_post_market("/api/marketplace/buy", {"buyer_character_id": _character_id, "listing_id": listing_id}, func(data: Dictionary) -> void:
		if _quest_manager != null:
			_quest_manager.set_authoritative_gold(int(data.get("buyer_gold_remaining", _quest_manager.get_gold())))
		if _inventory != null:
			_inventory.reload_from_server()
		_set_status("Purchase complete. The item and gold were transferred by the server.", false)
		refresh()
	)


func _cancel_listing(listing_id: int) -> void:
	_post_market("/api/marketplace/cancel", {"character_id": _character_id, "listing_id": listing_id}, func(_data: Dictionary) -> void:
		if _inventory != null:
			_inventory.reload_from_server()
		_set_status("Listing cancelled and item returned to inventory.", false)
		refresh()
	)


func _post_market(path: String, body: Dictionary, on_success: Callable) -> void:
	var gw := get_node_or_null("/root/AuthGateway")
	if gw == null or not gw.has_method("api_request"):
		_set_status("Marketplace backend is unavailable.", true)
		return
	gw.api_request(HTTPClient.METHOD_POST, path, body, func(ok: bool, _code: int, data: Dictionary) -> void:
		if not ok:
			_set_status(str(data.get("error", "Marketplace request failed.")), true)
			return
		if on_success.is_valid():
			on_success.call(data)
	)


func _set_status(message: String, is_error: bool) -> void:
	if _status_lbl != null:
		_status_lbl.text = message
		_status_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_STATUS_ERR if is_error else EtheriaAuthTheme.COL_SAPPHIRE_SOFT)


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
	var is_own := int(row.get("seller_character_id", 0)) == _character_id
	buy_btn.text = "CANCEL" if _active_tab == "mine" and is_own else "BUY"
	buy_btn.custom_minimum_size = Vector2(88, 30)
	if _active_tab == "mine" and is_own:
		EtheriaAuthTheme.style_secondary_button(buy_btn)
		buy_btn.pressed.connect(func() -> void:
			listing_cancel_requested.emit(lid)
			_cancel_listing(lid)
		)
	else:
		EtheriaAuthTheme.style_primary_button(buy_btn)
		buy_btn.disabled = is_own
		buy_btn.pressed.connect(func() -> void:
			listing_buy_requested.emit(lid)
			_buy_listing(lid)
		)
	hbox.add_child(buy_btn)
