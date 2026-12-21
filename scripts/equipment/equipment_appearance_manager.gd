class_name EquipmentAppearanceManager
extends RefCounted
## Dynamic 3D Equipment Appearance & +0..+10 Enhancement VFX Manager.
## Attaches all 10 Armor_Demo_Pack static GLB models to verified KayKit Adventurer
## Skeleton3D bones (head, chest, hips, hand.l/hand.r, foot.l/foot.r), prevents
## duplicate meshes, restores base appearance on unequip, and attaches per-slot
## +7 Cyan, +8 Violet, +9 Gold, and +10 Gold/Crimson enhancement VFX.

const ARMOR_NODE_PREFIX := "DynamicArmor_"

const ARMOR_PACK_CATALOG := {
	"armor_fire_demon_helm": {
		"item_id": "armor_fire_demon_helm",
		"name": "Demonflame Horned Helm",
		"slot": "head",
		"glb": "res://assets/equipment/armor_demo_pack/helmets/fire_demon_horned_helm_01.glb",
		"rarity": "epic",
		"set_id": "set_dragon_knight",
		"allowed_classes": ["warrior", "thief"],
		"job_tier": 2,
		"stats": {"defense": 22, "hp": 110, "str": 6, "vit": 5},
		"attachments": [
			{"bone": "head", "pos": Vector3(0.0, 0.08, 0.02), "rot_deg": Vector3(0.0, 180.0, 0.0), "scale": Vector3(1.85, 1.85, 1.85)},
		],
	},
	"armor_frost_plate_chest": {
		"item_id": "armor_frost_plate_chest",
		"name": "Frostguard Plate Cuirass",
		"slot": "chest",
		"glb": "res://assets/equipment/armor_demo_pack/chest/frost_blue_plate_chest_01.glb",
		"rarity": "rare",
		"set_id": "set_dragon_knight",
		"allowed_classes": ["warrior", "cleric"],
		"job_tier": 1,
		"stats": {"defense": 30, "hp": 150, "vit": 7},
		"attachments": [
			{"bone": "chest", "pos": Vector3(0.0, -0.36, 0.02), "rot_deg": Vector3(0.0, 180.0, 0.0), "scale": Vector3(1.38, 1.32, 1.42)},
		],
	},
	"armor_elven_leaf_chest": {
		"item_id": "armor_elven_leaf_chest",
		"name": "Verdant Leaf Brigandine",
		"slot": "chest",
		"glb": "res://assets/equipment/armor_demo_pack/chest/elven_leaf_chest_armor_01.glb",
		"rarity": "rare",
		"set_id": "set_verdant_ranger",
		"allowed_classes": ["archer", "thief", "mage"],
		"job_tier": 1,
		"stats": {"defense": 18, "hp": 85, "agi": 6, "dex": 6},
		"attachments": [
			{"bone": "chest", "pos": Vector3(0.0, -0.36, 0.02), "rot_deg": Vector3(0.0, 180.0, 0.0), "scale": Vector3(1.42, 1.32, 1.42)},
		],
	},
	"armor_fire_flame_gauntlets": {
		"item_id": "armor_fire_flame_gauntlets",
		"name": "Emberforge War Gauntlets",
		"slot": "hands",
		"glb": "res://assets/equipment/armor_demo_pack/gloves/fire_flame_gauntlet_01.glb",
		"rarity": "epic",
		"set_id": "set_dragon_knight",
		"allowed_classes": ["warrior", "thief", "archer"],
		"job_tier": 2,
		"stats": {"attack": 18, "defense": 14, "str": 5, "crit_rate": 4},
		"attachments": [
			{"bone": "hand.r", "pos": Vector3(0.0, -0.10, 0.0), "rot_deg": Vector3(0.0, 0.0, 0.0), "scale": Vector3(1.25, 1.25, 1.25)},
			{"bone": "hand.l", "pos": Vector3(0.0, -0.10, 0.0), "rot_deg": Vector3(0.0, 0.0, 0.0), "scale": Vector3(-1.25, 1.25, 1.25)},
		],
	},
	"armor_wizard_star_boots": {
		"item_id": "armor_wizard_star_boots",
		"name": "Astral Starweaver Boots",
		"slot": "feet",
		"glb": "res://assets/equipment/armor_demo_pack/boots/wizard_pointed_star_boot_01.glb",
		"rarity": "rare",
		"set_id": "set_celestial_mage",
		"allowed_classes": ["mage", "cleric"],
		"job_tier": 1,
		"stats": {"magic_attack": 16, "sp": 75, "int": 6, "move_speed": 1},
		"attachments": [
			{"bone": "foot.r", "pos": Vector3(0.0, -0.06, 0.04), "rot_deg": Vector3(0.0, 180.0, 0.0), "scale": Vector3(1.35, 1.35, 1.35)},
			{"bone": "foot.l", "pos": Vector3(0.0, -0.06, 0.04), "rot_deg": Vector3(0.0, 180.0, 0.0), "scale": Vector3(-1.35, 1.35, 1.35)},
		],
	},
	"armor_golden_royal_boots": {
		"item_id": "armor_golden_royal_boots",
		"name": "Sovereign Golden Greaves",
		"slot": "feet",
		"glb": "res://assets/equipment/armor_demo_pack/boots/golden_royal_boot_01.glb",
		"rarity": "legendary",
		"set_id": "set_dragon_knight",
		"allowed_classes": ["warrior", "cleric", "archer"],
		"job_tier": 2,
		"stats": {"defense": 26, "hp": 140, "vit": 8, "move_speed": 2},
		"attachments": [
			{"bone": "foot.r", "pos": Vector3(0.0, -0.06, 0.04), "rot_deg": Vector3(0.0, 180.0, 0.0), "scale": Vector3(1.38, 1.38, 1.38)},
			{"bone": "foot.l", "pos": Vector3(0.0, -0.06, 0.04), "rot_deg": Vector3(0.0, 180.0, 0.0), "scale": Vector3(-1.38, 1.38, 1.38)},
		],
	},
	"armor_fire_ember_belt": {
		"item_id": "armor_fire_ember_belt",
		"name": "Cinderheart Runic Belt",
		"slot": "belt",
		"glb": "res://assets/equipment/armor_demo_pack/belts/fire_ember_belt_01.glb",
		"rarity": "epic",
		"set_id": "set_dragon_knight",
		"allowed_classes": ["warrior", "mage"],
		"job_tier": 2,
		"stats": {"hp": 95, "defense": 14, "str": 4, "int": 4},
		"attachments": [
			{"bone": "hips", "pos": Vector3(0.0, 0.02, 0.0), "rot_deg": Vector3(0.0, 180.0, 0.0), "scale": Vector3(1.52, 1.52, 1.52)},
		],
	},
	"armor_leather_brass_belt": {
		"item_id": "armor_leather_brass_belt",
		"name": "Adventurer's Brass-Buckle Belt",
		"slot": "belt",
		"glb": "res://assets/equipment/armor_demo_pack/belts/leather_belt_brass_buckle_01.glb",
		"rarity": "uncommon",
		"set_id": "",
		"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
		"job_tier": 1,
		"stats": {"hp": 45, "defense": 8, "vit": 3},
		"attachments": [
			{"bone": "hips", "pos": Vector3(0.0, 0.02, 0.0), "rot_deg": Vector3(0.0, 180.0, 0.0), "scale": Vector3(1.48, 1.48, 1.48)},
		],
	},
	"armor_necromancer_cape": {
		"item_id": "armor_necromancer_cape",
		"name": "Voidweaver Amethyst Cape",
		"slot": "cape",
		"glb": "res://assets/equipment/armor_demo_pack/capes/necromancer_purple_cape_01.glb",
		"rarity": "epic",
		"set_id": "set_celestial_mage",
		"allowed_classes": ["mage", "thief", "cleric"],
		"job_tier": 2,
		"stats": {"magic_attack": 24, "magic_defense": 18, "sp": 90, "int": 7},
		"attachments": [
			{"bone": "chest", "pos": Vector3(0.0, -0.62, -0.20), "rot_deg": Vector3(0.0, 180.0, 0.0), "scale": Vector3(1.42, 1.42, 1.42)},
		],
	},
	"armor_hooded_traveler_cloak": {
		"item_id": "armor_hooded_traveler_cloak",
		"name": "Frontier Traveler's Hooded Cloak",
		"slot": "cape",
		"glb": "res://assets/equipment/armor_demo_pack/capes/hooded_traveler_cloak_01.glb",
		"rarity": "rare",
		"set_id": "set_verdant_ranger",
		"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
		"job_tier": 1,
		"stats": {"defense": 12, "magic_defense": 12, "agi": 5, "dex": 4},
		"attachments": [
			{"bone": "chest", "pos": Vector3(0.0, -0.62, -0.18), "rot_deg": Vector3(0.0, 180.0, 0.0), "scale": Vector3(1.40, 1.40, 1.40)},
		],
	},
	# --- Authoritative GM Sovereign Legendary Set (verified Armor_Demo_Pack GLB attachments) ---
	# Note: arm_sovereign_legs_legendary has no standalone leg GLB in Armor_Demo_Pack (no fake mesh created).
	"arm_sovereign_helm_legendary": {
		"item_id": "arm_sovereign_helm_legendary",
		"name": "Sovereign Crown of Etheria",
		"slot": "head",
		"glb": "res://assets/equipment/armor_demo_pack/helmets/fire_demon_horned_helm_01.glb",
		"rarity": "legendary",
		"set_id": "set_dragon_knight",
		"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
		"job_tier": 2,
		"stats": {"defense": 48, "magic_defense": 36, "hp": 320, "str": 14, "vit": 12},
		"attachments": [
			{"bone": "head", "pos": Vector3(0.0, 0.28, 0.02), "rot_deg": Vector3(0.0, 180.0, 0.0), "scale": Vector3(2.40, 2.40, 2.40)},
		],
	},
	"arm_sovereign_chest_legendary": {
		"item_id": "arm_sovereign_chest_legendary",
		"name": "Sovereign Aegis Cuirass",
		"slot": "chest",
		"glb": "res://assets/equipment/armor_demo_pack/chest/frost_blue_plate_chest_01.glb",
		"rarity": "legendary",
		"set_id": "set_dragon_knight",
		"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
		"job_tier": 2,
		"stats": {"defense": 68, "magic_defense": 48, "hp": 480, "str": 16, "vit": 18},
		"attachments": [
			{"bone": "chest", "pos": Vector3(0.0, -0.22, 0.05), "rot_deg": Vector3(0.0, 180.0, 0.0), "scale": Vector3(1.92, 1.78, 1.98)},
		],
	},
	"arm_sovereign_gloves_legendary": {
		"item_id": "arm_sovereign_gloves_legendary",
		"name": "Sovereign Gauntlets of Valor",
		"slot": "hands",
		"glb": "res://assets/equipment/armor_demo_pack/gloves/fire_flame_gauntlet_01.glb",
		"rarity": "legendary",
		"set_id": "set_dragon_knight",
		"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
		"job_tier": 2,
		"stats": {"attack": 42, "defense": 32, "str": 12, "crit_rate": 8},
		"attachments": [
			{"bone": "hand.r", "pos": Vector3(0.0, -0.10, 0.0), "rot_deg": Vector3(0.0, 0.0, 0.0), "scale": Vector3(1.28, 1.28, 1.28)},
			{"bone": "hand.l", "pos": Vector3(0.0, -0.10, 0.0), "rot_deg": Vector3(0.0, 0.0, 0.0), "scale": Vector3(-1.28, 1.28, 1.28)},
		],
	},
	"arm_sovereign_belt_legendary": {
		"item_id": "arm_sovereign_belt_legendary",
		"name": "Sovereign Waistguard of Stability",
		"slot": "belt",
		"glb": "res://assets/equipment/armor_demo_pack/belts/fire_ember_belt_01.glb",
		"rarity": "legendary",
		"set_id": "set_dragon_knight",
		"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
		"job_tier": 2,
		"stats": {"hp": 220, "defense": 30, "str": 10, "vit": 10},
		"attachments": [
			{"bone": "hips", "pos": Vector3(0.0, 0.02, 0.0), "rot_deg": Vector3(0.0, 180.0, 0.0), "scale": Vector3(1.54, 1.54, 1.54)},
		],
	},
	"arm_sovereign_cape_legendary": {
		"item_id": "arm_sovereign_cape_legendary",
		"name": "Mantle of the Five Guardians",
		"slot": "cape",
		"glb": "res://assets/equipment/armor_demo_pack/capes/necromancer_purple_cape_01.glb",
		"rarity": "legendary",
		"set_id": "set_dragon_knight",
		"allowed_classes": ["warrior", "mage", "archer", "thief", "cleric"],
		"job_tier": 2,
		"stats": {"defense": 28, "magic_defense": 34, "sp": 140, "agi": 10},
		"attachments": [
			{"bone": "chest", "pos": Vector3(0.0, -0.62, -0.20), "rot_deg": Vector3(0.0, 180.0, 0.0), "scale": Vector3(1.44, 1.44, 1.44)},
		],
	},
}

