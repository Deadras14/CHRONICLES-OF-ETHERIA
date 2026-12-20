class_name ClientConnection
extends Node

signal status_changed(new_status: int, detail: String)
signal hello_response_received(accepted: bool, reason: String, network_id: int)
signal host_closed(reason: String)
signal players_changed()
signal remote_player_joined(identity: PlayerIdentity)
signal remote_player_left(peer_id: int, network_id: int)

enum Status {
	DISCONNECTED,
	CONNECTING,
	CONNECTED,
	HANDSHAKING,
	ACTIVE,
	FAILED,
	DISCONNECTED_BY_SERVER,
}

const PROTOCOL_VERSION: String = "0.2"
const ENET_CHANNEL_COUNT: int = 3
const CONNECT_TIMEOUT_MSEC: int = 5000
const HANDSHAKE_TIMEOUT_MSEC: int = 5000
const OWN_SNAP_THRESHOLD: float = 1.5
const OWN_CORRECTION_BLEND_SPEED: float = 10.0

var config: ClientConfig = ClientConfig.new()
var status: Status = Status.DISCONNECTED
var status_detail: String = ""
var local_peer_id: int = 0
var local_network_id: int = 0
var local_display_name: String = ""
var own_player: PlayerController
var remote_players_root: Node3D
var spawner: PlayerSpawner = PlayerSpawner.new()

var _remote_players: Dictionary = {}
var _network_to_peer: Dictionary = {}
var _peer_to_network: Dictionary = {}
var _requested_disconnect: bool = false
var _connect_started_msec: int = 0
var _connected_at_msec: int = 0
var _last_error: String = ""
var _stats: Dictionary = {}


func _ready() -> void:
	set_process(true)


func setup(new_config: ClientConfig, new_remote_players_root: Node3D) -> void:
	config = new_config
	remote_players_root = new_remote_players_root


func start() -> Error:
	if config == null:
		_last_error = "client_config_missing"
		return ERR_INVALID_PARAMETER
	if is_connection_active():
		return ERR_ALREADY_IN_USE
	var validation_error := config.validate()
	if not validation_error.is_empty():
		_last_error = validation_error
		_cleanup_transport_and_players()
		_set_status(Status.FAILED, "Invalid client config: " + validation_error)
		NetworkLog.error("CLIENT", "Invalid client config: " + validation_error)
		return ERR_INVALID_PARAMETER
	if remote_players_root == null or not is_instance_valid(remote_players_root):
		_last_error = "players_root_unavailable"
		_set_status(Status.FAILED, "Client startup requires a valid players root node")
		NetworkLog.error("CLIENT", "Client startup requires a valid players root node")
		return ERR_INVALID_PARAMETER
	if spawner.get_scene() == null:
		_last_error = "player_scene_unavailable"
		_set_status(Status.FAILED, "Player scene could not be loaded")
		NetworkLog.error("CLIENT", "Player scene could not be loaded")
		return ERR_CANT_CREATE
	_cleanup_transport_and_players()
	_reset_stats()
	_stats["connection_attempts"] = 1
	_requested_disconnect = false
	_last_error = ""
	var peer := ENetMultiplayerPeer.new()
	var create_error := peer.create_client(config.server_address, config.port, ENET_CHANNEL_COUNT)
	if create_error != OK:
		_last_error = "Failed to create client for %s:%d (error=%d)" % [config.server_address, config.port, create_error]
		_stats["connect_failures"] = int(_stats.get("connect_failures", 0)) + 1
		_set_status(Status.FAILED, _last_error)
		NetworkLog.error("CLIENT", _last_error)
		return create_error
	multiplayer.multiplayer_peer = peer
	_connect_started_msec = Time.get_ticks_msec()
	_connected_at_msec = 0
	_set_status(Status.CONNECTING, "Connecting to %s:%d" % [config.server_address, config.port])
	NetworkLog.info("CLIENT", "Connecting to %s:%d as '%s'" % [config.server_address, config.port, config.display_name])
	return OK


func shutdown(reason: String = "client_shutdown") -> void:
	var was_active := is_connection_active()
	_cleanup_transport_and_players()
	_requested_disconnect = true
	if was_active:
		_stats["client_disconnects"] = int(_stats.get("client_disconnects", 0)) + 1
	_set_status(Status.DISCONNECTED, reason)
	NetworkLog.info("CLIENT", "Disconnected from server reason=%s" % reason)


