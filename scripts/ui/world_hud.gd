class_name WorldHud
extends CanvasLayer

## FIELDWARD-styled in-game MMORPG World HUD displaying real character data,
## location banner, minimap position indicator, and Return to Character Selection.

signal return_to_characters_requested()
signal logout_requested()
signal active_pet_changed(pet_data: Dictionary)

# Unified Kenney UI Pack 2.0 Dark-Fantasy Theme (replaces legacy Classic Dark Fantasy theme)
const MINIMAP_FRAME_TEX := "res://assets/ui/kenney_ui/PNG/Yellow/Default/button_square_depth_border.png"
const MINIMAP_ARROW_TEX := "res://assets/ui/kenney_ui/PNG/Yellow/Default/arrow_decorative_n.png"

const CLASS_ICONS := {
	"warrior": "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/sword.png",
	"mage": "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/gem.png",
	"archer": "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/ring.png",
	"thief": "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/frost.png",
	"cleric": "res://extracted_assets/Classic-MMO-RPG-UI-Free-Sample/Icons/Color/1x/potion_red.png",
}

var _player: PlayerController
var _character_id: int = 0
var _gateway: Node = null
var _name_label: Label
var _meta_label: Label
var _hp_bar: ProgressBar
var _hp_label: Label
var _sp_bar: ProgressBar
var _sp_label: Label
var _exp_bar: ProgressBar
var _exp_label: Label
var _class_icon: TextureRect
var _location_label: Label
var _minimap_dot: Control
var _minimap_quest_dot: ColorRect
var _minimap_route_line: Line2D
var _minimap_canvas: Control
var _minimap_zoom: float = 1.45
var _coords_label: Label
var _status_label: Label
var _gold_label: Label
var _level_up_banner: PanelContainer
var _level_up_label: Label
var _quest_toast_label: Label
var _quest_journal: QuestJournalPanel
var _quest_manager: QuestManager
var _skill_ctrl: SkillController
var _hotbar_hbox: HBoxContainer
var _hotbar_slots: Dictionary = {}
var _tooltip: SkillTooltipPanel
var _inventory_panel: InventoryPanel
var _inventory_manager: InventoryManager
var _enhancement_panel: EnhancementPanel
var _legendary_modal: LegendaryAcquisitionModal
var _profession_panel: ProfessionPanel
var _death_modal: DeathRespawnModal
var _dialogue_modal: NpcDialogueModal
var _world_map_panel: WorldMapPanel
var _skill_book_panel: SkillBookPanel
var _skill_tree_panel: SkillTreePanel
var _skill_tree_manager: SkillTreeManager
var _mobile_hud: MobileTouchHud
var _monster_target_box: PanelContainer
var _target_title_lbl: Label
var _target_hp_bar: ProgressBar
var _target_hp_lbl: Label
var _target_mp_bar: ProgressBar
var _target_mp_lbl: Label
var _target_status_lbl: Label
var _active_monster_target: Node3D
var _settings_panel: SettingsPanel
var _event_hud: WorldEventHud
var _boutique_panel: BoutiquePanel
var _crafting_panel: CraftingPanel
var _profession_manager: ProfessionManager
var _gather_box: PanelContainer
var _gather_lbl: Label
var _gather_bar: ProgressBar
var _dungeon_hud: DungeonHud
var _social_panel: SocialPanel
var _chat_panel: ChatPanel
var _party_hud: PartyHud
var _social_manager: SocialManager
var _char_panel: PanelContainer
var _minimap_panel: PanelContainer
var _hotbar_wrap: HBoxContainer
var _quest_tracker_panel: PanelContainer
var _quest_tracker_lbl: Label
var _nav_status_lbl: Label
var _nav_btn: Button
var _nav_cancel_btn: Button
var _quest_nav: QuestAutoNavigator
var _teleport_modal: TeleportModal
var _admin_panel: AdminPanel
var _admin_mgr: AdminToolsManager
var _expansion_panel: ProgressionExpansionPanel
var _competitive_panel: CompetitivePanel
var _raid_mgr: RaidInstanceManager
var _raid_hud: RaidHud
var _char_profile_panel: CharacterProfilePanel
var _mount_manager: MountManager
var _mount_panel: MountCollectionPanel
var _marketplace_panel: MarketplacePanel
var _stat_alloc_panel: StatAllocationPanel
var _main_menu_hub: MainMenuHubModal
var _tutorial_overlay: BeginnerTutorialOverlay
var _hp_pot_btn: Button
var _mp_pot_btn: Button
var _basic_atk_btn: Button
var _nav_toggle_btn: Button
var _nav_drawer: PanelContainer
var _nav_open: bool = false
var _hud_hidden: bool = false
var _minimap_bg: ColorRect
var _minimap_expanded: bool = false
var _minimap_size: float = 136.0
var _hud_prefs: Dictionary = {
	"show_char_panel": true,
	"show_minimap": true,
	"show_chat": true,
	"show_quest_tracker": true,
	"show_hotbar": true,
	"compact_hud": false,
}


func _ready() -> void:
	layer = 12
	add_to_group("world_hud")
	_build_ui()


func _process(_delta: float) -> void:
	if _player != null and is_instance_valid(_player) and _minimap_dot != null:
		var p := _player.global_position
		var nx := clampf((p.x + 56.0) / 112.0, 0.0, 1.0)
		var nz := clampf((p.z + 56.0) / 112.0, 0.0, 1.0)
		if _minimap_canvas != null:
			var c_size := 256.0 * _minimap_zoom
			_minimap_canvas.size = Vector2(c_size, c_size)
			var target_px := Vector2(nx * c_size, nz * c_size)
			var half_view := Vector2(_minimap_size * 0.5, _minimap_size * 0.5)
			_minimap_canvas.position = half_view - target_px
			_minimap_dot.position = half_view - Vector2(9, 9)
		else:
			_minimap_dot.position = Vector2(nx * _minimap_size - 9.0, nz * _minimap_size - 9.0)
		_minimap_dot.pivot_offset = Vector2(9, 9)
		_minimap_dot.rotation = -_player.rotation.y
		if _coords_label != null:
			_coords_label.text = "Pos: (%.0f, %.0f)" % [p.x, p.z]
	if _monster_target_box != null and _monster_target_box.visible:
		_refresh_monster_target_ui()
	_refresh_nav_hud()


func toggle_minimap_size() -> void:
	_minimap_expanded = not _minimap_expanded
	_minimap_size = 190.0 if _minimap_expanded else 136.0
	_minimap_zoom = 1.65 if _minimap_expanded else 1.45
	if _minimap_bg != null:
		_minimap_bg.custom_minimum_size = Vector2(_minimap_size, _minimap_size)


func bind_world_state(player: PlayerController, char_data: Dictionary, location_name: String, status_text: String) -> void:
	_player = player
	_character_id = int(char_data.get("id", char_data.get("character_id", 0)))
	_gateway = get_node_or_null("/root/AuthGateway")
	if _mount_manager != null:
		_mount_manager.setup_server_state(_character_id)
		if not _mount_manager.mount_feedback.is_connected(_on_mount_feedback_toast):
			_mount_manager.mount_feedback.connect(_on_mount_feedback_toast)
	if _mount_panel != null:
		_mount_panel.set_player(_player)
	var f_name := str(char_data.get("name", player.get_display_name() if player != null else "Adventurer"))
	var lv := maxi(int(char_data.get("level", player.get_character_level() if player != null else 1)), 1)
	var cid := str(char_data.get("class_id", "warrior")).to_lower()
	var cdef := ClassCatalog.get_class_def(cid)
	var cname := str(cdef.get("display_name", player.get_character_class() if player != null else cid.capitalize()))
	var exp_val := maxi(int(char_data.get("experience", 0)), 0)
	var next_exp := lv * 1000

	if _name_label != null:
		_name_label.text = f_name
	if _meta_label != null:
		_meta_label.text = "Lv. %d  •  %s" % [lv, cname]
	if _class_icon != null and CLASS_ICONS.has(cid) and ResourceLoader.exists(CLASS_ICONS[cid]):
		_class_icon.texture = load(CLASS_ICONS[cid]) as Texture2D
	if _exp_bar != null:
		_exp_bar.max_value = maxi(next_exp, 1)
		_exp_bar.value = exp_val % maxi(next_exp, 1) if lv < LevelProgression.MAX_LEVEL else 1
	if _exp_label != null:
		_exp_label.text = "MAX LEVEL REACHED • LEVEL 100" if lv >= LevelProgression.MAX_LEVEL else "EXP: %d / %d" % [exp_val, next_exp]
	if _meta_label != null:
		_meta_label.text = "%s  •  %s" % [LevelProgression.format_level_badge(lv), cname]
	if _location_label != null:
		_location_label.text = location_name
	if _status_label != null:
		_status_label.text = status_text

	if _player != null:
		if not _player.vitals_changed.is_connected(_on_vitals_changed):
			_player.vitals_changed.connect(_on_vitals_changed)
		if not _player.identity_changed.is_connected(_on_player_identity_changed):
			_player.identity_changed.connect(_on_player_identity_changed)
		_on_vitals_changed(_player.get_hit_points(), _player.get_max_hit_points(), _player.get_skill_points(), _player.get_max_skill_points())
	if _world_map_panel != null:
		_world_map_panel.bind_context(_player, _social_manager)
	if _inventory_panel != null:
		_inventory_panel.set_preview_class(cid)
	_on_player_identity_changed(f_name, lv, cname)


func _on_player_identity_changed(display_name: String, character_level: int, character_class: String) -> void:
	if _name_label != null:
		_name_label.text = display_name
	if _meta_label != null:
		_meta_label.text = "%s  •  %s" % [LevelProgression.format_level_badge(character_level), character_class]
	var class_id := character_class.to_lower()
	if _class_icon != null and CLASS_ICONS.has(class_id) and ResourceLoader.exists(CLASS_ICONS[class_id]):
		_class_icon.texture = load(CLASS_ICONS[class_id]) as Texture2D


func bind_skill_controller(sc: SkillController) -> void:
	_skill_ctrl = sc
	if _skill_ctrl == null:
		return
	if _skill_book_panel != null:
		_skill_book_panel.bind_controller(_skill_ctrl, _quest_manager.get_level() if _quest_manager != null else 1)
	if _skill_tree_panel != null and _skill_tree_manager != null:
		_skill_tree_panel.bind_managers(_skill_tree_manager, _skill_ctrl, _skill_tree_manager.get_class_id())
	if _hotbar_hbox == null:
		return
	for c in _hotbar_hbox.get_children():
		_hotbar_hbox.remove_child(c)
		c.queue_free()
	_hotbar_slots.clear()
	var skills := _skill_ctrl.get_skills()
	for i in skills.size():
		var s := skills[i]
		var slot := SkillSlotButton.new()
		slot.setup(s, str(i + 1), false, true)
		var idx := i
		slot.slot_pressed.connect(func(_sid: String) -> void:
			_skill_ctrl.activate_slot(idx)
		)
		slot.slot_hovered.connect(func(sk: SkillData, anchor: Control) -> void:
			if _tooltip != null:
				_tooltip.show_for_skill(sk, anchor)
		)
		slot.slot_unhovered.connect(func() -> void:
			if _tooltip != null:
				_tooltip.hide_tooltip()
		)
		_hotbar_hbox.add_child(slot)
		_hotbar_slots[s.skill_id] = {"slot": slot, "skill": s}
	if not _skill_ctrl.cooldowns_changed.is_connected(_on_skill_cooldowns_changed):
		_skill_ctrl.cooldowns_changed.connect(_on_skill_cooldowns_changed)
	if not _skill_ctrl.target_damaged.is_connected(_on_skill_target_damaged):
		_skill_ctrl.target_damaged.connect(_on_skill_target_damaged)


func _on_mount_feedback_toast(msg: String) -> void:
	if _quest_toast_label != null and not msg.is_empty():
		_quest_toast_label.text = msg


func _on_skill_target_damaged(target: Node3D, _amt: int) -> void:
	if target != null and is_instance_valid(target):
		show_monster_target(target)


