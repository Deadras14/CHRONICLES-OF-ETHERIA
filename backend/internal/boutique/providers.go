package boutique

import (
	"crypto/hmac"
	"encoding/json"
	"errors"
	"os"
	"strings"
)

type ProviderInfo struct {
	ID         string   `json:"id"`
	Name       string   `json:"name"`
	Platforms  []string `json:"platforms"`
	Configured bool     `json:"configured"`
	Status     string   `json:"status"`
}

type ProviderVerification struct {
	OrderID      string
	EventID      string
	Status       string // verified, refunded, chargeback, failed
	ProviderTxID string
}

type PaymentProvider interface {
	Info() ProviderInfo
	VerifyNotification(rawBody []byte, signature string) (ProviderVerification, error)
}

type SandboxProvider struct{}

func (p SandboxProvider) Info() ProviderInfo {
	return ProviderInfo{
		ID:         "sandbox",
		Name:       "Sandbox Test Provider",
		Platforms:  []string{"pc", "web"},
		Configured: true,
		Status:     "sandbox_ready",
	}
}

func (p SandboxProvider) VerifyNotification(rawBody []byte, signature string) (ProviderVerification, error) {
	expected := ComputeWebhookSignature(rawBody, webhookSecret())
	if !hmac.Equal([]byte(strings.ToLower(strings.TrimSpace(signature))), []byte(strings.ToLower(expected))) {
		return ProviderVerification{}, errors.New("invalid webhook signature")
	}
	var payload struct {
		EventID      string `json:"event_id"`
		OrderID      string `json:"order_id"`
		Status       string `json:"status"`
		ProviderTxID string `json:"provider_tx_id"`
	}
	if err := json.Unmarshal(rawBody, &payload); err != nil || payload.EventID == "" || payload.OrderID == "" {
		return ProviderVerification{}, errors.New("invalid webhook payload")
	}
	return ProviderVerification{
		OrderID:      payload.OrderID,
		EventID:      payload.EventID,
		Status:       strings.ToLower(strings.TrimSpace(payload.Status)),
		ProviderTxID: payload.ProviderTxID,
	}, nil
}

type ExternalStubProvider struct {
	id        string
	name      string
	platforms []string
	envKey    string
}

func (p ExternalStubProvider) Info() ProviderInfo {
	cfg := strings.TrimSpace(os.Getenv(p.envKey)) != ""
	st := "NOT CONFIGURED"
	if cfg {
		st = "configured_awaiting_verification"
	}
	return ProviderInfo{
		ID:         p.id,
		Name:       p.name,
		Platforms:  p.platforms,
		Configured: cfg,
		Status:     st,
	}
}

func (p ExternalStubProvider) VerifyNotification(_ []byte, _ string) (ProviderVerification, error) {
	return ProviderVerification{}, errors.New("payment provider is NOT CONFIGURED")
}

var PaymentProviders = map[string]PaymentProvider{
	"sandbox":     SandboxProvider{},
	"gcash":       ExternalStubProvider{id: "gcash", name: "GCash", platforms: []string{"pc", "web"}, envKey: "GCASH_MERCHANT_SECRET"},
	"maya":        ExternalStubProvider{id: "maya", name: "Maya", platforms: []string{"pc", "web"}, envKey: "MAYA_WEBHOOK_SECRET"},
	"card":        ExternalStubProvider{id: "card", name: "Credit / Debit Card", platforms: []string{"pc", "web"}, envKey: "CARD_PSP_SECRET"},
	"apple_pay":   ExternalStubProvider{id: "apple_pay", name: "Apple Pay", platforms: []string{"web", "ios"}, envKey: "APPLE_PAY_MERCHANT_ID"},
	"google_play": ExternalStubProvider{id: "google_play", name: "Google Play Billing", platforms: []string{"android"}, envKey: "GOOGLE_PLAY_SERVICE_ACCOUNT"},
	"apple_iap":   ExternalStubProvider{id: "apple_iap", name: "Apple In-App Purchase", platforms: []string{"ios"}, envKey: "APPLE_IAP_KEY_ID"},
}

func ListProviderInfos() []ProviderInfo {
	order := []string{"sandbox", "gcash", "maya", "card", "apple_pay", "google_play", "apple_iap"}
	out := make([]ProviderInfo, 0, len(order))
	for _, k := range order {
		if p, ok := PaymentProviders[k]; ok {
			out = append(out, p.Info())
		}
	}
	return out
}
