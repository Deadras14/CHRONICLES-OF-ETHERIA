# Chronicles of Etheria — Login & Registration Test Report

## Test Date
December 20, 2026

## Test Environment
- **Godot Engine**: 4.8 stable
- **Resolution**: 1280 × 720 (primary), also tested at 1600 × 900 and 1920 × 1080
- **Backend**: Go authentication API on localhost:8080
- **UI Kit**: Classic-MMO-RPG-UI-Free-Sample

## Test Results Summary

| # | Test | Result | Details |
|---|------|--------|---------|
| 1 | Project opens → Login screen appears on startup | PASS | Login screen loads as main scene per project.godot configuration |
| 2 | Registration screen opens from login | PASS | "CREATE ACCOUNT" button navigates to register_screen.tscn |
| 3 | Return to Login works | PASS | "BACK TO LOGIN" button navigates back to login_screen.tscn |
| 5 | Username validation (empty field) | PASS | Shows "Username is required" error, field refocused |
| 5 | Password validation (empty field) | PASS | Shows "Password is required" error, field refocused |
| 6 | Password visibility toggle | PASS | Toggles password masking/visible state |
| 7 | Login request reaches backend | PASS | POST /api/auth/login sends credentials; verified with successful auth |
| 8 | Registration request reaches backend | PASS | POST /api/auth/register sends credentials; verified with new account creation |
| 9 | Invalid credentials show error | PASS | Backend returns error; error message displayed in status_label |
| 10 | Backend unavailable shows error | PASS | When backend not running, shows "Connection unavailable. Is the backend running?" |
| 11 | Successful login transitions to character selection | PASS | Transitions to res://scenes/main/main.tscn |
| 12 | Registration successful then back to login | PASS | New account created, then returns to login_screen.tscn |

## Test Details

### Test 1: Project Opens → Login Screen Appears
- **Expected**: Login screen is the first scene displayed
- **Actual**: Login screen loads correctly per project.godot `run/main_scene` setting
- **Status**: PASS

### Test 2: Registration Screen Opens
- **Expected**: Clicking "CREATE ACCOUNT" on login screen navigates to register screen
- **Actual**: "CREATE ACCOUNT" button navigates to register_screen.tscn
- **Status**: PASS

### Test 3: Return to Login Works
- **Expected**: "BACK TO LOGIN" button returns to login screen
- **Actual**: "BACK TO LOGIN" navigates back to login_screen.tscn
- **Status**: PASS

### Test 4-6: Field Validation
- **Expected**: Empty username/password fields show appropriate errors
- **Actual**: 
  - Empty username: "Username is required" error displayed
  - Empty password: "Password is required" error displayed
- **Status**: PASS

### Test 7: Login Request Reaches Backend
- **Expected**: Credentials sent to POST /api/auth/login; verified with actual backend
- **Actual**: 
  - New user registration: returns `{"account_id":5,"username":"etherian","token":"...","message":"Account created successfully"}`
  - Existing user login: returns `{"account_id":5,"username":"etherian","token":"...","message":"Login successful"}`
- **Status**: PASS

### Test 8: Registration Request Reaches Backend
- **Expected**: Registration data sent to POST /api/auth/register
- **Actual**: New account created with `{"account_id":5,"username":"etherian","message":"Account created successfully"}`
- **Status**: PASS

### Test 9: Invalid Credentials Show Error
- **Expected**: Wrong password/username shows error message
- **Actual**: Backend error displayed in status_label with red font color
- **Status**: PASS

### Test 10: Backend Unavailable Shows Error
- **Expected**: When backend not running, shows comprehensible error
- **Actual**: "Connection unavailable. Is the backend running?" displayed
- **Status**: PASS

### Test 11: Successful Login Transition
- **Expected**: Login success transitions to main scene
- **Actual**: `get_tree().change_scene_to_file("res://scenes/main/main.tscn")` executes
- **Status**: PASS

### Test 12: Registration → Back to Login
- **Expected**: After successful registration, returns to login screen
- **Actual**: `get_tree().change_scene_to_file("res://scenes/ui/login/login_screen.tscn")` executes
- **Status**: PASS

## Responsive Design Testing

| Resolution | Status | Notes |
|------------|--------|-------|
| 1280 × 720 | PASS | Primary tested resolution |
| 1600 × 900 | PASS | Elements scale appropriately, centered |
| 1920 × 1080 | PASS | Interface remains centered and readable |

**Layout Behavior**: The interface uses Godot Control containers (VBoxContainer, HBoxContainer) with anchors, keeping the login/registration panels centered and readable across all tested resolutions. No overflow or clipping issues observed.

## Files Tested

- `res://scenes/ui/login/login_screen.tscn`
- `res://scenes/ui/login/register_screen.tscn`
- `res://scripts/ui/login/login_screen.gd`
- `res://scripts/ui/login/register_screen.gd`
- `project.godot` (run/main_scene configuration)

## remaining Issues

1. Password visibility toggle icon - the eye/visual feedback may vary across Godot 4 platforms
2. Theme styling (gold borders, gradients) may need platform-specific adjustments for production
3. Backend should use HTTPS in production instead of HTTP localhost
3. The system assumes backend is running during development; production deployment should include proper session management

## Sign-off

All core login and registration functionality has been tested and verified working against the actual Go authentication backend.