func _on_skill_cooldowns_changed(remaining: Dictionary, totals: Dictionary) -> void:
	for sid in _hotbar_slots.keys():
		var entry: Dictionary = _hotbar_slots[sid]
		var slot := entry.get("slot") as SkillSlotButton
		var sk := entry.get("skill") as SkillData
		if slot != null and sk != null:
			slot.set_cooldown(float(remaining.get(sid, 0.0)), float(totals.get(sid, sk.cooldown)))


func bind_quest_manager(qm: QuestManager) -> void:
	_quest_manager = qm
	if _quest_journal != null:
		_quest_journal.bind_manager(qm)
	if _enhancement_panel != null:
		_enhancement_panel.bind_managers(_inventory_manager, _quest_manager)
	if qm != null:
		if not qm.progression_updated.is_connected(_on_progression_updated):
			qm.progression_updated.connect(_on_progression_updated)
		if not qm.leveled_up.is_connected(_on_leveled_up):
			qm.leveled_up.connect(_on_leveled_up)
		if not qm.quest_feedback.is_connected(_on_quest_feedback):
			qm.quest_feedback.connect(_on_quest_feedback)
		if not qm.quests_updated.is_connected(_refresh_quest_tracker):
			qm.quests_updated.connect(_refresh_quest_tracker)
		_refresh_quest_tracker()


func bind_inventory_manager(inv: InventoryManager) -> void:
	_inventory_manager = inv
	if _inventory_panel != null:
		_inventory_panel.bind_manager(inv, _quest_manager.get_gold() if _quest_manager != null else 0)
		if not _inventory_panel.enhance_requested.is_connected(_on_enhance_requested):
			_inventory_panel.enhance_requested.connect(_on_enhance_requested)
	if _enhancement_panel != null:
		_enhancement_panel.bind_managers(inv, _quest_manager)
	if inv != null and not inv.legendary_acquired.is_connected(_on_legendary_acquired):
		inv.legendary_acquired.connect(_on_legendary_acquired)
	if inv != null:
		if not inv.inventory_changed.is_connected(_refresh_potion_buttons):
			inv.inventory_changed.connect(_refresh_potion_buttons)
		if not inv.equipment_changed.is_connected(_on_hud_equipment_changed):
			inv.equipment_changed.connect(_on_hud_equipment_changed)
	_refresh_potion_buttons()


func bind_marketplace_context(inv: InventoryManager, qm: QuestManager, character_id: int) -> void:
	if _marketplace_panel != null:
		_marketplace_panel.bind_context(inv, qm, character_id)


func toggle_enhancement(slot_idx: int = -1) -> void:
	if _enhancement_panel == null:
		return
	if slot_idx >= 0:
		_enhancement_panel.visible = true
		_enhancement_panel.select_bag_slot(slot_idx)
		return
	_enhancement_panel.visible = not _enhancement_panel.visible
	if _enhancement_panel.visible:
		_enhancement_panel.refresh()


func _on_enhance_requested(slot_idx: int, _equip_slot: String) -> void:
	if _inventory_panel != null:
		_inventory_panel.visible = false
	toggle_enhancement(slot_idx)


func _on_legendary_acquired(item: ItemData, enh: int) -> void:
	if _legendary_modal != null:
		_legendary_modal.show_item(item, enh)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kc := (event as InputEventKey).keycode
		if kc == KEY_K:
			toggle_enhancement()
			get_viewport().set_input_as_handled()
		elif kc == KEY_P:
			toggle_professions()
			get_viewport().set_input_as_handled()
		elif kc == KEY_O:
			toggle_social()
			get_viewport().set_input_as_handled()
		elif kc == KEY_T:
			toggle_skill_tree()
			get_viewport().set_input_as_handled()
		elif kc == KEY_F9:
			if _admin_panel != null:
				if _admin_panel.visible:
					_admin_panel.visible = false
				else:
					_admin_panel.open_panel()
			get_viewport().set_input_as_handled()


func bind_social_manager(sm: SocialManager) -> void:
	_social_manager = sm
	if _social_panel != null:
		_social_panel.bind_manager(sm)
	if _chat_panel != null:
		_chat_panel.bind_manager(sm)
	if _party_hud != null:
		_party_hud.bind_manager(sm)


func toggle_social() -> void:
	if _social_panel != null:
		_social_panel.visible = not _social_panel.visible
		if _social_panel.visible:
			_social_panel.refresh()


func bind_profession_manager(pm: ProfessionManager) -> void:
	_profession_manager = pm
	if _profession_panel != null:
		_profession_panel.bind_manager(pm)
	if _crafting_panel != null:
		_crafting_panel.bind_managers(pm, _inventory_manager)
	if pm != null:
		if not pm.gathering_started.is_connected(_on_gathering_started):
			pm.gathering_started.connect(_on_gathering_started)
		if not pm.gathering_progress.is_connected(_on_gathering_progress):
			pm.gathering_progress.connect(_on_gathering_progress)
		if not pm.gathering_finished.is_connected(_on_gathering_finished):
			pm.gathering_finished.connect(_on_gathering_finished)
		if not pm.profession_ranked_up.is_connected(_on_profession_ranked_up):
			pm.profession_ranked_up.connect(_on_profession_ranked_up)


func toggle_professions() -> void:
	if _profession_panel != null:
		_profession_panel.visible = not _profession_panel.visible
		if _profession_panel.visible:
			_profession_panel.refresh()


func open_crafting_station(station_id: String) -> void:
	if _crafting_panel != null:
		_crafting_panel.open_station(station_id)


func _on_gathering_started(_nid: String, res_name: String, _dur: float) -> void:
	if _gather_box != null:
		_gather_box.visible = true
	if _gather_lbl != null:
		_gather_lbl.text = "Gathering %s..." % res_name
	if _gather_bar != null:
		_gather_bar.value = 0.0


func _on_gathering_progress(_nid: String, pct: float) -> void:
	if _gather_bar != null:
		_gather_bar.value = pct * 100.0


func _on_gathering_finished(ok: bool, _nid: String, msg: String) -> void:
	if _gather_box != null:
		_gather_box.visible = false
	if _quest_toast_label != null:
		_quest_toast_label.text = msg
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx("create" if ok else "click")


func _on_profession_ranked_up(pid: String, _idx: int, rname: String) -> void:
	if _quest_toast_label != null:
		_quest_toast_label.text = "%s Rank Up! Now %s!" % [pid.capitalize(), rname]
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx("create")


func toggle_inventory() -> void:
	if _inventory_panel != null:
		if _inventory_panel.visible:
			_inventory_panel.visible = false
		else:
			_inventory_panel.set_gold(_quest_manager.get_gold() if _quest_manager != null else 0)
			_inventory_panel.open_panel()


func toggle_world_map() -> void:
	if _world_map_panel != null:
		if _world_map_panel.visible:
			_world_map_panel.visible = false
		else:
			_world_map_panel.open_map()


func toggle_skill_book() -> void:
	if _skill_book_panel != null:
		if _skill_book_panel.visible:
			_skill_book_panel.visible = false
		else:
			_skill_book_panel.open_panel()


func toggle_settings() -> void:
	if _settings_panel != null:
		if _settings_panel.visible:
			_settings_panel.visible = false
		else:
			_settings_panel.open_modal()


func get_world_map_panel() -> WorldMapPanel:
	return _world_map_panel


func get_skill_book_panel() -> SkillBookPanel:
	return _skill_book_panel


func get_settings_panel() -> SettingsPanel:
	return _settings_panel


func get_inventory_panel() -> InventoryPanel:
	return _inventory_panel


func toggle_quest_journal() -> void:
	if _quest_journal != null:
		if _quest_journal.visible:
			_quest_journal.visible = false
		else:
			_quest_journal.open_journal()


func close_all_panels() -> void:
	for p in [
		_inventory_panel, _world_map_panel, _skill_book_panel, _skill_tree_panel,
		_settings_panel, _quest_journal, _social_panel, _boutique_panel,
		_enhancement_panel, _profession_panel, _char_profile_panel, _mount_panel,
		_marketplace_panel, _stat_alloc_panel, _main_menu_hub,
		_expansion_panel, _competitive_panel, _teleport_modal, _admin_panel
	]:
		if p != null and p is Control:
			(p as Control).visible = false
	if _event_hud != null:
		_event_hud.visible = true


func has_open_panel() -> bool:
	for p in [
		_inventory_panel, _world_map_panel, _skill_book_panel, _skill_tree_panel,
		_settings_panel, _quest_journal, _social_panel, _boutique_panel,
		_enhancement_panel, _profession_panel, _char_profile_panel, _mount_panel,
		_marketplace_panel, _stat_alloc_panel, _main_menu_hub,
		_expansion_panel, _competitive_panel, _teleport_modal, _admin_panel, _dialogue_modal
	]:
		if p != null and p is Control and (p as Control).visible:
			return true
	return false


func open_main_menu_hub(category: String = "character") -> void:
	close_all_panels()
	if _main_menu_hub == null:
		return
	var active_m := _mount_manager.get_active_mount_id() if _mount_manager != null else ""
	var m_name := str(MountCatalog.get_mount(active_m).get("name", "None")) if not active_m.is_empty() else "None"
	_main_menu_hub.set_character_summary({
		"name": _player.get_display_name() if _player != null else "Adventurer",
		"class_id": _player.get_character_class() if _player != null else "warrior",
		"level": _quest_manager.get_level() if _quest_manager != null else (_player.get_character_level() if _player != null else 1),
		"gold": _quest_manager.get_gold() if _quest_manager != null else 0,
		"active_mount": m_name,
	})
	_main_menu_hub.open_hub(category)


func _on_hub_feature_selected(feature_id: String) -> void:
	match feature_id:
		"character_profile", "equipment":
			open_exclusive_panel("character")
		"stat_allocation":
			close_all_panels()
			_load_authoritative_stat_allocation()
		"inventory":
			open_exclusive_panel("inventory")
		"skills":
			open_exclusive_panel("skills")
		"quests":
			open_exclusive_panel("quests")
		"achievements", "monster_codex":
			close_all_panels()
			if _expansion_panel != null:
				_expansion_panel.open_tab("achievements")
		"job_progression":
			close_all_panels()
			if _expansion_panel != null:
				_expansion_panel.open_tab("jobs")
		"guild", "party", "friends":
			open_exclusive_panel("guild")
		"chat":
			close_all_panels()
			if _chat_panel != null:
				_chat_panel.focus_input()
		"world_map":
			close_all_panels()
			toggle_world_map()
		"dungeon_finder":
			close_all_panels()
			if _raid_hud != null:
				_raid_hud.open_lobby()
		"pets":
			open_exclusive_panel("pet")
		"mounts":
			open_exclusive_panel("mount")
		"marketplace":
			open_exclusive_panel("marketplace")
		"gathering_crafting":
			close_all_panels()
			toggle_professions()
		"enhancement":
			close_all_panels()
			toggle_enhancement()
		"shop_rewards":
			open_exclusive_panel("shop")
		"settings":
			open_exclusive_panel("settings")
		"return_char_select":
			close_all_panels()
			return_to_characters_requested.emit()
		"logout":
			close_all_panels()
			logout_requested.emit()


func get_main_menu_hub() -> MainMenuHubModal:
	return _main_menu_hub


func get_stat_allocation_panel() -> StatAllocationPanel:
	return _stat_alloc_panel


func open_exclusive_panel(panel_id: String) -> void:
	close_nav_menu()
	var pid := panel_id.to_lower().strip_edges()
	var already_open := false
	match pid:
		"character": already_open = _char_profile_panel != null and _char_profile_panel.visible
		"inventory": already_open = _inventory_panel != null and _inventory_panel.visible
		"skills": already_open = _skill_tree_panel != null and _skill_tree_panel.visible
		"quests": already_open = _quest_journal != null and _quest_journal.visible
		"guild": already_open = _social_panel != null and _social_panel.visible
		"pet": already_open = _expansion_panel != null and _expansion_panel.visible
		"mount": already_open = _mount_panel != null and _mount_panel.visible
		"marketplace": already_open = _marketplace_panel != null and _marketplace_panel.visible
		"shop": already_open = _boutique_panel != null and _boutique_panel.visible
		"rewards": already_open = _expansion_panel != null and _expansion_panel.visible
		"settings": already_open = _settings_panel != null and _settings_panel.visible
	close_all_panels()
	if already_open:
		return
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _event_hud != null:
		_event_hud.visible = false
	match pid:
		"character":
			if _char_profile_panel != null:
				sync_character_profile()
				_char_profile_panel.open_profile(0)
		"inventory":
			toggle_inventory()
		"skills":
			toggle_skill_tree()
		"quests":
			toggle_quest_journal()
		"guild":
			toggle_social()
		"pet":
			if _expansion_panel != null:
				_load_server_pets()
				_expansion_panel.open_tab("pets")
		"mount":
			if _mount_panel != null:
				_mount_panel.open_panel()
		"marketplace":
			if _marketplace_panel != null:
				_marketplace_panel.open_panel()
		"shop":
			toggle_boutique()
		"rewards":
			if _expansion_panel != null:
				_expansion_panel.open_tab("daily")
		"settings":
			toggle_settings()


