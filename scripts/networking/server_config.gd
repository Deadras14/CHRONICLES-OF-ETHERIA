class_name ServerConfig
extends RefCounted

const DEFAULT_PORT: int = 7777
const DEFAULT_MAX_PLAYERS: int = 8
const DEFAULT_BIND_ADDRESS: String = "127.0.0.1"
const DEFAULT_SNAPSHOT_RATE_HZ: float = 20.0
const DEFAULT_INPUT_RATE_LIMIT: int = 60
const DEFAULT_HANDSHAKE_TIMEOUT_SECONDS: float = 5.0

const MIN_PORT: int = 1
const MAX_PORT: int = 65535
const MIN_MAX_PLAYERS: int = 1
const MAX_MAX_PLAYERS: int = 4095
const MIN_SNAPSHOT_RATE_HZ: float = 1.0
const MAX_SNAPSHOT_RATE_HZ: float = 60.0
const MIN_INPUT_RATE_LIMIT: int = 5
const MAX_INPUT_RATE_LIMIT: int = 240
const MIN_HANDSHAKE_TIMEOUT_SECONDS: float = 0.5
const MAX_HANDSHAKE_TIMEOUT_SECONDS: float = 60.0

var port: int = DEFAULT_PORT
var max_players: int = DEFAULT_MAX_PLAYERS
var bind_address: String = DEFAULT_BIND_ADDRESS
var debug_logging: bool = false
var snapshot_rate_hz: float = DEFAULT_SNAPSHOT_RATE_HZ
var input_rate_limit_per_second: int = DEFAULT_INPUT_RATE_LIMIT
var handshake_timeout_seconds: float = DEFAULT_HANDSHAKE_TIMEOUT_SECONDS
var run_seconds: float = 0.0
var parse_error: String = ""


static func from_process(user_args: PackedStringArray = PackedStringArray()) -> ServerConfig:
	var effective_args := user_args
	if effective_args.is_empty():
		effective_args = OS.get_cmdline_user_args()
	var environment := {
		"ETHERIA_SERVER_PORT": OS.get_environment("ETHERIA_SERVER_PORT"),
		"ETHERIA_SERVER_MAX_PLAYERS": OS.get_environment("ETHERIA_SERVER_MAX_PLAYERS"),
		"ETHERIA_SERVER_BIND_ADDRESS": OS.get_environment("ETHERIA_SERVER_BIND_ADDRESS"),
		"ETHERIA_SERVER_DEBUG": OS.get_environment("ETHERIA_SERVER_DEBUG"),
		"ETHERIA_SERVER_SNAPSHOT_RATE": OS.get_environment("ETHERIA_SERVER_SNAPSHOT_RATE"),
		"ETHERIA_SERVER_INPUT_RATE_LIMIT": OS.get_environment("ETHERIA_SERVER_INPUT_RATE_LIMIT"),
		"ETHERIA_SERVER_RUN_SECONDS": OS.get_environment("ETHERIA_SERVER_RUN_SECONDS"),
	}
	return from_sources(effective_args, environment)


static func from_sources(user_args: PackedStringArray = PackedStringArray(), environment: Dictionary = {}) -> ServerConfig:
	var config := ServerConfig.new()
	config._apply_environment(environment)
	config._apply_args(user_args)
	return config


func is_valid() -> bool:
	return validate() == ""


