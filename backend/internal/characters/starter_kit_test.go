package characters

import (
	"context"
	"testing"

	"chronicles-backend/backend/internal/inventory"
)

func TestStarterKitItemsExistAndAreClassCompatible(t *testing.T) {
	for _, cid := range []string{"warrior", "mage", "archer", "thief", "cleric"} {
		for _, e := range starterKitFor(cid) {
			def, ok := inventory.ItemCatalog[e.itemID]
			if !ok {
				t.Fatalf("%s starter item %s missing from server catalog", cid, e.itemID)
			}
			if !inventory.IsClassAllowed(def, cid) {
				t.Fatalf("%s starter item %s is not equippable by that class", cid, e.itemID)
			}
			if e.qty > def.MaxStack {
				t.Fatalf("%s starter item %s qty %d exceeds max stack %d", cid, e.itemID, e.qty, def.MaxStack)
			}
		}
	}
}

func TestProvisionStarterKitIsIdempotentAndNonDestructive(t *testing.T) {
	db := openTestDB(t)
	defer db.Close()
	var acct int
	if err := db.QueryRow(`INSERT INTO accounts (username, normalized_username, email, normalized_email, password_hash, role)
		VALUES ('starter_kit_test', 'starter_kit_test', 'sk@example.com', 'sk@example.com', 'hash', 'player')
		ON CONFLICT (normalized_username) DO UPDATE SET role = 'player' RETURNING id`).Scan(&acct); err != nil {
		t.Fatalf("account: %v", err)
	}
	defer db.Exec(`DELETE FROM accounts WHERE id = $1`, acct)
	var charID int
	if err := db.QueryRow(`INSERT INTO characters (account_id, slot_index, name, normalized_name, class_id)
		VALUES ($1, 1, 'SKTestMage', 'sktestmage', 'mage') RETURNING id`, acct).Scan(&charID); err != nil {
		t.Fatalf("character: %v", err)
	}
	svc := NewService(db)
	ctx := context.Background()

	granted, err := svc.ProvisionStarterKit(ctx, charID, "mage")
	if err != nil || !granted {
		t.Fatalf("first grant: granted=%v err=%v", granted, err)
	}
	var n1 int
	_ = db.QueryRow(`SELECT COUNT(*) FROM character_inventory WHERE character_id = $1`, charID).Scan(&n1)
	if n1 != len(starterKitFor("mage")) {
		t.Fatalf("expected %d inventory rows, got %d", len(starterKitFor("mage")), n1)
	}
	// Player sells everything; kit must NOT come back.
	_, _ = db.Exec(`DELETE FROM character_inventory WHERE character_id = $1`, charID)
	granted, err = svc.ProvisionStarterKit(ctx, charID, "mage")
	if err != nil || granted {
		t.Fatalf("second grant must be a no-op: granted=%v err=%v", granted, err)
	}
	var n2 int
	_ = db.QueryRow(`SELECT COUNT(*) FROM character_inventory WHERE character_id = $1`, charID).Scan(&n2)
	if n2 != 0 {
		t.Fatalf("starter kit was re-granted (%d rows)", n2)
	}
}
