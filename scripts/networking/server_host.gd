class_name ServerHost
extends Node

signal player_joined(identity: PlayerIdentity, initial_state: Dictionary)
signal player_left(identity: PlayerIdentity)
signal snapshot_ready(snapshot: Dictionary)
signal client_rejected(peer_id: int, reason: String)
signal peer_pending(peer_id: int)

const PROTOCOL_VERSION: String = "0.2"
const SPAWN_RING_RADIUS: float = 2.0
const SPAWN_RING_POINTS: int = 8
const INPUT_STALE_TIMEOUT_MSEC: int = 500
const WORLD_FALL_LIMIT: float = -10.0
const WORLD_HORIZONTAL_LIMIT: float = 100.0
const ENET_CHANNEL_COUNT: int = 3

var config: ServerConfig = ServerConfig.new()
var players_root: Node3D
var spawn_transform: Transform3D = Transform3D.IDENTITY
var spawner: PlayerSpawner = PlayerSpawner.new()
var registry: ConnectionRegistry = ConnectionRegistry.new()
var allocator: NetworkIdAllocator = NetworkIdAllocator.new()

var _running: bool = false
var _stopping: bool = false
var _tick: int = 0
var _snapshot_accumulator: float = 0.0
var _spawn_counter: int = 0
var _players: Dictionary = {}
var _latest_inputs: Dictionary = {}
var _last_sequences: Dictionary = {}
var _last_input_times: Dictionary = {}
var _rate_limiters: Dictionary = {}
var _pending_peers: Dictionary = {}
var _spawn_transforms: Dictionary = {}
var _stats: Dictionary = {}
var _verified_session_roles: Dictionary = {}
var _heartbeat_accum: float = 0.0
const HEARTBEAT_INTERVAL_SEC: float = 10.0


func setup(new_config: ServerConfig, new_players_root: Node3D, new_spawn_transform: Transform3D = Transform3D.IDENTITY) -> void:
	config = new_config
	players_root = new_players_root
	spawn_transform = new_spawn_transform


func start() -> Error:
	if _running:
		return ERR_ALREADY_IN_USE
	if config == null:
		return ERR_INVALID_PARAMETER
	var validation_error := config.validate()
	if not validation_error.is_empty():
		NetworkLog.error("SERVER", "Invalid server config: " + validation_error)
		return ERR_INVALID_PARAMETER
	if players_root == null or not is_instance_valid(players_root):
		NetworkLog.error("SERVER", "Server startup requires a valid players_root node")
		return ERR_INVALID_PARAMETER
	_ensure_multiplayer_available()
	if multiplayer == null:
		NetworkLog.error("SERVER", "Multiplayer API is not available")
		return ERR_UNAVAILABLE
	var peer := ENetMultiplayerPeer.new()
	if not config.bind_address.is_empty():
		peer.set_bind_ip(config.bind_address)
	var create_error := peer.create_server(config.port, config.max_players, ENET_CHANNEL_COUNT)
	if create_error != OK:
		NetworkLog.error("SERVER", "Failed to listen on %s:%d (error=%d)" % [config.bind_address, config.port, create_error])
		return create_error
	multiplayer.multiplayer_peer = peer
	_running = true
	_stopping = false
	_tick = 0
	_snapshot_accumulator = 0.0
	_spawn_counter = 0
	_clear_session_state()
	allocator.reset()
	_stats = {
		"inputs_accepted": 0,
		"inputs_rejected": 0,
		"inputs_rejected_rate_limit": 0,
		"inputs_rejected_invalid": 0,
		"inputs_rejected_unknown_peer": 0,
		"inputs_rejected_stale": 0,
		"snapshots_built": 0,
		"players_spawned": 0,
		"players_removed": 0,
		"handshake_timeouts": 0,
		"malformed_messages": 0,
	}
	NetworkLog.info("SERVER", "Listening on %s port=%d max_players=%d snapshot_rate=%.1fHz" % [config.bind_address, config.port, config.max_players, config.snapshot_rate_hz])
	_send_server_heartbeat()
	return OK


