class_name RegionCatalog
extends RefCounted

## Loads Asia — Philippines server definitions from backend /api/servers or
## fallback config/regions.example.json. Never invents online status or fake counts.

const REGIONS_CONFIG_PATH := "res://config/regions.example.json"
const ACTIVE_REGION_ID := "ASIA_PHILIPPINES"
const ACTIVE_REGION_DISPLAY := "Asia — Philippines"


static func normalize_server_list(raw_servers: Array) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for item: Variant in raw_servers:
		if not (item is Dictionary):
			continue
		var d := item as Dictionary
		var rid := str(d.get("region_id", ACTIVE_REGION_ID))
		if rid != ACTIVE_REGION_ID:
			continue
		var host := str(d.get("host", ""))
		var port := int(d.get("port", 0))
		var status := str(d.get("status", "offline")).to_lower()
		var online := int(d.get("online_players", 0))
		var max_cap := maxi(int(d.get("max_capacity", 500)), 1)
		var pct := int(d.get("population_pct", 0))
		var pop_lvl := str(d.get("population_level", "LOW"))
		var pop_col := str(d.get("population_color", "green"))
		var is_full := bool(d.get("is_full", online >= max_cap))
		var maint := bool(d.get("maintenance_mode", false))
		var enabled := bool(d.get("is_enabled", true))
		var selectable := bool(d.get("is_selectable", enabled and not maint and status == "online" and not is_full and not host.is_empty() and port > 0))
		entries.append({
			"server_id": str(d.get("server_id", "")),
			"server_number": int(d.get("server_number", entries.size() + 1)),
			"server_name": str(d.get("server_name", "Asteria")),
			"region_id": rid,
			"region_display": str(d.get("region_display", ACTIVE_REGION_DISPLAY)),
			"location": str(d.get("location", "Philippines")),
			"host": host,
			"port": port,
			"has_endpoint": not host.is_empty() and port > 0,
			"online_players": online,
			"max_capacity": max_cap,
			"population_pct": pct,
			"population_level": pop_lvl,
			"population_color": pop_col,
			"status": status,
			"is_full": is_full,
			"is_selectable": selectable,
			"is_enabled": enabled,
			"maintenance_mode": maint,
			"maintenance_message": str(d.get("maintenance_message", "")),
			"latency_ms": int(d.get("latency_ms", -1)),
		})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["server_number"]) < int(b["server_number"]))
	return entries


static func load_fallback_servers() -> Array[Dictionary]:
	if FileAccess.file_exists(REGIONS_CONFIG_PATH):
		var raw := FileAccess.get_file_as_string(REGIONS_CONFIG_PATH)
		var json := JSON.new()
		if json.parse(raw) == OK and json.get_data() is Dictionary:
			var root_dict := json.get_data() as Dictionary
			var raw_list: Variant = root_dict.get("servers", [])
			if raw_list is Array:
				return normalize_server_list(raw_list as Array)
	return []


static func population_color_to_godot(col_name: String, status: String) -> Color:
	if status != "online":
		return Color(0.55, 0.60, 0.70)
	match col_name.to_lower():
		"green":
			return Color(0.28, 0.85, 0.48)
		"orange":
			return Color(0.96, 0.64, 0.22)
		"red":
			return Color(0.94, 0.28, 0.28)
		_:
			return Color(0.55, 0.60, 0.70)
