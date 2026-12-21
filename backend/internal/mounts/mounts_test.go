package mounts

import "testing"

func TestMountCatalogAndRestrictions(t *testing.T) {
	if len(Catalog) < 14 {
		t.Fatalf("expected at least 14 mounts in catalog, got %d", len(Catalog))
	}
	ed, ok := Catalog["mount_ethereal_dragon"]
	if !ok || ed.Rarity != "legendary" || !ed.FreePlayObtain {
		t.Fatalf("mount_ethereal_dragon must be a free-play-obtainable legendary mount")
	}
	if !IsMountAllowedOnMap("first_frontier") {
		t.Fatalf("mounts must be allowed in first_frontier")
	}
	if IsMountAllowedOnMap("forgotten_catacombs") {
		t.Fatalf("mounts must be prohibited in forgotten_catacombs dungeon")
	}
	if LegendaryDropConfig["normal"] != 0.0 || LegendaryDropConfig["field_mvp"] <= 0.0 {
		t.Fatalf("invalid legendary drop config")
	}
}
