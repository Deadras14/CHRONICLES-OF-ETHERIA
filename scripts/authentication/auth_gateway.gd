extends Node

## Client-side HTTPS/HTTP authentication gateway for Chronicles of Etheria.
## Communicates with the Go auth backend (/api/auth/*) and holds in-memory session state.
## Never stores plaintext passwords, never logs credentials/tokens, and never disables TLS verification.

signal health_checked(online: bool, detail: String)
signal register_completed(success: bool, data: Dictionary, error_message: String)
signal login_completed(success: bool, data: Dictionary, error_message: String)
signal logout_completed(success: bool, error_message: String)
signal me_completed(success: bool, data: Dictionary, error_message: String)
signal characters_listed(success: bool, characters: Array, max_slots: int, error_message: String)
signal character_created(success: bool, character: Dictionary, error_message: String)
signal character_fetched(success: bool, character: Dictionary, error_message: String)
signal character_deleted(success: bool, deleted_id: int, error_message: String)
signal world_entry_verified(success: bool, handoff_data: Dictionary, error_message: String)
signal location_saved(success: bool, data: Dictionary)
signal travel_authorized(success: bool, data: Dictionary, error_message: String)
signal servers_loaded(success: bool, data: Dictionary, error_message: String)
signal server_selected_result(success: bool, data: Dictionary, error_message: String)

const DEFAULT_HTTP_URL := "http://127.0.0.1:8080"
const DEFAULT_HTTPS_URL := "https://127.0.0.1:8443"
const DEV_TLS_CERT_PATH := "res://config/dev_tls/cert.pem"
const REQUEST_TIMEOUT_SECONDS := 8.0

var base_url: String = DEFAULT_HTTP_URL
var session_token: String = ""
var account_id: int = 0
var username: String = ""
var selected_region: Dictionary = {}
var selected_server: Dictionary = {}
var selected_character: Dictionary = {}
var _tls_options: TLSOptions
var _auto_detect: bool = true
var _local_server_pid: int = -1
var _server_watchdog_timer: Timer


func _ready() -> void:
	configure_from_environment()
	_ensure_local_auth_server_running()
	if DisplayServer.get_name() != "headless":
		_server_watchdog_timer = Timer.new()
		_server_watchdog_timer.wait_time = 8.0
		_server_watchdog_timer.autostart = true
		_server_watchdog_timer.timeout.connect(_ensure_local_auth_server_running)
		add_child(_server_watchdog_timer)


func _exit_tree() -> void:
	if _local_server_pid > 0:
		OS.kill(_local_server_pid)
		_local_server_pid = -1


func _ensure_local_auth_server_running() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not base_url.contains("127.0.0.1") and not base_url.contains("localhost"):
		return
	var manage_script := ProjectSettings.globalize_path("res://deploy/scripts/manage_services.sh")
	var bin_path := ProjectSettings.globalize_path("res://backend/backend")
	var backend_out: Array = []
	var backend_running := OS.execute("/usr/bin/pgrep", ["-f", "backend/backend"], backend_out, false) == 0 and not str(backend_out[0]).strip_edges().is_empty()
	var gs_out: Array = []
	var gs_running := OS.execute("/usr/bin/pgrep", ["-f", "dedicated_server.tscn"], gs_out, false) == 0 and not str(gs_out[0]).strip_edges().is_empty()
	if backend_running and gs_running:
		return

	if FileAccess.file_exists(manage_script) and FileAccess.file_exists(bin_path):
		var godot_bin := OS.get_executable_path()
		if not godot_bin.to_lower().contains("godot") and FileAccess.file_exists("/Applications/Godot.app/Contents/MacOS/Godot"):
			godot_bin = "/Applications/Godot.app/Contents/MacOS/Godot"
		OS.create_process("/bin/bash", ["-c", "GODOT_BIN=\"$1\" \"$2\" start", "bash", godot_bin, manage_script], false)
		return

	var script_path := ProjectSettings.globalize_path("res://start_auth_server.sh")
	if not backend_running and FileAccess.file_exists(script_path) and FileAccess.file_exists(bin_path):
		OS.create_process("/bin/bash", [script_path], false)


