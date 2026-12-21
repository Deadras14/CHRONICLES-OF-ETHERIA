class_name MainScene
extends Node3D

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const PLAYER_HUD_SCENE_PATH := "res://scenes/ui/player_hud.tscn"
const PLAYER_SPAWN_PATH := "World/PlayerSpawn"

const CHAR_SELECT_SCENE_PATH := "res://scenes/characters/character_selection_screen.tscn"
const LOGIN_SCENE_PATH := "res://scenes/ui/login/login_screen.tscn"

var _network_ids: NetworkIdAllocator = NetworkIdAllocator.new()
var _player: PlayerController
var _player_hud: PlayerHud
var _world_hud: WorldHud
var _quest_manager: QuestManager
var _skill_ctrl: SkillController
var _inventory_manager: InventoryManager
var _profession_manager: ProfessionManager
var _dungeon_mgr: DungeonInstanceManager
var _social_manager: SocialManager
var _active_dungeon: ForgottenCatacombs
var _active_instance_id: String = ""
var _saved_world_pos: Vector3 = Vector3(0.0, 0.2, 11.0)
var _debug_overlay: PlayerDebugOverlay
var _connect_panel: MultiplayerConnectPanel
var _spawned_players: Dictionary = {}
var _network: Variant
var _online_mode: bool = false
var _network_status_detail: String = ""
var _is_showing_auth = true
var _cinematic_director: CinematicDirector
var _played_ch1_intro: bool = false
var _public_event_mgr: PublicEventManager
var _boutique_mgr: BoutiqueManager
var _skill_tree_mgr: SkillTreeManager
var _quest_nav: QuestAutoNavigator
var _admin_mgr: AdminToolsManager
var _current_map_id: String = "asteria"
var _discovered_maps: Dictionary = {"asteria": true, "beginner_meadow": true}
var _autosave_timer: float = 0.0
var _last_saved_pos: Vector3 = Vector3.INF
var _last_saved_map: String = ""
var _travel_in_flight: bool = false
var _active_pet: PetCompanion

func _ready() -> void:
	_network = get_node_or_null("/root/NetworkManager")
	_player_hud = get_node_or_null("UILayer/PlayerHUD") as PlayerHud
	if _player_hud != null:
		_player_hud.visible = false
	_setup_multiplayer_ui()
	_connect_network_signals()

	var gw := get_node_or_null("/root/AuthGateway")
	var char_data: Dictionary = gw.get("selected_character") if gw != null and gw.get("selected_character") is Dictionary else {}
	print("[ENTER_WORLD] MainScene._ready() selected_character=%s" % [str(char_data.get("name", "<none>"))])

	# Show auth screen first
	show_auth_screen()

	if ClientConfig.should_auto_connect_from_process() and _network != null:
		var cfg := ClientConfig.from_process()
		if not char_data.is_empty():
			cfg.display_name = str(char_data.get("name", cfg.display_name))
		if _connect_panel != null:
			_connect_panel.set_fields(cfg.server_address, cfg.port, cfg.display_name)
		_start_multiplayer_client(cfg)
		return

	# If auth was successful, proceed with local play
	if _is_showing_auth == false:
		spawn_local_player()


func _setup_multiplayer_ui() -> void:
	if _connect_panel == null:
		_connect_panel = MultiplayerConnectPanel.new()
		_connect_panel.name = "MultiplayerConnectPanel"
		_connect_panel.visible = false
		add_child(_connect_panel)
		_connect_panel.connect_requested.connect(_on_connect_requested)
		_connect_panel.disconnect_requested.connect(_on_disconnect_requested)


func _connect_network_signals() -> void:
	if _network == null:
		return
	if _network.has_signal("connection_succeeded") and not _network.is_connected("connection_succeeded", _on_connection_succeeded):
		_network.connect("connection_succeeded", _on_connection_succeeded)
	if _network.has_signal("connection_failed") and not _network.is_connected("connection_failed", _on_connection_failed):
		_network.connect("connection_failed", _on_connection_failed)
	if _network.has_signal("server_disconnected") and not _network.is_connected("server_disconnected", _on_server_disconnected):
		_network.connect("server_disconnected", _on_server_disconnected)
	if _network.has_signal("client_disconnected") and not _network.is_connected("client_disconnected", _on_client_disconnected):
		_network.connect("client_disconnected", _on_client_disconnected)


func _on_connect_requested(address: String, port: int, display_name: String) -> void:
	var cfg := ClientConfig.new()
	cfg.server_address = address
	cfg.port = port
	cfg.display_name = display_name if not display_name.is_empty() else ClientConfig.DEFAULT_DISPLAY_NAME
	_start_multiplayer_client(cfg)


func _on_disconnect_requested() -> void:
	if _network != null:
		_network.stop_client("user_disconnected")


func _start_multiplayer_client(cfg: ClientConfig) -> void:
	if _network == null:
		spawn_local_player()
		return
	var world := get_node_or_null("World") as Node3D
	if world == null:
		push_error("[ENTER_WORLD] MainScene: world node not found")
		return
	_despawn_offline_player()
	_online_mode = true
	print("[ENTER_WORLD] Attempting ENet connection to %s:%d..." % [cfg.server_address, cfg.port])
	var err: Error = _network.start_client(cfg, world)
	if err != OK:
		_online_mode = false
		_network_status_detail = "Failed to start client (error=%d)" % err
		push_warning("[ENTER_WORLD] ENet start_client failed (%d); falling back to local world." % err)
		spawn_local_player()
		return
	get_tree().create_timer(2.2).timeout.connect(func() -> void:
		if is_inside_tree() and _online_mode and _player == null:
			push_warning("[ENTER_WORLD] ENet server unreachable within 2.2s; falling back to local exploration.")
			_network.stop_client("connect_timeout")
			_online_mode = false
			spawn_local_player()
	)


func _despawn_offline_player() -> void:
	if _player != null and is_instance_valid(_player):
		_player.queue_free()
	_player = null
	_spawned_players.clear()
	if _player_hud != null:
		_player_hud.bind_player(null)
	if _debug_overlay != null:
		_debug_overlay.bind_player(null)


func _on_connection_succeeded(_network_id: int) -> void:
	if _network == null:
		return
	var client_conn := _network.get("client") as ClientConnection
	if client_conn == null:
		return
	var own := client_conn.get_own_player()
	if own == null:
		return
	_player = own
	var gw := get_node_or_null("/root/AuthGateway")
	var char_data: Dictionary = gw.get("selected_character") if gw != null and gw.get("selected_character") is Dictionary else {}
	if not char_data.is_empty():
		CharacterAppearanceHelper.apply_to_player(_player, char_data)
	if _player_hud != null:
		_player_hud.bind_player(_player)
		_player_hud.visible = false
	_ensure_world_hud(char_data, "Multiplayer Connected")
	if _debug_overlay == null:
		_debug_overlay = PlayerDebugOverlay.new()
		_debug_overlay.name = "PlayerDebugOverlay"
		add_child(_debug_overlay)
	_debug_overlay.bind_player(_player)


