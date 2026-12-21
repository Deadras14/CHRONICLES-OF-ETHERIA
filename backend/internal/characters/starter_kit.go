package characters

import (
	"context"
	"database/sql"
)

type starterEntry struct {
	itemID string
	qty    int
}

// starterKitFor mirrors the client's first-time kit so the server (PostgreSQL) owns it.
func starterKitFor(classID string) []starterEntry {
	kit := []starterEntry{{"potion_health_minor", 3}, {"potion_mana_minor", 2}, {"potion_recovery_basic", 1}}
	switch classID {
	case "warrior":
		kit = append(kit, starterEntry{"wpn_iron_sword", 1}, starterEntry{"off_oak_shield", 1}, starterEntry{"arm_iron_helm", 1})
	case "mage":
		kit = append(kit, starterEntry{"wpn_apprentice_staff", 1}, starterEntry{"off_arcane_tome", 1}, starterEntry{"arm_veil_robe", 1})
	case "archer":
		kit = append(kit, starterEntry{"wpn_ranger_crossbow", 1}, starterEntry{"arm_frontier_chest", 1})
	case "thief":
		kit = append(kit, starterEntry{"wpn_shadow_dagger", 1}, starterEntry{"off_twin_dagger", 1})
	case "cleric":
		kit = append(kit, starterEntry{"wpn_sanctuary_staff", 1}, starterEntry{"off_oak_shield", 1}, starterEntry{"arm_veil_robe", 1})
	}
	return append(kit,
		starterEntry{"acc_frontier_ring", 1}, starterEntry{"mat_iron_ore", 4},
		starterEntry{"mat_enhance_stone", 8}, starterEntry{"mat_protect_stone", 2}, starterEntry{"mat_lucky_charm", 2},
	)
}

// ProvisionStarterKit grants the normal-player starter kit exactly once per character.
// It only runs when the character has no inventory and no equipment rows and no prior marker,
// so it never touches existing progression. Returns true if the kit was granted.
func (s *Service) ProvisionStarterKit(ctx context.Context, charID int, classID string) (bool, error) {
	tx, err := s.DB.BeginTx(ctx, nil)
	if err != nil {
		return false, err
	}
	defer tx.Rollback()

	var lockedID int
	if err := tx.QueryRowContext(ctx, `SELECT id FROM characters WHERE id = $1 FOR UPDATE`, charID).Scan(&lockedID); err != nil {
		return false, err
	}
	var inv, eq, marker int
	if err := tx.QueryRowContext(ctx, `SELECT COUNT(*) FROM character_inventory WHERE character_id = $1`, charID).Scan(&inv); err != nil {
		return false, err
	}
	if err := tx.QueryRowContext(ctx, `SELECT COUNT(*) FROM character_equipment WHERE character_id = $1`, charID).Scan(&eq); err != nil {
		return false, err
	}
	if err := tx.QueryRowContext(ctx, `SELECT COUNT(*) FROM character_reward_history WHERE character_id = $1 AND quest_id = 'starter_kit'`, charID).Scan(&marker); err != nil && err != sql.ErrNoRows {
		return false, err
	}
	if inv > 0 || eq > 0 || marker > 0 {
		return false, nil
	}
	slot := 0
	for _, e := range starterKitFor(classID) {
		if _, err := tx.ExecContext(ctx,
			`INSERT INTO character_inventory (character_id, slot_index, item_id, quantity, metadata)
			 VALUES ($1, $2, $3, $4, '{"source":"starter_kit"}'::jsonb)`,
			charID, slot, e.itemID, e.qty,
		); err != nil {
			return false, err
		}
		slot++
	}
	if _, err := tx.ExecContext(ctx, `INSERT INTO character_reward_history (character_id, quest_id) VALUES ($1, 'starter_kit')`, charID); err != nil {
		return false, err
	}
	return true, tx.Commit()
}