func configure_from_environment() -> void:
	var env_url := OS.get_environment("ETHERIA_AUTH_URL").strip_edges()
	var cli_url := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--auth-url="):
			cli_url = arg.trim_prefix("--auth-url=").strip_edges()
	var dev_cert := _load_dev_ca_cert()
	if dev_cert != null:
		_tls_options = TLSOptions.client(dev_cert)
	else:
		_tls_options = null
	if not cli_url.is_empty():
		base_url = cli_url.trim_suffix("/")
		_auto_detect = false
	elif not env_url.is_empty():
		base_url = env_url.trim_suffix("/")
		_auto_detect = false
	elif dev_cert != null:
		base_url = DEFAULT_HTTPS_URL
		_auto_detect = true
	else:
		base_url = DEFAULT_HTTP_URL
		_auto_detect = true


func set_base_url(url: String) -> void:
	base_url = url.strip_edges().trim_suffix("/")
	_auto_detect = false


func get_base_url() -> String:
	return base_url


func is_authenticated() -> bool:
	return not session_token.is_empty() and account_id > 0


func clear_session() -> void:
	session_token = ""
	account_id = 0
	username = ""
	selected_character = {}


func check_health() -> void:
	var http := _create_http_request(2.5)
	http.request_completed.connect(_on_health_completed.bind(http, true))
	var err := http.request(base_url + "/healthz")
	if err != OK:
		http.queue_free()
		health_checked.emit(false, "request_failed")


func register_account(new_username: String, email: String, password: String) -> Error:
	return _send_register(new_username, email, password, true)


func _send_register(new_username: String, email: String, password: String, allow_fallback: bool) -> Error:
	var payload := JSON.stringify({
		"username": new_username.strip_edges(),
		"email": email.strip_edges(),
		"password": password,
	})
	var http := _create_http_request(REQUEST_TIMEOUT_SECONDS)
	http.request_completed.connect(_on_register_completed.bind(http, new_username, email, password, allow_fallback))
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := http.request(base_url + "/api/auth/register", headers, HTTPClient.METHOD_POST, payload)
	if err != OK:
		http.queue_free()
		register_completed.emit(false, {}, "Could not start registration request.")
	return err


func login(identity: String, password: String) -> Error:
	return _send_login(identity, password, true)


func _send_login(identity: String, password: String, allow_fallback: bool) -> Error:
	var payload := JSON.stringify({
		"identity": identity.strip_edges(),
		"password": password,
	})
	var http := _create_http_request(REQUEST_TIMEOUT_SECONDS)
	http.request_completed.connect(_on_login_completed.bind(http, identity, password, allow_fallback))
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := http.request(base_url + "/api/auth/login", headers, HTTPClient.METHOD_POST, payload)
	if err != OK:
		http.queue_free()
		login_completed.emit(false, {}, "Could not start authentication request.")
	return err


func logout() -> Error:
	if session_token.is_empty():
		clear_session()
		logout_completed.emit(true, "")
		return OK
	var http := _create_http_request(REQUEST_TIMEOUT_SECONDS)
	http.request_completed.connect(_on_logout_completed.bind(http))
	var headers := PackedStringArray(["Authorization: Bearer " + session_token])
	var err := http.request(base_url + "/api/auth/logout", headers, HTTPClient.METHOD_POST, "")
	if err != OK:
		http.queue_free()
		clear_session()
		logout_completed.emit(false, "Could not start logout request.")
	return err


