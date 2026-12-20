package progression

import (
	"database/sql"
	"encoding/json"
	"math"
	"net/http"
	"strings"

	"chronicles-backend/backend/internal/auth"
)

type MonsterDef struct {
	ID             string `json:"id"`
	Name           string `json:"name"`
	Level          int    `json:"level"`
	Zone           string `json:"zone"`
	Classification string `json:"classification"`
	BaseHP         int    `json:"base_hp"`
	BaseMP         int    `json:"base_mp"`
	BaseATK        int    `json:"base_atk"`
	BaseDEF        int    `json:"base_def"`
}

var MonsterCatalog = map[string]MonsterDef{
	"tiny_slime":       {ID: "tiny_slime", Name: "Tiny Slime", Level: 1, Zone: "beginner_meadow", Classification: "normal", BaseHP: 72, BaseMP: 35, BaseATK: 6, BaseDEF: 2},
	"meadow_frog":      {ID: "meadow_frog", Name: "Meadow Toad", Level: 2, Zone: "beginner_meadow", Classification: "normal", BaseHP: 84, BaseMP: 40, BaseATK: 8, BaseDEF: 3},
	"field_rat":        {ID: "field_rat", Name: "Plague Rat", Level: 3, Zone: "beginner_meadow", Classification: "normal", BaseHP: 92, BaseMP: 35, BaseATK: 9, BaseDEF: 3},
	"field_serpent":    {ID: "field_serpent", Name: "Field Serpent", Level: 3, Zone: "whispering_fields", Classification: "normal", BaseHP: 96, BaseMP: 50, BaseATK: 10, BaseDEF: 3},
	"briar_spider":     {ID: "briar_spider", Name: "Briar Spider", Level: 4, Zone: "whispering_fields", Classification: "normal", BaseHP: 112, BaseMP: 55, BaseATK: 11, BaseDEF: 4},
	"gilded_wasp":      {ID: "gilded_wasp", Name: "Gilded Frontier Wasp", Level: 5, Zone: "whispering_fields", Classification: "rare", BaseHP: 125, BaseMP: 75, BaseATK: 12, BaseDEF: 4},
	"dusk_bat":         {ID: "dusk_bat", Name: "Dusk Bat", Level: 5, Zone: "forest_outskirts", Classification: "normal", BaseHP: 108, BaseMP: 70, BaseATK: 11, BaseDEF: 4},
	"venom_adder":      {ID: "venom_adder", Name: "Venomous Adder", Level: 6, Zone: "forest_outskirts", Classification: "normal", BaseHP: 128, BaseMP: 65, BaseATK: 14, BaseDEF: 5},
	"forest_spider":    {ID: "forest_spider", Name: "Thornwood Spider", Level: 7, Zone: "forest_outskirts", Classification: "normal", BaseHP: 140, BaseMP: 70, BaseATK: 15, BaseDEF: 6},
	"ancient_wasp":     {ID: "ancient_wasp", Name: "Venomtail Hornet", Level: 8, Zone: "ancient_forest", Classification: "normal", BaseHP: 145, BaseMP: 85, BaseATK: 16, BaseDEF: 5},
	"moss_warden":      {ID: "moss_warden", Name: "Void-Touched Warden", Level: 9, Zone: "ancient_forest", Classification: "elite", BaseHP: 195, BaseMP: 100, BaseATK: 18, BaseDEF: 9},
	"ancient_wyrmling": {ID: "ancient_wyrmling", Name: "Ancient Forest Wyrm", Level: 10, Zone: "ancient_forest", Classification: "elite", BaseHP: 220, BaseMP: 120, BaseATK: 20, BaseDEF: 9},
	"skeleton_warrior": {ID: "skeleton_warrior", Name: "Skeleton Warrior", Level: 8, Zone: "forgotten_catacombs", Classification: "normal", BaseHP: 160, BaseMP: 75, BaseATK: 16, BaseDEF: 7},
	"crypt_guardian":   {ID: "crypt_guardian", Name: "Crypt Guardian", Level: 10, Zone: "forgotten_catacombs", Classification: "elite", BaseHP: 215, BaseMP: 120, BaseATK: 20, BaseDEF: 9},
	"void_titan":       {ID: "void_titan", Name: "The Void Titan", Level: 18, Zone: "ancient_forest", Classification: "boss", BaseHP: 280, BaseMP: 260, BaseATK: 28, BaseDEF: 12},
}

func ComputeMonsterRewards(def MonsterDef) (int64, int64) {
	xpMult := 1.0
	switch def.Classification {
	case "strong", "rare":
		xpMult = 2.0
	case "elite":
		xpMult = 3.5
	case "mini_boss":
		xpMult = 8.0
	case "boss":
		xpMult = 15.0
	}
	xp := int64(math.Round((24.0 + float64(def.Level-1)*16.0) * xpMult))
	gold := int64(math.Round((8.0 + float64(def.Level-1)*5.0) * xpMult))
	return xp, gold
}

func (s *Service) monstersHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method == http.MethodGet {
		writeJSON(w, http.StatusOK, map[string]any{"monsters": MonsterCatalog})
		return
	}
	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var req struct {
		CharacterID        int    `json:"character_id"`
		MonsterID          string `json:"monster_id"`
		KillNonce          string `json:"kill_nonce"`
		DamageContributed  int    `json:"damage_contributed"`
	}
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
		writeJSONError(w, http.StatusBadRequest, "invalid json")
		return
	}
	if req.CharacterID <= 0 || strings.TrimSpace(req.KillNonce) == "" || req.DamageContributed <= 0 {
		writeJSONError(w, http.StatusBadRequest, "invalid kill claim")
		return
	}
	def, exists := MonsterCatalog[strings.ToLower(strings.TrimSpace(req.MonsterID))]
	if !exists {
		writeJSONError(w, http.StatusNotFound, "unknown monster_id")
		return
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var charLevel int
	var charXP, charGold int64
	err = tx.QueryRowContext(r.Context(),
		`SELECT level, experience, gold FROM characters WHERE id = $1 AND account_id = $2 FOR UPDATE`,
		req.CharacterID, ident.AccountID,
	).Scan(&charLevel, &charXP, &charGold)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	xpReward, goldReward := ComputeMonsterRewards(def)
	res, err := tx.ExecContext(r.Context(),
		`INSERT INTO character_monster_kills (character_id, monster_id, zone_id, kill_nonce, xp_awarded, gold_awarded)
		 VALUES ($1, $2, $3, $4, $5, $6) ON CONFLICT (character_id, kill_nonce) DO NOTHING`,
		req.CharacterID, def.ID, def.Zone, req.KillNonce, xpReward, goldReward,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	rows, _ := res.RowsAffected()
	if rows == 0 {
		writeJSONError(w, http.StatusConflict, "duplicate kill claim")
		return
	}

	newLv, newXP, lvGained := ApplyXP(charLevel, charXP, xpReward)
	newGold := charGold + goldReward
	if _, err := tx.ExecContext(r.Context(),
		`UPDATE characters SET level = $1, experience = $2, gold = $3 WHERE id = $4`,
		newLv, newXP, newGold, req.CharacterID,
	); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"monster_id":    def.ID,
		"xp_awarded":    xpReward,
		"gold_awarded":  goldReward,
		"level":         newLv,
		"experience":    newXP,
		"gold":          newGold,
		"levels_gained": lvGained,
	})
}