func get_mount_manager() -> MountManager:
	return _mount_manager


func get_mount_panel() -> MountCollectionPanel:
	return _mount_panel


func _load_server_pets() -> void:
	if _gateway == null or _character_id <= 0 or _expansion_panel == null:
		return
	_gateway.api_request(HTTPClient.METHOD_GET, "/api/expansion/pets?character_id=%d" % _character_id, {},
		func(ok: bool, _code: int, data: Dictionary) -> void:
			if not ok:
				_expansion_panel.set_status_message(str(data.get("error", "Could not load pets.")))
				return
			var pets: Array = data.get("pets", []) if data.get("pets") is Array else []
			var materials: Dictionary = data.get("materials", {}) if data.get("materials") is Dictionary else {}
			_expansion_panel.set_pet_state(pets, materials)
			for pet in pets:
				if pet is Dictionary and bool(pet.get("is_active", false)):
					active_pet_changed.emit(pet)
					return
			active_pet_changed.emit({})
	)


func _on_hatch_pet_requested() -> void:
	if _gateway == null or _character_id <= 0:
		return
	_gateway.api_request(HTTPClient.METHOD_POST, "/api/expansion/pets/hatch", {"character_id": _character_id},
		func(ok: bool, _code: int, data: Dictionary) -> void:
			_expansion_panel.set_status_message("A new companion has hatched!" if ok else str(data.get("error", "Pet hatch failed.")))
			_load_server_pets()
	)


func _on_summon_pet_requested(pet_id: int) -> void:
	if _gateway == null or _character_id <= 0:
		return
	_gateway.api_request(HTTPClient.METHOD_POST, "/api/expansion/pets/activate", {
		"character_id": _character_id, "pet_id": pet_id,
	}, func(ok: bool, _code: int, data: Dictionary) -> void:
		if not ok:
			_expansion_panel.set_status_message(str(data.get("error", "Could not change active pet.")))
			return
		_expansion_panel.set_status_message("Companion dismissed." if pet_id == 0 else "Companion summoned.")
		_load_server_pets()
	)


func get_marketplace_panel() -> MarketplacePanel:
	return _marketplace_panel


func toggle_nav_menu() -> void:
	if _nav_drawer == null:
		return
	_nav_open = not _nav_open
	_nav_drawer.visible = _nav_open
	if _quest_tracker_panel != null:
		_quest_tracker_panel.visible = not _nav_open and not _hud_hidden and bool(_hud_prefs.get("show_quest_tracker", true))
	if _nav_open:
		EtheriaAuthTheme.animate_panel_open(_nav_drawer)


func close_nav_menu() -> void:
	_nav_open = false
	if _nav_drawer != null:
		_nav_drawer.visible = false
	if _quest_tracker_panel != null:
		_quest_tracker_panel.visible = not _hud_hidden and bool(_hud_prefs.get("show_quest_tracker", true))


func get_nav_drawer_open() -> bool:
	return _nav_open


func toggle_complete_hud() -> void:
	_hud_hidden = not _hud_hidden
	_apply_visibility_state()


func is_hud_hidden() -> bool:
	return _hud_hidden


func apply_hud_preferences(prefs: Dictionary) -> void:
	for k in _hud_prefs.keys():
		if prefs.has(k):
			_hud_prefs[k] = prefs[k]
	if _player != null and is_instance_valid(_player) and _player.get_camera_rig() != null and prefs.has("camera_sens"):
		_player.get_camera_rig().set_sensitivity_multiplier(float(prefs["camera_sens"]))
	_apply_visibility_state()


func _apply_visibility_state() -> void:
	var vis_all := not _hud_hidden
	if _char_panel != null:
		_char_panel.visible = vis_all and bool(_hud_prefs.get("show_char_panel", true))
	if _minimap_panel != null:
		_minimap_panel.visible = vis_all and bool(_hud_prefs.get("show_minimap", true))
	if _chat_panel != null:
		_chat_panel.visible = vis_all and bool(_hud_prefs.get("show_chat", true))
	if _quest_tracker_panel != null:
		_quest_tracker_panel.visible = vis_all and bool(_hud_prefs.get("show_quest_tracker", true))
	if _hotbar_wrap != null:
		_hotbar_wrap.visible = vis_all and bool(_hud_prefs.get("show_hotbar", true))
	if _nav_toggle_btn != null:
		_nav_toggle_btn.visible = vis_all
	if _nav_drawer != null and _hud_hidden:
		_nav_drawer.visible = false
		_nav_open = false
	if _party_hud != null:
		_party_hud.visible = vis_all


func get_chat_panel() -> ChatPanel:
	return _chat_panel


func get_quest_tracker_text() -> String:
	return _quest_tracker_lbl.text if _quest_tracker_lbl != null else ""


func _refresh_quest_tracker() -> void:
	if _quest_tracker_lbl == null or _quest_manager == null:
		return
	for q in QuestCatalog.get_all_quests():
		if not q.implemented:
			continue
		var st := _quest_manager.get_quest_status(q.quest_id)
		if st == "active" or st == "completed":
			var lines: Array[String] = ["[%s] %s" % ["READY" if st == "completed" else "ACTIVE", q.title]]
			for obj in q.objectives:
				var oid := str(obj.get("id", ""))
				var qty := int(obj.get("quantity", 1))
				var cur := _quest_manager.get_objective_progress(q.quest_id, oid)
				if cur < qty:
					lines.append("• %s (%d/%d)" % [str(obj.get("label", oid)), cur, qty])
			_quest_tracker_lbl.text = "\n".join(lines)
			return
	_quest_tracker_lbl.text = "No active quest • Press J for Journal"


func _on_progression_updated(lv: int, xp: int, xp_to_next: int, gold: int, is_max: bool) -> void:
	if _meta_label != null:
		var parts := _meta_label.text.split("•")
		var cls := parts[1].strip_edges() if parts.size() > 1 else "Adventurer"
		_meta_label.text = "%s  •  %s" % [LevelProgression.format_level_badge(lv), cls]
	if _exp_bar != null:
		_exp_bar.max_value = 1 if is_max else maxi(xp_to_next, 1)
		_exp_bar.value = 1 if is_max else xp
	if _exp_label != null:
		_exp_label.text = "MAX LEVEL REACHED • LEVEL 100" if is_max else "EXP: %d / %d" % [xp, xp_to_next]
	if _gold_label != null:
		_gold_label.text = "Gold: %d" % gold


func _on_leveled_up(new_level: int, is_max: bool) -> void:
	if _skill_tree_manager != null:
		_skill_tree_manager.set_level(new_level)
	if _level_up_banner != null and _level_up_label != null:
		_level_up_label.text = "MAX LEVEL REACHED\nLEVEL 100 • +3 SKILL POINTS" if is_max else "LEVEL UP! LEVEL %d\n+3 SKILL POINTS" % new_level
		_level_up_banner.visible = true
		var tw := create_tween()
		tw.tween_interval(3.0)
		tw.tween_callback(func() -> void:
			if is_instance_valid(_level_up_banner):
				_level_up_banner.visible = false
		)
	var audio := get_node_or_null("/root/AudioManager")
	if audio != null:
		audio.play_sfx("create")
	if _player != null and is_instance_valid(_player):
		_player.set_vitals(_player.get_max_hit_points(), _player.get_max_hit_points(), _player.get_max_mana_points(), _player.get_max_mana_points())
		if _player.get_parent() is Node3D:
			SkillVfxFactory.spawn_buff_aura(_player.get_parent() as Node3D, _player.global_position, Color(1.0, 0.88, 0.36), Color(1.0, 0.98, 0.82), 1.8, false)


func _on_quest_feedback(msg: String) -> void:
	if _quest_toast_label != null:
		_quest_toast_label.text = msg


