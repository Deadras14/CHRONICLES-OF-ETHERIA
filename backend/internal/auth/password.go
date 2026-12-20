package auth

import (
	"crypto/rand"
	"crypto/subtle"
	"encoding/base64"
	"errors"
	"fmt"
	"strconv"
	"strings"

	"golang.org/x/crypto/argon2"
)

const (
	ArgonTime    uint32 = 3
	ArgonMemory  uint32 = 64 * 1024 // 64 MiB
	ArgonThreads uint8  = 2
	ArgonKeyLen  uint32 = 32
	SaltLen             = 16
)

// HashPassword hashes a plaintext password using Argon2id and returns a PHC-formatted string.
func HashPassword(password string) (string, error) {
	if password == "" {
		return "", errors.New("password must not be empty")
	}
	salt := make([]byte, SaltLen)
	if _, err := rand.Read(salt); err != nil {
		return "", fmt.Errorf("generate salt: %w", err)
	}
	hash := argon2.IDKey([]byte(password), salt, ArgonTime, ArgonMemory, ArgonThreads, ArgonKeyLen)
	b64Salt := base64.RawStdEncoding.EncodeToString(salt)
	b64Hash := base64.RawStdEncoding.EncodeToString(hash)
	return fmt.Sprintf("$argon2id$v=%d$m=%d,t=%d,p=%d$%s$%s",
		argon2.Version, ArgonMemory, ArgonTime, ArgonThreads, b64Salt, b64Hash), nil
}

// VerifyPassword verifies a plaintext password against either a PHC Argon2id hash
// or the legacy base64(salt16 || key32) format used by earlier seed accounts.
func VerifyPassword(encodedHash, password string) bool {
	if encodedHash == "" || password == "" {
		return false
	}
	if strings.HasPrefix(encodedHash, "$argon2id$") {
		return verifyPHC(encodedHash, password)
	}
	return verifyLegacy(encodedHash, password)
}

func verifyPHC(encodedHash, password string) bool {
	parts := strings.Split(encodedHash, "$")
	if len(parts) != 6 || parts[1] != "argon2id" {
		return false
	}
	var version int
	if _, err := fmt.Sscanf(parts[2], "v=%d", &version); err != nil || version != argon2.Version {
		return false
	}
	var memory, timeCost uint32
	var threads uint8
	for _, kv := range strings.Split(parts[3], ",") {
		pair := strings.SplitN(kv, "=", 2)
		if len(pair) != 2 {
			return false
		}
		val, err := strconv.ParseUint(pair[1], 10, 32)
		if err != nil {
			return false
		}
		switch pair[0] {
		case "m":
			memory = uint32(val)
		case "t":
			timeCost = uint32(val)
		case "p":
			if val == 0 || val > 255 {
				return false
			}
			threads = uint8(val)
		default:
			return false
		}
	}
	if memory == 0 || timeCost == 0 || threads == 0 {
		return false
	}
	salt, err := base64.RawStdEncoding.DecodeString(parts[4])
	if err != nil || len(salt) == 0 {
		return false
	}
	storedHash, err := base64.RawStdEncoding.DecodeString(parts[5])
	if err != nil || len(storedHash) == 0 {
		return false
	}
	computed := argon2.IDKey([]byte(password), salt, timeCost, memory, threads, uint32(len(storedHash)))
	return subtle.ConstantTimeCompare(storedHash, computed) == 1
}

func verifyLegacy(encodedHash, password string) bool {
	decoded, err := base64.StdEncoding.DecodeString(encodedHash)
	if err != nil || len(decoded) <= SaltLen {
		return false
	}
	salt := decoded[:SaltLen]
	storedHash := decoded[SaltLen:]
	computed := argon2.IDKey([]byte(password), salt, 1, 64*1024, 4, uint32(len(storedHash)))
	return subtle.ConstantTimeCompare(storedHash, computed) == 1
}
