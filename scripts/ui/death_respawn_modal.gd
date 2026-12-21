class_name DeathRespawnModal
extends Control
## Death & Respawn overlay modal shown when the player's HP reaches 0.

signal respawn_requested

const RESPAWN_DELAY_SEC: float = 5.0

var _title_label: Label
var _reason_label: Label
var _xp_label: Label
var _save_point_label: Label
var _respawn_btn: Button
var _card: PanelContainer
var _countdown: float = 0.0


func _init() -> void:
	name = "DeathRespawnModal"
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false


func _ready() -> void:
	_build_ui()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.03, 0.02, 0.05, 0.78)
	add_child(backdrop)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_card = PanelContainer.new()
	_card.custom_minimum_size = Vector2(460, 290)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.08, 0.13, 0.96)
	style.border_color = Color(0.75, 0.22, 0.22, 0.95)
	style.set_border_width_all(2)
	style.set_corner_radius_all(10)
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	_card.add_theme_stylebox_override("panel", style)
	center.add_child(_card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_card.add_child(vbox)

	_title_label = Label.new()
	_title_label.text = "YOU HAVE FALLEN"
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 24)
	_title_label.add_theme_color_override("font_color", Color(0.95, 0.30, 0.30))
	vbox.add_child(_title_label)

	_reason_label = Label.new()
	_reason_label.text = "Defeated in combat."
	_reason_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reason_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reason_label.add_theme_font_size_override("font_size", 14)
	_reason_label.add_theme_color_override("font_color", Color(0.88, 0.89, 0.94))
	vbox.add_child(_reason_label)

	var sep := HSeparator.new()
	vbox.add_child(sep)

	_xp_label = Label.new()
	_xp_label.text = "XP Penalty: 0 XP"
	_xp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_xp_label.add_theme_font_size_override("font_size", 14)
	_xp_label.add_theme_color_override("font_color", Color(0.96, 0.72, 0.28))
	vbox.add_child(_xp_label)

	_save_point_label = Label.new()
	_save_point_label.text = "Respawn Point: Asteria Sanctuary"
	_save_point_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_save_point_label.add_theme_font_size_override("font_size", 14)
	_save_point_label.add_theme_color_override("font_color", Color(0.65, 0.85, 1.0))
	vbox.add_child(_save_point_label)

	var hint := Label.new()
	hint.text = "A Cleric in your party may also resurrect you where you fell."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.68, 0.72, 0.80))
	vbox.add_child(hint)

	_respawn_btn = Button.new()
	_respawn_btn.text = "Respawn in 5s..."
	_respawn_btn.disabled = true
	_respawn_btn.custom_minimum_size = Vector2(240, 44)
	_respawn_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	KenneyUIBridge.style_button(_respawn_btn, "confirm")
	_respawn_btn.pressed.connect(func() -> void:
		if _countdown > 0.0:
			return
		hide_modal()
		respawn_requested.emit()
	)
	vbox.add_child(_respawn_btn)


func _process(delta: float) -> void:
	if not visible or _countdown <= 0.0 or _respawn_btn == null:
		return
	_countdown = maxf(_countdown - delta, 0.0)
	if _countdown <= 0.0:
		_respawn_btn.disabled = false
		_respawn_btn.text = "Respawn at Save Point"
	else:
		_respawn_btn.disabled = true
		_respawn_btn.text = "Respawn in %ds..." % int(ceil(_countdown))


func show_death(char_name: String, defeat_reason: String, xp_lost: int, save_point_name: String) -> void:
	if _title_label == null:
		_build_ui()
	_title_label.text = "%s HAS FALLEN" % char_name.to_upper()
	_reason_label.text = defeat_reason if not defeat_reason.is_empty() else "Defeated in combat."
	_xp_label.text = "Experience Lost: -%d XP" % maxi(xp_lost, 0)
	_save_point_label.text = "Save Point: %s" % save_point_name
	_countdown = RESPAWN_DELAY_SEC
	if _respawn_btn != null:
		_respawn_btn.disabled = true
		_respawn_btn.text = "Respawn in %ds..." % int(ceil(_countdown))
	visible = true


func hide_modal() -> void:
	visible = false
