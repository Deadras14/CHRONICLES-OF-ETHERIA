class_name BoutiquePanel
extends Control
## THE ETHERIAN BOUTIQUE — Premium Cosmetic-First Shop, Three-Currency Wallet,
## Wardrobe Presets, PHP Gem Packages (Sandbox), and Seasonal Reward Pass UI.

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

var _bm: BoutiqueManager
var _panel: PanelContainer
var _wallet_lbl: Label
var _active_tab: String = "Featured"
var _grid: VBoxContainer
var _preview_root: Node3D
var _preview_class: String = ""
var _feedback_lbl: Label


func bind_manager(bm: BoutiqueManager, class_id: String = "warrior") -> void:
	_bm = bm
	if _bm != null:
		if not _bm.wallet_updated.is_connected(_on_wallet):
			_bm.wallet_updated.connect(_on_wallet)
		if not _bm.boutique_updated.is_connected(refresh):
			_bm.boutique_updated.connect(refresh)
		if not _bm.boutique_feedback.is_connected(_on_feedback):
			_bm.boutique_feedback.connect(_on_feedback)
	set_preview_class(class_id)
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

	_panel = PanelContainer.new()
	EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(1060, 620), get_viewport_rect().size)
	_panel.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center.add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	_panel.add_child(vbox)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	# Header + 3-Currency Wallet
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 12)
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "THE ETHERIAN BOUTIQUE"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	hdr.add_child(title)

	_wallet_lbl = Label.new()
	_wallet_lbl.text = "Coins: 0  •  Gems: 0  •  Marks: 0"
	if f_title != null:
		_wallet_lbl.add_theme_font_override("font", f_title)
	_wallet_lbl.add_theme_font_size_override("font_size", 13)
	_wallet_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	hdr.add_child(_wallet_lbl)

	var close_btn := Button.new()
	close_btn.text = "CLOSE (B)"
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.custom_minimum_size = Vector2(105, 34)
	close_btn.pressed.connect(func() -> void: visible = false)
	hdr.add_child(close_btn)

	# Category & Feature Tabs
	var tab_scroll := ScrollContainer.new()
	tab_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab_scroll.custom_minimum_size = Vector2(0, 36)
	vbox.add_child(tab_scroll)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 5)
	tab_scroll.add_child(tab_row)

	var tabs: Array[String] = []
	tabs.append_array(CosmeticCatalog.CATEGORIES)
	tabs.append("Gem Packages")
	tabs.append("Season Pass")
	tabs.append("History")
	for t in tabs:
		var tb := Button.new()
		tb.text = t
		tb.custom_minimum_size = Vector2(88, 30)
		EtheriaAuthTheme.style_secondary_button(tb)
		var t_copy := t
		tb.pressed.connect(func() -> void: select_tab(t_copy))
		tab_row.add_child(tb)

	vbox.add_child(EtheriaAuthTheme.make_gold_divider())

	# Body: Catalog List + Right 3D Preview & Wardrobe
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 14)
	vbox.add_child(cols)

	var list_scroll := ScrollContainer.new()
	list_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cols.add_child(list_scroll)

	_grid = VBoxContainer.new()
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("separation", 8)
	list_scroll.add_child(_grid)

	# Right: 3D Preview + Wardrobe Controls
	var right_col := VBoxContainer.new()
	right_col.custom_minimum_size = Vector2(270, 0)
	right_col.add_theme_constant_override("separation", 8)
	cols.add_child(right_col)

	var pvc := SubViewportContainer.new()
	pvc.custom_minimum_size = Vector2(260, 230)
	pvc.stretch = true
	right_col.add_child(pvc)

	var svp := SubViewport.new()
	svp.size = Vector2i(260, 230)
	svp.own_world_3d = true
	svp.transparent_bg = true
	svp.msaa_3d = Viewport.MSAA_2X
	pvc.add_child(svp)

	var pcam := Camera3D.new()
	svp.add_child(pcam)
	pcam.look_at_from_position(Vector3(0.0, 1.05, 2.75), Vector3(0.0, 0.9, 0.0), Vector3.UP)

	var plight := DirectionalLight3D.new()
	plight.rotation_degrees = Vector3(-35, 35, 0)
	plight.light_energy = 1.65
	svp.add_child(plight)

	_preview_root = Node3D.new()
	svp.add_child(_preview_root)

	var w_lbl := Label.new()
	w_lbl.text = "WARDROBE & PRESETS (COSMETIC ONLY)"
	w_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		w_lbl.add_theme_font_override("font", f_title)
	w_lbl.add_theme_font_size_override("font_size", 11)
	w_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	right_col.add_child(w_lbl)

	var save_p_btn := Button.new()
	save_p_btn.text = "SAVE PRESET 1"
	save_p_btn.custom_minimum_size = Vector2(0, 32)
	EtheriaAuthTheme.style_secondary_button(save_p_btn)
	save_p_btn.pressed.connect(func() -> void:
		if _bm != null: _bm.save_preset(1, "Preset 1")
	)
	right_col.add_child(save_p_btn)

	var load_p_btn := Button.new()
	load_p_btn.text = "LOAD PRESET 1"
	load_p_btn.custom_minimum_size = Vector2(0, 32)
	EtheriaAuthTheme.style_secondary_button(load_p_btn)
	load_p_btn.pressed.connect(func() -> void:
		if _bm != null: _bm.load_preset(1)
	)
	right_col.add_child(load_p_btn)

	var def_p_btn := Button.new()
	def_p_btn.text = "RESTORE DEFAULT"
	def_p_btn.custom_minimum_size = Vector2(0, 32)
	EtheriaAuthTheme.style_secondary_button(def_p_btn)
	def_p_btn.pressed.connect(func() -> void:
		if _bm != null: _bm.restore_default_appearance()
	)
	right_col.add_child(def_p_btn)

	_feedback_lbl = Label.new()
	_feedback_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_feedback_lbl.add_theme_font_override("font", f_body)
	_feedback_lbl.add_theme_font_size_override("font_size", 13)
	_feedback_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	vbox.add_child(_feedback_lbl)


