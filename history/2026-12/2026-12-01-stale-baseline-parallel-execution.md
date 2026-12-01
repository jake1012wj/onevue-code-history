# 2026-12-01 — stale branch baseline refresh protocol

Adopted the user's rule: every open unaccepted branch must be updated to current target main before acceptance, and then re-accepted on its new exact HEAD. Old-SHA PASS/FAIL is historical only and cannot transfer. This prevents old baselines from bypassing acceptance.

Parallel execution: acceptance repair proceeds in its own lane while unrelated AI Studio/AI Dev development continues. Failures block only dependent work and merging, not unrelated feature development. Every lane records exact repo/branch/HEAD/base, commands, exit codes, raw logs, runner identity and artifacts. Queued is pending; missing execution is NOT_RUN; old SHA is STALE.

Current branch comparisons and next actions are documented in Ops `docs/acceptance/STALE_BASELINE_PARALLEL_EXECUTION_20261201.md`.

New CI evidence on Backend #1087 old SHA `826e133e85b875af8479d2ed7a6f56f1ecdc7b1a`: run `46601728973` failed in PostgreSQL integration job, not unit job. `ExecutionLedgerIT` had 107 tests, zero assertion failures and one error; raw log identifies SQLSTATE 42P01, missing relation `onevue_auth_audit`. Current backend main is 7 commits ahead of that branch. Treat as stale-baseline migration issue to investigate after rebase and rerun, not as proof that the AI Studio staging code caused it or as a reason to skip it. Artifact ID `15465916941`.

Follow-up comments: #303 `7305862851`, #1088 `7305863663`, #1087 `7305864400`, #1084 `7305865095`, #1086 `7305865868`. This session cannot force-push/rebase branches; local owners/Runner must refresh and push. No acceptance PASS or merge claimed.
