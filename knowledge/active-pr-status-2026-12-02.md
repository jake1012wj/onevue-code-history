# Active PR status reconciliation — 2026-12-02

Point-in-time snapshot refreshed from GitHub PR metadata and main...head comparisons. Refresh before every subsequent action.

## AI Studio navigation consolidation

- Frontend PR #310: current branch head after E2E coverage repair is `678e8a4f02a2e8c9cdd666c301c87286f2963556`; main `d977bf2677a0001c0ceed829c1afa9d32caebda9`; compare `ahead`, 13 ahead / 0 behind. Draft/open; latest metadata must be refreshed before merge.
- This turn restored explicit E2E assertions for the hidden-but-retained `/ai/studio/ollama` row, absence from user navigation, preserved model permission, and Chinese/English AI Asset Library labels. Source update commit: `678e8a4f02a2e8c9cdd666c301c87286f2963556`.
- Backend PR #1117 is CLOSED and NOT MERGED (closed at 2026-12-02T04:00:05Z). Its branch head is `99d56439fdde65becb506af594be5ac145777fa3`; current backend main is `2ac56e9f8fb5c9aeaf975cd8d13b7485f939f94d`; compare says branch is behind by 1, ahead by 0, with no file diff.
- Verified directly on backend main: `onevue-system/src/main/resources/db/migration/V249__ai_studio_navigation_consolidation.sql` exists (blob `129586b83b71e2bc680eee0e3d7b81d701687c2d`) and performs the guarded Ollama hidden update plus AI asset library rename. `FlywayMigrationIT` on main targets V249 and calls `assertAiStudioNavigationMenu`, including visible menu count, hidden Ollama row, retained ADMIN role grant, and renamed asset menu assertions.
- Frontend PR #310 body has been corrected: backend source is integrated on main, while fresh/upgrade PostgreSQL execution evidence remains NOT_RUN. Frontend/backend behavior remains one coordinated acceptance contract.

## AI Dev pagination and scrolling

- Frontend PR #311: current branch head after E2E coverage repair is `a4bd1434d2643ccfedb7dca071a04958c05fe17a`; main `d977bf2677a0001c0ceed829c1afa9d32caebda9`; compare `ahead`, 5 ahead / 0 behind. Draft/open.
- This turn replaced six generic `.p-6` selectors with the shared `.admin-content` viewport assertion, checking actual scroll owner overflow and dimensions. Source update commit: `a4bd1434d2643ccfedb7dca071a04958c05fe17a`.
- Existing AI Dev test covers four populated configuration tables advancing to row 11 and real `.admin-content` scrollTop movement. The added eight-route check now targets the shared viewport instead of an arbitrary inner wrapper.
- Exact-head typecheck/build/ESLint/Playwright remain NOT_RUN in this session. Keep Draft until local evidence exists.

## AI Dev reviewer selector API

- Backend PR #1116 is CLOSED and MERGED at merge commit `2459b703bf0eeff6c4a3a3b8ad9a1d38e331dec4`; current backend main resolves to that same SHA. PR metadata source head is `f6d9bd10945d10634ba06ff7d56efc101c35f9b4`.
- The PR body contains older exact-head notes that do not match current PR metadata. Use the merge commit as the integration reference.
- Compare of backend main against merge commit is identical (0 ahead / 0 behind).
- Local focused JUnit/full Maven and PostgreSQL transactional acceptance remain NOT_RUN. Merged means integrated, not accepted.

## Documentation / Agent rules PR