func open_boutique() -> void:
	if _panel != null:
		EtheriaAuthTheme.apply_responsive_modal_size(_panel, Vector2(1060, 620), get_viewport_rect().size)
	refresh()
	visible = true
	if _panel != null:
		EtheriaAuthTheme.animate_panel_open(_panel)


func select_tab(tab_name: String) -> void:
	_active_tab = tab_name
	refresh()


func _process(delta: float) -> void:
	if visible and _preview_root != null:
		_preview_root.rotation.y += delta * 0.45


func set_preview_class(class_id: String) -> void:
	var cid := class_id.to_lower()
	if _preview_root == null or cid == _preview_class:
		return
	_preview_class = cid
	for c in _preview_root.get_children():
		c.queue_free()
	var mpath := ClassCatalog.get_model_path(cid)
	if not mpath.is_empty() and ResourceLoader.exists(mpath):
		var scn := load(mpath) as PackedScene
		if scn != null:
			var inst := scn.instantiate() as Node3D
			if inst != null:
				inst.rotation.y = deg_to_rad(18.0)
				_preview_root.add_child(inst)
				var ap := inst.get_node_or_null("AnimationPlayer") as AnimationPlayer
				if ap != null and ap.has_animation("Idle"):
					var anim := ap.get_animation("Idle")
					if anim != null:
						anim.loop_mode = Animation.LOOP_LINEAR
					ap.play("Idle")
				var wpath := "res://assets/cosmetics/devil_wings/Godot4/SM_DevilWings01_LP_C2.glb"
				if ResourceLoader.exists(wpath):
					var wscn := load(wpath) as PackedScene
					if wscn != null:
						var winst := wscn.instantiate() as Node3D
						if winst != null:
							winst.name = "PreviewDevilWings"
							winst.scale = Vector3.ONE * 1.9
							winst.position = Vector3(0.0, 0.85, -0.25)
							winst.rotation_degrees = Vector3.ZERO
							inst.add_child(winst)


func _on_wallet(coins: int, gems: int, marks: int) -> void:
	if _wallet_lbl != null:
		_wallet_lbl.text = "Ether Coins: %d  •  Ether Gems: %d  •  Etherian Marks: %d" % [coins, gems, marks]


func _on_feedback(msg: String, is_err: bool) -> void:
	if _feedback_lbl != null:
		_feedback_lbl.text = msg
		_feedback_lbl.add_theme_color_override("font_color", Color(1.0, 0.45, 0.45) if is_err else EtheriaAuthTheme.COL_GOLD_BRIGHT)


func refresh() -> void:
	if _grid == null:
		return
	for c in _grid.get_children():
		c.queue_free()
	if _bm != null:
		var w := _bm.get_wallet()
		_on_wallet(int(w["ether_coins"]), int(w["ether_gems"]), int(w["etherian_marks"]))

	if _active_tab == "Gem Packages":
		_render_gem_packages()
		return
	if _active_tab == "Season Pass":
		_render_season_pass()
		return
	if _active_tab == "History":
		_render_history()
		return

	for p in CosmeticCatalog.PRODUCTS:
		if _active_tab == "Featured" and not bool(p.get("featured", false)):
			continue
		if _active_tab != "Featured" and str(p.get("category", "")) != _active_tab:
			continue
		_add_product_card(p)


