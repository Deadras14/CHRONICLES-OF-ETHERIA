class_name NpcVisualBuilder
extends RefCounted
## Builds visually distinct 3D NPCs in Asteria using KayKit skeletons,
## custom clothing/apron/beard/helmet/backpack overlays, held props,
## profession-specific idle animations, and role-badged nameplates.

const PROP_STAFF := "res://extracted_assets/Assets/gltf/staff.gltf"
const PROP_WAND := "res://extracted_assets/Assets/gltf/wand.gltf"
const PROP_BOOK_OPEN := "res://extracted_assets/Assets/gltf/spellbook_open.gltf"
const PROP_BOOK_CLOSED := "res://extracted_assets/Assets/gltf/spellbook_closed.gltf"
const PROP_MUG := "res://extracted_assets/Assets/gltf/mug_full.gltf"
const PROP_SHIELD := "res://extracted_assets/Assets/gltf/shield_badge_color.gltf"
const PROP_QUIVER := "res://extracted_assets/Assets/gltf/quiver.gltf"
const PROP_DAGGER := "res://extracted_assets/Assets/gltf/dagger.gltf"

const NPC_DEFS := {
	"Grand Elder Aurelion": {
		"base_model": "mage",
		"scale": 0.96,
		"role": "Grand Elder",
		"role_color": Color(1.0, 0.85, 0.35),
		"quest_mark": "!",
		"robe_color": Color(0.86, 0.83, 0.74),
		"trim_color": Color(0.85, 0.68, 0.22),
		"anim": "Idle",
		"archetype": "elder",
	},
	"Innkeeper Mara": {
		"base_model": "mage",
		"scale": 0.88,
		"role": "Innkeeper",
		"role_color": Color(0.96, 0.72, 0.42),
		"quest_mark": "",
		"robe_color": Color(0.56, 0.24, 0.22),
		"trim_color": Color(0.92, 0.88, 0.78),
		"anim": "Idle",
		"archetype": "innkeeper",
	},
	"Blacksmith Doran": {
		"base_model": "barbarian",
		"scale": 1.02,
		"role": "Master Blacksmith",
		"role_color": Color(1.0, 0.56, 0.24),
		"quest_mark": "",
		"robe_color": Color(0.26, 0.24, 0.25),
		"trim_color": Color(0.52, 0.32, 0.18),
		"anim": "Idle",
		"archetype": "blacksmith",
	},
	"Guard Captain Rhea": {
		"base_model": "knight",
		"scale": 0.94,
		"role": "Guard Captain",
		"role_color": Color(0.52, 0.78, 1.0),
		"quest_mark": "!",
		"robe_color": Color(0.22, 0.38, 0.68),
		"trim_color": Color(0.82, 0.86, 0.94),
		"anim": "Idle",
		"archetype": "guard",
	},
	"Training Instructor": {
		"base_model": "barbarian",
		"scale": 0.98,
		"role": "Combat Instructor",
		"role_color": Color(1.0, 0.42, 0.32),
		"quest_mark": "",
		"robe_color": Color(0.55, 0.22, 0.18),
		"trim_color": Color(0.88, 0.72, 0.30),
		"anim": "Idle",
		"archetype": "guard",
	},
	"Merchant Pip": {
		"base_model": "rogue",
		"scale": 0.86,
		"role": "General Merchant",
		"role_color": Color(0.38, 0.88, 0.56),
		"quest_mark": "",
		"robe_color": Color(0.20, 0.48, 0.32),
		"trim_color": Color(0.86, 0.68, 0.26),
		"anim": "Idle",
		"archetype": "merchant",
	},
	"Alchemist Lyra": {
		"base_model": "mage",
		"scale": 0.88,
		"role": "Healer & Alchemist",
		"role_color": Color(0.45, 0.95, 0.86),
		"quest_mark": "",
		"robe_color": Color(0.18, 0.50, 0.48),
		"trim_color": Color(0.90, 0.95, 0.92),
		"anim": "Idle",
		"archetype": "healer",
	},
	"Scholar Eldrin": {
		"base_model": "mage",
		"scale": 0.90,
		"role": "Lore Trainer",
		"role_color": Color(0.76, 0.62, 1.0),
		"quest_mark": "",
		"robe_color": Color(0.32, 0.22, 0.52),
		"trim_color": Color(0.76, 0.80, 0.92),
		"anim": "Idle",
		"archetype": "scholar",
	},
	"Kaelen, the Veiled Wanderer": {
		"base_model": "rogue_hooded",
		"scale": 0.92,
		"role": "Frontier Scout",
		"role_color": Color(0.82, 0.52, 0.96),
		"quest_mark": "!",
		"robe_color": Color(0.22, 0.24, 0.32),
		"trim_color": Color(0.62, 0.24, 0.34),
		"anim": "Idle",
		"archetype": "scout",
	},
	"Meadow Caretaker Elwen": {
		"base_model": "mage", "scale": 0.88, "role": "Meadow Caretaker",
		"role_color": Color(0.45, 0.92, 0.55), "quest_mark": "!",
		"robe_color": Color(0.24, 0.56, 0.34), "trim_color": Color(0.92, 0.88, 0.72),
		"anim": "Idle", "archetype": "healer",
	},
	"Field Researcher Tomas": {
		"base_model": "rogue", "scale": 0.89, "role": "Field Researcher",
		"role_color": Color(0.48, 0.82, 0.98), "quest_mark": "!",
		"robe_color": Color(0.32, 0.44, 0.54), "trim_color": Color(0.84, 0.72, 0.42),
		"anim": "Idle", "archetype": "scholar",
	},
	"Farmer Bram": {
		"base_model": "barbarian", "scale": 0.94, "role": "Frontier Farmer",
		"role_color": Color(0.94, 0.76, 0.42), "quest_mark": "!",
		"robe_color": Color(0.48, 0.34, 0.22), "trim_color": Color(0.86, 0.78, 0.52),
		"anim": "Idle", "archetype": "innkeeper",
	},
	"Hunter Selene": {
		"base_model": "rogue_hooded", "scale": 0.88, "role": "Field Hunter",
		"role_color": Color(0.45, 0.90, 0.52), "quest_mark": "!",
		"robe_color": Color(0.18, 0.38, 0.24), "trim_color": Color(0.76, 0.64, 0.32),
		"anim": "Idle", "archetype": "scout",
	},
	"Ranger Kael": {
		"base_model": "rogue_hooded", "scale": 0.92, "role": "Forest Ranger",
		"role_color": Color(0.42, 0.88, 0.62), "quest_mark": "!",
		"robe_color": Color(0.16, 0.34, 0.28), "trim_color": Color(0.56, 0.42, 0.24),
		"anim": "Idle", "archetype": "scout",
	},
	"Herbalist Mira": {
		"base_model": "mage", "scale": 0.87, "role": "Forest Herbalist",
		"role_color": Color(0.48, 0.95, 0.82), "quest_mark": "!",
		"robe_color": Color(0.22, 0.48, 0.42), "trim_color": Color(0.86, 0.92, 0.76),
		"anim": "Idle", "archetype": "healer",
	},
	"Forest Guardian Thalen": {
		"base_model": "mage", "scale": 0.98, "role": "Forest Guardian",
		"role_color": Color(0.98, 0.74, 0.32), "quest_mark": "!",
		"robe_color": Color(0.22, 0.38, 0.22), "trim_color": Color(0.86, 0.68, 0.24),
		"anim": "Idle", "archetype": "elder",
	},
	"Ancient Scholar Erynd": {
		"base_model": "mage", "scale": 0.90, "role": "Ancient Scholar",
		"role_color": Color(0.72, 0.58, 1.0), "quest_mark": "!",
		"robe_color": Color(0.24, 0.22, 0.48), "trim_color": Color(0.82, 0.84, 0.94),
		"anim": "Idle", "archetype": "scholar",
	},
	"Archaeologist Veyra": {
		"base_model": "rogue", "scale": 0.89, "role": "Catacombs Archaeologist",
		"role_color": Color(0.92, 0.78, 0.48), "quest_mark": "!",
		"robe_color": Color(0.46, 0.38, 0.26), "trim_color": Color(0.78, 0.72, 0.56),
		"anim": "Idle", "archetype": "scholar",
	},
	"Expedition Leader Garrick": {
		"base_model": "knight", "scale": 0.96, "role": "Expedition Leader",
		"role_color": Color(0.96, 0.52, 0.32), "quest_mark": "!",
		"robe_color": Color(0.32, 0.26, 0.38), "trim_color": Color(0.88, 0.72, 0.34),
		"anim": "Idle", "archetype": "guard",
	},
	"Teleport Guide Seraphina": {
		"base_model": "mage", "scale": 0.91, "role": "Waypoint Guide",
		"role_color": Color(0.35, 0.88, 1.0), "quest_mark": "",
		"robe_color": Color(0.18, 0.36, 0.72), "trim_color": Color(0.88, 0.78, 0.36),
		"anim": "Idle", "archetype": "elder",
	},
}


