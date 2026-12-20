class_name EquipmentVfxController
extends RefCounted

## Attaches +0..+10 enhancement and Legendary rarity visual effects directly
## onto equipped weapon, shield, helmet, chest, glove, boot, and accessory meshes/bones.
## Reuses REEBOO Stylized Status Effects (armor_up.tscn, vfx_add.gdshader, noise_soft.png)
## and keeps rarity identity independent from enhancement tier.

const VFX_NODE_PREFIX := "EquipVfx_"
const OVERLAY_SHADER_PATH := "res://assets/shaders/equipment_enhancement_overlay.gdshader"
const NOISE_TEX_PATH := "res://addons/reeboo_vfx/textures/noise_soft.png"
const REEBOO_ARMOR_UP_PATH := "res://addons/reeboo_vfx/status_effects/armor_up.tscn"
const REEBOO_ADD_SHADER_PATH := "res://addons/reeboo_vfx/shaders/vfx_add.gdshader"

static var _overlay_cache: Dictionary = {}
static var _overlay_shader: Shader
static var _noise_tex: Texture2D
static var _armor_up_scene: PackedScene
static var _particle_shader: Shader
static var _quad_mesh_cache: Dictionary = {}


static func apply_equipment_vfx(model: Node3D, equipped: Dictionary) -> void:
	if model == null or not is_instance_valid(model):
		return
	clear_equipment_vfx(model)

	var skel := model.get_node_or_null("Rig/Skeleton3D") as Skeleton3D
	if skel == null:
		return

	# 1. Main Hand & Off Hand weapons / shields (BoneAttachment3D + visible MeshInstance3D overlay)
	var hand_slots := {"main_hand": "handslot_r", "off_hand": "handslot_l"}
	for slot_name in hand_slots.keys():
		var info := _get_slot_info(equipped, slot_name)
		if info.is_empty():
			continue
		var enh := int(info["enh"])
		var rarity := str(info["rarity"])
		var is_leg := rarity == "legendary"
		if enh <= 0 and not is_leg:
			continue
		var bone_attach := skel.find_child(hand_slots[slot_name], true, false) as BoneAttachment3D
		if bone_attach != null:
			var overlay_mat := _get_overlay_material(enh, rarity)
			for child in bone_attach.get_children():
				if child is MeshInstance3D and (child as MeshInstance3D).visible:
					(child as MeshInstance3D).material_overlay = overlay_mat
			if enh >= 4 or is_leg:
				_attach_particle_emitter(bone_attach, "Slot_" + slot_name, enh, is_leg, Vector3(0.0, 0.28, 0.0), 0.20)

	# 2. Helmet (head BoneAttachment3D or dynamic "head" bone)
	var head_info := _get_slot_info(equipped, "head")
	if not head_info.is_empty():
		var h_enh := int(head_info["enh"])
		var h_rar := str(head_info["rarity"])
		var h_leg := h_rar == "legendary"
		if h_enh > 0 or h_leg:
			var head_attach := skel.find_child("head", true, false) as BoneAttachment3D
			if head_attach != null:
				var overlay_mat := _get_overlay_material(h_enh, h_rar)
				for child in head_attach.get_children():
					if child is MeshInstance3D and (child as MeshInstance3D).visible:
						(child as MeshInstance3D).material_overlay = overlay_mat
			if h_enh >= 4 or h_leg:
				var target_head := head_attach if head_attach != null else _get_or_create_bone_attach(skel, "head")
				if target_head != null:
					_attach_particle_emitter(target_head, "Slot_head", h_enh, h_leg, Vector3(0.0, 0.26, 0.0), 0.18)

	# 3. Chest Armor (*_Body + chest BoneAttachment3D)
	var chest_info := _get_slot_info(equipped, "chest")
	if not chest_info.is_empty():
		var c_enh := int(chest_info["enh"])
		var c_rar := str(chest_info["rarity"])
		var c_leg := c_rar == "legendary"
		if c_enh > 0 or c_leg:
			var overlay_mat := _get_overlay_material(c_enh, c_rar)
			_apply_overlay_to_matching_meshes(skel, "_Body", overlay_mat)
			var chest_attach := skel.find_child("chest", true, false) as BoneAttachment3D
			if chest_attach != null:
				for child in chest_attach.get_children():
					if child is MeshInstance3D and (child as MeshInstance3D).visible:
						(child as MeshInstance3D).material_overlay = overlay_mat
				if c_enh >= 4 or c_leg:
					_attach_particle_emitter(chest_attach, "Slot_chest", c_enh, c_leg, Vector3(0.0, 0.10, 0.0), 0.28)

	# 4. Gloves / Hands (*_ArmLeft, *_ArmRight + hand.l / hand.r bones)
	var hands_info := _get_slot_info(equipped, "hands")
	if not hands_info.is_empty():
		var g_enh := int(hands_info["enh"])
		var g_rar := str(hands_info["rarity"])
		var g_leg := g_rar == "legendary"
		if g_enh > 0 or g_leg:
			var overlay_mat := _get_overlay_material(g_enh, g_rar)
			_apply_overlay_to_matching_meshes(skel, "_ArmLeft", overlay_mat)
			_apply_overlay_to_matching_meshes(skel, "_ArmRight", overlay_mat)
			if g_enh >= 4 or g_leg:
				for bname in ["hand.l", "hand.r"]:
					var ba := _get_or_create_bone_attach(skel, bname)
					if ba != null:
						_attach_particle_emitter(ba, "Slot_hands_" + bname, g_enh, g_leg, Vector3.ZERO, 0.12)

	# 5. Legs & Boots (*_LegLeft, *_LegRight + foot.l / foot.r bones)
	var legs_info := _get_slot_info(equipped, "legs")
	var feet_info := _get_slot_info(equipped, "feet")
	var leg_enh := maxi(int(legs_info.get("enh", 0)), int(feet_info.get("enh", 0)))
	var leg_leg := str(legs_info.get("rarity", "")) == "legendary" or str(feet_info.get("rarity", "")) == "legendary"
	var leg_rar := str(feet_info.get("rarity", legs_info.get("rarity", "common")))
	if leg_enh > 0 or leg_leg:
		var overlay_mat := _get_overlay_material(leg_enh, leg_rar)
		_apply_overlay_to_matching_meshes(skel, "_LegLeft", overlay_mat)
		_apply_overlay_to_matching_meshes(skel, "_LegRight", overlay_mat)
		var f_enh := int(feet_info.get("enh", 0))
		var f_leg := str(feet_info.get("rarity", "")) == "legendary"
		if f_enh >= 4 or f_leg:
			for bname in ["foot.l", "foot.r"]:
				var ba := _get_or_create_bone_attach(skel, bname)
				if ba != null:
					_attach_particle_emitter(ba, "Slot_feet_" + bname, f_enh, f_leg, Vector3(0.0, 0.04, 0.0), 0.12)

	# 6. Accessories (necklace -> chest, ring_1 -> hand.l, ring_2 -> hand.r) at +7..+10 or Legendary
	var acc_map := {"necklace": "chest", "ring_1": "hand.l", "ring_2": "hand.r"}
	for acc_slot in acc_map.keys():
		var a_info := _get_slot_info(equipped, acc_slot)
		if a_info.is_empty():
			continue
		var a_enh := int(a_info["enh"])
		var a_leg := str(a_info["rarity"]) == "legendary"
		if a_enh >= 7 or a_leg:
			var ba := skel.find_child(acc_map[acc_slot], true, false) as BoneAttachment3D
			if ba == null:
				ba = _get_or_create_bone_attach(skel, acc_map[acc_slot])
			if ba != null:
				_attach_particle_emitter(ba, "Slot_" + acc_slot, a_enh, a_leg, Vector3.ZERO, 0.10)

	# 7. Adapted REEBOO Armor Up Foundation (+7 to +10 armor or Legendary armor)
	var best_armor_enh := 0
	var has_legendary_armor := false
	for armor_slot in ["head", "chest", "legs", "hands", "feet"]:
		var a_info := _get_slot_info(equipped, armor_slot)
		if a_info.is_empty():
			continue
		best_armor_enh = maxi(best_armor_enh, int(a_info["enh"]))
		if str(a_info["rarity"]) == "legendary":
			has_legendary_armor = true

	if best_armor_enh >= 7 or has_legendary_armor:
		_attach_reeboo_armor_up(model, best_armor_enh, has_legendary_armor)


