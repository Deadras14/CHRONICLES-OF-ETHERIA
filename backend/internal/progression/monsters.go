package progression

import (
	"database/sql"
	"encoding/json"
	"errors"
	"fmt"
	"math"
	"math/rand"
	"net/http"
	"strings"

	"chronicles-backend/backend/internal/auth"
	"chronicles-backend/backend/internal/inventory"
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

func SplitPartyReward(total int64, memberCount int) []int64 {
	if memberCount <= 0 {
		return []int64{}
	}
	shares := make([]int64, memberCount)
	base := total / int64(memberCount)
	for i := range shares {
		shares[i] = base
	}
	shares[0] += total % int64(memberCount)
	return shares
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
		CharacterID       int    `json:"character_id"`
		MonsterID         string `json:"monster_id"`
		KillNonce         string `json:"kill_nonce"`
		DamageContributed int    `json:"damage_contributed"`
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
	var charRegion, serverID string
	err = tx.QueryRowContext(r.Context(),
		`SELECT level, experience, gold, current_region, assigned_server_id FROM characters WHERE id = $1 AND account_id = $2`,
		req.CharacterID, ident.AccountID,
	).Scan(&charLevel, &charXP, &charGold, &charRegion, &serverID)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	xpReward, goldReward := ComputeMonsterRewards(def)
	recipients := []int{req.CharacterID}
	var partyID string
	_ = tx.QueryRowContext(r.Context(), `
		SELECT pm.party_id FROM party_members pm
		JOIN parties p ON p.party_id = pm.party_id
		WHERE pm.character_id=$1 AND p.disbanded_at IS NULL
		FOR UPDATE OF p
	`, req.CharacterID).Scan(&partyID)
	if err := tx.QueryRowContext(r.Context(), `
		SELECT level, experience, gold FROM characters WHERE id=$1 AND account_id=$2 FOR UPDATE
	`, req.CharacterID, ident.AccountID).Scan(&charLevel, &charXP, &charGold); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not lock character progression")
		return
	}
	if partyID != "" {
		memberRows, queryErr := tx.QueryContext(r.Context(), `
			SELECT pm.character_id
			FROM party_members pm
			JOIN characters c ON c.id=pm.character_id
			JOIN server_active_sessions sas ON sas.character_id=c.id AND sas.expires_at > NOW()
			WHERE pm.party_id=$1 AND pm.character_id<>$2
			  AND c.current_region=$3 AND sas.server_id=$4
			ORDER BY pm.joined_at ASC
		`, partyID, req.CharacterID, charRegion, serverID)
		if queryErr != nil {
			writeJSONError(w, http.StatusInternalServerError, "could not load eligible party members")
			return
		}
		for memberRows.Next() {
			var memberID int
			if err := memberRows.Scan(&memberID); err != nil {
				memberRows.Close()
				writeJSONError(w, http.StatusInternalServerError, "could not load eligible party members")
				return
			}
			recipients = append(recipients, memberID)
		}
		if err := memberRows.Close(); err != nil {
			writeJSONError(w, http.StatusInternalServerError, "could not load eligible party members")
			return
		}
	}

	type memberReward struct {
		CharacterID  int   `json:"character_id"`
		Level        int   `json:"level"`
		Experience   int64 `json:"experience"`
		Gold         int64 `json:"gold"`
		XPAwarded    int64 `json:"xp_awarded"`
		GoldAwarded  int64 `json:"gold_awarded"`
		LevelsGained int   `json:"levels_gained"`
		StatPoints   int   `json:"stat_points_gained"`
		SkillPoints  int   `json:"skill_points_gained"`
	}
	rewards := make([]memberReward, 0, len(recipients))
	xpShares := SplitPartyReward(xpReward, len(recipients))
	goldShares := SplitPartyReward(goldReward, len(recipients))
	for index, memberID := range recipients {
		memberXP, memberGold := xpShares[index], goldShares[index]
		res, err := tx.ExecContext(r.Context(), `
			INSERT INTO character_monster_kills (character_id, monster_id, zone_id, kill_nonce, xp_awarded, gold_awarded)
			VALUES ($1, $2, $3, $4, $5, $6) ON CONFLICT (character_id, kill_nonce) DO NOTHING
		`, memberID, def.ID, def.Zone, req.KillNonce, memberXP, memberGold)
		if err != nil {
			writeJSONError(w, http.StatusInternalServerError, "database error")
			return
		}
		inserted, _ := res.RowsAffected()
		if inserted == 0 {
			writeJSONError(w, http.StatusConflict, "duplicate kill claim")
			return
		}

		var level int
		var experience, gold int64
		if memberID == req.CharacterID {
			level, experience, gold = charLevel, charXP, charGold
		} else if err := tx.QueryRowContext(r.Context(), `
			SELECT level, experience, gold FROM characters WHERE id=$1 FOR UPDATE
		`, memberID).Scan(&level, &experience, &gold); err != nil {
			writeJSONError(w, http.StatusInternalServerError, "could not load party member progression")
			return
		}
		newLevel, newExperience, levelsGained := ApplyXP(level, experience, memberXP)
		newGold := gold + memberGold
		statPoints := levelsGained * 5
		skillPoints := SkillPointsForLevelUps(levelsGained)
		if _, err := tx.ExecContext(r.Context(), `
			UPDATE characters SET level=$1, experience=$2, gold=$3,
			unspent_stat_points=unspent_stat_points+$4 WHERE id=$5
		`, newLevel, newExperience, newGold, statPoints, memberID); err != nil {
			writeJSONError(w, http.StatusInternalServerError, "database error")
			return
		}
		if levelsGained > 0 {
			if _, err := tx.ExecContext(r.Context(), `
				INSERT INTO character_skill_trees (character_id, unspent_points) VALUES ($1, $2)
				ON CONFLICT (character_id) DO UPDATE
				SET unspent_points = character_skill_trees.unspent_points + EXCLUDED.unspent_points,
				    updated_at = NOW()
			`, memberID, skillPoints); err != nil {
				writeJSONError(w, http.StatusInternalServerError, "could not grant skill points")
				return
			}
		}
		rewards = append(rewards, memberReward{
			CharacterID: memberID, Level: newLevel, Experience: newExperience, Gold: newGold,
			XPAwarded: memberXP, GoldAwarded: memberGold, LevelsGained: levelsGained,
			StatPoints: statPoints, SkillPoints: skillPoints,
		})
	}
	killerReward := rewards[0]
	drops := rollMonsterDrops(def)
	grantedDrops := make([]map[string]any, 0, len(drops))
	for _, drop := range drops {
		if grantErr := grantMonsterDrop(r, tx, req.CharacterID, drop.itemID, drop.quantity); grantErr == nil {
			grantedDrops = append(grantedDrops, map[string]any{"item_id": drop.itemID, "quantity": drop.quantity})
		} else if !errors.Is(grantErr, errMonsterInventoryFull) {
			writeJSONError(w, http.StatusInternalServerError, "could not persist monster loot")
			return
		}
	}
	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"monster_id":          def.ID,
		"xp_awarded":          killerReward.XPAwarded,
		"gold_awarded":        killerReward.GoldAwarded,
		"level":               killerReward.Level,
		"experience":          killerReward.Experience,
		"gold":                killerReward.Gold,
		"levels_gained":       killerReward.LevelsGained,
		"stat_points_gained":  killerReward.StatPoints,
		"skill_points_gained": killerReward.SkillPoints,
		"party_size":          len(rewards),
		"rewards":             rewards,
		"drops":               grantedDrops,
	})
}

