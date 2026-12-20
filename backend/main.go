package main

import (
	"crypto/rand"
	"database/sql"
	"encoding/base64"
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"strings"
	"time"

	_ "github.com/lib/pq"
	"golang.org/x/crypto/argon2"
)

// Response structures
type RegisterRequest struct {
	Username string `json:"username"`
	Email    string `json:"email"`
	Password string `json:"password"`
}

type RegisterResponse struct {
	AccountID int    `json:"account_id"`
	Username  string `json:"username"`
	Message   string `json:"message"`
}

type LoginRequest struct {
	Identity string `json:"identity"`
	Password string `json:"password"`
}

type LoginResponse struct {
	AccountID int    `json:"account_id"`
	Username  string `json:"username"`
	Token     string `json:"token"`
	Message   string `json:"message"`
}

type MeResponse struct {
	AccountID int    `json:"account_id"`
	Username  string `json:"username"`
	Email     string `json:"email"`
	Status    string `json:"status"`
}

// Database functions
func getDB() *sql.DB {
	db, err := sql.Open("postgres", "host=localhost dbname=chronicles_etheria sslmode=disable")
	if err != nil {
		panic(err)
	}
	return db
}

// Argon2id password hashing
func hashPassword(password string) string {
	salt := make([]byte, 16)
	_, _ = rand.Read(salt)
	// Argon2id: time=1, memory=64*1024, threads=4, keyLength=32
	hash := argon2.IDKey([]byte(password), salt, 1, 64*1024, 4, 32)
	// Combine salt and hash for storage (simplified)
	return base64.StdEncoding.EncodeToString(append(salt, hash...))
}

func checkPasswordHash(encodedHash, password string) bool {
	decoded, err := base64.StdEncoding.DecodeString(encodedHash)
	if err != nil || len(decoded) < 16 {
		return false
	}
	salt := decoded[:16]
	storedHash := decoded[16:]
	computedHash := argon2.IDKey([]byte(password), salt, 1, 64*1024, 4, 32)
	
	if len(storedHash) != len(computedHash) {
		return false
	}
	
	var diff byte
	for i := 0; i < len(storedHash); i++ {
		diff |= storedHash[i] ^ computedHash[i]
	}
	return diff == 0
}

// Session token generation
func generateSessionToken() string {
	b := make([]byte, 32)
	_, err := rand.Read(b)
	if err != nil {
		return randomString(32)
	}
	return base64.StdEncoding.EncodeToString(b)
}

func hashToken(token string) string {
	return token
}

// API handlers
func registerHandler(db *sql.DB) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		var req RegisterRequest
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			http.Error(w, `{"error":"invalid request"}`, http.StatusBadRequest)
			return
		}

		username := strings.TrimSpace(req.Username)
		if username == "" {
			http.Error(w, `{"error":"username is required"}`, http.StatusBadRequest)
			return
		}

		email := strings.TrimSpace(req.Email)
		if email == "" {
			http.Error(w, `{"error":"email is required"}`, http.StatusBadRequest)
			return
		}

		password := strings.TrimSpace(req.Password)
		if password == "" {
			http.Error(w, `{"error":"password is required"}`, http.StatusBadRequest)
			return
		}

		var existingUser sql.NullString
		err := db.QueryRow("SELECT username FROM accounts WHERE username = $1", username).Scan(&existingUser)
		if err == nil {
			http.Error(w, `{"error":"username already exists"}`, http.StatusConflict)
			return
		}

		var existingEmail sql.NullString
		err = db.QueryRow("SELECT email FROM accounts WHERE email = $1", email).Scan(&existingEmail)
		if err == nil {
			http.Error(w, `{"error":"email already exists"}`, http.StatusConflict)
			return
		}

		hash := hashPassword(password)

		var accountID int
		err = db.QueryRow(
			"INSERT INTO accounts (username, email, password_hash) VALUES ($1, $2, $3) RETURNING id",
			username, email, hash,
		).Scan(&accountID)
		if err != nil {
			http.Error(w, `{"error":"could not create account"}`, http.StatusInternalServerError)
			return
		}

		resp := RegisterResponse{
			AccountID: accountID,
			Username:  username,
			Message:   "Account created successfully",
		}
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(resp)
	}
}

