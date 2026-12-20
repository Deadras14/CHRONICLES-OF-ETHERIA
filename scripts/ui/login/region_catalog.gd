class_name RegionCatalog
extends RefCounted

## Loads regional server definitions from res://config/regions.example.json.
## Never invents production IPs or fake online status.

const REGIONS_CONFIG_PATH := "res://config/regions.example.json"

const COUNTRY_CODES := {
	"ph-mnl": "PH",
	"sg-sin": "SG",
	"jp-tyo": "JP",
	"kr-sel": "KR",
	"hk-hkg": "HK",
	"th-bkk": "TH",
	"id-jkt": "ID",
	"my-kul": "MY",
}

const SERVER_NAMES := {
	"ph-mnl": "Etheria Philippines — Main Realm",
	"sg-sin": "Etheria Singapore — Azure Gate",
	"jp-tyo": "Etheria Japan — Dawn Spire",
	"kr-sel": "Etheria Korea — Iron Citadel",
	"hk-hkg": "Etheria Hong Kong — Jade Harbor",
	"th-bkk": "Etheria Thailand — Golden Sanctuary",
	"id-jkt": "Etheria Indonesia — Emerald Archipelago",
	"my-kul": "Etheria Malaysia — Crescent Keep",
}


static func load_regions(include_local_dev: bool = true) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if FileAccess.file_exists(REGIONS_CONFIG_PATH):
		var raw := FileAccess.get_file_as_string(REGIONS_CONFIG_PATH)
		var json := JSON.new()
		if json.parse(raw) == OK and json.get_data() is Dictionary:
			var root_dict := json.get_data() as Dictionary
			var featured_id := str(root_dict.get("featured_region_id", "ph-mnl"))
			var raw_list: Variant = root_dict.get("regions", [])
			if raw_list is Array:
				for item: Variant in raw_list:
					if not (item is Dictionary):
						continue
					var d := item as Dictionary
					var rid := str(d.get("id", ""))
					var endpoint_val: Variant = d.get("endpoint", null)
					var ip_val: Variant = d.get("ip", null)
					var port_val: Variant = d.get("port", null)
					var has_endpoint := endpoint_val != null or (ip_val != null and port_val != null)
					entries.append({
						"id": rid,
						"code": str(COUNTRY_CODES.get(rid, "AS")),
						"country": str(d.get("country", "")),
						"city": str(d.get("city", "")),
						"region_name": _format_region_name(str(d.get("country", "")), str(d.get("city", ""))),
						"server_name": str(SERVER_NAMES.get(rid, d.get("display_name", rid))),
						"priority": int(d.get("priority", 99)),
						"recommended": rid == featured_id or bool(d.get("featured_community", false)),
						"status": str(d.get("status", "planned")),
						"ip": str(ip_val) if ip_val != null else "",
						"port": int(port_val) if port_val != null else 0,
						"has_endpoint": has_endpoint,
						"latency_ms": -1,
						"population": "N/A",
					})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["priority"]) < int(b["priority"]))
	if include_local_dev:
		var dev_host := OS.get_environment("ETHERIA_SERVER_ADDRESS").strip_edges()
		if dev_host.is_empty():
			dev_host = ClientConfig.DEFAULT_SERVER_ADDRESS
		var dev_port_str := OS.get_environment("ETHERIA_SERVER_PORT").strip_edges()
		var dev_port := int(dev_port_str) if dev_port_str.is_valid_int() else ClientConfig.DEFAULT_PORT
		entries.append({
			"id": "local-dev",
			"code": "DEV",
			"country": "Localhost",
			"city": "Development",
			"region_name": "LOCAL DEVELOPMENT",
			"server_name": "Local Dedicated Server (%s:%d)" % [dev_host, dev_port],
			"priority": 999,
			"recommended": false,
			"status": "local_dev",
			"ip": dev_host,
			"port": dev_port,
			"has_endpoint": true,
			"latency_ms": -1,
			"population": "N/A",
		})
	return entries


static func _format_region_name(country: String, city: String) -> String:
	if city.is_empty() or city.to_lower() == country.to_lower():
		return country.to_upper()
	return "%s — %s" % [country.to_upper(), city.to_upper()]
