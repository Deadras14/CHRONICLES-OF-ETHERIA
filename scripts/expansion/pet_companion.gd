class_name PetCompanion
extends Node3D

## 3D Pet Companion that follows the player, plays verified FBX animations,
## executes cooldown-gated companion skills with VFX, and displays a rarity nameplate.

signal skill_triggered(pet_name: String, skill_name: String, role: String)

var species_id: String = "pet_ember_slime"
var nickname: String = "Ember Slime"
var rarity: String = "rare"
var pet_level: int = 1
var _owner_node: Node3D
var _model: Node3D
var _anim: AnimationPlayer
var _name_label: Label3D
var _skill_cd: float = 0.0
var _hover_t: float = 0.0


func setup(pet_data: Dictionary, owner_node: Node3D) -> void:
	species_id = str(pet_data.get("species_id", "pet_ember_slime"))
	var def := PetCatalog.get_pet(species_id)
	nickname = str(pet_data.get("nickname", def["name"]))
	if nickname.is_empty():
		nickname = str(def["name"])
	rarity = str(pet_data.get("rarity", def["rarity"]))
	pet_level = clampi(int(pet_data.get("level", 1)), 1, 50)
	_owner_node = owner_node
	_build_visual(def)


func _build_visual(def: Dictionary) -> void:
	var path := str(def.get("asset_path", ""))
	if ResourceLoader.exists(path):
		var scn := load(path) as PackedScene
		if scn != null:
			_model = scn.instantiate() as Node3D
			_model.name = "PetModel"
			_model.scale = Vector3.ONE * float(def.get("scale", 0.4))
			add_child(_model)
			MonsterVisualOverhaul.enhance_monster_model(_model, str(def.get("vfx_type", "slime")), "elite" if rarity in ["legendary", "gm_legendary"] else "normal", def.get("tint", Color.WHITE))
			var anims := _model.find_children("*", "AnimationPlayer", true, false)
			if not anims.is_empty():
				_anim = anims[0] as AnimationPlayer
				if _anim != null and _anim.get_animation_list().size() > 0:
					_anim.play(_anim.get_animation_list()[0])

	_name_label = Label3D.new()
	_name_label.name = "PetNameplate"
	var prefix := "[GM] " if rarity == "gm_legendary" else ""
	_name_label.text = "%s%s (Lv.%d)" % [prefix, nickname, pet_level]
	_name_label.position = Vector3(0.0, 1.35, 0.0)
	_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_name_label.font_size = 22
	_name_label.outline_size = 6
	_name_label.modulate = PetCatalog.get_rarity_color(rarity)
	add_child(_name_label)


func _process(delta: float) -> void:
	_hover_t += delta
	_skill_cd = maxf(_skill_cd - delta, 0.0)
	if _owner_node != null and is_instance_valid(_owner_node):
		var desired := _owner_node.global_position + Vector3(-1.35, 0.0, -1.1)
		var flat := Vector3(desired.x - global_position.x, 0.0, desired.z - global_position.z)
		if flat.length() > 12.0:
			global_position = desired
		elif flat.length() > 0.35:
			global_position += flat.normalized() * minf(flat.length(), delta * 5.2)
			rotation.y = lerp_angle(rotation.y, atan2(flat.x, flat.z), clampf(delta * 8.0, 0.0, 1.0))
	if _model != null:
		_model.position.y = sin(_hover_t * 3.0) * 0.06


func trigger_companion_skill() -> bool:
	if _skill_cd > 0.0:
		return false
	var def := PetCatalog.get_pet(species_id)
	_skill_cd = float(def.get("cooldown", 10.0))
	if get_parent() is Node3D:
		MonsterVfxLibrary.play_attack_vfx(get_parent() as Node3D, str(def.get("vfx_type", "slime")), global_position, Vector3.FORWARD, def.get("tint", Color.GOLD), 1.8, true)
	skill_triggered.emit(nickname, str(def.get("skill_name", "Companion Pulse")), str(def.get("role", "buff")))
	return true
