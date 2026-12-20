class_name RaidHud
extends Control
## Premium Chronicles of Etheria World Boss & Raid HUD + Raid Lobby Modal.
## Palette: Dark Obsidian, Deep Navy, Antique Gold, Violet, Crimson, Cyan.

signal raid_panel_closed

const BOSS_BAR_FRAME_TEX := "res://assets/ui/classic_dark_fantasy/Classic Dark Fantasy RPG UI Kit/png/hud_bars_globes/boss_bar_frame.png"

var _mgr: RaidInstanceManager
var _boss: VorathDragonBoss
var _char_id: int = 1
var _char_name: String = "Hero"
var _char_class: String = "Warrior"
var _active_instance_id: String = ""

# Top-center Boss HUD
var _boss_hud_box: PanelContainer
var _boss_name_lbl: Label
var _boss_phase_lbl: Label
var _boss_target_lbl: Label
var _boss_enrage_lbl: Label
var _boss_hp_bar: ProgressBar
var _boss_hp_lbl: Label
var _cast_bar_box: VBoxContainer
var _cast_lbl: Label
var _cast_bar: ProgressBar
var _warning_banner: PanelContainer
var _warning_lbl: Label

# Left Raid Party Grid (supports 5-20 players)
var _party_box: PanelContainer
var _party_grid: GridContainer

# Modal Lobby / World Boss / History
var _modal_bg: ColorRect
var _tab_container: TabContainer
var _size_opt: OptionButton
var _diff_opt: OptionButton
var _loot_opt: OptionButton
var _lobby_status_lbl: Label
var _lobby_members_box: VBoxContainer
var _wb_status_lbl: Label
var _history_lbl: Label

var _cast_duration: float = 0.0
var _cast_elapsed: float = 0.0
var _warning_timer: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_boss_hud()
	_build_party_list()
	_build_raid_lobby_modal()


func bind_manager(mgr: RaidInstanceManager, char_id: int, char_name: String, char_class: String) -> void:
	_mgr = mgr
	_char_id = char_id
	_char_name = char_name
	_char_class = char_class
	if _mgr != null:
		if not _mgr.raid_updated.is_connected(_on_raid_updated):
			_mgr.raid_updated.connect(_on_raid_updated)
		if not _mgr.world_boss_updated.is_connected(_on_world_boss_updated):
			_mgr.world_boss_updated.connect(_on_world_boss_updated)
		_on_world_boss_updated(_mgr.get_world_boss_status())


func bind_boss(boss: VorathDragonBoss) -> void:
	_boss = boss
	if _boss == null:
		_boss_hud_box.visible = false
		return
	_boss_hud_box.visible = true
	_boss_name_lbl.text = _boss.target_name.to_upper()
	_update_boss_hp(_boss.current_hp, _boss.max_hp)
	if not _boss.hp_changed.is_connected(_update_boss_hp):
		_boss.hp_changed.connect(_update_boss_hp)
	if not _boss.phase_changed.is_connected(_on_boss_phase_changed):
		_boss.phase_changed.connect(_on_boss_phase_changed)
	if not _boss.telegraph_started.is_connected(_on_boss_telegraph):
		_boss.telegraph_started.connect(_on_boss_telegraph)
	if not _boss.boss_staggered.is_connected(_on_boss_staggered):
		_boss.boss_staggered.connect(_on_boss_staggered)


func open_lobby() -> void:
	if _modal_bg != null:
		_modal_bg.visible = true
	if _mgr != null:
		_on_world_boss_updated(_mgr.get_world_boss_status())
		_refresh_history()


func close_lobby() -> void:
	if _modal_bg != null:
		_modal_bg.visible = false
	raid_panel_closed.emit()