func stop() -> void:
	if not _running and _stopping:
		return
	_stopping = true
	_send_server_shutdown()
	var previous_players := registry.count()
	if multiplayer != null and multiplayer.has_multiplayer_peer():
		var peer := multiplayer.multiplayer_peer
		if peer != null and not (peer is OfflineMultiplayerPeer):
			peer.close()
	for identity: PlayerIdentity in registry.get_all():
		_remove_player_node(identity.peer_id)
	_clear_session_state()
	if multiplayer != null:
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_running = false
	_stopping = false
	NetworkLog.info("SERVER", "Stopped port=%d remaining_players=%d" % [config.port, previous_players])


func _send_server_heartbeat() -> void:
	if not is_inside_tree():
		return
	var sid := OS.get_environment("ETHERIA_SERVER_ID").strip_edges()
	if sid.is_empty():
		sid = "ph-asteria"
	var secret := OS.get_environment("ETHERIA_SERVER_SECRET").strip_edges()
	if secret.is_empty():
		secret = "etheria-dev-server-secret"
	var auth_url := OS.get_environment("ETHERIA_AUTH_URL").strip_edges()
	if auth_url.is_empty():
		auth_url = "https://127.0.0.1:8443"
	var host := config.bind_address if not config.bind_address.is_empty() and config.bind_address != "0.0.0.0" else "127.0.0.1"
	var http := HTTPRequest.new()
	if auth_url.begins_with("https://") and FileAccess.file_exists("res://config/dev_tls/cert.pem"):
		var cert := X509Certificate.new()
		if cert.load("res://config/dev_tls/cert.pem") == OK:
			http.set_tls_options(TLSOptions.client(cert))
	add_child(http)
	http.request_completed.connect(func(_r: int, _c: int, _h: PackedStringArray, _b: PackedByteArray) -> void: http.queue_free())
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"X-Server-Secret: %s" % secret,
	])
	var payload := JSON.stringify({
		"server_id": sid,
		"host": host,
		"port": config.port,
		"online_players": registry.count(),
		"max_capacity": config.max_players,
	})
	http.request("%s/api/servers/heartbeat" % auth_url, headers, HTTPClient.METHOD_POST, payload)


func _send_server_shutdown() -> void:
	if not is_inside_tree():
		return
	var sid := OS.get_environment("ETHERIA_SERVER_ID").strip_edges()
	if sid.is_empty():
		sid = "ph-asteria"
	var secret := OS.get_environment("ETHERIA_SERVER_SECRET").strip_edges()
	if secret.is_empty():
		secret = "etheria-dev-server-secret"
	var auth_url := OS.get_environment("ETHERIA_AUTH_URL").strip_edges()
	if auth_url.is_empty():
		auth_url = "https://127.0.0.1:8443"
	var http := HTTPRequest.new()
	if auth_url.begins_with("https://") and FileAccess.file_exists("res://config/dev_tls/cert.pem"):
		var cert := X509Certificate.new()
		if cert.load("res://config/dev_tls/cert.pem") == OK:
			http.set_tls_options(TLSOptions.client(cert))
	add_child(http)
	http.request_completed.connect(func(_r: int, _c: int, _h: PackedStringArray, _b: PackedByteArray) -> void: http.queue_free())
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"X-Server-Secret: %s" % secret,
	])
	http.request("%s/api/servers/shutdown" % auth_url, headers, HTTPClient.METHOD_POST, JSON.stringify({"server_id": sid}))


func handle_peer_connected(peer_id: int) -> void:
	if not _running or _stopping or peer_id <= 1:
		return
	if _pending_peers.has(peer_id) or registry.has_peer(peer_id):
		NetworkLog.warn("SERVER", "Ignoring duplicate peer connection peer=%d" % peer_id)
		return
	_pending_peers[peer_id] = Time.get_ticks_msec()
	NetworkLog.debug("SERVER", "Peer connected, awaiting hello peer=%d" % peer_id)
	peer_pending.emit(peer_id)