- Code-history PR #1: current head `e71c75291f2f8a6f58b9597b8965ddf0454ef39d`; main `004cb1c559c2d5a1dbff12f87d423c1be5a1940c`.
- Compare at this snapshot: `diverged`, 48 ahead / 9 behind, merge base `bc0ebe5b37970a69b310e10a7b77937a6856282c`. Draft, open, mergeable=false.
- This turn added `features/ai-dev/workbench-table-pagination-scroll.md`, corrected the TEST_DESIGN reviewer selector integration status (#1116 is merged), refreshed the function catalog, and reconciled AI Studio V249 source presence on backend main. Local acceptance evidence remains NOT_RUN.
- No safe dedicated rebase/update-branch action is exposed by the available GitHub connector tools. Do not synthesize a one-parent merge or force-move the branch as a substitute for real reconciliation.
- Markdown lint/link validation and local documentation acceptance NOT_RUN. Backend parent-level AGENTS and referenced agent-v2 rules still require full reconciliation; stricter existing rules must be preserved.

## Reusable acceptance rule

A merged PR, green remote workflow, historical PASS, or file-presence check is not equivalent to local exact-HEAD acceptance. Distinguish:
- **INTEGRATED**: code is present on target main.
- **CI_PASS**: remote workflow passed on the exact recorded SHA.
- **LOCAL_PASS**: local acceptance runner passed on the exact recorded SHA with raw evidence.
- **NOT_RUN / STALE**: no exact current-head evidence, or evidence belongs to another SHA.

Do not promote a feature to accepted until its required local acceptance suites and paired cross-repository contracts have evidence.


## Source-diff review notes (not runtime verification)

- Frontend #310: the E2E diff removes prior assertions for the /ai/studio/ollama and /ai/studio/assets menu entries and removes the assertions for the renamed AI Asset Library labels. It adds a Modelfile-detail test, but the removed menu/label assertions should be replaced with explicit assertions for the intended hidden Ollama entry, preserved route/permission behavior, and Chinese/English AI Asset Library labels. Current diff alone does not prove these navigation contracts.
- Backend #1117: migration V249 hides the legacy Ollama menu row while retaining its row/role grant, and renames the asset label. FlywayMigrationIT adds direct DB assertions for those outcomes and adjusts visible menu count from 8 to 7. This is source-level test coverage only; fresh-database and upgrade-path Flyway/PostgreSQL suites remain NOT_RUN.
- Frontend #311: the new scroll E2E selects generic .p-6 containers on six routes and checks computed overflow/height. Review whether those selectors identify the actual scroll owner rather than a visible inner wrapper; add a scrollTop/scrollHeight assertion or a deliberate scroll action so the test proves content is scrollable. The pagination assertion is present for the TEST_DESIGN modal table; verify other canonical tables remain covered by existing tests.
- These are review observations from PR patches, not confirmed runtime defects. Do not mark the PRs failed solely from these observations; close the coverage gaps and run exact-HEAD local acceptance.


## 2026-12-02 follow-up — reviewer selector validation tests

- Backend PR #1118 opened Draft at exact HEAD `0db3562c00426f9cceef1ebc928631c314999646`.
- Adds coverage for cross-case duplicate selectors, duplicate persisted testCase IDs, and oversized selector values in `TaskTestDesignService.applyExecutionSelectors`.
- Production code unchanged. Focused JUnit/Maven/PostgreSQL acceptance NOT_RUN.
- Frontend PR #310 exact HEAD `678e8a4f02a2e8c9cdd666c301c87286f2963556`: workflow run #2215 queued at latest observation.
- Frontend PR #311 exact HEAD `a4bd1434d2643ccfedb7dca071a04958c05fe17a`: workflow run #2216 queued at latest observation.
- Queued CI is pending, not PASS. No local acceptance evidence was produced in this session.


## Backend PR #1118 CI update (2026-12-02)

- Exact PR head `0db3562c00426f9cceef1ebc928631c314999646`: backend-ci run #7056 completed SUCCESS.
- Compare against current backend main: diverged, 1 ahead / 1 behind. Main advanced after branch creation; update/rebase branch before considering merge or using CI as current-base evidence.
- CI SUCCESS is exact-head GitHub CI evidence only. Local focused JUnit/Maven/PostgreSQL acceptance remains NOT_RUN.
- PR remains Draft and mergeable=false until the branch is reconciled with main.

## 2026-12-02 live refresh — PR merge and base drift

This section supersedes earlier point-in-time statements above where they conflict.

- Frontend PR #310 is now CLOSED and MERGED at `6af49a4ee449c7ec9f8480e9f5204689755bb666`. The merge integrates AI Studio navigation consolidation. Its post-merge frontend-ci run #2217 is QUEUED at this observation; do not report CI PASS until it completes. Backend V249 migration source is integrated on backend main, but fresh/upgrade Flyway + PostgreSQL execution remains NOT_RUN.
- Frontend PR #311 remains OPEN/DRAFT at `a4bd1434d2643ccfedb7dca071a04958c05fe17a`. Latest compare against current frontend main is DIVERGED, 5 ahead / 14 behind; merge base remains `d977bf2677a0001c0ceed829c1afa9d32caebda9`, while current main is `6af49a4ee449c7ec9f8480e9f5204689755bb666`. Its exact-head frontend-ci run #2216 is SUCCESS, but it is stale-base evidence and does not replace a refreshed branch run. Local typecheck/build/ESLint/Playwright remain NOT_RUN. Rebase/update from current main before further merge consideration.
- Backend PR #1118 remains OPEN/DRAFT at `0db3562c00426f9cceef1ebc928631c314999646`. Latest compare is DIVERGED, 1 ahead / 1 behind; current backend main is `127081064b505cfb0ca0e8c8b794d17c42ca80ba`, merge base `2ac56e9f8fb5c9aeaf975cd8d13b7485f939f94d`. Backend-ci run #7056 is SUCCESS for the exact head only, not updated-base evidence. Local focused JUnit/Maven/PostgreSQL acceptance remains NOT_RUN. Rebase/update before merge consideration.
- Acceptance receipt service audit: `AcceptanceAnalysisReceiptService` has no dedicated service-level or PostgreSQL receipt-lifecycle test in the current `onevue-ai-dev/src/test` tree. V248 defines append-only receipts, uniqueness by tenant/task/design/evidence/evaluator version, composite tenant/task foreign keys, and receipt hash. A dedicated integration test should exercise first insert, identical retry returning the same receipt, changed-input conflict, tenant isolation/not-found, and immutable UPDATE/DELETE/TRUNCATE behavior. Do not create a weak unit test that only exercises private helpers. Runtime acceptance remains NOT_RUN.
- The prior workflow status for PR #310 (#2215) is superseded by the merged PR and post-merge run #2217. Earlier #311/#1118 green workflow claims remain exact-head CI only and are stale relative to current main as noted above.

## Backend PR #1119 — acceptance receipt PostgreSQL invariants (new)

- PR: https://github.com/jake1012wj/onevue-webflux/pull/1119
- Branch `test/ai-dev-acceptance-receipt-postgres-20261202`, exact HEAD `5ce89cbe15d0e2bff3508fe2b72315518dd12c03`, created directly from backend main `127081064b505cfb0ca0e8c8b794d17c42ca80ba` (0 behind at creation).
- Adds `AcceptanceAnalysisReceiptPostgresIT` for V248 unique idempotency key, composite tenant/task foreign-key isolation, and append-only UPDATE/DELETE/TRUNCATE trigger behavior.
- Scope is database invariants only; does not invoke the receipt service and does not establish service retry/conflict/concurrency behavior.
- PR is Draft. No workflow run observed yet; local focused JUnit/Maven/PostgreSQL NOT_RUN.


## Backend PR #1119 lifecycle test expansion — 2026-12-02

- Current PR head: `79cb1821e5efc9b9bea003583a7a1fd1c1043e76`; base backend main `127081064b505cfb0ca0e8c8b794d17c42ca80ba`; compare is 2 ahead / 0 behind.
- Added `AcceptanceAnalysisReceiptServicePostgresIT` alongside the V248 database-invariant suite.
- Service-level scenarios now present in source: same-input retry returns the same receipt ID/digest; changed persisted task plan under the same tenant/task/design/evidence/evaluator key returns CONFLICT without replacing the original; wrong-tenant task lookup returns NOT_FOUND; concurrent identical requests converge on one receipt.
- The test intentionally uses an invalid/unauthenticated report fixture so these cases exercise the service's fail-closed NOT_RUN receipt persistence path. HMAC-valid PASS/FAIL behavior remains covered by verifier/evaluator suites and must also be validated in a dedicated end-to-end receipt acceptance scenario.
- V248 migration is located in `onevue-system/src/main/resources/db/migration/V248__ai_dev_acceptance_analysis_receipts.sql`, not under the `onevue-ai-dev` module. The ITs connect to an already migrated disposable `onevue_it` database.
- CI workflow runs for the new exact HEAD have not yet appeared. Local focused JUnit/Maven/PostgreSQL remains NOT_RUN. PR remains Draft.


## Latest cross-branch refresh — 2026-12-02 12:34 +0800

- Backend PR #1119: HEAD `79cb1821e5efc9b9bea003583a7a1fd1c1043e76`, 2 ahead / 0 behind backend main `127081064b505cfb0ca0e8c8b794d17c42ca80ba`; backend-ci run #7059 is PENDING for this exact SHA. Local Maven/JUnit/PostgreSQL remains NOT_RUN.
- Backend PR #1118: still Draft at `0db3562c00426f9cceef1ebc928631c314999646`; current compare is 1 ahead / 1 behind (merge base `2ac56e9f8fb5c9aeaf975cd8d13b7485f939f94d`, current main `127081064b505cfb0ca0e8c8b794d17c42ca80ba`). Its prior CI success is stale-base evidence; update branch before acceptance/merge.
- Frontend PR #311: still Draft at `a4bd1434d2643ccfedb7dca071a04958c05fe17a`; current compare is 5 ahead / 14 behind (merge base `d977bf2677a0001c0ceed829c1afa9d32caebda9`, current main `6af49a4ee449c7ec9f8480e9f5204689755bb666`). Prior exact-head CI success is stale-base evidence; update branch before acceptance/merge. Local typecheck/build/ESLint/Playwright NOT_RUN.
- Code History PR #1: current head `f483b501044f36f0fed0ca55a06df0648a55cf8c`; main `004cb1c559c2d5a1dbff12f87d423c1be5a1940c`; compare remains diverged, 60 ahead / 9 behind, mergeable=false. No safe rebase operation exposed; preserve branch and do not force-update.
- This refresh supersedes previous #1119 workflow-pending note with run #7059, and confirms the stale-base state for #1118/#311.
