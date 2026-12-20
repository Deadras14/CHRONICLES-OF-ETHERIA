class_name AdminToolsManager
extends Node
## Server-aligned Developer & Game Master testing manager.
## Normal 'player' accounts receive zero administrative permissions.

signal audit_logged(entry: Dictionary)

const CLASS_TEST_LOADOUTS := {
	"warrior": ["wpn_dawn_greatsword", "off_oak_shield", "arm_iron_helm", "arm_frontier_chest", "acc_frontier_ring", "acc_celestial_amulet"],
	"mage":    ["wpn_apprentice_staff", "off_arcane_tome", "arm_veil_robe", "acc_frontier_ring", "acc_celestial_amulet"],
	"archer":  ["wpn_ranger_crossbow", "arm_frontier_chest", "acc_frontier_ring", "acc_celestial_amulet"],
	"thief":   ["wpn_shadow_dagger", "off_twin_dagger", "arm_frontier_chest", "acc_frontier_ring", "acc_celestial_amulet"],
	"cleric":  ["wpn_sanctuary_staff", "off_arcane_tome", "arm_veil_robe", "acc_frontier_ring", "acc_celestial_amulet"],
}

var _role: String = "player"
var _audit_entries: Array[Dictionary] = []


func setup(account_role: String) -> void:
	var r := account_role.to_lower().strip_edges()
	if r == "game_master":
		r = "gm"
	_role = r if r in ["player", "gm", "developer", "admin"] else "player"


func get_role() -> String:
	return _role


func has_permission(perm: String) -> bool:
	match _role:
		"player":
			return false
		"gm":
			return perm in ["inspect_player", "support_action", "create_test_char", "grant_test_gear", "grant_max_skills", "test_monster_spawn", "teleport_implemented"]
		"developer", "admin":
			return true
	return false


func build_test_loadout(class_id: String) -> Array[Dictionary]:
	var ids: Array = CLASS_TEST_LOADOUTS.get(class_id.to_lower(), CLASS_TEST_LOADOUTS["warrior"])
	var out: Array[Dictionary] = []
	for iid in ids:
		var item := ItemCatalog.get_item(str(iid))
		if item != null:
			out.append({
				"item_id": item.item_id,
				"item_name": item.item_name,
				"equip_slot": item.equip_slot,
				"enhancement": 10,
				"rarity": "legendary",
				"admin_bound": true,
			})
	return out


func apply_test_loadout(inv: InventoryManager, class_id: String) -> bool:
	if not has_permission("grant_test_gear") or inv == null:
		return false
	var loadout := build_test_loadout(class_id)
	for entry in loadout:
		var item := ItemCatalog.get_item(str(entry["item_id"]))
		if item != null and inv.add_item(item.item_id, 1):
			for i in range(InventoryManager.DEFAULT_CAPACITY - 1, -1, -1):
				var slot: Dictionary = inv.get_slot(i)
				if str(slot.get("item_id", "")) == item.item_id:
					slot["enhancement"] = 10
					slot["rarity"] = "legendary"
					slot["admin_bound"] = true
					inv.equip_from_slot(i)
					break
	_record_audit("grant_test_gear", {"class_id": class_id, "items": loadout.size(), "enhancement": 10})
	return true


func apply_max_skills(stm: SkillTreeManager) -> bool:
	if not has_permission("grant_max_skills") or stm == null:
		return false
	var tree := SkillTreeCatalog.get_tree_for_class(stm.get_class_id())
	var granted := 0
	for sk in tree:
		while stm.get_rank(sk.skill_id) < sk.max_rank:
			var res := stm.upgrade_skill(sk.skill_id)
			if not bool(res.get("ok", false)):
				break
			granted += 1
	_record_audit("grant_max_skills", {"class_id": stm.get_class_id(), "ranks_granted": granted})
	return true


func _record_audit(action: String, details: Dictionary) -> void:
	var row := {"role": _role, "action": action, "details": details, "ts": Time.get_datetime_string_from_system()}
	_audit_entries.append(row)
	audit_logged.emit(row)


func get_audit_entries() -> Array[Dictionary]:
	if not has_permission("view_audit_logs"):
		return []
	return _audit_entries