static func build_npc(npc_name: String, pos: Vector3, yaw: float, parent: Node3D) -> Node3D:
	var cfg: Dictionary = NPC_DEFS.get(npc_name, NPC_DEFS["Merchant Pip"])
	var root := Node3D.new()
	root.name = npc_name.replace(" ", "_").replace(",", "")
	root.position = pos
	root.rotation.y = yaw
	parent.add_child(root)

	var model_path := ClassCatalog.get_model_path(str(cfg["base_model"]))
	var scl := float(cfg.get("scale", 0.9))
	if ResourceLoader.exists(model_path):
		var sc := load(model_path) as PackedScene
		if sc != null:
			var inst := sc.instantiate() as Node3D
			if inst != null:
				inst.scale = Vector3.ONE * scl
				root.add_child(inst)
				_tint_npc_meshes(inst, cfg["robe_color"], cfg["trim_color"])
				_apply_archetype_accessories(inst, str(cfg["archetype"]), cfg["robe_color"], cfg["trim_color"])
				var ap := inst.find_child("AnimationPlayer", true, false) as AnimationPlayer
				if ap != null:
					var aname := str(cfg.get("anim", "Idle"))
					if ap.has_animation(aname):
						var anim := ap.get_animation(aname)
						if anim != null:
							anim.loop_mode = Animation.LOOP_LINEAR
						ap.play(aname)

	_add_npc_nameplate(root, npc_name, str(cfg["role"]), cfg["role_color"], str(cfg.get("quest_mark", "")), scl)

	var inter := Interactable.new()
	inter.interaction_prompt = "Talk to %s" % npc_name
	inter.position = Vector3(0.0, 1.0, 0.0)
	var icol := CollisionShape3D.new()
	var isphere := SphereShape3D.new()
	isphere.radius = 1.6
	icol.shape = isphere
	inter.add_child(icol)
	root.add_child(inter)
	return root


