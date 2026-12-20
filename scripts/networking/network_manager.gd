extends Node

signal client_status_changed(new_status: int, detail: String)
signal connection_succeeded(network_id: int)
signal connection_failed(reason: String, detail: String)
signal server_disconnected(reason: String, detail: String)
signal client_disconnected(reason: String)
signal server_started(status_snapshot: Dictionary)
signal server_stopped(status_snapshot: Dictionary)
signal server_peer_pending(peer_id: int)
signal player_joined(identity: PlayerIdentity, initial_state: Dictionary)
signal player_left(identity: PlayerIdentity)
signal remote_player_joined(identity: PlayerIdentity)
signal remote_player_left(peer_id: int, network_id: int)
signal snapshot_broadcast(snapshot: Dictionary)
signal snapshot_received(tick: int)
signal client_players_changed()
signal gathering_node_synced(node_id: String, available: bool, locked_by_char_id: int)
signal skill_vfx_synced(network_id: int, skill_id: String, origin: Vector3, target_pos: Vector3)
signal chat_message_synced(msg: Dictionary)
signal party_dungeon_entry_synced(party_id: String, dungeon_id: String, instance_id: String, member_ids: Array)
signal player_vitals_synced(network_id: int, hp: int, max_hp: int, sp: int, max_sp: int)
signal player_death_respawn_synced(network_id: int, is_dead: bool, pos: Vector3)
signal dungeon_boss_state_synced(instance_id: String, boss_name: String, hp: int, max_hp: int, phase: int, warning_text: String)
signal world_event_synced(snapshot: Dictionary)
signal world_boss_synced(boss_name: String, hp: int, max_hp: int, phase: int)
signal cosmetic_appearance_synced(network_id: int, cosmetics: Dictionary)
signal monster_state_synced(slot_id: String, hp: int, mp: int, alive: bool)

enum Mode {
	NONE,
	SERVER,
	CLIENT,
}

var mode: Mode = Mode.NONE
var server_config: ServerConfig = ServerConfig.new()
var client_config: ClientConfig = ClientConfig.new()
var server_host: ServerHost
var client: ClientConnection

var _players_root: Node3D
var _server_spawn_transform: Transform3D = Transform3D.IDENTITY
var _signals_connected: bool = false
var _signal_bind_attempts: int = 0
var _input_sequence: int = 0
var _send_accumulator: float = 0.0
var _pending_jump: bool = false
var _input_sent_count: int = 0
var _last_input_payload: Dictionary = {}
var _bound_own_player: PlayerController


func _ready() -> void:
	_ensure_children()
	_connect_multiplayer_signals()


func _ensure_children() -> void:
	if server_host == null:
		server_host = ServerHost.new()
		server_host.name = "ServerHost"
		add_child(server_host)
	if client == null:
		client = ClientConnection.new()
		client.name = "ClientConnection"
		add_child(client)
	if not server_host.player_joined.is_connected(_on_server_player_joined):
		server_host.player_joined.connect(_on_server_player_joined)
	if not server_host.player_left.is_connected(_on_server_player_left):
		server_host.player_left.connect(_on_server_player_left)
	if not server_host.snapshot_ready.is_connected(_on_server_snapshot_ready):
		server_host.snapshot_ready.connect(_on_server_snapshot_ready)
	if not server_host.client_rejected.is_connected(_on_server_client_rejected):
		server_host.client_rejected.connect(_on_server_client_rejected)
	if not server_host.peer_pending.is_connected(_on_server_peer_pending):
		server_host.peer_pending.connect(_on_server_peer_pending)
	if not client.status_changed.is_connected(_on_client_status_changed):
		client.status_changed.connect(_on_client_status_changed)
	if not client.hello_response_received.is_connected(_on_client_hello_response):
		client.hello_response_received.connect(_on_client_hello_response)
	if not client.host_closed.is_connected(_on_client_host_closed):
		client.host_closed.connect(_on_client_host_closed)
	if not client.remote_player_joined.is_connected(_on_client_remote_player_joined):
		client.remote_player_joined.connect(_on_client_remote_player_joined)
	if not client.remote_player_left.is_connected(_on_client_remote_player_left):
		client.remote_player_left.connect(_on_client_remote_player_left)
	if not client.players_changed.is_connected(_on_client_players_changed):
		client.players_changed.connect(_on_client_players_changed)