const ENHANCEMENT_TIERS := {
	0: {"label": "+0", "color": Color(0, 0, 0, 0), "energy": 0.0, "particles": 0},
	1: {"label": "+1", "color": Color(0.88, 0.90, 0.96), "energy": 0.35, "particles": 0},
	2: {"label": "+2", "color": Color(0.88, 0.90, 0.96), "energy": 0.45, "particles": 0},
	3: {"label": "+3", "color": Color(0.92, 0.94, 1.00), "energy": 0.55, "particles": 0},
	4: {"label": "+4", "color": Color(0.38, 0.58, 1.00), "energy": 0.85, "particles": 6},
	5: {"label": "+5", "color": Color(0.45, 0.48, 1.00), "energy": 1.00, "particles": 8},
	6: {"label": "+6", "color": Color(0.58, 0.38, 1.00), "energy": 1.20, "particles": 10},
	7: {"label": "+7", "color": Color(0.18, 0.92, 1.00), "energy": 1.65, "particles": 16},
	8: {"label": "+8", "color": Color(0.72, 0.28, 1.00), "energy": 2.05, "particles": 22},
	9: {"label": "+9", "color": Color(1.00, 0.82, 0.22), "energy": 2.45, "particles": 28},
	10: {"label": "+10", "color": Color(1.00, 0.32, 0.18), "energy": 2.95, "particles": 36},
}

