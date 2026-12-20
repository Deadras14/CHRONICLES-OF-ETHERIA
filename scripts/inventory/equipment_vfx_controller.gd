class_name EquipmentVfxController
extends RefCounted

## Attaches enhancement (+0..+10) and Legendary rarity visual effects directly
## onto equipped weapon/shield/armor attachment bones on any KayKit model.
## Keeps rarity identity separate from enhancement level and cleans up cleanly.

const VFX_NODE_PREFIX := "EquipVfx_"


static func apply_equipment_vfx(model: Node3D, equipped: Dictionary) -> void:
	if model == null or not is_instance_valid(model):
		return
	var skel := model.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	if skel == null:
		return

	clear_equipment_vfx(skel)

	# 1. Main Hand & Off Hand equipment attachment VFX
	var slot_bones := {"main_hand": "handslot_r", "off_hand": "handslot_l"}
	for slot_name in slot_bones.keys():
		if not equipped.has(slot_name):
			continue
		var entry: Dictionary = _normalize_entry(equipped[slot_name])
		var item := ItemCatalog.get_item(str(entry["item_id"]))
		if item == null:
			continue
		var enh := int(entry["enhancement_level"])
		var is_legendary := item.rarity == "legendary"
		if enh <= 0 and not is_legendary:
			continue
		var bone_attach := skel.find_child(slot_bones[slot_name], true, false) as BoneAttachment3D
		if bone_attach != null:
			_attach_vfx_node(bone_attach, "Slot_" + slot_name, enh, is_legendary, Vector3(0.0, 0.32, 0.0), 0.22)

	# 2. Armor / Accessory subtle chest/shoulder aura (highest armor enhancement or Legendary armor)
	var best_armor_enh := 0
	var has_legendary_armor := false
	for armor_slot in ["head", "chest", "legs", "hands", "feet", "necklace", "ring_1", "ring_2"]:
		if not equipped.has(armor_slot):
			continue
		var entry: Dictionary = _normalize_entry(equipped[armor_slot])
		var item := ItemCatalog.get_item(str(entry["item_id"]))
		if item == null:
			continue
		best_armor_enh = maxi(best_armor_enh, int(entry["enhancement_level"]))
		if item.rarity == "legendary":
			has_legendary_armor = true

	if best_armor_enh >= 4 or has_legendary_armor:
		var chest_bone := skel.find_child("chest", true, false) as BoneAttachment3D
		var target_parent: Node3D = chest_bone if chest_bone != null else skel
		_attach_vfx_node(target_parent, "ArmorAura", best_armor_enh, has_legendary_armor, Vector3(0.0, 0.95 if chest_bone == null else 0.15, 0.0), 0.42)


static func clear_equipment_vfx(root_node: Node) -> void:
	if root_node == null or not is_instance_valid(root_node):
		return
	for child in root_node.get_children():
		if String(child.name).begins_with(VFX_NODE_PREFIX):
			child.queue_free()
		else:
			clear_equipment_vfx(child)


static func _attach_vfx_node(parent: Node3D, tag: String, enh: int, is_legendary: bool, local_pos: Vector3, radius: float) -> void:
	var holder := Node3D.new()
	holder.name = VFX_NODE_PREFIX + tag
	holder.position = local_pos
	parent.add_child(holder)

	var tier := EnhancementRules.get_visual_tier(enh)
	var primary: Color = tier["color"] if enh > 0 else Color(1.0, 0.84, 0.28)
	var secondary: Color = tier["secondary"] if enh > 0 else Color(1.0, 0.95, 0.65)
	var intensity := float(tier["intensity"])

	# Subtle glowing core/ring (never oversized spheres, never obscuring the character)
	if enh >= 1 or is_legendary:
		var ring := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = radius * 0.78
		torus.outer_radius = radius * 0.92
		torus.rings = 20
		torus.ring_segments = 6
		ring.mesh = torus
		var rmat := StandardMaterial3D.new()
		rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		rmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		var ring_col := Color(1.0, 0.86, 0.28) if is_legendary and enh == 0 else primary
		rmat.albedo_color = Color(ring_col.r, ring_col.g, ring_col.b, clampf(0.32 + intensity * 0.22, 0.35, 0.85))
		ring.material_override = rmat
		holder.add_child(ring)

		var tw := holder.create_tween().set_loops()
		tw.tween_property(ring, "rotation:y", TAU, 2.6 if not is_legendary else 1.8).as_relative()

	# Legendary animated golden crest emblem (distinct from enhancement level)
	if is_legendary:
		var crest := MeshInstance3D.new()
		var prism := PrismMesh.new()
		prism.size = Vector3(0.11, 0.22, 0.11)
		crest.mesh = prism
		crest.position = Vector3(0.0, 0.16, 0.0)
		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		cmat.albedo_color = Color(1.0, 0.88, 0.32, 0.85)
		crest.material_override = cmat
		holder.add_child(crest)

		var ctw := holder.create_tween().set_loops()
		ctw.tween_property(crest, "position:y", 0.24, 0.9).set_trans(Tween.TRANS_SINE)
		ctw.tween_property(crest, "position:y", 0.12, 0.9).set_trans(Tween.TRANS_SINE)

	# Controlled particle emitter for +4..+10 or Legendary
	var p_count := int(tier["particles"])
	if is_legendary and p_count < 12:
		p_count = 12
	if p_count > 0:
		var gpu := GPUParticles3D.new()
		gpu.amount = p_count
		gpu.lifetime = 1.25
		var pmat := ParticleProcessMaterial.new()
		pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
		pmat.emission_ring_radius = radius
		pmat.emission_ring_inner_radius = radius * 0.3
		pmat.emission_ring_height = 0.12
		pmat.emission_ring_axis = Vector3.UP
		pmat.direction = Vector3(0.0, 1.0, 0.0)
		pmat.spread = 28.0
		pmat.initial_velocity_min = 0.25
		pmat.initial_velocity_max = 0.65
		pmat.gravity = Vector3.ZERO
		pmat.scale_min = 0.03
		pmat.scale_max = 0.075
		pmat.color = secondary if enh >= 7 else (Color(1.0, 0.86, 0.30) if is_legendary else primary)
		gpu.process_material = pmat

		var spark := PrismMesh.new()
		spark.size = Vector3(0.28, 0.48, 0.28)
		var smat := StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		smat.albedo_color = pmat.color
		spark.material = smat
		gpu.draw_pass_1 = spark
		holder.add_child(gpu)


static func _normalize_entry(val: Variant) -> Dictionary:
	if val is Dictionary:
		return {
			"item_id": str(val.get("item_id", "")),
			"enhancement_level": int(val.get("enhancement_level", 0)),
		}
	return {"item_id": str(val), "enhancement_level": 0}