static func clear_equipment_vfx(root_node: Node) -> void:
	if root_node == null or not is_instance_valid(root_node):
		return
	for child in root_node.get_children().duplicate():
		if String(child.name).begins_with(VFX_NODE_PREFIX):
			root_node.remove_child(child)
			child.queue_free()
		else:
			if child is MeshInstance3D:
				(child as MeshInstance3D).material_overlay = null
			clear_equipment_vfx(child)


static func _get_slot_info(equipped: Dictionary, slot_name: String) -> Dictionary:
	if not equipped.has(slot_name):
		return {}
	var raw: Variant = equipped[slot_name]
	var iid := str(raw.get("item_id", "")) if raw is Dictionary else str(raw)
	var item := ItemCatalog.get_item(iid)
	if item == null:
		return {}
	var enh := clampi(int(raw.get("enhancement_level", 0)) if raw is Dictionary else 0, 0, EnhancementRules.MAX_ENHANCEMENT)
	return {"item": item, "enh": enh, "rarity": item.rarity}


static func _apply_overlay_to_matching_meshes(skel: Skeleton3D, suffix: String, mat: ShaderMaterial) -> void:
	for child in skel.get_children():
		if child is MeshInstance3D and String(child.name).ends_with(suffix):
			(child as MeshInstance3D).material_overlay = mat


