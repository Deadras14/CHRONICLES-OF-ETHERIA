class_name PlayerHud
extends CanvasLayer

@onready var _name_label: Label = get_node_or_null("Root/Panel/Margin/Content/Header/NameLabel") as Label
@onready var _level_label: Label = get_node_or_null("Root/Panel/Margin/Content/Header/LevelLabel") as Label
@onready var _class_label: Label = get_node_or_null("Root/Panel/Margin/Content/ClassLabel") as Label
@onready var _hit_points_bar: ProgressBar = get_node_or_null("Root/Panel/Margin/Content/HitPoints/Bar") as ProgressBar
@onready var _hit_points_value: Label = get_node_or_null("Root/Panel/Margin/Content/HitPoints/Value") as Label
@onready var _skill_points_bar: ProgressBar = get_node_or_null("Root/Panel/Margin/Content/SkillPoints/Bar") as ProgressBar
@onready var _skill_points_value: Label = get_node_or_null("Root/Panel/Margin/Content/SkillPoints/Value") as Label

var _bound_player: PlayerController


func bind_player(player: PlayerController) -> void:
	if _bound_player == player:
		_refresh_all()
		return
	if _bound_player != null and is_instance_valid(_bound_player):
		if _bound_player.vitals_changed.is_connected(_on_vitals_changed):
			_bound_player.vitals_changed.disconnect(_on_vitals_changed)
		if _bound_player.identity_changed.is_connected(_on_identity_changed):
			_bound_player.identity_changed.disconnect(_on_identity_changed)
	_bound_player = player
	if _bound_player != null:
		_bound_player.vitals_changed.connect(_on_vitals_changed)
		_bound_player.identity_changed.connect(_on_identity_changed)
		_refresh_all()


func get_bound_player() -> PlayerController:
	return _bound_player


func _refresh_all() -> void:
	if _bound_player == null:
		return
	_on_identity_changed(
		_bound_player.get_display_name(),
		_bound_player.get_character_level(),
		_bound_player.get_character_class()
	)
	_on_vitals_changed(
		_bound_player.get_hit_points(),
		_bound_player.get_max_hit_points(),
		_bound_player.get_skill_points(),
		_bound_player.get_max_skill_points()
	)


func _on_vitals_changed(hit_points: int, max_hit_points: int, skill_points: int, max_skill_points: int) -> void:
	if _hit_points_bar != null:
		_hit_points_bar.max_value = maxi(max_hit_points, 1)
		_hit_points_bar.value = hit_points
	if _hit_points_value != null:
		_hit_points_value.text = "%d / %d" % [hit_points, max_hit_points]
	if _skill_points_bar != null:
		_skill_points_bar.max_value = maxi(max_skill_points, 1)
		_skill_points_bar.value = skill_points
	if _skill_points_value != null:
		_skill_points_value.text = "%d / %d" % [skill_points, max_skill_points]


func _on_identity_changed(display_name: String, character_level: int, character_class: String) -> void:
	if _name_label != null:
		_name_label.text = display_name
	if _level_label != null:
		_level_label.text = "Lv. %d" % character_level
	if _class_label != null:
		_class_label.text = character_class


func get_displayed_name() -> String:
	return _name_label.text if _name_label != null else ""


func get_displayed_level() -> String:
	return _level_label.text if _level_label != null else ""


func get_displayed_class() -> String:
	return _class_label.text if _class_label != null else ""


func get_displayed_hit_points_text() -> String:
	return _hit_points_value.text if _hit_points_value != null else ""


func get_displayed_skill_points_text() -> String:
	return _skill_points_value.text if _skill_points_value != null else ""


func get_hit_points_bar() -> ProgressBar:
	return _hit_points_bar


func get_skill_points_bar() -> ProgressBar:
	return _skill_points_bar
