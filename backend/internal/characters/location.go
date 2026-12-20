package characters

import (
	"database/sql"
	"encoding/json"
	"math"
	"net/http"
	"strings"
)

type MapTravelSpec struct {
	MapID    string  `json:"map_id"`
	Name     string  `json:"name"`
	MinLevel int     `json:"min_level"`
	ArrivalX float64 `json:"arrival_x"`
	ArrivalY float64 `json:"arrival_y"`
	ArrivalZ float64 `json:"arrival_z"`
	ArrivalYaw float64 `json:"arrival_yaw"`
}

var PlayableMaps = map[string]MapTravelSpec{
	"asteria":             {MapID: "asteria", Name: "Town of Asteria", MinLevel: 1, ArrivalX: 0.0, ArrivalY: 0.25, ArrivalZ: 11.0, ArrivalYaw: 0.0},
	"beginner_meadow":     {MapID: "beginner_meadow", Name: "Beginner Meadow", MinLevel: 1, ArrivalX: -16.0, ArrivalY: 0.25, ArrivalZ: 20.0, ArrivalYaw: 0.6},
	"whispering_fields":   {MapID: "whispering_fields", Name: "Whispering Fields", MinLevel: 3, ArrivalX: 19.0, ArrivalY: 0.25, ArrivalZ: 10.0, ArrivalYaw: -1.2},
	"forest_outskirts":    {MapID: "forest_outskirts", Name: "Forest Outskirts", MinLevel: 5, ArrivalX: -18.0, ArrivalY: 0.25, ArrivalZ: -8.0, ArrivalYaw: 0.9},
	"ancient_forest":      {MapID: "ancient_forest", Name: "Ancient Forest", MinLevel: 7, ArrivalX: -9.0, ArrivalY: 0.25, ArrivalZ: -30.0, ArrivalYaw: 0.2},
	"forgotten_catacombs": {MapID: "forgotten_catacombs", Name: "The Forgotten Catacombs", MinLevel: 8, ArrivalX: 0.0, ArrivalY: 0.25, ArrivalZ: 4.0, ArrivalYaw: 0.0},
}

func ValidateSavedLocation(mapID string, x, y, z, yaw float64) (string, float64, float64, float64, float64, bool) {
	id := strings.ToLower(strings.TrimSpace(mapID))
	if _, ok := PlayableMaps[id]; !ok {
		a := PlayableMaps["asteria"]
		return a.MapID, a.ArrivalX, a.ArrivalY, a.ArrivalZ, a.ArrivalYaw, false
	}
	if math.IsNaN(x) || math.IsNaN(y) || math.IsNaN(z) || math.Abs(x) > 58.0 || math.Abs(z) > 58.0 || y < -2.0 || y > 15.0 {
		a := PlayableMaps["asteria"]
		return a.MapID, a.ArrivalX, a.ArrivalY, a.ArrivalZ, a.ArrivalYaw, false
	}
	return id, x, y, z, yaw, true
}

func (s *Service) saveLocation(w http.ResponseWriter, r *http.Request, accountID, charID int) {
	var body struct {
		MapID      string  `json:"map_id"`
		X          float64 `json:"x"`
		Y          float64 `json:"y"`
		Z          float64 `json:"z"`
		Yaw        float64 `json:"yaw"`
		InstanceID string  `json:"instance_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 4096)).Decode(&body); err != nil {
		writeJSONError(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	m, x, y, z, yaw, valid := ValidateSavedLocation(body.MapID, body.X, body.Y, body.Z, body.Yaw)
	if !valid {
		writeJSONError(w, http.StatusBadRequest, "invalid map or out-of-bounds coordinates")
		return
	}
	var updatedID int
	err := s.DB.QueryRowContext(r.Context(),
		`UPDATE characters
		 SET last_map_id = $1, world_x = $2, world_y = $3, world_z = $4, world_yaw = $5,
		     last_instance_id = $6, location_updated_at = NOW()
		 WHERE id = $7 AND account_id = $8
		 RETURNING id`,
		m, x, y, z, yaw, strings.TrimSpace(body.InstanceID), charID, accountID,
	).Scan(&updatedID)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}
	if err != nil {
		writeJSONError(w, http.StatusInternalServerError, "could not save location")
		return
	}
	writeJSON(w, http.StatusOK, map[string]any{
		"saved": true, "character_id": updatedID, "last_map_id": m,
		"x": x, "y": y, "z": z, "yaw": yaw,
	})
}

func (s *Service) travelToMap(w http.ResponseWriter, r *http.Request, accountID, charID int) {
	var body struct {
		DestMapID string `json:"dest_map_id"`
	}
	if err := json.NewDecoder(http.MaxBytesReader(w, r.Body, 2048)).Decode(&body); err != nil {
		writeJSONError(w, http.StatusBadRequest, "invalid JSON")
		return
	}
	spec, ok := PlayableMaps[strings.ToLower(strings.TrimSpace(body.DestMapID))]
	if !ok {
		writeJSONError(w, http.StatusBadRequest, "destination map is not implemented")
		return
	}
	var lv int
	err := s.DB.QueryRowContext(r.Context(),
		`SELECT level FROM characters WHERE id = $1 AND account_id = $2`, charID, accountID,
	).Scan(&lv)
	if err == sql.ErrNoRows {
		writeJSONError(w, http.StatusNotFound, "character not found")
		return
	}
	if lv < spec.MinLevel {
		writeJSONError(w, http.StatusForbidden, "character level too low for destination")
		return
	}
	_, _ = s.DB.ExecContext(r.Context(),
		`UPDATE characters
		 SET last_map_id = $1, world_x = $2, world_y = $3, world_z = $4, world_yaw = $5, location_updated_at = NOW()
		 WHERE id = $6 AND account_id = $7`,
		spec.MapID, spec.ArrivalX, spec.ArrivalY, spec.ArrivalZ, spec.ArrivalYaw, charID, accountID,
	)
	writeJSON(w, http.StatusOK, map[string]any{
		"authorized": true, "dest_map_id": spec.MapID, "name": spec.Name,
		"x": spec.ArrivalX, "y": spec.ArrivalY, "z": spec.ArrivalZ, "yaw": spec.ArrivalYaw,
	})
}