func _on_connection_failed(reason: String, detail: String) -> void:
	_online_mode = false
	_network_status_detail = reason if not reason.is_empty() else detail
	_player = null
	push_warning("[ENTER_WORLD] Connection failed (%s); falling back to local world." % _network_status_detail)
	spawn_local_player()


func _on_server_disconnected(reason: String, detail: String) -> void:
	_online_mode = false
	_network_status_detail = reason if not reason.is_empty() else detail
	_player = null
	if _player_hud != null:
		_player_hud.bind_player(null)
	if _debug_overlay != null:
		_debug_overlay.bind_player(null)


func _on_client_disconnected(reason: String) -> void:
	_online_mode = false
	_network_status_detail = reason
	_player = null
	if _player_hud != null:
		_player_hud.bind_player(null)
	if _debug_overlay != null:
		_debug_overlay.bind_player(null)

func show_auth_screen() -> void:
	# Authentication completes in login_screen -> server_selection -> character_selection before MainScene loads.
	_is_showing_auth = false

func spawn_local_player() -> PlayerController:
	if _player != null and is_instance_valid(_player):
		return _player
	var player_scene := load(PLAYER_SCENE_PATH) as PackedScene
	if player_scene == null:
		push_error("[ENTER_WORLD] MainScene: failed to load player scene at %s" % PLAYER_SCENE_PATH)
		return null
	var world := get_node_or_null("World") as Node3D
	if world == null:
		push_error("[ENTER_WORLD] MainScene: world node not found")
		return null
	world.visible = true
	var inserted_player := player_scene.instantiate() as PlayerController
	if inserted_player == null:
		push_error("[ENTER_WORLD] MainScene: player scene root is not a PlayerController")
		return null
	world.add_child(inserted_player)
	var spawn := get_node_or_null("World/PlayerSpawn") as Marker3D
	if spawn != null:
		inserted_player.global_position = spawn.global_position
		inserted_player.rotation.y = spawn.global_rotation.y
	else:
		inserted_player.global_position = Vector3(0.0, 0.2, 11.0)
	inserted_player.visible = true
	var assigned_id := _network_ids.allocate()
	inserted_player.assign_network_id(assigned_id)
	_spawned_players[assigned_id] = inserted_player
	inserted_player.acquire_local_authority()
	if inserted_player.get_camera_rig() != null:
		inserted_player.get_camera_rig().set_camera_active(true)
	_player = inserted_player
	var gw := get_node_or_null("/root/AuthGateway")
	var char_data: Dictionary = gw.get("selected_character") if gw != null and gw.get("selected_character") is Dictionary else {}
	if not char_data.is_empty():
		CharacterAppearanceHelper.apply_to_player(_player, char_data)
		var saved_map := str(char_data.get("last_map_id", "asteria"))
		var saved_pos := Vector3(
			float(char_data.get("world_x", 0.0)),
			float(char_data.get("world_y", 0.25)),
			float(char_data.get("world_z", 11.0))
		)
		var saved_yaw := float(char_data.get("world_yaw", 0.0))
		var val := WorldRegionRegistry.validate_saved_location(saved_map, saved_pos, saved_yaw)
		_current_map_id = str(val["map_id"])
		_player.global_position = val["pos"]
		_player.rotation.y = float(val["yaw"])
		_discovered_maps[_current_map_id] = true
		if not bool(val["valid"]):
			push_warning("[LOCATION_FALLBACK] Invalid saved location (%s %s); safely fell back to Asteria." % [saved_map, str(saved_pos)])
		print("[ENTER_WORLD] Spawned '%s' (%s Lv.%d) in '%s' at %s" % [str(char_data.get("name", "")), str(char_data.get("class_id", "")), int(char_data.get("level", 1)), _current_map_id, str(_player.global_position)])
		var am := get_node_or_null("/root/AudioManager")
		if am != null and am.has_method("play_map_music"):
			am.play_map_music(_current_map_id, 1.2)
	else:
		push_warning("[ENTER_WORLD] AuthGateway.selected_character is empty; ensure character selection completed.")
	if _player_hud != null:
		_player_hud.bind_player(_player)
		_player_hud.visible = false
	_ensure_world_hud(char_data, "Local Exploration")
	if _world_hud != null:
		var m_info := WorldRegionRegistry.get_map(_current_map_id)
		if not m_info.is_empty():
			_world_hud.set_location_text("Etheria: The First Frontier\n%s" % str(m_info["name"]))
	if _debug_overlay == null:
		_debug_overlay = PlayerDebugOverlay.new()
		_debug_overlay.name = "PlayerDebugOverlay"
		add_child(_debug_overlay)
	_debug_overlay.bind_player(_player)
	return _player


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var ke := event as InputEventKey
		if ke.keycode == KEY_J and _world_hud != null:
			_world_hud.toggle_quest_journal()
		elif ke.keycode == KEY_M and _world_hud != null:
			_world_hud.toggle_world_map()
		elif ke.keycode == KEY_V and _world_hud != null:
			_world_hud.toggle_skill_book()
		elif ke.keycode == KEY_B and _world_hud != null:
			_world_hud.toggle_boutique()
		elif ke.keycode == KEY_H and _world_hud != null:
			_world_hud.toggle_complete_hud()
		elif ke.keycode == KEY_TAB and _world_hud != null:
			_world_hud.toggle_nav_menu()
		elif ke.keycode == KEY_ENTER and _world_hud != null and _world_hud.get_chat_panel() != null:
			_world_hud.get_chat_panel().focus_input()
		elif ke.keycode == KEY_ESCAPE and _world_hud != null and (_cinematic_director == null or not _cinematic_director.is_playing()):
			_world_hud.toggle_settings()
		elif event.is_action_pressed("toggle_inventory") and _world_hud != null:
			_world_hud.toggle_inventory()
		elif ke.keycode == KEY_R and _world_hud != null and _world_hud.get_mount_manager() != null and _player != null and not _world_hud.has_open_panel():
			_world_hud.get_mount_manager().toggle_quick_mount(_player, _current_map_id)
		elif ke.keycode == KEY_Z and _inventory_manager != null and (_world_hud == null or not _world_hud.has_open_panel()):
			_inventory_manager.use_quick_potion("hp")
		elif ke.keycode == KEY_X and _inventory_manager != null and (_world_hud == null or not _world_hud.has_open_panel()):
			_inventory_manager.use_quick_potion("mp")
		elif _skill_ctrl != null and not (_world_hud != null and _world_hud.get_dialogue_modal() != null and _world_hud.get_dialogue_modal().visible):
			if ke.keycode == KEY_1:
				_skill_ctrl.activate_slot(0)
			elif ke.keycode == KEY_2:
				_skill_ctrl.activate_slot(1)
			elif ke.keycode == KEY_3:
				_skill_ctrl.activate_slot(2)
			elif ke.keycode == KEY_4:
				_skill_ctrl.activate_slot(3)
			elif ke.keycode == KEY_5:
				_skill_ctrl.activate_slot(4)
			elif ke.keycode == KEY_6:
				_skill_ctrl.activate_slot(5)