static func _tint_npc_meshes(inst: Node3D, primary: Color, trim: Color) -> void:
	var idx := 0
	for m in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := m as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var n := mi.name.to_lower()
		# Preserve skin/head readability while re-coloring garments & armor
		if n.contains("head") or n.contains("face") or n.contains("eye"):
			continue
		var mat := StandardMaterial3D.new()
		mat.albedo_color = trim if (idx % 2 == 1 or n.contains("hat") or n.contains("cape") or n.contains("helmet")) else primary
		mat.roughness = 0.62
		mat.metallic = 0.14
		mi.material_override = mat
		idx += 1


static func _apply_archetype_accessories(inst: Node3D, archetype: String, primary: Color, trim: Color) -> void:
	var skel := inst.find_child("Skeleton3D", true, false) as Skeleton3D
	match archetype:
		"elder":
			# Long flowing white beard + golden circlet + elder staff
			_attach_mesh(inst, _make_box_mesh(Vector3(0.24, 0.44, 0.14), Color(0.94, 0.94, 0.96)), Vector3(0.0, 1.32, 0.24))
			_attach_mesh(inst, _make_cyl_mesh(0.26, 0.06, trim, 0.6), Vector3(0.0, 1.72, 0.0))
			_attach_mesh(inst, _make_box_mesh(Vector3(0.72, 0.14, 0.36), trim, 0.3), Vector3(0.0, 1.24, -0.04))
			_spawn_prop(PROP_STAFF, inst, Vector3(0.42, 0.95, 0.28), Vector3(0.1, 0.0, -0.1), Vector3.ONE * 0.95)
			var orb := _make_sphere_mesh(0.14, Color(0.45, 0.85, 1.0), 1.4)
			_attach_mesh(inst, orb, Vector3(0.45, 1.88, 0.30))
		"innkeeper":
			# White hospitality apron + wooden serving mug
			_attach_mesh(inst, _make_box_mesh(Vector3(0.44, 0.62, 0.06), Color(0.95, 0.92, 0.86)), Vector3(0.0, 0.62, 0.22))
			_attach_mesh(inst, _make_sphere_mesh(0.18, Color(0.55, 0.28, 0.14)), Vector3(0.0, 1.62, -0.22))
			_spawn_prop(PROP_MUG, inst, Vector3(-0.40, 0.92, 0.25), Vector3.ZERO, Vector3.ONE * 0.75)
		"blacksmith":
			# Heavy leather smithing apron + forged hammer + beard
			_attach_mesh(inst, _make_box_mesh(Vector3(0.50, 0.72, 0.08), Color(0.32, 0.18, 0.10)), Vector3(0.0, 0.64, 0.24))
			_attach_mesh(inst, _make_box_mesh(Vector3(0.24, 0.22, 0.12), Color(0.22, 0.15, 0.10)), Vector3(0.0, 1.40, 0.22))
			# Blacksmith Hammer in right hand
			_attach_mesh(inst, _make_cyl_mesh(0.035, 0.75, Color(0.45, 0.28, 0.14)), Vector3(0.46, 0.95, 0.22), Vector3(0.4, 0.0, 0.0))
			_attach_mesh(inst, _make_box_mesh(Vector3(0.16, 0.16, 0.30), Color(0.52, 0.56, 0.62), 0.15), Vector3(0.46, 1.24, 0.36), Vector3(0.4, 0.0, 0.0))
		"guard":
			# Plumed Guard Helmet + Asteria Shield + Guard Spear
			_attach_mesh(inst, _make_box_mesh(Vector3(0.10, 0.22, 0.36), Color(0.22, 0.55, 0.95), 0.25), Vector3(0.0, 1.94, -0.02))
			_spawn_prop(PROP_SHIELD, inst, Vector3(-0.44, 0.95, 0.16), Vector3(0.0, deg_to_rad(85.0), 0.0), Vector3.ONE * 0.85)
			_attach_mesh(inst, _make_cyl_mesh(0.03, 2.2, Color(0.48, 0.34, 0.18)), Vector3(0.46, 1.12, 0.16))
			_attach_mesh(inst, _make_prism_mesh(Vector3(0.14, 0.36, 0.06), Color(0.84, 0.88, 0.95), 0.2), Vector3(0.46, 2.32, 0.16))
		"merchant":
			# Merchant Backpack + Bedroll + Feathered Cap + Ledger
			_attach_mesh(inst, _make_box_mesh(Vector3(0.48, 0.58, 0.32), Color(0.46, 0.30, 0.16)), Vector3(0.0, 1.02, -0.28))
			_attach_mesh(inst, _make_cyl_mesh(0.12, 0.52, Color(0.78, 0.64, 0.34)), Vector3(0.0, 1.36, -0.28), Vector3(0.0, 0.0, deg_to_rad(90.0)))
			_attach_mesh(inst, _make_cyl_mesh(0.26, 0.12, primary), Vector3(0.0, 1.72, 0.0))
			_spawn_prop(PROP_BOOK_CLOSED, inst, Vector3(0.38, 0.90, 0.24), Vector3(0.2, 0.0, 0.0), Vector3.ONE * 0.7)
		"healer":
			# Glowing potion vials + emerald wand + healer hood trim
			_attach_mesh(inst, _make_sphere_mesh(0.10, Color(0.32, 0.96, 0.76), 1.1), Vector3(-0.30, 0.82, 0.18))
			_attach_mesh(inst, _make_sphere_mesh(0.09, Color(0.96, 0.82, 0.32), 1.0), Vector3(0.30, 0.82, 0.18))
			_spawn_prop(PROP_WAND, inst, Vector3(0.40, 0.98, 0.24), Vector3(0.2, 0.0, 0.0), Vector3.ONE * 0.85)
		"scholar":
			# Open Tome + Scholar Beret
			_attach_mesh(inst, _make_cyl_mesh(0.28, 0.10, trim), Vector3(0.0, 1.74, 0.0))
			_spawn_prop(PROP_BOOK_OPEN, inst, Vector3(0.36, 1.02, 0.32), Vector3(-0.3, 0.0, 0.0), Vector3.ONE * 0.75)
		"scout":
			# Quiver + Dagger
			_spawn_prop(PROP_QUIVER, inst, Vector3(0.14, 1.05, -0.24), Vector3(0.0, 0.0, deg_to_rad(-22.0)), Vector3.ONE * 0.85)
			_spawn_prop(PROP_DAGGER, inst, Vector3(0.38, 0.88, 0.22), Vector3(0.5, 0.0, 0.0), Vector3.ONE * 0.85)
	if skel != null:
		pass


