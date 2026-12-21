class_name CharacterProfilePanel
extends Control
## Redesigned 3-Column + 12-Slot Equipment Character Profile (Kenney UI Pack 2.0 Dark-Fantasy Theme).
## Features:
## - Synchronized authoritative Character ID, Level, EXP, Battle Power & Equipment (matching Gameplay HUD)
## - Framed 3D Full-Body Preview with mouse/touch rotation, zoom, male/female rig & live equipped 3D armor
## - Pending Stat Allocation (+/- with live derived-stat preview + CONFIRM / GO BACK dialog)
## - 3 Free Stat Resets (tracked per character) + Stat Reset Scroll fallback + explicit confirmation dialog
## - 12 visual equipment slots with real item icons, rarity borders, +N enhancement badges, hover tooltips & inspect

signal equipment_changed(equipped: Dictionary)
signal stat_allocation_confirmed(deltas: Dictionary, new_allocated: Dictionary, remaining_points: int)
signal stat_reset_confirmed(funding_source: String, free_remaining: int, scrolls_remaining: int)
signal panel_closed

const SLOT_ORDER := [
	{"id": "head", "label": "Head"},
	{"id": "chest", "label": "Chest"},
	{"id": "legs", "label": "Legs"},
	{"id": "hands", "label": "Hands"},
	{"id": "feet", "label": "Feet"},
	{"id": "belt", "label": "Belt"},
	{"id": "cape", "label": "Cape"},
	{"id": "main_hand", "label": "Main Hand"},
	{"id": "off_hand", "label": "Off Hand"},
	{"id": "necklace", "label": "Necklace"},
	{"id": "ring_1", "label": "Left Ring"},
	{"id": "ring_2", "label": "Right Ring"},
]

const RARITY_COLORS := {
	"common": Color(0.75, 0.78, 0.84),
	"uncommon": Color(0.32, 0.88, 0.50),
	"rare": Color(0.28, 0.68, 1.00),
	"epic": Color(0.72, 0.35, 1.00),
	"legendary": Color(1.00, 0.78, 0.22),
}

const MAX_PRIMARY_STAT := 99
const DEFAULT_FREE_RESETS := 3

var _char_data: Dictionary = {
	"id": 0,
	"name": "Adventurer",
	"title": "Dawn Seeker",
	"class": "warrior",
	"job_name": "Vanguard (Job 1)",
	"base_level": 1,
	"job_level": 1,
	"base_exp": 0,
	"exp_to_next": 100,
	"guild_name": "None",
	"stat_points": 0,
	"skill_points": 3,
	"gender": "male",
	"model_style": "",
	"free_stat_resets_remaining": 3,
	"stat_reset_scroll_count": 0,
}
var _allocated: Dictionary = {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0}
var _pending: Dictionary = {"str": 0, "agi": 0, "vit": 0, "int": 0, "dex": 0, "luk": 0}
var _equipped: Dictionary = {}
var _world_player_model: Node3D
var _selected_slot: String = "chest"

# UI Nodes
var _identity_lbl: Label
var _exp_bar: ProgressBar
var _exp_lbl: Label
var _bp_lbl: Label
var _avail_pts_lbl: Label
var _free_reset_lbl: Label
var _primary_vbox: VBoxContainer
var _combat_vbox: VBoxContainer
var _set_lbl: Label
var _status_lbl: Label
var _confirm_alloc_btn: Button
var _discard_alloc_btn: Button
var _reset_stats_btn: Button
var _slot_buttons: Dictionary = {}
var _detail_lbl: Label
var _unequip_btn: Button

# Confirmation Dialog Overlay
var _dialog_backdrop: ColorRect
var _dialog_title: Label
var _dialog_body: Label
var _dialog_confirm_btn: Button
var _dialog_cancel_btn: Button
var _dialog_mode: String = "" # "allocate" | "reset"

# 3D Live Preview
var _preview_vp: SubViewport
var _preview_pivot: Node3D
var _preview_model: Node3D
var _preview_cam: Camera3D
var _preview_yaw: float = 0.0
var _preview_zoom: float = 3.1
var _dragging_preview: bool = false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	KenneyUIBridge.apply_theme(self)
	_build_ui()


func bind_character(char_data: Dictionary, equipped: Dictionary, world_model: Node3D = null) -> void:
	_char_data = char_data.duplicate(true)
	_equipped = equipped.duplicate(true)
	_world_player_model = world_model
	if _char_data.has("allocated_stats") and _char_data["allocated_stats"] is Dictionary:
		var alloc_src: Dictionary = _char_data["allocated_stats"]
		for k in StatBreakdownCalculator.PRIMARY_KEYS:
			_allocated[k] = maxi(0, int(alloc_src.get(k, 0)))
	_clear_pending()
	_rebuild_preview_character()
	refresh_all()


func open_profile(_tab_idx: int = 0) -> void:
	visible = true
	if _preview_model == null:
		_rebuild_preview_character()
	refresh_all()


func close_profile() -> void:
	_hide_dialog()
	visible = false
	panel_closed.emit()