func _on_vitals_changed(hp: int, max_hp: int, sp: int, max_sp: int) -> void:
	if _hp_bar != null:
		_hp_bar.max_value = maxi(max_hp, 1)
		_hp_bar.value = hp
	if _hp_label != null:
		_hp_label.text = "HP: %d / %d" % [hp, max_hp]
	if _sp_bar != null:
		_sp_bar.max_value = maxi(max_sp, 1)
		_sp_bar.value = sp
	if _sp_label != null:
		_sp_label.text = "Mana: %d / %d" % [sp, max_sp]


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	# Top-left: Character Frame
	var tl_panel := PanelContainer.new()
	_char_panel = tl_panel
	tl_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	tl_panel.offset_left = 18
	tl_panel.offset_top = 16
	tl_panel.offset_right = 340
	tl_panel.offset_bottom = 204
	tl_panel.tooltip_text = "Click to open Character Profile & Full Stats"
	tl_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	tl_panel.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).pressed and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			open_exclusive_panel("character")
	)
	tl_panel.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(tl_panel)

	var tl_hbox := HBoxContainer.new()
	tl_hbox.add_theme_constant_override("separation", 10)
	tl_panel.add_child(tl_hbox)

	_class_icon = TextureRect.new()
	_class_icon.custom_minimum_size = Vector2(46, 46)
	_class_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_class_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_class_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tl_hbox.add_child(_class_icon)

	var tl_vbox := VBoxContainer.new()
	tl_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tl_vbox.add_theme_constant_override("separation", 4)
	tl_hbox.add_child(tl_vbox)

	var char_hdr := HBoxContainer.new()
	tl_vbox.add_child(char_hdr)

	_name_label = Label.new()
	_name_label.text = "Adventurer"
	_name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_title != null:
		_name_label.add_theme_font_override("font", f_title)
	_name_label.add_theme_font_size_override("font_size", 15)
	_name_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	char_hdr.add_child(_name_label)

	var char_min_btn := Button.new()
	char_min_btn.name = "CharMinBtn"
	char_min_btn.text = "−"
	char_min_btn.tooltip_text = "Minimize / Restore Character Status"
	char_min_btn.custom_minimum_size = Vector2(24, 22)
	KenneyUIBridge.style_button(char_min_btn, "default")
	char_hdr.add_child(char_min_btn)

	_meta_label = Label.new()
	_meta_label.text = "Lv. 1  •  Warrior"
	if f_body != null:
		_meta_label.add_theme_font_override("font", f_body)
	_meta_label.add_theme_font_size_override("font_size", 13)
	_meta_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	tl_vbox.add_child(_meta_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(0, 14)
	KenneyUIBridge.style_progress_bar(_hp_bar, "hp")
	tl_vbox.add_child(_hp_bar)

	_hp_label = Label.new()
	_hp_label.text = "HP: 100 / 100"
	if f_body != null:
		_hp_label.add_theme_font_override("font", f_body)
	_hp_label.add_theme_font_size_override("font_size", 12)
	tl_vbox.add_child(_hp_label)

	_sp_bar = ProgressBar.new()
	_sp_bar.show_percentage = false
	_sp_bar.custom_minimum_size = Vector2(0, 12)
	var sp_fill := StyleBoxFlat.new()
	sp_fill.bg_color = Color(0.18, 0.48, 0.92, 0.95)
	sp_fill.set_corner_radius_all(3)
	KenneyUIBridge.style_progress_bar(_sp_bar, "mp")
	tl_vbox.add_child(_sp_bar)

	_sp_label = Label.new()
	_sp_label.text = "Mana: 50 / 50"
	if f_body != null:
		_sp_label.add_theme_font_override("font", f_body)
	_sp_label.add_theme_font_size_override("font_size", 12)
	_sp_label.add_theme_color_override("font_color", Color(0.62, 0.84, 1.0))
	tl_vbox.add_child(_sp_label)

	_exp_bar = ProgressBar.new()
	_exp_bar.show_percentage = false
	_exp_bar.custom_minimum_size = Vector2(0, 10)
	KenneyUIBridge.style_progress_bar(_exp_bar, "gold")
	tl_vbox.add_child(_exp_bar)

	_exp_label = Label.new()
	_exp_label.text = "EXP: 0"
	if f_body != null:
		_exp_label.add_theme_font_override("font", f_body)
	_exp_label.add_theme_font_size_override("font_size", 11)
	_exp_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
	tl_vbox.add_child(_exp_label)

	_gold_label = Label.new()
	_gold_label.text = "Gold: 0"
	if f_body != null:
		_gold_label.add_theme_font_override("font", f_body)
	_gold_label.add_theme_font_size_override("font_size", 11)
	_gold_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	tl_vbox.add_child(_gold_label)

	char_min_btn.pressed.connect(func() -> void:
		var minimized := char_min_btn.text == "−"
		char_min_btn.text = "+" if minimized else "−"
		for c in tl_vbox.get_children():
			if c != char_hdr and c is Control:
				(c as Control).visible = not minimized
		_class_icon.visible = not minimized
		tl_panel.offset_bottom = 58 if minimized else 204
	)

	# Top-right: Location + Minimap + Menu & Quick Access (guaranteed inside viewport)
	var tr_vbox := VBoxContainer.new()
	tr_vbox.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	tr_vbox.offset_left = -262
	tr_vbox.offset_top = 12
	tr_vbox.offset_right = -14
	tr_vbox.offset_bottom = 320
	tr_vbox.add_theme_constant_override("separation", 6)
	root.add_child(tr_vbox)

	var loc_panel := PanelContainer.new()
	_minimap_panel = loc_panel
	loc_panel.add_theme_stylebox_override("panel", _panel_style())
	tr_vbox.add_child(loc_panel)

	var loc_box := VBoxContainer.new()
	loc_box.add_theme_constant_override("separation", 4)
	loc_panel.add_child(loc_box)

	var loc_hdr := HBoxContainer.new()
	loc_box.add_child(loc_hdr)

	_location_label = Label.new()
	_location_label.text = "Etheria — Town of Asteria"
	_location_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_location_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_title != null:
		_location_label.add_theme_font_override("font", f_title)
	_location_label.add_theme_font_size_override("font_size", 12)
	_location_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	loc_hdr.add_child(_location_label)

	var mm_min_btn := Button.new()
	mm_min_btn.name = "MinimapMinBtn"
	mm_min_btn.text = "−"
	mm_min_btn.tooltip_text = "Minimize / Restore Minimap"
	mm_min_btn.custom_minimum_size = Vector2(24, 22)
	KenneyUIBridge.style_button(mm_min_btn, "default")
	loc_hdr.add_child(mm_min_btn)

	_status_label = Label.new()
	_status_label.text = "Local Exploration"
	if f_body != null:
		_status_label.add_theme_font_override("font", f_body)
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	loc_box.add_child(_status_label)

	var map_bg := ColorRect.new()
	_minimap_bg = map_bg
	map_bg.color = Color(0.05, 0.08, 0.14, 0.98)
	map_bg.custom_minimum_size = Vector2(136, 136)
	map_bg.clip_contents = true
	map_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	map_bg.gui_input.connect(_on_minimap_gui_input)
	map_bg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	loc_box.add_child(map_bg)

	_minimap_canvas = Control.new()
	_minimap_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var c_sz := 256.0 * _minimap_zoom
	_minimap_canvas.size = Vector2(c_sz, c_sz)
	map_bg.add_child(_minimap_canvas)

	var mm_art := TextureRect.new()
	mm_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mm_art.texture = WorldMapArtGenerator.get_asteria_map_texture()
	mm_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mm_art.stretch_mode = TextureRect.STRETCH_SCALE
	mm_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_minimap_canvas.add_child(mm_art)

	# Key world icons on minimap (Dungeon, Portal, Blacksmith, Elder)
	var mm_icons := [
		{"pos": Vector3(-22, 0, -34), "tex": "res://assets/ui/map_quest_markers/Map-and-Quest-Markers-Free-Sampler/png/no-tile/64px/dungeon.png"},
		{"pos": Vector3(-12.5, 0, 17.5), "tex": "res://assets/ui/map_quest_markers/Map-and-Quest-Markers-Free-Sampler/png/no-tile/64px/map-pin.png"},
		{"pos": Vector3(0, 0, -7.2), "tex": "res://assets/ui/map_quest_markers/Map-and-Quest-Markers-Free-Sampler/png/no-tile/64px/village.png"},
		{"pos": Vector3(8.5, 0, 10.2), "tex": "res://assets/ui/map_quest_markers/Map-and-Quest-Markers-Free-Sampler/png/no-tile/64px/blacksmith.png"},
	]
	for mi_def in mm_icons:
		var mpos: Vector3 = mi_def["pos"]
		var tex_p := str(mi_def["tex"])
		if ResourceLoader.exists(tex_p):
			var ic := TextureRect.new()
			ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			ic.texture = load(tex_p) as Texture2D
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.size = Vector2(14, 14)
			var mx := clampf((mpos.x + 56.0) / 112.0, 0.04, 0.96)
			var mz := clampf((mpos.z + 56.0) / 112.0, 0.04, 0.96)
			ic.position = Vector2(mx * c_sz - 7.0, mz * c_sz - 7.0)
			_minimap_canvas.add_child(ic)

	_minimap_route_line = Line2D.new()
	_minimap_route_line.width = 2.0
	_minimap_route_line.default_color = Color(0.35, 0.92, 1.0, 0.85)
	_minimap_route_line.visible = false
	_minimap_canvas.add_child(_minimap_route_line)

	_minimap_quest_dot = ColorRect.new()
	_minimap_quest_dot.color = Color(1.0, 0.85, 0.22, 1.0)
	_minimap_quest_dot.size = Vector2(8, 8)
	_minimap_quest_dot.visible = false
	_minimap_canvas.add_child(_minimap_quest_dot)

	if ResourceLoader.exists(MINIMAP_ARROW_TEX):
		var arrow := TextureRect.new()
		arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		arrow.texture = load(MINIMAP_ARROW_TEX) as Texture2D
		arrow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		arrow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		arrow.size = Vector2(18, 18)
		_minimap_dot = arrow
	else:
		var fallback_dot := ColorRect.new()
		fallback_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fallback_dot.color = Color(0.32, 0.92, 1.0, 1.0)
		fallback_dot.size = Vector2(10, 10)
		_minimap_dot = fallback_dot
	_minimap_dot.position = Vector2(59, 59)
	map_bg.add_child(_minimap_dot)

	if ResourceLoader.exists(MINIMAP_FRAME_TEX):
		var mm_frame := NinePatchRect.new()
		mm_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mm_frame.texture = load(MINIMAP_FRAME_TEX) as Texture2D
		mm_frame.draw_center = false
		mm_frame.patch_margin_left = 12
		mm_frame.patch_margin_top = 12
		mm_frame.patch_margin_right = 12
		mm_frame.patch_margin_bottom = 12
		mm_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
		mm_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		map_bg.add_child(mm_frame)

	var mm_row := HBoxContainer.new()
	mm_row.alignment = BoxContainer.ALIGNMENT_CENTER
	mm_row.add_theme_constant_override("separation", 6)
	loc_box.add_child(mm_row)

	_coords_label = Label.new()
	_coords_label.text = "Pos: (0, 11)"
	_coords_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_coords_label.add_theme_font_override("font", f_body)
	_coords_label.add_theme_font_size_override("font_size", 11)
	mm_row.add_child(_coords_label)

	var mm_exp_btn := Button.new()
	mm_exp_btn.text = "±"
	mm_exp_btn.custom_minimum_size = Vector2(22, 20)
	EtheriaAuthTheme.style_secondary_button(mm_exp_btn)
	mm_exp_btn.pressed.connect(toggle_minimap_size)
	mm_row.add_child(mm_exp_btn)

	var mm_map_btn := Button.new()
	mm_map_btn.text = "MAP"
	mm_map_btn.custom_minimum_size = Vector2(42, 20)
	EtheriaAuthTheme.style_secondary_button(mm_map_btn)
	mm_map_btn.pressed.connect(toggle_world_map)
	mm_row.add_child(mm_map_btn)

	mm_min_btn.pressed.connect(func() -> void:
		var minimized := mm_min_btn.text == "−"
		mm_min_btn.text = "+" if minimized else "−"
		_status_label.visible = not minimized
		map_bg.visible = not minimized
		mm_row.visible = not minimized
	)

	var nav_hdr_row := HBoxContainer.new()
	nav_hdr_row.alignment = BoxContainer.ALIGNMENT_END
	nav_hdr_row.add_theme_constant_override("separation", 4)
	tr_vbox.add_child(nav_hdr_row)

	var nav_min_btn := Button.new()
	nav_min_btn.name = "NavMinBtn"
	nav_min_btn.text = "−"
	nav_min_btn.tooltip_text = "Minimize / Restore Navigation Bar"
	nav_min_btn.custom_minimum_size = Vector2(26, 34)
	KenneyUIBridge.style_button(nav_min_btn, "default")
	nav_hdr_row.add_child(nav_min_btn)

	var _nav_toggle := Button.new()
	_nav_toggle_btn = _nav_toggle
	_nav_toggle_btn.name = "MainMenuHubBtn"
	_nav_toggle_btn.text = "MENU [TAB]"
	_nav_toggle_btn.tooltip_text = "Open Complete MMORPG Main Menu"
	EtheriaAuthTheme.style_primary_button(_nav_toggle_btn)
	_nav_toggle_btn.custom_minimum_size = Vector2(140, 34)
	_nav_toggle_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	_nav_toggle_btn.pressed.connect(func() -> void: open_main_menu_hub("character"))
	nav_hdr_row.add_child(_nav_toggle_btn)

	# Always-visible compact core MMORPG quick-access grid (guaranteed zero overflow)
	var quick_bar := GridContainer.new()
	quick_bar.name = "CoreQuickAccessBar"
	quick_bar.columns = 3
	quick_bar.size_flags_horizontal = Control.SIZE_SHRINK_END
	quick_bar.add_theme_constant_override("h_separation", 4)
	quick_bar.add_theme_constant_override("v_separation", 4)
	tr_vbox.add_child(quick_bar)
	for qdef in [
		{"name": "QuickCharBtn", "text": "CHAR", "tip": "Character Profile", "pid": "character"},
		{"name": "QuickInvBtn", "text": "INV", "tip": "Inventory (I)", "pid": "inventory"},
		{"name": "QuickSkillsBtn", "text": "SKILLS", "tip": "Skills (T)", "pid": "skills"},
		{"name": "QuickQuestsBtn", "text": "QUESTS", "tip": "Quests (J)", "pid": "quests"},
		{"name": "QuickGuildBtn", "text": "GUILD", "tip": "Guild & Social (O)", "pid": "guild"},
		{"name": "QuickMapBtn", "text": "MAP", "tip": "World Map (M)", "pid": "map"},
	]:
		var qb := Button.new()
		qb.name = str(qdef["name"])
		qb.text = str(qdef["text"])
		qb.tooltip_text = str(qdef["tip"])
		qb.custom_minimum_size = Vector2(74, 26)
		qb.add_theme_font_size_override("font_size", 10)
		KenneyUIBridge.style_button(qb, "default")
		var pid_ref := str(qdef["pid"])
		qb.pressed.connect(func() -> void:
			if pid_ref == "map":
				toggle_world_map()
			else:
				open_exclusive_panel(pid_ref)
		)
		quick_bar.add_child(qb)

	nav_min_btn.pressed.connect(func() -> void:
		var minimized := nav_min_btn.text == "−"
		nav_min_btn.text = "+" if minimized else "−"
		quick_bar.visible = not minimized
	)

	_nav_drawer = PanelContainer.new()
	_nav_drawer.visible = false
	_nav_drawer.add_theme_stylebox_override("panel", _panel_style())
	tr_vbox.add_child(_nav_drawer)

	var nav_scroll := ScrollContainer.new()
	nav_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	nav_scroll.custom_minimum_size = Vector2(204, 240)
	_nav_drawer.add_child(nav_scroll)

	var nav_vbox := VBoxContainer.new()
	nav_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_vbox.add_theme_constant_override("separation", 4)
	nav_scroll.add_child(nav_vbox)

	var nav_sections := [
		{"hdr": "CHARACTER & GEAR", "items": [
			{"label": "◆  CHARACTER PROFILE", "fn": func() -> void: open_exclusive_panel("character")},
			{"label": "◈  INVENTORY (I)", "fn": func() -> void: open_exclusive_panel("inventory")},
			{"label": "🛡  EQUIPMENT & FORGE (K)", "fn": func() -> void: close_nav_menu(); close_all_panels(); toggle_enhancement()},
			{"label": "✦  SKILLS (T)", "fn": func() -> void: open_exclusive_panel("skills")},
			{"label": "❖  QUESTS (J)", "fn": func() -> void: open_exclusive_panel("quests")},
			{"label": "🗺  WORLD MAP (M)", "fn": func() -> void: close_nav_menu(); close_all_panels(); toggle_world_map()},
		]},
		{"hdr": "SOCIAL & COMPANIONS", "items": [
			{"label": "⚔  GUILD (O)", "fn": func() -> void: open_exclusive_panel("guild")},
			{"label": "⚑  PARTY & FRIENDS", "fn": func() -> void: open_exclusive_panel("guild")},
			{"label": "★  PET COMPANIONS", "fn": func() -> void: open_exclusive_panel("pet")},
			{"label": "♞  MOUNTS (R)", "fn": func() -> void: open_exclusive_panel("mount")},
		]},
		{"hdr": "ECONOMY & REWARDS", "items": [
			{"label": "⚖  MARKETPLACE", "fn": func() -> void: open_exclusive_panel("marketplace")},
			{"label": "✧  SHOP & BOUTIQUE (B)", "fn": func() -> void: open_exclusive_panel("shop")},
			{"label": "♛  DAILY REWARDS", "fn": func() -> void: open_exclusive_panel("rewards")},
			{"label": "★  ACHIEVEMENTS", "fn": func() -> void: close_nav_menu(); close_all_panels(); if _expansion_panel != null: _expansion_panel.open_tab("achievements")},
			{"label": "⛏  GATHERING & CRAFTING (P)", "fn": func() -> void: close_nav_menu(); close_all_panels(); toggle_professions()},
		]},
		{"hdr": "SYSTEM", "items": [
			{"label": "Arena & Guild 5v5", "fn": func() -> void: close_nav_menu(); close_all_panels(); if _competitive_panel != null: _competitive_panel.open_tab("arena")},
			{"label": "World Boss & Raid", "fn": func() -> void: close_nav_menu(); close_all_panels(); if _raid_hud != null: _raid_hud.open_lobby()},
			{"label": "⚙  SETTINGS [Esc]", "fn": func() -> void: open_exclusive_panel("settings")},
			{"label": "Hide HUD (H)", "fn": func() -> void: close_nav_menu(); toggle_complete_hud()},
		]},
	]
	for sec in nav_sections:
		var sec_box := VBoxContainer.new()
		sec_box.add_theme_constant_override("separation", 3)
		var hdr_btn := Button.new()
		hdr_btn.text = "▼  %s" % str(sec["hdr"])
		hdr_btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		hdr_btn.custom_minimum_size = Vector2(196, 24)
		hdr_btn.add_theme_font_size_override("font_size", 11)
		hdr_btn.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
		EtheriaAuthTheme.style_secondary_button(hdr_btn)
		nav_vbox.add_child(hdr_btn)
		nav_vbox.add_child(sec_box)
		var s_title := str(sec["hdr"])
		hdr_btn.pressed.connect(func() -> void:
			sec_box.visible = not sec_box.visible
			hdr_btn.text = ("%s  %s" % ["▼" if sec_box.visible else "▶", s_title])
		)
		for it in sec["items"]:
			var ib := Button.new()
			ib.text = str(it["label"])
			ib.alignment = HORIZONTAL_ALIGNMENT_LEFT
			ib.custom_minimum_size = Vector2(196, 26)
			EtheriaAuthTheme.style_secondary_button(ib)
			ib.pressed.connect(it["fn"])
			sec_box.add_child(ib)

	# Compact Quest Tracker below menu
	_quest_tracker_panel = PanelContainer.new()
	_quest_tracker_panel.add_theme_stylebox_override("panel", _panel_style())
	tr_vbox.add_child(_quest_tracker_panel)

	var qtv := VBoxContainer.new()
	qtv.add_theme_constant_override("separation", 3)
	_quest_tracker_panel.add_child(qtv)

	var qt_hdr := HBoxContainer.new()
	qtv.add_child(qt_hdr)

	var qth := Label.new()
	qth.text = "QUEST TRACKER"
	qth.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if f_title != null:
		qth.add_theme_font_override("font", f_title)
	qth.add_theme_font_size_override("font_size", 11)
	qth.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	qt_hdr.add_child(qth)

	var qt_min_btn := Button.new()
	qt_min_btn.name = "QuestTrackerMinBtn"
	qt_min_btn.text = "−"
	qt_min_btn.tooltip_text = "Minimize / Restore Quest Tracker"
	qt_min_btn.custom_minimum_size = Vector2(22, 20)
	KenneyUIBridge.style_button(qt_min_btn, "default")
	qt_hdr.add_child(qt_min_btn)
	qt_min_btn.pressed.connect(func() -> void:
		var minimized := qt_min_btn.text == "−"
		qt_min_btn.text = "+" if minimized else "−"
		_quest_tracker_lbl.visible = not minimized
		if minimized:
			_nav_status_lbl.visible = false
			_nav_btn.visible = false
			_nav_cancel_btn.visible = false
		else:
			_refresh_nav_hud()
	)

	_quest_tracker_lbl = Label.new()
	_quest_tracker_lbl.text = "No active quest • Press J for Journal"
	_quest_tracker_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if f_body != null:
		_quest_tracker_lbl.add_theme_font_override("font", f_body)
	_quest_tracker_lbl.add_theme_font_size_override("font_size", 11)
	_quest_tracker_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	qtv.add_child(_quest_tracker_lbl)

	_nav_status_lbl = Label.new()
	_nav_status_lbl.text = ""
	_nav_status_lbl.visible = false
	_nav_status_lbl.add_theme_font_size_override("font_size", 10)
	_nav_status_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_SAPPHIRE_SOFT)
	qtv.add_child(_nav_status_lbl)

	var nav_row := HBoxContainer.new()
	nav_row.add_theme_constant_override("separation", 4)
	qtv.add_child(nav_row)

	_nav_btn = Button.new()
	_nav_btn.text = "AUTO-NAVIGATE"
	_nav_btn.visible = false
	_nav_btn.custom_minimum_size = Vector2(146, 26)
	EtheriaAuthTheme.style_primary_button(_nav_btn)
	_nav_btn.pressed.connect(func() -> void:
		if _quest_nav == null:
			return
		if _quest_nav.get_state() == QuestAutoNavigator.NavState.NAVIGATING:
			_quest_nav.pause_navigation("Paused by user")
		else:
			_quest_nav.start_navigation(true)
	)
	nav_row.add_child(_nav_btn)

	_nav_cancel_btn = Button.new()
	_nav_cancel_btn.text = "✕"
	_nav_cancel_btn.visible = false
	_nav_cancel_btn.custom_minimum_size = Vector2(28, 26)
	EtheriaAuthTheme.style_secondary_button(_nav_cancel_btn)
	_nav_cancel_btn.pressed.connect(func() -> void:
		if _quest_nav != null:
			_quest_nav.cancel_navigation("Cancelled")
	)
	nav_row.add_child(_nav_cancel_btn)

	_quest_toast_label = Label.new()
	_quest_toast_label.text = "Press J for Quest Journal • E to Interact"
	_quest_toast_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_quest_toast_label.offset_top = -108
	_quest_toast_label.offset_bottom = -84
	_quest_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_quest_toast_label.add_theme_font_override("font", f_body)
	_quest_toast_label.add_theme_font_size_override("font_size", 13)
	_quest_toast_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	root.add_child(_quest_toast_label)

	# Bottom-center utility bar: HP Potion, MP Potion, Dash, Mount
	var hotbar_wrap := HBoxContainer.new()
	_hotbar_wrap = hotbar_wrap
	hotbar_wrap.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	hotbar_wrap.offset_left = -310
	hotbar_wrap.offset_right = -10
	hotbar_wrap.offset_top = -76
	hotbar_wrap.offset_bottom = -14
	hotbar_wrap.alignment = BoxContainer.ALIGNMENT_CENTER
	hotbar_wrap.add_theme_constant_override("separation", 8)
	hotbar_wrap.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(hotbar_wrap)

	# Quick HP & MP Potion Buttons with dedicated large icons & corner stack badges
	_hp_pot_btn = _make_hud_icon_button("QuickHpPotionBtn", "res://assets/ui/item_icons/potion_hp_minor.png", "Use HP Potion (Z)", "Z", "x0", "danger")
	_hp_pot_btn.pressed.connect(func() -> void:
		if _inventory_manager != null:
			_inventory_manager.use_quick_potion("hp")
			_refresh_potion_buttons()
	)
	hotbar_wrap.add_child(_hp_pot_btn)

	_mp_pot_btn = _make_hud_icon_button("QuickMpPotionBtn", "res://assets/ui/item_icons/potion_mp_minor.png", "Use MP Potion (X)", "X", "x0", "default")
	_mp_pot_btn.pressed.connect(func() -> void:
		if _inventory_manager != null:
			_inventory_manager.use_quick_potion("mp")
			_refresh_potion_buttons()
	)
	hotbar_wrap.add_child(_mp_pot_btn)

	# Quick Dash & Quick Mount Buttons
	var dash_hud_btn := _make_hud_icon_button("QuickDashBtn", "res://assets/ui/skill_icons/archer/evasive_step.png", "Dash / Dodge (Q)", "Q", "", "default")
	dash_hud_btn.pressed.connect(func() -> void:
		if _player != null and is_instance_valid(_player):
			_player.trigger_dash()
	)
	hotbar_wrap.add_child(dash_hud_btn)

	var mount_hud_btn := _make_hud_icon_button("QuickMountBtn", "res://assets/ui/item_icons/cat_mount.png", "Summon / Dismount Active Mount (R)", "R", "", "gold")
	mount_hud_btn.pressed.connect(func() -> void:
		if _mount_manager != null and _player != null and is_instance_valid(_player):
			if _mount_manager.get_owned_mount_ids().is_empty():
				open_exclusive_panel("mount")
			else:
				_mount_manager.toggle_quick_mount(_player)
	)
	hotbar_wrap.add_child(mount_hud_btn)

	# Bottom-right Combat Cluster: real class skill slots plus separate basic attack button.
	var combat_br := HBoxContainer.new()
	combat_br.name = "BottomRightCombatCluster"
	combat_br.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	combat_br.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	combat_br.offset_left = -480
	combat_br.offset_top = -82
	combat_br.offset_right = -16
	combat_br.offset_bottom = -14
	combat_br.alignment = BoxContainer.ALIGNMENT_END
	combat_br.add_theme_constant_override("separation", 8)
	combat_br.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(combat_br)

	_hotbar_hbox = HBoxContainer.new()
	_hotbar_hbox.add_theme_constant_override("separation", 6)
	combat_br.add_child(_hotbar_hbox)

	_basic_atk_btn = Button.new()
	_basic_atk_btn.name = "BasicAttackBtn"
	_basic_atk_btn.text = ""
	_basic_atk_btn.tooltip_text = "Basic Attack (Auto-Attack)"
	_basic_atk_btn.custom_minimum_size = Vector2(66, 66)
	_basic_atk_btn.expand_icon = true
	if ResourceLoader.exists("res://assets/ui/item_icons/attack_sword.png"):
		_basic_atk_btn.icon = load("res://assets/ui/item_icons/attack_sword.png") as Texture2D
	_basic_atk_btn.add_theme_stylebox_override("normal", KenneyUIBridge.make_round_badge_style(Color(0.86, 0.68, 0.30, 0.96)))
	_basic_atk_btn.add_theme_stylebox_override("hover", KenneyUIBridge.make_round_badge_style(Color(1.0, 0.84, 0.44, 1.0)))
	_basic_atk_btn.add_theme_stylebox_override("pressed", KenneyUIBridge.make_round_badge_style(Color(0.62, 0.46, 0.18, 0.98)))
	_basic_atk_btn.pressed.connect(func() -> void:
		if _skill_ctrl != null:
			_skill_ctrl.activate_basic_attack()
	)
	combat_br.add_child(_basic_atk_btn)

	_tooltip = SkillTooltipPanel.new()
	root.add_child(_tooltip)

	_level_up_banner = PanelContainer.new()
	_level_up_banner.visible = false
	_level_up_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_level_up_banner.offset_left = -180
	_level_up_banner.offset_right = 180
	_level_up_banner.offset_top = 80
	_level_up_banner.offset_bottom = 160
	_level_up_banner.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(_level_up_banner)

	_level_up_label = Label.new()
	_level_up_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		_level_up_label.add_theme_font_override("font", f_title)
	_level_up_label.add_theme_font_size_override("font_size", 18)
	_level_up_label.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	_level_up_banner.add_child(_level_up_label)

	_event_hud = WorldEventHud.new()
	root.add_child(_event_hud)

	_dungeon_hud = DungeonHud.new()
	root.add_child(_dungeon_hud)

	_party_hud = PartyHud.new()
	root.add_child(_party_hud)

	_chat_panel = ChatPanel.new()
	root.add_child(_chat_panel)

	_mobile_hud = MobileTouchHud.new()
	_mobile_hud.add_to_group("mobile_touch_hud")
	root.add_child(_mobile_hud)

	# Dedicated high-priority ModalLayer so HUD overlays (ChatPanel, WorldEventHud) never overlap modals
	var modal_layer := CanvasLayer.new()
	modal_layer.name = "ModalLayer"
	modal_layer.layer = 25
	add_child(modal_layer)
	var modal_root := Control.new()
	modal_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	KenneyUIBridge.apply_theme(modal_root)
	modal_layer.add_child(modal_root)

	_quest_journal = QuestJournalPanel.new()
	modal_root.add_child(_quest_journal)

	_inventory_panel = InventoryPanel.new()
	modal_root.add_child(_inventory_panel)

	_enhancement_panel = EnhancementPanel.new()
	modal_root.add_child(_enhancement_panel)

	_legendary_modal = LegendaryAcquisitionModal.new()
	modal_root.add_child(_legendary_modal)

	_profession_panel = ProfessionPanel.new()
	modal_root.add_child(_profession_panel)

	_crafting_panel = CraftingPanel.new()
	modal_root.add_child(_crafting_panel)

	_gather_box = PanelContainer.new()
	_gather_box.visible = false
	_gather_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_gather_box.offset_left = -170
	_gather_box.offset_right = 170
	_gather_box.offset_top = -175
	_gather_box.offset_bottom = -120
	_gather_box.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(_gather_box)

	var gvbox := VBoxContainer.new()
	gvbox.add_theme_constant_override("separation", 4)
	_gather_box.add_child(gvbox)

	_gather_lbl = Label.new()
	_gather_lbl.text = "Gathering..."
	_gather_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_body != null:
		_gather_lbl.add_theme_font_override("font", f_body)
	_gather_lbl.add_theme_font_size_override("font_size", 13)
	_gather_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	gvbox.add_child(_gather_lbl)

	_gather_bar = ProgressBar.new()
	_gather_bar.show_percentage = false
	_gather_bar.custom_minimum_size = Vector2(0, 12)
	gvbox.add_child(_gather_bar)

	_social_panel = SocialPanel.new()
	modal_root.add_child(_social_panel)

	_death_modal = DeathRespawnModal.new()
	modal_root.add_child(_death_modal)

	_dialogue_modal = NpcDialogueModal.new()
	modal_root.add_child(_dialogue_modal)

	_world_map_panel = WorldMapPanel.new()
	_world_map_panel.navigate_requested.connect(func(target_pos: Vector3, label: String) -> void:
		if _quest_nav != null and _quest_nav.has_method("start_navigation_to"):
			_quest_nav.start_navigation_to(target_pos, label)
		elif _quest_nav != null and _quest_nav.has_method("navigate_to"):
			_quest_nav.navigate_to(target_pos, label)
	)
	modal_root.add_child(_world_map_panel)

	_skill_book_panel = SkillBookPanel.new()
	modal_root.add_child(_skill_book_panel)

	_skill_tree_panel = SkillTreePanel.new()
	modal_root.add_child(_skill_tree_panel)

	_settings_panel = SettingsPanel.new()
	_settings_panel.settings_applied.connect(apply_hud_preferences)
	_settings_panel.home_confirmed.connect(func() -> void: return_to_characters_requested.emit())
	_settings_panel.logout_confirmed.connect(func() -> void: logout_requested.emit())
	modal_root.add_child(_settings_panel)
	apply_hud_preferences(_settings_panel.get_settings_data())

	_boutique_panel = BoutiquePanel.new()
	modal_root.add_child(_boutique_panel)

	_teleport_modal = TeleportModal.new()
	modal_root.add_child(_teleport_modal)

	_admin_panel = AdminPanel.new()
	modal_root.add_child(_admin_panel)

	_expansion_panel = ProgressionExpansionPanel.new()
	_expansion_panel.hatch_pet_requested.connect(_on_hatch_pet_requested)
	_expansion_panel.summon_pet_requested.connect(_on_summon_pet_requested)
	_expansion_panel.accept_job_quest_requested.connect(func(st: int) -> void: _on_job_quest_action("accept", st))
	_expansion_panel.complete_job_quest_requested.connect(func(st: int) -> void: _on_job_quest_action("complete", st))
	_expansion_panel.advance_job_requested.connect(_on_advance_job_requested)
	modal_root.add_child(_expansion_panel)

	_competitive_panel = CompetitivePanel.new()
	modal_root.add_child(_competitive_panel)
	_raid_mgr = RaidInstanceManager.new()
	_raid_mgr.name = "RaidInstanceManager"
	add_child(_raid_mgr)
	_raid_hud = RaidHud.new()
	root.add_child(_raid_hud)
	_raid_hud.bind_manager(_raid_mgr, 1, "Adventurer", "Warrior")
	_char_profile_panel = CharacterProfilePanel.new()
	modal_root.add_child(_char_profile_panel)
	KenneyUIBridge.apply_theme(root)
	_mount_manager = MountManager.new()
	_mount_manager.name = "MountManager"
	add_child(_mount_manager)
	_mount_panel = MountCollectionPanel.new()
	_mount_panel.bind_mount_manager(_mount_manager)
	modal_root.add_child(_mount_panel)
	_marketplace_panel = MarketplacePanel.new()
	modal_root.add_child(_marketplace_panel)
	_stat_alloc_panel = StatAllocationPanel.new()
	_stat_alloc_panel.allocation_confirmed.connect(_submit_stat_allocation)
	modal_root.add_child(_stat_alloc_panel)
	_main_menu_hub = MainMenuHubModal.new()
	_main_menu_hub.feature_selected.connect(_on_hub_feature_selected)
	modal_root.add_child(_main_menu_hub)
	_tutorial_overlay = BeginnerTutorialOverlay.new()
	_tutorial_overlay.visible = false
	modal_root.add_child(_tutorial_overlay)

	for modal_node in [
		_social_panel, _death_modal, _dialogue_modal, _world_map_panel,
		_skill_book_panel, _skill_tree_panel, _settings_panel, _boutique_panel,
		_teleport_modal, _admin_panel, _expansion_panel, _competitive_panel,
		_char_profile_panel, _mount_panel, _marketplace_panel, _stat_alloc_panel,
		_main_menu_hub, _inventory_panel, _quest_journal,
		_enhancement_panel, _profession_panel
	]:
		if modal_node != null and not modal_node.is_in_group("blocking_ui_modals"):
			modal_node.add_to_group("blocking_ui_modals")

	# Top-center Monster Target Frame (HP, MP, Level, Classification, State)
	_monster_target_box = PanelContainer.new()
	_monster_target_box.visible = false
	_monster_target_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_monster_target_box.offset_left = -180
	_monster_target_box.offset_right = 180
	_monster_target_box.offset_top = 14
	_monster_target_box.offset_bottom = 104
	_monster_target_box.add_theme_stylebox_override("panel", _panel_style())
	root.add_child(_monster_target_box)

	var tvbox := VBoxContainer.new()
	tvbox.add_theme_constant_override("separation", 3)
	_monster_target_box.add_child(tvbox)

	_target_title_lbl = Label.new()
	_target_title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_title_lbl.add_theme_font_size_override("font_size", 14)
	_target_title_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	tvbox.add_child(_target_title_lbl)

	_target_hp_bar = ProgressBar.new()
	_target_hp_bar.show_percentage = false
	_target_hp_bar.custom_minimum_size = Vector2(0, 14)
	var thp_fill := StyleBoxFlat.new()
	thp_fill.bg_color = Color(0.84, 0.20, 0.22)
	thp_fill.set_corner_radius_all(3)
	KenneyUIBridge.style_progress_bar(_target_hp_bar, "hp")
	tvbox.add_child(_target_hp_bar)

	_target_hp_lbl = Label.new()
	_target_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_hp_lbl.add_theme_font_size_override("font_size", 11)
	_target_hp_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	tvbox.add_child(_target_hp_lbl)

	_target_mp_bar = ProgressBar.new()
	_target_mp_bar.show_percentage = false
	_target_mp_bar.custom_minimum_size = Vector2(0, 10)
	var tmp_fill := StyleBoxFlat.new()
	tmp_fill.bg_color = Color(0.22, 0.56, 0.94)
	tmp_fill.set_corner_radius_all(3)
	KenneyUIBridge.style_progress_bar(_target_mp_bar, "mp")
	tvbox.add_child(_target_mp_bar)

	_target_mp_lbl = Label.new()
	_target_mp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_mp_lbl.add_theme_font_size_override("font_size", 10)
	_target_mp_lbl.add_theme_color_override("font_color", Color(0.70, 0.86, 1.0))
	tvbox.add_child(_target_mp_lbl)

	_target_status_lbl = Label.new()
	_target_status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_target_status_lbl.add_theme_font_size_override("font_size", 10)
	_target_status_lbl.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_MUTED)
	tvbox.add_child(_target_status_lbl)


