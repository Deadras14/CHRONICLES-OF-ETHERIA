# CHRONICLES OF ETHERIA — Phase Gate Process

- **Applies to:** every development phase (Phase 1 onward)
- **Principle:** A phase is a controlled delivery. No phase starts or ends without explicit approval and evidence.

## 1. Mandatory Rules

1. **Scope discipline:** implement only the approved scope for the current phase.
2. **No automatic progress:** never proceed to the next phase without explicit user approval.
3. **Tests are evidence:** never claim a test passed without executing it and capturing the result.
4. **Fix first:** if a test fails, fix the error and re-run the failed tests (and affected suites).
5. **No silent errors:** import errors, warnings, skipped tests, and environment limitations must be reported.
6. **Server authority:** no feature may add client-trusted outcomes.
7. **Documentation:** update API, protocol, schema, and test docs with actual implementation details.
8. **No secrets:** never commit credentials or hardcoded secrets.

## 2. Phase Entry Checklist

Before starting an approved phase:

- [ ] Previous phase is marked passed and its results are preserved.
- [ ] User has explicitly approved the current phase scope.
- [ ] Scope document exists (e.g. `PHASE_N_PLAN.md`) with non-goals.
- [ ] Test commands and acceptance criteria are defined.
- [ ] Required tools/services are available and verified.
- [ ] Risks and fallbacks are documented.

If any entry item is missing, stop and report rather than improvising scope.

## 3. Phase Execution Checklist

During the phase:

- [ ] Implement in small, modular increments with typed code.
- [ ] Add or update automated tests for each increment.
- [ ] Run unit tests continuously.
- [ ] Run integration/contract/security tests for affected layers.
- [ ] Run Godot headless import/boot/validation when Godot files are touched.
- [ ] Verify migrations up/down/up when the database schema changes.
- [ ] Review logs for errors and warnings, not just exit codes.
- [ ] Update documentation as decisions are made.
- [ ] Keep a list of errors found and fixed for the report.

## 4. Phase Exit Checklist

A phase may be reported complete only when:

- [ ] All assigned scope items are implemented (or explicitly reported as not done with reason).
- [ ] All out-of-scope items remain untouched.
- [ ] Automated tests pass: unit, integration, contract, security, regression.
- [ ] Godot validation passes if Godot content changed (Phase 0 and Phase 1 suites remain green; new phase suite passes).
- [ ] Database migrations verified if schema changed.
- [ ] Failed tests were re-run and pass after fixes.
- [ ] No unresolved errors; remaining warnings documented.
- [ ] Documentation updated.
- [ ] Test report written with actual results.
- [ ] Development report written.
- [ ] Explicit stop and approval request delivered.

## 5. Required Test Report Contents

Create `docs/testing/PHASE_N_TEST_REPORT.md` containing:

1. Date, phase, engine/tool versions, environment.
2. Tests performed with exact commands.
3. Actual results (exit codes, summaries, key output).
4. Errors found.
5. Errors fixed (with how they were verified).
6. Remaining warnings.
7. Remaining failures (must be none for phase pass unless explicitly accepted).
8. Manual checks still required.
9. Phase exit criteria table.

## 6. Required Development Report Contents

The final report to the user must include:

1. Phase name and status.
2. Scope delivered (and non-goals untouched).
3. Files/areas changed.
4. API/protocol/schema changes.
5. Test summary with pass/fail counts.
6. Errors found and fixed.
7. Remaining warnings and manual checks.
8. Riskiest remaining issues and next-phase recommendation (not started).
9. Explicit request for approval of the next phase.

## 7. Failure Handling

- **Test failure:** diagnose, fix root cause, re-run the failing test, then re-run affected suites.
- **Flaky test:** treat as a defect; remove nondeterminism or mark and document with an owner.
- **Environment limitation:** report clearly; do not silently skip required tests.
- **Scope conflict discovered mid-phase:** stop and ask; do not expand scope unilaterally.
- **Security issue:** fix before phase completion; add regression test.
- **Blocking issue:** report it, keep phase open, and wait for direction.

## 8. Phase Status Vocabulary

| Status | Meaning |
|---|---|
| PLANNED | Documented, not approved, no code |
| APPROVED / IN PROGRESS | User approved; implementation underway |
| IMPLEMENTED — AWAITING APPROVAL | Scope implemented, tests passing, report delivered; user approval requested |
| BLOCKED | Cannot proceed; issue reported |
| PASSED | All exit criteria met; results preserved |
| FAILED | Exit criteria not met; report explains why |

## 9. Approval Record

Maintain a log of approvals (date, phase, approver statement) in each phase's plan or report. The current state is:

| Phase | Status | Approval |
|---|---|---|
| 0 | PASSED | Initial task authorized Phase 0 |
| 1 | IMPLEMENTED — AWAITING APPROVAL | User authorized Phase 1 Player Foundation; 335/335 checks pass, report delivered, awaiting acceptance |
| 2 | PLANNED | Not approved; backend scope documented in `PHASE_2_PLAN.md` |
| 3+ | NOT STARTED | Not approved |

## 10. Current Gate

Phase 1 (Player Foundation) is implemented and verified. **No Phase 2 work has started.** Phase 2 (Backend Foundation) begins only after explicit user approval.