static func _add_npc_nameplate(root: Node3D, npc_name: String, role: String, role_col: Color, quest_mark: String, scl: float) -> void:
	var base_y := 2.25 * (scl / 0.9)
	if not quest_mark.is_empty():
		var qlbl := Label3D.new()
		qlbl.text = quest_mark
		qlbl.position = Vector3(0.0, base_y + 0.42, 0.0)
		qlbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		qlbl.font_size = 46
		qlbl.outline_size = 10
		qlbl.modulate = Color(1.0, 0.88, 0.22)
		root.add_child(qlbl)

	var nlbl := Label3D.new()
	nlbl.text = npc_name
	nlbl.position = Vector3(0.0, base_y + 0.16, 0.0)
	nlbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	nlbl.font_size = 28
	nlbl.outline_size = 7
	nlbl.modulate = Color(0.98, 0.96, 0.88)
	root.add_child(nlbl)

	var rlbl := Label3D.new()
	rlbl.text = "<%s>" % role
	rlbl.position = Vector3(0.0, base_y - 0.04, 0.0)
	rlbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	rlbl.font_size = 20
	rlbl.outline_size = 6
	rlbl.modulate = role_col
	root.add_child(rlbl)


static func _spawn_prop(path: String, parent: Node3D, pos: Vector3, rot: Vector3, scl: Vector3) -> void:
	if not ResourceLoader.exists(path):
		return
	var sc := load(path) as PackedScene
	if sc == null:
		return
	var p := sc.instantiate() as Node3D
	if p == null:
		return
	p.position = pos
	p.rotation = rot
	p.scale = scl
	parent.add_child(p)


static func _attach_mesh(parent: Node3D, mesh: Mesh, pos: Vector3, rot: Vector3 = Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)


static func _make_box_mesh(sz: Vector3, col: Color, emit: float = 0.0) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = sz
	m.material = _mat(col, emit)
	return m


static func _make_cyl_mesh(rad: float, h: float, col: Color, emit: float = 0.0) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = rad
	m.bottom_radius = rad
	m.height = h
	m.material = _mat(col, emit)
	return m


static func _make_sphere_mesh(rad: float, col: Color, emit: float = 0.0) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = rad
	m.height = rad * 2.0
	m.material = _mat(col, emit)
	return m


static func _make_prism_mesh(sz: Vector3, col: Color, emit: float = 0.0) -> PrismMesh:
	var m := PrismMesh.new()
	m.size = sz
	m.material = _mat(col, emit)
	return m


static func _mat(col: Color, emit: float = 0.0) -> StandardMaterial3D:
	var sm := StandardMaterial3D.new()
	sm.albedo_color = col
	sm.roughness = 0.55
	if emit > 0.0:
		sm.emission_enabled = true
		sm.emission = col
		sm.emission_energy_multiplier = emit
	return sm
