# OneVue cross-lane acceptance repair and development — 2026-12-06

## Method applied from historical Code History

This continuation follows `knowledge/unified-acceptance-rules.md`, `knowledge/e2e-acceptance-failure-catalog.md`, and `knowledge/ai-dev-acceptance-lifecycle.md`:

- Use stable feature/suite identity and classify each changed suite as REUSE, TARGETED, or FULL.
- Preserve every distinct FAIL and original report; do not replace a real local failure with static review or CI status.
- After the same failure recurs twice, escalate root-cause analysis instead of repeating unchanged commands.
- Bind every result to exact repository, branch, full 40-character HEAD, command, runner, exit code, test counts, and raw evidence.
- Keep CI supplemental; missing steps/logs or skipped jobs are NOT_RUN/NOT_VERIFIED, never PASS.
- Keep unrelated development lanes moving in parallel; merge only after required local suites pass.

## Admin AI Studio model-center navigation

- Repository: `jake1012wj/onevue-admin`; PR #381, Draft / unmerged.
- Feature: AI Studio menu route ownership and authorized-menu fallback.
- Suites: `frontend.type-build-lint` + `frontend.route-menu-authz` + `frontend.e2e-feature`.
- Historical local evidence: two consecutive reruns (heads `d2dae0aa470104f90d2281d29044c93cb6f62ac1` and `c3156094b9c2368ee15eaf5146d164a832a2ebb0`) reported build/tsc PASS and Playwright 2 failed; model-center nav locator expected 1, received 0.
- Root cause confirmed by source control-flow inspection: fallback fixture removed the `/ai` root and `/ai/studio` parent group but omitted the canonical model-center child. It injected only a conflicting `/ai/assistant` + Ollama-component alias, which production route guard correctly rejects. The fixture had no legitimate model-center node to render.
- Repair: preserve the authenticated canonical model-center node as an authorized top-level leaf while retaining the conflicting alias as the negative case. Do not weaken production route conflict rejection.
- Source commit: `103076803deb61c2e3e51a599533dd91451b14a3`.
- Acceptance evidence commit: `cfd55558662a88e6c19ee17a75c6b864c3971cd3`.
- Exact-head TypeScript/ESLint/Vite/Playwright: **NOT_RUN** after repair. Static root cause confirmed; no PASS claim.

## Ops repository identity provenance

- Repository: `jake1012wj/onevue-ops`, PR #107, Draft / unmerged.
- Suites: `ops.python-unit-schema` + `cross.runner-signature`.
- Exact evidence head: `9fe55d8020c6c0ca19b152a3674df3bf9c2ec8ba`.
- Run #1269 / `47539831836`: four jobs report FAILURE, but Jobs API has `steps=null` and `logs_url=null`; non-diagnostic.
- Source reads literal `remote.origin.url` without local `insteadOf` rewrite; absent-key exit 1 maps to empty origin set / identity mismatch. Disposable Git CLI spot-check verifies command semantics only.
- Full Python unit/compile/schema/Bash acceptance: **NOT_RUN**. TEST_EXECUTION remains disabled.

## Backend Vault broker

- Repository: `jake1012wj/onevue-webflux`, PR #1408, Draft / unmerged.
- Suites: `backend.compile-unit` + `backend.reactive-runtime` + future deployment security integration.
- Exact evidence head: `8e0e52bc6d4d6f106f18a04a427f6ef5c427aa4b`.
- Run #8640 / `47538373670`: pending with zero jobs exposed; no Maven/JUnit evidence.
- Five previous failures (provider synchronous exception, timeout, null Publisher, cancellation during authentication, cancellation during issuance) remain unaccepted until exact-head local tests pass.
- Local Maven/JUnit and real workload-identity/Vault policy integration: **NOT_RUN**. Vault remains disabled.

## Cross-lane status

No PR was merged. No local suite was represented as passed without execution. Admin's repeated Playwright failure was repaired at fixture root cause; Ops and Backend retain independent acceptance blockers. Continue lanes independently and reuse historical PASS suites only when their dependency graph is unchanged.


### Follow-up: authenticated permission source diagnosis

