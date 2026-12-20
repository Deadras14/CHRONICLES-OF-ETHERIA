class_name CharacterModelRegistry
extends RefCounted
## Centralized (class_id, appearance_type) -> Modular KayKit Adventurers Registry.
## Uses ONLY verified KayKit Adventurers 1.0 GLBs and shared-Skeleton3D modular
## head recombination (Rogue_Head long-haired mesh) where dedicated female torsos
## are not included in the KayKit Adventurers 1.0 pack.

const ROGUE_GLB := "res://assets/characters/kaykit_adventurers/Characters/gltf/Rogue.glb"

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
			"variant": "rogue_hooded",
			"path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Rogue_Hooded.glb",
			"head_source": "",
			"hide_hat_default": false,
			"dedicated_female_body": false,
		},
		"female": {
			"variant": "rogue",
			"path": ROGUE_GLB,
			"head_source": "",
			"hide_hat_default": false,
			"dedicated_female_body": false,
			"note": "Uses Rogue.glb (long hair Rogue_Head); dedicated female torso GLB not in KayKit 1.0.",
		},
	},
	"thief": {
		"male": {
			"variant": "rogue_hooded",
			"path": "res://assets/characters/kaykit_adventurers/Characters/gltf/Rogue_Hooded.glb",
			"head_source": "",
			"hide_hat_default": false,
			"dedicated_female_body": false,
		},
		"female": {
			"variant": "rogue",
			"path": ROGUE_GLB,
			"head_source": "",
			"hide_hat_default": false,
			"dedicated_female_body": false,
			"note": "Uses Rogue.glb (long hair Rogue_Head); dedicated female torso GLB not in KayKit 1.0.",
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
				info["replace_head"] = "Rogue_Head_Hooded"
				if gender == "female":
					info["head_source"] = ROGUE_GLB
			elif explicit_variant == "rogue":
				info["head_source"] = ""
	return info


static func apply_modular_head_if_needed(model: Node3D, resolved: Dictionary) -> void:
	## Recombines a compatible KayKit skinned head mesh (e.g. Rogue_Head) onto the target
	## Skeleton3D while preserving bone names, skin weights, and animations.
	if model == null or not is_instance_valid(model):
		return
	var head_src := str(resolved.get("head_source", ""))
	if head_src.is_empty() or not ResourceLoader.exists(head_src):
		return
	var skel := model.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	if skel == null:
		return

	# Remove previously injected modular head if any
	var prev := skel.get_node_or_null("ModularFemaleHead")
	if prev != null:
		prev.queue_free()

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
		cloned.name = "ModularFemaleHead"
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
