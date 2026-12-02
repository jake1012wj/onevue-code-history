# AI Dev acceptance lifecycle — consolidated code history

Stable feature keys:
- `ai-dev.acceptance.requirement-catalog`
- `ai-dev.test-design.review-lifecycle`
- `ai-dev.acceptance.analysis-orchestration` (next implementation slice)

This file is the canonical feature-level history. PR-specific notes link here; they must not fork duplicate acceptance conclusions.

## 1. Requirement catalog and TEST_DESIGN coverage

**Feature key:** `ai-dev.acceptance.requirement-catalog`

- Repository: `jake1012wj/onevue-webflux`
- PR: #1107
- Merge commit / main baseline: `6eae1b78b80d7199e0c605bbbab5395a0250fb96`
- State: MERGED.
- Implementation: extracts requirements only from persisted READY plan JSON; stable requirement key `<planStepId>#AC-<ordinal>`; hashes exact persisted JSON bytes; strict duplicate-field/trailing-token JSON parsing; bounded step/criterion sizes; preserves original criterion text; TEST_DESIGN coverage counts only ACCEPTED design bound to exact plan digest.
- Safety boundary: design coverage is metadata only. It is not Runner execution evidence and cannot produce acceptance PASS.
- Product files: `AcceptanceRequirementCatalog.java`, `AcceptanceDesignCoverageResolver.java`, corresponding focused tests.
- Verification: PR was merged. In this session, GitHub repository source/merge state was inspected. No local Maven/JUnit/PostgreSQL/Flyway run was performed here. Do not infer a new local PASS from merge status.
- Reuse rule: if only unrelated files change and these classes/tests, Jackson behavior, persisted plan schema, and API callers are untouched, reuse historical code review and run targeted suite only when a current exact-SHA verdict is required. If plan schema/JSON contract/coverage semantics change, run focused tests + full AI Dev module + migration/API integration as affected.

## 2. TEST_DESIGN human review lifecycle

**Feature key:** `ai-dev.test-design.review-lifecycle`

- Repository: `jake1012wj/onevue-webflux`
- PR: #1106, branch `feat/ai-dev-test-design-review-lifecycle-refresh-ced93d9`
- Final PR HEAD: `1b5345ea3ba2495deb656d4bfd0d2f85e72b592e`
- Base: `6eae1b78b80d7199e0c605bbbab5395a0250fb96`
- Merge commit / new main: `68c5b5745369998e435baf094c4de8bf35b558ff`
- State: MERGED at 2026-12-02T00:08:53Z. PR merge occurred after the earlier refresh at head `4dc187e...`; do not use that intermediate head as final PR HEAD.
- Compare of merge commit to pre-merge main: 6 commits ahead / 0 behind; 5 product files: TaskController, DTO, service, lifecycle contract test, V247 migration.
- Contract: only READY task with persisted immutable plan; decision bound to exact plan SHA; authenticated reviewer identity/time; ACCEPTED/REJECTED; idempotent same decision; reject conflicting decision / second accepted design; serialize competing review through task row lock.
- Exact final-head workflow run: `46776297049`, pending at latest observation. Earlier run `46775165071` belongs to superseded head and is stale. Pending is not PASS.
- Local Maven/JUnit/PostgreSQL/Flyway: NOT_RUN.
- Migration risk: V247 adds nullable `reviewed_by`/`reviewed_at`, then CHECK requires both for all existing TEST_DESIGN rows whose status is ACCEPTED or REJECTED. If legacy rows exist with those statuses and null audit fields, migration may fail. No legacy distribution query or Flyway preflight was executed in this session; record this as an unresolved post-merge migration verification risk, not as a confirmed failure. Do not fabricate historical reviewer identity/timestamp.
- Required post-merge verification: exact merged-main focused lifecycle tests; full AI Dev module tests; Flyway on empty schema and representative legacy pending/accepted/rejected rows; authenticated tenant isolation; stale plan, idempotency, conflicting decision and concurrent acceptance.
- Reuse rule: current merge does not imply local acceptance. Existing CI pending cannot be reused as PASS. Future unrelated code changes may reuse these feature facts, but any change to lifecycle service/controller/schema/authz/concurrency requires TARGETED or FULL checks as applicable.

## 3. ACCEPTANCE_ANALYSIS orchestration — next implementation slice

**Feature key:** `ai-dev.acceptance.analysis-orchestration`

Main already contains V226 evaluator, V227 append-only trusted TEST_EXECUTION evidence ledger, V228 grant lifecycle, V229 exact runtime-snapshot binding, and CODE_REVIEW advisory evidence ledger. Do not duplicate evidence storage, HMAC verification, grant lifecycle, or runner identity validation.

Next design/code slice must:
1. Load immutable READY task plan and requirement catalog digest.
2. Require ACCEPTED TEST_DESIGN whose stored plan digest exactly matches that plan.
3. Bind the applied patch target to the exact proposal/attempt SHA; reject ambiguous or multiple targets.
4. Load only persisted trusted Runner evidence bound to task, tenant, runtime snapshot, grant, and target SHA.
5. Define deterministic mapping from test case IDs / execution report identifiers to requirement keys. Existing task-level execution evidence alone cannot prove criterion-level coverage.
6. Produce PASS/FAIL/NOT_RUN per requirement and overall, with missing evidence NOT_RUN, verified failure FAIL, stale/mismatched evidence NOT_RUN.
7. Persist an immutable, idempotent receipt bound to tenant/task/plan digest/design ID/patch attempt/target SHA/evidence IDs and evaluator version.
8. Keep CODE_REVIEW verdict advisory; it cannot substitute for Runner evidence.

Before coding, inspect existing receipt/attempt/event entities and database constraints to avoid duplicating the existing ledger. Implement mapping contract and receipt storage as one cohesive vertical slice with focused unit, PostgreSQL migration, tenant isolation, idempotency, stale SHA and concurrency tests.

## 4. Repeated acceptance policy

Use `feature_key + suite_key`, not PR number or conversation, as the history identity. Each exact run still records full SHA/base, command, runner, timestamps, exit code, case counts, raw logs and evidence path.

- `REUSE`: suite dependency graph and environment are unchanged; cite previous result as historical evidence, never current-SHA PASS.
- `TARGETED`: changed implementation/contract affects a known subset; run focused reproducer and affected regression suites.
- `FULL`: data model, API/authz, concurrency, migrations, shared runtime, or cross-layer behavior changes, or unresolved FAIL exists.

Retain every distinct FAIL and root-cause resolution. Do not rerun a stable PASS suite without an identified dependency change or explicit exact-SHA acceptance requirement. After second same failure, escalate root-cause analysis instead of retrying unchanged commands.


### V247 migration compatibility — evidence-based correction (2026-12-02)

Earlier note described the migration risk too strongly. Inspection of V223/V225 and the mainline `TaskTestDesignService` confirms:
- V223 initially allowed only `REQUIREMENT_ANALYSIS`; V225 added `TEST_DESIGN`.
- The pre-V247 application writer inserts new TEST_DESIGN rows with status `PENDING_REVIEW`.
- The ACCEPTED/REJECTED update path is the human review lifecycle introduced by PR #1106 itself.
- The V247 CHECK explicitly exempts all non-TEST_DESIGN rows, including historical REQUIREMENT_ANALYSIS ACCEPTED/REJECTED rows.

Therefore, under the normal pre-#1106 application write path, existing TEST_DESIGN rows should be PENDING_REVIEW and satisfy the new constraint. This is not a confirmed migration failure. Residual risk is limited to out-of-band/manual writes or other historical writers not found in the inspected mainline source. A representative legacy DB Flyway run is still required before claiming migration acceptance; no DB query was run in this session.


## 5. Explicit criterion-to-test-case mapping (PR #1108)

