# CHRONICLES OF ETHERIA — Coding Standards

- **Applies to:** GDScript (Godot 4.8), Go backend, SQL, protocol definitions, documentation
- **Status:** Baseline for all future phases

## 1. General Principles

1. Small, focused modules; no giant scripts or files.
2. Explicit types and explicit errors; no silent failure.
3. Server authority: never trust client-provided outcomes.
4. Composition over inheritance; reusable scenes and components.
5. Dependencies are deliberate and documented; no unapproved libraries.
6. No hardcoded credentials, URLs with secrets, or environment-specific values.
7. Tests accompany behavior.
8. Documentation is part of the definition of done.

## 2. GDScript (Godot 4.8)

### Structure

- One primary class per file; file name matches `class_name` in `snake_case` (e.g. `player_input.gd` → `PlayerInput`).
- Soft guideline: scripts under ~300 lines; split by responsibility when larger.
- Scenes compose nodes; avoid god-nodes that own movement, combat, UI, and networking at once.
- Use `class_name` for reusable types; avoid deep inheritance chains.
- Domain folders mirror `scripts/<domain>/`; shared networking in `scripts/networking/`; server-only code in `scripts/server/`.

### Typing

- Use static types for variables, parameters, and return types.
- Prefer typed arrays/dictionaries where practical (`Array[String]`, `Dictionary[String, int]` in Godot 4.4+ where supported by the project).
- Avoid `Variant` across module boundaries unless unavoidable; validate at boundaries.
- Never use `:=` when the inferred type is ambiguous; annotate explicitly.
- Signals must have typed parameters.

### Client/server boundaries

- Client scripts send intents and render server state.
- Client prediction only for local movement/cosmetics; never for HP, damage, loot, EXP, currency, inventory, or permissions.
- Server scripts validate every intent: ownership, session, state, range, LOS, cooldown, rate, bounds.
- Network payloads are validated field-by-field before use.
- Shared data classes/resources are immutable at runtime where possible.

### Naming and style

- `snake_case` for files, variables, functions, signals.
- `PascalCase` for classes and node names.
- `SCREAMING_SNAKE_CASE` for constants.
- Prefix private members with `_` only where it clarifies intent; use `@export` sparingly.
- Avoid abbreviations except well-known ones (`hp`, `mp`, `exp`, `id`, `ui`).
- Use `await` deliberately; never block the server tick loop.
- No `print()` debugging left in production paths; use a logging helper.
- No comments that restate code; comments explain invariants or non-obvious decisions.

### Autoloads and resources

- Autoloads are minimal and justified (e.g. config, session client, audio). Document each.
- Prefer dependency injection via exported nodes/resources over global singletons.
- Custom `Resource` classes live under `scripts/` or `resources/` with matching domain.

### Testing

- Headless `SceneTree` scripts under `tests/automated/` or domain test folders.
- Test pure helpers directly; test scenes by instantiating and asserting node contracts.
- Keep tests deterministic; avoid real-time waits where possible.

## 3. Go Backend

### Layout

- `cmd/<binary>` for entry points only.
- `internal/<domain>` for private domain packages: auth, sessions, accounts, characters, tickets, inventory, guilds, etc.
- `pkg/` for genuinely reusable packages (e.g. protocol types).
- Each package has one clear responsibility; handlers do not contain SQL; repositories do not contain HTTP logic.

### Style and correctness

- Use `context.Context` on all I/O and request-scoped operations.
- Return errors; wrap with context (`fmt.Errorf("...: %w", err)`); map to API errors at the HTTP boundary.
- Never ignore errors; handle or return.
- Use `pgx` with parameterized queries only; no string-built SQL.
- Use transactions for multi-step mutations; set isolation/locks deliberately.
- Inject clock, ID generator, and RNG for testability.
- Avoid package-level mutable state.
- Use `log/slog` structured logging; never log secrets, tokens, passwords, or raw PII.
- Validate all input explicitly at the HTTP boundary; use domain validation for business rules.
- Use constant-time comparisons for tokens/hashes where applicable.
- Support graceful shutdown and context cancellation.

### Naming

- Exported identifiers documented with Go doc comments.
- Interfaces defined at the consumer, kept small.
- Table-driven tests; `t.Helper()` for helpers; parallelize where safe.

### Security

- Password hashing via Argon2id helper only.
- Tokens generated with `crypto/rand` and stored hashed.
- Authorization checks in the service layer, not only handlers.
- Internal endpoints behind service-auth middleware.
- No secrets in code, tests, logs, or default config.

## 4. SQL and Migrations

- `snake_case`; plural table names; explicit constraints and indexes.
- Every migration has `.up.sql` and `.down.sql`; numbered sequentially.
- No destructive changes without expand/contract.
- Use `timestamptz`; store money as integer minor units.
- Foreign keys and `CHECK` constraints are mandatory for integrity.
- Transactions for multi-row mutations; row locks for contested resources.
- No dynamic SQL; no credentials in migration files.
- Seed files are idempotent and versioned separately from schema migrations.

## 5. Protocol and API Definitions

- Version every message and endpoint.
- Field names `snake_case`; timestamps RFC 3339; IDs prefixed UUIDv7.
- Unknown optional fields ignored; unknown required opcodes rejected.
- Validate sizes, ranges, enums, and numeric bounds.
- Update `docs/network/PROTOCOL.md` / `docs/api/BACKEND_API.md` and contract tests in the same change.
- Never break a contract silently; use version bumps and deprecation windows.

## 6. Security Coding Rules

- Deny by default on every endpoint and action.
- Authenticate, authorize, validate, rate-limit, then execute.
- Never trust client-supplied IDs without ownership checks.
- Never expose internal errors, SQL, stack traces, or tokens in responses.
- No secrets in repository, client binaries, logs, or test fixtures.
- Audit security-relevant events.
- Use parameterized queries everywhere.
- Keep dependencies minimal and scanned.

## 7. Documentation and Phase Hygiene

- Each phase updates relevant docs and writes a test report.
- Design docs describe intended behavior; code comments describe non-obvious implementation.
- Record deviations and open decisions; do not leave hidden traps.
- Stop at phase boundaries and request approval.