type monsterDrop struct {
	itemID   string
	quantity int
}

var errMonsterInventoryFull = errors.New("inventory full")

func rollMonsterDrops(def MonsterDef) []monsterDrop {
	roll := func(itemID string, chance float64) []monsterDrop {
		if _, ok := inventory.ItemCatalog[itemID]; ok && rand.Float64() < chance {
			return []monsterDrop{{itemID: itemID, quantity: 1}}
		}
		return nil
	}
	drops := append(roll("potion_health_minor", 0.35), roll("potion_mana_minor", 0.25)...)
	drops = append(drops, roll("mat_iron_ore", 0.30)...)
	switch def.Classification {
	case "strong", "rare":
		drops = append(drops, roll("mat_enhance_stone", 0.22)...)
	case "elite":
		drops = append(drops, roll("mat_enhance_stone", 0.70)...)
		drops = append(drops, roll("mat_protect_stone", 0.14)...)
	case "mini_boss", "boss":
		drops = append(drops, roll("mat_enhance_stone", 1.0)...)
		drops = append(drops, roll("mat_protect_stone", 0.45)...)
	}
	return drops
}

func grantMonsterDrop(r *http.Request, tx *sql.Tx, charID int, itemID string, quantity int) error {
	def, ok := inventory.ItemCatalog[itemID]
	if !ok || quantity < 1 || quantity > 20 {
		return fmt.Errorf("invalid monster drop")
	}
	if def.MaxStack > 1 {
		var slotIndex int
		err := tx.QueryRowContext(r.Context(),
			`SELECT slot_index FROM character_inventory WHERE character_id = $1 AND item_id = $2 AND quantity + $3 <= $4 ORDER BY slot_index ASC LIMIT 1 FOR UPDATE`,
			charID, itemID, quantity, def.MaxStack,
		).Scan(&slotIndex)
		if err == nil {
			_, err = tx.ExecContext(r.Context(), `UPDATE character_inventory SET quantity = quantity + $1 WHERE character_id = $2 AND slot_index = $3`, quantity, charID, slotIndex)
			return err
		}
		if err != sql.ErrNoRows {
			return err
		}
	}
	rows, err := tx.QueryContext(r.Context(), `SELECT slot_index FROM character_inventory WHERE character_id = $1`, charID)
	if err != nil {
		return err
	}
	used := make(map[int]bool)
	for rows.Next() {
		var slot int
		if err := rows.Scan(&slot); err != nil {
			rows.Close()
			return err
		}
		used[slot] = true
	}
	if err := rows.Close(); err != nil {
		return err
	}
	for slot := 0; slot < inventory.DefaultInventoryCapacity; slot++ {
		if !used[slot] {
			_, err := tx.ExecContext(r.Context(), `INSERT INTO character_inventory (character_id, slot_index, item_id, quantity) VALUES ($1, $2, $3, $4)`, charID, slot, itemID, quantity)
			return err
		}
	}
	return errMonsterInventoryFull
}