func _connect_multiplayer_signals() -> void:
	if _signals_connected:
		return
	if not is_inside_tree() or multiplayer == null:
		_signal_bind_attempts += 1
		if _signal_bind_attempts <= 10:
			call_deferred("_connect_multiplayer_signals")
		return
	if not multiplayer.connected_to_server.is_connected(_on_connected_to_server):
		multiplayer.connected_to_server.connect(_on_connected_to_server)
	if not multiplayer.connection_failed.is_connected(_on_connection_failed):
		multiplayer.connection_failed.connect(_on_connection_failed)
	if not multiplayer.server_disconnected.is_connected(_on_server_disconnected):
		multiplayer.server_disconnected.connect(_on_server_disconnected)
	if not multiplayer.peer_connected.is_connected(_on_peer_connected):
		multiplayer.peer_connected.connect(_on_peer_connected)
	if not multiplayer.peer_disconnected.is_connected(_on_peer_disconnected):
		multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	_signals_connected = true
	NetworkLog.debug("NET", "Multiplayer signals connected")


func start_server(config: ServerConfig = null, players_root: Node3D = null, spawn_transform: Transform3D = Transform3D.IDENTITY) -> Error:
	_ensure_children()
	if mode != Mode.NONE:
		NetworkLog.warn("NET", "Cannot start server while mode=%s" % get_mode_name())
		return ERR_ALREADY_IN_USE
	if config == null:
		config = ServerConfig.new()
	var validation_error := config.validate()
	if not validation_error.is_empty():
		NetworkLog.error("NET", "Server config invalid: " + validation_error)
		return ERR_INVALID_PARAMETER
	if server_host.is_running():
		NetworkLog.warn("NET", "Server host is already running")
		return ERR_ALREADY_IN_USE
	server_config = config
	_players_root = players_root
	_server_spawn_transform = spawn_transform
	server_host.setup(config, players_root, spawn_transform)
	var start_error := server_host.start()
	if start_error != OK:
		NetworkLog.error("NET", "Server failed to start (error=%d)" % start_error)
		return start_error
	mode = Mode.SERVER
	var snapshot := server_host.get_status_snapshot()
	NetworkLog.info("NET", "Server mode active: " + config.describe())
	server_started.emit(snapshot)
	return OK


func start_server_from_process(players_root: Node3D, spawn_transform: Transform3D = Transform3D.IDENTITY) -> Error:
	return start_server(ServerConfig.from_process(), players_root, spawn_transform)


func stop_server(reason: String = "server_shutdown") -> void:
	if server_host == null or not server_host.is_running():
		if mode == Mode.SERVER:
			mode = Mode.NONE
		return
	var snapshot_before := server_host.get_status_snapshot()
	var peer_targets := server_host.get_spawned_peer_ids()
	for peer_id: int in peer_targets:
		if _is_peer_connected(peer_id):
			_rpc_client_server_shutdown.rpc_id(peer_id, reason)
	NetworkLog.info("NET", "Stopping server reason=%s connected_players=%d" % [reason, peer_targets.size()])
	server_host.stop()
	mode = Mode.NONE
	snapshot_before["running"] = false
	snapshot_before["stop_reason"] = reason
	server_stopped.emit(snapshot_before)


func start_client(config: ClientConfig = null, players_root: Node3D = null) -> Error:
	_ensure_children()
	if mode != Mode.NONE:
		NetworkLog.warn("NET", "Cannot start client while mode=%s" % get_mode_name())
		return ERR_ALREADY_IN_USE
	if config == null:
		config = ClientConfig.new()
	var validation_error := config.validate()
	if not validation_error.is_empty():
		NetworkLog.error("NET", "Client config invalid: " + validation_error)
		return ERR_INVALID_PARAMETER
	client_config = config
	_players_root = players_root
	client.setup(config, players_root)
	_reset_input_tracking()
	_unbind_own_player()
	var start_error := client.start()
	if start_error != OK:
		NetworkLog.error("NET", "Client failed to start (error=%d)" % start_error)
		return start_error
	mode = Mode.CLIENT
	NetworkLog.info("NET", "Client mode active: " + config.describe())
	return OK