func _is_verified_founder_gm(role: String) -> bool:
	var rl := role.to_lower().strip_edges()
	if rl not in ["game_master", "developer"]:
		return false
	var gw := get_node_or_null("/root/AuthGateway")
	return gw != null and str(gw.get("username")).to_lower().strip_edges() == "ralphalmarez29"


func _ensure_world_hud(char_data: Dictionary, status_text: String) -> void:
	if _quest_manager == null:
		_quest_manager = QuestManager.new()
		_quest_manager.name = "QuestManager"
		add_child(_quest_manager)
		_quest_manager.setup(char_data)
	if not _quest_manager.monster_reward_claimed.is_connected(_on_monster_reward_claimed):
		_quest_manager.monster_reward_claimed.connect(_on_monster_reward_claimed)
	if _inventory_manager == null and _player != null:
		_inventory_manager = InventoryManager.new()
		_inventory_manager.name = "InventoryManager"
		add_child(_inventory_manager)
		_inventory_manager.setup(char_data, _player)
		_quest_manager.set_inventory_manager(_inventory_manager)
	if _profession_manager == null and _inventory_manager != null:
		_profession_manager = ProfessionManager.new()
		_profession_manager.name = "ProfessionManager"
		add_child(_profession_manager)
		_profession_manager.setup(char_data, _inventory_manager, _player)
		_profession_manager.node_state_changed.connect(_on_gathering_node_state_changed)
		_profession_manager.gathering_finished.connect(_on_gathering_finished_world)
	var world_node := get_node_or_null("World") as Node3D
	if _skill_ctrl == null and _player != null and world_node != null:
		_skill_ctrl = SkillController.new()
		_skill_ctrl.name = "SkillController"
		add_child(_skill_ctrl)
		_skill_ctrl.setup(_player, world_node, str(char_data.get("class_id", "warrior")))
	if _world_hud == null:
		_world_hud = WorldHud.new()
		_world_hud.name = "WorldHud"
		add_child(_world_hud)
		_world_hud.return_to_characters_requested.connect(_on_return_to_character_selection)
		_world_hud.logout_requested.connect(_on_logout_requested)
	_world_hud.bind_world_state(_player, char_data, "Etheria: The First Frontier\nTown of Asteria", status_text)
	if not _world_hud.active_pet_changed.is_connected(_on_active_pet_changed):
		_world_hud.active_pet_changed.connect(_on_active_pet_changed)
	_world_hud.bind_quest_manager(_quest_manager)
	if _world_hud.get_mount_panel() != null and _player != null:
		_world_hud.get_mount_panel().set_player(_player)
	if _inventory_manager != null:
		_world_hud.bind_inventory_manager(_inventory_manager)
		_world_hud.bind_marketplace_context(_inventory_manager, _quest_manager, int(char_data.get("id", char_data.get("character_id", 0))))
		var auth_role := str(char_data.get("account_role", "")).to_lower().strip_edges()
		if auth_role.is_empty():
			var gw_ref := get_node_or_null("/root/AuthGateway")
			if gw_ref != null and gw_ref.get("current_user") is Dictionary:
				auth_role = str((gw_ref.get("current_user") as Dictionary).get("role", "")).to_lower().strip_edges()
		if _is_verified_founder_gm(auth_role):
			_inventory_manager.apply_gm_legendary_loadout(auth_role)
			if _world_hud.get_mount_manager() != null:
				_world_hud.get_mount_manager().grant_mount("mount_ethereal_dragon", "gm_provision", true)
			var pres := _player.get_presentation() if _player != null else null
			if pres != null:
				if not pres.equip_cosmetic_wings("res://assets/cosmetics/devil_wings/Godot4/SM_DevilWings01_LP_C2.glb"):
					push_warning("[GM_LOADOUT] Devil Wings asset could not be attached to the player model.")
				var ch_gw := _selected_character()
				ch_gw["equipped_wings"] = "res://assets/cosmetics/devil_wings/Godot4/SM_DevilWings01_LP_C2.glb"
			else:
				push_warning("[GM_LOADOUT] Player presentation is unavailable; Devil Wings could not be attached.")
			_spawn_active_pet({"species_id": "pet_gm_sovereign_dragon", "nickname": "Sovereign Aether Wyrm", "rarity": "gm_legendary", "level": 1})
		else:
			var wings_ref := str(char_data.get("equipped_wings", ""))
			if not wings_ref.is_empty() and _player != null:
				var pres := _player.get_presentation() if _player != null else null
				if pres != null:
					if not pres.equip_cosmetic_wings(wings_ref):
						push_warning("[COSMETIC] Equipped wings asset could not be attached: %s" % wings_ref)
			var pet_id := str(char_data.get("active_pet_species_id", ""))
			if not pet_id.is_empty():
				_spawn_active_pet({"species_id": pet_id, "level": int(char_data.get("active_pet_level", 1))})
		if _inventory_manager != null:
			_inventory_manager.reload_from_server()
		if world_node != null and not _inventory_manager.legendary_acquired.is_connected(_on_world_legendary_drop):
			_inventory_manager.legendary_acquired.connect(_on_world_legendary_drop)
	if _profession_manager != null:
		_world_hud.bind_profession_manager(_profession_manager)
		if _network != null and _network.has_signal("gathering_node_synced") and not _network.gathering_node_synced.is_connected(_on_network_node_synced):
			_network.gathering_node_synced.connect(_on_network_node_synced)
	if _skill_ctrl != null:
		_world_hud.bind_skill_controller(_skill_ctrl)
	if _skill_tree_mgr == null:
		_skill_tree_mgr = SkillTreeManager.new()
		_skill_tree_mgr.name = "SkillTreeManager"
		add_child(_skill_tree_mgr)
		var cid := str(char_data.get("class_id", "warrior"))
		var lv := int(char_data.get("level", _quest_manager.get_level() if _quest_manager != null else 1))
		_skill_tree_mgr.setup(cid, lv)
		var st_role := str(char_data.get("account_role", "")).to_lower().strip_edges()
		if st_role.is_empty():
			var gw_r := get_node_or_null("/root/AuthGateway")
			if gw_r != null and gw_r.get("current_user") is Dictionary:
				st_role = str((gw_r.get("current_user") as Dictionary).get("role", "")).to_lower().strip_edges()
		var saved_st: Dictionary = char_data.get("skill_tree", {}) if char_data.get("skill_tree") is Dictionary else {}
		_skill_tree_mgr.apply_saved_tree(saved_st, st_role in ["game_master", "developer"])
	_world_hud.bind_skill_tree_manager(_skill_tree_mgr, str(char_data.get("class_id", "warrior")))
	if _world_hud.get_mobile_hud() != null:
		_world_hud.get_mobile_hud().bind_context(_player, _skill_ctrl, _skill_tree_mgr)
	if _quest_nav == null and _player != null and world_node != null:
		_quest_nav = QuestAutoNavigator.new()
		_quest_nav.name = "QuestAutoNavigator"
		add_child(_quest_nav)
		_quest_nav.setup(_player, _quest_manager, _skill_ctrl, world_node)
		_quest_nav.set_current_map_id(_current_map_id)
		var pi := _player.get_node_or_null("PlayerInput") as PlayerInput
		if pi != null and not pi.manual_movement_detected.is_connected(_quest_nav.notify_manual_input):
			pi.manual_movement_detected.connect(_quest_nav.notify_manual_input)
	if _quest_nav != null:
		_world_hud.bind_quest_navigator(_quest_nav)
		if _world_hud.get_mobile_hud() != null:
			_world_hud.get_mobile_hud().bind_navigator(_quest_nav)
	if _world_hud.get_teleport_modal() != null and not _world_hud.get_teleport_modal().travel_confirmed.is_connected(travel_to_map):
		_world_hud.get_teleport_modal().travel_confirmed.connect(travel_to_map)
	if _admin_mgr == null:
		_admin_mgr = AdminToolsManager.new()
		_admin_mgr.name = "AdminToolsManager"
		add_child(_admin_mgr)
		_admin_mgr.setup(str(char_data.get("account_role", "player")))
	_world_hud.bind_admin_manager(_admin_mgr, _skill_tree_mgr)
	if _social_manager == null:
		_social_manager = SocialManager.new()
		_social_manager.name = "SocialManager"
		add_child(_social_manager)
		_social_manager.setup(char_data)
		if _network != null and _network.has_signal("chat_message_synced") and not _network.chat_message_synced.is_connected(_social_manager.deliver_chat_message):
			_network.chat_message_synced.connect(_social_manager.deliver_chat_message)
	_world_hud.bind_social_manager(_social_manager)
	if _dungeon_mgr == null:
		_dungeon_mgr = DungeonInstanceManager.new()
		_dungeon_mgr.name = "DungeonInstanceManager"
		add_child(_dungeon_mgr)
		_dungeon_mgr.stage_advanced.connect(_on_dungeon_stage_advanced)
		_dungeon_mgr.boss_hp_updated.connect(func(bname: String, c: int, mx: int) -> void:
			if _world_hud.get_dungeon_hud() != null:
				_world_hud.get_dungeon_hud().update_boss_hp(bname, c, mx)
		)
		_dungeon_mgr.dungeon_completed.connect(func(_iid: String, rews: Array[String]) -> void:
			if _world_hud.get_dungeon_hud() != null:
				_world_hud.get_dungeon_hud().show_completion(rews)
		)
		if _world_hud.get_dungeon_hud() != null and not _world_hud.get_dungeon_hud().exit_dungeon_requested.is_connected(exit_dungeon):
			_world_hud.get_dungeon_hud().exit_dungeon_requested.connect(exit_dungeon)
	if _player != null and not _player.interaction_triggered.is_connected(_on_player_interacted):
		_player.interaction_triggered.connect(_on_player_interacted)
	if _player != null and not _player.died.is_connected(_on_player_died):
		_player.died.connect(_on_player_died)
	if _world_hud != null and _world_hud.get_death_modal() != null and not _world_hud.get_death_modal().respawn_requested.is_connected(_on_respawn_requested):
		_world_hud.get_death_modal().respawn_requested.connect(_on_respawn_requested)
	if _quest_manager != null and not _quest_manager.leveled_up.is_connected(_on_player_leveled_up_stats):
		_quest_manager.leveled_up.connect(_on_player_leveled_up_stats)
	if _world_hud != null and _world_hud.get_dialogue_modal() != null and not _world_hud.get_dialogue_modal().choice_selected.is_connected(_on_story_choice_selected):
		_world_hud.get_dialogue_modal().choice_selected.connect(_on_story_choice_selected)
	if _cinematic_director == null:
		_cinematic_director = CinematicDirector.new()
		_cinematic_director.name = "CinematicDirector"
		add_child(_cinematic_director)
	if not _played_ch1_intro:
		_played_ch1_intro = true
		_cinematic_director.play_sequence("ch1_intro", "CHAPTER 1: THE FORGOTTEN CALLING", "Asteria — The Echoes of Etheria", 3.2)
	if _boutique_mgr == null:
		_boutique_mgr = BoutiqueManager.new()
		_boutique_mgr.name = "BoutiqueManager"
		add_child(_boutique_mgr)
		_boutique_mgr.setup(char_data, _player, _quest_manager)
		if _world_hud != null and _world_hud.get_boutique_panel() != null:
			_world_hud.get_boutique_panel().bind_manager(_boutique_mgr, str(char_data.get("class_id", "warrior")))
	if _public_event_mgr == null:
		_public_event_mgr = PublicEventManager.new()
		_public_event_mgr.name = "PublicEventManager"
		add_child(_public_event_mgr)
		_public_event_mgr.event_started.connect(_on_public_event_changed)
		_public_event_mgr.event_updated.connect(_on_public_event_changed)
		_public_event_mgr.event_completed.connect(func(snap: Dictionary, rews: Array[String]) -> void:
			_on_public_event_changed(snap)
			if _quest_manager != null:
				_quest_manager.quest_feedback.emit("Public Event Cleared: %s (%s)" % [str(snap.get("title", "")), ", ".join(rews)])
		)
		_public_event_mgr.event_failed.connect(func(snap: Dictionary, reason: String) -> void:
			_on_public_event_changed(snap)
			if _quest_manager != null:
				_quest_manager.quest_feedback.emit("Public Event Failed: %s" % reason)
		)
	var ff := get_node_or_null("World") as FirstFrontierWorld
	if ff != null and ff.get_monster_spawner() != null:
		var sp := ff.get_monster_spawner()
		sp.set_player_target(_player)
		if not sp.monster_damage_player.is_connected(_on_dungeon_player_damaged):
			sp.monster_damage_player.connect(_on_dungeon_player_damaged)
		if not sp.monster_defeated.is_connected(_on_world_monster_defeated):
			sp.monster_defeated.connect(_on_world_monster_defeated)
		if not sp.world_boss_hp_changed.is_connected(_on_world_boss_hp_changed):
			sp.world_boss_hp_changed.connect(_on_world_boss_hp_changed)
		if not sp.world_boss_telegraph.is_connected(_on_world_boss_telegraph):
			sp.world_boss_telegraph.connect(_on_world_boss_telegraph)
		if _world_hud != null and _world_hud.get_world_map_panel() != null:
			_world_hud.get_world_map_panel().set_world_boss_marker(sp.get_world_boss() != null, WorldMonsterSpawner.VOID_TITAN_POS)


