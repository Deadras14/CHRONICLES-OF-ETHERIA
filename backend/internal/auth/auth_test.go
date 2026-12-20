package auth

import (
	"bytes"
	"crypto/tls"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"net/http/httptest"
	"os"
	"strings"
	"testing"
	"time"

	_ "github.com/lib/pq"
)

func TestPasswordHashingAndVerify(t *testing.T) {
	hash, err := HashPassword("Sup3rS3cret!")
	if err != nil {
		t.Fatalf("HashPassword failed: %v", err)
	}
	if !strings.HasPrefix(hash, "$argon2id$v=19$m=65536,t=3,p=2$") {
		t.Fatalf("unexpected PHC prefix: %s", hash)
	}
	if strings.Contains(hash, "Sup3rS3cret!") {
		t.Fatal("password hash must never contain plaintext")
	}
	if !VerifyPassword(hash, "Sup3rS3cret!") {
		t.Fatal("VerifyPassword failed on valid password")
	}
	if VerifyPassword(hash, "WrongPass123") {
		t.Fatal("VerifyPassword must reject wrong password")
	}
	if VerifyPassword(hash, "") || VerifyPassword("", "Sup3rS3cret!") {
		t.Fatal("VerifyPassword must reject empty inputs")
	}
}

func TestTokenGenerationAndHashing(t *testing.T) {
	tok1, err := GenerateSessionToken()
	if err != nil {
		t.Fatalf("GenerateSessionToken failed: %v", err)
	}
	tok2, err := GenerateSessionToken()
	if err != nil {
		t.Fatalf("GenerateSessionToken failed: %v", err)
	}
	if tok1 == tok2 {
		t.Fatal("tokens must be unique")
	}
	h1 := HashSessionToken(tok1)
	if h1 == tok1 || len(h1) != 64 {
		t.Fatalf("unexpected SHA-256 hex digest: len=%d", len(h1))
	}
}

func TestValidation(t *testing.T) {
	if _, _, err := ValidateUsername("ab"); err == nil {
		t.Fatal("expected short username error")
	}
	if _, _, err := ValidateUsername("bad user!"); err == nil {
		t.Fatal("expected invalid chars username error")
	}
	u, nu, err := ValidateUsername(" Hero_01 ")
	if err != nil || u != "Hero_01" || nu != "hero_01" {
		t.Fatalf("unexpected username result: %q %q %v", u, nu, err)
	}

	if _, _, err := ValidateEmail("not-an-email"); err == nil {
		t.Fatal("expected invalid email error")
	}
	if _, _, err := ValidateEmail("a@localhost"); err == nil {
		t.Fatal("expected domain dot error")
	}
	e, ne, err := ValidateEmail(" Player@Etheria.GG ")
	if err != nil || e != "Player@Etheria.GG" || ne != "player@etheria.gg" {
		t.Fatalf("unexpected email result: %q %q %v", e, ne, err)
	}

	if err := ValidatePassword("short7"); err == nil {
		t.Fatal("expected weak password error")
	}
	if err := ValidatePassword("StrongPass123"); err != nil {
		t.Fatalf("unexpected password validation error: %v", err)
	}
}

func TestRateLimiter(t *testing.T) {
	now := time.Unix(1000, 0)
	rl := NewRateLimiter(2, time.Minute)
	rl.nowFn = func() time.Time { return now }

	if !rl.Allow("1.2.3.4") || !rl.Allow("1.2.3.4") {
		t.Fatal("first 2 requests should be allowed")
	}
	if rl.Allow("1.2.3.4") {
		t.Fatal("3rd request in window should be blocked")
	}
	now = now.Add(61 * time.Second)
	if !rl.Allow("1.2.3.4") {
		t.Fatal("request after window should be allowed")
	}
}

func openTestDB(t *testing.T) *sql.DB {
	t.Helper()
	dsn := os.Getenv("DATABASE_URL")
	if dsn == "" {
		dsn = "host=127.0.0.1 dbname=chronicles_etheria sslmode=disable"
	}
	db, err := sql.Open("postgres", dsn)
	if err != nil {
		t.Skipf("postgres open failed: %v", err)
	}
	if err := db.Ping(); err != nil {
		db.Close()
		t.Skipf("postgres not reachable: %v", err)
	}
	t.Cleanup(func() { db.Close() })
	return db
}

