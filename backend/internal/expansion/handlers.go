package expansion

import (
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"strconv"
	"strings"
	"time"

	"chronicles-backend/backend/internal/auth"
)

type Service struct {
	DB *sql.DB
}

func NewService(db *sql.DB) *Service {
	return &Service{DB: db}
}

func (s *Service) RegisterRoutes(mux *http.ServeMux) {
	mux.HandleFunc("/api/expansion/jobs", s.jobsHandler)
	mux.HandleFunc("/api/expansion/jobs/advance", s.jobAdvanceHandler)
	mux.HandleFunc("/api/expansion/pets", s.petsHandler)
	mux.HandleFunc("/api/expansion/pets/grant_drop", s.petDropHandler)
	mux.HandleFunc("/api/expansion/pets/hatch", s.petHatchHandler)
	mux.HandleFunc("/api/expansion/pets/activate", s.petActivateHandler)
	mux.HandleFunc("/api/expansion/pets/rename", s.petRenameHandler)
	mux.HandleFunc("/api/expansion/pets/train", s.petTrainHandler)
	mux.HandleFunc("/api/expansion/daily", s.dailyHandler)
	mux.HandleFunc("/api/expansion/daily/claim", s.dailyClaimHandler)
	mux.HandleFunc("/api/expansion/weekly", s.weeklyHandler)
	mux.HandleFunc("/api/expansion/shop", s.shopHandler)
	mux.HandleFunc("/api/expansion/shop/buy", s.shopBuyHandler)
	mux.HandleFunc("/api/expansion/achievements", s.achievementsHandler)
}

func (s *Service) verifyCharOwner(r *http.Request, acctID, charID int) (string, int, int, int64, bool) {
	var cls string
	var lv, stage int
	var gold int64
	err := s.DB.QueryRowContext(r.Context(),
		`SELECT class_id, level, job_stage, gold FROM characters WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL`,
		charID, acctID,
	).Scan(&cls, &lv, &stage, &gold)
	if err != nil {
		return "", 0, 0, 0, false
	}
	return cls, lv, stage, gold, true
}

func (s *Service) jobsHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	cid, _ := strconv.Atoi(r.URL.Query().Get("character_id"))
	cls, lv, stage, _, owned := s.verifyCharOwner(r, ident.AccountID, cid)
	if !owned {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	curDef, _ := GetJobStage(cls, stage)
	writeJSON(w, http.StatusOK, map[string]any{
		"character_id": cid,
		"class_id":     cls,
		"level":        lv,
		"job_stage":    stage,
		"job_title":    curDef.Title,
		"tree":         GetJobTree(cls),
	})
}