func _on_player_interacted(target: Interactable) -> void:
	if _quest_manager == null or target == null:
		return
	if target is GatheringNode and _profession_manager != null:
		_profession_manager.start_gathering((target as GatheringNode).node_id)
		return
	var prompt := target.get_interaction_prompt()
	if prompt.begins_with("Discover "):
		var lm_name := prompt.trim_prefix("Discover ")
		if _world_hud != null and _world_hud.get_world_map_panel() != null:
			_world_hud.get_world_map_panel().discover_landmark(target.name, lm_name, target.global_position)
		_quest_manager.grant_rewards(120, 40)
		_quest_manager.record_objective_event("discover_location", lm_name, 1)
		_quest_manager.quest_feedback.emit("Landmark Discovered: %s (+120 XP, +40 Gold)" % lm_name)
		return
	if prompt == "Enter The Forgotten Catacombs (Lv. 5)":
		enter_dungeon("forgotten_catacombs")
		return
	if prompt == "Exit The Forgotten Catacombs":
		exit_dungeon()
		return
	if prompt == "Activate Asteria Save Point" and _player != null:
		_player.set_save_point("asteria_fountain", "Asteria Sanctuary", Vector3(0.0, 0.2, 6.0))
		_quest_manager.quest_feedback.emit("Save Point set: Asteria Sanctuary.")
		return
	if prompt == "Activate Catacomb Checkpoint" and _player != null:
		var sp_pos := _active_dungeon.get_spawn_position() if _active_dungeon != null else _player.global_position
		_player.set_save_point("catacombs_checkpoint", "Forgotten Catacombs", sp_pos)
		_quest_manager.quest_feedback.emit("Save Point set: Forgotten Catacombs Checkpoint.")
		return
	if prompt == "Inspect Ancient Core Inscription":
		_quest_manager.unlock_lore("lore_ashen_oath_seal")
		_quest_manager.unlock_lore("lore_catacombs_history")
		_quest_manager.record_objective_event("discover_location", "Northern Stone Bridge", 1)
		_quest_manager.quest_feedback.emit("Lore Discovered: Ancient Core Inscription & Ashen Oath Seal.")
		if _cinematic_director != null:
			_cinematic_director.play_sequence("lore_inscription", "MEMORY ECHO DISCOVERED", "An Ashen Oath seal lies beside the fractured Core runes.", 3.0)
		return
	if prompt == "Open Ancient Treasure Chest" and _dungeon_mgr != null and not _active_instance_id.is_empty():
		var cid := int(_selected_character().get("id", 1))
		_dungeon_mgr.claim_reward(_active_instance_id, cid, "treasure", _inventory_manager, _quest_manager)
		return
	if prompt == "Craft at Blacksmith Forge" and _world_hud != null:
		_world_hud.open_crafting_station("blacksmith")
		return
	if prompt == "Brew at Alchemy Table" and _world_hud != null:
		_world_hud.open_crafting_station("alchemy")
		return
	if prompt.begins_with("Travel to "):
		for mid in WorldRegionRegistry.PLAYABLE_MAPS.keys():
			var m := WorldRegionRegistry.get_map(str(mid))
			if prompt.begins_with("Travel to %s" % str(m.get("name", ""))):
				travel_to_map(str(mid))
				return
	if prompt.begins_with("Talk to "):
		var npc_name := prompt.trim_prefix("Talk to ")
		if npc_name == "Teleport Guide Seraphina" and _world_hud != null:
			var lv := _quest_manager.get_level() if _quest_manager != null else 1
			_world_hud.open_teleport_modal(lv, _discovered_maps)
			return
		_quest_manager.record_objective_event("talk_npc", npc_name, 1)
		_quest_manager.record_objective_event("return_npc", npc_name, 1)
		_quest_manager.record_objective_event("deliver_item", npc_name, 1)
		if _world_hud != null and _world_hud.get_dialogue_modal() != null:
			var cls := str(_selected_character().get("class_id", "warrior"))
			var dlg := StoryCatalog.get_npc_dialogue(npc_name, cls, _quest_manager)
			var modal := _world_hud.get_dialogue_modal()
			modal.bind_quest_manager(_quest_manager)
			var show_choice := npc_name in ["Grand Elder Aurelion", "Scholar Eldrin", "Kaelen, the Veiled Wanderer"] and _quest_manager.get_story_choice("ch1_core_shard_fate").is_empty() and _quest_manager.get_quest_status("ast_06_forgotten_catacombs") == "claimed"
			if show_choice:
				modal.show_dialogue(dlg, "ch1_core_shard_fate", StoryCatalog.STORY_CHOICES["ch1_core_shard_fate"], npc_name)
			else:
				modal.show_dialogue(dlg, "", {}, npc_name)
		if npc_name == "Blacksmith Doran" and _world_hud != null:
			_world_hud.toggle_enhancement()
		elif npc_name == "Alchemist Lyra" and _world_hud != null:
			_world_hud.open_crafting_station("alchemy")
	else:
		_quest_manager.record_objective_event("interact_object", prompt, 1)
		_quest_manager.record_objective_event("discover_location", prompt, 1)