**Feature key:** `ai-dev.acceptance.requirement-testcase-mapping`

- Repository: `jake1012wj/onevue-webflux`
- PR: #1108, Draft, open.
- Branch: `feat/ai-dev-explicit-acceptance-requirement-mapping`
- Latest exact HEAD: `4e0d04757dc53414ed72f1a3f6b62ab61b699a1d` (two-parent baseline refresh onto main `453fcad93e0c2701c38bdc448ece1cb0c60c3479`; prior code head `8cac8bce...` retained as first parent)
- Base: `453fcad93e0c2701c38bdc448ece1cb0c60c3479`; compare 10 ahead / 0 behind; 4 product files (baseline merge contributes no product delta).
- Change: TEST_DESIGN output must include `requirementKeys` per test case. Parser validates every key against the exact persisted plan catalog, verifies key's step is in that case's `planStepIds`, rejects duplicates/foreign keys, and requires every criterion to be linked. Resolver returns exact testCaseIds per requirement.
- Legacy behavior: previously accepted designs with only planStepIds return `LEGACY_MAPPING_UNAVAILABLE`, not complete criterion-level coverage.
- CI for exact HEAD: run `46777961952` queued at last poll; check runs queued. Local focused JUnit/full Maven NOT_RUN.
- This only establishes design traceability. Existing trusted Runner report stores task-level status/testsRun but no per-test-case outcomes; criterion-level execution PASS remains impossible until signed Runner protocol carries case-level results.


### PR #1106 CI final state correction

- Workflow run `46776297049` for final PR HEAD `1b5345ea3ba2495deb656d4bfd0d2f85e72b592e` completed with conclusion `cancelled` after the PR merge. It was not a PASS. Local Maven/JUnit/PostgreSQL/Flyway remain NOT_RUN.

## TEST_EXECUTION signed test-case outcomes v2

**Feature key:** `ai-dev.test-execution.signed-testcase-results-v2`

### Implementation candidates

- Ops: PR #71 [signed per-test Runner outcomes](https://github.com/jake1012wj/onevue-ops/pull/71)
  - Current branch ref observed: `a85427b51afc1269d626bfe719928fbbed818f5f`
  - PR API head last observed: `29c412846361c12e26e122e5cc5468dce4c7ef85` (stale relative to branch ref; do not treat CI against it as current).
  - Three files: Runner, Runner tests, protocol architecture document.
- Backend: PR #1109 [verify signed per-test outcomes](https://github.com/jake1012wj/onevue-webflux/pull/1109)
  - Exact head: `1b48cb8e7df887566d49c5f6e381580077c85959`
  - Verifier requires protocol v2, HMAC domain V2, unique bounded test IDs, PASS/FAIL/SKIPPED statuses, and exact testsRun count; all-skipped or mixed-failure suites cannot be accepted as overall PASS.
  - Java verified envelope exposes immutable per-test outcomes. Python-to-Java HMAC reference vector pinned in JUnit test.
- Both PRs remain Draft and must be paired before enablement.

### Repeated acceptance history / failure aggregation

- Ops exact initial head `1e32e7a3fa9b53cb70c933076052d1b57d7d9d8d`, run `46779622884`: FAIL. 205 tests ran; 3 errors all due to missing `parse_test_case_results` function in Runner (the new tests were committed before the function insertion succeeded).
- Repair added the parser, corrected newline fixtures, and added all-skipped overall-PASS rejection. Latest Ops branch SHA observed: `a85427b51afc1269d626bfe719928fbbed818f5f`.
- Follow-up CI for repaired branch SHA: NOT_YET_OBSERVED. Runs `46780046224` and `46780048480` were cancelled while commits were being pushed; the failed run is historical evidence, not a pass.
- Backend PR #1109 exact-head run `46780014590`: queued at last observation.
- Local Ops py_compile/unittest, Backend focused JUnit/full Maven, Linux bubblewrap, and paired live execution: NOT_RUN.

### Non-negotiable interpretation boundary

The Runner's test identifiers are raw Python unittest IDs, not accepted TEST_DESIGN case IDs. Until an approved, immutable mapping binds each design testCase ID to one exact Runner test ID, ACCEPTANCE_ANALYSIS must not infer criterion-level PASS. SKIPPED is never PASS. Task-level PASS is not a substitute for individual outcomes.

### Reuse rule

For future repeats, use feature key `ai-dev.test-execution.signed-testcase-results-v2`. Re-run only:
1. Runner parser tests when parsing, output format, or test profile changes;
2. Backend verifier tests when schema, HMAC domain, or validation changes;
3. paired Linux execution when either protocol side, sandbox, signer or process transport changes.
Do not rerun unrelated grant lifecycle or TEST_DESIGN coverage tests unless their code/dependencies changed.



### Final acceptance reconciliation — Ops PR #71 and follow-up #72

- Ops PR #71 is **merged** at exact head/merge commit `29c412846361c12e26e122e5cc5468dce4c7ef85`. The Ops main evidence directory confirms local `bash scripts/local-acceptance.sh` exit 0, **205/205 PASS**: `docs/acceptance/evidence/20261202-ops-pr71-29c41284/`. The earlier CI run #46779622884 failure was on superseded head `1e32e7a3...`; it must remain in history but does not describe final #71 acceptance.
- Follow-up Ops PR #72 addresses the additional semantic edge case “all tests skipped but process exit 0”. Exact current head `571d1c3e7a76c9ed06ad9c869a70f33d3ed77dd5`, base `723fb6ee4dcd2ebe644a5b5726c99ae2498e89ed`, Draft. Checks currently pending/in progress; focused local test NOT_RUN.
- Backend PR #1109 current exact head `107d73c9abdd3a746908beda06e0e9eae41f3a7d`, base `28f67171ea85813d03dd497fef2a39912846a969`, Draft; workflow run #46780641673 pending. Local focused JUnit/full Maven NOT_RUN.
- Backend #1108 is confirmed merged: merge commit `b7a78bb774ac5ca5cc4279c835fb6571f3029d23`; latest Backend main `28f67171ea85813d03dd497fef2a39912846a969` is two commits ahead of that merge.
- Ops PR #71 proves the parser and signed per-test outcome baseline; it does not prove the follow-up all-skipped guard or the Backend verifier. Keep #72 and #1109 separate and Draft until their own exact-head acceptance.



### Ops PR #72 exact-head CI acceptance

- Exact head: `571d1c3e7a76c9ed06ad9c869a70f33d3ed77dd5`; base main: `723fb6ee4dcd2ebe644a5b5726c99ae2498e89ed`.
- GitHub Actions run `46780787909`: all three jobs PASS — Python unit tests, Python compile, JSON schema validation. Unit log: **208 tests / OK**; new all-skipped, mixed PASS+SKIPPED, and any-FAIL status tests all PASS.
- Local focused Ops acceptance: NOT_RUN. Linux bubblewrap paired Backend acceptance: NOT_RUN. PR remains Draft pending exact local evidence and Backend verifier pairing.



### Trusted unittest TestResult harness + explicit TEST_DESIGN selector mapping (in progress)

