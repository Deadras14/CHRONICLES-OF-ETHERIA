class_name DarkMagicVfxRegistry
extends RefCounted
## Centralized registry for DarkMagicFXFree (CC0) particle & shader effects.
## Automatically cleans up spawned VFX nodes to prevent particle leaks.

const VFX_BALL := "res://assets/vfx/dark_magic/DarkMagicFX/effects/ball/vfx_ball_evil_01.tscn"
const VFX_AREA := "res://assets/vfx/dark_magic/DarkMagicFX/effects/area/vfx_evil_area_01.tscn"
const VFX_PROJECTILE := "res://assets/vfx/dark_magic/DarkMagicFX/effects/projectile/vfx_evil_projectile_01.tscn"

const DARK_MAGE_SKILLS := ["mag_void_singularity", "mage_void_orb", "mage_arcane_burst"]
const DARK_THIEF_SKILLS := ["thf_eclipse_assault", "thf_smoke_veil", "thf_phantom_execution"]

static var _cache: Dictionary = {}


static func _load_scene(path: String) -> PackedScene:
	if _cache.has(path):
		return _cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var sc := load(path) as PackedScene
	if sc != null:
		_cache[path] = sc
	return sc


static func is_dark_magic_skill(skill_id: String) -> bool:
	var sid := skill_id.to_lower().strip_edges()
	return sid in DARK_MAGE_SKILLS or sid in DARK_THIEF_SKILLS or sid.contains("void") or sid.contains("shadow") or sid.contains("eclipse")


static func spawn_effect(parent: Node3D, scene_path: String, world_pos: Vector3, scale_mult: float = 1.0, lifetime: float = 2.2) -> Node3D:
	if parent == null or not is_instance_valid(parent):
		return null
	var sc := _load_scene(scene_path)
	if sc == null:
		return null
	var inst := sc.instantiate() as Node3D
	if inst == null:
		return null
	parent.add_child(inst)
	inst.global_position = world_pos
	inst.scale = Vector3.ONE * clampf(scale_mult, 0.35, 3.0)
	if inst.is_inside_tree() and inst.get_tree() != null:
		inst.get_tree().create_timer(maxf(lifetime, 0.4)).timeout.connect(func() -> void:
			if is_instance_valid(inst):
				inst.queue_free()
		)
	return inst


static func spawn_dark_area(parent: Node3D, world_pos: Vector3, radius: float = 2.5, lifetime: float = 2.2) -> Node3D:
	return spawn_effect(parent, VFX_AREA, world_pos, maxf(radius / 2.5, 0.6), lifetime)


static func spawn_dark_ball(parent: Node3D, world_pos: Vector3, scale_mult: float = 1.0, lifetime: float = 2.0) -> Node3D:
	return spawn_effect(parent, VFX_BALL, world_pos, scale_mult, lifetime)


static func spawn_dark_projectile(parent: Node3D, from_pos: Vector3, to_pos: Vector3, travel_time: float = 0.35) -> Node3D:
	var inst := spawn_effect(parent, VFX_PROJECTILE, from_pos, 0.9, travel_time + 0.5)
	if inst != null and inst.is_inside_tree():
		if from_pos.distance_squared_to(to_pos) > 0.01:
			inst.look_at(to_pos, Vector3.UP)
		var tw := inst.create_tween()
		tw.tween_property(inst, "global_position", to_pos, maxf(travel_time, 0.08))
	return inst