func start_client_from_process(players_root: Node3D) -> Error:
	return start_client(ClientConfig.from_process(), players_root)


func stop_client(reason: String = "client_disconnect") -> void:
	if client == null:
		return
	var was_client_mode := mode == Mode.CLIENT
	if was_client_mode and client.is_active() and multiplayer != null and multiplayer.has_multiplayer_peer():
		_rpc_server_client_bye.rpc_id(1, reason)
	NetworkLog.info("NET", "Stopping client reason=%s" % reason)
	client.shutdown(reason)
	if mode == Mode.CLIENT:
		mode = Mode.NONE
	if not was_client_mode:
		_reset_input_tracking()
		_unbind_own_player()


func shutdown() -> void:
	if mode == Mode.SERVER:
		stop_server("network_manager_shutdown")
	elif mode == Mode.CLIENT:
		stop_client("network_manager_shutdown")
	else:
		_reset_input_tracking()
		_unbind_own_player()


func _process(delta: float) -> void:
	if mode != Mode.CLIENT or client == null or not client.is_active():
		return
	var own_player := client.get_own_player()
	if own_player == null or not is_instance_valid(own_player):
		return
	var send_rate := maxf(client.send_rate_hz(), 1.0)
	var interval := 1.0 / send_rate
	_send_accumulator += delta
	if _send_accumulator < interval:
		return
	_send_accumulator = fmod(_send_accumulator, interval)
	var command := own_player.get_last_local_command()
	_input_sequence += 1
	command.sequence = _input_sequence
	command.jump = _pending_jump
	_pending_jump = false
	var payload := PlayerInputValidator.to_payload(command)
	_last_input_payload = payload
	_rpc_server_player_input.rpc_id(1, payload)
	_input_sent_count += 1


func get_mode() -> Mode:
	return mode


func get_mode_name() -> String:
	match mode:
		Mode.SERVER:
			return "server"
		Mode.CLIENT:
			return "client"
	return "none"


func is_server_running() -> bool:
	return mode == Mode.SERVER and server_host != null and server_host.is_running()


func is_client_active() -> bool:
	return mode == Mode.CLIENT and client != null and client.is_active()


func get_players_root() -> Node3D:
	return _players_root


func get_server_status() -> Dictionary:
	if server_host == null:
		return {}
	return server_host.get_status_snapshot()


func get_client_status() -> Dictionary:
	if client == null:
		return {}
	return client.get_status_snapshot()


func get_status_snapshot() -> Dictionary:
	return {
		"mode": get_mode_name(),
		"mode_id": int(mode),
		"server": get_server_status(),
		"client": get_client_status(),
		"input_sequence": _input_sequence,
		"input_sent_count": _input_sent_count,
		"pending_jump": _pending_jump,
	}


func get_status_text() -> String:
	var text := "mode=%s" % get_mode_name()
	if mode == Mode.SERVER and server_host != null:
		text += " " + "server{running=%s players=%d pending=%d tick=%d port=%d}" % [str(server_host.is_running()), server_host.get_player_count(), server_host.get_pending_count(), server_host.get_tick(), server_config.port]
	elif client != null:
		text += " " + "client{%s}" % client.get_status_text()
	return text


func get_last_error() -> String:
	if client != null:
		return client.get_last_error()
	return ""


func get_last_input_payload() -> Dictionary:
	return _last_input_payload.duplicate()


func get_input_sent_count() -> int:
	return _input_sent_count


func _on_connected_to_server() -> void:
	if mode != Mode.CLIENT or client == null:
		return
	client.handle_connected_to_server()
	if client.status == ClientConnection.Status.HANDSHAKING:
		_rpc_server_hello.rpc_id(1, client.build_hello_payload())
		NetworkLog.debug("NET", "Sent hello to server as '%s'" % client_config.display_name)