func get_character_data() -> Dictionary:
	return _char_data.duplicate(true)


func get_allocated_stats() -> Dictionary:
	return _allocated.duplicate(true)


func get_pending_stats() -> Dictionary:
	return _pending.duplicate(true)


func get_pending_total() -> int:
	var s := 0
	for k in StatBreakdownCalculator.PRIMARY_KEYS:
		s += int(_pending.get(k, 0))
	return s


func get_remaining_unspent_points() -> int:
	return maxi(0, int(_char_data.get("stat_points", 0)) - get_pending_total())


func get_free_stat_resets_remaining() -> int:
	return clampi(int(_char_data.get("free_stat_resets_remaining", DEFAULT_FREE_RESETS)), 0, DEFAULT_FREE_RESETS)


func get_stat_reset_scroll_count() -> int:
	return maxi(0, int(_char_data.get("stat_reset_scroll_count", 0)))


func set_stat_reset_scroll_count(count: int) -> void:
	_char_data["stat_reset_scroll_count"] = maxi(0, count)
	refresh_all()


func get_preview_model() -> Node3D:
	return _preview_model


func add_pending_stat(stat_key: String, delta: int = 1) -> bool:
	var k := stat_key.to_lower()
	if not _pending.has(k) or delta == 0:
		return false
	if delta > 0:
		if get_remaining_unspent_points() < delta:
			return false
		var cur_total := 5 + int(_allocated[k]) + int(_pending[k])
		if cur_total + delta > MAX_PRIMARY_STAT:
			return false
		_pending[k] = int(_pending[k]) + delta
	else:
		var remove_amt := mini(int(_pending[k]), abs(delta))
		if remove_amt <= 0:
			return false
		_pending[k] = int(_pending[k]) - remove_amt
	refresh_all()
	return true


func discard_pending_allocation() -> void:
	_clear_pending()
	refresh_all()


func confirm_pending_allocation() -> Dictionary:
	var spent := get_pending_total()
	if spent <= 0:
		return {"ok": false, "reason": "No pending points to allocate."}
	var avail := int(_char_data.get("stat_points", 0))
	if spent > avail:
		return {"ok": false, "reason": "Insufficient stat points."}
	var deltas := _pending.duplicate(true)
	for k in StatBreakdownCalculator.PRIMARY_KEYS:
		_allocated[k] = int(_allocated[k]) + int(_pending[k])
	_char_data["stat_points"] = avail - spent
	_clear_pending()
	_hide_dialog()
	_sync_back_to_gateway()
	refresh_all()
	stat_allocation_confirmed.emit(deltas, _allocated.duplicate(true), int(_char_data["stat_points"]))
	return {"ok": true, "spent": spent, "remaining_points": int(_char_data["stat_points"]), "allocated": _allocated.duplicate(true)}


func execute_stat_reset() -> Dictionary:
	var free_left := get_free_stat_resets_remaining()
	var scrolls := get_stat_reset_scroll_count()
	var funding := ""
	if free_left > 0:
		funding = "free_reset"
		_char_data["free_stat_resets_remaining"] = free_left - 1
	elif scrolls > 0:
		funding = "reset_scroll"
		_char_data["stat_reset_scroll_count"] = scrolls - 1
	else:
		_set_status("No free stat resets remaining and no Stat Reset Scroll owned. Earn via 25,000G, dungeons, quests, or achievements.", KenneyUIBridge.COL_CRIMSON_HP)
		_hide_dialog()
		return {"ok": false, "reason": "No free resets or Stat Reset Scroll available."}

	var lv := maxi(1, int(_char_data.get("base_level", 1)))
	for k in StatBreakdownCalculator.PRIMARY_KEYS:
		_allocated[k] = 0
		_pending[k] = 0
	_char_data["stat_points"] = (lv - 1) * 5
	_hide_dialog()
	_sync_back_to_gateway()
	refresh_all()
	_set_status("Stats reset via %s! Refunded %d stat points." % ["Free Reset" if funding == "free_reset" else "Stat Reset Scroll", int(_char_data["stat_points"])], KenneyUIBridge.COL_EMERALD_OK)
	stat_reset_confirmed.emit(funding, get_free_stat_resets_remaining(), get_stat_reset_scroll_count())
	return {
		"ok": true,
		"funding_source": funding,
		"free_stat_resets_remaining": get_free_stat_resets_remaining(),
		"stat_reset_scroll_count": get_stat_reset_scroll_count(),
		"stat_points": int(_char_data["stat_points"]),
	}


func equip_item(slot_name: String, item_id: String, enhancement_level: int = 0) -> Dictionary:
	var cid := _get_class_id()
	if not EquipmentAppearanceManager.is_class_compatible(item_id, cid):
		return {"ok": false, "message": "Item not compatible with class %s." % cid}
	var def := EquipmentAppearanceManager.get_armor_def(item_id)
	var it := ItemCatalog.get_item(item_id)
	var rarity := str(def.get("rarity", it.rarity if it != null else "common"))
	_equipped[slot_name] = {
		"item_id": item_id,
		"enhancement_level": clampi(enhancement_level, 0, 10),
		"rarity": rarity,
	}
	_apply_3d_appearance()
	_sync_back_to_gateway()
	refresh_all()
	equipment_changed.emit(_equipped.duplicate(true))
	return {"ok": true, "slot": slot_name, "item_id": item_id}


