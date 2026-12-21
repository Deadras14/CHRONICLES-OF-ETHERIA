class_name CharacterModelRegistry
extends RefCounted
## Centralized (class_id, appearance_type) -> Modular KayKit Adventurers Registry.
## Uses ONLY verified KayKit Adventurers 1.0 GLBs and shared-Skeleton3D modular
## head recombination (Rogue_Head long-haired mesh) where dedicated female torsos
## are not included in the KayKit Adventurers 1.0 pack.

const ROGUE_GLB := "res://assets/characters/kaykit_adventurers/Characters/gltf/Rogue.glb"
const KNIGHT_GLB := "res://assets/characters/kaykit_adventurers/Characters/gltf/Knight.glb"

const REGISTRY := {
	"warrior": {
		"male": {
			"variant": "knight",
			"path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Knight.glb",
			"head_source": "",
			"hide_hat_default": false,
			"dedicated_female_body": false,
		},
		"female": {
			"variant": "knight",
			"path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Knight.glb",
			"head_source": ROGUE_GLB,
			"head_node": "Rogue_Head",
			"replace_head": "Knight_Head",
			"hide_hat_default": true,
			"dedicated_female_body": false,
			"note": "Knight armor rig with modular KayKit Rogue_Head (long hair); dedicated female torso GLB not in KayKit 1.0.",
		},
	},
	"mage": {
		"male": {
			"variant": "mage",
			"path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Mage.glb",
			"head_source": "",
			"hide_hat_default": false,
			"dedicated_female_body": false,
		},
		"female": {
			"variant": "mage",
			"path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Mage.glb",
			"head_source": ROGUE_GLB,
			"head_node": "Rogue_Head",
			"replace_head": "Mage_Head",
			"hide_hat_default": false,
			"dedicated_female_body": false,
			"note": "Mage robe rig with modular KayKit Rogue_Head (long hair); dedicated female torso GLB not in KayKit 1.0.",
		},
	},
	"archer": {
		"male": {
			"variant": "rogue",
			"path": ROGUE_GLB,
			"head_source": KNIGHT_GLB,
			"head_node": "Knight_Head",
			"replace_head": "Rogue_Head",
			"hide_hat_default": false,
			"dedicated_female_body": false,
			"note": "Rogue body with short-haired Knight_Head for Male Ranger.",
		},
		"female": {
			"variant": "rogue",
			"path": ROGUE_GLB,
			"head_source": "",
			"hide_hat_default": false,
			"dedicated_female_body": false,
			"note": "Uses Rogue.glb (long-haired Rogue_Head) for Female Ranger.",
		},
	},
	"thief": {
		"male": {
			"variant": "rogue",
			"path": ROGUE_GLB,
			"head_source": KNIGHT_GLB,
			"head_node": "Knight_Head",
			"replace_head": "Rogue_Head",
			"hide_hat_default": false,
			"dedicated_female_body": false,
			"note": "Rogue body with short-haired Knight_Head for Male Rogue.",
		},
		"female": {
			"variant": "rogue",
			"path": ROGUE_GLB,
			"head_source": "",
			"hide_hat_default": false,
			"dedicated_female_body": false,
			"note": "Uses Rogue.glb (long-haired Rogue_Head) for Female Rogue.",
		},
	},
	"cleric": {
		"male": {
			"variant": "mage",
			"path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Mage.glb",
			"head_source": "",
			"hide_hat_default": true,
			"dedicated_female_body": false,
		},
		"female": {
			"variant": "mage",
			"path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Mage.glb",
			"head_source": ROGUE_GLB,
			"head_node": "Rogue_Head",
			"replace_head": "Mage_Head",
			"hide_hat_default": true,
			"dedicated_female_body": false,
			"note": "Cleric Sanctuary robe rig with modular KayKit Rogue_Head (long hair); dedicated female torso GLB not in KayKit 1.0.",
		},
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
		var allowed_variants: Array[String] = []
		match cid:
			"warrior": allowed_variants = ["knight", "barbarian"]
			"mage": allowed_variants = ["mage"]
			"archer": allowed_variants = ["rogue", "rogue_hooded"]
			"thief": allowed_variants = ["rogue_hooded", "rogue"]
			"cleric": allowed_variants = ["mage", "knight"]
		if allowed_variants.has(explicit_variant):
			var p := ClassCatalog.get_model_path(explicit_variant)
			if ResourceLoader.exists(p):
				info["variant"] = explicit_variant
				info["path"] = p
				if explicit_variant == "barbarian":
					info["replace_head"] = "Barbarian_Head"
				elif explicit_variant == "knight":
					info["replace_head"] = "Knight_Head"
				elif explicit_variant == "mage":
					info["replace_head"] = "Mage_Head"
				elif explicit_variant == "rogue_hooded":
					# Preserve the hood! Rogue_Head_Hooded is a single combined mesh in KayKit 1.0.
					info["head_source"] = ""
					info["replace_head"] = ""
				elif explicit_variant == "rogue":
					if gender == "male":
						info["head_source"] = KNIGHT_GLB
						info["head_node"] = "Knight_Head"
						info["replace_head"] = "Rogue_Head"
					else:
						info["head_source"] = ""
						info["replace_head"] = ""
	return info


static func apply_modular_head_if_needed(model: Node3D, resolved: Dictionary) -> void:
	## Recombines a compatible KayKit skinned head mesh (e.g. Rogue_Head) onto the target
	## Skeleton3D while preserving bone names, skin weights, and animations.
	if model == null or not is_instance_valid(model):
		return
	var skel := model.find_child("Skeleton3D", true, false) as Skeleton3D
	if skel == null:
		return

	# Remove previously injected modular head immediately (before queue_free) to avoid name collision
	var prev := skel.get_node_or_null("ModularHeadOverride")
	if prev != null:
		skel.remove_child(prev)
		prev.queue_free()

	var head_src := str(resolved.get("head_source", ""))
	if head_src.is_empty() or not ResourceLoader.exists(head_src):
		for hname in ["Rogue_Head", "Knight_Head", "Mage_Head", "Barbarian_Head", "Rogue_Head_Hooded"]:
			var orig_h := skel.get_node_or_null(hname) as MeshInstance3D
			if orig_h != null:
				orig_h.visible = true
		return

	var replace_name := str(resolved.get("replace_head", ""))
	if not replace_name.is_empty():
		var orig := skel.get_node_or_null(replace_name) as MeshInstance3D
		if orig != null:
			orig.visible = false

	var src_scene := load(head_src) as PackedScene
	if src_scene == null:
		return
	var src_inst := src_scene.instantiate()
	var src_mesh_node := src_inst.find_child(str(resolved.get("head_node", "Rogue_Head")), true, false) as MeshInstance3D
	if src_mesh_node != null and src_mesh_node.mesh != null:
		var cloned := MeshInstance3D.new()
		cloned.name = "ModularHeadOverride"
		cloned.mesh = src_mesh_node.mesh
		if src_mesh_node.skin != null:
			cloned.skin = src_mesh_node.skin
		cloned.transform = src_mesh_node.transform
		skel.add_child(cloned)
		cloned.skeleton = NodePath("..")
	src_inst.queue_free()

	if bool(resolved.get("hide_hat_default", false)):
		var head_attach := skel.find_child("head", true, false) as Node3D
		if head_attach != null:
			head_attach.visible = false