func fetch_me() -> Error:
	if session_token.is_empty():
		me_completed.emit(false, {}, "Not authenticated.")
		return ERR_UNAUTHORIZED
	var http := _create_http_request(REQUEST_TIMEOUT_SECONDS)
	http.request_completed.connect(_on_me_completed.bind(http))
	var headers := PackedStringArray(["Authorization: Bearer " + session_token])
	var err := http.request(base_url + "/api/auth/me", headers, HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		me_completed.emit(false, {}, "Could not start profile request.")
	return err


func _create_http_request(timeout_sec: float) -> HTTPRequest:
	var http := HTTPRequest.new()
	http.timeout = timeout_sec
	if _tls_options != null:
		http.set_tls_options(_tls_options)
	add_child(http)
	return http


## Generic authenticated JSON request to the Go backend (single shared client API layer).
## on_done signature: func(ok: bool, http_code: int, data: Dictionary) -> void
## Never logs the session token. Returns ERR_UNAUTHORIZED when not logged in.
func api_request(method: int, path: String, body: Dictionary, on_done: Callable) -> Error:
	if session_token.is_empty():
		if on_done.is_valid():
			on_done.call(false, 401, {"error": "Not authenticated."})
		return ERR_UNAUTHORIZED
	var http := _create_http_request(REQUEST_TIMEOUT_SECONDS)
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, resp: PackedByteArray) -> void:
		http.queue_free()
		var data := _parse_json_dict(resp)
		var ok := result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300
		if on_done.is_valid():
			on_done.call(ok, code if result == HTTPRequest.RESULT_SUCCESS else 0, data)
	)
	var headers := PackedStringArray(["Authorization: Bearer " + session_token])
	var payload := ""
	if method != HTTPClient.METHOD_GET:
		headers.append("Content-Type: application/json")
		payload = JSON.stringify(body)
	var err := http.request(base_url + path, headers, method, payload)
	if err != OK:
		http.queue_free()
		if on_done.is_valid():
			on_done.call(false, 0, {"error": "Could not start request."})
	return err


func merge_authoritative_character_state(character_data: Dictionary, world_data: Dictionary) -> Dictionary:
	var merged := character_data.duplicate(true)
	for key in [
		"role", "account_role", "gold", "job_level", "job_title",
		"stat_str", "stat_agi", "stat_vit", "stat_int", "stat_dex", "stat_luk",
		"unspent_stat_points", "free_stat_resets_remaining", "free_skill_resets_remaining",
		"equipped_items", "inventory_items", "equipped_wings", "owned_cosmetics",
		"pets", "active_pet_species_id", "active_pet_level", "skill_tree",
		"last_map_id", "world_x", "world_y", "world_z", "world_yaw", "level",
	]:
		if world_data.has(key):
			merged[key] = world_data[key]
	return merged


func _load_dev_ca_cert() -> X509Certificate:
	if not FileAccess.file_exists(DEV_TLS_CERT_PATH):
		return null
	var cert := X509Certificate.new()
	var err := cert.load(DEV_TLS_CERT_PATH)
	if err != OK:
		return null
	return cert


func _parse_json_dict(body: PackedByteArray) -> Dictionary:
	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) == OK:
		var parsed: Variant = json.get_data()
		if parsed is Dictionary:
			return parsed as Dictionary
	return {}


func _on_health_completed(result: int, response_code: int, _headers: PackedStringArray, _body: PackedByteArray, http: HTTPRequest, allow_fallback: bool) -> void:
	http.queue_free()
	var ok := result == HTTPRequest.RESULT_SUCCESS and response_code >= 200 and response_code < 400
	if not ok and allow_fallback and _auto_detect and base_url == DEFAULT_HTTPS_URL:
		base_url = DEFAULT_HTTP_URL
		var fallback_http := _create_http_request(2.5)
		fallback_http.request_completed.connect(_on_health_completed.bind(fallback_http, false))
		var err := fallback_http.request(base_url + "/healthz")
		if err == OK:
			return
		fallback_http.queue_free()
	var detail := "HTTPS" if base_url.begins_with("https://") else "Local"
	health_checked.emit(ok, detail if ok else "offline")


func _on_register_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest, new_username: String, email: String, password: String, allow_fallback: bool) -> void:
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS:
		if allow_fallback and _auto_detect and base_url == DEFAULT_HTTPS_URL:
			base_url = DEFAULT_HTTP_URL
			_send_register(new_username, email, password, false)
			return
		register_completed.emit(false, {}, "Could not reach the authentication server. Please ensure the server is running.")
		return
	var data := _parse_json_dict(body)
	if response_code >= 200 and response_code < 300 and data.has("account_id"):
		register_completed.emit(true, data, "")
		return
	var err_msg := humanize_auth_error(str(data.get("error", "")), response_code)
	register_completed.emit(false, data, err_msg)