func validate() -> String:
	if not parse_error.is_empty():
		return parse_error
	if port < MIN_PORT or port > MAX_PORT:
		return "port must be between %d and %d" % [MIN_PORT, MAX_PORT]
	if max_players < MIN_MAX_PLAYERS or max_players > MAX_MAX_PLAYERS:
		return "max_players must be between %d and %d" % [MIN_MAX_PLAYERS, MAX_MAX_PLAYERS]
	if bind_address.is_empty() or bind_address.contains(" ") or bind_address.contains("\t"):
		return "bind_address must be a non-empty address without whitespace"
	if not is_finite(snapshot_rate_hz) or snapshot_rate_hz < MIN_SNAPSHOT_RATE_HZ or snapshot_rate_hz > MAX_SNAPSHOT_RATE_HZ:
		return "snapshot_rate_hz must be between %.1f and %.1f" % [MIN_SNAPSHOT_RATE_HZ, MAX_SNAPSHOT_RATE_HZ]
	if input_rate_limit_per_second < MIN_INPUT_RATE_LIMIT or input_rate_limit_per_second > MAX_INPUT_RATE_LIMIT:
		return "input_rate_limit_per_second must be between %d and %d" % [MIN_INPUT_RATE_LIMIT, MAX_INPUT_RATE_LIMIT]
	if not is_finite(handshake_timeout_seconds) or handshake_timeout_seconds < MIN_HANDSHAKE_TIMEOUT_SECONDS or handshake_timeout_seconds > MAX_HANDSHAKE_TIMEOUT_SECONDS:
		return "handshake_timeout_seconds must be between %.1f and %.1f" % [MIN_HANDSHAKE_TIMEOUT_SECONDS, MAX_HANDSHAKE_TIMEOUT_SECONDS]
	if not is_finite(run_seconds) or run_seconds < 0.0:
		return "run_seconds must be zero or positive"
	return ""


func to_dictionary() -> Dictionary:
	return {
		"port": port,
		"max_players": max_players,
		"bind_address": bind_address,
		"debug_logging": debug_logging,
		"snapshot_rate_hz": snapshot_rate_hz,
		"input_rate_limit_per_second": input_rate_limit_per_second,
		"handshake_timeout_seconds": handshake_timeout_seconds,
		"run_seconds": run_seconds,
	}


func describe() -> String:
	return "bind=%s port=%d max_players=%d snapshot_rate=%.1fHz debug=%s" % [bind_address, port, max_players, snapshot_rate_hz, str(debug_logging)]


func _apply_environment(environment: Dictionary) -> void:
	if _has_value(environment, "ETHERIA_SERVER_PORT"):
		var raw_port := str(environment["ETHERIA_SERVER_PORT"]).strip_edges()
		var parsed_port: Variant = _parse_int(raw_port)
		if parsed_port == null:
			_set_parse_error("ETHERIA_SERVER_PORT", raw_port)
		else:
			port = parsed_port
	if _has_value(environment, "ETHERIA_SERVER_MAX_PLAYERS"):
		var raw_max := str(environment["ETHERIA_SERVER_MAX_PLAYERS"]).strip_edges()
		var parsed_max: Variant = _parse_int(raw_max)
		if parsed_max == null:
			_set_parse_error("ETHERIA_SERVER_MAX_PLAYERS", raw_max)
		else:
			max_players = parsed_max
	if _has_value(environment, "ETHERIA_SERVER_BIND_ADDRESS"):
		bind_address = str(environment["ETHERIA_SERVER_BIND_ADDRESS"]).strip_edges()
	if _has_value(environment, "ETHERIA_SERVER_DEBUG"):
		debug_logging = _parse_bool(str(environment["ETHERIA_SERVER_DEBUG"]))
	if _has_value(environment, "ETHERIA_SERVER_SNAPSHOT_RATE"):
		var raw_rate := str(environment["ETHERIA_SERVER_SNAPSHOT_RATE"]).strip_edges()
		var parsed_rate: Variant = _parse_float(raw_rate)
		if parsed_rate == null:
			_set_parse_error("ETHERIA_SERVER_SNAPSHOT_RATE", raw_rate)
		else:
			snapshot_rate_hz = parsed_rate
	if _has_value(environment, "ETHERIA_SERVER_INPUT_RATE_LIMIT"):
		var raw_limit := str(environment["ETHERIA_SERVER_INPUT_RATE_LIMIT"]).strip_edges()
		var parsed_limit: Variant = _parse_int(raw_limit)
		if parsed_limit == null:
			_set_parse_error("ETHERIA_SERVER_INPUT_RATE_LIMIT", raw_limit)
		else:
			input_rate_limit_per_second = parsed_limit
	if _has_value(environment, "ETHERIA_SERVER_RUN_SECONDS"):
		var raw_run := str(environment["ETHERIA_SERVER_RUN_SECONDS"]).strip_edges()
		var parsed_run: Variant = _parse_float(raw_run)
		if parsed_run == null:
			_set_parse_error("ETHERIA_SERVER_RUN_SECONDS", raw_run)
		else:
			run_seconds = parsed_run