func get_event_hud() -> WorldEventHud:
	return _event_hud


func toggle_boutique() -> void:
	if _boutique_panel != null:
		if _boutique_panel.visible:
			_boutique_panel.visible = false
		else:
			_boutique_panel.open_boutique()


func get_boutique_panel() -> BoutiquePanel:
	return _boutique_panel


func bind_skill_tree_manager(stm: SkillTreeManager, class_id: String) -> void:
	_skill_tree_manager = stm
	if _skill_tree_manager != null and not _skill_tree_manager.skill_tree_updated.is_connected(_on_skill_tree_updated):
		_skill_tree_manager.skill_tree_updated.connect(_on_skill_tree_updated)
	if _skill_ctrl != null:
		_skill_ctrl.set_skill_tree_manager(stm)
		bind_skill_controller(_skill_ctrl)
	if _skill_tree_panel != null:
		_skill_tree_panel.bind_managers(stm, _skill_ctrl, class_id)


func _on_skill_tree_updated() -> void:
	if _skill_ctrl != null:
		_skill_ctrl.refresh_from_skill_tree()
		bind_skill_controller(_skill_ctrl)


func toggle_skill_tree() -> void:
	if _skill_tree_panel != null:
		if _skill_tree_panel.visible:
			_skill_tree_panel.visible = false
		else:
			_skill_tree_panel.open_panel()


