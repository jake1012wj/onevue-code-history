# Test Execution Grant Issuer — fail-closed contract — 2026-12-05

## Backend PR
- Repository: `jake1012wj/onevue-webflux`
- PR: [#1374](https://github.com/jake1012wj/onevue-webflux/pull/1374)
- Branch: `test/grant-issuer-fail-closed-without-trusted-apply-20261205`
- Backend latest commit: `6e954cc1bf384bf14f8d0d1e78bef203389ab85a`
- File: `onevue-ai-dev/src/test/java/com/onevue/ai/dev/worker/AiDevTestExecutionGrantIssuerPostgresIT.java`

## Root cause
The prior integration test disabled `trg_ai_dev_patch_apply_attempt_state_guard`, then wrote `APPLIED` directly. Migration V255 explicitly blocks generic `APPLIED` writes until a trusted Worker receipt verifier and independent repository HEAD/tree readback exist. The test therefore bypassed a deliberate production security boundary and manufactured a state unavailable through the current generic SQL contract.

## Changes in PR #1374
- Require the workflow-attempt disposable PostgreSQL database before opening R2DBC.
- Remove all trigger disable/enable SQL.
- Keep the fixture in `PROMOTING`; do not manufacture `APPLIED`.
- Assert the grant issuer returns HTTP 409 while trusted completion is absent.
- Assert no grant row and no `ISSUED` audit event are persisted.
- Assert a direct generic SQL transition to `APPLIED` is rejected by V255 and the row remains `PROMOTING`.
- Keep foreign-tenant and explicit-confirmation negative coverage.
- Remove obsolete success-path grant lifecycle assertions that depended on a forged `APPLIED` row. Those require a future production trusted completion path.

## Static review
- Exact latest file re-read at commit `6e954cc1...`.
- Trigger disable/enable: absent.
- Fixture terminal state: `PROMOTING`.
- Disposable database guard: present.
- Negative-path tests: 2.
- Exact-head backend-ci Run #8445 / 47485754502: PENDING; Jobs API returned no job records at latest refresh.
- Maven/JUnit and PostgreSQL local execution: NOT_RUN.

## Follow-up product capability
The successful TEST_EXECUTION grant issuance flow remains incomplete until a trusted Worker completion boundary exists. Required implementation:
1. Verify a signed Worker completion receipt, bound to tenant/task/proposal/attempt/grant.
2. Independently read target repository HEAD and tree; do not trust the receipt's claimed target alone.
3. Persist `APPLIED` through a dedicated trusted DB boundary, retaining V255 generic-write rejection.
4. Add PostgreSQL integration coverage that reaches `APPLIED` only through that production boundary.
5. Restore successful grant issuance, grant dispatch lifecycle, and evidence binding tests.

## Related queue
- PR #1371: ordinary fixture cleanup; CI pending.
- PR #1373: MCP append-only audit fixture isolation; CI queued.
- PR #1374: grant issuer fail-closed contract; new exact-head CI not yet visible.
- AI Studio: unchanged and remains independent.