static func _get_or_create_bone_attach(skel: Skeleton3D, bone_name: String) -> BoneAttachment3D:
	var node_name := VFX_NODE_PREFIX + "Bone_" + bone_name.replace(".", "_")
	var existing := skel.get_node_or_null(node_name) as BoneAttachment3D
	if existing != null:
		return existing
	if skel.find_bone(bone_name) < 0:
		return null
	var ba := BoneAttachment3D.new()
	ba.name = node_name
	ba.bone_name = bone_name
	skel.add_child(ba)
	return ba


static func _get_overlay_material(enh: int, rarity: String) -> ShaderMaterial:
	var key := "%d_%s" % [enh, rarity]
	if _overlay_cache.has(key):
		return _overlay_cache[key] as ShaderMaterial

	if _overlay_shader == null:
		_overlay_shader = load(OVERLAY_SHADER_PATH) as Shader
	if _noise_tex == null and ResourceLoader.exists(NOISE_TEX_PATH):
		_noise_tex = load(NOISE_TEX_PATH) as Texture2D

	var tier := EnhancementRules.get_visual_tier(enh)
	var primary: Color = tier["color"]
	var secondary: Color = tier["secondary"]
	var intensity := float(tier["intensity"])
	var is_leg := rarity == "legendary"

	if enh <= 0 and is_leg:
		primary = Color(1.0, 0.84, 0.28)
		secondary = Color(1.0, 0.96, 0.65)
		intensity = 0.75

	var mat := ShaderMaterial.new()
	mat.shader = _overlay_shader
	if _noise_tex != null:
		mat.set_shader_parameter("noise_texture", _noise_tex)
	mat.set_shader_parameter("primary_color", primary)
	mat.set_shader_parameter("secondary_color", secondary)
	mat.set_shader_parameter("intensity", intensity)
	mat.set_shader_parameter("scroll_speed", 0.45 + 0.14 * float(enh))
	mat.set_shader_parameter("rim_power", 2.2 if enh < 7 else 1.8)
	mat.set_shader_parameter("legendary_gold", 0.95 if is_leg else 0.0)
	_overlay_cache[key] = mat
	return mat