static var _scene_cache: Dictionary = {}


static func get_armor_def(item_id: String) -> Dictionary:
	return ARMOR_PACK_CATALOG.get(item_id, {})


static func is_class_compatible(item_id: String, class_id: String) -> bool:
	var def := get_armor_def(item_id)
	if def.is_empty():
		return true
	var allowed: Array = def.get("allowed_classes", [])
	return allowed.is_empty() or allowed.has(class_id.to_lower())


static func clear_equipped_appearance(character_model: Node3D) -> void:
	if character_model == null or not is_instance_valid(character_model):
		return
	var skel := _find_skeleton(character_model)
	if skel == null:
		return
	for ch in skel.get_children():
		if ch.name.begins_with(ARMOR_NODE_PREFIX):
			ch.queue_free()


static func apply_equipped_appearance(character_model: Node3D, equipped: Dictionary) -> Dictionary:
	## Attaches all equipped 3D armor GLBs to verified Skeleton3D bones and applies
	## +0..+10 enhancement visual effects. Returns a report of attached nodes.
	var report := {"attached_slots": [], "attached_nodes": 0, "enhanced_vfx_slots": []}
	if character_model == null or not is_instance_valid(character_model):
		return report

	clear_equipped_appearance(character_model)
	var skel := _find_skeleton(character_model)
	if skel == null:
		return report

	# Hide built-in Knight_Helmet when an actual 3D head armor piece is equipped (restored on clear)
	var has_custom_helm := equipped.has("head") and not get_armor_def(str(equipped["head"].get("item_id", "")) if equipped["head"] is Dictionary else str(equipped["head"])).is_empty()
	for m in character_model.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi != null and mi.name.to_lower().contains("helmet"):
			mi.visible = not has_custom_helm

	for slot_name in equipped.keys():
		var entry: Variant = equipped[slot_name]
		var item_id := str(entry.get("item_id", "")) if entry is Dictionary else str(entry)
		var enh_lvl := clampi(int(entry.get("enhancement_level", 0)) if entry is Dictionary else 0, 0, 10)
		var def := get_armor_def(item_id)
		if def.is_empty():
			continue

		var glb_path := str(def["glb"])
		var packed := _load_cached_scene(glb_path)
		if packed == null:
			continue

		var attachments: Array = def.get("attachments", [])
		var idx := 0
		for att in attachments:
			var bone_name := str(att["bone"])
			if skel.find_bone(bone_name) < 0:
				continue
			var ba := BoneAttachment3D.new()
			ba.name = "%s%s_%d" % [ARMOR_NODE_PREFIX, slot_name, idx]
			ba.bone_name = bone_name
			skel.add_child(ba)

			var mesh_inst := packed.instantiate() as Node3D
			if mesh_inst != null:
				mesh_inst.position = att["pos"]
				mesh_inst.rotation_degrees = att["rot_deg"]
				mesh_inst.scale = att["scale"]
				ba.add_child(mesh_inst)
				if enh_lvl > 0:
					_apply_enhancement_vfx_to_attachment(ba, mesh_inst, slot_name, enh_lvl)
					if enh_lvl >= 7 and not report["enhanced_vfx_slots"].has(slot_name):
						report["enhanced_vfx_slots"].append(slot_name)
				report["attached_nodes"] = int(report["attached_nodes"]) + 1
			idx += 1

		if idx > 0:
			report["attached_slots"].append(slot_name)

	# Also run existing EquipmentVfxController for weapons/shields & REEBOO armor_up aura
	EquipmentVfxController.apply_equipment_vfx(character_model, equipped)
	return report