func handle_connected_to_server() -> void:
	if status == Status.CONNECTING:
		_requested_disconnect = false
		local_peer_id = multiplayer.get_unique_id()
		_connected_at_msec = Time.get_ticks_msec()
		_stats["connections_established"] = int(_stats.get("connections_established", 0)) + 1
		_set_status(Status.HANDSHAKING, "Connected as peer %d; awaiting server registration" % local_peer_id)
		NetworkLog.info("CLIENT", "Connected to server local_peer_id=%d" % local_peer_id)


func handle_connection_failed() -> void:
	if _requested_disconnect:
		return
	if status == Status.ACTIVE or status == Status.HANDSHAKING or status == Status.CONNECTED or status == Status.CONNECTING:
		_stats["connect_failures"] = int(_stats.get("connect_failures", 0)) + 1
		_last_error = "connection_failed"
		_cleanup_transport_and_players()
		_set_status(Status.FAILED, "Connection to %s:%d failed" % [config.server_address, config.port])
		NetworkLog.warn("CLIENT", "Connection failed to %s:%d" % [config.server_address, config.port])


func handle_server_disconnected(reason: String = "server_closed_connection") -> void:
	if _requested_disconnect:
		return
	if status == Status.CONNECTING or status == Status.CONNECTED:
		handle_connection_failed()
		return
	if status != Status.ACTIVE and status != Status.HANDSHAKING:
		return
	_stats["server_disconnects"] = int(_stats.get("server_disconnects", 0)) + 1
	_last_error = reason
	_cleanup_transport_and_players()
	_set_status(Status.DISCONNECTED_BY_SERVER, "Server closed the connection: " + reason)
	NetworkLog.warn("CLIENT", "Server closed the connection reason=%s" % reason)
	host_closed.emit(reason)


func handle_hello_response(payload: Variant) -> void:
	if status != Status.HANDSHAKING:
		NetworkLog.warn("CLIENT", "Ignoring hello response while status=%s" % get_status_name())
		return
	if not (payload is Dictionary):
		_fail_handshake("invalid_hello_response")
		return
	var data := payload as Dictionary
	if not bool(data.get("accepted", false)):
		var reason := str(data.get("reason", "unknown"))
		_stats["handshake_rejections"] = int(_stats.get("handshake_rejections", 0)) + 1
		_fail_handshake(reason)
		return
	var protocol_version := str(data.get("protocol_version", ""))
	if protocol_version != PROTOCOL_VERSION:
		_fail_handshake("protocol_version_mismatch")
		return
	var assigned_network_id := int(data.get("network_id", 0))
	if assigned_network_id <= 0:
		_fail_handshake("invalid_network_id")
		return
	var players_value: Variant = data.get("players", null)
	if not (players_value is Array):
		_fail_handshake("invalid_player_list")
		return
	local_network_id = assigned_network_id
	local_display_name = PlayerIdentity.sanitize_display_name(data.get("display_name", config.display_name), local_peer_id)
	var players_data := players_value as Array
	var own_record: Dictionary = {}
	var remote_records: Array[Dictionary] = []
	for record_value: Variant in players_data:
		if not (record_value is Dictionary):
			_fail_handshake("invalid_player_record")
			return
		var record := record_value as Dictionary
		var record_peer_id := int(record.get("peer_id", 0))
		if record_peer_id <= 1 or int(record.get("network_id", 0)) <= 0:
			_fail_handshake("invalid_player_record")
			return
		if record_peer_id == local_peer_id:
			if int(record.get("network_id", 0)) != local_network_id:
				_fail_handshake("network_id_mismatch")
				return
			own_record = record
		else:
			remote_records.append(record)
	if own_record.is_empty():
		_fail_handshake("missing_own_player_state")
		return
	var own_role := PlayerIdentity.sanitize_role(own_record.get("account_role", "player"))
	var own_identity := PlayerIdentity.new(local_peer_id, local_network_id, local_display_name, own_role)
	if not _spawn_own_player(own_identity, own_record):
		_fail_handshake("own_player_spawn_failed")
		return
	for record: Dictionary in remote_records:
		if not _apply_spawn_record(record, true):
			_stats["malformed_snapshots"] = int(_stats.get("malformed_snapshots", 0)) + 1
	_stats["hellos_accepted"] = int(_stats.get("hellos_accepted", 0)) + 1
	_set_status(Status.ACTIVE, "Active as network_id=%d name='%s'" % [local_network_id, local_display_name])
	NetworkLog.info("CLIENT", "Registered local_peer_id=%d network_id=%d name='%s' players=%d" % [local_peer_id, local_network_id, local_display_name, get_connected_player_count()])
	hello_response_received.emit(true, "", local_network_id)
	players_changed.emit()


