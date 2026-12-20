class_name CharacterModelRegistry
extends RefCounted
## Centralized (class_id, appearance_type) -> 3D Model Registry.
## Maps actual imported KayKit Adventurers 1.0 GLBs and honestly tracks
## which classes have distinct model variants vs missing dedicated female GLBs.

const REGISTRY := {
	"warrior": {
		"male": {"variant": "knight", "path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Knight.glb", "dedicated": true},
		"female": {"variant": "barbarian", "path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Barbarian.glb", "dedicated": false, "note": "Uses distinct compatible Barbarian.glb; dedicated female Warrior GLB pending."},
	},
	"mage": {
		"male": {"variant": "mage", "path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Mage.glb", "dedicated": true},
		"female": {"variant": "mage", "path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Mage.glb", "dedicated": false, "note": "Dedicated female Mage GLB missing in KayKit Adventurers 1.0; uses unisex Mage.glb."},
	},
	"archer": {
		"male": {"variant": "rogue_hooded", "path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Rogue_Hooded.glb", "dedicated": true},
		"female": {"variant": "rogue", "path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Rogue.glb", "dedicated": false, "note": "Uses distinct compatible Rogue.glb; dedicated female Archer GLB pending."},
	},
	"thief": {
		"male": {"variant": "rogue", "path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Rogue.glb", "dedicated": true},
		"female": {"variant": "rogue_hooded", "path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Rogue_Hooded.glb", "dedicated": false, "note": "Uses distinct compatible Rogue_Hooded.glb; dedicated female Thief GLB pending."},
	},
	"cleric": {
		"male": {"variant": "mage", "path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Mage.glb", "dedicated": true},
		"female": {"variant": "mage", "path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Mage.glb", "dedicated": false, "note": "Dedicated female Cleric GLB missing in KayKit Adventurers 1.0; uses unisex Mage.glb."},
	},
}


static func resolve(class_id: String, appearance_type: String, explicit_variant: String = "") -> Dictionary:
	var cid := class_id.strip_edges().to_lower()
	var gender := appearance_type.strip_edges().to_lower()
	if gender != "female":
		gender = "male"
	var cls_entry: Dictionary = REGISTRY.get(cid, REGISTRY["warrior"])
	var info: Dictionary = (cls_entry.get(gender, cls_entry["male"]) as Dictionary).duplicate(true)
	if not explicit_variant.is_empty():
		var p := ClassCatalog.get_model_path(explicit_variant)
		if ResourceLoader.exists(p):
			info["variant"] = explicit_variant
			info["path"] = p
	return info