func (s *Service) jobAdvanceHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int `json:"character_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 2048)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	cls, lv, stage, _, owned := s.verifyCharOwner(r, ident.AccountID, body.CharacterID)
	if !owned {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	if stage >= 4 {
		writeErr(w, http.StatusConflict, "already at maximum Job Stage 4")
		return
	}
	nextDef, okNext := GetJobStage(cls, stage+1)
	if !okNext {
		writeErr(w, http.StatusBadRequest, "no next job stage")
		return
	}
	if lv < nextDef.MinLevel {
		writeErr(w, http.StatusForbidden, fmt.Sprintf("requires character level %d for %s", nextDef.MinLevel, nextDef.Title))
		return
	}
	_, err := s.DB.ExecContext(r.Context(),
		`UPDATE characters SET job_stage = $1, job_title = $2 WHERE id = $3 AND account_id = $4`,
		nextDef.Stage, nextDef.Title, body.CharacterID, ident.AccountID,
	)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "could not advance job")
		return
	}
	if nextDef.Stage == 2 {
		_, _ = s.DB.ExecContext(r.Context(), `INSERT INTO character_achievements (character_id, achievement_id) VALUES ($1, 'ach_job_2') ON CONFLICT DO NOTHING`, body.CharacterID)
	} else if nextDef.Stage == 4 {
		_, _ = s.DB.ExecContext(r.Context(), `INSERT INTO character_achievements (character_id, achievement_id) VALUES ($1, 'ach_job_4') ON CONFLICT DO NOTHING`, body.CharacterID)
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"advanced": true, "job_stage": nextDef.Stage, "job_title": nextDef.Title, "job": nextDef,
	})
}

func (s *Service) petsHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	cid, _ := strconv.Atoi(r.URL.Query().Get("character_id"))
	if _, _, _, _, owned := s.verifyCharOwner(r, ident.AccountID, cid); !owned {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	var eggs, cats, treats int
	_ = s.DB.QueryRowContext(r.Context(), `SELECT eggs_count, hatch_catalysts, pet_xp_treats FROM character_pet_materials WHERE character_id = $1`, cid).Scan(&eggs, &cats, &treats)

	rows, err := s.DB.QueryContext(r.Context(),
		`SELECT id, pet_species_id, nickname, rarity, level, xp, is_active, acquired_via FROM character_pets WHERE character_id = $1 ORDER BY id ASC`, cid,
	)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "could not list pets")
		return
	}
	defer rows.Close()
	pets := []map[string]any{}
	for rows.Next() {
		var id int64
		var sp, nick, rar, via string
		var lv, xp int
		var act bool
		if err := rows.Scan(&id, &sp, &nick, &rar, &lv, &xp, &act, &via); err == nil {
			def := PetCatalog[sp]
			pets = append(pets, map[string]any{
				"id": id, "species_id": sp, "name": def.Name, "nickname": nick,
				"rarity": rar, "role": def.Role, "skill_name": def.SkillName, "skill_desc": def.SkillDesc,
				"level": lv, "xp": xp, "xp_to_next": PetXPForNextLevel(lv), "is_active": act, "acquired_via": via,
				"asset_path": def.AssetPath,
			})
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"character_id": cid,
		"pets":         pets,
		"materials":    map[string]int{"eggs": eggs, "catalysts": cats, "treats": treats},
		"hatch_rates":  map[string]int{"rare": HatchRateRare, "epic": HatchRateEpic, "legendary": HatchRateLegendary},
	})
}

func (s *Service) petDropHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int `json:"character_id"`
		Eggs        int `json:"eggs"`
		Catalysts   int `json:"catalysts"`
		Treats      int `json:"treats"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 2048)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if _, _, _, _, owned := s.verifyCharOwner(r, ident.AccountID, body.CharacterID); !owned {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	// Cap single drop grants to prevent client inflation
	if body.Eggs < 0 || body.Eggs > 2 || body.Catalysts < 0 || body.Catalysts > 2 || body.Treats < 0 || body.Treats > 3 {
		writeErr(w, http.StatusBadRequest, "drop grant out of allowed bounds")
		return
	}
	_, err := s.DB.ExecContext(r.Context(), `
		INSERT INTO character_pet_materials (character_id, eggs_count, hatch_catalysts, pet_xp_treats)
		VALUES ($1, $2, $3, $4)
		ON CONFLICT (character_id) DO UPDATE SET
			eggs_count = character_pet_materials.eggs_count + EXCLUDED.eggs_count,
			hatch_catalysts = character_pet_materials.hatch_catalysts + EXCLUDED.hatch_catalysts,
			pet_xp_treats = character_pet_materials.pet_xp_treats + EXCLUDED.pet_xp_treats,
			updated_at = NOW()
	`, body.CharacterID, body.Eggs, body.Catalysts, body.Treats)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "could not record pet drop")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true})
}

