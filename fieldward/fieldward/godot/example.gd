extends Control

func _ready() -> void:
	var theme := load("res://fieldward/fieldward/godot/fieldward_theme.tres") as Theme
	if theme == null:
		push_error("Copy the fieldward folder to res://fieldward/ first.")
		return
	self.theme = theme
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Color(0.04, 0.08, 0.06)
	back.size = Vector2(1920, 1080)
	add_child(back)
	var panel := PanelContainer.new()
	panel.position = Vector2(80, 60)
	panel.size = Vector2(820, 960)
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	panel.add_child(box)
	var title := Label.new()
	title.text = "FIELDWARD"
	title.theme_type_variation = &"HeaderLarge"
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Godot 4 theme example"
	sub.theme_type_variation = &"HeaderMedium"
	box.add_child(sub)
	var label := Label.new()
	label.text = "Body text in EB Garamond, ivory on forest green."
	box.add_child(label)
	for t in ["Continue", "Settings"]:
		var b := Button.new()
		b.text = t
		b.custom_minimum_size = Vector2(320, 58)
		box.add_child(b)
	var green := Button.new()
	green.text = "Start"
	green.theme_type_variation = &"ButtonGreen"
	green.custom_minimum_size = Vector2(320, 62)
	box.add_child(green)
	var off := Button.new()
	off.text = "Locked"
	off.disabled = true
	off.custom_minimum_size = Vector2(320, 58)
	box.add_child(off)
	var edit := LineEdit.new()
	edit.placeholder_text = "Search..."
	edit.custom_minimum_size = Vector2(0, 50)
	box.add_child(edit)
	var check := CheckBox.new()
	check.text = "Reduce motion"
	check.button_pressed = true
	box.add_child(check)
	var check2 := CheckBox.new()
	check2.text = "Subtitles"
	box.add_child(check2)
	var slider := HSlider.new()
	slider.value = 60
	slider.custom_minimum_size = Vector2(0, 40)
	box.add_child(slider)
	var bar := ProgressBar.new()
	bar.value = 70
	bar.custom_minimum_size = Vector2(300, 30)
	box.add_child(bar)
	var tabs := TabContainer.new()
	tabs.position = Vector2(980, 60)
	tabs.size = Vector2(860, 560)
	add_child(tabs)
	for n in ["Gear", "Tools", "Materials"]:
		var page := VBoxContainer.new()
		page.name = n
		tabs.add_child(page)
	var grid := GridContainer.new()
	grid.columns = 5
	(tabs.get_child(0) as Control).add_child(grid)
	var icon := load("res://fieldward/fieldward/icons/items/item_amber_nugget.png") as Texture2D
	for i in 10:
		var s := Button.new()
		s.theme_type_variation = &"SlotButton"
		s.custom_minimum_size = Vector2(110, 110)
		s.icon = icon if i < 4 else null
		s.expand_icon = true
		grid.add_child(s)
	var card := PanelContainer.new()
	card.theme_type_variation = &"CardPanel"
	card.position = Vector2(980, 680)
	card.size = Vector2(420, 300)
	add_child(card)
	var cl := Label.new()
	cl.text = "Card panel"
	card.add_child(cl)
	var list := ItemList.new()
	list.position = Vector2(1440, 680)
	list.size = Vector2(400, 300)
	for n in ["Ranger", "Warden", "Sage"]:
		list.add_item(n)
	list.fixed_column_width = 236
	list.select(1)
	add_child(list)

