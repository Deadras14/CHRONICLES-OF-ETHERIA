class_name EtheriaCreditsModal
extends Control

## Reusable Credits / About modal preserving creator attribution and
## third-party open-source / asset licenses.

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")


static func create_modal(parent: Control) -> EtheriaCreditsModal:
	var modal := EtheriaCreditsModal.new()
	modal.visible = false
	modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	parent.add_child(modal)
	return modal


func _ready() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.015, 0.02, 0.05, 0.80)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(520, 0)
	card.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
	center.add_child(card)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)

	var f_title := EtheriaAuthTheme.font_title()
	var f_body := EtheriaAuthTheme.font_body()

	var title := Label.new()
	title.text = "CHRONICLES OF ETHERIA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		title.add_theme_font_override("font", f_title)
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD)
	box.add_child(title)

	var dev := Label.new()
	dev.text = "Developed by Ralph Emerson Almarez"
	dev.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if f_title != null:
		dev.add_theme_font_override("font", f_title)
	dev.add_theme_font_size_override("font_size", 14)
	dev.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT)
	box.add_child(dev)

	box.add_child(EtheriaAuthTheme.make_gold_divider("CREDITS & THIRD-PARTY LICENSES"))

	var body := Label.new()
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.text = (
		"Engine: Godot Engine 4.8 (MIT License)\n"
		+ "Backend: Go & PostgreSQL\n\n"
		+ "Third-Party Assets & Packs:\n"
		+ "• KayKit Adventurers & Dungeon Packs — Kay Lousberg (CC0 1.0)\n"
		+ "• Seahill VFX Godot 4 Kit — Seahill (CC0 1.0)\n"
		+ "• FIELDWARD Fantasy RPG UI Free Demo\n"
		+ "• Classic MMO RPG UI Free Sample Icons\n"
		+ "• Quaternius & Stylized Fantasy Sampler Assets\n\n"
		+ "All third-party assets remain the property of their respective creators."
	)
	if f_body != null:
		body.add_theme_font_override("font", f_body)
	body.add_theme_font_size_override("font_size", 13)
	body.add_theme_color_override("font_color", EtheriaAuthTheme.COL_TEXT_PRIMARY)
	box.add_child(body)

	var close_btn := Button.new()
	close_btn.text = "CLOSE"
	EtheriaAuthTheme.style_secondary_button(close_btn)
	close_btn.custom_minimum_size = Vector2(140, 40)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(func() -> void: visible = false)
	box.add_child(close_btn)
