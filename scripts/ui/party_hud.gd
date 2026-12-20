class_name PartyHud
extends VBoxContainer

## Compact FIELDWARD Party Member Frames displayed on the left HUD when in a party.

const EtheriaAuthTheme := preload("res://scripts/ui/login/auth_theme.gd")

var _social: SocialManager


func bind_manager(sm: SocialManager) -> void:
	_social = sm
	if _social != null and not _social.party_updated.is_connected(refresh):
		_social.party_updated.connect(refresh)
	refresh()


func _ready() -> void:
	visible = false
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	offset_left = 18
	offset_top = 160
	offset_right = 270
	add_theme_constant_override("separation", 6)


func refresh() -> void:
	if _social == null:
		visible = false
		return
	for c in get_children():
		c.queue_free()

	var pty := _social.get_party_for_character()
	if pty.is_empty():
		visible = false
		return
	visible = true

	var lid := int(pty["leader_id"])
	for mid in pty["members"]:
		var p := _social.get_player_identity(int(mid))
		if p.is_empty():
			continue
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", EtheriaAuthTheme.make_glass_panel_style())
		add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 3)
		card.add_child(vb)

		var nm := Label.new()
		nm.text = "%s%s (Lv.%d %s)" % [
			"[L] " if int(mid) == lid else "", str(p["name"]), int(p["level"]), str(p["class_id"]).capitalize()
		]
		nm.add_theme_font_size_override("font_size", 12)
		nm.add_theme_color_override("font_color", EtheriaAuthTheme.COL_GOLD_BRIGHT if int(mid) == lid else EtheriaAuthTheme.COL_TEXT_PRIMARY)
		vb.add_child(nm)

		var hp := ProgressBar.new()
		hp.show_percentage = false
		hp.custom_minimum_size = Vector2(0, 8)
		hp.max_value = maxi(int(p.get("max_hp", 100)), 1)
		hp.value = int(p.get("hp", 100))
		vb.add_child(hp)
