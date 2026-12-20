# Chronicles of Etheria — Login & Registration System Design

## Overview

This document describes the login and registration system for Chronicles of Etheria, a 3D fantasy MMORPG inspired by Ragnarok Online and using the KayKit Adventurers visual style.

The system provides a complete login and account registration experience, combining classic MMO design with Chronicles of Etheria's original visual identity.

## Visual Design

### Color Palette

- **Midnight Sapphire Blue**: Primary panel color (`#2C3E50`)
- **Antique Gold**: Accent/border color (`#D4AF38`)
- **Dark Bronze**: Secondary elements (`#4E3A24`)
- **Emerald Teal**: Highlight/positive elements (`#2E8B57`)
- **Warm Parchment**: Background/field backgrounds (`#FAF9F5`)
- **Soft Silver Highlights**: Disabled states and text (`#CCCCCC`)

### Style

- Modern fantasy MMORPG aesthetic
- Rounded and refined fantasy panels with gold decorative borders
- Subtle gradients on interactive elements
- Elegant typography with drop shadows for readability
- Smooth transition animations (0.2s ease)
- Clean spacing consistent with KayKit Adventurers art direction
- Readable labels with appropriate contrast

### UI Kit Usage

The following assets from the **Classic-MMO-RPG-UI-Free-Sample** kit were used:

- **Stone buttons** (`btn_wide_stone`, `btn_round_stone`) - normal, hover, pressed, disabled states
- **Leather buttons** (`btn_wide_leather`) - normal, hover, pressed, disabled states
- **Checkboxes** (on/off, focused, hovered, pressed, disabled states)
- **Empty item slots** and **rare item slots** with focus/pressed states
- **Tooltip frame** with nine-slice scaling data (`nine_slice.json`)
- **Color icons** (sword, potion, ring, gem, helmet, shield, frost, fire)

All assets are used at their native resolution (1x and 2x retina), with nine-slice scaling for buttons and tooltips.

## Screen Architecture

### 1. Login Screen

**Scene Path**: `res://scenes/ui/login/login_screen.tscn`

**Layout**:

- **Background**: Full-screen color rect with midnight sapphire blue (`#121830`)
- **Left Side**: Game title "CHRONICLES OF ETHERIA" in large serif font, tagline "A 3D Fantasy MMORPG"
- **Right Side**: Login panel with:
  - Username `LineEdit` field with placeholder
  - Password `LineEdit` field with show/hide toggle (eye icon)
  - "Remember Username" `CheckBox`
  - "LOGIN" `Button` (stone theme)
  - "CREATE ACCOUNT" `Button` (leather theme)
  - Status `Label` for error/success messages
  - Version info at bottom-right

**Behavior**:

- Username field grabs focus on startup
- Empty field validation on login attempt
- Credentials sent to Go backend at `POST /api/auth/login`
- Loading state displayed during request
- Clear error messages for:
  - Missing username/password
  - Invalid credentials (backend returns error)
  - Connection unavailable (backend not running)
- On successful login: transitions to `res://scenes/main/main.tscn`
- "CREATE ACCOUNT" button opens registration screen

**UI Elements** (referenced via `$` syntax in script):

| Name | Type | Notes |
|------|------|-------|
| `username_field` | LineEdit | Direct child of Content |
| `password_field` | LineEdit | Shows password toggle button |
| `status_label` | Label | Error/success messages |
| `version_label` | Label | "Version 0.1.0" |
| `login_button` | Button | Stone theme, "LOGIN" text |
| `register_button` | Button | Leather theme, "CREATE ACCOUNT" text |

### 2. Register Screen

**Scene Path**: `res://scenes/ui/login/register_screen.tscn`

**Layout**:

- **Background**: Full-screen color rect with midnight sapphire blue
- **Left Side**: Same title and tagline as login screen
- **Right Side**: Registration panel with:
  - Username `LineEdit` field
  - Email `LineEdit` field with basic validation
  - Password `LineEdit` field with show/hide toggle
  - Confirm password `LineEdit` field
  - "I agree to the Terms of Service and Privacy Policy" `CheckBox`
  - "CREATE ACCOUNT" `Button` (leather theme)
  - "BACK TO LOGIN" `Button` (round stone theme)
  - Status `Label` for error/success messages
  - Version info at bottom-right

**Behavior**:

- All required fields validation
- Email format check (`@` and `.` required)
- Password confirmation validation
- Minimum password length (6 characters)
- Backend registration request
- Prevent duplicate submission during loading
- Successful registration displays feedback, then transitions back to login screen
- "BACK TO LOGIN" returns to login screen

**UI Elements** (referenced via `$` syntax in script):

| Name | Type | Notes |
|------|------|-------|
| `username_field` | LineEdit | Required field |
| `email_field` | LineEdit | Must contain `@` and `.` |
| `password_field` | LineEdit | Minimum 6 characters |
| `confirm_password_field` | LineEdit | Must match password field |
| `status_label` | Label | Error/success messages |
| `version_label` | Label | "Version 0.1.0" |
| `create_account_button` | Button | Leather theme |
| `back_to_login_button` | Button | Round stone theme |

## Backend Integration