func handle_player_spawned(payload: Variant) -> void:
	if status != Status.ACTIVE:
		return
	if not (payload is Dictionary):
		_stats["malformed_snapshots"] = int(_stats.get("malformed_snapshots", 0)) + 1
		return
	_apply_spawn_record(payload as Dictionary, false)


func handle_player_left(payload: Variant) -> void:
	if status != Status.ACTIVE:
		return
	if not (payload is Dictionary):
		_stats["malformed_snapshots"] = int(_stats.get("malformed_snapshots", 0)) + 1
		return
	var data := payload as Dictionary
	var peer_id := int(data.get("peer_id", 0))
	var network_id := int(data.get("network_id", 0))
	if network_id <= 0 and _peer_to_network.has(peer_id):
		network_id = int(_peer_to_network[peer_id])
	if network_id == local_network_id:
		return
	var player := _remote_players.get(network_id) as PlayerController
	if player == null:
		NetworkLog.debug("CLIENT", "Player left for unknown network_id=%d peer_id=%d" % [network_id, peer_id])
		_peer_to_network.erase(peer_id)
		_network_to_peer.erase(network_id)
		return
	var leaving_name := player.get_display_name()
	_remove_remote_player(network_id)
	_stats["players_left_received"] = int(_stats.get("players_left_received", 0)) + 1
	NetworkLog.info("CLIENT", "Remote player left network_id=%d peer_id=%d name='%s' remaining=%d" % [network_id, peer_id, leaving_name, get_remote_player_count()])
	players_changed.emit()


func handle_snapshot(payload: Variant) -> void:
	if status != Status.ACTIVE:
		return
	if not (payload is Dictionary):
		_stats["malformed_snapshots"] = int(_stats.get("malformed_snapshots", 0)) + 1
		return
	var data := payload as Dictionary
	var players_value: Variant = data.get("players", null)
	if not (players_value is Array):
		_stats["malformed_snapshots"] = int(_stats.get("malformed_snapshots", 0)) + 1
		return
	_stats["snapshots_received"] = int(_stats.get("snapshots_received", 0)) + 1
	_stats["last_snapshot_tick"] = int(data.get("tick", 0))
	for record_value: Variant in (players_value as Array):
		if not (record_value is Dictionary):
			_stats["malformed_snapshots"] = int(_stats.get("malformed_snapshots", 0)) + 1
			continue
		var record := record_value as Dictionary
		var state := PlayerReplicationState.from_dictionary(record)
		if state.network_id <= 0:
			_stats["malformed_snapshots"] = int(_stats.get("malformed_snapshots", 0)) + 1
			continue
		if state.network_id == local_network_id:
			if own_player != null and is_instance_valid(own_player):
				own_player.apply_network_correction(state, OWN_SNAP_THRESHOLD, OWN_CORRECTION_BLEND_SPEED)
				_stats["own_corrections"] = int(_stats.get("own_corrections", 0)) + 1
			continue
		var remote_player := _remote_players.get(state.network_id) as PlayerController
		if remote_player == null:
			_stats["snapshots_unknown_player"] = int(_stats.get("snapshots_unknown_player", 0)) + 1
			continue
		remote_player.apply_replication_state(state)
		_stats["remote_state_updates"] = int(_stats.get("remote_state_updates", 0)) + 1


func build_hello_payload() -> Dictionary:
	var tok := ""
	var gw := get_node_or_null("/root/AuthGateway")
	if gw != null and gw.is_authenticated():
		tok = str(gw.get("session_token"))
	return {
		"protocol_version": PROTOCOL_VERSION,
		"display_name": config.display_name,
		"session_token": tok,
		"client_version": str(Engine.get_version_info().get("string", "unknown")),
	}


func send_rate_hz() -> float:
	if config == null:
		return ClientConfig.DEFAULT_INPUT_SEND_RATE_HZ
	return config.input_send_rate_hz