func (s *Service) petHatchHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int `json:"character_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if _, _, _, _, owned := s.verifyCharOwner(r, ident.AccountID, body.CharacterID); !owned {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()

	var eggs, cats int
	err = tx.QueryRowContext(r.Context(),
		`SELECT eggs_count, hatch_catalysts FROM character_pet_materials WHERE character_id = $1 FOR UPDATE`, body.CharacterID,
	).Scan(&eggs, &cats)
	if err != nil || eggs < 1 || cats < 1 {
		writeErr(w, http.StatusBadRequest, "requires at least 1 Pet Egg and 1 Aether Hatch Catalyst")
		return
	}
	_, err = tx.ExecContext(r.Context(),
		`UPDATE character_pet_materials SET eggs_count = eggs_count - 1, hatch_catalysts = hatch_catalysts - 1, updated_at = NOW() WHERE character_id = $1`,
		body.CharacterID,
	)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to consume hatch materials")
		return
	}

	rarity := RollHatchRarity()
	species := PickSpeciesForRarity(rarity)
	var petID int64
	err = tx.QueryRowContext(r.Context(),
		`INSERT INTO character_pets (account_id, character_id, pet_species_id, nickname, rarity, level, xp, is_active, acquired_via)
		 VALUES ($1, $2, $3, $4, $5, 1, 0, FALSE, 'egg_hatch') RETURNING id`,
		ident.AccountID, body.CharacterID, species.SpeciesID, species.Name, species.Rarity,
	).Scan(&petID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "failed to create hatched pet")
		return
	}
	_, _ = tx.ExecContext(r.Context(), `INSERT INTO character_achievements (character_id, achievement_id) VALUES ($1, 'ach_first_pet') ON CONFLICT DO NOTHING`, body.CharacterID)
	if species.Rarity == "legendary" {
		_, _ = tx.ExecContext(r.Context(), `INSERT INTO character_achievements (character_id, achievement_id) VALUES ($1, 'ach_legendary_pet') ON CONFLICT DO NOTHING`, body.CharacterID)
	}
	if err := tx.Commit(); err != nil {
		writeErr(w, http.StatusInternalServerError, "commit failed")
		return
	}
	writeJSON(w, http.StatusCreated, map[string]any{
		"hatched": true, "pet_id": petID, "species": species,
		"hatch_rates": map[string]int{"rare": HatchRateRare, "epic": HatchRateEpic, "legendary": HatchRateLegendary},
	})
}

func (s *Service) petActivateHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int   `json:"character_id"`
		PetID       int64 `json:"pet_id"` // 0 to dismiss active pet
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if _, _, _, _, owned := s.verifyCharOwner(r, ident.AccountID, body.CharacterID); !owned {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()
	_, _ = tx.ExecContext(r.Context(), `UPDATE character_pets SET is_active = FALSE WHERE character_id = $1`, body.CharacterID)
	if body.PetID > 0 {
		res, err := tx.ExecContext(r.Context(), `UPDATE character_pets SET is_active = TRUE WHERE id = $1 AND character_id = $2`, body.PetID, body.CharacterID)
		if err != nil {
			writeErr(w, http.StatusInternalServerError, "activate failed")
			return
		}
		if n, _ := res.RowsAffected(); n == 0 {
			writeErr(w, http.StatusNotFound, "pet not owned by character")
			return
		}
	}
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "active_pet_id": body.PetID})
}

func (s *Service) petRenameHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int    `json:"character_id"`
		PetID       int64  `json:"pet_id"`
		Nickname    string `json:"nickname"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 || body.PetID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	nick := strings.TrimSpace(body.Nickname)
	if len(nick) < 2 || len(nick) > 24 {
		writeErr(w, http.StatusBadRequest, "nickname must be 2-24 characters")
		return
	}
	if _, _, _, _, owned := s.verifyCharOwner(r, ident.AccountID, body.CharacterID); !owned {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	res, err := s.DB.ExecContext(r.Context(), `UPDATE character_pets SET nickname = $1 WHERE id = $2 AND character_id = $3`, nick, body.PetID, body.CharacterID)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "rename failed")
		return
	}
	if n, _ := res.RowsAffected(); n == 0 {
		writeErr(w, http.StatusNotFound, "pet not found")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "nickname": nick})
}

