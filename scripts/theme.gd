@tool
extends Node

# Theme configuration for CHRONICLES OF ETHERIA
# Based on FIELDWARD Fantasy RPG UI theme

enum Palette {
	MAIN_BG = 0,
	PRIMARY_GREEN,
	SECONDARY_GOLD,
	TEXT_ANTIQUE_GOLD,
}

func get_main_bg_color() -> Color:
	return Color(0.05, 0.06, 0.09, 1)

func get_primary_green() -> Color:
	return Color(0.32, 0.68, 0.45, 1)

func get_secondary_gold() -> Color:
	return Color(0.922, 0.769, 0.486, 1)

func get_text_antique_gold() -> Color:
	return Color(0.94, 0.894, 0.776, 1)

func get_font_path(name: String) -> String:
	match name:
		"Cinzel", "Cinzel-Bold":
			return "res://fieldward/fieldward/fonts/Cinzel-Bold.ttf"
		"EB Garamond", "EB-Garamond":
			return "res://fieldward/fieldward/fonts/EBGaramond-Medium.ttf"
		_:
			return ""

func validate_font(name: String) -> bool:
	return get_font_path(name) != ""