var _session_exit_in_flight: bool = false


func _cleanup_world_before_exit(disconnect_reason: String) -> void:
	_save_last_location(true)
	if _quest_nav != null:
		_quest_nav.cancel_navigation("Session exit")
	if _profession_manager != null:
		_profession_manager.cancel_gathering("Disconnected / leaving world.")
	if not _active_instance_id.is_empty():
		exit_dungeon()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if _network != null and _online_mode:
		_network.stop_client(disconnect_reason)
	var gw_disc := get_node_or_null("/root/AuthGateway")
	if gw_disc != null and gw_disc.has_method("api_request") and not str(gw_disc.get("session_token")).is_empty():
		gw_disc.api_request(HTTPClient.METHOD_POST, "/api/servers/disconnect", {}, func(_ok: bool, _code: int, _data: Dictionary) -> void: pass)
	if _player != null and is_instance_valid(_player):
		_player.set_physics_process(false)


func _on_return_to_character_selection() -> void:
	if _session_exit_in_flight:
		return
	_session_exit_in_flight = true
	var sp := _world_hud.get_settings_panel() if _world_hud != null else null
	if sp != null:
		sp.set_transition_status(true, "Saving character location & progress...", false)
	_cleanup_world_before_exit("return_to_character_select")
	if sp != null:
		sp.set_transition_status(true, "Returning to Character Selection...", false)
	await get_tree().process_frame
	if ResourceLoader.exists(CHAR_SELECT_SCENE_PATH):
		get_tree().change_scene_to_file(CHAR_SELECT_SCENE_PATH)