- Ops PR #73: https://github.com/jake1012wj/onevue-ops/pull/73, current exact head `77020d7e54eb332155d98db53659446e0fbc4e03`. Replaces parsing human-readable unittest stdout with a trusted in-sandbox `unittest.TextTestResult` harness that serializes `test.id()` + PASS/FAIL/SKIPPED to a dedicated bound result file after execution. Stdout is diagnostics only; test-printed forged lines are not evidence. Harness is read-only mounted; result and harness files are uniquely named in workspace and removed in finally. CI run #46781859705 failed on superseded head `8f2edd9e...` due missing `sys` import in the new host-side test (204 tests, 1 error); fixed import and hardened bwrap mountpoints. Latest exact-head run #46782405106 is in progress. Local Ops unit tests/py_compile and real bwrap acceptance NOT_RUN.
- Backend PR #1110: https://github.com/jake1012wj/onevue-webflux/pull/1110, exact head `57f0a935775401d7b6c62fffe479b590ef6289b6`, Draft. Adds exact Python unittest `executionSelectors` to TEST_DESIGN; empty means design-only/not execution-ready, selectors are unique and validated, accepted requirement coverage now projects selectors to TC IDs. Exact-head CI #46782277797 queued at last observation; focused JUnit/full Maven NOT_RUN.
- Backend PR #1109 signed protocol-v2 verifier remains Draft, exact head `107d73c9abdd3a746908beda06e0e9eae41f3a7d`; workflow #46780641673 still pending at last observation; local Maven NOT_RUN.
- The accepted design -> selector -> signed Runner testId chain is now being built explicitly. Criterion-level PASS remains prohibited until all links are present and the signed report matches exact accepted selectors.



### Latest exact-head reconciliation

- Ops PR #73 current head `fb6839c473b3b3b6cc96eb2a47a7a2bf7587f7ea`; workflow run `46782756720`: Python unit tests **204/204 PASS**, Python compile PASS, JSON schema PASS. Previous exact-head failures #46781859705 (missing `sys` import), #46782405106 (fixture escaped newlines), #46782593769 (same fixture bug exposed by diagnostics) are superseded and retained as historical failure records. Local acceptance and actual bubblewrap integration remain NOT_RUN.
- Backend PR #1110 latest head `cecf05274f052c1e74d877130a9243dcb08861b4`; exact-head workflow `46782817643` pending. Older run #46782277797 is stale to previous head `57f0a935...`. Focused JUnit/full Maven NOT_RUN.
- Backend PR #1109 head `107d73c9abdd3a746908beda06e0e9eae41f3a7d`; run #46780641673 remains pending. Local JUnit/full Maven NOT_RUN.



### Runner / TEST_DESIGN / criterion evaluator closeout update

