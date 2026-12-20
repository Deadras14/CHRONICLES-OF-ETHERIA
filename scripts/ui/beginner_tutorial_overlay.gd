class_name BeginnerTutorialOverlay
extends Control
## Interactive 25-Step Beginner Onboarding Tutorial for new characters entering Asteria.
## Supports PC & Android control hints, pause/resume/skip/replay, combat non-interruption,
## per-character persistence, and duplicate reward prevention.

signal step_changed(step_num: int, total_steps: int)
signal tutorial_completed(reward: Dictionary)
signal tutorial_skipped

const STEPS: Array[Dictionary] = [
	{"id": 1, "title": "Welcome to Chronicles of Etheria", "pc": "Your journey begins in the realm of Etheria. Press NEXT to begin.", "mobile": "Your journey begins in Etheria. Tap NEXT to begin."},
	{"id": 2, "title": "Welcome to Asteria", "pc": "Asteria is your safe starting town with quest NPCs, merchants, and portals.", "mobile": "Asteria is your safe starting town with NPCs, shops, and portals."},
	{"id": 3, "title": "Movement & Camera", "pc": "Use W/A/S/D to move and hold Right Mouse to orbit the camera.", "mobile": "Use the left virtual joystick to move and drag the right screen to rotate camera."},
	{"id": 4, "title": "Sprinting & Jumping", "pc": "Hold Shift to sprint and press Space to jump over terrain.", "mobile": "Tap the Sprint or Jump button on the right action cluster."},
	{"id": 5, "title": "Inspect the Minimap", "pc": "Check the top-right Minimap to track your position and nearby landmarks.", "mobile": "Check the top-right Minimap — tap anywhere on it to auto-walk."},
	{"id": 6, "title": "Open the World Map", "pc": "Press M to open the full illustrated World Map of Asteria.", "mobile": "Tap the Map button to open the illustrated World Map."},
	{"id": 7, "title": "Map Zoom & Click-to-Move", "pc": "Scroll to zoom the World Map and click any walkable spot to auto-navigate.", "mobile": "Pinch to zoom the World Map and tap any walkable spot to auto-navigate."},
	{"id": 8, "title": "Meet Village Elder Aldric", "pc": "Visit Village Elder Aldric near Asteria Plaza (0, -7) to learn the main story.", "mobile": "Tap Auto-Navigate or walk to Village Elder Aldric in Asteria Plaza."},
	{"id": 9, "title": "Accept Your First Quest", "pc": "Press E near Elder Aldric to accept your first Main Story quest.", "mobile": "Tap the Interact button near Elder Aldric to accept your first quest."},
	{"id": 10, "title": "Visit the Training Instructor", "pc": "Speak with Guard Captain Rhea (-3, 14) to prepare for frontier combat.", "mobile": "Head to Guard Captain Rhea at the southern gate to learn combat."},
	{"id": 11, "title": "Practice Basic Attacks", "pc": "Left-click or press 1 to perform your class's Basic Attack.", "mobile": "Tap the Attack button on the bottom-right combat cluster."},
	{"id": 12, "title": "Cast Your First Class Skill", "pc": "Press 2 on your Skill Hotbar to unleash your first active class skill.", "mobile": "Tap Skill Slot 2 to cast your first active class ability."},
	{"id": 13, "title": "Open Character Profile", "pc": "Open Character & Gear from the menu (or press C) to inspect your stats.", "mobile": "Open Menu -> Character & Gear to inspect your Character Profile."},
	{"id": 14, "title": "Base Level & Job Level", "pc": "Base Level increases core HP/stats; Job Level unlocks Job 1 & Job 2 skills.", "mobile": "Base Level boosts core stats; Job Level unlocks Job 1 & Job 2 abilities."},
	{"id": 15, "title": "Primary Stats (STR–LUK)", "pc": "STR boosts ATK, AGI boosts Speed/Evasion, VIT boosts HP/DEF, INT boosts Magic, DEX boosts Accuracy, LUK boosts Crit.", "mobile": "STR=ATK, AGI=Speed, VIT=HP/DEF, INT=Magic, DEX=Accuracy, LUK=Crit."},
	{"id": 16, "title": "Allocate Stat Points", "pc": "Click '+' next to a primary stat in your Character Profile to invest Stat Points.", "mobile": "Tap '+' next to a primary stat to spend your available Stat Points."},
	{"id": 17, "title": "Open Equipment Slots", "pc": "View your 12 equipment slots: Head, Chest, Hands, Feet, Belt, Cape, Weapons & Accessories.", "mobile": "Inspect all 12 equipment slots surrounding your 3D character."},
	{"id": 18, "title": "Equip Beginner Armor", "pc": "Equip your Adventurer's Belt and Traveler's Cloak from the Equipment screen.", "mobile": "Tap Equip on your starter Belt and Cloak to wear them."},
	{"id": 19, "title": "Dynamic 3D Armor Appearance", "pc": "Rotate the 3D character preview — equipped armor visibly updates your character!", "mobile": "Drag the 3D preview — equipped armor updates your actual 3D hero!"},
	{"id": 20, "title": "Open Your Inventory", "pc": "Press I to view your Inventory grid, consumables, and enhancement materials.", "mobile": "Open Menu -> Inventory to manage items and enhancement stones."},
	{"id": 21, "title": "Defeat Frontier Monsters", "pc": "Head south of Asteria Gate to defeat Level 1 Slimes and frontier creatures.", "mobile": "Head south of Asteria Gate and defeat Level 1 frontier monsters."},
	{"id": 22, "title": "Collect Monster Drops", "pc": "Defeated monsters drop Gold, crafting ores, and equipment upgrades.", "mobile": "Collect Gold, crafting ores, and gear dropped by defeated monsters."},
	{"id": 23, "title": "Pet Companions", "pc": "Open Progression -> Pets to summon a loyal pet companion that grows with you.", "mobile": "Open Progression -> Pets to hatch and summon a loyal pet companion."},
	{"id": 24, "title": "Parties, Dungeons & Raids", "pc": "Form parties in Social to challenge the Forgotten Catacombs and World Boss Vorath!", "mobile": "Form a party to enter the Forgotten Catacombs and World Boss Raids!"},
	{"id": 25, "title": "Tutorial Complete!", "pc": "You are ready for Etheria! Claim your starter reward (250 Gold + 3 Enhancement Stones).", "mobile": "You are ready for Etheria! Tap Complete to claim your starter reward."},
]

