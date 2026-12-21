package boutique

import (
	"net/http"
	"net/http/httptest"
	"testing"
)

func TestAllCatalogProductsEnforceNoPayToWin(t *testing.T) {
	if len(ProductCatalog) == 0 {
		t.Fatal("ProductCatalog must not be empty")
	}
	for id, prod := range ProductCatalog {
		if err := ValidateCosmeticProductNoP2W(prod); err != nil {
			t.Fatalf("P2W violation in product %s: %v", id, err)
		}
	}
	for _, supID := range []string{"sup_bronze", "sup_silver", "sup_gold", "sup_founder"} {
		p, ok := ProductCatalog[supID]
		if !ok {
			t.Fatalf("missing voluntary supporter package: %s", supID)
		}
		if p.Category != "Support the Developer" || p.Slot != "supporter_title" {
			t.Fatalf("supporter package %s must be purely cosmetic recognition", supID)
		}
	}
	// Verify validator rejects a hypothetical P2W item
	bad := CosmeticProduct{ProductID: "bad_p2w", Slot: "weapon_stats", Description: "Grants +20% damage bonus"}
	if err := ValidateCosmeticProductNoP2W(bad); err == nil {
		t.Fatal("expected ValidateCosmeticProductNoP2W to reject P2W item")
	}
}

func TestF2PPolicyEndpointWorksWithoutDB(t *testing.T) {
	// Proves policy endpoint & gameplay separation works even if DB/payment provider is down
	svc := NewService(nil)
	req := httptest.NewRequest(http.MethodGet, "/api/f2p/policy", nil)
	rec := httptest.NewRecorder()
	svc.f2pPolicyHandler(rec, req)
	if rec.Code != http.StatusOK {
		t.Fatalf("expected 200 from /api/f2p/policy, got %d", rec.Code)
	}
}
