class_name LootDropVfx
extends RefCounted

## Maps Chronicles of Etheria item rarities to BinbunVFX (GodotLootVFX) scenes.
## Never maps Legendary items to Mythic VFX; keeps rarity independent of enhancement.

const FLOATING_SCENES := {
	"common": "res://assets/BinbunVFX/loot_effects/effects/floating/loot_vfx_common.tscn",
	"uncommon": "res://assets/BinbunVFX/loot_effects/effects/floating/loot_vfx_uncommon.tscn",
	"rare": "res://assets/BinbunVFX/loot_effects/effects/floating/loot_vfx_rare.tscn",
	"epic": "res://assets/BinbunVFX/loot_effects/effects/floating/loot_vfx_epic.tscn",
	"legendary": "res://assets/BinbunVFX/loot_effects/effects/floating/loot_vfx_legendary.tscn",
}

const GROUND_SCENES := {
	"common": "res://assets/BinbunVFX/loot_effects/effects/ground/ground_loot_vfx_common.tscn",
	"uncommon": "res://assets/BinbunVFX/loot_effects/effects/ground/ground_loot_vfx_uncommon.tscn",
	"rare": "res://assets/BinbunVFX/loot_effects/effects/ground/ground_loot_vfx_rare.tscn",
	"epic": "res://assets/BinbunVFX/loot_effects/effects/ground/ground_loot_vfx_epic.tscn",
	"legendary": "res://assets/BinbunVFX/loot_effects/effects/ground/ground_loot_vfx_legendary.tscn",
}

static var _scene_cache: Dictionary = {}


static func get_scene_path(rarity: String, use_ground: bool = false) -> String:
	var key := rarity.to_lower()
	var table := GROUND_SCENES if use_ground else FLOATING_SCENES
	return str(table.get(key, table["common"]))


static func load_loot_scene(rarity: String, use_ground: bool = false) -> PackedScene:
	var path := get_scene_path(rarity, use_ground)
	if _scene_cache.has(path):
		return _scene_cache[path] as PackedScene
	if not ResourceLoader.exists(path):
		return null
	var scene := load(path) as PackedScene
	if scene != null:
		_scene_cache[path] = scene
	return scene


static func spawn_world_loot_drop(
	parent: Node,
	world_pos: Vector3,
	rarity: String,
	use_ground: bool = true,
	auto_free_sec: float = 0.0
) -> Node3D:
	if parent == null or not is_instance_valid(parent):
		return null
	var scene := load_loot_scene(rarity, use_ground)
	if scene == null:
		return null
	var fx := scene.instantiate() as Node3D
	if fx == null:
		return null
	fx.name = "LootDropVfx_" + rarity.to_lower()
	fx.position = world_pos
	parent.add_child(fx)

	if auto_free_sec > 0.0 and fx.is_inside_tree():
		fx.get_tree().create_timer(auto_free_sec).timeout.connect(func() -> void:
			if is_instance_valid(fx):
				fx.queue_free()
		)
	return fx
