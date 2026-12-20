package characters

type ClassDefinition struct {
	ID          string         `json:"id"`
	Name        string         `json:"name"`
	Role        string         `json:"role"`
	Description string         `json:"description"`
	BaseStats   map[string]int `json:"base_stats"`
}

var validClasses = map[string]ClassDefinition{
	"warrior": {
		ID:          "warrior",
		Name:        "Warrior",
		Role:        "Front-line Tank / Melee",
		Description: "Armored vanguard wielding sword and shield with high defense and durability.",
		BaseStats:   map[string]int{"hp": 140, "sp": 40, "str": 14, "agi": 8, "vit": 15, "int": 5, "dex": 9},
	},
	"mage": {
		ID:          "mage",
		Name:        "Mage",
		Role:        "Arcane Spellcaster",
		Description: "Scholar of the Veil who channels high-mana elemental sorcery from afar.",
		BaseStats:   map[string]int{"hp": 85, "sp": 120, "str": 5, "agi": 8, "vit": 7, "int": 16, "dex": 11},
	},
	"archer": {
		ID:          "archer",
		Name:        "Archer",
		Role:        "Ranged Precision",
		Description: "Sharp-eyed marksman specializing in ranged physical strikes and mobility.",
		BaseStats:   map[string]int{"hp": 100, "sp": 65, "str": 9, "agi": 13, "vit": 8, "int": 7, "dex": 16},
	},
	"thief": {
		ID:          "thief",
		Name:        "Thief",
		Role:        "Agile Critical Assassin",
		Description: "Swift dual-blade skirmisher built around evasion and critical strikes.",
		BaseStats:   map[string]int{"hp": 95, "sp": 60, "str": 10, "agi": 16, "vit": 7, "int": 6, "dex": 14},
	},
	"cleric": {
		ID:          "cleric",
		Name:        "Cleric",
		Role:        "Support & Healing",
		Description: "Sanctuary acolyte wielding restorative blessings and defensive wards.",
		BaseStats:   map[string]int{"hp": 110, "sp": 105, "str": 7, "agi": 8, "vit": 11, "int": 14, "dex": 10},
	},
}

func IsValidClass(classID string) bool {
	_, ok := validClasses[classID]
	return ok
}

func GetClass(classID string) (ClassDefinition, bool) {
	c, ok := validClasses[classID]
	return c, ok
}