func _process(delta: float) -> void:
	if _boss != null and is_instance_valid(_boss) and _boss_hud_box.visible:
		_boss_target_lbl.text = "Target: %s" % _boss.get_current_target_name()
		var mins := int(_boss.enrage_remaining) / 60
		var secs := int(_boss.enrage_remaining) % 60
		_boss_enrage_lbl.text = "Enrage: %02d:%02d" % [mins, secs]
		if _cast_duration > 0.0:
			_cast_elapsed += delta
			_cast_bar.value = clampf(_cast_elapsed / _cast_duration, 0.0, 1.0) * 100.0
			if _cast_elapsed >= _cast_duration:
				_cast_duration = 0.0
				_cast_bar_box.visible = false
	if _warning_timer > 0.0:
		_warning_timer -= delta
		if _warning_timer <= 0.0 and _warning_banner != null:
			_warning_banner.visible = false


func _update_boss_hp(chp: int, mhp: int) -> void:
	if _boss_hp_bar == null:
		return
	_boss_hp_bar.max_value = maxf(1.0, float(mhp))
	_boss_hp_bar.value = float(chp)
	var pct := (float(chp) / maxf(1.0, float(mhp))) * 100.0
	_boss_hp_lbl.text = "%d / %d  (%.1f%%)" % [chp, mhp, pct]


func _on_boss_phase_changed(new_phase: int, phase_title: String, banner_text: String) -> void:
	if _boss_phase_lbl != null:
		_boss_phase_lbl.text = phase_title
	_show_warning(banner_text, Color(0.86, 0.72, 0.24), 4.2)


func _on_boss_telegraph(_aid: String, atk_name: String, warning_text: String, duration: float, interruptible: bool) -> void:
	_cast_duration = duration
	_cast_elapsed = 0.0
	_cast_bar_box.visible = true
	_cast_lbl.text = "%s%s" % [atk_name, "  [INTERRUPTIBLE!]" if interruptible else ""]
	_cast_lbl.add_theme_color_override("font_color", Color(0.38, 0.92, 1.0) if interruptible else Color(1.0, 0.45, 0.35))
	_show_warning(warning_text, Color(0.95, 0.26, 0.32), duration + 0.6)


func _on_boss_staggered(duration: float, interrupter: String) -> void:
	_cast_duration = 0.0
	_cast_bar_box.visible = false
	_show_warning("BOSS STAGGERED (%.1fs) by %s! +35%% Bonus Damage!" % [duration, interrupter], Color(0.38, 0.95, 0.62), 3.5)


func _show_warning(text: String, accent: Color, duration: float) -> void:
	if _warning_banner == null:
		return
	_warning_lbl.text = text
	_warning_lbl.add_theme_color_override("font_color", accent)
	_warning_banner.visible = true
	_warning_timer = duration


func _on_raid_updated(snap: Dictionary) -> void:
	_active_instance_id = str(snap.get("instance_id", ""))
	var parts: Dictionary = snap.get("participants", {})
	if _party_box != null:
		_party_box.visible = parts.size() > 0 and str(snap.get("state", "")) in ["lobby", "active"]
		for ch in _party_grid.get_children():
			ch.queue_free()
		_party_grid.columns = 2 if parts.size() > 5 else 1
		for p in parts.values():
			var cell := _make_party_cell(p)
			_party_grid.add_child(cell)
	if _lobby_status_lbl != null:
		_lobby_status_lbl.text = "Instance: %s  |  %s  |  %d/%d Raiders  |  Boss HP: %d" % [
			_active_instance_id,
			str(snap.get("difficulty", "normal")).to_upper(),
			parts.size(),
			int(snap.get("max_players", 10)),
			int(snap.get("boss_max_hp", 0)),
		]
	if _lobby_members_box != null:
		for ch in _lobby_members_box.get_children():
			ch.queue_free()
		for p in parts.values():
			var row := Label.new()
			var r_txt := "READY" if bool(p["is_ready"]) else "WAITING"
			var c_txt := "" if bool(p["connected"]) else " [DC]"
			row.text = "• %s (%s) — %s%s  |  DMG: %d  HEAL: %d  MECH: %d" % [
				p["name"], p["role_class"], r_txt, c_txt,
				int(p["damage_dealt"]), int(p["healing_done"]), int(p["mechanics_done"])
			]
			row.add_theme_font_size_override("font_size", 12)
			row.add_theme_color_override("font_color", Color(0.86, 0.92, 1.0))
			_lobby_members_box.add_child(row)