func handle_peer_disconnected(peer_id: int) -> void:
	if _stopping:
		return
	if _pending_peers.has(peer_id):
		_pending_peers.erase(peer_id)
		NetworkLog.debug("SERVER", "Pending peer disconnected peer=%d" % peer_id)
		return
	var identity := registry.remove_by_peer(peer_id)
	if identity == null:
		return
	_remove_player_node(peer_id)
	_latest_inputs.erase(peer_id)
	_last_sequences.erase(peer_id)
	_last_input_times.erase(peer_id)
	_rate_limiters.erase(peer_id)
	_spawn_transforms.erase(peer_id)
	_stats["players_removed"] = int(_stats.get("players_removed", 0)) + 1
	NetworkLog.info("SERVER", "Player left peer=%d network_id=%d name='%s' remaining=%d" % [identity.peer_id, identity.network_id, identity.display_name, registry.count()])
	player_left.emit(identity)


func register_verified_session_role(session_token: String, role: String) -> void:
	var tok := session_token.strip_edges()
	if not tok.is_empty():
		_verified_session_roles[tok] = PlayerIdentity.sanitize_role(role)


func handle_hello(peer_id: int, payload: Variant) -> void:
	if not _running or _stopping:
		return
	if not _pending_peers.has(peer_id):
		NetworkLog.warn("SERVER", "Hello from unknown or already spawned peer=%d ignored" % peer_id)
		return
	if not (payload is Dictionary):
		_reject_client(peer_id, "invalid_hello")
		return
	var data := payload as Dictionary
	var protocol_version := str(data.get("protocol_version", ""))
	if protocol_version != PROTOCOL_VERSION:
		_reject_client(peer_id, "protocol_version_mismatch")
		return
	# Never trust any client-supplied role; resolve strictly from server-verified session cache
	var sess_tok := str(data.get("session_token", "")).strip_edges()
	var auth_role := "player"
	if not sess_tok.is_empty() and _verified_session_roles.has(sess_tok):
		auth_role = str(_verified_session_roles[sess_tok])
	var network_id := allocator.allocate()
	var identity := PlayerIdentity.create(peer_id, network_id, data.get("display_name", ""), auth_role)
	if not registry.add(identity):
		_reject_client(peer_id, "identity_conflict")
		return
	var player_spawn := _next_spawn_transform()
	var player := spawner.spawn_player(players_root, identity, PlayerController.AuthorityMode.SERVER_SIMULATION, player_spawn)
	if player == null:
		registry.remove_by_peer(peer_id)
		_reject_client(peer_id, "spawn_failed")
		return
	_pending_peers.erase(peer_id)
	_players[peer_id] = player
	_latest_inputs[peer_id] = PlayerInputState.new()
	_last_sequences[peer_id] = 0
	_last_input_times[peer_id] = Time.get_ticks_msec()
	_rate_limiters[peer_id] = InputRateLimiter.new(config.input_rate_limit_per_second)
	_spawn_transforms[peer_id] = player_spawn
	_spawn_counter += 1
	_stats["players_spawned"] = int(_stats.get("players_spawned", 0)) + 1
	var initial_state := build_player_state(identity)
	NetworkLog.info("SERVER", "Player spawned peer=%d network_id=%d name='%s' position=%s players=%d" % [identity.peer_id, identity.network_id, identity.display_name, str(player.global_position), registry.count()])
	player_joined.emit(identity, initial_state)


