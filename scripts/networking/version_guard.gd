class_name VersionGuard
extends RefCounted
## Client/Server Version Compatibility & Regional Health Filter.

const GAME_VERSION := "0.18.0"
const PROTOCOL_VERSION := 18


static func is_compatible(min_client_version: String, server_protocol: int) -> bool:
	if server_protocol != PROTOCOL_VERSION:
		return false
	return _cmp_semver(GAME_VERSION, min_client_version) >= 0


static func filter_available_regions(regions: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for r in regions:
		if r is Dictionary:
			var d := r as Dictionary
			if bool(d.get("available", false)) and bool(d.get("healthy", false)) and not bool(d.get("maintenance", false)):
				out.append(d)
	return out


static func _cmp_semver(a: String, b: String) -> int:
	var pa := a.split(".")
	var pb := b.split(".")
	for i in range(3):
		var va := int(pa[i]) if i < pa.size() else 0
		var vb := int(pb[i]) if i < pb.size() else 0
		if va != vb:
			return 1 if va > vb else -1
	return 0
