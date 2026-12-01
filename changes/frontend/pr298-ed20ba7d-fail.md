# Frontend PR #298 — exact-HEAD proposal race acceptance failure

- Repository: `jake1012wj/onevue-admin`
- PR: #298, open
- Exact HEAD: `ed20ba7d8d8312f49b455a43f62ecf8ac17c39be`
- Local Runner status: FAIL, 2/3 checks.
- Passed: `npm run build` (exit 0), `npx tsc --noEmit` (exit 0).
- Failed: `npx playwright test e2e/ai-dev-proposal-request-race.spec.ts` (exit 1, approximately 300.6 seconds).
- Evidence result: Ops `docs/acceptance/evidence/20261201-jake1012wj-onevue-admin-fix-ai-dev-proposal-race-mainline-v2-20261201-ed20ba7d8d83-030024011789/result.json`.
- Evidence commands: Ops `.../commands.log`.
- Missing artifact: referenced `logs/proposal-race-e2e.log` is not present in the committed Ops tree; the failure's test title, stack, browser console and trace cannot be verified from the checked-in artifacts.
- Diagnosis: NOT ESTABLISHED. Do not claim a specific test locator or application bug without raw failure output.
- Required next action: rerun exact SHA, capture Playwright list + per-test output, retain-on-failure trace, browser console and failed network requests; store raw stdout/stderr and trace paths under the evidence directory. Then repair all confirmed failures together.
- PR body updated with this failure and evidence gap. No fix or PASS is claimed.


## Latest exact HEAD refresh

- Current HEAD: `1a3388f3accb5d3ae6b251108d66a2d3955b991c`.
- Previous tracked HEAD: `ed20ba7d8d8312f49b455a43f62ecf8ac17c39be`; history diverged, so old evidence is stale.
- Latest test commit widens route interceptors for approval-grant/audit URLs with query parameters and uses whitespace-tolerant Chinese confirmation locators.
- 14 Playwright cases. Exact-SHA batch run, logs and traces NOT_RUN; status remains FAIL pending fresh evidence.


## Exact-SHA acceptance state correction for Frontend #298

Current PR HEAD is `1a3388f3accb5d3ae6b251108d66a2d3955b991c`. The previously documented ~300.6-second Playwright failures belong to older HEAD `ed20ba7d...` and are stale. No current-HEAD runtime evidence exists; therefore #298 current status is **NOT_RUN**, not FAIL. Historical failure remains recorded only as prior-commit context. Ops acceptance table and both PR descriptions were corrected to reflect the exact-SHA state model.


## Same-project session switch planning race — 2026-12-01

- Static review found plan-generation requests were invalidated on project switches but not on session switches within the same project.
- A delayed response for a task in Session One could therefore still open a plan preview after the user selected Session Two.
- The task-session selector now invalidates the planning request generation synchronously before updating the selected session.
- Added a 15th E2E case: hold Session One's plan response, switch to Session Two, release the old response, and assert the stale preview/content never appears.
- Current branch HEAD: `823cb94c62adfe8f370bb90152491a2edeeb2d5f`. All 15 cases remain NOT_RUN until exact-SHA local Runner execution.


Final exact-SHA synchronization: Frontend #298 current HEAD `b86d3511b58a8d2b49e5f5db567d9e98697c8d67` (15 E2E cases; NOT_RUN), Ops PR #60 current HEAD `3cc180cd4bf4271271e102d5447093c4a5c7d67c`. The final #298 commit after test/code changes only updates its repair documentation; Ops manifest, unit assertion and report all point to `b86d3511b58a8d2b49e5f5db567d9e98697c8d67`. No runtime test result is claimed.