func handle_input(peer_id: int, payload: Variant) -> void:
	if not _running or _stopping:
		return
	if not registry.has_peer(peer_id):
		_stats["inputs_rejected"] = int(_stats.get("inputs_rejected", 0)) + 1
		_stats["inputs_rejected_unknown_peer"] = int(_stats.get("inputs_rejected_unknown_peer", 0)) + 1
		return
	var limiter := _rate_limiters.get(peer_id) as InputRateLimiter
	if limiter != null and not limiter.allow(Time.get_ticks_msec()):
		_stats["inputs_rejected"] = int(_stats.get("inputs_rejected", 0)) + 1
		_stats["inputs_rejected_rate_limit"] = int(_stats.get("inputs_rejected_rate_limit", 0)) + 1
		NetworkLog.debug("SERVER", "Input rate-limited peer=%d" % peer_id)
		return
	var last_sequence := int(_last_sequences.get(peer_id, 0))
	var result := PlayerInputValidator.validate(payload, last_sequence)
	if not bool(result.get("valid", false)):
		_stats["inputs_rejected"] = int(_stats.get("inputs_rejected", 0)) + 1
		_stats["inputs_rejected_invalid"] = int(_stats.get("inputs_rejected_invalid", 0)) + 1
		var error_code := str(result.get("error", "unknown"))
		if error_code == "stale_sequence":
			_stats["inputs_rejected_stale"] = int(_stats.get("inputs_rejected_stale", 0)) + 1
		NetworkLog.debug("SERVER", "Rejected input peer=%d reason=%s" % [peer_id, error_code])
		return
	var state := result.get("state") as PlayerInputState
	var sequence := int(result.get("sequence", 0))
	_latest_inputs[peer_id] = state
	_last_sequences[peer_id] = sequence
	_last_input_times[peer_id] = Time.get_ticks_msec()
	_stats["inputs_accepted"] = int(_stats.get("inputs_accepted", 0)) + 1


func handle_client_bye(peer_id: int, reason: Variant) -> void:
	if not _running:
		return
	NetworkLog.debug("SERVER", "Client bye peer=%d reason=%s" % [peer_id, str(reason)])


func _physics_process(delta: float) -> void:
	if not _running or _stopping:
		return
	var now_msec := Time.get_ticks_msec()
	_expire_pending_peers(now_msec)
	_tick += 1
	for identity: PlayerIdentity in registry.get_all():
		_simulate_player_tick(identity.peer_id, now_msec)
	_snapshot_accumulator += delta
	var snapshot_interval := 1.0 / config.snapshot_rate_hz
	if _snapshot_accumulator >= snapshot_interval:
		_snapshot_accumulator = maxf(_snapshot_accumulator - snapshot_interval, 0.0)
		_emit_snapshot()
	_heartbeat_accum += delta
	if _heartbeat_accum >= HEARTBEAT_INTERVAL_SEC:
		_heartbeat_accum = 0.0
		_send_server_heartbeat()


func _expire_pending_peers(now_msec: int) -> void:
	var timeout_msec := int(config.handshake_timeout_seconds * 1000.0)
	var expired: Array[int] = []
	for peer_key: Variant in _pending_peers.keys():
		var peer_id := int(peer_key)
		if now_msec - int(_pending_peers[peer_key]) > timeout_msec:
			expired.append(peer_id)
	for peer_id: int in expired:
		_pending_peers.erase(peer_id)
		_stats["handshake_timeouts"] = int(_stats.get("handshake_timeouts", 0)) + 1
		_reject_client(peer_id, "handshake_timeout")


func _simulate_player_tick(peer_id: int, now_msec: int) -> void:
	var player := _players.get(peer_id) as PlayerController
	if player == null or not is_instance_valid(player):
		return
	var command := _latest_inputs.get(peer_id) as PlayerInputState
	if command != null:
		var last_input_time := int(_last_input_times.get(peer_id, now_msec))
		if now_msec - last_input_time > INPUT_STALE_TIMEOUT_MSEC:
			command.move = Vector2.ZERO
			command.sprint = false
			command.jump = false
		var tick_command := command.duplicate_state()
		command.jump = false
		player.set_server_input(tick_command)
	else:
		player.clear_server_input()
	if player.global_position.y < WORLD_FALL_LIMIT or absf(player.global_position.x) > WORLD_HORIZONTAL_LIMIT or absf(player.global_position.z) > WORLD_HORIZONTAL_LIMIT:
		var reset_transform: Transform3D = _spawn_transforms.get(peer_id, spawn_transform)
		player.global_position = reset_transform.origin
		player.velocity = Vector3.ZERO
		NetworkLog.warn("SERVER", "Reset out-of-bounds player peer=%d" % peer_id)


