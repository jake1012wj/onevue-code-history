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
- Current exact HEAD: `4dc187eae0f01aa5a6eb599724508e499ae4b179`
- Base: `6eae1b78b80d7199e0c605bbbab5395a0250fb96`
- Compare: 9 ahead / 0 behind; 5 product files; GitHub mergeability `clean`; Draft/unmerged.
- Product files: `TaskController.java`, `TaskTestDesignDtos.java`, `TaskTestDesignService.java`, `TaskControllerLifecycleContractTest.java`, `V247__ai_dev_test_design_review_audit.sql`.
- Contract: only READY task with persisted immutable plan; decision bound to exact plan SHA; authenticated reviewer identity/time; ACCEPTED/REJECTED; idempotent same decision; reject conflicting decision / second accepted design; serialize competing review through task row lock.
- Exact-head verification: zero GitHub check-runs and no workflow run for current HEAD at time recorded. Previous workflow run `46775165071` belongs to superseded HEAD `91cd4260...` and is stale for current HEAD. Local Maven/JUnit/PostgreSQL/Flyway = NOT_RUN.
- Migration risk: V247 adds nullable `reviewed_by`/`reviewed_at`, then CHECK requires both for all existing TEST_DESIGN rows whose status is ACCEPTED or REJECTED. If legacy rows exist with those statuses and null audit fields, Flyway migration fails. Preflight actual data before migration; do not fabricate historical reviewer identity/timestamp. V223/V225 show the shared ledger and TEST_DESIGN stage extension; no legacy distribution query has been executed in this session.
- Required verification, only when code is changed or current exact-SHA acceptance is requested: (a) focused lifecycle contract tests; (b) full AI Dev module tests; (c) Flyway against empty schema; (d) Flyway against representative legacy rows including pending/accepted/rejected; (e) authenticated tenant isolation; (f) stale plan, idempotency, conflicting decision and concurrent acceptance.
- Reuse rule: the previous-head CI is historical only. Since current head changed by baseline merge, do not rerun every unrelated suite; run current exact-head focused/full impacted tests once CI or local runner is available. No current PASS is claimed.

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
