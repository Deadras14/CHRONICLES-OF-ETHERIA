package characters

import "testing"

func TestGMLoadoutAllFiveClassesAndMaxSkillRanks(t *testing.T) {
	classes := []string{"warrior", "mage", "archer", "thief", "cleric"}
	for _, cid := range classes {
		b := BuildAuthoritativeGMLoadout(101, cid)
		if len(b.GrantedLegendaryItems) != 12 {
			t.Fatalf("expected 12 real Legendary items for %s, got %d", cid, len(b.GrantedLegendaryItems))
		}
		for _, it := range b.GrantedLegendaryItems {
			if it.Rarity != "legendary" || it.EnhancementLevel != 10 {
				t.Fatalf("expected Legendary +10 for %+v", it)
			}
		}
		if len(b.MaxSkillRanks) != 20 {
			t.Fatalf("expected 20 implemented skills for %s, got %d", cid, len(b.MaxSkillRanks))
		}
		for sid, rank := range b.MaxSkillRanks {
			if rank != 10 && rank != 5 {
				t.Fatalf("unexpected max rank %d for skill %s", rank, sid)
			}
		}
	}
}

func TestAppearanceTypeValidationMaleAndFemale(t *testing.T) {
	for _, cid := range []string{"warrior", "mage", "archer", "thief", "cleric"} {
		for _, gender := range []string{"male", "female"} {
			app, err := ValidateAppearance(cid, &Appearance{AppearanceType: gender})
			if err != nil || app.AppearanceType != gender {
				t.Fatalf("expected valid %s %s, got app=%+v err=%v", gender, cid, app, err)
			}
		}
		if _, err := ValidateAppearance(cid, &Appearance{AppearanceType: "invalid_gender"}); err == nil {
			t.Fatalf("expected invalid appearance_type to be rejected for %s", cid)
		}
	}
}
