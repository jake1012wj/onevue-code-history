# Local acceptance terminal evidence failure isolation — 2026-12-25

## Backend change
- Repository: `jake1012wj/onevue-webflux`
- Branch: `acceptance/local-guard-failure-20261225`
- Runner commit: `ac16f025a9b9660f02dce8010f1bcb1b25abe252`
- Regression-test commit: `1087ca0c4070e807bce0863f755e9158fce600a1`
- Runner: `scripts/acceptance/run_postgres_workflow_locally.py`
- Tests: `scripts/acceptance/tests/test_run_postgres_workflow_locally.py`

## Findings and change
- The previous `preserve_failed_run_status()` wrapped the run-status and runner-summary writes in one try block. If the first mirror failed, the second was never attempted; if the second failed, the first could already have been written, leaving evidence mirrors inconsistent.
- Changed failure preservation to attempt `run-status.json` and `runner-summary.txt` independently.
- Each failure is collected and reported to stderr; the runner makes a best-effort atomic write to `terminal-evidence-write-error.txt` containing every failed mirror.
- Diagnostic-write failure is separately reported and does not replace the original exception/interruption.
- Added regression tests for run-status-only failure, summary-only failure, and simultaneous mirror failures.

## Acceptance evidence
- Remote GitHub contents API read/write succeeded for both changed files.
- Latest runner blob: `dfb04c43d0ab5075708e0abb1f52820fc71a6089`.
- Latest test blob: `4788795c2187ee802c86123c95ebdee5094d832d`.
- Python unit tests: `LOCAL_NOT_RUN` — this session has no mounted repository checkout or local execution workspace. Remote file read-back is not test execution.
- GitHub Actions: not dispatched; the acceptance branch remains isolated and no PR/merge/deployment was created.
- Residual limitation: two independent filesystem files cannot be committed atomically as a pair. The diagnostic identifies partial mirror persistence, but a hard crash between writes can still leave one mirror stale; the authoritative run status and diagnostics must be inspected together when a persistence error is recorded.

## Next work
- Continue reviewing outer `main()` exception/lock-release interaction and verify terminal state, runner summary, and process exit status remain aligned under combined failures.
- Run the regression suite in a mounted local workspace before treating this branch as accepted.


## Follow-up: lock-release terminal consistency
- Found an additional path: if business acceptance completed and terminal files said `COMPLETED`, but unlocking the report directory failed, `main()` raised and returned a non-zero process result while the terminal files could remain `COMPLETED`.
- Updated `release_report_directory_lock()`: when unlock/close fails without an already-active business exception, it best-effort downgrades a previously `COMPLETED` run to `FAILED`, writes a non-zero terminal exit code and `LockReleaseError` to both mirrors, and records mirror-write failures. When a business exception is already active, the original exception and its terminal status remain authoritative.
- Runner follow-up commit: `13ed10b360e6c8725100b465a6c6d921e09a4fdb`.
- Regression-test commit: `90242266804a8b657b0ab28d526748f0c1fd2bc5`.
- Added tests for successful-workflow lock-release failure and lock-release failure concurrent with an original business exception.


## Follow-up: post-run terminal verification fail-closed
- Found a post-return gap in `main()`: after `_run_acceptance()` returned, the final `run-status.json` read occurred outside a protective exception handler. If that read failed after a successful run, the process could fail while the persisted terminal state remained `COMPLETED`.
- Wrapped the final status read. A read failure now best-effort records FAILED/INTERRUPTED evidence through `preserve_failed_run_status()` and re-raises the original read exception.
- Fixed the `INITIALIZING` fallback: a zero workflow return code can no longer be written as a FAILED terminal exit code of zero. It now records `TerminalStatusNotFinalized`, workflow exit code separately, writes both terminal mirrors, and returns a non-zero code.
- Runner commit: `e7cdb3c880a55e4f49a711a6398ec752006fa19f`.
- Regression-test commit: `7ad7702d1e69627a947832e9a2c21bada4ded334`.
- Added tests for post-run status-read failure after COMPLETED and INITIALIZING plus zero return code.


## Follow-up: terminal state must be complete and non-contradictory
- Extended the post-run guard beyond read failures. A normal return is now accepted only when the persisted state is `COMPLETED` and the process result is zero.
- `FAILED`/`INTERRUPTED` states are normalized to a non-zero terminal code before returning. Missing state, `INITIALIZING`, `RUNNING`, `RECONCILING`, unknown states, and `COMPLETED` paired with a non-zero result are converted to `FAILED` with `TerminalStatusNotFinalized`.
- Added regressions for a stale RUNNING state with zero result and a contradictory COMPLETED state with non-zero result.
- Runner follow-up commit: `9c50c0dbe9c838be9460b6d02fc60fd4e270b101`.
- Test follow-up commit: `714e8060462c844a2b4787a8d3783e1949ed3e4d`.