static func _attach_particle_emitter(parent: Node3D, tag: String, enh: int, is_legendary: bool, local_offset: Vector3, radius: float) -> void:
	var tier := EnhancementRules.get_visual_tier(enh)
	var primary: Color = tier["color"]
	var secondary: Color = tier["secondary"]
	var pcount := maxi(int(tier["particles"]), 8 if is_legendary else 6)
	if enh <= 0 and is_legendary:
		primary = Color(1.0, 0.84, 0.28)
		secondary = Color(1.0, 0.96, 0.65)

	var host := Node3D.new()
	host.name = VFX_NODE_PREFIX + tag
	host.position = local_offset
	parent.add_child(host)

	var particles := GPUParticles3D.new()
	particles.amount = mini(pcount, 20)
	particles.lifetime = 0.85
	particles.local_coords = true

	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	proc.emission_sphere_radius = radius
	proc.direction = Vector3(0.0, 1.0, 0.0)
	proc.spread = 45.0
	proc.initial_velocity_min = 0.10
	proc.initial_velocity_max = 0.34 + 0.03 * float(enh)
	proc.gravity = Vector3(0.0, 0.20, 0.0)
	proc.scale_min = 0.04
	proc.scale_max = 0.09 if enh >= 7 else 0.06

	var grad := Gradient.new()
	grad.set_color(0, primary)
	grad.add_point(0.55, Color(1.0, 0.86, 0.32) if is_legendary and enh < 10 else secondary)
	grad.set_color(grad.get_point_count() - 1, Color(secondary.r, secondary.g, secondary.b, 0.0))
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	proc.color_ramp = grad_tex
	particles.process_material = proc

	var q_key := "%d_%s" % [enh, str(is_legendary)]
	if not _quad_mesh_cache.has(q_key):
		var quad := QuadMesh.new()
		quad.size = Vector2(0.09, 0.09)
		var qmat := StandardMaterial3D.new()
		qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		qmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		qmat.no_depth_test = false
		if _noise_tex == null and ResourceLoader.exists(NOISE_TEX_PATH):
			_noise_tex = load(NOISE_TEX_PATH) as Texture2D
		if _noise_tex != null:
			qmat.albedo_texture = _noise_tex
		qmat.albedo_color = Color(primary.r * 1.35, primary.g * 1.35, primary.b * 1.35, 0.85)
		quad.material = qmat
		_quad_mesh_cache[q_key] = quad

	particles.draw_pass_1 = _quad_mesh_cache[q_key] as QuadMesh
	host.add_child(particles)


static func _attach_reeboo_armor_up(model: Node3D, best_armor_enh: int, has_legendary_armor: bool) -> void:
	if _armor_up_scene == null and ResourceLoader.exists(REEBOO_ARMOR_UP_PATH):
		_armor_up_scene = load(REEBOO_ARMOR_UP_PATH) as PackedScene
	if _armor_up_scene == null:
		return

	var fx := _armor_up_scene.instantiate() as Node3D
	if fx == null:
		return
	fx.name = VFX_NODE_PREFIX + "ArmorUp"
	fx.position = Vector3.ZERO
	fx.scale = Vector3.ONE * 0.88

	var tier := EnhancementRules.get_visual_tier(best_armor_enh)
	var col: Color = tier["color"] if best_armor_enh >= 7 else Color(1.0, 0.84, 0.28)
	if best_armor_enh == 10:
		col = Color(1.0, 0.42, 0.16)
	var energy := 1.45 if best_armor_enh < 9 else (1.75 if best_armor_enh == 9 else 2.05)
	if has_legendary_armor and best_armor_enh < 7:
		energy = 1.35

	var light := fx.get_node_or_null("Light") as Light3D
	if light != null:
		light.visible = false

	for node_name in ["Plates", "HexRing"]:
		var gp := fx.get_node_or_null(node_name) as GPUParticles3D
		if gp != null and gp.material_override is ShaderMaterial:
			var sm := (gp.material_override as ShaderMaterial).duplicate() as ShaderMaterial
			sm.set_shader_parameter("color", col)
			sm.set_shader_parameter("emission_energy", energy)
			if node_name == "Plates":
				sm.set_shader_parameter("fill_opacity", 0.24)
			gp.material_override = sm

	model.add_child(fx)