func _on_login_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest, identity: String, password: String, allow_fallback: bool) -> void:
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS:
		if allow_fallback and _auto_detect and base_url == DEFAULT_HTTPS_URL:
			base_url = DEFAULT_HTTP_URL
			_send_login(identity, password, false)
			return
		login_completed.emit(false, {}, humanize_auth_error("Could not reach the authentication server.", 0))
		return
	var data := _parse_json_dict(body)
	if response_code >= 200 and response_code < 300 and data.has("token"):
		session_token = str(data.get("token", ""))
		account_id = int(data.get("account_id", 0))
		username = str(data.get("username", ""))
		login_completed.emit(true, data, "")
		return
	var err_msg := humanize_auth_error(str(data.get("error", "")), response_code)
	login_completed.emit(false, data, err_msg)


static func humanize_auth_error(raw_msg: String, status_code: int = 0) -> String:
	var low := raw_msg.to_lower().strip_edges()
	if low.contains("could not reach") or status_code == 0 and low.is_empty():
		return "Unable to connect to the authentication server. Please make sure the server is online and try again."
	if low.contains("invalid credentials") or low.contains("invalid mismatch") or low.contains("bad password") or status_code == 401:
		return "Incorrect username/email or password. Please double-check your details and try again."
	if low.contains("mismatch"):
		return "The passwords you entered do not match. Please re-enter them."
	if low.contains("rate limit") or low.contains("too many") or status_code == 429:
		return "Too many login attempts. Please wait a moment and try again."
	if low.contains("already exists") or low.contains("taken") or status_code == 409:
		return "That username or email is already registered. Try signing in instead."
	if low.contains("suspended") or low.contains("banned") or low.contains("inactive") or status_code == 403:
		return "This account is currently restricted. Please contact support."
	if low.contains("invalid request") or status_code == 400 and low.is_empty():
		return "Please check your entered information and try again."
	if status_code >= 500:
		return "The authentication server encountered a temporary issue. Please try again shortly."
	if raw_msg.is_empty():
		return "Sign-in failed (Error %d). Please try again." % status_code
	return raw_msg.substr(0, 1).to_upper() + raw_msg.substr(1)


func _on_logout_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	clear_session()
	if result != HTTPRequest.RESULT_SUCCESS:
		logout_completed.emit(false, "Could not reach the authentication server.")
		return
	if response_code >= 200 and response_code < 300:
		logout_completed.emit(true, "")
		return
	var data := _parse_json_dict(body)
	logout_completed.emit(false, str(data.get("error", "Logout failed (Code: %d)" % response_code)))


func _on_me_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS:
		me_completed.emit(false, {}, "Could not reach the authentication server.")
		return
	var data := _parse_json_dict(body)
	if response_code >= 200 and response_code < 300 and data.has("account_id"):
		me_completed.emit(true, data, "")
		return
	if response_code == 401:
		clear_session()
	me_completed.emit(false, data, str(data.get("error", "Session validation failed (Code: %d)" % response_code)))


func list_characters() -> Error:
	if session_token.is_empty():
		characters_listed.emit(false, [], 6, "Not authenticated.")
		return ERR_UNAUTHORIZED
	var http := _create_http_request(REQUEST_TIMEOUT_SECONDS)
	http.request_completed.connect(_on_list_characters_completed.bind(http))
	var headers := PackedStringArray(["Authorization: Bearer " + session_token])
	var err := http.request(base_url + "/api/characters", headers, HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		characters_listed.emit(false, [], 6, "Could not start character list request.")
	return err


func create_character(char_name: String, class_id: String, appearance: Dictionary, region_id: String = "ph-mnl", slot_index: int = 0) -> Error:
	if session_token.is_empty():
		character_created.emit(false, {}, "Not authenticated.")
		return ERR_UNAUTHORIZED
	var body := {
		"name": char_name.strip_edges(),
		"class_id": class_id,
		"appearance": appearance,
		"current_region": region_id,
	}
	if slot_index > 0:
		body["slot_index"] = slot_index
	var payload := JSON.stringify(body)
	var http := _create_http_request(REQUEST_TIMEOUT_SECONDS)
	http.request_completed.connect(_on_create_character_completed.bind(http))
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer " + session_token,
	])
	var err := http.request(base_url + "/api/characters", headers, HTTPClient.METHOD_POST, payload)
	if err != OK:
		http.queue_free()
		character_created.emit(false, {}, "Could not start character creation request.")
	return err


