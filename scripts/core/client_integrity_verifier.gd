class_name ClientIntegrityVerifier
extends RefCounted
## Client Build Version & Protected Resource SHA-256 Integrity Verifier.
## Inspects only protected res:// game scripts/configs — NEVER reads user:// settings,
## private files, passwords, or device contents. Produces a privacy-safe payload
## for server-side /api/security/verify_integrity validation.

const CLIENT_BUILD_VERSION := "0.47.0"

const PROTECTED_RESOURCES: Array[String] = [
	"res://scripts/core/graphics_profile_manager.gd",
	"res://scripts/equipment/stat_breakdown_calculator.gd",
	"res://scripts/raid/raid_config.gd",
	"res://scripts/inventory/enhancement_rules.gd",
]


static func build_integrity_payload() -> Dictionary:
	var hashes := {}
	for path in PROTECTED_RESOURCES:
		if path.begins_with("user://") or path.ends_with(".cfg"):
			continue
		if FileAccess.file_exists(path):
			hashes[path] = FileAccess.get_sha256(path)
		else:
			hashes[path] = "MISSING"
	return {
		"client_version": CLIENT_BUILD_VERSION,
		"resource_hashes": hashes,
	}


static func verify_against_expected(payload: Dictionary, expected_hashes: Dictionary) -> Dictionary:
	var ver := str(payload.get("client_version", ""))
	if ver.is_empty() or ver < CLIENT_BUILD_VERSION:
		return {"valid": false, "status": "outdated", "mismatched": []}
	var got_map: Dictionary = payload.get("resource_hashes", {})
	var mismatched: Array[String] = []
	for path in expected_hashes.keys():
		if str(path).begins_with("user://") or str(path).ends_with(".cfg"):
			continue
		var exp_h := str(expected_hashes[path])
		var got_h := str(got_map.get(path, ""))
		if not exp_h.is_empty() and got_h.to_lower() != exp_h.to_lower():
			mismatched.append(str(path))
	return {
		"valid": mismatched.is_empty(),
		"status": "valid" if mismatched.is_empty() else "tampered",
		"mismatched": mismatched,
	}


static func generate_request_nonce(peer_id: int) -> Dictionary:
	var raw := "%d_%d_%d" % [peer_id, Time.get_ticks_usec(), randi()]
	return {
		"nonce": raw.sha256_text().left(32),
		"timestamp": int(Time.get_unix_time_from_system()),
	}