func _on_world_boss_updated(st: Dictionary) -> void:
	if _wb_status_lbl == null:
		return
	var pos: Vector3 = st.get("pos", Vector3(0, 0, -36))
	_wb_status_lbl.text = "%s\nStatus: %s  |  Phase: %d/4\nHP: %d / %d\nLocation: Asteria North Rift (%.0f, %.0f)\nRespawn Interval: %d min" % [
		str(st.get("boss_name", "Vorath, the Ancient Void Dragon")),
		str(st.get("status", "scheduled")).to_upper(),
		int(st.get("phase", 1)),
		int(st.get("current_hp", 0)),
		int(st.get("max_hp", 1)),
		pos.x, pos.z,
		int(st.get("respawn_interval_sec", 900)) / 60,
	]


func _refresh_history() -> void:
	if _history_lbl == null or _mgr == null:
		return
	var achs := _mgr.get_achievements(_char_id)
	var hist := _mgr.get_history()
	var txt := "Unlocked Raid Achievements (%d): %s\n\nRecent Raid Records:\n" % [
		achs.size(), ", ".join(achs) if achs.size() > 0 else "None yet"
	]
	if hist.is_empty():
		txt += "• No completed raids recorded this session."
	else:
		for h in hist.slice(0, 6):
			txt += "• %s | %s | %d players | %s | Deaths: %d\n" % [
				h["instance_id"], str(h["difficulty"]).to_upper(),
				int(h["player_count"]), str(h["outcome"]).to_upper(), int(h["deaths"])
			]
	_history_lbl.text = txt


func _make_party_cell(p: Dictionary) -> PanelContainer:
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(138, 34)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.08, 0.14, 0.88) if bool(p["alive"]) else Color(0.20, 0.06, 0.08, 0.88)
	sb.border_color = Color(0.75, 0.60, 0.25, 0.75) if bool(p["is_ready"]) else Color(0.35, 0.42, 0.56, 0.6)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(4)
	pc.add_theme_stylebox_override("panel", sb)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	pc.add_child(vb)

	var lbl := Label.new()
	var alive_tag := "" if bool(p["alive"]) else " [DEAD]"
	lbl.text = "%s (%s)%s" % [str(p["name"]).left(10), str(p["role_class"]).left(3), alive_tag]
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 1.0))
	vb.add_child(lbl)

	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(0, 6)
	bar.show_percentage = false
	bar.max_value = maxf(1.0, float(p.get("max_hp", 1000)))
	bar.value = float(p.get("hp", 1000)) if bool(p["alive"]) else 0.0
	vb.add_child(bar)
	return pc


