class_name PlayerIdentity
extends RefCounted

const MAX_DISPLAY_NAME_LENGTH: int = 24
const DEFAULT_NAME_PREFIX: String = "Wanderer"

var peer_id: int = 0
var network_id: int = 0
var display_name: String = ""
var account_role: String = "player"


func _init(new_peer_id: int = 0, new_network_id: int = 0, new_display_name: String = "", new_role: String = "player") -> void:
	peer_id = new_peer_id
	network_id = new_network_id
	display_name = new_display_name
	account_role = sanitize_role(new_role)


func is_valid() -> bool:
	return peer_id > 1 and network_id > 0 and not display_name.is_empty()


func is_gm() -> bool:
	return account_role == "gm" or account_role == "game_master"


func to_dictionary() -> Dictionary:
	return {
		"peer_id": peer_id,
		"network_id": network_id,
		"display_name": display_name,
		"account_role": account_role,
	}


static func sanitize_role(raw_role: Variant) -> String:
	var r := str(raw_role).to_lower().strip_edges()
	match r:
		"gm", "game_master":
			return "game_master"
		"developer":
			return "developer"
		"admin":
			return "admin"
		_:
			return "player"


static func sanitize_display_name(raw_value: Variant, for_peer_id: int) -> String:
	var raw_text := ""
	if raw_value is String or raw_value is StringName:
		raw_text = String(raw_value)
	elif raw_value != null:
		raw_text = str(raw_value)
	var cleaned := ""
	for i in raw_text.length():
		var code := raw_text.unicode_at(i)
		if code < 32 or code == 127:
			cleaned += " "
		else:
			cleaned += raw_text[i]
	cleaned = cleaned.strip_edges()
	while cleaned.contains("  "):
		cleaned = cleaned.replace("  ", " ")
	if cleaned.length() > MAX_DISPLAY_NAME_LENGTH:
		cleaned = cleaned.substr(0, MAX_DISPLAY_NAME_LENGTH).strip_edges()
	if cleaned.is_empty():
		var fallback_id := maxi(for_peer_id, 0)
		cleaned = "%s %d" % [DEFAULT_NAME_PREFIX, fallback_id]
	return cleaned


static func create(for_peer_id: int, new_network_id: int, raw_display_name: Variant, server_role: String = "player") -> PlayerIdentity:
	return PlayerIdentity.new(for_peer_id, new_network_id, sanitize_display_name(raw_display_name, for_peer_id), server_role)