func _on_connection_failed() -> void:
	if mode != Mode.CLIENT or client == null:
		return
	NetworkLog.debug("NET", "Transport reported connection failure")
	client.handle_connection_failed()


func _on_server_disconnected() -> void:
	if mode != Mode.CLIENT or client == null:
		return
	NetworkLog.debug("NET", "Transport reported server disconnect")
	client.handle_server_disconnected("server_closed_connection")


func _on_peer_connected(peer_id: int) -> void:
	if mode == Mode.SERVER and server_host != null:
		server_host.handle_peer_connected(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	if mode == Mode.SERVER and server_host != null:
		server_host.handle_peer_disconnected(peer_id)


func _on_client_status_changed(new_status: int, detail: String) -> void:
	NetworkLog.debug("NET", "Client status changed status=%d detail=%s" % [new_status, detail])
	client_status_changed.emit(new_status, detail)
	match new_status:
		ClientConnection.Status.FAILED:
			if mode == Mode.CLIENT:
				mode = Mode.NONE
			_unbind_own_player()
			_reset_input_tracking()
			var reason := client.get_last_error() if client != null else detail
			connection_failed.emit(reason, detail)
		ClientConnection.Status.DISCONNECTED_BY_SERVER:
			if mode == Mode.CLIENT:
				mode = Mode.NONE
			_unbind_own_player()
			_reset_input_tracking()
		ClientConnection.Status.DISCONNECTED:
			if mode == Mode.CLIENT:
				mode = Mode.NONE
			_unbind_own_player()
			_reset_input_tracking()
			client_disconnected.emit(detail)


func _on_client_hello_response(accepted: bool, reason: String, network_id: int) -> void:
	if not accepted:
		NetworkLog.warn("NET", "Client registration rejected reason=%s" % reason)
		return
	if mode != Mode.CLIENT or client == null:
		return
	_reset_input_tracking()
	_bind_own_player(client.get_own_player())
	NetworkLog.info("NET", "Client registered network_id=%d local_peer_id=%d" % [network_id, client.local_peer_id])
	connection_succeeded.emit(network_id)


func _on_client_host_closed(reason: String) -> void:
	var detail := reason
	if client != null:
		detail = client.status_detail
	NetworkLog.warn("NET", "Server closed connection reason=%s" % reason)
	server_disconnected.emit(reason, detail)


func _on_client_remote_player_joined(identity: PlayerIdentity) -> void:
	remote_player_joined.emit(identity)


func _on_client_remote_player_left(peer_id: int, network_id: int) -> void:
	remote_player_left.emit(peer_id, network_id)


func _on_client_players_changed() -> void:
	client_players_changed.emit()


func _on_server_player_joined(identity: PlayerIdentity, initial_state: Dictionary) -> void:
	var existing_ids := server_host.get_spawned_peer_ids()
	for target_peer: int in existing_ids:
		if target_peer == identity.peer_id:
			continue
		if _is_peer_connected(target_peer):
			_rpc_client_player_spawned.rpc_id(target_peer, initial_state)
	var hello_payload := {
		"accepted": true,
		"protocol_version": ServerHost.PROTOCOL_VERSION,
		"network_id": identity.network_id,
		"display_name": identity.display_name,
		"players": server_host.get_spawn_states(),
		"server_tick": server_host.get_tick(),
	}
	if _is_peer_connected(identity.peer_id):
		_rpc_client_hello_response.rpc_id(identity.peer_id, hello_payload)
	NetworkLog.info("NET", "Registered peer=%d network_id=%d name='%s'; broadcast spawn to %d existing peers" % [identity.peer_id, identity.network_id, identity.display_name, maxi(existing_ids.size() - 1, 0)])
	player_joined.emit(identity, initial_state)


func _on_server_player_left(identity: PlayerIdentity) -> void:
	var payload := {
		"peer_id": identity.peer_id,
		"network_id": identity.network_id,
	}
	var remaining_ids := server_host.get_spawned_peer_ids()
	for target_peer: int in remaining_ids:
		if _is_peer_connected(target_peer):
			_rpc_client_player_left.rpc_id(target_peer, payload)
	NetworkLog.info("NET", "Broadcast leave peer=%d network_id=%d to %d remaining peers" % [identity.peer_id, identity.network_id, remaining_ids.size()])
	player_left.emit(identity)


func _on_server_snapshot_ready(snapshot: Dictionary) -> void:
	var target_ids := server_host.get_spawned_peer_ids()
	for target_peer: int in target_ids:
		if _is_peer_connected(target_peer):
			_rpc_client_snapshot.rpc_id(target_peer, snapshot)
	snapshot_broadcast.emit(snapshot)


func _on_server_client_rejected(peer_id: int, reason: String) -> void:
	if server_host == null:
		return
	var payload := {
		"accepted": false,
		"reason": reason,
		"protocol_version": ServerHost.PROTOCOL_VERSION,
	}
	if _is_peer_connected(peer_id):
		_rpc_client_hello_response.rpc_id(peer_id, payload)
	_disconnect_peer_safely(peer_id)
	NetworkLog.warn("NET", "Sent rejection to peer=%d reason=%s and requested disconnect" % [peer_id, reason])


func _on_server_peer_pending(peer_id: int) -> void:
	server_peer_pending.emit(peer_id)


func _is_peer_connected(peer_id: int) -> bool:
	if not is_inside_tree() or multiplayer == null or not multiplayer.has_multiplayer_peer():
		return false
	return peer_id in multiplayer.get_peers()


func _disconnect_peer_safely(peer_id: int) -> void:
	if not is_inside_tree() or multiplayer == null or not multiplayer.has_multiplayer_peer():
		return
	var peer := multiplayer.multiplayer_peer
	if peer is ENetMultiplayerPeer:
		var enet_peer := peer as ENetMultiplayerPeer
		var connected_peers: PackedInt32Array = enet_peer.get_peers()
		if peer_id in connected_peers:
			enet_peer.disconnect_peer(peer_id, true)


func _bind_own_player(player: PlayerController) -> void:
	_unbind_own_player()
	if player == null or not is_instance_valid(player):
		return
	_bound_own_player = player
	if not player.local_jump_requested.is_connected(_on_local_jump_requested):
		player.local_jump_requested.connect(_on_local_jump_requested)


func _unbind_own_player() -> void:
	if _bound_own_player != null and is_instance_valid(_bound_own_player):
		if _bound_own_player.local_jump_requested.is_connected(_on_local_jump_requested):
			_bound_own_player.local_jump_requested.disconnect(_on_local_jump_requested)
	_bound_own_player = null


func _on_local_jump_requested() -> void:
	if mode == Mode.CLIENT and client != null and client.is_active():
		_pending_jump = true


func _reset_input_tracking() -> void:
	_input_sequence = 0
	_send_accumulator = 0.0
	_pending_jump = false
	_input_sent_count = 0
	_last_input_payload = {}


@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_server_hello(payload: Variant) -> void:
	if mode != Mode.SERVER or server_host == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	server_host.handle_hello(sender_id, payload)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _rpc_server_player_input(payload: Variant) -> void:
	if mode != Mode.SERVER or server_host == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	server_host.handle_input(sender_id, payload)


@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_server_client_bye(reason: Variant) -> void:
	if mode != Mode.SERVER or server_host == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	server_host.handle_client_bye(sender_id, reason)
	_disconnect_peer_safely(sender_id)


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_client_hello_response(payload: Variant) -> void:
	if mode != Mode.CLIENT or client == null:
		return
	client.handle_hello_response(payload)


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_client_player_spawned(payload: Variant) -> void:
	if mode != Mode.CLIENT or client == null:
		return
	client.handle_player_spawned(payload)


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_client_player_left(payload: Variant) -> void:
	if mode != Mode.CLIENT or client == null:
		return
	client.handle_player_left(payload)


@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _rpc_client_snapshot(payload: Variant) -> void:
	if mode != Mode.CLIENT or client == null:
		return
	client.handle_snapshot(payload)
	snapshot_received.emit(client.get_status_snapshot().get("stats", {}).get("last_snapshot_tick", 0))


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_client_server_shutdown(reason: Variant) -> void:
	if mode != Mode.CLIENT or client == null:
		return
	NetworkLog.info("CLIENT", "Server announced shutdown reason=%s" % str(reason))
	client.handle_server_disconnected(str(reason))


func broadcast_gathering_node_state(node_id: String, available: bool, locked_by_char_id: int) -> void:
	if mode == Mode.SERVER:
		_rpc_client_gathering_node_state.rpc(node_id, available, locked_by_char_id)
	elif mode == Mode.CLIENT and multiplayer.has_multiplayer_peer():
		_rpc_server_gathering_node_state.rpc_id(1, node_id, available, locked_by_char_id)


@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_server_gathering_node_state(node_id: String, available: bool, locked_by_char_id: int) -> void:
	if mode != Mode.SERVER:
		return
	gathering_node_synced.emit(node_id, available, locked_by_char_id)
	_rpc_client_gathering_node_state.rpc(node_id, available, locked_by_char_id)


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_client_gathering_node_state(node_id: String, available: bool, locked_by_char_id: int) -> void:
	gathering_node_synced.emit(node_id, available, locked_by_char_id)


func broadcast_skill_vfx(network_id: int, skill_id: String, origin: Vector3, target_pos: Vector3) -> void:
	if mode == Mode.SERVER:
		_rpc_client_skill_vfx.rpc(network_id, skill_id, origin, target_pos)
	elif mode == Mode.CLIENT and multiplayer.has_multiplayer_peer():
		_rpc_server_skill_vfx.rpc_id(1, network_id, skill_id, origin, target_pos)


@rpc("any_peer", "call_remote", "unreliable", 0)
func _rpc_server_skill_vfx(network_id: int, skill_id: String, origin: Vector3, target_pos: Vector3) -> void:
	if mode != Mode.SERVER:
		return
	skill_vfx_synced.emit(network_id, skill_id, origin, target_pos)
	_rpc_client_skill_vfx.rpc(network_id, skill_id, origin, target_pos)


@rpc("authority", "call_remote", "unreliable", 0)
func _rpc_client_skill_vfx(network_id: int, skill_id: String, origin: Vector3, target_pos: Vector3) -> void:
	skill_vfx_synced.emit(network_id, skill_id, origin, target_pos)


func broadcast_chat_message(channel: String, sender_id: int, sender_name: String, target_id: int, party_id: String, content: String, msg_id: String) -> void:
	var payload := {"channel": channel, "sender_id": sender_id, "sender_name": sender_name, "target_id": target_id, "party_id": party_id, "content": content, "msg_id": msg_id, "timestamp": Time.get_time_string_from_system().substr(0, 5)}
	if mode == Mode.SERVER:
		_rpc_client_chat_message.rpc(payload)
	elif mode == Mode.CLIENT and multiplayer.has_multiplayer_peer():
		_rpc_server_chat_message.rpc_id(1, payload)


@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_server_chat_message(payload: Variant) -> void:
	if mode != Mode.SERVER or not (payload is Dictionary):
		return
	var d := payload as Dictionary
	var ch := str(d.get("channel", "")).to_lower().strip_edges()
	var content := str(d.get("content", "")).strip_edges()
	if not ch in ["local", "global", "party", "guild", "whisper"] or content.is_empty() or content.length() > 240:
		return
	chat_message_synced.emit(d)
	if ch == "whisper":
		var target_peer := int(d.get("target_peer_id", 0))
		var sender_peer := multiplayer.get_remote_sender_id()
		if sender_peer > 0:
			_rpc_client_chat_message.rpc_id(sender_peer, d)
		if target_peer > 0 and target_peer != sender_peer:
			_rpc_client_chat_message.rpc_id(target_peer, d)
	else:
		_rpc_client_chat_message.rpc(d)


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_client_chat_message(payload: Variant) -> void:
	if payload is Dictionary:
		chat_message_synced.emit(payload as Dictionary)


func broadcast_party_dungeon_entry(party_id: String, dungeon_id: String, instance_id: String, member_ids: Array) -> void:
	if mode == Mode.SERVER:
		_rpc_client_party_dungeon.rpc(party_id, dungeon_id, instance_id, member_ids)
	elif mode == Mode.CLIENT and multiplayer.has_multiplayer_peer():
		_rpc_server_party_dungeon.rpc_id(1, party_id, dungeon_id, instance_id, member_ids)


@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_server_party_dungeon(party_id: String, dungeon_id: String, instance_id: String, member_ids: Array) -> void:
	if mode != Mode.SERVER:
		return
	party_dungeon_entry_synced.emit(party_id, dungeon_id, instance_id, member_ids)
	_rpc_client_party_dungeon.rpc(party_id, dungeon_id, instance_id, member_ids)


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_client_party_dungeon(party_id: String, dungeon_id: String, instance_id: String, member_ids: Array) -> void:
	party_dungeon_entry_synced.emit(party_id, dungeon_id, instance_id, member_ids)


func broadcast_player_vitals(network_id: int, hp: int, max_hp: int, sp: int, max_sp: int) -> void:
	if mode == Mode.SERVER:
		_rpc_client_player_vitals.rpc(network_id, hp, max_hp, sp, max_sp)
	elif mode == Mode.CLIENT and multiplayer.has_multiplayer_peer():
		_rpc_server_player_vitals.rpc_id(1, network_id, hp, max_hp, sp, max_sp)


@rpc("any_peer", "call_remote", "unreliable", 0)
func _rpc_server_player_vitals(network_id: int, hp: int, max_hp: int, sp: int, max_sp: int) -> void:
	if mode != Mode.SERVER:
		return
	player_vitals_synced.emit(network_id, hp, max_hp, sp, max_sp)
	_rpc_client_player_vitals.rpc(network_id, hp, max_hp, sp, max_sp)


@rpc("authority", "call_remote", "unreliable", 0)
func _rpc_client_player_vitals(network_id: int, hp: int, max_hp: int, sp: int, max_sp: int) -> void:
	player_vitals_synced.emit(network_id, hp, max_hp, sp, max_sp)


func broadcast_player_death_respawn(network_id: int, is_dead: bool, pos: Vector3) -> void:
	if mode == Mode.SERVER:
		_rpc_client_player_death_respawn.rpc(network_id, is_dead, pos)
	elif mode == Mode.CLIENT and multiplayer.has_multiplayer_peer():
		_rpc_server_player_death_respawn.rpc_id(1, network_id, is_dead, pos)


@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_server_player_death_respawn(network_id: int, is_dead: bool, pos: Vector3) -> void:
	if mode != Mode.SERVER:
		return
	player_death_respawn_synced.emit(network_id, is_dead, pos)
	_rpc_client_player_death_respawn.rpc(network_id, is_dead, pos)


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_client_player_death_respawn(network_id: int, is_dead: bool, pos: Vector3) -> void:
	player_death_respawn_synced.emit(network_id, is_dead, pos)


func broadcast_dungeon_boss_state(instance_id: String, boss_name: String, hp: int, max_hp: int, phase: int, warning_text: String) -> void:
	if mode == Mode.SERVER:
		_rpc_client_dungeon_boss_state.rpc(instance_id, boss_name, hp, max_hp, phase, warning_text)
	elif mode == Mode.CLIENT and multiplayer.has_multiplayer_peer():
		_rpc_server_dungeon_boss_state.rpc_id(1, instance_id, boss_name, hp, max_hp, phase, warning_text)


@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_server_dungeon_boss_state(instance_id: String, boss_name: String, hp: int, max_hp: int, phase: int, warning_text: String) -> void:
	if mode != Mode.SERVER:
		return
	dungeon_boss_state_synced.emit(instance_id, boss_name, hp, max_hp, phase, warning_text)
	_rpc_client_dungeon_boss_state.rpc(instance_id, boss_name, hp, max_hp, phase, warning_text)


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_client_dungeon_boss_state(instance_id: String, boss_name: String, hp: int, max_hp: int, phase: int, warning_text: String) -> void:
	dungeon_boss_state_synced.emit(instance_id, boss_name, hp, max_hp, phase, warning_text)


func broadcast_world_event_state(snapshot: Dictionary) -> void:
	if mode == Mode.SERVER:
		_rpc_client_world_event.rpc(snapshot)
	elif mode == Mode.CLIENT and multiplayer.has_multiplayer_peer():
		_rpc_server_world_event.rpc_id(1, snapshot)


@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_server_world_event(snapshot: Variant) -> void:
	if mode != Mode.SERVER or not (snapshot is Dictionary):
		return
	world_event_synced.emit(snapshot as Dictionary)
	_rpc_client_world_event.rpc(snapshot)


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_client_world_event(snapshot: Variant) -> void:
	if snapshot is Dictionary:
		world_event_synced.emit(snapshot as Dictionary)


func broadcast_world_boss_state(boss_name: String, hp: int, max_hp: int, phase: int) -> void:
	if mode == Mode.SERVER:
		_rpc_client_world_boss.rpc(boss_name, hp, max_hp, phase)
	elif mode == Mode.CLIENT and multiplayer.has_multiplayer_peer():
		_rpc_server_world_boss.rpc_id(1, boss_name, hp, max_hp, phase)


@rpc("any_peer", "call_remote", "unreliable", 0)
func _rpc_server_world_boss(boss_name: String, hp: int, max_hp: int, phase: int) -> void:
	if mode != Mode.SERVER:
		return
	world_boss_synced.emit(boss_name, hp, max_hp, phase)
	_rpc_client_world_boss.rpc(boss_name, hp, max_hp, phase)


@rpc("authority", "call_remote", "unreliable", 0)
func _rpc_client_world_boss(boss_name: String, hp: int, max_hp: int, phase: int) -> void:
	world_boss_synced.emit(boss_name, hp, max_hp, phase)


func broadcast_cosmetic_appearance(network_id: int, cosmetics: Dictionary) -> void:
	if mode == Mode.SERVER:
		_rpc_client_cosmetic_appearance.rpc(network_id, cosmetics)
	elif mode == Mode.CLIENT and multiplayer.has_multiplayer_peer():
		_rpc_server_cosmetic_appearance.rpc_id(1, network_id, cosmetics)


@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_server_cosmetic_appearance(network_id: int, cosmetics: Variant) -> void:
	if mode != Mode.SERVER or not (cosmetics is Dictionary):
		return
	cosmetic_appearance_synced.emit(network_id, cosmetics as Dictionary)
	_rpc_client_cosmetic_appearance.rpc(network_id, cosmetics)


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_client_cosmetic_appearance(network_id: int, cosmetics: Variant) -> void:
	if cosmetics is Dictionary:
		cosmetic_appearance_synced.emit(network_id, cosmetics as Dictionary)


func broadcast_monster_state(slot_id: String, hp: int, mp: int, alive: bool) -> void:
	if mode == Mode.SERVER:
		_rpc_client_monster_state.rpc(slot_id, hp, mp, alive)
	elif mode == Mode.CLIENT and multiplayer.has_multiplayer_peer():
		_rpc_server_monster_state.rpc_id(1, slot_id, hp, mp, alive)


@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_server_monster_state(slot_id: String, hp: int, mp: int, alive: bool) -> void:
	if mode != Mode.SERVER:
		return
	monster_state_synced.emit(slot_id, hp, mp, alive)
	_rpc_client_monster_state.rpc(slot_id, hp, mp, alive)


@rpc("authority", "call_remote", "reliable", 0)
func _rpc_client_monster_state(slot_id: String, hp: int, mp: int, alive: bool) -> void:
	monster_state_synced.emit(slot_id, hp, mp, alive)