func unequip_slot(slot_name: String) -> void:
	if _equipped.has(slot_name):
		_equipped.erase(slot_name)
		_apply_3d_appearance()
		_sync_back_to_gateway()
		refresh_all()
		equipment_changed.emit(_equipped.duplicate(true))


func _clear_pending() -> void:
	for k in StatBreakdownCalculator.PRIMARY_KEYS:
		_pending[k] = 0


func _sync_back_to_gateway() -> void:
	if not is_inside_tree():
		return
	var gw := get_node_or_null("/root/AuthGateway")
	if gw == null or not (gw.get("selected_character") is Dictionary):
		return
	var ch: Dictionary = gw.get("selected_character")
	ch["unspent_stat_points"] = int(_char_data.get("stat_points", 0))
	ch["free_stat_resets_remaining"] = get_free_stat_resets_remaining()
	ch["stat_reset_scroll_count"] = get_stat_reset_scroll_count()
	for k in StatBreakdownCalculator.PRIMARY_KEYS:
		ch["stat_" + k] = 5 + int(_allocated.get(k, 0))
	ch["equipped_items"] = _equipped.duplicate(true)


func _apply_3d_appearance() -> void:
	if _preview_model != null and is_instance_valid(_preview_model):
		EquipmentAppearanceManager.apply_equipped_appearance(_preview_model, _equipped)
	if _world_player_model != null and is_instance_valid(_world_player_model):
		EquipmentAppearanceManager.apply_equipped_appearance(_world_player_model, _equipped)


func _get_class_id() -> String:
	return str(_char_data.get("class_id", _char_data.get("class", "warrior"))).to_lower()