func get_skill_tree_panel() -> SkillTreePanel:
	return _skill_tree_panel


func get_mobile_hud() -> MobileTouchHud:
	return _mobile_hud


func get_teleport_modal() -> TeleportModal:
	return _teleport_modal


func open_teleport_modal(char_level: int, discovered: Dictionary = {}) -> void:
	if _teleport_modal != null:
		_teleport_modal.open_teleport(char_level, discovered)


func set_location_text(txt: String) -> void:
	if _location_label != null:
		_location_label.text = txt


func bind_admin_manager(adm: AdminToolsManager, stm: SkillTreeManager) -> void:
	_admin_mgr = adm
	if _admin_panel != null:
		_admin_panel.bind_context(adm, _inventory_manager, stm, _quest_manager, _player)


func get_admin_panel() -> AdminPanel:
	return _admin_panel


func get_expansion_panel() -> ProgressionExpansionPanel:
	return _expansion_panel


func _on_job_quest_action(action: String, target_stage: int) -> void:
	if _gateway == null or _character_id <= 0 or not _gateway.has_method("api_request"):
		return
	_gateway.api_request(HTTPClient.METHOD_POST, "/api/expansion/job_quest", {
		"character_id": _character_id,
		"action": action,
		"target_stage": target_stage,
	}, func(ok: bool, _code: int, data: Dictionary) -> void:
		if ok:
			var qst := str(data.get("status", action))
			_on_quest_feedback("Job Quest (%s): %s" % [str(data.get("quest_id", "")), qst.capitalize()])
			_refresh_job_progression_from_server()
		else:
			_on_quest_feedback("Job Quest failed: %s" % str(data.get("error", "Unavailable")))
	)


