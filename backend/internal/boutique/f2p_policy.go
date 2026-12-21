package boutique

import (
	"fmt"
	"net/http"
	"strings"
)

// FreeToPlayPolicy is the authoritative Free-to-Play & No-Pay-to-Win guarantee for Chronicles of Etheria.
type FreeToPlayPolicy struct {
	Version               string   `json:"version"`
	CoreGameFreeToPlay    bool     `json:"core_game_free_to_play"`
	PayToWinProhibited    bool     `json:"pay_to_win_prohibited"`
	VoluntarySupportOnly  bool     `json:"voluntary_support_only"`
	OutageGameplaySafe    bool     `json:"outage_gameplay_safe"`
	FreeGameplayGuarantee []string `json:"free_gameplay_guarantee"`
	ProhibitedPaidEffects []string `json:"prohibited_paid_effects"`
}

var AuthoritativeF2PPolicy = FreeToPlayPolicy{
	Version:              "1.0",
	CoreGameFreeToPlay:   true,
	PayToWinProhibited:   true,
	VoluntarySupportOnly: true,
	OutageGameplaySafe:   true,
	FreeGameplayGuarantee: []string{
		"All 5 classes (Warrior, Mage, Archer, Thief, Cleric) playable free",
		"Level 1 to Level 100 progression with zero level paywalls",
		"All main story, side quests, dungeons, world bosses, guilds, parties, and PvP accessible free",
		"All combat equipment, enhancement materials, crafting, pets, and mounts earnable via gameplay",
		"Legendary pets and Legendary mounts obtainable via rare gameplay drops and achievements",
	},
	ProhibitedPaidEffects: []string{
		"combat_damage", "hp_bonus", "mp_bonus", "defense_bonus", "crit_bonus",
		"stat_points", "skill_points", "character_levels", "xp_boost",
		"drop_rate_boost", "exclusive_dungeon_access", "pvp_advantage",
		"pet_combat_power", "mount_speed_bonus",
	},
}

var allowedCosmeticSlots = map[string]bool{
	"outfit":          true,
	"weapon_skin":     true,
	"armor_skin":      true,
	"aura":            true,
	"wings":           true,
	"mount":           true,
	"pet":             true,
	"emote":           true,
	"hair":            true,
	"wardrobe_slot":   true,
	"supporter_title": true,
}

var forbiddenP2WKeywords = []string{
	"+% atk", "+% dmg", "damage bonus", "xp boost", "drop rate boost",
	"stat point", "skill point", "pvp power", "combat advantage", "instant level",
}

// ValidateCosmeticProductNoP2W enforces strict No-Pay-to-Win rules across all boutique & supporter items.
func ValidateCosmeticProductNoP2W(p CosmeticProduct) error {
	if !allowedCosmeticSlots[strings.ToLower(strings.TrimSpace(p.Slot))] {
		return fmt.Errorf("product %s uses non-cosmetic slot %q", p.ProductID, p.Slot)
	}
	desc := strings.ToLower(p.Description)
	for _, kw := range forbiddenP2WKeywords {
		if strings.Contains(desc, kw) {
			return fmt.Errorf("product %s description contains prohibited P2W term %q", p.ProductID, kw)
		}
	}
	return nil
}

func (s *Service) f2pPolicyHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		writeJSON(w, http.StatusMethodNotAllowed, map[string]any{"error": "method not allowed"})
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"policy":             AuthoritativeF2PPolicy,
		"supporter_packages": []string{"sup_bronze", "sup_silver", "sup_gold", "sup_founder"},
	})
}