- Admin `PermissionProvider` explicitly checks AI Studio permission codes against `GET /system/user/info`; platform-admin status alone does not bypass explicit AI Studio grants.
- Both authenticated E2E cases now assert the actual principal's `permissions` contains `ai:studio:model:inventory:read` before navigation assertions. This makes a missing local database role grant directly diagnosable rather than reporting only a generic zero-nav count.
- Source commit: `599e1a3f0c706455dbc233b9731985f367f14aca`.
- Acceptance doc commit: `11d4f6fb581fdf359faa70cb2d9030dbf910c09b`.
- Exact-head workflow was not yet exposed; local frontend acceptance remains NOT_RUN. The DB grant must be verified by the authenticated local E2E, not inferred from migration source.


## Exact source-head CI refresh — 2026-12-06

- Admin product source `599e1a3f0c706455dbc233b9731985f367f14aca`, Run #2749 / `47540833011`: typecheck/build FAILURE; authenticated AI Studio and AI Dev E2E SKIPPED; all jobs have `steps=null` / `logs_url=null`. No local frontend acceptance after the source changes. Latest acceptance doc commit: `e8d3e136a962fb01eda42a6af5cd8719835a4143`.
- Ops source `9fe55d8020c6c0ca19b152a3674df3bf9c2ec8ba`, Run #1270 / `47540265298`: all four jobs FAILURE with no steps/logs; local Python/schema/Bash remains NOT_RUN. Latest acceptance doc commit: `2d289947f1cd60ff9b7cbccdcf9d6d1a7053f5e6`.
- Backend source `8e0e52bc6d4d6f106f18a04a427f6ef5c427aa4b`, Run #8641 / `47540270109`: pending with zero jobs exposed; local Maven/JUnit remains NOT_RUN. Latest acceptance doc commit: `3d74769e2744a84817837c783b242b7ae3c3e1e9`.
- These workflow records are CI supplemental only. Missing steps/logs and skipped jobs are not PASS. All three product PRs remain Draft/unmerged; TEST_EXECUTION and Vault remain disabled.


## Backend credential acquisition test-gap closure — 2026-12-06

- Static suite inventory found that the production credential acquisition chain had explicit fail-closed handling for synchronous provider exceptions, a null Publisher, and timeout, but `BrokeredVaultTokenProviderTest` did not pin those three modes independently.
- Added focused JUnit tests `failsClosedWhenCredentialProviderThrowsSynchronously`, `failsClosedWhenCredentialProviderReturnsNullPublisher`, and `failsClosedWhenCredentialProviderTimesOut` (virtual time, with authenticator/issuer forbidden).
- Test source commit: `ffdef02b7a1e733a95a2a7bdab586a5c21650bf7`; Backend acceptance doc commit: `5e7d07b5f445354e9ed0ac85951e392c75045523`.
- Exact source commit CI Run #8643 / `47541160723` was cancelled and exposed zero jobs. It is not a test result. Local focused JUnit/Maven remains **NOT_RUN**.
- Admin exact-head Run #2751 / `47540947543` and Ops Run #1271 / `47540952720` still show failures with no steps/logs; Admin E2E jobs are skipped. Neither run yields actionable diagnostics.
- The test coverage gap is closed in source, but no acceptance PASS is claimed. Backend #1408, Admin #381, Ops #107 remain Draft/unmerged; TEST_EXECUTION and Vault remain disabled.


### Admin/Ops latest CI snapshot — 2026-12-06

- Admin Run #2751 / `47540947543` (latest head before evidence refresh `e8d3e136a962fb01eda42a6af5cd8719835a4143`): build FAILURE; both authenticated E2E jobs SKIPPED; every job has null steps/logs. Updated Admin acceptance doc commit: `2ba80d0e9f74f3bdbca33b55e7afcacd8de6b0b1`.
- Ops Run #1271 / `47540952720` (latest head before evidence refresh `2d289947f1cd60ff9b7cbccdcf9d6d1a7053f5e6`): four jobs FAILURE; every job has null steps/logs. Updated Ops acceptance doc commit: `467ff197c3b1173b9af7243f5747f0ec15b1b3f5`.
- These are CI_SUPPLEMENTAL non-diagnostic records; neither indicates source failure or PASS. Local suites remain NOT_RUN.


