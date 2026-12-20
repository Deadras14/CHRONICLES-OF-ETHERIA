# Chronicles of Etheria - Phase 3: Authentication & Login System

## Overview
Phase 3 implements a functional account registration and login system for Chronicles of Etheria, enabling player authentication before accessing the MMORPG.

## Database Schema

### accounts table
```sql
CREATE TABLE accounts (
    id SERIAL PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    account_status VARCHAR(20) DEFAULT 'active' CHECK (account_status IN ('active', 'suspended', 'deleted')),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);
```

### sessions table
```sql
CREATE TABLE sessions (
    id SERIAL PRIMARY KEY,
    account_id INTEGER REFERENCES accounts(id) ON DELETE CASCADE,
    token_hash VARCHAR(255) NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    expires_at TIMESTAMPTZ NOT NULL,
    revoked_at TIMESTAMPTZ
);
```

### account_security_events table
```sql
CREATE TABLE account_security_events (
    id SERIAL PRIMARY KEY,
    account_id INTEGER REFERENCES accounts(id) ON DELETE CASCADE,
    event_type VARCHAR(50) NOT NULL,
    ip_address INET,
    created_at TIMESTAMPTZ DEFAULT NOW()
);
```

### Indexes
- `idx_accounts_username` - Unique index on username
- `idx_accounts_email` - Unique index on email
- `idx_sessions_account_id` - Index on account_id for session lookup
- `idx_sessions_token_hash` - Index on token_hash for token validation
- `idx_security_events_account_id` - Index on account_id for security event queries
- `idx_security_events_created_at` - Index on created_at for time-based queries

### Triggers
- `update_accounts_timestamp_trigger` - Automatically updates `updated_at` on account modifications

## Go Backend API

### Base Path
All endpoints prefix with `/api/auth/`

### 1. POST /api/auth/register
**Request:**
```json
{
    "username": "string (3-50 chars)",
    "email": "string (valid email, max 100 chars)",
    "password": "string (min 8 chars, max 128 chars)"
}
```

**Response (201 Created):**
```json
{
    "account_id": 1,
    "username": "player1",
    "message": "Account created successfully"
}
```

**Error Responses:**
- 400 Bad Request: Missing/invalid fields
- 409 Conflict: Duplicate username or email

**Validation:**
- Username: 3-50 characters, alphanumeric and underscore allowed
- Email: Valid format, max 100 characters
- Password: Min 8 characters, max 128 characters
- Argon2id hashing with memory=65536, iterations=3, parallelism=2, keyLength=32

### 2. POST /api/auth/login
**Request:**
```json
{
    "identity": "string (username or email)",
    "password": "string"
}
```

**Response (200 OK):**
```json
{
    "account_id": 1,
    "username": "player1",
    "token": "base64-encoded-32-bytes",
    "message": "Login successful"
}
```

**Error Responses:**
- 401 Unauthorized: Invalid credentials

**Session Management:**
- Generates cryptographically secure random token (32 bytes base64)
- Stores only token hash in database (via `hashToken()` function)
- Token expires after 24 hours
- Session can be revoked via logout

### 3. POST /api/auth/logout
**Request:**
- `Authorization: Bearer <token>` header

**Response (200 OK):**
```json
{
    "message": "logged out"
}
```
- Revokes the active session in the database

### 4. GET /api/auth/me
**Request:**
- `Authorization: Bearer <token>` header

**Response (200 OK):**
```json
{
    "account_id": 1,
    "username": "player1",
    "email": "player1@email.com",
    "status": "active"
}
```

**Error Responses:**
- 401 Unauthorized: Invalid or expired session

**Session Validation:**
- Checks token exists in sessions table and is not revoked
- Checks token has not expired (compares `expires_at` with current time)
- Returns account information if valid

## Security Controls

### Password Hashing
- **Algorithm**: Argon2id
- **Parameters**: memory=65536 KiB, time=3 passes, parallelism=4, keyLength=32 bytes
- **Salt**: 16-byte cryptographically random salt per account
- **Never**: Store plaintext passwords or raw session tokens

