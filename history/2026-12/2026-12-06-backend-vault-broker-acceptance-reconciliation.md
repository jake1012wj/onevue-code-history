# Backend Vault Broker acceptance reconciliation — 2026-12-06

## New evidence superseding the previous NOT_RUN snapshot

Repository: `jake1012wj/onevue-webflux`.

The prior daily record and PR #1408 evidence notes correctly marked the repaired broker tests NOT_RUN at the time of their last inspection. New evidence arrived afterward and must supersede that status for the tested source revision only.

### DSH local acceptance report

A new PR #1408 comment (ID `7442091270`) reports:

- Tested head: `3d74769e2744a84817837c783b242b7ae3c3e1e9` plus the cancellation lifecycle repair commit.
- Command: `./mvnw -B -ntp test`.
- Result: **PASS — 73 tests**.
- Full integration suite: **PASS**.
- The report attributes the final cancellation repair to per-subscription credential lifecycle, synchronous close on cancellation, cancellation/onNext race double-check, and waiting for exchange start before cancelling the tests.

This is recorded as DSH-reported local acceptance. The report comment does not expose the full raw 73-test output in the comment itself, so retain the exact command/result attribution and do not claim that this ChatGPT session reran it.

### Exact mainline commit and CI evidence

- Source commit: `54f5485fdfe7c9ffbfa18010be6d4b2cd946534d`, title `feat(secret): fail-closed Vault workload identity broker core (#1408)`.
- Mainline comparison: `main...54f5485f` is **identical** (0 ahead, 0 behind, 0 changed files). The commit is therefore present in current `main`.
- The old feature branch `feat/trusted-vault-token-broker-core-20261205` is not a clean mainline branch: comparison reports **diverged**, 5 commits ahead and 2 behind, with 3 changed files. Do not reopen or merge that stale branch as-is.
- PR #1408 API state is **closed, merged=false**, despite the comment's shorthand “已合并” and the commit title suffix `(#1408)`. Preserve this API discrepancy: the source commit is in main, but GitHub PR metadata does not mark PR #1408 merged. Do not rewrite the PR status as merged without resolving that discrepancy.

Successful mainline workflow:
- Run #8648, ID `47544560621`, workflow `backend-ci`, associated with commit `54f5485fdfe7c9ffbfa18010be6d4b2cd946534d`.
- Jobs: PostgreSQL integration tests **SUCCESS**, Unit tests **SUCCESS**, Alert adapter security smoke **SUCCESS**.
- PostgreSQL integration summary: **405 tests, 0 failures, 0 errors, 0 skipped**.
- Unit test summary: **2177 tests, 0 failures, 0 errors, 5 skipped**.
- Broker-specific tests in the unit log:
  - `BrokeredVaultTokenProviderTest`: 28 / 0 failures / 0 errors / 0 skipped.
  - `BrokeredVaultTokenProviderConfigurationTest`: 5 / 0 / 0 / 0.
  - `VaultScopedTokenTest`: 1 / 0 / 0 / 0.
- The five skipped tests belong to `AiDevTestExecutionProcessTransportTest`; they remain SKIPPED, not PASS. This is consistent with the TEST_EXECUTION safety gate remaining disabled.
- Runner log identifies Maven 3.9.11 and Temurin JDK 25.0.5.
- PostgreSQL integration artifact `postgres-integration-diagnostics`, artifact ID `15945636138`, was uploaded successfully.

### Revised Backend status

| Area | Status |
|---|---|
| DSH broker focused acceptance (73 tests) | **PASS — reported by DSH** |
| Broker unit classes on mainline CI | **PASS — 34 tests** |
| Full Backend unit suite on mainline CI | **PASS with 5 skipped** |
| PostgreSQL integration suite | **PASS — 405 tests** |
| Alert adapter security smoke | **PASS** |
| Real workload identity cryptographic adapter | **NOT_RUN / NOT_IMPLEMENTED** |
| Live Vault auth exchange and effective tenant/purpose policy isolation | **NOT_RUN** |
| Renewal, revocation, audit integration | **NOT_RUN** |
| Vault production enablement | **BLOCKED; keep disabled** |

The broker orchestration and its tests now have strong acceptance evidence. This does **not** prove a production workload identity adapter or Vault-enforced isolation. Keep `onevue.secret.vault.enabled=false`.

## Remaining cross-lane status

- Admin PR #381 exact-head Run #2755 remains non-diagnostic: build FAILURE, both authenticated E2E jobs SKIPPED, all job steps null, log retrieval 404 `BlobNotFound`, no artifacts. Local exact-head frontend suites remain NOT_RUN.
- Ops PR #107 exact-head Run #1275 remains non-diagnostic: all four jobs FAILURE, steps null, log retrieval 404 `BlobNotFound`, no artifacts. Local Python/schema/Bash/sandbox suites remain NOT_RUN. TEST_EXECUTION remains disabled.
- Code History PR #11 remains Draft/unmerged.
- Do not allow the Backend success to be misapplied to Admin or Ops; each lane keeps its own exact-HEAD acceptance state.