func TestIntegrationAuthLifecycleAndTLS(t *testing.T) {
	db := openTestDB(t)
	suffix := fmt.Sprintf("%d", time.Now().UnixNano()%100000000)
	testUser := "p3user_" + suffix
	testEmail := "p3user_" + suffix + "@etheria.test"
	testPass := "EtheriaPass123!"

	t.Cleanup(func() {
		_, _ = db.Exec("DELETE FROM accounts WHERE normalized_username LIKE 'p3user_%'")
	})

	svc := NewService(db)
	svc.LoginLimiter = NewRateLimiter(50, time.Minute)
	svc.RegisterLimiter = NewRateLimiter(50, time.Hour)
	mux := http.NewServeMux()
	svc.RegisterRoutes(mux)

	ts := httptest.NewTLSServer(mux)
	defer ts.Close()
	client := ts.Client()
	client.Transport = &http.Transport{
		TLSClientConfig: &tls.Config{RootCAs: ts.Client().Transport.(*http.Transport).TLSClientConfig.RootCAs},
	}

	doJSON := func(method, path, token string, body any) (*http.Response, map[string]any) {
		var buf bytes.Buffer
		if body != nil {
			_ = json.NewEncoder(&buf).Encode(body)
		}
		req, _ := http.NewRequest(method, ts.URL+path, &buf)
		req.Header.Set("Content-Type", "application/json")
		if token != "" {
			req.Header.Set("Authorization", "Bearer "+token)
		}
		resp, err := client.Do(req)
		if err != nil {
			t.Fatalf("%s %s failed: %v", method, path, err)
		}
		defer resp.Body.Close()
		var out map[string]any
		_ = json.NewDecoder(resp.Body).Decode(&out)
		return resp, out
	}

	// 1. Weak password rejected
	resp, _ := doJSON("POST", "/api/auth/register", "", map[string]string{
		"username": testUser, "email": testEmail, "password": "short",
	})
	if resp.StatusCode != http.StatusBadRequest {
		t.Fatalf("expected 400 for weak password, got %d", resp.StatusCode)
	}

	// 2. Valid registration over TLS
	resp, regOut := doJSON("POST", "/api/auth/register", "", map[string]string{
		"username": testUser, "email": testEmail, "password": testPass,
	})
	if resp.StatusCode != http.StatusCreated || regOut["username"] != testUser {
		t.Fatalf("register failed: status=%d out=%v", resp.StatusCode, regOut)
	}

	// Verify no plaintext password in DB
	var storedHash string
	if err := db.QueryRow("SELECT password_hash FROM accounts WHERE normalized_username = $1", strings.ToLower(testUser)).Scan(&storedHash); err != nil {
		t.Fatalf("select password_hash failed: %v", err)
	}
	if storedHash == testPass || !strings.HasPrefix(storedHash, "$argon2id$") {
		t.Fatalf("stored password_hash is unsafe: %s", storedHash)
	}

	// 3. Duplicate username & email rejected (case-insensitive)
	resp, _ = doJSON("POST", "/api/auth/register", "", map[string]string{
		"username": strings.ToUpper(testUser), "email": "other_" + testEmail, "password": testPass,
	})
	if resp.StatusCode != http.StatusConflict {
		t.Fatalf("expected 409 for duplicate username, got %d", resp.StatusCode)
	}
	resp, _ = doJSON("POST", "/api/auth/register", "", map[string]string{
		"username": testUser + "_2", "email": strings.ToUpper(testEmail), "password": testPass,
	})
	if resp.StatusCode != http.StatusConflict {
		t.Fatalf("expected 409 for duplicate email, got %d", resp.StatusCode)
	}

	// 4. Wrong password, unknown account, SQL injection -> generic 401
	resp, wrongOut := doJSON("POST", "/api/auth/login", "", map[string]string{"identity": testUser, "password": "WrongPassword!"})
	if resp.StatusCode != http.StatusUnauthorized || wrongOut["error"] != "invalid credentials" {
		t.Fatalf("expected generic 401 for wrong password, got %d %v", resp.StatusCode, wrongOut)
	}
	resp, unkOut := doJSON("POST", "/api/auth/login", "", map[string]string{"identity": "' OR '1'='1", "password": "x"})
	if resp.StatusCode != http.StatusUnauthorized || unkOut["error"] != "invalid credentials" {
		t.Fatalf("expected generic 401 for SQLi/unknown user, got %d %v", resp.StatusCode, unkOut)
	}

	// 5. Valid login (email case-insensitive)
	resp, loginOut := doJSON("POST", "/api/auth/login", "", map[string]string{
		"identity": strings.ToUpper(testEmail), "password": testPass,
	})
	if resp.StatusCode != http.StatusOK {
		t.Fatalf("login failed: %d %v", resp.StatusCode, loginOut)
	}
	token, _ := loginOut["token"].(string)
	if token == "" {
		t.Fatal("expected non-empty session token")
	}

	// Verify DB stores SHA-256 hash, NOT raw token
	var dbTokenCount int
	_ = db.QueryRow("SELECT count(*) FROM sessions WHERE token_hash = $1", token).Scan(&dbTokenCount)
	if dbTokenCount != 0 {
		t.Fatal("raw token must never be stored in sessions.token_hash")
	}
	_ = db.QueryRow("SELECT count(*) FROM sessions WHERE token_hash = $1", HashSessionToken(token)).Scan(&dbTokenCount)
	if dbTokenCount != 1 {
		t.Fatal("expected hashed session token in DB")
	}

	// 6. /api/auth/me valid & invalid token
	resp, meOut := doJSON("GET", "/api/auth/me", token, nil)
	if resp.StatusCode != http.StatusOK || meOut["username"] != testUser {
		t.Fatalf("/me failed: %d %v", resp.StatusCode, meOut)
	}
	resp, _ = doJSON("GET", "/api/auth/me", "invalid-token", nil)
	if resp.StatusCode != http.StatusUnauthorized {
		t.Fatalf("expected 401 for invalid token, got %d", resp.StatusCode)
	}

	// 7. Logout revokes session
	resp, _ = doJSON("POST", "/api/auth/logout", token, nil)
	if resp.StatusCode != http.StatusOK {
		t.Fatalf("logout failed: %d", resp.StatusCode)
	}
	resp, _ = doJSON("GET", "/api/auth/me", token, nil)
	if resp.StatusCode != http.StatusUnauthorized {
		t.Fatalf("expected 401 after logout, got %d", resp.StatusCode)
	}

	// 8. Inactive account cannot log in
	_, _ = db.Exec("UPDATE accounts SET account_status = 'suspended' WHERE normalized_username = $1", strings.ToLower(testUser))
	resp, _ = doJSON("POST", "/api/auth/login", "", map[string]string{"identity": testUser, "password": testPass})
	if resp.StatusCode != http.StatusUnauthorized {
		t.Fatalf("expected 401 for suspended account, got %d", resp.StatusCode)
	}
	_, _ = db.Exec("UPDATE accounts SET account_status = 'active' WHERE normalized_username = $1", strings.ToLower(testUser))

	// 9. Expired session rejected
	resp, loginOut2 := doJSON("POST", "/api/auth/login", "", map[string]string{"identity": testUser, "password": testPass})
	if resp.StatusCode != http.StatusOK {
		t.Fatalf("second login failed: %d", resp.StatusCode)
	}
	token2, _ := loginOut2["token"].(string)
	_, _ = db.Exec("UPDATE sessions SET expires_at = NOW() - INTERVAL '1 hour' WHERE token_hash = $1", HashSessionToken(token2))
	resp, _ = doJSON("GET", "/api/auth/me", token2, nil)
	if resp.StatusCode != http.StatusUnauthorized {
		t.Fatalf("expected 401 for expired session, got %d", resp.StatusCode)
	}

	// 10. Rate limiting returns 429
	svc.LoginLimiter = NewRateLimiter(2, time.Minute)
	doJSON("POST", "/api/auth/login", "", map[string]string{"identity": testUser, "password": "bad"})
	doJSON("POST", "/api/auth/login", "", map[string]string{"identity": testUser, "password": "bad"})
	resp, _ = doJSON("POST", "/api/auth/login", "", map[string]string{"identity": testUser, "password": "bad"})
	if resp.StatusCode != http.StatusTooManyRequests {
		t.Fatalf("expected 429 when rate limited, got %d", resp.StatusCode)
	}
}