func get_character(char_id: int) -> Error:
	if session_token.is_empty():
		character_fetched.emit(false, {}, "Not authenticated.")
		return ERR_UNAUTHORIZED
	var http := _create_http_request(REQUEST_TIMEOUT_SECONDS)
	http.request_completed.connect(_on_get_character_completed.bind(http))
	var headers := PackedStringArray(["Authorization: Bearer " + session_token])
	var err := http.request("%s/api/characters/%d" % [base_url, char_id], headers, HTTPClient.METHOD_GET)
	if err != OK:
		http.queue_free()
		character_fetched.emit(false, {}, "Could not start character request.")
	return err


func delete_character(char_id: int) -> Error:
	if session_token.is_empty():
		character_deleted.emit(false, 0, "Not authenticated.")
		return ERR_UNAUTHORIZED
	var http := _create_http_request(REQUEST_TIMEOUT_SECONDS)
	http.request_completed.connect(_on_delete_character_completed.bind(http))
	var headers := PackedStringArray(["Authorization: Bearer " + session_token])
	var err := http.request("%s/api/characters/%d" % [base_url, char_id], headers, HTTPClient.METHOD_DELETE)
	if err != OK:
		http.queue_free()
		character_deleted.emit(false, 0, "Could not start character deletion request.")
	return err


func enter_world(char_id: int) -> Error:
	if session_token.is_empty():
		world_entry_verified.emit(false, {}, "Not authenticated.")
		return ERR_UNAUTHORIZED
	var http := _create_http_request(REQUEST_TIMEOUT_SECONDS)
	http.request_completed.connect(_on_enter_world_completed.bind(http))
	var headers := PackedStringArray(["Authorization: Bearer " + session_token])
	var err := http.request("%s/api/characters/%d/enter" % [base_url, char_id], headers, HTTPClient.METHOD_POST, "")
	if err != OK:
		http.queue_free()
		world_entry_verified.emit(false, {}, "Could not start world entry request.")
	return err


func save_character_location(char_id: int, map_id: String, pos: Vector3, yaw: float, instance_id: String = "") -> void:
	if session_token.is_empty() or char_id <= 0:
		return
	var http := _create_http_request(REQUEST_TIMEOUT_SECONDS)
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		var data := _parse_json_dict(body)
		location_saved.emit(result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300, data)
	)
	var headers := PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + session_token])
	var payload := JSON.stringify({
		"map_id": map_id,
		"x": pos.x,
		"y": pos.y,
		"z": pos.z,
		"yaw": yaw,
		"instance_id": instance_id,
	})
	var err := http.request("%s/api/characters/%d/location" % [base_url, char_id], headers, HTTPClient.METHOD_POST, payload)
	if err != OK:
		http.queue_free()


func request_travel(char_id: int, dest_map_id: String) -> void:
	if session_token.is_empty() or char_id <= 0:
		travel_authorized.emit(false, {}, "Not authenticated.")
		return
	var http := _create_http_request(REQUEST_TIMEOUT_SECONDS)
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		http.queue_free()
		var data := _parse_json_dict(body)
		if result == HTTPRequest.RESULT_SUCCESS and code >= 200 and code < 300:
			travel_authorized.emit(true, data, "")
		else:
			travel_authorized.emit(false, data, str(data.get("error", "Travel denied (Code: %d)" % code)))
	)
	var headers := PackedStringArray(["Content-Type: application/json", "Authorization: Bearer " + session_token])
	var payload := JSON.stringify({"dest_map_id": dest_map_id})
	var err := http.request("%s/api/characters/%d/travel" % [base_url, char_id], headers, HTTPClient.METHOD_POST, payload)
	if err != OK:
		http.queue_free()
		travel_authorized.emit(false, {}, "Could not start travel request.")


func _on_list_characters_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS:
		characters_listed.emit(false, [], 6, "Could not reach the authentication server.")
		return
	var data := _parse_json_dict(body)
	if response_code >= 200 and response_code < 300 and data.has("characters"):
		var chars: Array = data["characters"] if data["characters"] is Array else []
		characters_listed.emit(true, chars, int(data.get("max_slots", 6)), "")
		return
	if response_code == 401:
		clear_session()
	characters_listed.emit(false, [], 6, str(data.get("error", "Failed to load characters (Code: %d)" % response_code)))