var _char_id: int = 1
var _current_step: int = 1
var _status: String = "active" # active, paused, skipped, completed
var _reward_claimed: bool = false
var _in_combat: bool = false
var _tips_enabled: bool = true

var _card: PanelContainer
var _step_lbl: Label
var _title_lbl: Label
var _body_lbl: Label
var _next_btn: Button
var _pause_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	_refresh()


func start_for_character(char_id: int, saved_step: int = 1, saved_status: String = "active", reward_claimed: bool = false) -> void:
	_char_id = char_id
	_current_step = clampi(saved_step, 1, STEPS.size())
	_status = saved_status
	_reward_claimed = reward_claimed
	visible = (_status == "active" and _tips_enabled and not _in_combat)
	_refresh()


func set_in_combat(in_combat: bool) -> void:
	_in_combat = in_combat
	if _card != null:
		_card.visible = (_status == "active" and _tips_enabled and not _in_combat)


func advance_step() -> Dictionary:
	if _status != "active":
		return {"ok": false, "status": _status}
	if _current_step < STEPS.size():
		_current_step += 1
		_refresh()
		step_changed.emit(_current_step, STEPS.size())
		return {"ok": true, "step": _current_step, "status": _status}
	# Step 25 -> Complete & claim one-time reward
	_status = "completed"
	visible = false
	var reward := claim_tutorial_reward()
	tutorial_completed.emit(reward)
	return {"ok": true, "step": 25, "status": "completed", "reward": reward}


func claim_tutorial_reward() -> Dictionary:
	if _reward_claimed:
		return {"ok": false, "message": "Tutorial reward already claimed."}
	_reward_claimed = true
	return {"ok": true, "gold": 250, "item_id": "mat_enhance_stone", "qty": 3}


func pause_tutorial() -> void:
	if _status == "active":
		_status = "paused"
		visible = false


func resume_tutorial() -> void:
	if _status == "paused" or _status == "skipped":
		_status = "active"
		visible = not _in_combat
		_refresh()


func skip_tutorial() -> void:
	_status = "skipped"
	visible = false
	tutorial_skipped.emit()


func replay_tutorial() -> void:
	_current_step = 1
	_status = "active"
	visible = not _in_combat
	_refresh()


func get_state_snapshot() -> Dictionary:
	return {
		"character_id": _char_id,
		"current_step": _current_step,
		"status": _status,
		"reward_claimed": _reward_claimed,
	}


func _refresh() -> void:
	if _title_lbl == null:
		return
	var idx := clampi(_current_step - 1, 0, STEPS.size() - 1)
	var s: Dictionary = STEPS[idx]
	var is_mobile := OS.get_name() == "Android" or OS.get_name() == "iOS"
	_step_lbl.text = "BEGINNER GUIDE  •  STEP %d / %d" % [_current_step, STEPS.size()]
	_title_lbl.text = str(s["title"])
	_body_lbl.text = str(s["mobile"] if is_mobile else s["pc"])
	_next_btn.text = "COMPLETE & CLAIM" if _current_step >= STEPS.size() else "NEXT STEP ->"


func _build_ui() -> void:
	_card = PanelContainer.new()
	_card.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_card.offset_left = -230
	_card.offset_right = 230
	_card.offset_top = 18
	_card.offset_bottom = 148
	_card.mouse_filter = Control.MOUSE_FILTER_STOP
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.07, 0.13, 0.94)
	sb.border_color = Color(0.86, 0.70, 0.28)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_card.add_theme_stylebox_override("panel", sb)
	add_child(_card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 5)
	_card.add_child(vb)

	_step_lbl = Label.new()
	_step_lbl.add_theme_font_size_override("font_size", 10)
	_step_lbl.add_theme_color_override("font_color", Color(0.50, 0.88, 1.0))
	vb.add_child(_step_lbl)

	_title_lbl = Label.new()
	_title_lbl.add_theme_font_size_override("font_size", 14)
	_title_lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.38))
	vb.add_child(_title_lbl)

	_body_lbl = Label.new()
	_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body_lbl.add_theme_font_size_override("font_size", 12)
	_body_lbl.add_theme_color_override("font_color", Color(0.92, 0.94, 1.0))
	vb.add_child(_body_lbl)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	vb.add_child(btns)
	_next_btn = Button.new()
	_next_btn.pressed.connect(func() -> void: advance_step())
	btns.add_child(_next_btn)
	_pause_btn = Button.new()
	_pause_btn.text = "Pause"
	_pause_btn.pressed.connect(pause_tutorial)
	btns.add_child(_pause_btn)
	var skip_btn := Button.new()
	skip_btn.text = "Skip"
	skip_btn.pressed.connect(skip_tutorial)
	btns.add_child(skip_btn)