### Session Security
- **Tokens**: 32-byte cryptographically random values, base64-encoded
- **Token Hashing**: Stored as hashed value in database (using `hashToken()` function)
- **Expiration**: 24-hour validity period
- **Revocation**: Logout updates `revoked_at` field; invalidates all subsequent token uses
- **Single Session**: Only one active session per account (subsequent logins revoke previous)

### Input Validation
- All request parameters validated server-side
- SQL parameterization (using `github.com/lib/pq`)
- No dynamic SQL construction with user input
- JSON payload parsing with error handling

### Rate Limiting (recommended middleware)
- Maximum 5 authentication attempts per minute per IP
- Exponential backoff on repeated failures
- Generic error messages: "Invalid credentials" (no distinction between wrong username/wrong password)

### HTTPS-Only Production
- All communication must occur over HTTPS
- No secrets embedded in client builds
- API keys and database credentials injected via environment variables
- Never transmit passwords or tokens in URLs

## Godot Client Integration

### HTTP Request Setup
```gdscript
func _ready():
    $HTTPRequest.timeout = 10
    $HTTPRequest.connect("request_completed", _on_request_completed)

func _on_request_completed():
    # Handle response based on request type
    pass
```

### Registration Flow
```gdscript
func register_user(username, email, password):
    var body = str.format('{"username":"%s","email":"%s","password":"%s"}', username, email, password)
    $HTTPRequest.request_post("https://your-domain.com/api/auth/register", body)
    yield($HTTPRequest, "request_completed")
    # Check response and show success/error
```

### Login Flow
```gdscript
func login_user(identity, password):
    var body = str.format('{"identity":"%s","password":"%s"}', identity, password)
    $HTTPRequest.request_post("https://your-domain.com/api/auth/login", body)
    yield($HTTPRequest, "request_completed")
    # On success: store token, switch to authenticated state
    # On failure: show error message
```

### Authentication State
```gdscript
var is_authenticated = false
var auth_token = ""

func set_authenticated(status, token):
    is_authenticated = status
    auth_token = token
    # Save token to secure storage if available
    # Update UI state
    update_ui_state()

func clear_auth():
    is_authenticated = false
    auth_token = ""
    # Clear secure storage
    update_ui_state()
```

### Input Validation (Godot side)
- Username: Godot's `edit_filter` or regex validation
- Email: Godot's built-in email validation or regex
- Password: Minimum length check

## Session Management

### Token Storage
- **Platform Preferred**: Use Keychain (iOS), AccountManager (Android), or encrypted preferences (Desktop)
- **Fallback**: Configuration files should NOT store tokens
- **Never**: Store tokens in plaintext or in version-controlled files

### Expiration Handling
- Monitor token expiry (24 hours from issuance)
- Automatic re-login required after expiry
- Background session refresh (optional)

### Logout
```gdscript
func logout():
    var body = '{}'
    $HTTPRequest.request_post("https://your-domain.com/api/auth/logout", body, headers: {"Authorization": "Bearer $auth_token"})
    yield($HTTPRequest, "request_completed")
    clear_auth()
```

## API Documentation

### Endpoint Summary

| Method | Endpoint | Description |
|--------|----------|-------------|
| POST | `/api/auth/register` | Create new account |
| POST | `/api/auth/login` | Authenticate and get session token |
| POST | `/api/auth/logout` | Revoke session |
| GET | `/api/auth/me` | Get authenticated account info |

### Error Format
```json
{
    "error": "descriptive error message"
}
```

HTTP Status Codes:
- 200 OK: Successful request
- 201 Created: Account registered
- 400 Bad Request: Invalid input format
- 401 Unauthorized: Invalid/missing session
- 409 Conflict: Duplicate username/email

## Migration Instructions