func loginHandler(db *sql.DB) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		var req LoginRequest
		if err := json.NewDecoder(r.Body).Decode(&req); err != nil {
			http.Error(w, `{"error":"invalid request"}`, http.StatusBadRequest)
			return
		}

		identifier := strings.TrimSpace(req.Identity)
		var accountID int
		var passwordHash string
		var username string

		err := db.QueryRow("SELECT id, password_hash, username FROM accounts WHERE username = $1", identifier).Scan(&accountID, &passwordHash, &username)
		if err != nil {
			err = db.QueryRow("SELECT id, password_hash, username FROM accounts WHERE email = $1", identifier).Scan(&accountID, &passwordHash, &username)
		}

		if err != nil {
			http.Error(w, `{"error":"invalid credentials"}`, http.StatusUnauthorized)
			return
		}

		valid := checkPasswordHash(passwordHash, req.Password)
		if !valid {
			http.Error(w, `{"error":"invalid credentials"}`, http.StatusUnauthorized)
			return
		}

		token := generateSessionToken()
		tokenHash := hashToken(token)

		expiresAt := time.Now().Add(24 * time.Hour)
		_, err = db.Exec(
			"INSERT INTO sessions (account_id, token_hash, expires_at) VALUES ($1, $2, $3)",
			accountID, tokenHash, expiresAt,
		)
		if err != nil {
			http.Error(w, `{"error":"could not create session"}`, http.StatusInternalServerError)
			return
		}

		resp := LoginResponse{
			AccountID: accountID,
			Username:  username,
			Token:     token,
			Message:   "Login successful",
		}
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(resp)
	}
}

func logoutHandler(db *sql.DB) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		authHeader := r.Header.Get("Authorization")
		if authHeader == "" {
			http.Error(w, `{"error":"no authorization header"}`, http.StatusBadRequest)
			return
		}

		parts := strings.Split(authHeader, " ")
		if len(parts) != 2 || parts[0] != "Bearer" {
			http.Error(w, `{"error":"invalid authorization format"}`, http.StatusBadRequest)
			return
		}
		token := parts[1]
		tokenHash := hashToken(token)

		_, err := db.Exec("UPDATE sessions SET revoked_at = NOW() WHERE token_hash = $1 AND revoked_at IS NULL", tokenHash)
		if err != nil {
			http.Error(w, `{"error":"could not revoke session"}`, http.StatusInternalServerError)
			return
		}

		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(map[string]string{"message": "logged out"})
	}
}

func meHandler(db *sql.DB) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		authHeader := r.Header.Get("Authorization")
		if authHeader == "" {
			http.Error(w, `{"error":"no authorization header"}`, http.StatusUnauthorized)
			return
		}

		parts := strings.Split(authHeader, " ")
		if len(parts) != 2 || parts[0] != "Bearer" {
			http.Error(w, `{"error":"invalid authorization format"}`, http.StatusUnauthorized)
			return
		}
		tokenString := parts[1]

		var accountID int
		var revokedAt sql.NullTime
		var expiresAt time.Time
		err := db.QueryRow("SELECT account_id, revoked_at, expires_at FROM sessions WHERE token_hash = $1", tokenString).Scan(&accountID, &revokedAt, &expiresAt)
		if err != nil || revokedAt.Valid || time.Now().After(expiresAt) {
			http.Error(w, `{"error":"invalid or expired session"}`, http.StatusUnauthorized)
			return
		}

		var username, email, accountStatus string
		err = db.QueryRow("SELECT username, email, account_status FROM accounts WHERE id = $1", accountID).Scan(&username, &email, &accountStatus)
		if err != nil {
			http.Error(w, `{"error":"account not found"}`, http.StatusNotFound)
			return
		}

		resp := MeResponse{
			AccountID: accountID,
			Username:  username,
			Email:     email,
			Status:    accountStatus,
		}
		w.Header().Set("Content-Type", "application/json")
		json.NewEncoder(w).Encode(resp)
	}
}

func randomString(n int) string {
	const letters = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
	b := make([]byte, n)
	_, err := rand.Read(b)
	if err != nil {
		// Fallback
		return strings.Repeat("a", n)
	}
	for i := range b {
		b[i] = letters[b[i]%byte(len(letters))]
	}
	return string(b)
}

func main() {
	db := getDB()
	defer db.Close()

	if err := db.Ping(); err != nil {
		panic(err)
	}

	mux := http.NewServeMux()

	mux.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(http.StatusOK)
		w.Write([]byte(`{"message":"Chronicles of Etheria Auth API"}`))
	})

	mux.HandleFunc("/api/auth/register", registerHandler(db))
	mux.HandleFunc("/api/auth/login", loginHandler(db))
	mux.HandleFunc("/api/auth/logout", logoutHandler(db))
	mux.HandleFunc("/api/auth/me", meHandler(db))

	port := os.Getenv("PORT")
	if port == "" {
		port = "8080"
	}
	fmt.Printf("Starting Chronicles of Etheria Auth API on :%s\n", port)
	if err := http.ListenAndServe(":"+port, mux); err != nil {
		panic(err)
	}
}