func _on_logout_requested() -> void:
	if _session_exit_in_flight:
		return
	_session_exit_in_flight = true
	var sp := _world_hud.get_settings_panel() if _world_hud != null else null
	if sp != null:
		sp.set_transition_status(true, "Saving character progress...", false)
	var gw := get_node_or_null("/root/AuthGateway")
	var location_done := [false]
	var should_wait_for_save := gw != null and gw.has_signal("location_saved") and gw.get("selected_character") is Dictionary and not str(gw.get("session_token")).is_empty() and _player != null and is_instance_valid(_player) and not _player.is_dead()
	var location_cb := func(_success: bool, _data: Dictionary) -> void:
		location_done[0] = true
	if should_wait_for_save:
		gw.location_saved.connect(location_cb, CONNECT_ONE_SHOT)
	_cleanup_world_before_exit("account_logout")
	if should_wait_for_save:
		var save_wait := 0.0
		while not location_done[0] and save_wait < 2.5:
			await get_tree().create_timer(0.1).timeout
			save_wait += 0.1

	if gw != null and gw.has_method("logout"):
		if sp != null:
			sp.set_transition_status(true, "Disconnecting & revoking session...", false)
		var done := [false]
		var ok_flag := [false]
		var err_msg := [""]
		var cb := func(success: bool, msg: String) -> void:
			done[0] = true
			ok_flag[0] = success
			err_msg[0] = msg
		if not gw.logout_completed.is_connected(cb):
			gw.logout_completed.connect(cb, CONNECT_ONE_SHOT)
		gw.logout()
		var waited := 0.0
		while not done[0] and waited < 3.5:
			await get_tree().create_timer(0.1).timeout
			waited += 0.1
		if not done[0] or not ok_flag[0]:
			if sp != null:
				sp.set_transition_status(true, "Backend logout unconfirmed (%s) — clearing local session." % (err_msg[0] if not err_msg[0].is_empty() else "timeout"), true)
		gw.clear_session()
	if _world_hud != null:
		_world_hud.close_all_panels()
		_world_hud.queue_free()
		_world_hud = null
	await get_tree().process_frame
	if ResourceLoader.exists(LOGIN_SCENE_PATH):
		var err := get_tree().change_scene_to_file(LOGIN_SCENE_PATH)
		if err != OK:
			_session_exit_in_flight = false
	else:
		_session_exit_in_flight = false

func get_local_player() -> PlayerController:
	return _player


func _process(delta: float) -> void:
	_autosave_timer += delta
	if _autosave_timer >= 30.0:
		_autosave_timer = 0.0
		_save_last_location()


func get_current_map_id() -> String:
	return _current_map_id


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE or what == NOTIFICATION_APPLICATION_PAUSED:
		_save_last_location(true)
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		if is_inside_tree():
			GraphicsProfileManager.apply_profile(GraphicsProfileManager.get_current_profile(), get_tree(), false)


func travel_to_map(dest_map_id: String) -> bool:
	if _travel_in_flight:
		return false
	var target_id := dest_map_id.to_lower().strip_edges()
	var lv := _quest_manager.get_level() if _quest_manager != null else 1
	var chk := WorldRegionRegistry.can_travel_to(target_id, lv)
	if not bool(chk.get("ok", false)):
		var reason := str(chk.get("reason", "Locked or unimplemented destination"))
		push_warning("[TRAVEL] Blocked travel to '%s': %s" % [target_id, reason])
		if _quest_manager != null:
			_quest_manager.quest_feedback.emit("Travel blocked (%s): %s" % [target_id, reason])
		return false
	_travel_in_flight = true
	_save_last_location(true)
	if target_id == "forgotten_catacombs":
		if _quest_nav != null:
			_quest_nav.notify_loading_started()
		enter_dungeon("forgotten_catacombs")
		_current_map_id = "forgotten_catacombs"
		if _quest_nav != null:
			_quest_nav.set_current_map_id(_current_map_id)
		if _world_hud != null and _world_hud.get_mount_manager() != null:
			_world_hud.get_mount_manager().set_current_map(_current_map_id)
		_discovered_maps[_current_map_id] = true
		_save_last_location(true)
		_travel_in_flight = false
		return true
	# Leaving dungeon back to open-world zone cleanly restores World visibility & processing
	if _active_dungeon != null:
		exit_dungeon()
	var m: Dictionary = chk["map"]
	_current_map_id = str(m["map_id"])
	if _quest_nav != null:
		_quest_nav.set_current_map_id(_current_map_id)
	if _world_hud != null and _world_hud.get_mount_manager() != null:
		_world_hud.get_mount_manager().set_current_map(_current_map_id)
	var am_tr := get_node_or_null("/root/AudioManager")
	if am_tr != null and am_tr.has_method("play_map_music"):
		am_tr.play_map_music(_current_map_id, 1.2)
	_discovered_maps[_current_map_id] = true
	if _player != null and is_instance_valid(_player):
		_player.global_position = m["arrival_pos"]
		_player.rotation.y = float(m["arrival_yaw"])
		_player.velocity = Vector3.ZERO
	if _world_hud != null:
		_world_hud.set_location_text("Etheria: The First Frontier\n%s" % str(m["name"]))
		_world_hud.sync_character_profile()
	if _quest_manager != null:
		_quest_manager.quest_feedback.emit("Arrived in %s (%s)" % [str(m["name"]), str(m["rec_level"])])
	var gw := get_node_or_null("/root/AuthGateway")
	if gw != null and gw.get("selected_character") is Dictionary and gw.has_method("request_travel"):
		var cid := int((gw.get("selected_character") as Dictionary).get("id", 0))
		if cid > 0 and not str(gw.get("session_token")).is_empty():
			gw.request_travel(cid, _current_map_id)
	_save_last_location(true)
	_travel_in_flight = false
	return true


func _save_last_location(force: bool = false) -> void:
	if _player == null or not is_instance_valid(_player) or not _player.is_inside_tree() or _player.is_dead():
		return
	if not force and _last_saved_map == _current_map_id and _last_saved_pos.is_finite() and _player.global_position.distance_to(_last_saved_pos) < 1.5:
		return
	_last_saved_pos = _player.global_position
	_last_saved_map = _current_map_id
	var gw := get_node_or_null("/root/AuthGateway")
	if gw != null and gw.get("selected_character") is Dictionary:
		var ch: Dictionary = gw.get("selected_character")
		ch["last_map_id"] = _current_map_id
		ch["world_x"] = _player.global_position.x
		ch["world_y"] = _player.global_position.y
		ch["world_z"] = _player.global_position.z
		ch["world_yaw"] = _player.rotation.y
		gw.set("selected_character", ch)
		var cid := int(ch.get("id", 0))
		if cid > 0 and gw.has_method("save_character_location") and not str(gw.get("session_token")).is_empty():
			gw.save_character_location(cid, _current_map_id, _player.global_position, _player.rotation.y)


func _on_world_legendary_drop(item: ItemData, _enh: int) -> void:
	var world_node := get_node_or_null("World") as Node3D
	if world_node != null and _player != null and is_instance_valid(_player) and item != null:
		LootDropVfx.spawn_world_loot_drop(world_node, _player.global_position + Vector3(0.0, 0.15, 0.0), item.rarity, true, 5.0)


