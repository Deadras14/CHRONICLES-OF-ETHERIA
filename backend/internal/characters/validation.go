package characters

import (
	"errors"
	"strings"
)

const (
	MinCharacterNameLen  = 3
	MaxCharacterNameLen  = 20
	MaxCharactersPerAcct = 6
)

type Appearance struct {
	AppearanceType string `json:"appearance_type"` // "male" or "female"
	ModelVariant   string `json:"model_variant"`
	ShowHeadgear   bool   `json:"show_headgear"`
	ShowCape       bool   `json:"show_cape"`
	OutfitTint     string `json:"outfit_tint"`
	WeaponStyle    string `json:"weapon_style"`
}

var allowedVariantsByClass = map[string]map[string]bool{
	"warrior": {"knight": true, "barbarian": true},
	"mage":    {"mage": true},
	"archer":  {"rogue": true, "rogue_hooded": true},
	"thief":   {"rogue": true, "rogue_hooded": true},
	"cleric":  {"mage": true},
}

var allowedTints = map[string]bool{
	"default":  true,
	"sapphire": true,
	"crimson":  true,
	"emerald":  true,
	"gold":     true,
	"obsidian": true,
}

var allowedWeaponsByClass = map[string]map[string]bool{
	"warrior": {"sword_shield": true, "greatsword": true, "axe_shield": true},
	"mage":    {"staff": true, "wand_tome": true},
	"archer":  {"heavy_crossbow": true, "hand_crossbow": true},
	"thief":   {"dual_daggers": true, "dagger_throw": true},
	"cleric":  {"wand_tome": true, "staff": true},
}

var allowedRegions = map[string]bool{
	"ph-mnl":    true,
	"sg-sin":    true,
	"jp-tyo":    true,
	"kr-sel":    true,
	"hk-hkg":    true,
	"th-bkk":    true,
	"id-jkt":    true,
	"my-kul":    true,
	"local-dev": true,
}

func ValidateCharacterName(raw string) (string, string, error) {
	trimmed := strings.TrimSpace(raw)
	if trimmed == "" {
		return "", "", errors.New("character name is required")
	}
	for strings.Contains(trimmed, "  ") {
		trimmed = strings.ReplaceAll(trimmed, "  ", " ")
	}
	if len(trimmed) < MinCharacterNameLen || len(trimmed) > MaxCharacterNameLen {
		return "", "", errors.New("character name must be between 3 and 20 characters")
	}
	for i := 0; i < len(trimmed); i++ {
		c := trimmed[i]
		isAlpha := (c >= 'A' && c <= 'Z') || (c >= 'a' && c <= 'z')
		isDigit := c >= '0' && c <= '9'
		isAllowedPunct := c == '_' || c == '-' || c == ' '
		if !isAlpha && !isDigit && !isAllowedPunct {
			return "", "", errors.New("character name may only contain letters, numbers, spaces, underscores, and hyphens")
		}
	}
	return trimmed, strings.ToLower(trimmed), nil
}

func ValidateAppearance(classID string, raw *Appearance) (Appearance, error) {
	if raw == nil {
		return defaultAppearance(classID), nil
	}
	app := *raw
	app.AppearanceType = strings.ToLower(strings.TrimSpace(app.AppearanceType))
	if app.AppearanceType == "" {
		app.AppearanceType = "male"
	} else if app.AppearanceType != "male" && app.AppearanceType != "female" {
		return Appearance{}, errors.New("appearance_type must be male or female")
	}
	variants := allowedVariantsByClass[classID]
	if app.ModelVariant == "" {
		app.ModelVariant = defaultAppearance(classID).ModelVariant
	} else if !variants[app.ModelVariant] {
		return Appearance{}, errors.New("invalid model_variant for selected class")
	}

	if app.OutfitTint == "" {
		app.OutfitTint = defaultAppearance(classID).OutfitTint
	} else if !allowedTints[app.OutfitTint] {
		return Appearance{}, errors.New("invalid outfit_tint")
	}

	weapons := allowedWeaponsByClass[classID]
	if app.WeaponStyle == "" {
		app.WeaponStyle = defaultAppearance(classID).WeaponStyle
	} else if !weapons[app.WeaponStyle] {
		return Appearance{}, errors.New("invalid weapon_style for selected class")
	}
	return app, nil
}

func ValidateRegion(raw string) (string, error) {
	region := strings.TrimSpace(strings.ToLower(raw))
	if region == "" {
		return "ph-mnl", nil
	}
	if !allowedRegions[region] {
		return "", errors.New("invalid region")
	}
	return region, nil
}

func defaultAppearance(classID string) Appearance {
	switch classID {
	case "warrior":
		return Appearance{AppearanceType: "male", ModelVariant: "knight", ShowHeadgear: true, ShowCape: true, OutfitTint: "default", WeaponStyle: "sword_shield"}
	case "mage":
		return Appearance{AppearanceType: "male", ModelVariant: "mage", ShowHeadgear: true, ShowCape: true, OutfitTint: "sapphire", WeaponStyle: "staff"}
	case "archer":
		return Appearance{AppearanceType: "male", ModelVariant: "rogue_hooded", ShowHeadgear: true, ShowCape: true, OutfitTint: "emerald", WeaponStyle: "heavy_crossbow"}
	case "thief":
		return Appearance{AppearanceType: "male", ModelVariant: "rogue", ShowHeadgear: false, ShowCape: true, OutfitTint: "obsidian", WeaponStyle: "dual_daggers"}
	case "cleric":
		return Appearance{AppearanceType: "male", ModelVariant: "mage", ShowHeadgear: false, ShowCape: true, OutfitTint: "gold", WeaponStyle: "wand_tome"}
	default:
		return Appearance{AppearanceType: "male", ModelVariant: "knight", ShowHeadgear: true, ShowCape: true, OutfitTint: "default", WeaponStyle: "sword_shield"}
	}
}
