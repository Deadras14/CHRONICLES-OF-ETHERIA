package characters

import "testing"

func TestValidateSavedLocationAndFallback(t *testing.T) {
	m, x, y, z, _, ok := ValidateSavedLocation("beginner_meadow", -16.0, 0.25, 20.0, 0.5)
	if !ok || m != "beginner_meadow" || x != -16.0 || y != 0.25 || z != 20.0 {
		t.Fatalf("expected valid meadow location, got %s (%.2f, %.2f, %.2f) ok=%v", m, x, y, z, ok)
	}
	// Invalid map falls back safely to Asteria
	fm, fx, _, fz, _, fok := ValidateSavedLocation("nonexistent_void_map", 10.0, 0.0, 10.0, 0.0)
	if fok || fm != "asteria" || fx != 0.0 || fz != 11.0 {
		t.Fatalf("expected Asteria fallback for invalid map, got %s (%.2f, %.2f) ok=%v", fm, fx, fz, fok)
	}
	// Out-of-bounds coordinates fall back safely to Asteria
	om, ox, _, oz, _, ook := ValidateSavedLocation("ancient_forest", 999.0, 0.0, -999.0, 0.0)
	if ook || om != "asteria" || ox != 0.0 || oz != 11.0 {
		t.Fatalf("expected Asteria fallback for OOB coords, got %s (%.2f, %.2f) ok=%v", om, ox, oz, ook)
	}
}
