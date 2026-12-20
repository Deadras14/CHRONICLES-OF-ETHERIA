package auth

import (
	"errors"
	"net/mail"
	"regexp"
	"strings"
)

const (
	MinUsernameLen = 3
	MaxUsernameLen = 32
	MaxEmailLen    = 100
	MinPasswordLen = 8
	MaxPasswordLen = 128
)

var usernamePattern = regexp.MustCompile(`^[A-Za-z0-9_]+$`)

func NormalizeIdentity(s string) string {
	return strings.ToLower(strings.TrimSpace(s))
}

func ValidateUsername(raw string) (string, string, error) {
	username := strings.TrimSpace(raw)
	if username == "" {
		return "", "", errors.New("username is required")
	}
	if len(username) < MinUsernameLen || len(username) > MaxUsernameLen {
		return "", "", errors.New("username must be between 3 and 32 characters")
	}
	if !usernamePattern.MatchString(username) {
		return "", "", errors.New("username may only contain letters, numbers, and underscores")
	}
	return username, NormalizeIdentity(username), nil
}

func ValidateEmail(raw string) (string, string, error) {
	email := strings.TrimSpace(raw)
	if email == "" {
		return "", "", errors.New("email is required")
	}
	if len(email) > MaxEmailLen {
		return "", "", errors.New("email must be at most 100 characters")
	}
	addr, err := mail.ParseAddress(email)
	if err != nil || addr.Address != email {
		return "", "", errors.New("invalid email address")
	}
	at := strings.LastIndex(email, "@")
	if at <= 0 || at >= len(email)-1 {
		return "", "", errors.New("invalid email address")
	}
	domain := email[at+1:]
	if !strings.Contains(domain, ".") || strings.HasPrefix(domain, ".") || strings.HasSuffix(domain, ".") {
		return "", "", errors.New("invalid email domain")
	}
	return email, NormalizeIdentity(email), nil
}

func ValidatePassword(password string) error {
	if len(password) < MinPasswordLen {
		return errors.New("password must be at least 8 characters")
	}
	if len(password) > MaxPasswordLen {
		return errors.New("password must be at most 128 characters")
	}
	return nil
}
