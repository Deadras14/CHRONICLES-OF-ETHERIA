class_name ServerApplication
extends Node3D

signal server_ready(config: ServerConfig)
signal shutdown_requested(reason: String)
signal shutdown_completed(reason: String)

const PLAYER_SPAWN_PATH := "World/PlayerSpawn"
const STATUS_LOG_INTERVAL_SECONDS: float = 5.0

var config: ServerConfig = ServerConfig.new()
var _manager: Variant
var _world: Node3D
var _spawn_transform: Transform3D = Transform3D.IDENTITY
var _run_seconds: float = 0.0
var _elapsed_seconds: float = 0.0
var _status_log_accumulator: float = 0.0
var _started: bool = false
var _shutting_down: bool = false
var _shutdown_reason: String = ""
var _max_players_observed: int = 0


func _ready() -> void:
	_manager = get_node_or_null("/root/NetworkManager")
	if _manager == null:
		NetworkLog.error("SERVER", "NetworkManager autoload is unavailable")
		get_tree().quit(1)
		return
	_connect_manager_signals()
	config = ServerConfig.from_process()
	NetworkLog.configure(config.debug_logging)
	var validation_error := config.validate()
	if not validation_error.is_empty():
		NetworkLog.error("SERVER", "Configuration invalid: " + validation_error)
		get_tree().quit(1)
		return
	_world = get_node_or_null("World") as Node3D
	if _world == null:
		NetworkLog.error("SERVER", "Dedicated server scene requires a World node")
		get_tree().quit(1)
		return
	var spawn_marker := get_node_or_null(PLAYER_SPAWN_PATH) as Marker3D
	if spawn_marker != null:
		_spawn_transform = spawn_marker.global_transform
	_run_seconds = config.run_seconds
	var start_error: int = _manager.start_server(config, _world, _spawn_transform)
	if start_error != OK:
		NetworkLog.error("SERVER", "Dedicated server failed to start (error=%d)" % start_error)
		get_tree().quit(1)
		return
	_started = true
	_shutting_down = false
	get_tree().auto_accept_quit = false
	NetworkLog.info("SERVER", "Dedicated server ready: %s run_seconds=%.1f" % [config.describe(), _run_seconds])
	server_ready.emit(config)


func _process(delta: float) -> void:
	if not _started or _shutting_down:
		return
	_elapsed_seconds += delta
	_status_log_accumulator += delta
	if _manager != null:
		var status: Dictionary = _manager.get_server_status()
		var connected_now := int(status.get("players_connected", 0))
		if connected_now > _max_players_observed:
			_max_players_observed = connected_now
	if _status_log_accumulator >= STATUS_LOG_INTERVAL_SECONDS:
		_status_log_accumulator = fmod(_status_log_accumulator, STATUS_LOG_INTERVAL_SECONDS)
		if _manager != null:
			NetworkLog.info("SERVER", "Status " + str(_manager.get_status_text()))
	if _run_seconds > 0.0 and _elapsed_seconds >= _run_seconds:
		request_shutdown("run_seconds_completed")


func request_shutdown(reason: String = "shutdown_requested") -> void:
	if _shutting_down:
		return
	_shutting_down = true
	_shutdown_reason = reason
	NetworkLog.info("SERVER", "Shutdown requested reason=%s" % reason)
	shutdown_requested.emit(reason)
	if _manager != null:
		_manager.stop_server(reason)
	_log_shutdown_summary()
	shutdown_completed.emit(reason)
	if is_inside_tree():
		get_tree().quit(0)


func get_status_snapshot() -> Dictionary:
	if _manager == null:
		return {}
	var snapshot: Dictionary = _manager.get_status_snapshot()
	snapshot["started"] = _started
	snapshot["shutting_down"] = _shutting_down
	snapshot["elapsed_seconds"] = _elapsed_seconds
	snapshot["max_players_observed"] = _max_players_observed
	return snapshot


func get_config() -> ServerConfig:
	return config


func get_world() -> Node3D:
	return _world


func get_spawn_transform() -> Transform3D:
	return _spawn_transform


func get_shutdown_reason() -> String:
	return _shutdown_reason


func is_started() -> bool:
	return _started


func is_shutting_down() -> bool:
	return _shutting_down


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _started and not _shutting_down:
		request_shutdown("window_close")


func _connect_manager_signals() -> void:
	if _manager == null:
		return
	if _manager.has_signal("server_stopped") and not _manager.is_connected("server_stopped", _on_manager_server_stopped):
		_manager.connect("server_stopped", _on_manager_server_stopped)


func _on_manager_server_stopped(snapshot: Dictionary) -> void:
	NetworkLog.info("SERVER", "Manager reported server stopped players_last=%d" % int(snapshot.get("players_connected", 0)))


func _log_shutdown_summary() -> void:
	if _manager == null:
		return
	var host: ServerHost = _manager.get("server_host") as ServerHost
	var connected_now := 0
	if host != null:
		connected_now = host.get_player_count()
	var stats: Dictionary = {}
	if host != null:
		stats = host.get_stats()
	NetworkLog.info("SERVER", "Shutdown summary reason=%s players_remaining=%d max_players_observed=%d inputs_accepted=%d inputs_rejected=%d snapshots_built=%d tick=%d" % [_shutdown_reason, connected_now, _max_players_observed, int(stats.get("inputs_accepted", 0)), int(stats.get("inputs_rejected", 0)), int(stats.get("snapshots_built", 0)), int(stats.get("tick", 0))])