func _rebuild_preview_character() -> void:
	if _preview_pivot == null:
		return
	for ch in _preview_pivot.get_children():
		ch.queue_free()
	var cid := _get_class_id()
	var app: Dictionary = _char_data.get("appearance", {}) if _char_data.get("appearance") is Dictionary else {}
	var gender := str(_char_data.get("gender", app.get("appearance_type", "male"))).to_lower()
	var style_id := str(_char_data.get("model_style", app.get("model_variant", "")))
	var resolved: Dictionary = CharacterModelRegistry.resolve(cid, gender, style_id)
	var path := str(resolved.get("path", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		push_warning("[CharacterProfilePanel] Missing model for class=%s gender=%s style=%s" % [cid, gender, style_id])
		return
	if ResourceLoader.exists(path):
		var ps := load(path) as PackedScene
		if ps != null:
			_preview_model = ps.instantiate() as Node3D
			_preview_pivot.add_child(_preview_model)
			CharacterModelRegistry.apply_modular_head_if_needed(_preview_model, resolved)
			_apply_3d_appearance()
			var wings_path := str(_char_data.get("equipped_wings", ""))
			if not wings_path.is_empty() and ResourceLoader.exists(wings_path):
				var wsc := load(wings_path) as PackedScene
				var skel := _preview_model.find_child("Skeleton3D", true, false) as Skeleton3D
				if wsc != null and skel != null:
					var chest_idx := skel.find_bone("chest")
					if chest_idx >= 0:
						var ba := BoneAttachment3D.new()
						ba.name = "PreviewDevilWings"
						ba.bone_name = skel.get_bone_name(chest_idx)
						skel.add_child(ba)
						var winst := wsc.instantiate() as Node3D
						if winst != null:
							winst.scale = Vector3.ONE * 1.9
							winst.position = Vector3(0.0, 0.15, -0.25)
							ba.add_child(winst)


func _effective_allocated() -> Dictionary:
	var out := {}
	for k in StatBreakdownCalculator.PRIMARY_KEYS:
		out[k] = int(_allocated.get(k, 0)) + int(_pending.get(k, 0))
	return out


func refresh_all() -> void:
	var cid := _get_class_id()
	var lv := maxi(1, int(_char_data.get("base_level", _char_data.get("level", 1))))
	var cur_bd := StatBreakdownCalculator.compute_full_breakdown(cid, lv, _allocated, _equipped)
	var eff_bd := StatBreakdownCalculator.compute_full_breakdown(cid, lv, _effective_allocated(), _equipped)
	var has_pending := get_pending_total() > 0

	var exp_cur := maxi(0, int(_char_data.get("base_exp", 0)))
	var exp_req := maxi(1, int(_char_data.get("exp_to_next", lv * lv * 100)))
	var exp_pct := clampf(float(exp_cur) / float(exp_req) * 100.0, 0.0, 100.0)

	if _identity_lbl != null:
		_identity_lbl.text = "%s\n«%s»\nClass: %s  |  %s\nBase Lv.%d  •  Job Lv.%d\nGuild: %s\nStat Pts: %d  •  Skill Pts: %d" % [
			str(_char_data.get("name", "Adventurer")),
			str(_char_data.get("title", "Dawn Seeker")),
			cid.capitalize(),
			str(_char_data.get("job_name", cid.capitalize() + " (Job 1)")),
			lv,
			maxi(1, int(_char_data.get("job_level", 1))),
			str(_char_data.get("guild_name", "None")),
			get_remaining_unspent_points(),
			maxi(0, int(_char_data.get("skill_points", 0))),
		]
	if _exp_bar != null:
		_exp_bar.max_value = 100.0
		_exp_bar.value = exp_pct
	if _exp_lbl != null:
		_exp_lbl.text = "EXP: %d / %d (%.1f%%)" % [exp_cur, exp_req, exp_pct]
	if _bp_lbl != null:
		_bp_lbl.text = "BATTLE POWER: %d" % int(eff_bd["battle_power"])
	if _avail_pts_lbl != null:
		_avail_pts_lbl.text = "Available Stat Points: %d  (Pending: %d)" % [get_remaining_unspent_points(), get_pending_total()]
	if _free_reset_lbl != null:
		_free_reset_lbl.text = "Free Stat Resets Remaining: %d/%d  •  Stat Reset Scrolls: %d" % [
			get_free_stat_resets_remaining(), DEFAULT_FREE_RESETS, get_stat_reset_scroll_count()
		]
	if _confirm_alloc_btn != null:
		_confirm_alloc_btn.disabled = not has_pending
	if _discard_alloc_btn != null:
		_discard_alloc_btn.disabled = not has_pending

	# Primary stats rows with - / + pending controls
	if _primary_vbox != null:
		for ch in _primary_vbox.get_children():
			ch.queue_free()
		var p: Dictionary = cur_bd["primary"]
		for k in StatBreakdownCalculator.PRIMARY_KEYS:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			var pend := int(_pending.get(k, 0))
			var lbl := Label.new()
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var pend_str := ("  (+%d)" % pend) if pend > 0 else ""
			lbl.text = "%s: %d%s  [B:%d E:%d +%d S:%d]" % [
				k.to_upper(), int(p["total"][k]), pend_str,
				int(p["base"][k]), int(p["equipment"][k]), int(p["enhancement"][k]), int(p["set"][k])
			]
			lbl.add_theme_font_size_override("font_size", 12)
			lbl.add_theme_color_override("font_color", KenneyUIBridge.COL_GOLD_BRIGHT if pend > 0 else KenneyUIBridge.COL_TEXT_PRIMARY)
			row.add_child(lbl)

			var sub_btn := Button.new()
			sub_btn.text = "-"
			sub_btn.custom_minimum_size = Vector2(28, 24)
			sub_btn.disabled = pend <= 0
			KenneyUIBridge.style_button(sub_btn, "danger")
			var key_sub: String = k
			sub_btn.pressed.connect(func() -> void: add_pending_stat(key_sub, -1))
			row.add_child(sub_btn)

			var add_btn := Button.new()
			add_btn.text = "+"
			add_btn.custom_minimum_size = Vector2(28, 24)
			add_btn.disabled = get_remaining_unspent_points() <= 0
			KenneyUIBridge.style_button(add_btn, "confirm")
			var key_add: String = k
			add_btn.pressed.connect(func() -> void: add_pending_stat(key_add, 1))
			row.add_child(add_btn)
			_primary_vbox.add_child(row)

	# Derived combat stats with live pending delta preview
	if _combat_vbox != null:
		for ch in _combat_vbox.get_children():
			ch.queue_free()
		var c0: Dictionary = cur_bd["combat"]["total"]
		var c1: Dictionary = eff_bd["combat"]["total"]
		var rows := [
			["Max HP", "hp", ""],
			["Max MP", "sp", ""],
			["Physical ATK", "attack", ""],
			["Magical ATK", "magic_attack", ""],
			["Physical DEF", "defense", ""],
			["Magical DEF", "magic_defense", ""],
			["Accuracy", "accuracy", ""],
			["Evasion", "evasion", ""],
			["Crit Chance", "crit_rate", "%"],
			["Crit Damage", "crit_damage", "%"],
			["Attack Speed", "attack_speed", "%"],
			["Move Speed", "move_speed", ""],
		]
		for r in rows:
			var k: String = r[1]
			var v0 := int(c0.get(k, 0))
			var v1 := int(c1.get(k, 0))
			var diff := v1 - v0
			var cl := Label.new()
			cl.text = "%s: %d%s%s" % [r[0], v0, r[2], ("  →  %d%s (+%d)" % [v1, r[2], diff]) if diff > 0 else ""]
			cl.add_theme_font_size_override("font_size", 12)
			cl.add_theme_color_override("font_color", KenneyUIBridge.COL_EMERALD_OK if diff > 0 else Color(0.80, 0.88, 0.98))
			_combat_vbox.add_child(cl)

	if _set_lbl != null:
		var sets: Array = eff_bd["active_sets"]
		if sets.is_empty():
			_set_lbl.text = "Set Bonuses: Equip 2+ matching pieces to activate."
		else:
			var parts: Array[String] = []
			for s in sets:
				var unlocked: Array = s["active_bonuses"]
				parts.append("%s (%dpc): %s" % [s["name"], int(s["equipped_count"]), ", ".join(unlocked) if unlocked.size() > 0 else "Need 2pc"])
			_set_lbl.text = "Active Sets: " + " | ".join(parts)

	# 12 Visual Equipment Slots
	for sdef in SLOT_ORDER:
		var sid: String = sdef["id"]
		if not _slot_buttons.has(sid):
			continue
		var btn: Button = _slot_buttons[sid]
		if _equipped.has(sid):
			var eq: Variant = _equipped[sid]
			var iid := str(eq.get("item_id", "")) if eq is Dictionary else str(eq)
			var enh := int(eq.get("enhancement_level", 0)) if eq is Dictionary else 0
			var adef := EquipmentAppearanceManager.get_armor_def(iid)
			var it := ItemCatalog.get_item(iid)
			var nm := str(adef.get("name", it.item_name if it != null else iid))
			var rar := str(adef.get("rarity", eq.get("rarity", it.rarity if it != null else "common") if eq is Dictionary else "common")).to_lower()
			var rcol: Color = RARITY_COLORS.get(rar, RARITY_COLORS["common"])
			var short_nm := nm.substr(0, 14) + ("…" if nm.length() > 14 else "")
			btn.text = "%s\n%s%s" % [sdef["label"], short_nm, (" +%d" % enh) if enh > 0 else ""]
			btn.tooltip_text = "%s%s\nRarity: %s\nSlot: %s" % [nm, (" +%d" % enh) if enh > 0 else "", rar.capitalize(), sdef["label"]]
			if it != null and not it.icon_path.is_empty() and ResourceLoader.exists(it.icon_path):
				btn.icon = load(it.icon_path) as Texture2D
			else:
				btn.icon = null
			var sb := KenneyUIBridge.make_panel_style(true, rcol)
			btn.add_theme_stylebox_override("normal", sb)
			btn.add_theme_color_override("font_color", rcol)
		else:
			btn.text = "%s\n[Empty]" % sdef["label"]
			btn.tooltip_text = "%s — Empty Slot" % sdef["label"]
			btn.icon = null
			var sb_empty := KenneyUIBridge.make_panel_style(false, Color(0.32, 0.36, 0.46, 0.65))
			btn.add_theme_stylebox_override("normal", sb_empty)
			btn.add_theme_color_override("font_color", KenneyUIBridge.COL_TEXT_MUTED)

	_refresh_slot_detail()


func _refresh_slot_detail() -> void:
	if _detail_lbl == null:
		return
	if _equipped.has(_selected_slot):
		var eq: Variant = _equipped[_selected_slot]
		var iid := str(eq.get("item_id", "")) if eq is Dictionary else str(eq)
		var enh := int(eq.get("enhancement_level", 0)) if eq is Dictionary else 0
		var adef := EquipmentAppearanceManager.get_armor_def(iid)
		var it := ItemCatalog.get_item(iid)
		var nm := str(adef.get("name", it.item_name if it != null else iid))
		var rar := str(adef.get("rarity", it.rarity if it != null else "common")).capitalize()
		_detail_lbl.text = "Selected [%s]: %s%s (%s) — Active on 3D Character" % [_selected_slot.to_upper(), nm, (" +%d" % enh) if enh > 0 else "", rar]
		if _unequip_btn != null:
			_unequip_btn.disabled = false
	else:
		_detail_lbl.text = "Selected [%s]: Empty slot — Click an inventory item to equip." % _selected_slot.to_upper()
		if _unequip_btn != null:
			_unequip_btn.disabled = true


func _open_allocate_dialog() -> void:
	if get_pending_total() <= 0:
		return
	var cid := _get_class_id()
	var lv := maxi(1, int(_char_data.get("base_level", _char_data.get("level", 1))))
	var cur_bd := StatBreakdownCalculator.compute_full_breakdown(cid, lv, _allocated, _equipped)
	var eff_bd := StatBreakdownCalculator.compute_full_breakdown(cid, lv, _effective_allocated(), _equipped)
	var c0: Dictionary = cur_bd["combat"]["total"]
	var c1: Dictionary = eff_bd["combat"]["total"]
	var lines: Array[String] = ["Points to spend: %d (Remaining after: %d)\n" % [get_pending_total(), get_remaining_unspent_points()]]
	for k in StatBreakdownCalculator.PRIMARY_KEYS:
		var d := int(_pending.get(k, 0))
		if d > 0:
			lines.append("%s: %d → %d (+%d)" % [k.to_upper(), int(cur_bd["primary"]["total"][k]), int(eff_bd["primary"]["total"][k]), d])
	lines.append("\nResulting HP: %d → %d   |   MP: %d → %d" % [int(c0["hp"]), int(c1["hp"]), int(c0["sp"]), int(c1["sp"])])
	lines.append("Resulting PATK: %d → %d   |   MATK: %d → %d" % [int(c0["attack"]), int(c1["attack"]), int(c0["magic_attack"]), int(c1["magic_attack"])])
	_show_dialog("allocate", "CONFIRM STAT ALLOCATION", "\n".join(lines), "CONFIRM", "GO BACK")


func _open_reset_dialog() -> void:
	var free_left := get_free_stat_resets_remaining()
	var scrolls := get_stat_reset_scroll_count()
	var lv := maxi(1, int(_char_data.get("base_level", 1)))
	var refund := (lv - 1) * 5
	var funding_line := ""
	if free_left > 0:
		funding_line = "Cost: 1 Free Stat Reset (%d/%d remaining before reset)" % [free_left, DEFAULT_FREE_RESETS]
	elif scrolls > 0:
		funding_line = "Cost: 1 Stat Reset Scroll (%d in inventory)" % scrolls
	else:
		funding_line = "No Free Resets or Stat Reset Scrolls available!\nObtain Stat Reset Scrolls via earned Gold (25,000G), dungeons, quests, or achievements.\n(Direct real-money checkout is unavailable until payment provider credentials are configured.)"
	var body := "%s\n\nAll allocated primary stats will return to default (5) and refund %d unspent Stat Points.\nBase Level, EXP, Equipment, Skills, Inventory, Quests, Pets, and Mounts are preserved.\n\nWARNING: This action cannot be undone once confirmed." % [funding_line, refund]
	_show_dialog("reset", "CONFIRM STAT RESET", body, "CONFIRM RESET", "CANCEL")
	if _dialog_confirm_btn != null:
		_dialog_confirm_btn.disabled = (free_left <= 0 and scrolls <= 0)


func _show_dialog(mode: String, title: String, body: String, ok_label: String, cancel_label: String) -> void:
	_dialog_mode = mode
	if _dialog_title != null:
		_dialog_title.text = title
	if _dialog_body != null:
		_dialog_body.text = body
	if _dialog_confirm_btn != null:
		_dialog_confirm_btn.text = ok_label
		_dialog_confirm_btn.disabled = false
	if _dialog_cancel_btn != null:
		_dialog_cancel_btn.text = cancel_label
	if _dialog_backdrop != null:
		_dialog_backdrop.visible = true


func _hide_dialog() -> void:
	_dialog_mode = ""
	if _dialog_backdrop != null:
		_dialog_backdrop.visible = false


func _on_dialog_confirm() -> void:
	if _dialog_mode == "allocate":
		confirm_pending_allocation()
	elif _dialog_mode == "reset":
		execute_stat_reset()


func _set_status(msg: String, col: Color = KenneyUIBridge.COL_GOLD_BRIGHT) -> void:
	if _status_lbl != null:
		_status_lbl.text = msg
		_status_lbl.add_theme_color_override("font_color", col)


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.02, 0.03, 0.06, 0.78)
	add_child(backdrop)

	var frame := PanelContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = 36
	frame.offset_top = 24
	frame.offset_right = -36
	frame.offset_bottom = -24
	frame.add_theme_stylebox_override("panel", KenneyUIBridge.make_panel_style(false, KenneyUIBridge.COL_GOLD))
	add_child(frame)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 10)
	frame.add_child(root_v)

	# Header
	var header := HBoxContainer.new()
	root_v.add_child(header)
	var title := Label.new()
	title.text = "CHARACTER PROFILE & EQUIPMENT"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", KenneyUIBridge.COL_GOLD_BRIGHT)
	header.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "✕ CLOSE"
	KenneyUIBridge.style_button(close_btn, "danger")
	close_btn.pressed.connect(close_profile)
	header.add_child(close_btn)

	# 3-Column Body
	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 12)
	root_v.add_child(cols)

	# LEFT COLUMN — Character Information
	var left_panel := PanelContainer.new()
	left_panel.custom_minimum_size = Vector2(260, 0)
	left_panel.add_theme_stylebox_override("panel", KenneyUIBridge.make_panel_style(true))
	cols.add_child(left_panel)
	var left_v := VBoxContainer.new()
	left_v.add_theme_constant_override("separation", 8)
	left_panel.add_child(left_v)

	_identity_lbl = Label.new()
	_identity_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_identity_lbl.add_theme_font_size_override("font_size", 13)
	left_v.add_child(_identity_lbl)

	_exp_lbl = Label.new()
	_exp_lbl.add_theme_font_size_override("font_size", 11)
	_exp_lbl.add_theme_color_override("font_color", KenneyUIBridge.COL_GOLD)
	left_v.add_child(_exp_lbl)

	_exp_bar = ProgressBar.new()
	_exp_bar.custom_minimum_size = Vector2(0, 14)
	_exp_bar.show_percentage = false
	KenneyUIBridge.style_progress_bar(_exp_bar, "gold")
	left_v.add_child(_exp_bar)

	_bp_lbl = Label.new()
	_bp_lbl.add_theme_font_size_override("font_size", 16)
	_bp_lbl.add_theme_color_override("font_color", KenneyUIBridge.COL_GOLD_BRIGHT)
	left_v.add_child(_bp_lbl)

	_set_lbl = Label.new()
	_set_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_set_lbl.add_theme_font_size_override("font_size", 11)
	_set_lbl.add_theme_color_override("font_color", KenneyUIBridge.COL_TEXT_MUTED)
	left_v.add_child(_set_lbl)

	# CENTER COLUMN — Framed 3D Full-Body Character Preview
	var center_panel := PanelContainer.new()
	center_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_panel.add_theme_stylebox_override("panel", KenneyUIBridge.make_panel_style(true))
	cols.add_child(center_panel)
	var center_v := VBoxContainer.new()
	center_panel.add_child(center_v)

	var vpc := SubViewportContainer.new()
	vpc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vpc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vpc.stretch = true
	vpc.gui_input.connect(_on_preview_gui_input)
	center_v.add_child(vpc)

	_preview_vp = SubViewport.new()
	_preview_vp.own_world_3d = true
	_preview_vp.transparent_bg = true
	_preview_vp.size = Vector2i(360, 380)
	vpc.add_child(_preview_vp)

	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.07, 0.13, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.80, 0.92)
	env.ambient_light_energy = 0.9
	env_node.environment = env
	_preview_vp.add_child(env_node)

	var key_light := DirectionalLight3D.new()
	key_light.rotation_degrees = Vector3(-35.0, 28.0, 0.0)
	key_light.light_energy = 1.4
	_preview_vp.add_child(key_light)

	_preview_pivot = Node3D.new()
	_preview_vp.add_child(_preview_pivot)

	_preview_cam = Camera3D.new()
	_preview_cam.look_at_from_position(Vector3(0.0, 1.05, _preview_zoom), Vector3(0.0, 0.95, 0.0), Vector3.UP)
	_preview_vp.add_child(_preview_cam)

	var cam_bar := HBoxContainer.new()
	cam_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	cam_bar.add_theme_constant_override("separation", 6)
	center_v.add_child(cam_bar)
	for ctrl_def in [["⟲", -0.45, 0.0], ["⟳", 0.45, 0.0], ["Zoom +", 0.0, -0.35], ["Zoom -", 0.0, 0.35]]:
		var b := Button.new()
		b.text = str(ctrl_def[0])
		KenneyUIBridge.style_button(b, "default")
		var dyaw: float = float(ctrl_def[1])
		var dzoom: float = float(ctrl_def[2])
		b.pressed.connect(func() -> void: _adjust_preview_camera(dyaw, dzoom))
		cam_bar.add_child(b)

	# RIGHT COLUMN — Primary Stats, Pending Allocation, Derived Stats & Free/Paid Resets
	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(360, 0)
	right_panel.add_theme_stylebox_override("panel", KenneyUIBridge.make_panel_style(true))
	cols.add_child(right_panel)
	var right_scroll := ScrollContainer.new()
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.add_child(right_scroll)
	var right_v := VBoxContainer.new()
	right_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_v.add_theme_constant_override("separation", 6)
	right_scroll.add_child(right_v)

	_avail_pts_lbl = Label.new()
	_avail_pts_lbl.add_theme_font_size_override("font_size", 13)
	_avail_pts_lbl.add_theme_color_override("font_color", KenneyUIBridge.COL_GOLD_BRIGHT)
	right_v.add_child(_avail_pts_lbl)

	_primary_vbox = VBoxContainer.new()
	_primary_vbox.add_theme_constant_override("separation", 4)
	right_v.add_child(_primary_vbox)

	var alloc_bar := HBoxContainer.new()
	alloc_bar.add_theme_constant_override("separation", 6)
	right_v.add_child(alloc_bar)
	_confirm_alloc_btn = Button.new()
	_confirm_alloc_btn.text = "CONFIRM ALLOCATION"
	_confirm_alloc_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	KenneyUIBridge.style_button(_confirm_alloc_btn, "confirm")
	_confirm_alloc_btn.pressed.connect(_open_allocate_dialog)
	alloc_bar.add_child(_confirm_alloc_btn)

	_discard_alloc_btn = Button.new()
	_discard_alloc_btn.text = "DISCARD"
	KenneyUIBridge.style_button(_discard_alloc_btn, "default")
	_discard_alloc_btn.pressed.connect(discard_pending_allocation)
	alloc_bar.add_child(_discard_alloc_btn)

	_free_reset_lbl = Label.new()
	_free_reset_lbl.add_theme_font_size_override("font_size", 11)
	_free_reset_lbl.add_theme_color_override("font_color", KenneyUIBridge.COL_GOLD)
	right_v.add_child(_free_reset_lbl)

	_reset_stats_btn = Button.new()
	_reset_stats_btn.text = "RESET STATS"
	KenneyUIBridge.style_button(_reset_stats_btn, "danger")
	_reset_stats_btn.pressed.connect(_open_reset_dialog)
	right_v.add_child(_reset_stats_btn)

	var sep := HSeparator.new()
	right_v.add_child(sep)
	var der_hdr := Label.new()
	der_hdr.text = "DERIVED COMBAT STATISTICS"
	der_hdr.add_theme_font_size_override("font_size", 12)
	der_hdr.add_theme_color_override("font_color", KenneyUIBridge.COL_GOLD)
	right_v.add_child(der_hdr)

	_combat_vbox = VBoxContainer.new()
	_combat_vbox.add_theme_constant_override("separation", 2)
	right_v.add_child(_combat_vbox)

	# BOTTOM SECTION — 12 Visual Equipment Slots + Inspect Strip
	var eq_panel := PanelContainer.new()
	eq_panel.add_theme_stylebox_override("panel", KenneyUIBridge.make_panel_style(true))
	root_v.add_child(eq_panel)
	var eq_v := VBoxContainer.new()
	eq_v.add_theme_constant_override("separation", 6)
	eq_panel.add_child(eq_v)

	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	eq_v.add_child(grid)
	for sdef in SLOT_ORDER:
		var sid: String = sdef["id"]
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(140, 46)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.expand_icon = true
		btn.add_theme_font_size_override("font_size", 11)
		var slot_copy: String = sid
		btn.pressed.connect(func() -> void:
			_selected_slot = slot_copy
			_refresh_slot_detail()
		)
		grid.add_child(btn)
		_slot_buttons[sid] = btn

	var detail_bar := HBoxContainer.new()
	detail_bar.add_theme_constant_override("separation", 10)
	eq_v.add_child(detail_bar)
	_detail_lbl = Label.new()
	_detail_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail_lbl.add_theme_font_size_override("font_size", 12)
	detail_bar.add_child(_detail_lbl)
	_unequip_btn = Button.new()
	_unequip_btn.text = "UNEQUIP"
	KenneyUIBridge.style_button(_unequip_btn, "danger")
	_unequip_btn.pressed.connect(func() -> void: unequip_slot(_selected_slot))
	detail_bar.add_child(_unequip_btn)

	_status_lbl = Label.new()
	_status_lbl.add_theme_font_size_override("font_size", 12)
	root_v.add_child(_status_lbl)

	# Modal Confirmation Dialog Overlay
	_dialog_backdrop = ColorRect.new()
	_dialog_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dialog_backdrop.color = Color(0.01, 0.02, 0.05, 0.80)
	_dialog_backdrop.visible = false
	add_child(_dialog_backdrop)

	var dlg_box := PanelContainer.new()
	dlg_box.set_anchors_preset(Control.PRESET_CENTER)
	dlg_box.offset_left = -260
	dlg_box.offset_right = 260
	dlg_box.offset_top = -170
	dlg_box.offset_bottom = 170
	dlg_box.add_theme_stylebox_override("panel", KenneyUIBridge.make_panel_style(false, KenneyUIBridge.COL_GOLD_BRIGHT))
	_dialog_backdrop.add_child(dlg_box)

	var dlg_v := VBoxContainer.new()
	dlg_v.add_theme_constant_override("separation", 12)
	dlg_box.add_child(dlg_v)
	_dialog_title = Label.new()
	_dialog_title.add_theme_font_size_override("font_size", 18)
	_dialog_title.add_theme_color_override("font_color", KenneyUIBridge.COL_GOLD_BRIGHT)
	dlg_v.add_child(_dialog_title)
	_dialog_body = Label.new()
	_dialog_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialog_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dialog_body.add_theme_font_size_override("font_size", 13)
	dlg_v.add_child(_dialog_body)
	var dlg_btns := HBoxContainer.new()
	dlg_btns.alignment = BoxContainer.ALIGNMENT_END
	dlg_btns.add_theme_constant_override("separation", 10)
	dlg_v.add_child(dlg_btns)
	_dialog_cancel_btn = Button.new()
	_dialog_cancel_btn.text = "GO BACK"
	KenneyUIBridge.style_button(_dialog_cancel_btn, "default")
	_dialog_cancel_btn.pressed.connect(_hide_dialog)
	dlg_btns.add_child(_dialog_cancel_btn)
	_dialog_confirm_btn = Button.new()
	_dialog_confirm_btn.text = "CONFIRM"
	KenneyUIBridge.style_button(_dialog_confirm_btn, "confirm")
	_dialog_confirm_btn.pressed.connect(_on_dialog_confirm)
	dlg_btns.add_child(_dialog_confirm_btn)


func _on_preview_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_dragging_preview = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_adjust_preview_camera(0.0, -0.25)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_adjust_preview_camera(0.0, 0.25)
	elif event is InputEventMouseMotion and _dragging_preview:
		_adjust_preview_camera((event as InputEventMouseMotion).relative.x * 0.015, 0.0)


func _adjust_preview_camera(delta_yaw: float, delta_zoom: float) -> void:
	_preview_yaw += delta_yaw
	_preview_zoom = clampf(_preview_zoom + delta_zoom, 1.8, 5.2)
	if _preview_pivot != null:
		_preview_pivot.rotation.y = _preview_yaw
	if _preview_cam != null:
		_preview_cam.look_at_from_position(Vector3(0.0, 1.05, _preview_zoom), Vector3(0.0, 0.95, 0.0), Vector3.UP)