### CI diagnostics escalation — 2026-12-06

- Admin Run #2751 job `145738845325` has no steps/log URL; no artifacts were published; direct job-log retrieval returned GitHub `404 BlobNotFound`. Updated acceptance evidence: `94d6ce3aaf6a8f2dbb6644aff06a2bacd8641862`.
- Ops Run #1271 jobs `145738861585`, `145738861739`, `145738861805`, `145738861839` have no steps/log URLs; no artifacts were published; direct log retrieval returned `404 BlobNotFound`. Updated acceptance evidence: `074d0a32f55e8cd2722391cbe792151ab2b94954`.
- Backend Run #8643 was cancelled with zero jobs; no artifacts were published. Updated acceptance evidence: `06fab760ed5e0087ee9da1f9d89b32e200c5aae1`.
- Escalation outcome: these GitHub Actions records cannot diagnose the source failures. Do not spend another cycle interpreting their FAILURE labels. Obtain local DSH raw command logs or run the documented local acceptance suites on exact PR heads. Until then all relevant local suites remain NOT_RUN, no PASS is claimed, product PRs stay Draft, TEST_EXECUTION/Vault stay disabled.


### Exact-HEAD cross-lane source audit — 2026-12-06

- Reconciled all four open Draft PR heads before further work. Admin #381 `94d6ce3aaf6a8f2dbb6644aff06a2bacd8641862`, Ops #107 `074d0a32f55e8cd2722391cbe792151ab2b94954`, Backend #1408 `06fab760ed5e0087ee9da1f9d89b32e200c5aae1` and Code History #11 `e6399265fe32648a0014060671c29f49fbfbd2c5` all matched their previously recorded evidence heads; no stale-doc mismatch was found.
- Static source audit re-reviewed Admin authenticated menu fixtures, Ops provenance/structured-test-result runner, and Backend reactive credential cleanup. No new production defect was proven, so no speculative product-code change was made.
- Admin audit found a remaining diagnostic weakness: login response is checked only at HTTP level before waiting for menu loading; a business-level login rejection could still present as a later menu-response timeout. This is recorded as a diagnostic gap, not asserted as the historical root cause.
- Updated per-repository acceptance documents: Admin `cb0fe06f34eb83ac2d6f0d647679a7aab20c51ad`, Ops `1237f2d6b7a060abb23b4ec07aae3b75dd715b75`, Backend `28db3611903cdab10a0b887da6c487297fbdabe3`.
- Exact-head local Admin TypeScript/ESLint/Vite/Playwright, Ops Python/compile/schema/Bash/bubblewrap, and Backend Maven/JUnit remain **NOT_RUN**. No PASS inferred. Product PRs remain Draft/unmerged; TEST_EXECUTION and Vault remain disabled.


### Follow-up security and regression audit — 2026-12-06

- Ops runner review expanded to the full execution path: request/grant signature and scope binding, immutable repository tuple, literal origin remote validation, exact clean Git HEAD, one-use grant consumption, preflight of result signer/runner identity, bubblewrap availability, network/PID namespace isolation, bounded process resources/output, process-group timeout kill, trusted in-sandbox unittest TestResult capture, duplicate/missing result rejection, and PASS/FAIL/SKIPPED aggregation. Existing tests explicitly cover all-skipped, mixed pass/skip, failed case, output truncation digest and timeout process-group termination. This is static source/test inventory only; no Ops test was executed.
- Backend review confirmed WorkloadIdentityCredential.close() is synchronized and idempotent, zeroes the owned byte array before nulling it, and redacts toString(). The provider's cancellation guard and usingWhen cleanup can both call close safely. The virtual-time timeout regression remains unexecuted.
- No additional production defect was established. Avoid speculative changes to security-sensitive code without failing exact-head evidence. Admin login response business-envelope assertion remains a possible diagnostic enhancement, but response schema was not independently confirmed; no assertion was added based on guesswork.
- Exact-head local acceptance across Admin/Ops/Backend remains NOT_RUN. All four PRs remain Draft/unmerged; TEST_EXECUTION and Vault remain disabled.
