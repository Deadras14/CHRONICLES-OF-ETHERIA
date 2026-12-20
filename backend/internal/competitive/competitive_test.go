package competitive

import "testing"

func TestEloAndDivisions(t *testing.T) {
	gain, loss := ComputeEloDelta(1000, 1000, 32)
	if gain != 16 || loss != 16 {
		t.Fatalf("expected 16/16 for equal ratings, got %d/%d", gain, loss)
	}
	if DivisionForRating(1000) != "Bronze" || DivisionForRating(2500) != "Ethereal" {
		t.Fatalf("unexpected divisions")
	}
}

func TestTop10TitlesAndCodeHash(t *testing.T) {
	if len(Top10IndividualTitles) != 10 || Top10IndividualTitles[0] != "ETHEREAL SOVEREIGN" || Top10IndividualTitles[9] != "RISING LEGEND" {
		t.Fatalf("unexpected individual titles")
	}
	if len(Top10GuildTitles) != 10 || Top10GuildTitles[0] != "ETHEREAL DYNASTY" || Top10GuildTitles[9] != "RISING LEGION" {
		t.Fatalf("unexpected guild titles")
	}
	if HashRedeemCode("etheria2026") != HashRedeemCode("  ETHERIA2026 ") {
		t.Fatalf("code hashing must normalize case and whitespace")
	}
}