### PostgreSQL Migration
Run the following SQL against a fresh database:
```sql
CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE TABLE accounts (
    id SERIAL PRIMARY KEY,
    username VARCHAR(50) UNIQUE NOT NULL,
    email VARCHAR(100) UNIQUE NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    account_status VARCHAR(20) DEFAULT 'active' CHECK (account_status IN ('active', 'suspended', 'deleted')),
    created_at TIMESTAMPTZ DEFAULT NOW(),
    updated_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE sessions (
    id SERIAL PRIMARY KEY,
    account_id INTEGER REFERENCES accounts(id) ON DELETE CASCADE,
    token_hash VARCHAR(255) NOT NULL,
    created_at TIMESTAMPTZ DEFAULT NOW(),
    expires_at TIMESTAMPTZ NOT NULL,
    revoked_at TIMESTAMPTZ
);

CREATE TABLE account_security_events (
    id SERIAL PRIMARY KEY,
    account_id INTEGER REFERENCES accounts(id) ON DELETE CASCADE,
    event_type VARCHAR(50) NOT NULL,
    ip_address INET,
    created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Indexes
CREATE UNIQUE INDEX idx_accounts_username ON accounts(username);
CREATE UNIQUE INDEX idx_accounts_email ON accounts(email);
CREATE INDEX idx_sessions_account_id ON sessions(account_id);
CREATE INDEX idx_sessions_token_hash ON sessions(token_hash);
CREATE INDEX idx_security_events_account_id ON account_security_events(account_id);
CREATE INDEX idx_security_events_created_at ON account_security_events(created_at);

-- Trigger for automatic timestamp updates
CREATE OR REPLACE FUNCTION update_accounts_timestamp()
RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at = NOW();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER update_accounts_timestamp_trigger
BEFORE UPDATE ON accounts
FOR EACH ROW EXECUTE FUNCTION update_accounts_timestamp();
```

### Go Module Dependencies
Add to `go.mod`:
```
require github.com/lib/pq v1.12.3
require golang.org/x/crypto v0.62.0
```

### Configuration Environment Variables
- `DB_HOST` - Database host (default: localhost)
- `DB_NAME` - Database name (default: chronicles_etheria)
- `DB_USER` - Database user (default: current user)
- `DB_PASSWORD` - Database password (optional, from pg_hba.conf)
- `PORT` - HTTP server port (default: 8080)
- `ARGON2_MEMORY` - Argon2 memory parameter (default: 65536)
- `ARGON2_TIME` - Argon2 time parameter (default: 3)
- `ARGON2_THREADS` - Argon2 threads (default: 4)

## Testing

### Backend Tests (using go test)

```go
func TestSuccessfulRegistration(t *testing.T) {
    // Setup test database
    // Call POST /api/auth/register
    // Verify account created and response contains account_id
}

func TestDuplicateUsernameRejection(t *testing.T) {
    // Register first account
    // Attempt register with same username
    // Verify 409 Conflict response
}

func TestSuccessfulLogin(t *testing.T) {
    // Register account
    // Call POST /api/auth/login with correct credentials
    // Verify token returned and can be used with /api/auth/me
}

func TestInvalidPasswordRejection(t *testing.T) {
    // Register account
    // Call POST /api/auth/login with wrong password
    // Verify 401 Unauthorized response
}
```

### Godot Tests

**Login Screen Tests:**
1. Login screen scene loads without errors
2. Registration screen scene loads without errors
3. Registration API request works (status code 201)
4. Login API request works (status code 200)
5. Invalid credentials display error message
6. Successful login changes authentication state
7. Logout clears authentication state

### Test Database
- Use a separate test database (e.g., `chronicles_etheria_test`)
- Never run destructive tests against production data
- Clean up test data after each test suite run

## Remaining Limitations

- **Character Creation**: Not implemented (Phase 4+)
- **Character Selection**: Not implemented (Phase 4+)
- **Classes/Skills/Inventory**: Not implemented (Phase 4+)
- **Trading/Guilds/PvP**: Not implemented (Phase 4+)
- **PvP/Castle Siege**: Not implemented (Phase 4+)

## Change History

### Phase 3 - 2026-12-20
- Initial implementation of authentication system
- Database schema created (accounts, sessions, account_security_events tables)
- Go backend implemented with register, login, logout, me endpoints
- Argon2id password hashing integrated
- Godot HTTP client integration framework established
- Documentation created for architecture and testing

### Security Considerations
- All passwords hashed with Argon2id
- Session tokens stored as hashes
- HTTPS-only production configuration
- Input validation on all endpoints
- Generic error messages to prevent information leakage

---
*Documentation generated on 2026-12-20 for Chronicles of Etheria Phase 3*