func _process(_delta: float) -> void:
	var now_msec := Time.get_ticks_msec()
	if status == Status.CONNECTING and _connect_started_msec > 0 and now_msec - _connect_started_msec > CONNECT_TIMEOUT_MSEC:
		handle_connection_failed()
		if _last_error == "connection_failed":
			_last_error = "connection_timeout"
			_set_status(Status.FAILED, "Connection to %s:%d timed out" % [config.server_address, config.port])
			NetworkLog.warn("CLIENT", "Connection timed out after %d ms" % CONNECT_TIMEOUT_MSEC)
		return
	if status == Status.HANDSHAKING and _connected_at_msec > 0 and now_msec - _connected_at_msec > HANDSHAKE_TIMEOUT_MSEC:
		_stats["handshake_rejections"] = int(_stats.get("handshake_rejections", 0)) + 1
		_fail_handshake("handshake_timeout")


func _fail_handshake(reason: String) -> void:
	_last_error = reason
	_cleanup_transport_and_players()
	_set_status(Status.FAILED, "Handshake rejected or failed: " + reason)
	NetworkLog.warn("CLIENT", "Handshake failed reason=%s" % reason)
	hello_response_received.emit(false, reason, 0)


func _spawn_own_player(identity: PlayerIdentity, initial_record: Dictionary) -> bool:
	if own_player != null and is_instance_valid(own_player):
		spawner.despawn_player(own_player)
		own_player = null
	var initial_state := PlayerReplicationState.from_dictionary(initial_record)
	var spawn_xform := Transform3D(Basis.IDENTITY, initial_state.position)
	own_player = spawner.spawn_player(remote_players_root, identity, PlayerController.AuthorityMode.LOCAL_PREDICTION, spawn_xform)
	if own_player == null:
		return false
	own_player.apply_network_correction(initial_state, 0.0, OWN_CORRECTION_BLEND_SPEED)
	own_player.set_device_input_enabled(true)
	_stats["own_player_spawned"] = 1
	return true


func _apply_spawn_record(record: Dictionary, initial: bool) -> bool:
	var state := PlayerReplicationState.from_dictionary(record)
	var peer_id := int(record.get("peer_id", 0))
	if state.network_id <= 0 or peer_id <= 1:
		return false
	if peer_id == local_peer_id or state.network_id == local_network_id:
		if own_player != null and is_instance_valid(own_player):
			if initial:
				own_player.apply_network_correction(state, 0.0, OWN_CORRECTION_BLEND_SPEED)
			else:
				own_player.apply_network_correction(state, OWN_SNAP_THRESHOLD, OWN_CORRECTION_BLEND_SPEED)
		return true
	var existing := _remote_players.get(state.network_id) as PlayerController
	if existing != null and is_instance_valid(existing):
		if not initial:
			existing.apply_replication_state(state)
		return true
	var display_name := PlayerIdentity.sanitize_display_name(record.get("display_name", ""), peer_id)
	var remote_role := PlayerIdentity.sanitize_role(record.get("account_role", "player"))
	var identity := PlayerIdentity.new(peer_id, state.network_id, display_name, remote_role)
	var spawn_xform := Transform3D(Basis.IDENTITY, state.position)
	var remote_player := spawner.spawn_player(remote_players_root, identity, PlayerController.AuthorityMode.REMOTE_PRESENTATION, spawn_xform)
	if remote_player == null:
		return false
	remote_player.apply_replication_state(state)
	_remote_players[state.network_id] = remote_player
	_network_to_peer[state.network_id] = peer_id
	_peer_to_network[peer_id] = state.network_id
	_stats["spawns_received"] = int(_stats.get("spawns_received", 0)) + 1
	_stats["spawns_created"] = int(_stats.get("spawns_created", 0)) + 1
	NetworkLog.info("CLIENT", "Remote player spawned network_id=%d peer_id=%d name='%s' position=%s" % [state.network_id, peer_id, display_name, str(state.position)])
	remote_player_joined.emit(identity)
	players_changed.emit()
	return true


func _remove_remote_player(network_id: int) -> void:
	var player := _remote_players.get(network_id) as PlayerController
	var mapped_peer := -1
	if _network_to_peer.has(network_id):
		mapped_peer = int(_network_to_peer[network_id])
	_remote_players.erase(network_id)
	_network_to_peer.erase(network_id)
	if mapped_peer >= 0 and _peer_to_network.get(mapped_peer, -1) == network_id:
		_peer_to_network.erase(mapped_peer)
	if player != null:
		spawner.despawn_player(player)
	_stats["spawns_removed"] = int(_stats.get("spawns_removed", 0)) + 1
	remote_player_left.emit(mapped_peer, network_id)