func _on_gathering_node_state_changed(node_id: String, available: bool, locked_by: int) -> void:
	var world_node := get_node_or_null("World") as FirstFrontierWorld
	if world_node != null:
		var gn := world_node.get_gathering_node(node_id)
		if gn != null:
			gn.set_available(available)
	if _network != null and _online_mode and _network.has_method("broadcast_gathering_node_state"):
		_network.broadcast_gathering_node_state(node_id, available, locked_by)


func _on_gathering_finished_world(succeeded: bool, node_id: String, _msg: String) -> void:
	if not succeeded:
		return
	var world_node := get_node_or_null("World") as FirstFrontierWorld
	if world_node != null:
		var gn := world_node.get_gathering_node(node_id)
		if gn != null:
			gn.play_gather_burst()


func _on_network_node_synced(node_id: String, available: bool, locked_by: int) -> void:
	if _profession_manager != null:
		var nd := ProfessionCatalog.get_node_def(node_id)
		_profession_manager.set_node_state(node_id, available, locked_by, float(nd.get("respawn_sec", 15.0)))


func enter_dungeon(dungeon_id: String) -> void:
	if _dungeon_mgr == null or _player == null or _active_dungeon != null:
		return
	var cid := int(_selected_character().get("id", 1))
	var party_members: Array[int] = _social_manager.get_party_dungeon_members() if _social_manager != null else []
	var res := _dungeon_mgr.create_instance(dungeon_id, cid, party_members)
	if not bool(res.get("ok", false)):
		return
	_active_instance_id = str(res["instance_id"])
	_saved_world_pos = _player.global_position

	var world_node := get_node_or_null("World") as Node3D
	if world_node != null:
		world_node.visible = false
		world_node.process_mode = Node.PROCESS_MODE_DISABLED

	_active_dungeon = ForgottenCatacombs.new()
	_active_dungeon.name = "ActiveDungeon"
	add_child(_active_dungeon)
	_active_dungeon.set_player(_player)
	_active_dungeon.monster_defeated.connect(_on_dungeon_monster_defeated)
	_active_dungeon.boss_hp_changed.connect(func(bname: String, c: int, mx: int) -> void:
		if _world_hud != null and _world_hud.get_dungeon_hud() != null:
			_world_hud.get_dungeon_hud().update_boss_hp(bname, c, mx)
	)
	_active_dungeon.boss_phase_changed.connect(func(ph: int, pt: String) -> void:
		if _world_hud != null and _world_hud.get_dungeon_hud() != null:
			_world_hud.get_dungeon_hud().update_boss_phase(ph, pt)
	)
	_active_dungeon.boss_telegraph_warning.connect(func(wt: String, dur: float) -> void:
		if _world_hud != null and _world_hud.get_dungeon_hud() != null:
			_world_hud.get_dungeon_hud().show_boss_warning(wt, dur)
	)
	_active_dungeon.trap_damaged_player.connect(_on_dungeon_player_damaged)

	_player.global_position = _active_dungeon.get_spawn_position()
	if _skill_ctrl != null:
		_skill_ctrl.set("_world", _active_dungeon)
	if _quest_manager != null:
		_quest_manager.record_objective_event("enter_dungeon", dungeon_id, 1)
	if _cinematic_director != null:
		_cinematic_director.play_sequence("boss_ignis_intro", "THE FORGOTTEN CATACOMBS", "Ignis, the Catacomb Wyrm stirs in the depths below.", 3.2)
	if _world_hud != null and _world_hud.get_dungeon_hud() != null:
		_world_hud.get_dungeon_hud().update_instance_state(_dungeon_mgr.get_instance(_active_instance_id))


func exit_dungeon() -> void:
	if _active_dungeon == null:
		return
	var cid := int(_selected_character().get("id", 1))
	if _dungeon_mgr != null:
		_dungeon_mgr.exit_instance(cid)
	_active_instance_id = ""
	_active_dungeon.queue_free()
	_active_dungeon = null

	var world_node := get_node_or_null("World") as Node3D
	if world_node != null:
		world_node.visible = true
		world_node.process_mode = Node.PROCESS_MODE_INHERIT
	if _player != null:
		_player.global_position = _saved_world_pos
		if _skill_ctrl != null and world_node != null:
			_skill_ctrl.set("_world", world_node)
	if _world_hud != null and _world_hud.get_dungeon_hud() != null:
		_world_hud.get_dungeon_hud().update_instance_state({})


func _on_dungeon_monster_defeated(monster: DungeonMonster) -> void:
	if _dungeon_mgr == null or _active_instance_id.is_empty():
		return
	_dungeon_mgr.record_monster_defeated(_active_instance_id, monster, _inventory_manager, _quest_manager)
	_award_monster_progression(monster)
	_announce_boss_kill_if_needed(monster, "Forgotten Catacombs")
	_spawn_monster_loot_drops(monster, _active_dungeon if _active_dungeon != null else get_node_or_null("World") as Node3D)
	if _world_hud != null and _world_hud.get_dungeon_hud() != null:
		_world_hud.get_dungeon_hud().update_instance_state(_dungeon_mgr.get_instance(_active_instance_id))


func _on_world_monster_defeated(monster: DungeonMonster, _slot_id: String) -> void:
	if monster == null or _quest_manager == null:
		return
	_quest_manager.record_objective_event("kill_monster", monster.target_name, 1)
	_award_monster_progression(monster)
	var loc_name := _current_map_id.replace("_", " ").capitalize()
	_announce_boss_kill_if_needed(monster, loc_name)
	_spawn_monster_loot_drops(monster, get_node_or_null("World") as Node3D)


func _announce_boss_kill_if_needed(monster: DungeonMonster, zone_name: String) -> void:
	if monster == null or _social_manager == null:
		return
	if not (monster.is_boss or monster.classification in ["boss", "mini_boss"]):
		return
	var killer_name := "Adventurer"
	var gw := get_node_or_null("/root/AuthGateway")
	if gw != null and gw.get("selected_character") is Dictionary:
		var ch: Dictionary = gw.get("selected_character")
		killer_name = str(ch.get("name", killer_name))
	_social_manager.announce_world_boss_kill(killer_name, monster.target_name, monster.monster_level, zone_name)


func _spawn_monster_loot_drops(monster: DungeonMonster, world_parent: Node3D) -> void:
	if monster == null or world_parent == null or not is_instance_valid(world_parent):
		return
	var drops := WorldLootDrop.spawn_drops_for_monster(world_parent, monster, _player, _inventory_manager, _quest_manager)
	for drop in drops:
		drop.collected.connect(_on_world_loot_collected)