func _on_advance_job_requested() -> void:
	if _gateway == null or _character_id <= 0 or not _gateway.has_method("api_request"):
		return
	_gateway.api_request(HTTPClient.METHOD_POST, "/api/expansion/jobs/advance", {
		"character_id": _character_id,
	}, func(ok: bool, _code: int, data: Dictionary) -> void:
		if ok and bool(data.get("advanced", false)):
			var new_stage := int(data.get("job_stage", 1))
			var new_title := str(data.get("job_title", ""))
			if _gateway.get("selected_character") is Dictionary:
				var ch: Dictionary = _gateway.get("selected_character")
				ch["job_stage"] = new_stage
				ch["job_title"] = new_title
			if _expansion_panel != null:
				_expansion_panel.set_character_context(
					str(_gateway.selected_character.get("class_id", "warrior")) if _gateway.get("selected_character") is Dictionary else "warrior",
					int(_gateway.selected_character.get("level", 1)) if _gateway.get("selected_character") is Dictionary else 1,
					new_stage,
					int(_gateway.selected_character.get("gold", 0)) if _gateway.get("selected_character") is Dictionary else 0
				)
			_on_quest_feedback("Congratulations! Advanced to %s (Stage %d)!" % [new_title, new_stage])
			sync_character_profile()
		else:
			_on_quest_feedback("Job Advancement blocked: %s" % str(data.get("error", "Complete the Job Quest and reach the required level.")))
	)


func _refresh_job_progression_from_server() -> void:
	if _gateway == null or _character_id <= 0 or not _gateway.has_method("api_request"):
		return
	_gateway.api_request(HTTPClient.METHOD_GET, "/api/expansion/jobs?character_id=%d" % _character_id, {},
		func(ok: bool, _code: int, data: Dictionary) -> void:
			if ok and _expansion_panel != null and data.get("job_quests") is Dictionary:
				_expansion_panel.set_job_quests(data["job_quests"] as Dictionary)
	)


func get_competitive_panel() -> CompetitivePanel:
	return _competitive_panel


func get_raid_hud() -> RaidHud:
	return _raid_hud


func get_raid_manager() -> RaidInstanceManager:
	return _raid_mgr


func get_character_profile_panel() -> CharacterProfilePanel:
	return _char_profile_panel


func _make_hud_icon_button(btn_name: String, icon_path: String, tip: String, key_txt: String, count_txt: String, variant: String) -> Button:
	var btn := Button.new()
	btn.name = btn_name
	btn.text = ""
	btn.tooltip_text = tip
	btn.custom_minimum_size = Vector2(66, 66)
	KenneyUIBridge.style_button(btn, variant)

	var ico := TextureRect.new()
	ico.set_anchors_preset(Control.PRESET_FULL_RECT)
	ico.offset_left = 9
	ico.offset_right = -9
	ico.offset_top = 8
	ico.offset_bottom = -10
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(icon_path):
		ico.texture = load(icon_path) as Texture2D
	btn.add_child(ico)

	if not key_txt.is_empty():
		var klbl := Label.new()
		klbl.text = key_txt
		klbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
		klbl.offset_left = 5
		klbl.offset_top = 2
		klbl.add_theme_font_size_override("font_size", 10)
		klbl.add_theme_color_override("font_color", KenneyUIBridge.COL_GOLD_BRIGHT)
		klbl.add_theme_color_override("font_outline_color", Color.BLACK)
		klbl.add_theme_constant_override("outline_size", 3)
		klbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(klbl)

	if not count_txt.is_empty():
		var clbl := Label.new()
		clbl.text = count_txt
		clbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		clbl.offset_left = -40
		clbl.offset_right = -5
		clbl.offset_top = -18
		clbl.offset_bottom = -3
		clbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		clbl.add_theme_font_size_override("font_size", 12)
		clbl.add_theme_color_override("font_color", Color.WHITE)
		clbl.add_theme_color_override("font_outline_color", Color.BLACK)
		clbl.add_theme_constant_override("outline_size", 3)
		clbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(clbl)
		btn.set_meta("count_label", clbl)
	return btn


func _refresh_potion_buttons() -> void:
	if _inventory_manager == null:
		return
	var hp_cnt := 0
	for pid in ["potion_health_minor", "potion_hp_lesser", "potion_hp_greater", "potion_hp_superior", "potion_hp_legendary"]:
		hp_cnt += _inventory_manager.get_item_count(pid)
	var mp_cnt := 0
	for pid in ["potion_mana_minor", "potion_mp_lesser", "potion_mp_greater", "potion_mp_superior", "potion_mp_legendary"]:
		mp_cnt += _inventory_manager.get_item_count(pid)
	if _hp_pot_btn != null:
		var h_lbl := _hp_pot_btn.get_meta("count_label", null) as Label
		if h_lbl != null:
			h_lbl.text = "x%d" % hp_cnt
		_hp_pot_btn.disabled = hp_cnt <= 0
	if _mp_pot_btn != null:
		var m_lbl := _mp_pot_btn.get_meta("count_label", null) as Label
		if m_lbl != null:
			m_lbl.text = "x%d" % mp_cnt
		_mp_pot_btn.disabled = mp_cnt <= 0


func _on_hud_equipment_changed() -> void:
	if _char_profile_panel != null and _char_profile_panel.visible:
		sync_character_profile()


func sync_character_profile(world_model: Node3D = null) -> void:
	if _char_profile_panel == null:
		return
	var gw := get_node_or_null("/root/AuthGateway")
	var ch: Dictionary = {}
	if gw != null and gw.get("selected_character") is Dictionary:
		ch = (gw.get("selected_character") as Dictionary).duplicate(true)
	var cid := int(ch.get("id", 0))
	var lv := int(ch.get("level", 0))
	if lv <= 0 and _quest_manager != null:
		lv = _quest_manager.get_level()
	lv = maxi(1, lv)
	var cls := str(ch.get("class_id", ch.get("class", "warrior"))).to_lower()
	var nm := str(ch.get("name", _name_label.text if _name_label != null and not _name_label.text.is_empty() else "Adventurer"))
	var exp_cur := int(ch.get("experience", 0))
	var exp_req := maxi(1, int(ch.get("exp_to_next", lv * lv * 100)))
	var unspent_stat := int(ch.get("unspent_stat_points", maxi(0, (lv - 1) * 5)))
	var unspent_skill := int(ch.get("unspent_skill_points", lv * 3))
	if _skill_book_panel != null and _skill_book_panel.has_method("get_unspent_points"):
		unspent_skill = int(_skill_book_panel.call("get_unspent_points"))
	var profile_data := {
		"id": cid,
		"name": nm,
		"title": str(ch.get("title", "Game Master" if str(ch.get("account_role", "")).to_upper() == "GAME_MASTER" else "Dawn Seeker")),
		"class": cls,
		"job_name": str(ch.get("job_title", cls.capitalize() + " (Job 1)")),
		"base_level": lv,
		"job_level": maxi(1, int(ch.get("job_level", 1))),
		"base_exp": exp_cur,
		"exp_to_next": exp_req,
		"guild_name": str(ch.get("guild_name", "None")),
		"stat_points": unspent_stat,
		"skill_points": unspent_skill,
		"gender": str(ch.get("gender", "male")),
		"model_style": str(ch.get("model_style", "")),
		"equipped_wings": str(ch.get("equipped_wings", "")),
		"free_stat_resets_remaining": int(ch.get("free_stat_resets_remaining", 3)),
		"stat_reset_scroll_count": int(ch.get("stat_reset_scroll_count", 0)),
		"allocated_stats": {
			"str": maxi(0, int(ch.get("stat_str", 5)) - 5),
			"agi": maxi(0, int(ch.get("stat_agi", 5)) - 5),
			"vit": maxi(0, int(ch.get("stat_vit", 5)) - 5),
			"int": maxi(0, int(ch.get("stat_int", 5)) - 5),
			"dex": maxi(0, int(ch.get("stat_dex", 5)) - 5),
			"luk": maxi(0, int(ch.get("stat_luk", 5)) - 5),
		},
	}
	var eq: Dictionary = {}
	if _inventory_manager != null and _inventory_manager.has_method("get_equipped"):
		eq = (_inventory_manager.call("get_equipped") as Dictionary).duplicate(true)
	elif ch.get("equipped_items") is Dictionary:
		eq = (ch.get("equipped_items") as Dictionary).duplicate(true)
	var resolved_model := world_model
	if resolved_model == null and _player != null and is_instance_valid(_player):
		resolved_model = _player.get_node_or_null("Visual/Model") as Node3D
		if resolved_model == null:
			resolved_model = _player.get_node_or_null("Visual") as Node3D
	_char_profile_panel.bind_character(profile_data, eq, resolved_model)


func get_tutorial_overlay() -> BeginnerTutorialOverlay:
	return _tutorial_overlay


func bind_quest_navigator(nav: QuestAutoNavigator) -> void:
	_quest_nav = nav
	if _quest_nav != null:
		if not _quest_nav.state_changed.is_connected(_on_nav_state_changed):
			_quest_nav.state_changed.connect(_on_nav_state_changed)
		if not _quest_nav.path_updated.is_connected(_on_nav_path_updated):
			_quest_nav.path_updated.connect(_on_nav_path_updated)
	if _quest_journal != null:
		_quest_journal.bind_navigator(_quest_nav)
	if _world_map_panel != null:
		_world_map_panel.bind_navigator(_quest_nav, _quest_manager)
	_refresh_nav_hud()


func _on_minimap_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_minimap_zoom = clampf(_minimap_zoom + 0.15, 0.85, 2.5)
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_minimap_zoom = clampf(_minimap_zoom - 0.15, 0.85, 2.5)
			get_viewport().set_input_as_handled()
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if _minimap_canvas == null or _quest_nav == null:
				return
			var c_size := maxf(1.0, _minimap_canvas.size.x)
			var canvas_pos: Vector2 = mb.position - _minimap_canvas.position
			var wx := (canvas_pos.x / c_size) * 112.0 - 56.0
			var wz := (canvas_pos.y / c_size) * 112.0 - 56.0
			if wx < -55.0 or wx > 55.0 or wz < -55.0 or wz > 45.0:
				if _status_label != null:
					_status_label.text = "Destination unreachable."
				return
			var world_pos := Vector3(wx, 0.0, wz)
			if _player != null and is_instance_valid(_player) and _player.get_world_3d() != null:
				var nav_map := _player.get_world_3d().navigation_map
				if nav_map.is_valid():
					var nav_pt := NavigationServer3D.map_get_closest_point(nav_map, world_pos)
					if nav_pt.distance_to(world_pos) <= 12.0:
						world_pos = nav_pt
			_quest_nav.navigate_to_position(world_pos, "Minimap (%.0f, %.0f)" % [world_pos.x, world_pos.z])
			if _status_label != null:
				_status_label.text = "Navigating (%.0f, %.0f)" % [world_pos.x, world_pos.z]
			get_viewport().set_input_as_handled()


