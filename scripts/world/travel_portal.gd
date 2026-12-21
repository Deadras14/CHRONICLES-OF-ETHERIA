class_name TravelPortal
extends Node3D
## Visible 3D Travel Gate connecting playable Etheria maps with level validation,
## glowing portal ring, floating destination nameplate, and Interactable trigger.

signal portal_activated(portal_id: String, dest_map_id: String)

var portal_id: String = ""
var source_map_id: String = "asteria"
var dest_map_id: String = "beginner_meadow"
var _ring: MeshInstance3D
var _label: Label3D


func setup(p_id: String, src_map: String, dst_map: String, pos: Vector3, yaw: float = 0.0) -> void:
	portal_id = p_id
	source_map_id = src_map
	dest_map_id = dst_map
	position = pos
	rotation.y = yaw


func _ready() -> void:
	var m := WorldRegionRegistry.get_map(dest_map_id)
	var dname := str(m.get("name", dest_map_id.capitalize()))
	var rec := str(m.get("rec_level", "Lv. 1+"))

	var pmat := StandardMaterial3D.new()
	pmat.albedo_color = Color(0.28, 0.34, 0.46)
	pmat.roughness = 0.7

	for sx in [-1.15, 1.15]:
		var pil := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.38, 2.8, 0.38)
		bm.material = pmat
		pil.mesh = bm
		pil.position = Vector3(sx, 1.4, 0.0)
		add_child(pil)

	_ring = MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.92
	tm.outer_radius = 1.12
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.30, 0.78, 1.0, 0.92)
	rmat.emission_enabled = true
	rmat.emission = Color(0.30, 0.78, 1.0)
	rmat.emission_energy_multiplier = 1.6
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tm.material = rmat
	_ring.mesh = tm
	_ring.rotation.x = PI * 0.5
	_ring.position = Vector3(0.0, 1.45, 0.0)
	add_child(_ring)

	_label = Label3D.new()
	_label.text = "PORTAL: %s\n[%s]" % [dname, rec]
	_label.position = Vector3(0.0, 3.05, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 24
	_label.outline_size = 7
	_label.modulate = Color(0.45, 0.90, 1.0)
	add_child(_label)

	var inter := Interactable.new()
	inter.name = "PortalInteractable_%s" % portal_id
	inter.interaction_prompt = "Travel to %s (%s)" % [dname, rec]
	inter.position = Vector3(0.0, 1.0, 0.0)
	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 2.0
	col.shape = sph
	inter.add_child(col)
	inter.interacted.connect(func(_actor: Node) -> void:
		portal_activated.emit(portal_id, dest_map_id)
	)
	add_child(inter)


func _process(delta: float) -> void:
	if _ring != null:
		_ring.rotation.z += delta * 0.9