func _on_create_character_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS:
		character_created.emit(false, {}, "Could not reach the authentication server.")
		return
	var data := _parse_json_dict(body)
	if response_code >= 200 and response_code < 300 and data.has("character"):
		var ch: Dictionary = data["character"] if data["character"] is Dictionary else {}
		character_created.emit(true, ch, "")
		return
	if response_code == 401:
		clear_session()
	character_created.emit(false, {}, str(data.get("error", "Character creation failed (Code: %d)" % response_code)))


func _on_get_character_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS:
		character_fetched.emit(false, {}, "Could not reach the authentication server.")
		return
	var data := _parse_json_dict(body)
	if response_code >= 200 and response_code < 300 and data.has("character"):
		var ch: Dictionary = data["character"] if data["character"] is Dictionary else {}
		character_fetched.emit(true, ch, "")
		return
	character_fetched.emit(false, {}, str(data.get("error", "Failed to fetch character (Code: %d)" % response_code)))


func _on_delete_character_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS:
		character_deleted.emit(false, 0, "Could not reach the authentication server.")
		return
	var data := _parse_json_dict(body)
	if response_code >= 200 and response_code < 300:
		character_deleted.emit(true, int(data.get("deleted_id", 0)), "")
		return
	if response_code == 401:
		clear_session()
	character_deleted.emit(false, 0, str(data.get("error", "Character deletion failed (Code: %d)" % response_code)))


func _on_enter_world_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS:
		world_entry_verified.emit(false, {}, "Could not reach the authentication server.")
		return
	var data := _parse_json_dict(body)
	if response_code >= 200 and response_code < 300 and bool(data.get("authorized", false)):
		# Merge authoritative server state (role, equipped_items, inventory_items, wings, pets, stats) into selected_character
		selected_character = merge_authoritative_character_state(selected_character, data)
		world_entry_verified.emit(true, data, "")
		return
	if response_code == 401:
		clear_session()
	world_entry_verified.emit(false, data, str(data.get("error", "World entry authorization failed (Code: %d)" % response_code)))


func fetch_servers() -> Error:
	var http := _create_http_request(REQUEST_TIMEOUT_SECONDS)
	http.request_completed.connect(_on_fetch_servers_completed.bind(http))
	var url := "%s/api/servers" % base_url
	return http.request(url, PackedStringArray(["Accept: application/json"]), HTTPClient.METHOD_GET)


func _on_fetch_servers_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS:
		servers_loaded.emit(false, {}, "Could not reach the server directory.")
		return
	var data := _parse_json_dict(body)
	if response_code >= 200 and response_code < 300:
		servers_loaded.emit(true, data, "")
		return
	servers_loaded.emit(false, data, str(data.get("error", "Failed to load servers (Code: %d)" % response_code)))


func select_server(server_id: String, character_id: int = 0) -> Error:
	var http := _create_http_request(REQUEST_TIMEOUT_SECONDS)
	http.request_completed.connect(_on_select_server_completed.bind(http))
	var url := "%s/api/servers/select" % base_url
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Accept: application/json",
		"Authorization: Bearer %s" % session_token,
	])
	var payload := JSON.stringify({"server_id": server_id, "character_id": character_id})
	return http.request(url, headers, HTTPClient.METHOD_POST, payload)


func _on_select_server_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS:
		server_selected_result.emit(false, {}, "Could not reach the authentication server.")
		return
	var data := _parse_json_dict(body)
	if response_code >= 200 and response_code < 300 and bool(data.get("ok", false)):
		selected_server = data
		server_selected_result.emit(true, data, "")
		return
	if response_code == 401:
		clear_session()
	server_selected_result.emit(false, data, str(data.get("error", "Server selection failed (Code: %d)" % response_code)))


func disconnect_server() -> Error:
	if not is_authenticated():
		return OK
	var http := _create_http_request(4.0)
	http.request_completed.connect(func(_r: int, _c: int, _h: PackedStringArray, _b: PackedByteArray) -> void: http.queue_free())
	var url := "%s/api/servers/disconnect" % base_url
	var headers := PackedStringArray([
		"Content-Type: application/json",
		"Authorization: Bearer %s" % session_token,
	])
	return http.request(url, headers, HTTPClient.METHOD_POST, "{}")