func _apply_args(user_args: PackedStringArray) -> void:
	var index := 0
	while index < user_args.size():
		var raw_arg: String = user_args[index]
		var option := raw_arg
		var inline_value := ""
		var has_inline := false
		if raw_arg.begins_with("--") and raw_arg.contains("="):
			var split_index := raw_arg.find("=")
			option = raw_arg.substr(0, split_index)
			inline_value = raw_arg.substr(split_index + 1)
			has_inline = true
		var consumed := true
		match option:
			"--port":
				var value: Array = _take_value(user_args, index, inline_value, has_inline, option)
				if value[0] == "":
					_set_parse_error(option, "missing value")
				else:
					var parsed_port: Variant = _parse_int(value[0])
					if parsed_port == null:
						_set_parse_error(option, value[0])
					else:
						port = parsed_port
						index += value[1]
			"--max-players":
				var value: Array = _take_value(user_args, index, inline_value, has_inline, option)
				if value[0] == "":
					_set_parse_error(option, "missing value")
				else:
					var parsed_max: Variant = _parse_int(value[0])
					if parsed_max == null:
						_set_parse_error(option, value[0])
					else:
						max_players = parsed_max
						index += value[1]
			"--bind-address":
				var value: Array = _take_value(user_args, index, inline_value, has_inline, option)
				if value[0] == "":
					_set_parse_error(option, "missing value")
				else:
					bind_address = value[0]
					index += value[1]
			"--snapshot-rate":
				var value: Array = _take_value(user_args, index, inline_value, has_inline, option)
				if value[0] == "":
					_set_parse_error(option, "missing value")
				else:
					var parsed_rate: Variant = _parse_float(value[0])
					if parsed_rate == null:
						_set_parse_error(option, value[0])
					else:
						snapshot_rate_hz = parsed_rate
						index += value[1]
			"--input-rate-limit":
				var value: Array = _take_value(user_args, index, inline_value, has_inline, option)
				if value[0] == "":
					_set_parse_error(option, "missing value")
				else:
					var parsed_limit: Variant = _parse_int(value[0])
					if parsed_limit == null:
						_set_parse_error(option, value[0])
					else:
						input_rate_limit_per_second = parsed_limit
						index += value[1]
			"--run-seconds":
				var value: Array = _take_value(user_args, index, inline_value, has_inline, option)
				if value[0] == "":
					_set_parse_error(option, "missing value")
				else:
					var parsed_run: Variant = _parse_float(value[0])
					if parsed_run == null:
						_set_parse_error(option, value[0])
					else:
						run_seconds = parsed_run
						index += value[1]
			"--debug", "--debug-logging":
				debug_logging = true if not has_inline else _parse_bool(inline_value)
			_:
				consumed = false
		if consumed:
			index += 1
		else:
			index += 1


func _take_value(user_args: PackedStringArray, index: int, inline_value: String, has_inline: bool, _option: String) -> Array:
	if has_inline:
		return [inline_value.strip_edges(), 0]
	if index + 1 >= user_args.size():
		return ["", 0]
	var next_arg: String = user_args[index + 1]
	if next_arg.begins_with("--"):
		return ["", 0]
	return [next_arg.strip_edges(), 1]


func _set_parse_error(source: String, value: String) -> void:
	if parse_error.is_empty():
		parse_error = "invalid %s value: '%s'" % [source, value]


func _has_value(environment: Dictionary, key: String) -> bool:
	return environment.has(key) and str(environment[key]).strip_edges() != ""


static func _parse_int(value: String) -> Variant:
	if value.is_empty() or not value.is_valid_int():
		return null
	return int(value)


static func _parse_float(value: String) -> Variant:
	if value.is_empty() or not value.is_valid_float():
		return null
	var parsed := float(value)
	if not is_finite(parsed):
		return null
	return parsed


static func _parse_bool(value: String) -> bool:
	var normalized := value.strip_edges().to_lower()
	return normalized in ["1", "true", "yes", "on", "debug"]