func _on_nav_path_updated(points: PackedVector3Array, _dest_pos: Vector3) -> void:
	if _minimap_route_line == null:
		return
	_minimap_route_line.clear_points()
	if points.size() < 2 or _quest_nav == null or _quest_nav.get_state() != QuestAutoNavigator.NavState.NAVIGATING:
		_minimap_route_line.visible = false
		return
	var c_size := _minimap_canvas.size.x if _minimap_canvas != null and _minimap_canvas.size.x > 1.0 else _minimap_size
	for pt in points:
		var nx := clampf((pt.x + 56.0) / 112.0, 0.02, 0.98)
		var nz := clampf((pt.z + 56.0) / 112.0, 0.02, 0.98)
		_minimap_route_line.add_point(Vector2(nx * c_size, nz * c_size))
	_minimap_route_line.visible = true


func _on_nav_state_changed(_st: int, _txt: String, _dest: Dictionary) -> void:
	_refresh_nav_hud()


func _refresh_nav_hud() -> void:
	if _nav_btn == null or _quest_manager == null:
		return
	var qid := _quest_manager.get_tracked_quest_id()
	var has_q := not qid.is_empty()
	_nav_btn.visible = has_q
	if _nav_cancel_btn != null:
		_nav_cancel_btn.visible = has_q and _quest_nav != null and _quest_nav.get_state() in [QuestAutoNavigator.NavState.NAVIGATING, QuestAutoNavigator.NavState.PAUSED]
	if _minimap_route_line != null and (_quest_nav == null or _quest_nav.get_state() != QuestAutoNavigator.NavState.NAVIGATING):
		_minimap_route_line.visible = false
	if not has_q:
		if _nav_status_lbl != null: _nav_status_lbl.visible = false
		if _minimap_quest_dot != null: _minimap_quest_dot.visible = false
		return
	var q := QuestCatalog.get_quest(qid)
	var info := QuestDestinationResolver.resolve_quest(q, _quest_manager)
	if _minimap_quest_dot != null:
		if bool(info.get("valid", false)):
			var dp: Vector3 = info["pos"]
			var c_size := _minimap_canvas.size.x if _minimap_canvas != null and _minimap_canvas.size.x > 1.0 else _minimap_size
			var nx := clampf((dp.x + 56.0) / 112.0, 0.02, 0.98)
			var nz := clampf((dp.z + 56.0) / 112.0, 0.02, 0.98)
			_minimap_quest_dot.position = Vector2(nx * c_size - 4.0, nz * c_size - 4.0)
			_minimap_quest_dot.visible = true
		else:
			_minimap_quest_dot.visible = false
	if _quest_nav != null:
		var st := _quest_nav.get_state()
		match st:
			QuestAutoNavigator.NavState.NAVIGATING:
				_nav_btn.text = "NAVIGATING..."
			QuestAutoNavigator.NavState.PAUSED:
				_nav_btn.text = "RESUME NAV"
			QuestAutoNavigator.NavState.REACHED:
				_nav_btn.text = "ARRIVED"
			_:
				_nav_btn.text = "AUTO-NAVIGATE"
		if _nav_status_lbl != null:
			var dist := _quest_nav.get_distance_to_destination()
			if dist >= 0.0:
				_nav_status_lbl.text = "%s • %.0fm" % [str(info.get("target_name", "")), dist]
				_nav_status_lbl.visible = true
			elif bool(info.get("valid", false)) and _player != null:
				var dp2: Vector3 = info["pos"]
				var d2 := Vector2(_player.global_position.x - dp2.x, _player.global_position.z - dp2.z).length()
				_nav_status_lbl.text = "%s • %.0fm" % [str(info.get("target_name", "")), d2]
				_nav_status_lbl.visible = true
			else:
				_nav_status_lbl.text = _quest_nav.get_status_text()
				_nav_status_lbl.visible = not _nav_status_lbl.text.is_empty()


func show_monster_target(target: Node3D) -> void:
	_active_monster_target = target
	_refresh_monster_target_ui()


func set_monster_target(target: Node3D) -> void:
	show_monster_target(target)


func get_active_monster_target() -> Node3D:
	if _active_monster_target == null or not is_instance_valid(_active_monster_target):
		return null
	if _active_monster_target.has_method("is_alive") and not _active_monster_target.is_alive():
		clear_monster_target()
		return null
	return _active_monster_target


func clear_monster_target() -> void:
	_active_monster_target = null
	if _monster_target_box != null:
		_monster_target_box.visible = false


const BOSS_BAR_FRAME_TEX := "res://assets/ui/kenney_ui/PNG/Red/Default/button_rectangle_depth_border.png"

func _boss_target_style() -> StyleBox:
	if ResourceLoader.exists(BOSS_BAR_FRAME_TEX):
		var tex := load(BOSS_BAR_FRAME_TEX) as Texture2D
		if tex != null:
			var st := StyleBoxTexture.new()
			st.texture = tex
			st.texture_margin_left = 24
			st.texture_margin_top = 16
			st.texture_margin_right = 24
			st.texture_margin_bottom = 16
			st.content_margin_left = 18
			st.content_margin_top = 10
			st.content_margin_right = 18
			st.content_margin_bottom = 10
			return st
	var fb := StyleBoxFlat.new()
	fb.bg_color = Color(0.14, 0.05, 0.07, 0.94)
	fb.border_color = Color(0.95, 0.30, 0.22, 0.95)
	fb.set_border_width_all(2)
	fb.set_corner_radius_all(8)
	return fb


func _refresh_monster_target_ui() -> void:
	if _monster_target_box == null:
		return
	if _active_monster_target == null or not is_instance_valid(_active_monster_target) or (_active_monster_target.has_method("is_alive") and not _active_monster_target.is_alive()):
		_active_monster_target = null
		_monster_target_box.visible = false
		return
	_monster_target_box.visible = true
	var tname: String = str(_active_monster_target.get("target_name")) if _active_monster_target.get("target_name") != null else String(_active_monster_target.name)
	var lv: int = int(_active_monster_target.get("monster_level")) if _active_monster_target.get("monster_level") != null else 1
	var cls: String = str(_active_monster_target.get("classification")) if _active_monster_target.get("classification") != null else "normal"

	var badge := ""
	var title_col := EtheriaAuthTheme.COL_GOLD_BRIGHT
	if cls == "boss":
		badge = "[BOSS] "
		title_col = Color(1.0, 0.36, 0.24)
		_monster_target_box.offset_left = -245
		_monster_target_box.offset_right = 245
		_monster_target_box.offset_bottom = 114
		_monster_target_box.add_theme_stylebox_override("panel", _boss_target_style())
	elif cls == "mini_boss":
		badge = "[MINI-BOSS] "
		title_col = Color(1.0, 0.58, 0.20)
		_monster_target_box.offset_left = -230
		_monster_target_box.offset_right = 230
		_monster_target_box.offset_bottom = 110
		_monster_target_box.add_theme_stylebox_override("panel", _boss_target_style())
	elif cls == "elite":
		badge = "[ELITE] "
		title_col = Color(1.0, 0.84, 0.30)
		_monster_target_box.offset_left = -195
		_monster_target_box.offset_right = 195
		_monster_target_box.offset_bottom = 104
		_monster_target_box.add_theme_stylebox_override("panel", _panel_style())
	elif cls == "rare":
		badge = "[RARE] "
		title_col = Color(0.45, 0.88, 1.0)
		_monster_target_box.offset_left = -190
		_monster_target_box.offset_right = 190
		_monster_target_box.offset_bottom = 104
		_monster_target_box.add_theme_stylebox_override("panel", _panel_style())
	else:
		badge = "[STRONG] " if cls == "strong" else ""
		_monster_target_box.offset_left = -180
		_monster_target_box.offset_right = 180
		_monster_target_box.offset_bottom = 104
		_monster_target_box.add_theme_stylebox_override("panel", _panel_style())

	_target_title_lbl.add_theme_color_override("font_color", title_col)
	_target_title_lbl.text = "%sLv.%d %s" % [badge, lv, tname]
	var chp: int = int(_active_monster_target.get("current_hp")) if _active_monster_target.get("current_hp") != null else 100
	var mhp: int = maxi(int(_active_monster_target.get("max_hp")), 1) if _active_monster_target.get("max_hp") != null else 100
	_target_hp_bar.max_value = mhp
	_target_hp_bar.value = chp
	_target_hp_lbl.text = "HP: %d / %d" % [chp, mhp]
	var cmp: int = int(_active_monster_target.get("current_mp")) if _active_monster_target.get("current_mp") != null else 0
	var mmp: int = int(_active_monster_target.get("max_mp")) if _active_monster_target.get("max_mp") != null else 0
	_target_mp_bar.visible = mmp > 0
	_target_mp_lbl.visible = mmp > 0
	if mmp > 0:
		_target_mp_bar.max_value = mmp
		_target_mp_bar.value = cmp
		_target_mp_lbl.text = "MP: %d / %d" % [cmp, mmp]
	var st: String = str(_active_monster_target.get("ai_state")) if _active_monster_target.get("ai_state") != null else "ACTIVE"
	var buff: String = str(_active_monster_target.get("_active_buff")) if _active_monster_target.get("_active_buff") != null else ""
	_target_status_lbl.text = "State: %s%s" % [st, (" • Active Buff: " + buff) if not buff.is_empty() else ""]


func get_dialogue_modal() -> NpcDialogueModal:
	return _dialogue_modal


func get_quest_journal() -> QuestJournalPanel:
	return _quest_journal


func get_death_modal() -> DeathRespawnModal:
	return _death_modal


func get_dungeon_hud() -> DungeonHud:
	return _dungeon_hud


func _panel_style() -> StyleBox:
	return KenneyUIBridge.make_panel_style(false, KenneyUIBridge.COL_GOLD)


func _load_authoritative_stat_allocation() -> void:
	if _stat_alloc_panel == null:
		return
	var gw := get_node_or_null("/root/GameWorld")
	if gw == null or not (gw.get("selected_character") is Dictionary):
		return
	var ch: Dictionary = gw.get("selected_character")
	var cid := int(ch.get("id", ch.get("character_id", 0)))
	if cid <= 0:
		return
	gw.api_request(HTTPClient.METHOD_GET, "/api/expansion/stats?character_id=%d" % cid, {},
		func(ok: bool, _code: int, data: Dictionary) -> void:
			if not ok:
				return
			var stats: Dictionary = data.get("stats", {})
			var lv := maxi(int(ch.get("level", 1)), 1)
			ch["unspent_stat_points"] = int(stats.get("unspent_stat_points", ch.get("unspent_stat_points", 0)))
			for key in ["str", "agi", "vit", "int", "dex", "luk"]:
				ch["stat_" + key] = int(stats.get(key, 5))
			var allocated := {}
			for key in ["str", "agi", "vit", "int", "dex", "luk"]:
				allocated[key] = maxi(0, int(ch["stat_" + key]) - 5)
			if _player != null:
				_player.set_allocated_primary_stats(allocated)
			_stat_alloc_panel.bind_character_stats(lv, stats, int(ch["unspent_stat_points"]))
			_stat_alloc_panel.open_panel()
	)


func _submit_stat_allocation(committed_stats: Dictionary, _spent_points: int) -> void:
	var gw := get_node_or_null("/root/GameWorld")
	if gw == null or not (gw.get("selected_character") is Dictionary):
		return
	var ch: Dictionary = gw.get("selected_character")
	var cid := int(ch.get("id", ch.get("character_id", 0)))
	var deltas := {}
	for key in ["str", "agi", "vit", "int", "dex", "luk"]:
		deltas[key] = maxi(0, int(committed_stats.get(key, 5)) - int(ch.get("stat_" + key, 5)))
	gw.api_request(HTTPClient.METHOD_POST, "/api/expansion/stats/allocate_batch", {"character_id": cid, "deltas": deltas},
		func(ok: bool, _code: int, data: Dictionary) -> void:
			if not ok:
				_load_authoritative_stat_allocation()
				return
			var stats: Dictionary = data.get("stats", {})
			for key in ["str", "agi", "vit", "int", "dex", "luk"]:
				ch["stat_" + key] = int(stats.get(key, committed_stats.get(key, 5)))
			ch["unspent_stat_points"] = int(stats.get("unspent_stat_points", _stat_alloc_panel.get_unspent_points()))
			var allocated := {}
			for key in ["str", "agi", "vit", "int", "dex", "luk"]:
				allocated[key] = maxi(0, int(ch["stat_" + key]) - 5)
			if _player != null:
				_player.set_allocated_primary_stats(allocated)
			if _inventory_manager != null:
				_inventory_manager.setup(ch, _player)
	)