static func build_appearance_snapshot(equipped: Dictionary) -> Dictionary:
	## Compact authoritative network snapshot for multiplayer appearance sync.
	var snap := {}
	for slot_name in equipped.keys():
		var entry: Variant = equipped[slot_name]
		var item_id := str(entry.get("item_id", "")) if entry is Dictionary else str(entry)
		var enh := clampi(int(entry.get("enhancement_level", 0)) if entry is Dictionary else 0, 0, 10)
		if not item_id.is_empty():
			snap[slot_name] = {"item_id": item_id, "enhancement_level": enh}
	return snap


static func _apply_enhancement_vfx_to_attachment(ba: BoneAttachment3D, mesh_root: Node3D, slot_name: String, enh_lvl: int) -> void:
	var tier: Dictionary = ENHANCEMENT_TIERS.get(enh_lvl, ENHANCEMENT_TIERS[0])
	var col: Color = tier["color"]
	var energy: float = float(tier["energy"])
	if energy <= 0.0:
		return

	# Subtle rim-emissive overlay material on the armor mesh itself
	var overlay := StandardMaterial3D.new()
	overlay.albedo_color = Color(col.r, col.g, col.b, 0.14 if enh_lvl < 7 else 0.24)
	overlay.emission_enabled = true
	overlay.emission = col
	overlay.emission_energy_multiplier = energy
	overlay.rim_enabled = true
	overlay.rim = 0.85
	overlay.rim_tint = 1.0
	overlay.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	overlay.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_apply_overlay_recursive(mesh_root, overlay)

	# Slot-tailored +7..+10 aura & runic accents
	if enh_lvl >= 7:
		var glow_light := OmniLight3D.new()
		glow_light.name = "EnhLight"
		glow_light.light_color = col
		glow_light.light_energy = 0.45 + float(enh_lvl - 7) * 0.25
		glow_light.omni_range = 1.8 if slot_name in ["chest", "cape"] else 1.1
		glow_light.position = Vector3(0.0, 0.15, 0.0)
		ba.add_child(glow_light)

	if enh_lvl >= 8:
		var halo := MeshInstance3D.new()
		halo.name = "EnhRuneHalo"
		var torus := TorusMesh.new()
		var r := 0.24 if slot_name in ["head", "hands", "feet"] else 0.42
		torus.inner_radius = r * 0.88
		torus.outer_radius = r
		halo.mesh = torus
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = Color(col.r, col.g, col.b, 0.65)
		hmat.emission_enabled = true
		hmat.emission = Color(1.0, 0.84, 0.28) if enh_lvl == 10 else col
		hmat.emission_energy_multiplier = 2.4 if enh_lvl == 10 else 1.7
		hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		halo.material_override = hmat
		halo.position = Vector3(0.0, 0.20 if slot_name == "head" else 0.05, 0.0)
		ba.add_child(halo)


static func _apply_overlay_recursive(n: Node, mat: Material) -> void:
	if n is MeshInstance3D:
		(n as MeshInstance3D).material_overlay = mat
	for ch in n.get_children():
		_apply_overlay_recursive(ch, mat)


static func _load_cached_scene(path: String) -> PackedScene:
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	if ps != null:
		_scene_cache[path] = ps
	return ps


static func _find_skeleton(root_node: Node) -> Skeleton3D:
	if root_node is Skeleton3D:
		return root_node as Skeleton3D
	var direct := root_node.get_node_or_null("Rig/Skeleton3D")
	if direct is Skeleton3D:
		return direct as Skeleton3D
	for ch in root_node.get_children():
		var found := _find_skeleton(ch)
		if found != null:
			return found
	return null
