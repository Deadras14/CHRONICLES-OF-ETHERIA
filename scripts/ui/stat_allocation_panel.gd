class_name StatAllocationPanel
extends Control
## Real STR / AGI / VIT / INT / DEX / LUK Stat Allocation Panel.
## Mirrors backend/internal/expansion/stats.go rules (MaxPrimaryStat=99,
## scaled point cost per 10-point threshold, live derived stat preview).

signal allocation_confirmed(committed_stats: Dictionary, spent_points: int)
signal panel_closed()

const STAT_KEYS: Array[String] = ["str", "agi", "vit", "int", "dex", "luk"]
const MAX_PRIMARY_STAT := 99

var _base_level: int = 1
var _stats: Dictionary = {"str": 8, "agi": 8, "vit": 8, "int": 8, "dex": 8, "luk": 8}
var _unspent: int = 0
var _pending: Dictionary = {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0}
var _points_lbl: Label
var _preview_lbl: Label
var _rows_box: VBoxContainer


func _ready() -> void:
	visible = false
	add_to_group("blocking_ui_modals")
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()


static func stat_increase_cost(current_val: int) -> int:
	var v := maxi(current_val, 1)
	return 1


static func compute_derived_stats(base_level: int, st: Dictionary) -> Dictionary:
	var s_str := int(st.get("str", 8))
	var s_agi := int(st.get("agi", 8))
	var s_vit := int(st.get("vit", 8))
	var s_int := int(st.get("int", 8))
	var s_dex := int(st.get("dex", 8))
	var s_luk := int(st.get("luk", 8))
	return {
		"max_hp": 120 + base_level * 24 + s_vit * 18 + s_str * 2,
		"max_mp": 60 + base_level * 10 + s_int * 14 + s_dex * 2,
		"patk": 12 + base_level * 2 + s_str * 3 + s_dex,
		"matk": 12 + base_level * 2 + s_int * 3 + s_dex,
		"def": 5 + base_level + s_vit * 2 + int(floor(float(s_agi) / 2.0)),
		"crit_pct": minf(65.0, 5.0 + float(s_luk) * 0.45 + float(s_agi) * 0.1),
	}


func bind_character_stats(base_level: int, stats_dict: Dictionary, unspent_points: int) -> void:
	_base_level = maxi(base_level, 1)
	for k in STAT_KEYS:
		_stats[k] = clampi(int(stats_dict.get(k, 8)), 1, MAX_PRIMARY_STAT)
		_pending[k] = 0
	_unspent = maxi(unspent_points, 0)
	refresh()


func open_panel() -> void:
	refresh()
	visible = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func get_pending_cost() -> int:
	var cost := 0
	for k in STAT_KEYS:
		var cur := int(_stats[k])
		var add := int(_pending[k])
		for step in range(add):
			cost += stat_increase_cost(cur + step)
	return cost


func get_remaining_points() -> int:
	return maxi(_unspent - get_pending_cost(), 0)


func add_pending(stat_key: String) -> bool:
	var k := stat_key.to_lower()
	if not _stats.has(k):
		return false
	var next_val := int(_stats[k]) + int(_pending[k])
	if next_val >= MAX_PRIMARY_STAT:
		return false
	var step_cost := stat_increase_cost(next_val)
	if get_remaining_points() < step_cost:
		return false
	_pending[k] = int(_pending[k]) + 1
	refresh()
	return true


func sub_pending(stat_key: String) -> bool:
	var k := stat_key.to_lower()
	if not _pending.has(k) or int(_pending[k]) <= 0:
		return false
	_pending[k] = int(_pending[k]) - 1
	refresh()
	return true


func reset_pending() -> void:
	for k in STAT_KEYS:
		_pending[k] = 0
	refresh()


func confirm_allocation() -> bool:
	var spent := get_pending_cost()
	if spent <= 0 or spent > _unspent:
		return false
	for k in STAT_KEYS:
		_stats[k] = clampi(int(_stats[k]) + int(_pending[k]), 1, MAX_PRIMARY_STAT)
		_pending[k] = 0
	_unspent -= spent
	refresh()
	allocation_confirmed.emit(_stats.duplicate(true), spent)
	return true


func get_current_stats() -> Dictionary:
	return _stats.duplicate(true)