func _add_product_card(p: Dictionary) -> void:
	var pid := str(p["product_id"])
	var owned := _bm != null and _bm.is_owned(pid)
	var card := _make_card(owned)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)

	var swatch := ColorRect.new()
	swatch.color = p.get("tint", Color.GOLD)
	swatch.custom_minimum_size = Vector2(40, 40)
	row.add_child(swatch)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)

	var cur_lbl := "Ether Gems" if str(p["currency"]) == "ether_gems" else ("Etherian Marks" if str(p["currency"]) == "etherian_marks" else "Ether Coins")
	var cls_str := ", ".join(p.get("classes", ["all"]))
	var tl := Label.new()
	tl.text = "%s  [%s • %d %s]" % [str(p["name"]), str(p["category"]), int(p["price"]), cur_lbl]
	tl.add_theme_font_size_override("font_size", 14)
	tl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	info.add_child(tl)

	var dl := Label.new()
	dl.text = "%s  (Classes: %s)" % [str(p["description"]), cls_str]
	dl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dl.add_theme_font_size_override("font_size", 12)
	dl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	info.add_child(dl)

	var act := Button.new()
	act.custom_minimum_size = Vector2(115, 36)
	if owned:
		act.text = "EQUIP"
		EtheriaAuthTheme.style_secondary_button(act)
		act.pressed.connect(func() -> void:
			if _bm != null: _bm.equip_cosmetic(pid)
		)
	else:
		act.text = "PURCHASE"
		EtheriaAuthTheme.style_primary_button(act)
		act.pressed.connect(func() -> void:
			if _bm != null: _bm.purchase_cosmetic(pid)
		)
	row.add_child(act)


func _render_gem_packages() -> void:
	var note := _make_card(false)
	var nl := Label.new()
	nl.text = "SANDBOX MODE: Real payments are disabled until payment-provider onboarding is completed. Server verifies all purchases via signed webhooks."
	nl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nl.add_theme_font_size_override("font_size", 12)
	nl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_STATUS_WARN)
	note.add_child(nl)

	for pk in CosmeticCatalog.GEM_PACKAGES:
		var card := _make_card(true)
		var row := HBoxContainer.new()
		card.add_child(row)
		var lbl := Label.new()
		lbl.text = "%s — %d Ether Gems  (₱%d PHP)" % [str(pk["name"]), int(pk["gems"]), int(pk["price_php"])]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 14)
		lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
		row.add_child(lbl)

		var btn := Button.new()
		btn.text = "SANDBOX ORDER"
		btn.custom_minimum_size = Vector2(140, 34)
		EtheriaAuthTheme.style_secondary_button(btn)
		var pkg_name := str(pk["name"])
		btn.pressed.connect(func() -> void:
			_on_feedback("Pending order created for %s (awaiting provider webhook)." % pkg_name, false)
		)
		row.add_child(btn)


func _render_season_pass() -> void:
	var st := _bm.get_season_state() if _bm != null else {"level": 1, "xp": 0, "premium": false}
	var hdr_card := _make_card(true)
	var hl := Label.new()
	hl.text = "SEASON 1: ECHOES OF ETHERIA  •  Level %d (%d XP)  •  Premium Track: %s" % [
		int(st["level"]), int(st["xp"]), "UNLOCKED" if bool(st["premium"]) else "FREE TRACK ONLY"
	]
	hl.add_theme_font_size_override("font_size", 14)
	hl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	hdr_card.add_child(hl)

	for t in CosmeticCatalog.SEASON_TIERS:
		var lv := int(t["level"])
		var card := _make_card(lv <= int(st["level"]))
		var row := HBoxContainer.new()
		card.add_child(row)
		var lbl := Label.new()
		lbl.text = "Tier %d (%d XP)  •  Free: %s  |  Premium: %s" % [lv, int(t["xp_required"]), str(t["free"]), str(t["premium"])]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 12)
		row.add_child(lbl)

		var cbtn := Button.new()
		cbtn.text = "CLAIM FREE"
		cbtn.custom_minimum_size = Vector2(110, 30)
		EtheriaAuthTheme.style_secondary_button(cbtn)
		cbtn.pressed.connect(func() -> void:
			if _bm != null: _bm.claim_season_reward(lv, false)
		)
		row.add_child(cbtn)


func _render_history() -> void:
	var txs := _bm.get_transactions() if _bm != null else []
	if txs.is_empty():
		var c := _make_card(false)
		var l := Label.new()
		l.text = "No boutique transactions recorded yet."
		l.add_theme_font_size_override("font_size", 13)
		c.add_child(l)
		return
	for tx in txs:
		var c := _make_card(true)
		var l := Label.new()
		l.text = "%s  •  %+d %s  (Balance: %d)" % [str(tx["reason"]), int(tx["delta"]), str(tx["currency"]), int(tx["balance"])]
		l.add_theme_font_size_override("font_size", 12)
		c.add_child(l)


func _make_card(highlight: bool) -> PanelContainer:
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.09, 0.16, 0.92) if highlight else Color(0.05, 0.06, 0.10, 0.72)
	sb.border_color = EtheriaAuthTheme.COL_GOLD_DIM if highlight else Color(0.3, 0.34, 0.45, 0.4)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(10)
	card.add_theme_stylebox_override("panel", sb)
	_grid.add_child(card)
	return card
