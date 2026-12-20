package progression

import "testing"

func TestValidStoryChoicesAndLore(t *testing.T) {
	opts, ok := ValidStoryChoices["ch1_core_shard_fate"]
	if !ok || len(opts) != 2 {
		t.Fatalf("expected 2 valid options for ch1_core_shard_fate")
	}
	if opts["entrust_concord"].FactionID != "dawn_concord" || opts["conceal_veiled"].FactionID != "veiled_watch" {
		t.Fatalf("unexpected faction mappings: %+v", opts)
	}
	if !ValidLoreIDs["lore_ignis_memory"] || !ValidLoreIDs["lore_ethereal_core"] {
		t.Fatalf("expected core and ignis lore IDs to be registered")
	}
}
