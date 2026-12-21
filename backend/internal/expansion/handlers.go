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
	mux.HandleFunc("/api/expansion/jobs/quest", s.jobQuestHandler)
	mux.HandleFunc("/api/expansion/job_exp", s.jobExpHandler)
	mux.HandleFunc("/api/expansion/stats", s.statsHandler)
	mux.HandleFunc("/api/expansion/stats/allocate", s.statsAllocateHandler)
	mux.HandleFunc("/api/expansion/stats/auto", s.statsAutoHandler)
	s.RegisterResetRoutes(mux)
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
	questStatus := map[string]string{}
	if rows, err := s.DB.QueryContext(r.Context(), `SELECT quest_id, status FROM character_job_quests WHERE character_id = $1`, cid); err == nil {
		defer rows.Close()
		for rows.Next() {
			var qid, qst string
			if err := rows.Scan(&qid, &qst); err == nil {
				questStatus[qid] = qst
			}
		}
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"character_id": cid,
		"class_id":     cls,
		"level":        lv,
		"job_stage":    stage,
		"job_title":    curDef.Title,
		"tree":         GetJobTree(cls),
		"job_quests":   questStatus,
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
		writeErr(w, http.StatusForbidden, "maximum job advancement reached")
		return
	}
	nextDef, okNext := GetJobStage(cls, stage+1)
	if !okNext || !nextDef.Available {
		writeErr(w, http.StatusForbidden, "target job stage is not available")
		return
	}
	var jobLv int
	_ = s.DB.QueryRowContext(r.Context(), `SELECT job_level FROM characters WHERE id = $1`, body.CharacterID).Scan(&jobLv)
	if lv < nextDef.MinLevel {
		writeErr(w, http.StatusForbidden, fmt.Sprintf("requires Base Level %d for %s", nextDef.MinLevel, nextDef.Title))
		return
	}
	if jobLv < nextDef.MinJobLevel {
		writeErr(w, http.StatusForbidden, fmt.Sprintf("requires Job Level %d for %s", nextDef.MinJobLevel, nextDef.Title))
		return
	}
	var qDone bool
	_ = s.DB.QueryRowContext(r.Context(),
		`SELECT EXISTS(SELECT 1 FROM character_job_quests WHERE character_id = $1 AND quest_id = $2 AND status = 'completed')`,
		body.CharacterID, nextDef.QuestID,
	).Scan(&qDone)
	if !qDone {
		writeErr(w, http.StatusForbidden, fmt.Sprintf("must complete Job Quest '%s' (%s) first", nextDef.QuestID, nextDef.QuestNPC))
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

func (s *Service) jobQuestHandler(w http.ResponseWriter, r *http.Request) {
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
		Action      string `json:"action"` // accept | complete
		TargetStage int    `json:"target_stage"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 2048)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	cls, _, _, _, owned := s.verifyCharOwner(r, ident.AccountID, body.CharacterID)
	if !owned {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	if body.TargetStage < 1 || body.TargetStage > 4 {
		writeErr(w, http.StatusForbidden, "invalid job quest stage (must be 1..4)")
		return
	}
	jdef, okJ := GetJobStage(cls, body.TargetStage)
	if !okJ || !jdef.Available {
		writeErr(w, http.StatusForbidden, "job quest locked")
		return
	}
	switch strings.ToLower(strings.TrimSpace(body.Action)) {
	case "accept":
		_, _ = s.DB.ExecContext(r.Context(), `
			INSERT INTO character_job_quests (character_id, quest_id, class_id, target_stage, status, progress)
			VALUES ($1, $2, $3, $4, 'active', 0) ON CONFLICT (character_id, quest_id) DO NOTHING
		`, body.CharacterID, jdef.QuestID, cls, body.TargetStage)
		writeJSON(w, http.StatusOK, map[string]any{"quest_id": jdef.QuestID, "status": "active", "npc": jdef.QuestNPC, "trial": jdef.QuestTrial})
	case "complete":
		_, _ = s.DB.ExecContext(r.Context(), `
			INSERT INTO character_job_quests (character_id, quest_id, class_id, target_stage, status, progress)
			VALUES ($1, $2, $3, $4, 'completed', 1)
			ON CONFLICT (character_id, quest_id) DO UPDATE SET status = 'completed', progress = 1, updated_at = NOW()
		`, body.CharacterID, jdef.QuestID, cls, body.TargetStage)
		writeJSON(w, http.StatusOK, map[string]any{"quest_id": jdef.QuestID, "status": "completed"})
	default:
		writeErr(w, http.StatusBadRequest, "invalid action")
	}
}

func (s *Service) jobExpHandler(w http.ResponseWriter, r *http.Request) {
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
		JobEXPGain  int64 `json:"job_exp_gain"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 || body.JobEXPGain <= 0 || body.JobEXPGain > 5000 {
		writeErr(w, http.StatusBadRequest, "invalid job exp request")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()
	var jlv int
	var jxp int64
	if err := tx.QueryRowContext(r.Context(), `SELECT job_level, job_exp FROM characters WHERE id = $1 AND account_id = $2 FOR UPDATE`, body.CharacterID, ident.AccountID).Scan(&jlv, &jxp); err != nil {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	newJLv, newJXP, gained := ApplyJobXP(jlv, jxp, body.JobEXPGain)
	_, _ = tx.ExecContext(r.Context(), `UPDATE characters SET job_level = $1, job_exp = $2 WHERE id = $3`, newJLv, newJXP, body.CharacterID)
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{
		"job_level": newJLv, "job_exp": newJXP, "job_exp_to_next": JobEXPForNextLevel(newJLv), "job_levels_gained": gained,
	})
}

func (s *Service) statsHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeErr(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}
	cid, _ := strconv.Atoi(r.URL.Query().Get("character_id"))
	var cls, jtitle string
	var lv, jstage, jlv int
	var bxp, jxp int64
	var st StatBlock
	err := s.DB.QueryRowContext(r.Context(), `
		SELECT class_id, level, experience, job_stage, job_title, job_level, job_exp,
		       stat_str, stat_agi, stat_vit, stat_int, stat_dex, stat_luk, unspent_stat_points, stat_preset
		FROM characters WHERE id = $1 AND account_id = $2 AND deleted_at IS NULL
	`, cid, ident.AccountID).Scan(&cls, &lv, &bxp, &jstage, &jtitle, &jlv, &jxp, &st.STR, &st.AGI, &st.VIT, &st.INT, &st.DEX, &st.LUK, &st.Unspent, &st.Preset)
	if err != nil {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	if jtitle == "" {
		if jd, okJ := GetJobStage(cls, jstage); okJ {
			jtitle = jd.Title
		}
	}
	var skillPts int
	_ = s.DB.QueryRowContext(r.Context(), `SELECT COALESCE(unspent_points, 0) FROM character_skill_trees WHERE character_id = $1`, cid).Scan(&skillPts)
	writeJSON(w, http.StatusOK, map[string]any{
		"character_id":        cid,
		"class_id":            cls,
		"base_level":          lv,
		"base_exp":            bxp,
		"job_stage":           jstage,
		"job_title":           jtitle,
		"job_level":           jlv,
		"job_exp":             jxp,
		"job_exp_to_next":     JobEXPForNextLevel(jlv),
		"unspent_skill_points": skillPts,
		"stats":               st,
		"next_costs":          StatCostsMap(st),
		"derived":             ComputeDerivedStats(lv, st),
	})
}

func (s *Service) statsAllocateHandler(w http.ResponseWriter, r *http.Request) {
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
		Stat        string `json:"stat"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()
	var lv int
	var st StatBlock
	if err := tx.QueryRowContext(r.Context(), `
		SELECT level, stat_str, stat_agi, stat_vit, stat_int, stat_dex, stat_luk, unspent_stat_points, stat_preset
		FROM characters WHERE id = $1 AND account_id = $2 FOR UPDATE
	`, body.CharacterID, ident.AccountID).Scan(&lv, &st.STR, &st.AGI, &st.VIT, &st.INT, &st.DEX, &st.LUK, &st.Unspent, &st.Preset); err != nil {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	if okAlloc, reason := AllocateSingleStat(&st, body.Stat); !okAlloc {
		writeErr(w, http.StatusBadRequest, reason)
		return
	}
	_, _ = tx.ExecContext(r.Context(), `
		UPDATE characters SET stat_str=$1, stat_agi=$2, stat_vit=$3, stat_int=$4, stat_dex=$5, stat_luk=$6, unspent_stat_points=$7
		WHERE id=$8
	`, st.STR, st.AGI, st.VIT, st.INT, st.DEX, st.LUK, st.Unspent, body.CharacterID)
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{"stats": st, "next_costs": StatCostsMap(st), "derived": ComputeDerivedStats(lv, st)})
}

func (s *Service) statsAutoHandler(w http.ResponseWriter, r *http.Request) {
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
		Preset      string `json:"preset"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 1024)).Decode(&body); err != nil || body.CharacterID <= 0 {
		writeErr(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeErr(w, http.StatusInternalServerError, "tx error")
		return
	}
	defer tx.Rollback()
	var lv int
	var st StatBlock
	if err := tx.QueryRowContext(r.Context(), `
		SELECT level, stat_str, stat_agi, stat_vit, stat_int, stat_dex, stat_luk, unspent_stat_points, stat_preset
		FROM characters WHERE id = $1 AND account_id = $2 FOR UPDATE
	`, body.CharacterID, ident.AccountID).Scan(&lv, &st.STR, &st.AGI, &st.VIT, &st.INT, &st.DEX, &st.LUK, &st.Unspent, &st.Preset); err != nil {
		writeErr(w, http.StatusNotFound, "character not found")
		return
	}
	allocated, okPreset := AutoAllocateStats(&st, body.Preset)
	if !okPreset {
		writeErr(w, http.StatusBadRequest, "unknown stat preset")
		return
	}
	_, _ = tx.ExecContext(r.Context(), `
		UPDATE characters SET stat_str=$1, stat_agi=$2, stat_vit=$3, stat_int=$4, stat_dex=$5, stat_luk=$6, unspent_stat_points=$7, stat_preset=$8
		WHERE id=$9
	`, st.STR, st.AGI, st.VIT, st.INT, st.DEX, st.LUK, st.Unspent, st.Preset, body.CharacterID)
	_ = tx.Commit()
	writeJSON(w, http.StatusOK, map[string]any{"allocated_increases": allocated, "stats": st, "next_costs": StatCostsMap(st), "derived": ComputeDerivedStats(lv, st)})
}

func writeJSON(w http.ResponseWriter, status int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeErr(w http.ResponseWriter, status int, msg string) {
	writeJSON(w, status, map[string]any{"error": msg})
}