func _emit_snapshot() -> void:
	var players_payload: Array = []
	for identity: PlayerIdentity in registry.get_all():
		var player := _players.get(identity.peer_id) as PlayerController
		if player == null or not is_instance_valid(player):
			continue
		var record := build_player_state(identity)
		record["last_ack_seq"] = int(_last_sequences.get(identity.peer_id, 0))
		players_payload.append(record)
	var snapshot := {
		"tick": _tick,
		"players": players_payload,
	}
	_stats["snapshots_built"] = int(_stats.get("snapshots_built", 0)) + 1
	snapshot_ready.emit(snapshot)


func build_player_state(identity: PlayerIdentity) -> Dictionary:
	var player := _players.get(identity.peer_id) as PlayerController
	if player == null or not is_instance_valid(player):
		return {}
	var state := player.get_replication_state().to_dictionary()
	state["peer_id"] = identity.peer_id
	state["display_name"] = identity.display_name
	state["account_role"] = identity.account_role
	return state


func get_spawn_states() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for identity: PlayerIdentity in registry.get_all():
		var state := build_player_state(identity)
		if not state.is_empty():
			result.append(state)
	return result


func get_spawned_peer_ids() -> Array[int]:
	return registry.get_peer_ids()


func get_player(peer_id: int) -> PlayerController:
	return _players.get(peer_id, null) as PlayerController


func get_player_count() -> int:
	return registry.count()


func get_pending_count() -> int:
	return _pending_peers.size()


func get_tick() -> int:
	return _tick


func is_running() -> bool:
	return _running


func get_stats() -> Dictionary:
	var copy := _stats.duplicate()
	copy["players_connected"] = registry.count()
	copy["pending_connections"] = _pending_peers.size()
	copy["tick"] = _tick
	return copy


func get_status_snapshot() -> Dictionary:
	return {
		"running": _running,
		"bind_address": config.bind_address,
		"port": config.port,
		"max_players": config.max_players,
		"players_connected": registry.count(),
		"pending_connections": _pending_peers.size(),
		"tick": _tick,
		"stats": get_stats(),
	}


func _reject_client(peer_id: int, reason: String) -> void:
	_pending_peers.erase(peer_id)
	NetworkLog.warn("SERVER", "Rejecting peer=%d reason=%s" % [peer_id, reason])
	client_rejected.emit(peer_id, reason)


func _next_spawn_transform() -> Transform3D:
	var offset_local := Vector3.ZERO
	if _spawn_counter > 0:
		var ring_index := _spawn_counter - 1
		var slot := ring_index % SPAWN_RING_POINTS
		var ring := float(ring_index) / SPAWN_RING_POINTS
		var angle := (float(slot) * TAU / float(SPAWN_RING_POINTS)) + (TAU / 16.0)
		var radius := SPAWN_RING_RADIUS + float(ring) * 1.5
		offset_local = Vector3(cos(angle) * radius, 0.0, sin(angle) * radius)
	var world_position := spawn_transform.origin + spawn_transform.basis * offset_local
	return Transform3D(spawn_transform.basis, world_position)


func _remove_player_node(peer_id: int) -> void:
	var player := _players.get(peer_id) as PlayerController
	_players.erase(peer_id)
	if player != null:
		spawner.despawn_player(player)


func _clear_session_state() -> void:
	_players.clear()
	_latest_inputs.clear()
	_last_sequences.clear()
	_last_input_times.clear()
	_rate_limiters.clear()
	_pending_peers.clear()
	_spawn_transforms.clear()
	registry.clear()


func _ensure_multiplayer_available() -> void:
	if not is_inside_tree():
		return
	if multiplayer == null:
		get_tree().process_frame.connect(_ensure_multiplayer_available, CONNECT_ONE_SHOT)