func (s *Service) petTrainHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int   `json:"character_id"`
		PetID       int64 `json:"pet_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 || body.PetID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if _, _, _, _, owned := s.verifyCharOwner(r, ident.AccountID, body.CharacterID); !owned {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()
	var treats int
	if err := tx.QueryRowContext(r.Context(), `SELECT pet_xp_treats FROM character_pet_materials WHERE character_id = $1 FOR UPDATE`, body.CharacterID).Scan(&treats); err != nil || treats < 1 {
		writeErr(w, http.StatusBadRequest, "no Companion XP Treats available")
		return
	}
	var lv, xp int
	if err := tx.QueryRowContext(r.Context(), `SELECT level, xp FROM character_pets WHERE id = $1 AND character_id = $2 FOR UPDATE`, body.PetID, body.CharacterID).Scan(&lv, &xp); err != nil {
		writeErr(w, http.StatusNotFound, "pet not found")
		return
	}
	if lv >= MaxPetLevel {
		writeErr(w, http.StatusConflict, "pet is already at max level 50")
		return
	}
	newLv, newXP := ApplyPetXP(lv, xp, 150)
	_, _ = tx.ExecContext(r.Context(), `UPDATE character_pet_materials SET pet_xp_treats = pet_xp_treats - 1, updated_at = NOW() WHERE character_id = $1`, body.CharacterID)
	_, _ = tx.ExecContext(r.Context(), `UPDATE character_pets SET level = $1, xp = $2 WHERE id = $3`, newLv, newXP, body.PetID)
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{"ok": true, "level": newLv, "xp": newXP, "xp_to_next": PetXPForNextLevel(newLv)})
}

func (s *Service) dailyHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var count int
	_ = s.DB.QueryRowContext(r.Context(), `SELECT COUNT(*) FROM daily_login_claims WHERE account_id = $1`, ident.AccountID).Scan(&count)
	today := time.Now().UTC().Format("2006-01-02")
	var claimedToday bool
	_ = s.DB.QueryRowContext(r.Context(), `SELECT EXISTS(SELECT 1 FROM daily_login_claims WHERE account_id = $1 AND claim_date = $2::date)`, ident.AccountID, today).Scan(&claimedToday)
	writeJSON(w, http.StatusOK, map[string]any{
		"claimed_days":  count,
		"claimed_today": claimedToday,
		"next_day":      (count % 28) + 1,
		"server_date":   today,
		"schedule":      BuildDailySchedule(),
	})
}

func (s *Service) dailyClaimHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int `json:"character_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	if _, _, _, _, owned := s.verifyCharOwner(r, ident.AccountID, body.CharacterID); !owned {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	today := time.Now().UTC().Format("2006-01-02")
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()

	var claimedToday bool
	_ = tx.QueryRowContext(r.Context(), `SELECT EXISTS(SELECT 1 FROM daily_login_claims WHERE account_id = $1 AND claim_date = $2::date)`, ident.AccountID, today).Scan(&claimedToday)
	if claimedToday {
		writeErr(w, http.StatusConflict, "daily login reward already claimed today")
		return
	}
	var count int
	_ = tx.QueryRowContext(r.Context(), `SELECT COUNT(*) FROM daily_login_claims WHERE account_id = $1`, ident.AccountID).Scan(&count)
	nextDay := (count % 28) + 1
	sched := BuildDailySchedule()
	rew := sched[nextDay-1]

	_, err = tx.ExecContext(r.Context(),
		`INSERT INTO daily_login_claims (account_id, claim_day, claim_date, reward_summary) VALUES ($1, $2, $3::date, $4)`,
		ident.AccountID, nextDay, today, rew.Label,
	)
	if err != nil {
		writeErr(w, http.StatusConflict, "daily reward already claimed")
		return
	}
	_, _ = tx.ExecContext(r.Context(), `UPDATE characters SET gold = gold + $1 WHERE id = $2`, rew.Gold, body.CharacterID)
	_, _ = tx.ExecContext(r.Context(), `
		INSERT INTO character_pet_materials (character_id, eggs_count, hatch_catalysts, pet_xp_treats)
		VALUES ($1, $2, $3, $4)
		ON CONFLICT (character_id) DO UPDATE SET
			eggs_count = character_pet_materials.eggs_count + EXCLUDED.eggs_count,
			hatch_catalysts = character_pet_materials.hatch_catalysts + EXCLUDED.hatch_catalysts,
			pet_xp_treats = character_pet_materials.pet_xp_treats + EXCLUDED.pet_xp_treats,
			updated_at = NOW()
	`, body.CharacterID, rew.Eggs, rew.Catalysts, rew.Treats)
	if nextDay == 7 {
		_, _ = tx.ExecContext(r.Context(), `INSERT INTO character_achievements (character_id, achievement_id) VALUES ($1, 'ach_daily_7') ON CONFLICT DO NOTHING`, body.CharacterID)
	}
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{"claimed": true, "day": nextDay, "reward": rew})
}

