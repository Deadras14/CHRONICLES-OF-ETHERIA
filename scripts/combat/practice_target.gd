class_name PracticeTarget
extends StaticBody3D

## Destructible / resetting practice target for the Class Trial Arena.

signal hit_received(target: PracticeTarget, amount: int)
signal defeated(target: PracticeTarget)

const PROP_CRATES := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/crates_stacked.gltf"
const PROP_BARREL := "res://extracted_assets/KayKit_Dungeon_Pack_1.1_FREE/Assets/gltf/barrel_large_decorated.gltf"

@export var target_name: String = "Training Dummy"
@export var max_hp: int = 120
@export var use_barrel: bool = false

var current_hp: int = 120
var _col: CollisionShape3D
var _label: Label3D
var _visual_root: Node3D
var _is_defeated: bool = false
var _respawn_timer: float = 0.0


func _ready() -> void:
	add_to_group("practice_targets")
	current_hp = max_hp
	collision_layer = 1
	collision_mask = 0

	_col = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 1.6, 1.2)
	_col.shape = box
	_col.position = Vector3(0.0, 0.8, 0.0)
	add_child(_col)

	_visual_root = Node3D.new()
	add_child(_visual_root)

	var prop_path := PROP_BARREL if use_barrel else PROP_CRATES
	if ResourceLoader.exists(prop_path):
		var scene := load(prop_path) as PackedScene
		if scene != null:
			var inst := scene.instantiate() as Node3D
			if inst != null:
				inst.scale = Vector3.ONE * 1.15
				_visual_root.add_child(inst)

	_label = Label3D.new()
	_label.position = Vector3(0.0, 2.25, 0.0)
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 34
	_label.outline_size = 8
	_label.modulate = Color(1.0, 0.88, 0.48)
	add_child(_label)
	_refresh_label()


func _process(delta: float) -> void:
	if _is_defeated:
		_respawn_timer -= delta
		if _respawn_timer <= 0.0:
			reset_target()


func is_alive() -> bool:
	return not _is_defeated and current_hp > 0


func take_damage(amount: int, hit_color: Color = Color(1.0, 0.45, 0.25)) -> void:
	if _is_defeated or amount <= 0:
		return
	current_hp = maxi(current_hp - amount, 0)
	_refresh_label()
	_spawn_damage_popup(amount, hit_color)
	_punch_visual()
	hit_received.emit(self, amount)

	if current_hp <= 0:
		_is_defeated = true
		_respawn_timer = 3.0
		var ap := _visual_root.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if not UAL2AnimationRegistry.play_death_animation(_visual_root, ap):
			var dtw := create_tween()
			dtw.tween_property(_visual_root, "rotation_degrees:x", -82.0, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if _col != null:
			_col.disabled = true
		_refresh_label()
		defeated.emit(self)


func reset_target() -> void:
	_is_defeated = false
	current_hp = max_hp
	if _col != null:
		_col.disabled = false
	if _visual_root != null:
		_visual_root.scale = Vector3.ONE
		_visual_root.rotation_degrees = Vector3.ZERO
	_refresh_label()


func _refresh_label() -> void:
	if _label == null:
		return
	if _is_defeated:
		_label.text = "%s\n[Respawning...]" % target_name
		_label.modulate = Color(0.7, 0.72, 0.78)
	else:
		_label.text = "%s\n%d / %d HP" % [target_name, current_hp, max_hp]
		var ratio := float(current_hp) / float(maxi(max_hp, 1))
		_label.modulate = Color(0.35, 0.95, 0.55) if ratio > 0.5 else (Color(1.0, 0.78, 0.25) if ratio > 0.2 else Color(1.0, 0.35, 0.30))


func _punch_visual() -> void:
	if _visual_root == null:
		return
	var tw := create_tween()
	tw.tween_property(_visual_root, "scale", Vector3(1.12, 0.88, 1.12), 0.06)
	tw.tween_property(_visual_root, "scale", Vector3.ONE, 0.14).set_ease(Tween.EASE_OUT)


func _spawn_damage_popup(amount: int, color: Color) -> void:
	var pop := Label3D.new()
	pop.text = "-%d" % amount
	pop.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	pop.font_size = 44
	pop.outline_size = 10
	pop.modulate = color
	pop.position = Vector3(randf_range(-0.3, 0.3), 1.8, randf_range(-0.2, 0.2))
	add_child(pop)
	var tw := pop.create_tween()
	tw.set_parallel(true)
	tw.tween_property(pop, "position:y", 2.9, 0.65).set_ease(Tween.EASE_OUT)
	tw.tween_property(pop, "modulate:a", 0.0, 0.65).set_delay(0.15)
	tw.chain().tween_callback(pop.queue_free)