func _on_world_loot_collected(drop_info: Dictionary, collector_name: String) -> void:
	if _world_hud == null:
		return
	var who := "Pet (%s) collected" % collector_name if collector_name != "You" else "Collected"
	var kind := str(drop_info.get("kind", "zeny"))
	var msg := ""
	if kind == "zeny":
		msg = "%s +%d Zeny!" % [who, int(drop_info.get("zeny", 0))]
	else:
		var iname := str(drop_info.get("item_name", "Item"))
		var qty := int(drop_info.get("quantity", 1))
		var r := str(drop_info.get("rarity", "common")).capitalize()
		msg = "%s [%s] %s x%d!" % [who, r, iname, qty]
	if _world_hud.has_method("push_system_message"):
		_world_hud.call("push_system_message", msg)


func _award_monster_progression(monster: DungeonMonster) -> void:
	if monster == null or _quest_manager == null:
		return
	var monster_id := monster.monster_id
	if monster_id == "crypt_skeleton":
		monster_id = "skeleton_warrior"
	var nonce := "kill_%d_%d" % [monster.get_instance_id(), Time.get_ticks_usec()]
	_quest_manager.claim_monster_reward(monster_id, nonce, maxi(monster.max_hp - monster.current_hp, 1), monster.xp_reward, monster.gold_reward)


func _on_monster_reward_claimed(data: Dictionary, online: bool) -> void:
	if not online:
		return
	if _inventory_manager != null:
		_inventory_manager.reload_from_server()
	if _world_hud != null:
		_world_hud.sync_character_profile()


func _on_dungeon_stage_advanced(_iid: String, new_stage: int) -> void:
	if _active_dungeon != null:
		_active_dungeon.unlock_stage(new_stage)


func _on_dungeon_player_damaged(amount: int, src: String) -> void:
	if _player == null:
		return
	var stype := "trap" if "trap" in src.to_lower() else ("boss" if "boss" in src.to_lower() or "dragon" in src.to_lower() else "normal")
	if _skill_ctrl != null:
		_skill_ctrl.apply_incoming_damage(amount, stype, src, _quest_manager)
	else:
		var hp := maxi(_player.get_hit_points() - amount, 0)
		_player.set_vitals(hp, _player.get_max_hit_points(), _player.get_skill_points(), _player.get_max_skill_points())
		if hp <= 0:
			_player.die(stype)


func _selected_character() -> Dictionary:
	var gw := get_node_or_null("/root/AuthGateway")
	if gw != null and gw.get("selected_character") is Dictionary:
		return gw.get("selected_character") as Dictionary
	return {}


func _on_player_died(source_type: String) -> void:
	if _world_hud == null or _world_hud.get_death_modal() == null or _player == null:
		return
	var cname := str(_selected_character().get("name", "Adventurer"))
	var xp_lost := _skill_ctrl.get_last_xp_lost() if _skill_ctrl != null else 0
	var sp: Dictionary = _player.get_save_point()
	var reason := "Slain by %s enemy." % source_type.capitalize()
	_world_hud.get_death_modal().show_death(cname, reason, xp_lost, str(sp.get("name", "Asteria Sanctuary")))
	var am_d := get_node_or_null("/root/AudioManager")
	if am_d != null and am_d.has_method("play_defeat_transition"):
		am_d.play_defeat_transition()
	if _network != null and _online_mode and _network.has_method("broadcast_player_death_respawn"):
		_network.broadcast_player_death_respawn(_player.get_network_id(), true, _player.global_position)


func _on_respawn_requested() -> void:
	if _player == null:
		return
	if _active_dungeon != null:
		exit_dungeon()
	var sp: Dictionary = _player.get_save_point()
	_player.respawn_at(sp.get("pos", Vector3(0.0, 0.2, 6.0)), 0.75, 0.60)
	var am_r := get_node_or_null("/root/AudioManager")
	if am_r != null and am_r.has_method("on_respawn_completed"):
		am_r.on_respawn_completed(_current_map_id)
	if _network != null and _online_mode and _network.has_method("broadcast_player_death_respawn"):
		_network.broadcast_player_death_respawn(_player.get_network_id(), false, _player.global_position)


func _on_story_choice_selected(choice_id: String, option_id: String) -> void:
	if _quest_manager != null:
		_quest_manager.record_story_choice(choice_id, option_id)


func get_cinematic_director() -> CinematicDirector:
	return _cinematic_director


func get_public_event_manager() -> PublicEventManager:
	return _public_event_mgr


func get_boutique_manager() -> BoutiqueManager:
	return _boutique_mgr


func _on_public_event_changed(snap: Dictionary) -> void:
	if _world_hud != null:
		if _world_hud.get_event_hud() != null:
			_world_hud.get_event_hud().update_event(snap)
		if _world_hud.get_world_map_panel() != null:
			var active := str(snap.get("state", "")) == "active"
			_world_hud.get_world_map_panel().set_active_event_marker(active, snap.get("pos", Vector3.ZERO), str(snap.get("title", "")))
	if _network != null and _online_mode and _network.has_method("broadcast_world_event_state"):
		_network.broadcast_world_event_state(snap)


func _on_world_boss_hp_changed(bname: String, cur_hp: int, max_hp: int, phase: int) -> void:
	if _world_hud != null and _world_hud.get_event_hud() != null:
		_world_hud.get_event_hud().update_world_boss(bname, cur_hp, max_hp, phase)
	if _network != null and _online_mode and _network.has_method("broadcast_world_boss_state"):
		_network.broadcast_world_boss_state(bname, cur_hp, max_hp, phase)


func _on_world_boss_telegraph(wt: String, dur: float) -> void:
	if _world_hud != null and _world_hud.get_event_hud() != null:
		_world_hud.get_event_hud().show_boss_warning(wt, dur)


func _spawn_active_pet(pet_data: Dictionary) -> void:
	if _player == null or not is_instance_valid(_player):
		return
	if _active_pet != null and is_instance_valid(_active_pet):
		_active_pet.queue_free()
	var world_node := get_node_or_null("World") as Node3D
	if world_node == null:
		return
	_active_pet = PetCompanion.new()
	_active_pet.name = "ActivePetCompanion"
	world_node.add_child(_active_pet)
	_active_pet.global_position = _player.global_position + Vector3(-1.35, 0.0, -1.1)
	_active_pet.setup(pet_data, _player)


func _on_active_pet_changed(pet_data: Dictionary) -> void:
	if pet_data.is_empty():
		if _active_pet != null and is_instance_valid(_active_pet):
			_active_pet.queue_free()
		_active_pet = null
		return
	_spawn_active_pet(pet_data)


func get_active_pet() -> PetCompanion:
	return _active_pet


func _on_player_leveled_up_stats(_new_level: int, _is_max: bool) -> void:
	if _inventory_manager != null and _inventory_manager.has_method("_sync_player_stats_and_visuals"):
		_inventory_manager._sync_player_stats_and_visuals()
	if _player != null:
		_player.set_vitals(_player.get_max_hit_points(), _player.get_max_hit_points(), _player.get_max_mana_points(), _player.get_max_mana_points())

func get_spawned_player_count() -> int:
	return _spawned_players.size()
