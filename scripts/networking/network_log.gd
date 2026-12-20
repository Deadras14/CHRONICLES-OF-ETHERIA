class_name NetworkLog
extends RefCounted

static var debug_enabled: bool = false


static func configure(p_debug: bool) -> void:
	debug_enabled = p_debug


static func info(scope: String, message: String) -> void:
	print("[Etheria][%s] %s" % [scope, message])


static func debug(scope: String, message: String) -> void:
	if debug_enabled:
		print("[Etheria][%s][DEBUG] %s" % [scope, message])


static func warn(scope: String, message: String) -> void:
	print("[Etheria][%s][WARN] %s" % [scope, message])


static func error(scope: String, message: String) -> void:
	print("[Etheria][%s][ERROR] %s" % [scope, message])