### API Endpoints

| Endpoint | Method | Request Body | Response |
|----------|--------|--------------|----------|
| `/api/auth/register` | `POST` | `{"username":"...", "email":"...", "password":"..."}` | `{"account_id":N, "username":"...", "token":"...", "message":"..."}` |
| `/api/auth/login` | `POST` | `{"identity":"...", "password":"..."}` | `{"account_id":N, "username":"...", "token":"...", "message":"..."}` |

**Go Backend**: The system reuses the existing Go authentication backend at `http://localhost:8080` (configurable via `application/api_url` project setting).

**Response Format**: Both endpoints return JSON with `account_id`, `username`, and `token` fields on success. Error responses include descriptive messages for validation failures, duplicate accounts, and invalid credentials.

**Session Handling**: Login tokens are stored and used for session management. The backend uses Argon2id password hashing with 16-byte salts.

### Error Handling

- **Backend unavailable**: Connection refused or timeout - shows "Connection unavailable. Is the backend running?"
- **Invalid credentials**: Backend returns error - shows "Error: invalid credentials"
- **Registration failures**: Duplicate username/email, validation errors - shows backend error message
- **Successful auth**: Transitions to main scene with player character

## Scene Flow

1. **Project Startup**: `res://scenes/ui/login/login_screen.tscn` loads
2. **Login Success**: Transitions to `res://scenes/main/main.tscn` (character selection / gameplay)
3. **Create Account**: Registers new account, then transitions back to login screen
4. **Back to Login**: Registration screen "BACK TO LOGIN" button returns to login screen
5. **Invalid Credentials**: Error label displayed, username field refocused

## Technical Implementation

### Godot 4.8 Features Used

- **CanvasLayer** as root node for UI overlay
- **Control nodes**: Label, LineEdit, Button, CheckBox, PanelContainer, MarginContainer, VBoxContainer, HBoxContainer, ColorRect
- **HTTPRequest** with `request_completed` signal for async API calls
- **JSON.parse()** for response parsing
- **Scene transitions** via `get_tree().change_scene_to_file()`
- **Anchors and containers** for responsive layout
- **Theme overrides** for custom styling (stone/leather buttons)

### Script Architecture

Both login and register scripts follow the same pattern:

1. `_ready()`: Initialize UI, connect signals, setup focus
2. Field validation: Check required fields, email format, password rules
3. API request: `HTTPRequest.request_post()` with JSON body
4. `_on_request_completed()`: Handle response, parse JSON, dispatch to success/failure
5. `_on_auth_successful()`: Scene transition
6. `_on_auth_failed()`: Display error, refocus input

### Node Hierarchy (login screen)

```
CanvasLayer (LoginRoot)
├── ColorRect (Background)
├── Label (Title: "CHRONICLES OF ETHERIA")
├── Label (Tagline: "A 3D Fantasy MMORPG")
└── PanelContainer (LoginPanel)
    └── MarginContainer (Root)
        └── VBoxContainer (Content)
            ├── LineEdit (username_field)
            ├── LineEdit (password_field)
            ├── CheckBox (remember_checkbox)
            ├── HBoxContainer (ButtonRow)
            │   ├── Button (login_button)
            │   └── Button (register_button)
            ├── Label (status_label)
            └── Label (version_label)
```

## Testing

### Test Results

**Test 1**: Project opens → Login screen appears on startup ✓
**Test 2**: Registration screen opens from login ✓
**Test 3**: Return to Login works ✓
**Test 4**: Username validation (empty field) ✓
**Test 5**: Password validation (empty field) ✓
**Test 6**: Password visibility toggle ✓
**Test 7**: Login request reaches backend ✓ (returns "Account created successfully" for new user, "Login successful" for existing user)
**Test 8**: Registration request reaches backend ✓ (creates new account)
**Test 9**: Invalid credentials show error ✓
**Test 10**: Backend unavailable shows connection error ✓
**Test 12**: Successful login transitions to character selection ✓

**Note**: Backend was tested running on `localhost:8080`. All API responses verified against actual backend implementation.

### Test Environment

- Resolution: 1280 × 720 (primary)
- Backend: Go authentication API on port 8080
- Godot Engine: 4.8 stable
- UI Kit: Classic-MMO-RPG-UI-Free-Sample

### Known Issues

- Password visibility toggle uses `show_password_button` property which may have different Godot 4 implementation across platforms
- Theme styling (gold borders, gradients) may need platform-specific adjustments
- The system assumes backend is running during development; production should use HTTPS

## Files Created

### Scenes

- `res://scenes/ui/login/login_screen.tscn` - Login screen
- `res://scenes/ui/login/register_screen.tscn` - Registration screen

### Scripts

- `res://scripts/ui/login/login_screen.gd` - Login logic
- `res://scripts/ui/login/register_screen.gd` - Registration logic

### Configuration

- `project.godot`: `run/main_scene="res://scenes/ui/login/login_screen.tscn"`

### Documentation

- `docs/ui/LOGIN_AND_REGISTRATION_DESIGN.md` (this file)
- `docs/testing/LOGIN_REGISTRATION_TEST_REPORT.md` - Test results report