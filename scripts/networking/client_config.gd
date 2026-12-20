class_name ClientConfig
extends RefCounted

const DEFAULT_SERVER_ADDRESS: String = "127.0.0.1"
const DEFAULT_PORT: int = 7777
const DEFAULT_DISPLAY_NAME: String = "Wanderer"
const DEFAULT_INPUT_SEND_RATE_HZ: float = 30.0

const MIN_PORT: int = 1
const MAX_PORT: int = 65535
const MIN_INPUT_SEND_RATE_HZ: float = 5.0
const MAX_INPUT_SEND_RATE_HZ: float = 120.0
const MAX_SERVER_ADDRESS_LENGTH: int = 255

var server_address: String = DEFAULT_SERVER_ADDRESS
var port: int = DEFAULT_PORT
var display_name: String = DEFAULT_DISPLAY_NAME
var debug_logging: bool = false
var input_send_rate_hz: float = DEFAULT_INPUT_SEND_RATE_HZ
var parse_error: String = ""


static func should_auto_connect(user_args: PackedStringArray = PackedStringArray(), environment: Dictionary = {}) -> bool:
	if environment.has("ETHERIA_SERVER_ADDRESS") and str(environment["ETHERIA_SERVER_ADDRESS"]).strip_edges() != "":
		return true
	if environment.has("ETHERIA_CONNECT") and _parse_bool(str(environment["ETHERIA_CONNECT"])):
		return true
	for arg: String in user_args:
		if arg == "--server" or arg.begins_with("--server="):
			return true
	return false


static func should_auto_connect_from_process() -> bool:
	var environment := {
		"ETHERIA_SERVER_ADDRESS": OS.get_environment("ETHERIA_SERVER_ADDRESS"),
		"ETHERIA_CONNECT": OS.get_environment("ETHERIA_CONNECT"),
	}
	return should_auto_connect(OS.get_cmdline_user_args(), environment)


static func from_process(user_args: PackedStringArray = PackedStringArray()) -> ClientConfig:
	var effective_args := user_args
	if effective_args.is_empty():
		effective_args = OS.get_cmdline_user_args()
	var environment := {
		"ETHERIA_SERVER_ADDRESS": OS.get_environment("ETHERIA_SERVER_ADDRESS"),
		"ETHERIA_SERVER_PORT": OS.get_environment("ETHERIA_SERVER_PORT"),
		"ETHERIA_PLAYER_NAME": OS.get_environment("ETHERIA_PLAYER_NAME"),
		"ETHERIA_CLIENT_DEBUG": OS.get_environment("ETHERIA_CLIENT_DEBUG"),
		"ETHERIA_CLIENT_INPUT_RATE": OS.get_environment("ETHERIA_CLIENT_INPUT_RATE"),
	}
	return from_sources(effective_args, environment)


static func from_sources(user_args: PackedStringArray = PackedStringArray(), environment: Dictionary = {}) -> ClientConfig:
	var config := ClientConfig.new()
	config._apply_environment(environment)
	config._apply_args(user_args)
	return config


func is_valid() -> bool:
	return validate() == ""


func validate() -> String:
	if not parse_error.is_empty():
		return parse_error
	if server_address.is_empty() or server_address.length() > MAX_SERVER_ADDRESS_LENGTH:
		return "server_address must be 1..%d characters" % MAX_SERVER_ADDRESS_LENGTH
	if server_address.contains(" ") or server_address.contains("\t") or server_address.contains("\n"):
		return "server_address must not contain whitespace"
	if port < MIN_PORT or port > MAX_PORT:
		return "port must be between %d and %d" % [MIN_PORT, MAX_PORT]
	if display_name.strip_edges().is_empty():
		return "display_name must not be empty"
	if not is_finite(input_send_rate_hz) or input_send_rate_hz < MIN_INPUT_SEND_RATE_HZ or input_send_rate_hz > MAX_INPUT_SEND_RATE_HZ:
		return "input_send_rate_hz must be between %.1f and %.1f" % [MIN_INPUT_SEND_RATE_HZ, MAX_INPUT_SEND_RATE_HZ]
	return ""


func to_dictionary() -> Dictionary:
	return {
		"server_address": server_address,
		"port": port,
		"display_name": display_name,
		"debug_logging": debug_logging,
		"input_send_rate_hz": input_send_rate_hz,
	}


func describe() -> String:
	return "address=%s port=%d name=%s input_rate=%.1fHz debug=%s" % [server_address, port, display_name, input_send_rate_hz, str(debug_logging)]


func _apply_environment(environment: Dictionary) -> void:
	if _has_value(environment, "ETHERIA_SERVER_ADDRESS"):
		server_address = str(environment["ETHERIA_SERVER_ADDRESS"]).strip_edges()
	if _has_value(environment, "ETHERIA_SERVER_PORT"):
		var raw_port := str(environment["ETHERIA_SERVER_PORT"]).strip_edges()
		var parsed_port: Variant = _parse_int(raw_port)
		if parsed_port == null:
			_set_parse_error("ETHERIA_SERVER_PORT", raw_port)
		else:
			port = parsed_port
	if _has_value(environment, "ETHERIA_PLAYER_NAME"):
		display_name = str(environment["ETHERIA_PLAYER_NAME"]).strip_edges()
	if _has_value(environment, "ETHERIA_CLIENT_DEBUG"):
		debug_logging = _parse_bool(str(environment["ETHERIA_CLIENT_DEBUG"]))
	if _has_value(environment, "ETHERIA_CLIENT_INPUT_RATE"):
		var raw_rate := str(environment["ETHERIA_CLIENT_INPUT_RATE"]).strip_edges()
		var parsed_rate: Variant = _parse_float(raw_rate)
		if parsed_rate == null:
			_set_parse_error("ETHERIA_CLIENT_INPUT_RATE", raw_rate)
		else:
			input_send_rate_hz = parsed_rate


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
		match option:
			"--server":
				var value: Array = _take_value(user_args, index, inline_value, has_inline)
				if value[0] == "":
					_set_parse_error(option, "missing value")
				else:
					server_address = value[0]
					index += value[1]
			"--port":
				var value: Array = _take_value(user_args, index, inline_value, has_inline)
				if value[0] == "":
					_set_parse_error(option, "missing value")
				else:
					var parsed_port: Variant = _parse_int(value[0])
					if parsed_port == null:
						_set_parse_error(option, value[0])
					else:
						port = parsed_port
						index += value[1]
			"--player-name":
				var value: Array = _take_value(user_args, index, inline_value, has_inline)
				if value[0] == "":
					_set_parse_error(option, "missing value")
				else:
					display_name = value[0]
					index += value[1]
			"--input-rate":
				var value: Array = _take_value(user_args, index, inline_value, has_inline)
				if value[0] == "":
					_set_parse_error(option, "missing value")
				else:
					var parsed_rate: Variant = _parse_float(value[0])
					if parsed_rate == null:
						_set_parse_error(option, value[0])
					else:
						input_send_rate_hz = parsed_rate
						index += value[1]
			"--debug", "--debug-logging":
				debug_logging = true if not has_inline else _parse_bool(inline_value)
		index += 1


func _take_value(user_args: PackedStringArray, index: int, inline_value: String, has_inline: bool) -> Array:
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