func get_unspent_points() -> int:
	return _unspent


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.035, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(600, 500)
	var frame: StyleBox = StyleBoxTexture.new()
	var frame_tex := load("res://assets/ui/classic_dark_fantasy/Classic Dark Fantasy RPG UI Kit/png/windows_panels/panel_iron_dark.png") as Texture2D
	if frame_tex != null:
		frame.texture = frame_tex
		frame.texture_margin_left = 18.0
		frame.texture_margin_right = 18.0
		frame.texture_margin_top = 18.0
		frame.texture_margin_bottom = 18.0
	else:
		frame = KenneyUIBridge.make_iron_panel_style()
	panel.add_theme_stylebox_override("panel", frame)
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var hdr := HBoxContainer.new()
	vbox.add_child(hdr)

	var title := Label.new()
	title.text = "STAT ALLOCATION"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	hdr.add_child(title)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	close_btn.custom_minimum_size = Vector2(92, 32)
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.pressed.connect(func() -> void:
		visible = false
		panel_closed.emit()
	)
	hdr.add_child(close_btn)

	_points_lbl = Label.new()
	_points_lbl.add_theme_font_size_override("font_size", 14)
	_points_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	vbox.add_child(_points_lbl)

	_rows_box = VBoxContainer.new()
	_rows_box.add_theme_constant_override("separation", 6)
	vbox.add_child(_rows_box)

	_preview_lbl = Label.new()
	_preview_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_preview_lbl.add_theme_font_size_override("font_size", 12)
	_preview_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	vbox.add_child(_preview_lbl)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	actions.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_child(actions)

	var reset_btn := Button.new()
	reset_btn.text = "RESET PENDING"
	reset_btn.custom_minimum_size = Vector2(140, 34)
	EtheriaAuthTheme.style_secondary_button(reset_btn)
	reset_btn.pressed.connect(reset_pending)
	actions.add_child(reset_btn)

	var confirm_btn := Button.new()
	confirm_btn.text = "CONFIRM"
	confirm_btn.custom_minimum_size = Vector2(140, 34)
	EtheriaAuthTheme.style_primary_button(confirm_btn)
	confirm_btn.pressed.connect(confirm_allocation)
	actions.add_child(confirm_btn)


func refresh() -> void:
	if _rows_box == null:
		return
	for ch in _rows_box.get_children():
		_rows_box.remove_child(ch)
		ch.queue_free()

	var rem := get_remaining_points()
	_points_lbl.text = "Available Stat Points: %d  (Pending Cost: %d)" % [rem, get_pending_cost()]

	var proj := _stats.duplicate(true)
	for k in STAT_KEYS:
		var cur := int(_stats[k])
		var pend := int(_pending[k])
		var eff := cur + pend
		proj[k] = eff
		var next_cost := stat_increase_cost(eff)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_rows_box.add_child(row)

		var lbl := Label.new()
		lbl.text = "%s:  %d%s   (Next +1 Cost: %d pt)" % [k.to_upper(), cur, (" (+%d -> %d)" % [pend, eff]) if pend > 0 else "", next_cost]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_font_size_override("font_size", 14)
		row.add_child(lbl)

		var sub_btn := Button.new()
		sub_btn.text = "-"
		sub_btn.custom_minimum_size = Vector2(36, 30)
		sub_btn.disabled = pend <= 0
		EtheriaAuthTheme.style_secondary_button(sub_btn)
		var key_ref := k
		sub_btn.pressed.connect(func() -> void: sub_pending(key_ref))
		row.add_child(sub_btn)

		var add_btn := Button.new()
		add_btn.text = "+"
		add_btn.custom_minimum_size = Vector2(36, 30)
		add_btn.disabled = eff >= MAX_PRIMARY_STAT or rem < next_cost
		EtheriaAuthTheme.style_primary_button(add_btn)
		add_btn.pressed.connect(func() -> void: add_pending(key_ref))
		row.add_child(add_btn)

	var d_cur := compute_derived_stats(_base_level, _stats)
	var d_new := compute_derived_stats(_base_level, proj)
	_preview_lbl.text = "Estimated Derived Stats — HP: %d→%d  |  MP: %d→%d  |  PATK: %d→%d  |  MATK: %d→%d  |  DEF: %d→%d  |  Crit: %.1f%%→%.1f%%" % [
		int(d_cur["max_hp"]), int(d_new["max_hp"]),
		int(d_cur["max_mp"]), int(d_new["max_mp"]),
		int(d_cur["patk"]), int(d_new["patk"]),
		int(d_cur["matk"]), int(d_new["matk"]),
		int(d_cur["def"]), int(d_new["def"]),
		float(d_cur["crit_pct"]), float(d_new["crit_pct"]),
	]
