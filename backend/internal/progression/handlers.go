package progression

import (
	"database/sql"
	"encoding/json"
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
	mux.HandleFunc("/api/progression/quests", s.routeHandler)
	mux.HandleFunc("/api/progression/survival", s.survivalHandler)
	mux.HandleFunc("/api/progression/narrative", s.narrativeHandler)
	mux.HandleFunc("/api/progression/world_event", s.worldEventHandler)
	mux.HandleFunc("/api/progression/skill_tree", s.skillTreeHandler)
	mux.HandleFunc("/api/progression/monsters", s.monstersHandler)
}

func (s *Service) routeHandler(w http.ResponseWriter, r *http.Request) {
	ident, ok := auth.AuthenticateRequest(r.Context(), s.DB, r)
	if !ok {
		writeJSONError(w, http.StatusUnauthorized, "invalid or expired session")
		return
	}

	action := strings.TrimSpace(r.URL.Query().Get("action"))
	if r.Method == http.MethodGet {
		charID, err := strconv.Atoi(r.URL.Query().Get("character_id"))
		if err != nil || charID <= 0 {
			writeJSONError(w, http.StatusBadRequest, "invalid character_id")
			return
		}
		s.getQuestState(w, r, ident.AccountID, charID)
		return
	}

	if r.Method != http.MethodPost {
		writeJSONError(w, http.StatusMethodNotAllowed, "method not allowed")
		return
	}

	var body struct {
		CharacterID int    `json:"character_id"`
		QuestID     string `json:"quest_id"`
		ObjectiveID string `json:"objective_id"`
		Delta       int    `json:"delta"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 8192)).Decode(&body); err != nil {
		writeJSONError(w, http.StatusBadRequest, "invalid JSON payload")
		return
	}
	if body.CharacterID <= 0 || body.QuestID == "" {
		writeJSONError(w, http.StatusBadRequest, "character_id and quest_id are required")
		return
	}

	switch action {
	case "accept":
		s.acceptQuest(w, r, ident.AccountID, body.CharacterID, body.QuestID)
	case "progress":
		s.updateProgress(w, r, ident.AccountID, body.CharacterID, body.QuestID, body.ObjectiveID, body.Delta)
	case "claim":
		s.claimQuest(w, r, ident.AccountID, body.CharacterID, body.QuestID)
	default:
		writeJSONError(w, http.StatusBadRequest, "unknown quest action")
	}
}

func (s *Service) getQuestState(w http.ResponseWriter, r *http.Request, accountID, charID int) {
	var level int
	var statPoints, skillPoints int
	var xp, gold int64
	err := s.DB.QueryRowContext(r.Context(),
		`SELECT level, experience, gold, unspent_stat_points,
		 COALESCE((SELECT unspent_points FROM character_skill_trees WHERE character_id = characters.id), 0)
		 FROM characters WHERE id = $1 AND account_id = $2`,
		charID, accountID,
	).Scan(&level, &xp, &gold, &statPoints, &skillPoints)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	rows, err := s.DB.QueryContext(r.Context(),
		`SELECT quest_id, status, objectives_progress, completion_count, last_daily_reset_date
		 FROM character_quests WHERE character_id = $1`,
		charID,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer rows.Close()

	today := time.Now().UTC().Format("2006-01-02")
	records := []map[string]any{}
	for rows.Next() {
		var qid, status string
		var progRaw []byte
		var compCount int
		var resetDate sql.NullTime
		if err := rows.Scan(&qid, &status, &progRaw, &compCount, &resetDate); err != nil {
			writeJSONError(w, http.StatusInternalServerError, "database error")
			return
		}
		var prog map[string]int
		_ = json.Unmarshal(progRaw, &prog)
		if prog == nil {
			prog = map[string]int{}
		}
		// Reset daily quest state if a new UTC server day has started
		if def, exists := QuestCatalog[qid]; exists && def.Daily && status == "claimed" {
			if !resetDate.Valid || resetDate.Time.UTC().Format("2006-01-02") != today {
				status = "available"
				prog = map[string]int{}
			}
		}
		records = append(records, map[string]any{
			"quest_id":         qid,
			"status":           status,
			"progress":         prog,
			"completion_count": compCount,
		})
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"character_id":         charID,
		"level":                level,
		"experience":           xp,
		"xp_to_next":           XPToNextLevel(level),
		"gold":                 gold,
		"unspent_stat_points":  statPoints,
		"unspent_skill_points": skillPoints,
		"is_max_level":         level >= MaxLevel,
		"server_date":          today,
		"quests":               records,
	})
}

func (s *Service) acceptQuest(w http.ResponseWriter, r *http.Request, accountID, charID int, questID string) {
	def, ok := QuestCatalog[questID]
	if !ok {
		writeJSONError(w, http.StatusNotFound, "unknown quest")
		return
	}
	if !def.Implemented {
		writeJSONError(w, http.StatusBadRequest, "quest region is not yet playable")
		return
	}

	var charLevel int
	err := s.DB.QueryRowContext(r.Context(),
		`SELECT level FROM characters WHERE id = $1 AND account_id = $2`,
		charID, accountID,
	).Scan(&charLevel)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	if charLevel < def.MinLevel {
		writeJSONError(w, http.StatusBadRequest, "character level too low for quest")
		return
	}

	for _, pre := range def.Prereqs {
		var preStatus string
		err := s.DB.QueryRowContext(r.Context(),
			`SELECT status FROM character_quests WHERE character_id = $1 AND quest_id = $2`,
			charID, pre,
		).Scan(&preStatus)
		if err != nil || preStatus != "claimed" {
			writeJSONError(w, http.StatusBadRequest, "prerequisite quest not completed")
			return
		}
	}

	var existingStatus string
	var compCount int
	var resetDate sql.NullTime
	err = s.DB.QueryRowContext(r.Context(),
		`SELECT status, completion_count, last_daily_reset_date FROM character_quests WHERE character_id = $1 AND quest_id = $2`,
		charID, questID,
	).Scan(&existingStatus, &compCount, &resetDate)
	if err == nil {
		if existingStatus == "active" || existingStatus == "completed" {
			writeJSONError(w, http.StatusConflict, "quest already active")
			return
		}
		if existingStatus == "claimed" {
			if !def.Repeatable {
				writeJSONError(w, http.StatusConflict, "quest already completed")
				return
			}
			if def.MaxRepeats > 0 && compCount >= def.MaxRepeats {
				writeJSONError(w, http.StatusConflict, "quest repeat limit reached")
				return
			}
			today := time.Now().UTC().Format("2006-01-02")
			if def.Daily && resetDate.Valid && resetDate.Time.UTC().Format("2006-01-02") == today {
				writeJSONError(w, http.StatusConflict, "daily quest already claimed today")
				return
			}
		}
		_, err = s.DB.ExecContext(r.Context(),
			`UPDATE character_quests SET status = 'active', objectives_progress = '{}'::jsonb, accepted_at = NOW(), completed_at = NULL WHERE character_id = $1 AND quest_id = $2`,
			charID, questID,
		)
	} else if err == sql.ErrNoRows {
		_, err = s.DB.ExecContext(r.Context(),
			`INSERT INTO character_quests (character_id, quest_id, status, objectives_progress) VALUES ($1, $2, 'active', '{}'::jsonb)`,
			charID, questID,
		)
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	writeJSON(w, http.StatusOK, map[string]any{"quest_id": questID, "status": "active"})
}

func (s *Service) updateProgress(w http.ResponseWriter, r *http.Request, accountID, charID int, questID, objectiveID string, delta int) {
	def, ok := QuestCatalog[questID]
	if !ok {
		writeJSONError(w, http.StatusNotFound, "unknown quest")
		return
	}
	if delta <= 0 {
		writeJSONError(w, http.StatusBadRequest, "delta must be positive")
		return
	}

	var objDef *QuestObjectiveDef
	for i := range def.Objectives {
		if def.Objectives[i].ID == objectiveID {
			objDef = &def.Objectives[i]
			break
		}
	}
	if objDef == nil {
		writeJSONError(w, http.StatusBadRequest, "unknown objective")
		return
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var ownerID int
	if err := tx.QueryRowContext(r.Context(), `SELECT account_id FROM characters WHERE id = $1`, charID).Scan(&ownerID); err != nil || ownerID != accountID {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}

	var status string
	var progRaw []byte
	err = tx.QueryRowContext(r.Context(),
		`SELECT status, objectives_progress FROM character_quests WHERE character_id = $1 AND quest_id = $2 FOR UPDATE`,
		charID, questID,
	).Scan(&status, &progRaw)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusBadRequest, "quest is not active")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	if status != "active" && status != "completed" {
		writeJSONError(w, http.StatusConflict, "quest already claimed")
		return
	}

	prog := map[string]int{}
	_ = json.Unmarshal(progRaw, &prog)
	cur := prog[objectiveID] + delta
	if cur > objDef.Quantity {
		cur = objDef.Quantity
	}
	prog[objectiveID] = cur

	allDone := true
	for _, o := range def.Objectives {
		if prog[o.ID] < o.Quantity {
			allDone = false
			break
		}
	}
	newStatus := "active"
	if allDone {
		newStatus = "completed"
	}

	newProgBytes, _ := json.Marshal(prog)
	_, err = tx.ExecContext(r.Context(),
		`UPDATE character_quests SET status = $1::text, objectives_progress = $2::jsonb, completed_at = CASE WHEN $1::text = 'completed' THEN COALESCE(completed_at, NOW()) ELSE NULL END WHERE character_id = $3 AND quest_id = $4`,
		newStatus, string(newProgBytes), charID, questID,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"quest_id": questID,
		"status":   newStatus,
		"progress": prog,
	})
}

func (s *Service) claimQuest(w http.ResponseWriter, r *http.Request, accountID, charID int, questID string) {
	def, ok := QuestCatalog[questID]
	if !ok {
		writeJSONError(w, http.StatusNotFound, "unknown quest")
		return
	}

	tx, err := s.DB.BeginTx(r.Context(), nil)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	defer tx.Rollback()

	var charLevel, charJobLevel int
	var charXP, charJobXP, charGold int64
	err = tx.QueryRowContext(r.Context(),
		`SELECT level, experience, COALESCE(job_level, 1), COALESCE(job_exp, 0), gold FROM characters WHERE id = $1 AND account_id = $2 FOR UPDATE`,
		charID, accountID,
	).Scan(&charLevel, &charXP, &charJobLevel, &charJobXP, &charGold)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	var status string
	err = tx.QueryRowContext(r.Context(),
		`SELECT status FROM character_quests WHERE character_id = $1 AND quest_id = $2 FOR UPDATE`,
		charID, questID,
	).Scan(&status)
	if err != nil || status != "completed" {
		writeJSONError(w, http.StatusConflict, "quest is not ready to claim")
		return
	}

	newLevel, newXP, levelsGained := ApplyXP(charLevel, charXP, def.XPReward)
	jobXPAward := def.JobXPReward
	if jobXPAward <= 0 {
		jobXPAward = (def.XPReward * 7) / 10
	}
	newJobLevel, newJobXP, jobLevelsGained := applyQuestJobXP(charJobLevel, charJobXP, jobXPAward)
	newGold := charGold + def.GoldReward
	statPtsGained := levelsGained * 5

	_, err = tx.ExecContext(r.Context(),
		`UPDATE characters SET level = $1, experience = $2, job_level = $3, job_exp = $4, gold = $5, unspent_stat_points = unspent_stat_points + $6 WHERE id = $7`,
		newLevel, newXP, newJobLevel, newJobXP, newGold, statPtsGained, charID,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}
	if levelsGained > 0 {
		_, _ = tx.ExecContext(r.Context(),
			`INSERT INTO character_skill_trees (character_id, unspent_points) VALUES ($1, $2)
			 ON CONFLICT (character_id) DO UPDATE SET unspent_points = character_skill_trees.unspent_points + $2`,
			charID, levelsGained*3,
		)
	}

	_, err = tx.ExecContext(r.Context(),
		`UPDATE character_quests SET status = 'claimed', claimed_at = NOW(), last_daily_reset_date = CURRENT_DATE, completion_count = completion_count + 1 WHERE character_id = $1 AND quest_id = $2`,
		charID, questID,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	_, err = tx.ExecContext(r.Context(),
		`INSERT INTO character_reward_history (character_id, quest_id, xp_awarded, gold_awarded) VALUES ($1, $2, $3, $4)`,
		charID, questID, def.XPReward, def.GoldReward,
	)
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	if err := tx.Commit(); err != nil {
		writeJSONError(w, http.StatusInternalServerError, "database error")
		return
	}

	writeJSON(w, http.StatusOK, map[string]any{
		"quest_id":          questID,
		"status":            "claimed",
		"level":             newLevel,
		"experience":        newXP,
		"xp_to_next":        XPToNextLevel(newLevel),
		"job_level":         newJobLevel,
		"job_exp":           newJobXP,
		"job_levels_gained": jobLevelsGained,
		"gold":              newGold,
		"levels_gained":     levelsGained,
		"is_max_level":      newLevel >= MaxLevel,
		"xp_awarded":        def.XPReward,
		"job_xp_awarded":    jobXPAward,
		"gold_awarded":      def.GoldReward,
	})
}


func applyQuestJobXP(jobLv int, jobXP, gain int64) (int, int64, int) {
	const maxJobLv = 50
	if jobLv < 1 {
		jobLv = 1
	}
	if jobLv >= maxJobLv || gain <= 0 {
		return jobLv, 0, 0
	}
	jobXP += gain
	gained := 0
	for jobLv < maxJobLv {
		req := int64(80 + jobLv*jobLv*25)
		if jobXP < req {
			break
		}
		jobXP -= req
		jobLv++
		gained++
	}
	if jobLv >= maxJobLv {
		jobXP = 0
	}
	return jobLv, jobXP, gained
}

func writeJSON(w http.ResponseWriter, code int, payload any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(code)
	_ = json.NewEncoder(w).Encode(payload)
}

func writeJSONError(w http.ResponseWriter, code int, msg string) {
	writeJSON(w, code, map[string]string{"error": msg})
}