- Backend PR #1109 is **merged** at `2bab5672e73a3e81a41282549645aed0cf09596c`; latest Backend main `28911150b566580897327e4839b8864cabaeb0d2`. This integrates signed protocol-v2 verifier and immutable per-case results. It is code integration only; local focused JUnit/full Maven and paired live Runner acceptance remain NOT_RUN.
- Ops PR #73: code SHA `bba88d720987eee6686f3880c5b3160df184d665` has local acceptance PASS (208/208, `bash scripts/local-acceptance.sh`, exit 0) and exact-SHA CI run `46783552470` PASS (208 tests, Python compile, schema validation). Current PR head `a393ef8b9abf1acc70e5d215dc3c4e845c018313` is a docs-only child; compare shows only the three acceptance evidence files changed after tested code SHA. Real Linux bubblewrap with registered workspace remains NOT_RUN. PR stays Draft pending paired runtime.
- Backend PR #1110 selector mapping refreshed with a true two-parent merge commit `206b6494b2f2f432789f0f3365df6726165e2345`; base main `28911150b566580897327e4839b8864cabaeb0d2`, 8 ahead / 0 behind, current exact head. Its new workflow #46783465117 pending; older #46782817643/#46782277797 are stale or cancelled. Local JUnit/full Maven NOT_RUN.
- Backend PR #1111 deterministic criterion-level Runner result evaluator: exact head `73524f3166cd0aae2430b0d4f626c274611a204c`, workflow #46783324208 queued. It requires every accepted selector to match one signed PASS; FAIL maps only from an explicit mapped FAIL; SKIPPED, missing/duplicate IDs, stale SHA and incomplete mapping remain NOT_RUN. Focused JUnit/full Maven NOT_RUN.
- Criterion-level acceptance chain now has separate implementations for TEST_DESIGN selector mapping (#1110), signed Runner report verification (#1109), and pure deterministic criterion evaluation (#1111). Production persistence/orchestration of ACCEPTANCE_ANALYSIS Receipt is still outstanding; do not claim end-to-end acceptance complete.



### User closure of Ops PR #73 — preserve state, do not reopen

- Ops PR #73 was closed by repository owner `jake1012wj` at `2026-12-02T00:59:39Z`, without merge. It remains closed; do not reopen or create a replacement PR unless explicitly requested.
- Candidate code head `bba88d720987eee6686f3880c5b3160df184d665` had local acceptance PASS 208/208 (`bash scripts/local-acceptance.sh`, exit 0) and CI run `46783552470` PASS (208 tests, Python compile, JSON schema). Current closed PR head `a393ef8b9abf1acc70e5d215dc3c4e845c018313` differs from tested code SHA only by three acceptance evidence files.
- These results apply only to the closed candidate, not Ops main. Ops main remains at `fe1aee00623d0c1f6303cccbf005b9f598ad197a`; its Runner still uses the pre-existing protocol-v2 stdout parser. Do not claim trusted TestResult capture is merged or active.
- Backend #1109 signed V2 verifier is merged, but paired live Runner protocol acceptance remains NOT_RUN / NOT_ACCEPTED because #73 was closed unmerged. Criterion-level PASS must remain disabled pending a user-approved Runner implementation.



### Reviewer selector workflow + frontend integration candidates

- Backend PR #1110 latest exact head `f3925e4d6845d50cd6c416521c499e8a4c9abcc0`, base `28911150b566580897327e4839b8864cabaeb0d2`, mergeable. In addition to TEST_DESIGN selector schema/resolver, the review API accepts reviewer-supplied `executionSelectors: {TC-ID: [module.Class.test_method]}`, validates known case IDs, format, bounds and global uniqueness, then persists mapping atomically with ACCEPTED status in `analysis_json`. Idempotent review compares semantic JSON; accepted mappings cannot be mutated. Resolver execution readiness requires every linked case to have a selector. Exact-head workflow after latest changes is pending/not yet observed; local focused JUnit/full Maven NOT_RUN.
- Frontend PR #308: https://github.com/jake1012wj/onevue-admin/pull/308, exact head `bb8fa82c834d1a2b9daa44608aeb3861cf6b3ace`, base frontend main `531dc78e6705a449031f2a870346cf33f6ba0e5b`, mergeable. Adds TEST_DESIGN list/generate/review APIs and task-level modal for human TC->unittest selector mapping. Exact-head workflow #46785473247 in progress; TS/ESLint/build/Playwright not yet accepted.
- Backend PR #1111 deterministic criterion evaluator remains Draft at `73524f3166cd0aae2430b0d4f626c274611a204c`; workflow #46783324208 queued at last observation. It requires every accepted selector to have a signed PASS outcome; SKIPPED/missing/duplicate/stale SHA remain NOT_RUN, explicit mapped FAIL yields FAIL. Local JUnit/full Maven NOT_RUN.
- Ops PR #73 remains CLOSED by owner, unmerged; its trusted TestResult harness must not be considered active. Ops main has the older stdout parser. The closed candidate's local 208/208 and CI 208/208 evidence are historical candidate-only.



### Backend TEST_DESIGN selector API integrated into main

- Backend PR #1110 was closed by owner without GitHub merge flag, but its feature head `91c0d4618737acd9f2029a94ce9aacd686b1c923` is the **second parent** of main merge commit `3e7e7699e1aa071b08ada2e1634f5e8521f2e47c` (first parent `28911150b566580897327e4839b8864cabaeb0d2`). Main and branch blobs match for the TEST_DESIGN selector service, resolver, controller, DTO and tests. Thus code is in main despite PR API `merged=false`. No exact-head CI/local acceptance evidence was confirmed; treat code as integrated but not accepted until tests run.
- Backend #1111 evaluator refreshed to current main using real two-parent merge commit `161177090b3941f6fc3ccbc7f56dec65c1e971fb`, current base `3e7e7699e1aa071b08ada2e1634f5e8521f2e47c`. Prior workflow #46783324208 targets superseded head `73524f31...`; exact-head run pending/not yet observed. Local JUnit/full Maven NOT_RUN.
- Frontend #308 now targets a backend API that is present in main. Frontend main `531dc78e6705a449031f2a870346cf33f6ba0e5b`; PR head `44cc2905a445b00e9f1e776b6d708b7bdc000ec9`; workflow #46785708752 pending and prior #46785473247 on superseded head. TypeScript/ESLint/build/Playwright not yet accepted.



### Latest Frontend #308 exact-head acceptance progress

- Exact head `44cc2905a445b00e9f1e776b6d708b7bdc000ec9`, workflow run `46785708752`: TypeScript typecheck PASS, changed-file ESLint PASS, frontend build PASS, authenticated AI Dev Workbench isolation E2E PASS. Authenticated AI Studio/video E2E remains in progress at last poll. Dedicated E2E for the new TEST_DESIGN review modal / selector payload NOT_RUN. PR remains Draft.
- Backend #1111 current exact head `161177090b3941f6fc3ccbc7f56dec65c1e971fb`, base current main `3e7e7699e1aa071b08ada2e1634f5e8521f2e47c`; workflow run #46786063760 pending with no job records at last poll. Focused JUnit/full Maven NOT_RUN.



### Frontend targeted TEST_DESIGN reviewer-flow E2E added

- Frontend PR #308 latest head `ac0712cee3c307f9252f26420a6c02526a99801f`; adds `e2e/ai-dev-test-design-review.spec.ts` and includes it in the authenticated AI Dev CI lane. Test mocks a READY task and exercises generate -> view -> reviewer JSON mapping -> ACCEPTED request, asserting exact TC-to-unittest payload and rendering. Workflow #46786757047 pending at last poll; earlier run #46785708752 at superseded head had typecheck/build/ESLint and AI Dev isolation E2E PASS. Dedicated test not yet accepted until new exact-head run completes.



### TEST_DESIGN E2E execution correction

- Frontend PR #308 added the dedicated Playwright spec to the authenticated AI Dev CI lane. Review found the new spec initially gated on `E2E_AI_DEV_API_FLOW=1`, which the workflow does not set; removed that gate so the test runs whenever E2E credentials are configured. Explicitly typed the fixture's empty selector array to avoid TypeScript `never[]` inference.
- Current frontend exact head `1f20de54210a086ca40eba6bd66be7d6851f2672`; the previous run #46786757047 is still executing on superseded SHA `ac0712cee3c307f9252f26420a6c02526a99801f`. New exact-head run required; no targeted E2E PASS claimed yet.



### Mainline state correction — Ops trusted Runner harness is now active

- PR #73 itself remains closed with GitHub merged=false, but the repository owner subsequently advanced its feature commits directly onto Ops main. Current Ops main 747ccb7c5d87344a49a0480f4e843e0ebd65b820 descends through eec10dad → 233e84e5 → 42da789f → f58a1022 → 0e4a4ba7 → 4ec75bdc → e592df9f → bba88d72; source commits are now in main despite the closed PR record.
- Current Ops main ai_dev_test_runner.py contains unittest_wrapper_source(), runs parse_structured_test_results(result_payload), and does NOT parse unittest "Ran N tests" or "... ok" stdout for evidence. The trusted TestResult harness is therefore active in Ops main. The old parse_test_case_results helper may remain as dead code but is not used by execute().
- Exact code SHA bba88d720987eee6686f3880c5b3160df184d665: local bash scripts/local-acceptance.sh 208/208 PASS (exit 0) and exact-SHA CI #46783552470 208 tests PASS + Python compile + JSON schema PASS. Backend main acceptance summary also records Ops #73 208/208 PASS and main integration at bba88d72. Commits after bba88d72 through current Ops main are docs-only; source/test blobs unchanged.
- Real Linux bubblewrap execution with registered workspace still NOT_RUN; no claim of live end-to-end runner dispatch. This is a remaining runtime gate, not a blocker to unrelated AI Dev development.

### Backend #1111 mainline integration

- Backend PR #1111 is merged at main commit 55411cad538ee3fe8e80d4f4edba9b8194837fb9, whose second parent is feature head 4b1903d8fddb7f6be6e3b531a347fa7149ad3952 and first parent is 460138479e752039c4b2aad9632f3c0b20b5e2bc.
- This integrates the deterministic criterion-level evaluator into Backend main. Workflow run #46787264829 on the merge commit was cancelled; previous #46786063760 targeted superseded feature head and remained pending. No exact local Maven/JUnit or deployment acceptance artifact for #1111 has been confirmed. Record as CODE_INTEGRATED / ACCEPTANCE_NOT_CONFIRMED, not PASS.



### Latest mainline integration reconciliation

- Ops main `747ccb7c5d87344a49a0480f4e843e0ebd65b820` includes the trusted in-sandbox unittest TestResult harness from code SHA `bba88d720987eee6686f3880c5b3160df184d665`, despite PR #73 being closed with merged=false. Current execute() invokes `parse_structured_test_results(result_payload)`; it no longer parses test outcome text from stdout. Local 208/208 + CI #46783552470 208/208 PASS were recorded for bba88d; subsequent main commits are docs-only. Live bubblewrap dispatch against a registered workspace remains NOT_RUN.
- Backend #1111 evaluator is merged to main at `55411cad538ee3fe8e80d4f4edba9b8194837fb9` (parents `460138479e752039c4b2aad9632f3c0b20b5e2bc`, `4b1903d8fddb7f6be6e3b531a347fa7149ad3952`). Exact merge-commit workflow #46787264829 cancelled; no local JUnit/full Maven/deployment evidence found. Status: CODE_INTEGRATED, ACCEPTANCE_NOT_CONFIRMED.
- Frontend #308 TEST_DESIGN review UI is merged to main at `f2d2386c965d60951a5b33b82f49e9b074126733` (parents `531dc78e6705a449031f2a870346cf33f6ba0e5b`, `74ceaa54f127b0889bd5ad7f41d0236b1995b440`). Feature-head CI #46787745159 still in progress; main merge CI #46787779123 queued. Do not claim targeted Playwright acceptance until the new TEST_DESIGN review spec completes successfully on exact head.
- Backend #1110 is locally accepted: exact head `91c0d4618737acd9f2029a94ce9aacd686b1c923`, unit 1729/0 and integration verify exit 0, commands and report in `docs/acceptance/evidence/20261202-backend-pr1110-91c0d461/`; main deploy/health/e2e-react PASS at `3e7e7699`.



### Runner report post-test tampering hardening — Ops PR #74

- PR #74: https://github.com/jake1012wj/onevue-ops/pull/74, exact head `30a9cec9c0481fcc3dc8c7e5e0a997ecba621964`, base Ops main `b3d2c40b86188df27b80a8b42f0944321e1b9754`, Draft. The trusted TestResult harness now flushes/fsyncs structured report, flushes stdout diagnostics, and calls `os._exit` rather than `sys.exit` so test-registered atexit callbacks cannot overwrite the result file after the suite completes. New regression fixture registers a forged atexit write and asserts the signed report remains genuine.
- Exact-head workflow #46788524326 queued at last poll. Local unit/py_compile and real bubblewrap acceptance NOT_RUN.
- This is a security hardening to the trusted harness already present on Ops main; it does not change the signed V2 report schema.



### Ops PR #74 exact-head CI result

- Exact head `30a9cec9c0481fcc3dc8c7e5e0a997ecba621964`, workflow #46788524326: **208/208 Python tests PASS**, Python compile PASS, JSON Schema PASS. The test harness regression includes a project test registering an atexit callback that attempts to overwrite the report; the genuine TestResult payload remains intact because the wrapper fsyncs and exits via os._exit.
- Local Ops acceptance / py_compile and real Linux bubblewrap acceptance remain NOT_RUN. PR #74 remains Draft.
- Frontend #308 mainline merge exact head `74ceaa54f127b0889bd5ad7f41d0236b1995b440`: typecheck/build PASS; authenticated AI Dev and AI Studio/video E2E jobs still queued at last poll. Dedicated TEST_DESIGN E2E is included in the AI Dev job but not yet accepted.



### Frontend #308 final mainline acceptance — PASS

- Merge commit `f2d2386c965d60951a5b33b82f49e9b074126733`; main workflow #46787779123 completed SUCCESS.
- Typecheck/build PASS. Authenticated AI Dev E2E: 20 passed / 2 skipped (includes `e2e/ai-dev-test-design-review.spec.ts` at test 11/22) plus follow-up suite 15 passed / 1 skipped. Authenticated AI Studio/video E2E: 51 passed / 6 skipped. Zero failures.
- Ops evidence: `docs/acceptance/evidence/20261202-frontend-main-test-design-308-f2d2386/`; index `docs/acceptance/RUNNER_ACCEPTANCE_INDEX.md` updated.
- Scope excludes real ComfyUI provider staging/consumption, Backend #1111 full Maven acceptance, and live Runner bubblewrap dispatch.



## Criterion-level Acceptance Receipt implementation (Backend PR #1113)

**Feature key:** `ai-dev.acceptance-analysis.immutable-receipt-v1`

- PR: https://github.com/jake1012wj/onevue-webflux/pull/1113
- Exact HEAD: `d441c62df8a46aaf12412307115b00b5ada47389`
- Base main: `f97f6603be0bc934db46cff503984b93d0fbe9d0`
- Files: V248 immutable receipt migration; gated `AcceptanceAnalysisReceiptService` and controller; resolver completeness hardening; regression test.
- Service reads task plan, selected TEST_DESIGN and selected TEST_EXECUTION evidence within tenant scope. It recomputes plan digest, requires accepted/current design, re-verifies stored HMAC V2 report against server-derived task/project/workspace/target SHA/profile, maps accepted design selectors to signed test IDs, evaluates criterion results, and persists deterministic receipt JSON + SHA-256.
- Idempotency key: tenant/task/design/evidence/evaluator-version. Same digest returns the prior immutable receipt; different payload conflicts. Receipt rows reject UPDATE/DELETE/TRUNCATE.
- Endpoint/service gated by `onevue.ai-dev.acceptance-analysis.enabled=true`; default disabled. No task state transition.
- Additional resolver bug fixed: when a requirement maps to multiple TEST_DESIGN cases, every linked case must have at least one exact selector. Partial mapping remains NOT_RUN; regression test added.
- Exact-head Actions run `46788841340` queued at last poll; unit / security smoke / PostgreSQL integration jobs queued. Local focused JUnit, full Maven, Flyway empty DB, legacy DB and R2DBC receipt idempotency NOT_RUN.
- Keep Draft until exact-head CI and local acceptance pass. Do not enable endpoint before paired Runner/local PostgreSQL acceptance.

## Corrected paired acceptance evidence

- Backend PR #1109 merged at `2bab5672e73a3e81a41282549645aed0cf09596c`, exact feature head `047d0475875f41e33e95bb8fb070a6fa125448bb`. Ops evidence `docs/acceptance/evidence/20261202-backend-pr1109-047d0475/`: `./mvnw test` exit 0, 1726/0; `./mvnw -Pintegration verify -pl "!onevue-fencing"` exit 0; targeted grant IT 124 tests, 0 failures, 0 errors, 1 skipped. Verdict PASS. Prior workflow run cancellation does not override this local evidence.
- Backend PR #1111 merged at `55411cad538ee3fe8e80d4f4edba9b8194837fb9`, exact feature head `4b1903d8fddb7f6be6e3b531a347fa7149ad3952`. Ops evidence `docs/acceptance/evidence/20261202-backend-pr1111-4b1903d8/`: full unit 1735/0, full IT exit 0. Verdict PASS.
- Backend PR #1112 is a duplicate stale-base evaluator PR; keep Draft / superseded, do not merge. The evaluator source from #1111 is already on main.
- Ops PR #73 was closed unmerged, but its trusted `unittest.TextTestResult` harness source is present in Ops main (the diff from PR #73 head to current main changes docs/evidence only, no Runner/test source). PR #73 code SHA `bba88d720987eee6686f3880c5b3160df184d665` local evidence: 208/208 PASS; exact SHA CI 208 PASS. Real Linux bubblewrap against a live registered workspace remains NOT_RUN.



### Ops PR #74 exact refreshed-head CI — PASS

- Refreshed exact head `726bdd4516f1a443e8d5a58bac6d07030f655017`, base Ops main `d701d71b627eb46d9dffe34ad774412309d03eed`, true two-parent merge, 4 ahead / 0 behind.
- Workflow #46789369975 PASS: 208/208 Python tests, Python compile PASS, JSON Schema PASS. Atexit tampering regression remains included.
- Local Ops acceptance and real bubblewrap registered-workspace acceptance remain NOT_RUN; PR #74 stays Draft.



### Ops PR #74 latest refreshed exact-head result — PASS

- Current head `52b68acaeb7d594b9b8db52930b86243be6a39cb`, base Ops main `483467cc967400d2d86ebd89267bda011ef623d2`, 5 ahead / 0 behind after true two-parent baseline refresh.
- Workflow #46789745460 PASS: 208/208 Python unit tests, Python compile PASS, JSON Schema PASS. Atexit report-tampering regression included.
- Local acceptance and live Linux bubblewrap registered-workspace acceptance remain NOT_RUN. PR #74 stays Draft pending these gates.



## PR #1113 follow-up exact-head status
- After the initial source commit `d441c62df8a46aaf12412307115b00b5ada47389`, CI run `46788841340` completed SUCCESS: AI-Dev module 437 tests, 0 failures/errors, 5 skipped; resolver 11/11 and evaluator 13/13; PostgreSQL integration job SUCCESS including `FlywayMigrationIT: 1/1` and BUILD SUCCESS.
- A subsequent authorization hardening changed the receipt POST authority from `ai:dev:task:read` to `ai:dev:task:write`, then the branch was refreshed with a real two-parent merge of latest main `9f6a4c74a10829e4229ade539394c604eb22c661`.
- Current exact PR #1113 head: `19e7c63b8442efd09d6bf05f32a0b48c2ded535a`; base `9f6a4c74a10829e4229ade539394c604eb22c661`; run `46790737066` pending with no job records at last poll. The prior PASS is valid for source SHA `d441c62...`, not a substitute for exact current head acceptance.
- Local focused JUnit/full Maven and local PostgreSQL receipt idempotency tests: NOT_RUN. Keep Draft and feature gate disabled until current-head CI + local acceptance.



## 2026-12-02 — signed TEST_EXECUTION verifier repair and reviewer selector API

### Backend PR #1114 — verifier canonicalization / truncated evidence
- PR: https://github.com/jake1012wj/onevue-webflux/pull/1114
- Current exact head: `73bb25722b7882c3320154b433338d1cd7cd1e1f`; base `bcde1ca57c94334cb9d7278a689bb96657036809`; true two-parent main refresh; Draft.
- Superseded exact-head run `46794494635` failed before source compilation: verifier line 105 contained a literal escaped newline, producing five Java syntax errors. It did not exercise verifier behavior. Fixed source formatting and refreshed branch to latest main; new exact-head run `46797210334` pending.
- Verifier now explicitly uses `ORDER_MAP_ENTRIES_BY_KEYS` for HMAC canonical JSON and rejects overall PASS if `outputTruncated=true`. Regression test covers truncated PASS.
- Earlier Backend PR #1109 final merged head is `047d0475875f41e33e95bb8fb070a6fa125448bb`; merge commit `2bab5672e73a3e81a41282549645aed0cf09596c`. Run `46780641673` tested superseded pre-merge SHA `107d73c9...` and failed; it is stale evidence, not the merged-head acceptance result. Repository-recorded local evidence at final #1109 head remains separate and must not be overwritten by that stale run.

### Backend PR #1116 — Frontend/Backend TEST_DESIGN selector contract
- PR: https://github.com/jake1012wj/onevue-webflux/pull/1116
- Current exact head: `3abcd20feda19d93ba84c7f1f05df9f203d9ae04`; base `bcde1ca57c94334cb9d7278a689bb96657036809`; Draft; exact-head run `46797384801` pending.
- Root cause: Frontend PR #308 is already merged at `f2d2386c965d60951a5b33b82f49e9b074126733` and sends `executionSelectors: Record<TC-ID,string[]>`, but Backend ReviewRequest previously accepted only `decision`. The controller called the three-argument service, silently ignoring the UI's human-reviewed mapping.
- PR #1116 adds the map to ReviewRequest, forwards it through TaskController, persists selectors in `analysis_json` in the same transaction as the review decision, and clears all model-proposed selectors before persisting human input. It rejects unknown TC IDs, malformed/duplicate/global duplicate selectors and bounded-size violations. Empty mappings intentionally leave the design non-execution-ready; the existing receipt service returns NOT_RUN until every case is mapped.
- Added service and controller contract tests. Exact-head CI/local focused JUnit/full Maven/PostgreSQL review acceptance: NOT_RUN/pending.
- Existing V248 `AcceptanceAnalysisReceiptService` and `AcceptanceEvidenceEvaluator.evaluateRunnerTestCases` already provide criterion-level evaluation and immutable idempotent receipt persistence. Do not build a second evaluator. PR #1115 duplicate matcher was closed as superseded by this existing implementation.

### Reuse key
- `ai-dev.test-execution.signed-testcase-results-v2`
- `ai-dev.test-design.reviewer-execution-selector-api-v1`
- Re-run only verifier tests when canonicalization/HMAC/report invariants change; rerun TEST_DESIGN service/controller/receipt/PostgreSQL tests when selector persistence or JSON mapping contract changes. Live Runner bubblewrap remains a separate gate.



## 2026-12-02 — Ops PR #76 ComfyUI workflow-consumption lane
- PR #76 exact head `6578af5dd9c739b472f37708e7c2ac23a3ecb738`, run `46797777110`: Python compile PASS, JSON schema PASS, 215/215 tests PASS.
- Optional API workflow template must explicitly bind `__ONEVUE_INPUT_FILENAME__` to `LoadImage.inputs.image`; script submits to `/prompt`, polls `/history/{prompt_id}`, reads generated output via `/view?type=output` and records output SHA/size.
- Local Ops acceptance and live provider/workflow execution NOT_RUN. No live PASS claimed. Backend issue #982 remains OPEN.



### PR #1116 latest integration coverage
- Current exact head `7eebbae8ce45bdab4907421abf5a167406335c6c`, base main `bcde1ca57c94334cb9d7278a689bb96657036809`; run `46798062649` pending.
- Added `TaskTestDesignReviewPostgresIT` against dedicated `ONEVUE_IT_DB_URL`: atomic selector persistence + review audit, idempotent same mapping retry, conflicting changed mapping, invalid mapping leaves pending row untouched, and absent mapping clears model-generated selectors.
- Local focused JUnit/full Maven/PostgreSQL acceptance NOT_RUN. Draft stays open.



### Ops PR #76 current refreshed-head status
- Current exact head `5933884b67dc2a65deb05e8aa877123c6f5d05d1`, base main `94d2464fdb2c13dd0a39d780bbb8a6a3dc3996e5`, true two-parent merge, 7 ahead / 0 behind.
- Prior exact run `46797777110` passed 215/215 tests, Python compile and JSON Schema on superseded head `6578af5...`. Current head adds server-issued prompt ID handling, prompt UUID validation and generated output image signature validation; fresh CI not yet observed.
- Local Ops acceptance and live ComfyUI workflow execution NOT_RUN. Draft remains.



### Ops PR #76 latest exact-head CI — PASS
- Exact head `5933884b67dc2a65deb05e8aa877123c6f5d05d1`; run `46798258591` SUCCESS: 215/215 Python tests, Python compile PASS, JSON Schema PASS.
- This is now the refreshed branch exact-head CI, superseding prior run `46797777110`. The new run includes server-issued prompt ID and output image signature checks.
- Local Ops acceptance and live ComfyUI upload/workflow execution remain NOT_RUN; PR remains Draft and Backend issue #982 remains OPEN.



### PR #1116 PostgreSQL integration test hardening
- Exact current head `842785c61e6f012ae4108efdf9710b004bc8b603`, base `bcde1ca57c94334cb9d7278a689bb96657036809`; fresh CI not yet observed.
- Integration fixture now hashes PostgreSQL-normalized `CAST(plan_json AS TEXT)`, matching the production review service's plan digest; test constructor overload is explicitly disambiguated to the production `StageAwareAiRuntime` constructor.
- Added checked-exception declaration to invalid-mapping IT case. Local JUnit/full Maven/PostgreSQL acceptance NOT_RUN.


## 2026-12-02 — Current verifier repair reconciliation (PR #1114)

- Previous exact head `73bb25722b7882c3320154b433338d1cd7cd1e1f` failed workflow `46797210334` at Java compilation: `AiDevTestExecutionResultVerifier.java:105-106` contained a literal escaped newline (`\\n`) in the PASS guard expression.
- The same compile gate caused both Unit tests and PostgreSQL integration jobs to fail; do not classify this as a behavioral test failure.
- Corrected the source line break; new exact branch HEAD `f15093372b1429eb3a9d81f4b4f08d232a0f0985`. No workflow result for this new SHA was available at this update; local focused JUnit/full Maven NOT_RUN.
- Required next verification: compile + `AiDevTestExecutionResultVerifierTest` first; then full backend unit suite and affected PostgreSQL integration. Keep Draft until current SHA has verified evidence.


### PR #1116 — reviewer execution selector API exact-head workflow result
- Exact head `842785c61e6f012ae4108efdf9710b004bc8b603`; workflow `46798439621` completed with all three jobs SUCCESS: unit tests, alert adapter security smoke, PostgreSQL integration tests. The PostgreSQL job included the reviewer selector transactional IT.
- This is workflow evidence, not the project's local acceptance-runner verdict. Local focused JUnit/full Maven/PostgreSQL acceptance remains NOT_RUN; keep the PR Draft until the local exact-SHA report is recorded.


### PR #1114 repaired exact-head workflow result
- Exact HEAD `f15093372b1429eb3a9d81f4b4f08d232a0f0985`; workflow `46799811775` completed SUCCESS.
- Unit suite: 1,737 tests, 0 failures/errors, 5 skipped. PostgreSQL integration: 384 tests, 0 failures/errors/skipped; BUILD SUCCESS. Alert adapter security smoke SUCCESS.
- This validates the Java source compile repair and workflow suites for the exact SHA. Local acceptance-runner report remains NOT_RUN; keep Draft pending local exact-SHA acceptance.


## 2026-12-02 — V248 acceptance receipt implementation and follow-up status

The earlier section 3 described the next implementation slice. That slice is now implemented on backend main; this update supersedes its "next implementation" wording as a current-status statement.

- Backend PR #1113 merged the V248 `AcceptanceAnalysisReceiptService`, deterministic `AcceptanceEvidenceEvaluator` mapping, and immutable idempotent receipt persistence. The backend acceptance summary records exact PR HEAD `93fd6202`: full unit 1,736 / 0 failures and full IT exit 0 PASS; merge baseline `06706664731adecccb81d0057f59419c2fd81fb0`.
- Backend PR #1116 added reviewer-supplied execution selector persistence through the review request/controller/service transaction. The follow-up #1118 added selector boundary tests (cross-case duplicate selector, duplicate case IDs, oversized selector). Exact #1118 HEAD `1c4c0374511ff1e31f71b7c5cc1c07d7ee4ca15a`: unit 1,741 / 0 and IT PASS in the main acceptance summary; merge commit `172c8be249ae4a6a53d9e31c98a95f1c596930d3`.
- Frontend PR #311 merged workbench table pagination and scroll coverage. Exact PR HEAD `fea338fc2a11a53d8f9e58965a8dcee8c02294a7`: build/tsc + workbench E2E PASS and `e2e-react` PASS in the main acceptance summary; merge commit `d689ffa9e9715030f80ac878710caa039997a121`.
- Backend PR #1119 adds two PostgreSQL IT classes for receipt storage invariants and service lifecycle (idempotent replay, changed-plan conflict, wrong-tenant NOT_FOUND, concurrent convergence). Current refreshed HEAD `19aadff3a6fb864dfbc4fdbfb4de1cd4a44488be`, base `dfd7080842b6926f0599fe4404913d88863ce77d`, 5 ahead / 0 behind. Exact-head backend-ci #7065 / run `46812124331` is QUEUED; local focused Maven/JUnit/PostgreSQL remains NOT_RUN.
- #1119 intentionally uses an invalid unsigned report to verify fail-closed NOT_RUN persistence. It does not prove service-level HMAC-valid PASS/FAIL. Verifier HMAC unit tests exist separately; add service-level signed PASS and signed FAIL cases only after fixture binding to tenant/task/project/workspace/target SHA/grant/request and the accepted TEST_DESIGN selectors is exact.
- Remaining independent gate: real Linux bubblewrap Runner registration/workspace dispatch and end-to-end signed evidence ingestion. Do not mark overall AI Dev acceptance complete while this remains unverified.

### Reuse decision for the next receipt batch

- `ai-dev.acceptance.analysis-orchestration` / `backend.compile-unit`: REUSE the merged #1113/#1118 historical evidence when production evaluator/verifier/selector code is unchanged; run focused tests if the exact receipt service changes.
- `backend.postgres-transaction`: TARGETED on the #1119 exact HEAD for receipt constraints, append-only, replay/conflict/tenant/concurrency tests. Do not rerun unrelated TEST_DESIGN lifecycle suites.
- `cross.runner-signature`: TARGETED only after adding the signed service-level receipt path or changing HMAC/report contract.
- `ops.runner-sandbox`: REUSE historical Ops suite unless sandbox/manifest/runner protocol changes; live bubblewrap workspace dispatch remains NOT_VERIFIED.


## 2026-12-02 — service-level signed receipt coverage added

- Backend PR #1119 was extended on exact HEAD `0473d83bd29da6c3f9697e9121e0b117481b727a` with HMAC-valid service-level PASS and FAIL cases. The fixture now uses deterministic grant/request IDs, the registered tenant/project/workspace/runner/profile binding, an accepted TEST_DESIGN selector, canonical signed report payload and matching persisted report digest.
- The prior unsigned-report cases remain in place for fail-closed NOT_RUN persistence, replay, changed-plan conflict, cross-tenant NOT_FOUND and concurrent convergence.
- Branch base remains current backend main `dfd7080842b6926f0599fe4404913d88863ce77d`; comparison 7 ahead / 0 behind. The earlier CI run `46812124331` is stale because it belongs to HEAD `19aadff3...`; no exact-head run for `0473d83...` has appeared. Local Maven/JUnit/PostgreSQL remains NOT_RUN.
- Next acceptance: exact-head backend CI, then local `mvn -pl onevue-ai-dev -Dtest=AcceptanceAnalysisReceiptPostgresIT,AcceptanceAnalysisReceiptServicePostgresIT test` against disposable migrated `onevue_it`; do not rerun unrelated backend suites unless CI exposes a shared regression.


## 2026-12-02 — signed receipt fixture canonicalization repair

- Review of PR #1119 exact source found two fixture defects before accepting CI: missing `java.util.Map` import and HMAC domain separator containing literal backslash+n instead of the verifier's LF byte. Both were corrected in commit `d87c7e3f4ea3776c3466715d8415e569674bbb2f`.
- Current base remains `dfd7080842b6926f0599fe4404913d88863ce77d`, 8 ahead / 0 behind. Backend CI #7068 / run `46813065376` is pending; no jobs listed yet. Earlier CI #7067 on `0473d83...` is stale. Local focused Maven/JUnit/PostgreSQL remains NOT_RUN.
- Required next checks: compile the two IT classes; verify HMAC PASS and FAIL through service; execute PostgreSQL receipt constraints, replay, conflict, tenant isolation and concurrency tests on disposable migrated `onevue_it`. Keep PR Draft until exact-head CI and local acceptance both meet required gates.


## 2026-12-02 — Backend TEST_EXECUTION dispatch source audit

A fresh source audit against backend main `dfd7080842b6926f0599fe4404913d88863ce77d` refines the Runner status:

- Backend already contains `AiDevTestExecutionDispatchController`, `AiDevTestExecutionDispatchService`, `AiDevTestExecutionProcessTransport`, grant issuer/lifecycle and signed result verifier. The dispatch endpoint is `POST /ai-dev/v1/test-execution/grants/{grantId}/dispatch`, protected by `ai:dev:test-execution:grant:dispatch`.
- Controller/service/configuration are gated by all three deployment properties: `onevue.ai-dev.test-execution.dispatch.enabled`, `onevue.ai-dev.test-execution.grants.enabled`, and `onevue.ai-dev.test-execution.trust.enabled`. The transport is Linux-only, accepts a deployment-owned absolute executable command (rejects shell wrappers), bounded stdin/stdout/stderr, and passes only the explicit TEST_EXECUTION environment variables.
- Ops main contains `ai_dev_test_runner.py`, fixed `python-unittest` profile, one-use SQLite grant replay protection, clean exact-HEAD disposable workspace binding, bubblewrap isolation and signed result HMAC. Its V1 acceptance document still marks real Linux bubblewrap exit-0/exit-nonzero and process-tree/resource-limit behavior NOT_RUN.
- Therefore the backend/ops protocol is source-integrated, but deployment enablement and real cross-repository dispatch remain NOT_VERIFIED. Existing `AiDevTestExecutionProcessTransportTest` covers Linux transport argument/env/timeout/response handling; it is not an actual bubblewrap end-to-end acceptance.
- Next targeted suite: `backend.compile-unit` + `backend.postgres-transaction` for dispatch/grant/evidence state changes if source changes; `cross.runner-signature` for request/grant/result canonical bytes and bindings; `ops.runner-sandbox` for real bubblewrap. Reuse unrelated acceptance receipt storage tests unless receipt schema/service changes.


## 2026-12-02 — Runner signed Grant boundary batch

- Ops PR #77: https://github.com/jake1012wj/onevue-ops/pull/77
- Exact HEAD `e8f6640fbebabf8a78a326b3db149b00a56e7916`; current Ops main base `7132b2cdd77e0baae39e1928a652a14efe04f4d1`, 4 ahead / 0 behind.
- Four new tests cover validly signed workspace mismatch, profile mismatch, expired grant, and request issued outside allowed future clock skew. All assert no grant consumption and no sandbox invocation.
- CI run `46813583556`: Python unit tests PASS, Python compile PASS, JSON Schema PASS. Local Python/Linux acceptance and real bubblewrap remain NOT_RUN; keep Draft.


### 精确 HEAD 再刷新（2026-12-02 13:00 +0800）

- Ops PR #77 最新 HEAD `d83295376a140bb45a03c48e694cc1472c41b787`。先前代码 HEAD `e8f6640...` CI `46813583556` 全部 PASS；随后仅更新验收文档，触发最新 HEAD run `46813830991`，当前 pending。不得把前一个 SHA 的 CI 写成最新 HEAD PASS。
- Ops PR #78 最新 HEAD `29449706aa2c353ac4a2418821fd55300b4437f9`。先前代码 HEAD `859b853...` CI `46813672511` 三项 PASS；随后仅更新验收文档，最新 HEAD run `46813838060` 三项检查 in_progress。
- Backend #1119 仍为 HEAD `d87c7e3...`，run `46813065376` pending，无 jobs。
- 本地 Ops/Linux bubblewrap、Backend/PostgreSQL 均 NOT_RUN。文档更新导致新 SHA 时，必须重新登记新 SHA CI；后续尽量先完成代码/文档改动，再统一检查，减少无意义 CI 重跑。


### 2026-12-02 latest status refresh

- Ops PR #77 latest HEAD `d83295376a140bb45a03c48e694cc1472c41b787`, exact-head run `46813830991`: Python unit tests / compile / JSON Schema PASS. Local Linux and live Backend dispatch NOT_RUN.
- Ops PR #78 latest HEAD `29449706aa2c353ac4a2418821fd55300b4437f9`, exact-head run `46813838060`: Python unit tests / compile / JSON Schema PASS. Local and live ComfyUI NOT_RUN.
- Frontend main `d689ffa9e9715030f80ac878710caa039997a121`: the AI Studio E2E failed once at shared login-response wait in `beforeEach`; failed job was rerun as workflow attempt 2 and is IN_PROGRESS. AI Dev E2E and typecheck/build remain PASS.
- Backend #1119 exact HEAD `d87c7e3...`, backend-ci #7068 still pending without jobs. Do not mark it PASS.


## 2026-12-02 — Signed Runner report service-level PostgreSQL coverage reopened

- Previous Backend PR #1119 was closed without merge. Source audit of current main confirms V248 storage IT and lifecycle IT are present, but lifecycle IT uses an unauthenticated report fixture and has no service-level valid HMAC PASS/FAIL cases. Do not claim those cases were delivered by #1119.
- New PR #1120: https://github.com/jake1012wj/onevue-webflux/pull/1120
- Exact HEAD `f3b1255d8d2d14cb84ddda084b7824eff5df8a21`; current base `c7abd68cdcabe495dd83fca99e21b4ff2fd298b2`, 3 ahead / 1 behind, mergeable=true.
- Adds two PostgreSQL service tests: valid signed PASS and valid signed FAIL; fixtures bind task/project/workspace/target SHA/profile/runner/grant/request and compute canonical HMAC/report digest. Existing unsigned fixture remains for NOT_RUN/replay/conflict lifecycle.
- CI run `46814564857` queued. Local Maven/JUnit/PostgreSQL and live Linux Runner E2E NOT_RUN.


### 2026-12-02 — Signed Runner receipt PostgreSQL coverage merged, acceptance pending

- Backend PR #1120 merged to main as `184082a12ed48e1d3e64693a320b101ace0b4494`; merged head `4c3b2c008af42b051ef58284187a4ce58f5de417`.
- Exact pre-merge CI run `46814564857`: unit tests PASS; alert adapter security smoke and PostgreSQL integration jobs were still QUEUED at last observation.
- Local PostgreSQL IT and live Linux Runner dispatch remain NOT_RUN. Merge status does not imply these acceptance gates passed.
- Required follow-up: run backend CI against main merge SHA, execute PostgreSQL service IT locally, and complete signed Runner-to-Backend E2E; retain NOT_VERIFIED until evidence exists.


### 2026-12-02 — Signed Runner receipt coverage merge state

- Backend PR #1120 已 MERGED，merge commit `184082a12ed48e1d3e64693a320b101ace0b4494`，含服务级 PostgreSQL 签名 PASS/FAIL 报告测试。
- 旧 PR run `46814564857` 尚未全部结束；merge push run `46816321792` 为 CANCELLED。文档提交触发的 Backend main run `46816529810`（HEAD `9354594452a573792f81aa8e0fe6f2225ac30143`）处于 PENDING 且无 jobs。
- 当前不能把 PR merge 解释为 PostgreSQL IT 通过。Local Maven/PostgreSQL 和真实 Linux Runner dispatch 仍 NOT_RUN；等待 main workflow 与本地证据。


### 2026-12-02 — PostgreSQL CI integration suite completed

- Backend workflow run `46814564857` completed SUCCESS across all 3 jobs: Unit tests, Alert adapter security smoke, PostgreSQL integration tests.
- PostgreSQL suite's AI Dev snapshot lease and parent admission IT passed, as did the broader PostgreSQL suite including AI Studio and file object lifecycle.
- This workflow checked HEAD `f3b1255d8d2d14cb84ddda084b7824eff5df8a21`, not the final PR head `4c3b2c008af42b051ef58284187a4ce58f5de417`; final merge/main SHA checks remain pending.
- Local Maven/PostgreSQL and real Linux Runner dispatch remain NOT_RUN.


## 2026-12-02 — Receipt PostgreSQL test suite wired into backend CI

- Verified that `.github/workflows/backend-ci.yml` omitted both `AcceptanceAnalysisReceiptPostgresIT` and `AcceptanceAnalysisReceiptServicePostgresIT`; the existing PostgreSQL job could pass without exercising signed receipt service-level PASS/FAIL.
- Draft PR #1121 adds a dedicated step to execute both classes in the disposable PostgreSQL CI environment: https://github.com/jake1012wj/onevue-webflux/pull/1121
- Exact branch HEAD: `7ad0bb2066a09d9c369ae648aecabbade9af86cd`; base: `cdd70b76b479f7baaa9253fc6cd134cf62542264`.
- The new test step is not yet accepted: local Maven/PostgreSQL NOT_RUN, exact-head CI pending. Keep signed receipt PostgreSQL service acceptance NOT_VERIFIED until this step passes.


## 2026-12-02 — Signed Runner receipt CI wiring

- Backend main run `46817591431` completed SUCCESS for its existing unit, security smoke and PostgreSQL suites. It still did not execute the receipt service tests because the CI step was missing.
- PR #1121 adds the missing CI step for both receipt PostgreSQL classes. Exact-head run `46818618370`: Unit tests PASS; PostgreSQL integration job IN_PROGRESS; Alert adapter security smoke QUEUED. Receipt-specific test step has not yet been observed.
- Local PostgreSQL remains NOT_RUN. Keep service-level signed PASS/FAIL acceptance NOT_VERIFIED until the new step completes.


## 2026-12-02 — Signed receipt PostgreSQL service acceptance exact-head PASS

- PR #1121 run `46818618370`, exact HEAD `7ad0bb2066a09d9c369ae648aecabbade9af86cd`: all three jobs SUCCESS.
- Receipt PostgreSQL classes executed and passed: 3 tests in `AcceptanceAnalysisReceiptPostgresIT`, 6 tests in `AcceptanceAnalysisReceiptServicePostgresIT`; zero failures/errors/skips.
- PR #1121 remains Draft pending local Maven/PostgreSQL evidence. Real Runner dispatch E2E is still NOT_RUN.
- Follow-ups: PR #1122 (AI Studio ready-provider missing asset) and PR #1123 (AI Dev Secret reference boundary validation) have queued exact-head workflows; no outcomes claimed yet.