func _build_boss_hud() -> void:
	_boss_hud_box = PanelContainer.new()
	_boss_hud_box.visible = false
	_boss_hud_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_hud_box.offset_left = -260
	_boss_hud_box.offset_right = 260
	_boss_hud_box.offset_top = 12
	_boss_hud_box.offset_bottom = 114
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.11, 0.90)
	sb.border_color = Color(0.84, 0.68, 0.28, 0.95)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_boss_hud_box.add_theme_stylebox_override("panel", sb)
	add_child(_boss_hud_box)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	_boss_hud_box.add_child(vb)

	var top := HBoxContainer.new()
	vb.add_child(top)
	_boss_name_lbl = Label.new()
	_boss_name_lbl.text = "VORATH, THE ANCIENT VOID DRAGON"
	_boss_name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_name_lbl.add_theme_font_size_override("font_size", 14)
	_boss_name_lbl.add_theme_color_override("font_color", Color(0.98, 0.85, 0.42))
	top.add_child(_boss_name_lbl)

	_boss_enrage_lbl = Label.new()
	_boss_enrage_lbl.text = "Enrage: 10:00"
	_boss_enrage_lbl.add_theme_font_size_override("font_size", 12)
	_boss_enrage_lbl.add_theme_color_override("font_color", Color(1.0, 0.48, 0.42))
	top.add_child(_boss_enrage_lbl)

	var sub := HBoxContainer.new()
	vb.add_child(sub)
	_boss_phase_lbl = Label.new()
	_boss_phase_lbl.text = "PHASE 1 — AWAKENING"
	_boss_phase_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_phase_lbl.add_theme_font_size_override("font_size", 11)
	_boss_phase_lbl.add_theme_color_override("font_color", Color(0.76, 0.56, 1.0))
	sub.add_child(_boss_phase_lbl)

	_boss_target_lbl = Label.new()
	_boss_target_lbl.text = "Target: Unengaged"
	_boss_target_lbl.add_theme_font_size_override("font_size", 11)
	_boss_target_lbl.add_theme_color_override("font_color", Color(0.55, 0.90, 1.0))
	sub.add_child(_boss_target_lbl)

	_boss_hp_bar = ProgressBar.new()
	_boss_hp_bar.custom_minimum_size = Vector2(0, 18)
	_boss_hp_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.68, 0.14, 0.36)
	fill.set_corner_radius_all(4)
	_boss_hp_bar.add_theme_stylebox_override("fill", fill)
	vb.add_child(_boss_hp_bar)

	_boss_hp_lbl = Label.new()
	_boss_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp_lbl.add_theme_font_size_override("font_size", 11)
	_boss_hp_lbl.add_theme_color_override("font_color", Color(0.96, 0.94, 0.98))
	vb.add_child(_boss_hp_lbl)

	_cast_bar_box = VBoxContainer.new()
	_cast_bar_box.visible = false
	vb.add_child(_cast_bar_box)
	_cast_lbl = Label.new()
	_cast_lbl.add_theme_font_size_override("font_size", 11)
	_cast_bar_box.add_child(_cast_lbl)
	_cast_bar = ProgressBar.new()
	_cast_bar.custom_minimum_size = Vector2(0, 8)
	_cast_bar.show_percentage = false
	_cast_bar_box.add_child(_cast_bar)

	_warning_banner = PanelContainer.new()
	_warning_banner.visible = false
	_warning_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_warning_banner.offset_left = -270
	_warning_banner.offset_right = 270
	_warning_banner.offset_top = 122
	_warning_banner.offset_bottom = 156
	var wsb := StyleBoxFlat.new()
	wsb.bg_color = Color(0.14, 0.04, 0.09, 0.92)
	wsb.border_color = Color(0.95, 0.25, 0.35)
	wsb.set_border_width_all(2)
	wsb.set_corner_radius_all(6)
	_warning_banner.add_theme_stylebox_override("panel", wsb)
	add_child(_warning_banner)
	_warning_lbl = Label.new()
	_warning_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warning_lbl.add_theme_font_size_override("font_size", 13)
	_warning_banner.add_child(_warning_lbl)


func _build_party_list() -> void:
	_party_box = PanelContainer.new()
	_party_box.visible = false
	_party_box.set_anchors_preset(Control.PRESET_CENTER_LEFT)
	_party_box.offset_left = 12
	_party_box.offset_top = -140
	_party_box.offset_right = 304
	_party_box.offset_bottom = 140
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.06, 0.11, 0.80)
	sb.border_color = Color(0.65, 0.52, 0.24, 0.70)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_party_box.add_theme_stylebox_override("panel", sb)
	add_child(_party_box)

	_party_grid = GridContainer.new()
	_party_grid.columns = 2
	_party_grid.add_theme_constant_override("h_separation", 4)
	_party_grid.add_theme_constant_override("v_separation", 4)
	_party_box.add_child(_party_grid)