func (s *Service) weeklyHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	cid, _ := strconv.Atoi(r.URL.Query().Get("character_id"))
	if _, _, _, _, owned := s.verifyCharOwner(r, ident.AccountID, cid); !owned {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	yr, wk := time.Now().UTC().ISOWeek()
	wkey := fmt.Sprintf("%04d-W%02d", yr, wk)
	writeJSON(w, http.StatusOK, map[string]any{"week_key": wkey, "objectives": WeeklyObjectives})
}

func (s *Service) shopHandler(w http.ResponseWriter, r *http.Request) {
	writeJSON(w, http.StatusOK, map[string]any{"currency": "gold", "items": GameplayShopCatalog})
}

func (s *Service) shopBuyHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		writeErr(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	var body struct {
		CharacterID int    `json:"character_id"`
		ItemID      string `json:"item_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	var chosen *GameplayShopItem
	for i := range GameplayShopCatalog {
		if GameplayShopCatalog[i].ItemID == body.ItemID {
			chosen = &GameplayShopCatalog[i]
			break
		}
	}
	if chosen == nil {
		writeErr(w, http.StatusNotFound, "shop item not found")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()
	var gold int64
	if err := tx.QueryRowContext(r.Context(), `SELECT gold FROM characters WHERE id = $1 AND account_id = $2 FOR UPDATE`, body.CharacterID, ident.AccountID).Scan(&gold); err != nil {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	if gold < int64(chosen.GoldCost) {
		writeErr(w, http.StatusBadRequest, "insufficient gold")
		return
	}
	newGold := gold - int64(chosen.GoldCost)
	_, _ = tx.ExecContext(r.Context(), `UPDATE characters SET gold = $1 WHERE id = $2`, newGold, body.CharacterID)
	if chosen.GrantKind == "pet_treat" {
		_, _ = tx.ExecContext(r.Context(), `INSERT INTO character_pet_materials (character_id, pet_xp_treats) VALUES ($1, $2) ON CONFLICT (character_id) DO UPDATE SET pet_xp_treats = character_pet_materials.pet_xp_treats + EXCLUDED.pet_xp_treats`, body.CharacterID, chosen.GrantAmount)
	} else if chosen.GrantKind == "pet_catalyst" {
		_, _ = tx.ExecContext(r.Context(), `INSERT INTO character_pet_materials (character_id, hatch_catalysts) VALUES ($1, $2) ON CONFLICT (character_id) DO UPDATE SET hatch_catalysts = character_pet_materials.hatch_catalysts + EXCLUDED.hatch_catalysts`, body.CharacterID, chosen.GrantAmount)
	}
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{"purchased": true, "item": chosen, "remaining_gold": newGold})
}

func (s *Service) achievementsHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	cid, _ := strconv.Atoi(r.URL.Query().Get("character_id"))
	if _, _, _, _, owned := s.verifyCharOwner(r, ident.AccountID, cid); !owned {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	rows, _ := s.DB.QueryContext(r.Context(), `SELECT achievement_id, unlocked_at FROM character_achievements WHERE character_id = $1`, cid)
	unlocked := map[string]string{}
	if rows != nil {
		defer rows.Close()
		for rows.Next() {
			var aid, ts string
			if err := rows.Scan(&aid, &ts); err == nil {
				unlocked[aid] = ts
			}
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{"catalog": AchievementsCatalog, "unlocked": unlocked})
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeErr(w http.ResponseWriter, status int, msg string) {
	writeJSON(w, status, map[string]any{"error": msg})
}