func _cleanup_transport_and_players() -> void:
	if is_inside_tree() and multiplayer != null:
		var peer := multiplayer.multiplayer_peer
		if peer != null and not (peer is OfflineMultiplayerPeer):
			peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	for network_key: Variant in _remote_players.keys():
		var remote_player := _remote_players[network_key] as PlayerController
		if remote_player != null:
			spawner.despawn_player(remote_player)
	_remote_players.clear()
	_network_to_peer.clear()
	_peer_to_network.clear()
	if own_player != null:
		if is_instance_valid(own_player):
			spawner.despawn_player(own_player)
		own_player = null
	local_peer_id = 0
	local_network_id = 0
	local_display_name = ""
	_connect_started_msec = 0
	_connected_at_msec = 0


func _reset_stats() -> void:
	_stats = {
		"connection_attempts": 0,
		"connections_established": 0,
		"connect_failures": 0,
		"server_disconnects": 0,
		"client_disconnects": 0,
		"hellos_accepted": 0,
		"hellos_rejected": 0,
		"handshake_rejections": 0,
		"snapshots_received": 0,
		"malformed_snapshots": 0,
		"snapshots_unknown_player": 0,
		"spawns_received": 0,
		"spawns_created": 0,
		"spawns_removed": 0,
		"players_left_received": 0,
		"remote_state_updates": 0,
		"own_corrections": 0,
		"own_player_spawned": 0,
		"last_snapshot_tick": 0,
		"last_ack_seq": 0,
	}


func _set_status(new_status: Status, detail: String) -> void:
	status = new_status
	status_detail = detail
	status_changed.emit(int(status), detail)


func is_connection_active() -> bool:
	return status == Status.CONNECTING or status == Status.CONNECTED or status == Status.HANDSHAKING or status == Status.ACTIVE


func is_active() -> bool:
	return status == Status.ACTIVE


func is_remote_players_empty() -> bool:
	return _remote_players.is_empty()


func get_own_player() -> PlayerController:
	return own_player


func get_remote_player(network_id: int) -> PlayerController:
	return _remote_players.get(network_id, null) as PlayerController


func get_remote_player_by_peer_id(peer_id: int) -> PlayerController:
	if not _peer_to_network.has(peer_id):
		return null
	return get_remote_player(int(_peer_to_network[peer_id]))


func get_remote_players() -> Dictionary:
	return _remote_players.duplicate()


func get_remote_network_ids() -> Array[int]:
	var result: Array[int] = []
	for key: Variant in _remote_players.keys():
		result.append(int(key))
	result.sort()
	return result


func get_remote_peer_ids() -> Array[int]:
	var result: Array[int] = []
	for key: Variant in _peer_to_network.keys():
		result.append(int(key))
	result.sort()
	return result


func get_remote_player_count() -> int:
	return _remote_players.size()


func get_connected_player_count() -> int:
	var own_count := 1 if own_player != null and is_instance_valid(own_player) else 0
	return own_count + _remote_players.size()


func get_last_error() -> String:
	return _last_error


func get_stats() -> Dictionary:
	var copy := _stats.duplicate()
	copy["connected_players"] = get_connected_player_count()
	copy["remote_players"] = get_remote_player_count()
	return copy


func get_status_name() -> String:
	match status:
		Status.DISCONNECTED:
			return "disconnected"
		Status.CONNECTING:
			return "connecting"
		Status.CONNECTED:
			return "connected"
		Status.HANDSHAKING:
			return "handshaking"
		Status.ACTIVE:
			return "active"
		Status.FAILED:
			return "failed"
		Status.DISCONNECTED_BY_SERVER:
			return "disconnected_by_server"
	return "unknown"


func get_status_snapshot() -> Dictionary:
	return {
		"status": int(status),
		"status_name": get_status_name(),
		"detail": status_detail,
		"server_address": config.server_address if config != null else "",
		"port": config.port if config != null else 0,
		"local_peer_id": local_peer_id,
		"local_network_id": local_network_id,
		"local_display_name": local_display_name,
		"own_player_ready": own_player != null and is_instance_valid(own_player),
		"remote_player_count": _remote_players.size(),
		"connected_player_count": get_connected_player_count(),
		"remote_network_ids": get_remote_network_ids(),
		"remote_peer_ids": get_remote_peer_ids(),
		"last_error": _last_error,
		"stats": get_stats(),
	}


func get_status_text() -> String:
	return "status=%s detail=%s peer=%d network_id=%d players=%d remotes=%d" % [get_status_name(), status_detail, local_peer_id, local_network_id, get_connected_player_count(), _remote_players.size()]