func _build_raid_lobby_modal() -> void:
	_modal_bg = ColorRect.new()
	_modal_bg.visible = false
	_modal_bg.color = Color(0.02, 0.03, 0.06, 0.78)
	_modal_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_modal_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_modal_bg)

	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -330
	panel.offset_right = 330
	panel.offset_top = -230
	panel.offset_bottom = 230
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.06, 0.07, 0.13, 0.97)
	sb.border_color = Color(0.84, 0.68, 0.28)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)
	_modal_bg.add_child(panel)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	panel.add_child(root_vb)

	var hdr := HBoxContainer.new()
	root_vb.add_child(hdr)
	var title := Label.new()
	title.text = "WORLD BOSS & RAID SANCTUM — VORATH"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 17)
	title.add_theme_color_override("font_color", Color(0.98, 0.85, 0.42))
	hdr.add_child(title)
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.pressed.connect(close_lobby)
	hdr.add_child(close_btn)

	_tab_container = TabContainer.new()
	_tab_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vb.add_child(_tab_container)

	# TAB 1: RAID LOBBY
	var lobby_vb := VBoxContainer.new()
	lobby_vb.name = "Raid Lobby"
	lobby_vb.add_theme_constant_override("separation", 8)
	_tab_container.add_child(lobby_vb)

	var cfg_row := HBoxContainer.new()
	cfg_row.add_theme_constant_override("separation", 8)
	lobby_vb.add_child(cfg_row)
	_size_opt = OptionButton.new()
	for sz in RaidConfig.SUPPORTED_PARTY_SIZES:
		_size_opt.add_item("%d Players" % sz, sz)
	_size_opt.select(1) # Default 10 players
	cfg_row.add_child(_size_opt)

	_diff_opt = OptionButton.new()
	_diff_opt.add_item("Normal", 0)
	_diff_opt.add_item("Hard", 1)
	_diff_opt.add_item("Elite", 2)
	cfg_row.add_child(_diff_opt)

	_loot_opt = OptionButton.new()
	_loot_opt.add_item("Personal Loot", 0)
	_loot_opt.add_item("Party Loot", 1)
	_loot_opt.add_item("Contribution Bonus", 2)
	cfg_row.add_child(_loot_opt)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 8)
	lobby_vb.add_child(btn_row)
	var create_btn := Button.new()
	create_btn.text = "CREATE RAID"
	create_btn.pressed.connect(func() -> void:
		if _mgr == null: return
		var sz := _size_opt.get_selected_id()
		var diffs := ["normal", "hard", "elite"]
		var loots := ["personal", "party", "contribution"]
		_mgr.create_raid(_char_id, _char_name, _char_class, diffs[_diff_opt.selected], sz, loots[_loot_opt.selected])
	)
	btn_row.add_child(create_btn)

	var start_btn := Button.new()
	start_btn.text = "START ENCOUNTER"
	start_btn.pressed.connect(func() -> void:
		if _mgr == null or _active_instance_id.is_empty(): return
		_mgr.start_raid(_active_instance_id, _char_id)
	)
	btn_row.add_child(start_btn)

	_lobby_status_lbl = Label.new()
	_lobby_status_lbl.text = "Create or join a 5–20 player Raid Party to challenge Vorath."
	_lobby_status_lbl.add_theme_font_size_override("font_size", 12)
	_lobby_status_lbl.add_theme_color_override("font_color", Color(0.68, 0.85, 1.0))
	lobby_vb.add_child(_lobby_status_lbl)

	_lobby_members_box = VBoxContainer.new()
	lobby_vb.add_child(_lobby_members_box)

	# TAB 2: WORLD BOSS STATUS
	var wb_vb := VBoxContainer.new()
	wb_vb.name = "World Boss"
	wb_vb.add_theme_constant_override("separation", 8)
	_tab_container.add_child(wb_vb)
	_wb_status_lbl = Label.new()
	_wb_status_lbl.add_theme_font_size_override("font_size", 13)
	_wb_status_lbl.add_theme_color_override("font_color", Color(0.92, 0.90, 0.98))
	wb_vb.add_child(_wb_status_lbl)

	# TAB 3: ACHIEVEMENTS & HISTORY
	var hist_vb := VBoxContainer.new()
	hist_vb.name = "Records & Achievements"
	_tab_container.add_child(hist_vb)
	_history_lbl = Label.new()
	_history_lbl.add_theme_font_size_override("font_size", 12)
	_history_lbl.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
	hist_vb.add_child(_history_lbl)
