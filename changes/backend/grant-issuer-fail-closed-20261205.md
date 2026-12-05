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

## Fixture integrity follow-up — Backend PR #1375
- PR: [#1375](https://github.com/jake1012wj/onevue-webflux/pull/1375)
- Branch: `test/stage-outbox-grant-immutability-no-trigger-bypass-20261205`
- Latest commit: `af542bb0638fc845e4beb6d0eefabdda29d9d5ce`
- File: `onevue-ai-dev/src/test/java/com/onevue/ai/dev/worker/AiDevWorkerStageOutboxDispatcherPostgresIT.java`

The stage-outbox PostgreSQL IT disabled the consumed approval-grant immutable-binding trigger to manufacture mismatched grant snapshots. PR #1375 removes all trigger toggles and the mutation helper. It asserts direct updates to `expected_head`, `patch_sha256`, and `changed_files` are rejected, verifies the original grant snapshot remains unchanged, and inserts a mismatched Stage Intent snapshot to prove the database guard rejects it with triggers enabled.

Static source review: no `DISABLE TRIGGER`, `ENABLE TRIGGER`, or `mutateGrantSnapshot` remains. Maven/JUnit and PostgreSQL integration: NOT_RUN. PR remains Draft pending exact-head CI.

## Worker v2 execution boundary trace — Backend PR #1376
- PR: [#1376](https://github.com/jake1012wj/onevue-webflux/pull/1376)
- Branch: `docs/ai-dev-worker-v2-execution-gap-20261205`
- Commit: `f3a6a12a1f703a1e22eccc768c247a29936aed7c`
- Acceptance follow-up issue: [#1377](https://github.com/jake1012wj/onevue-webflux/issues/1377)

Static source trace confirmed:
- Backend has atomic Stage Outbox claim/lease/recovery, a one-shot dispatch service, a coordinator that invokes the real process transport, and signed STAGED receipt verification.
- Dispatch is operator-triggered only through the feature-gated `POST /ai-dev/v1/worker/stage-dispatch/once`; no in-process scheduler/background polling is enabled.
- Ops `workspace_promote_candidate_cas` performs expected-old-OID CAS and target readback but is deliberately not protocol-dispatched.
- Backend `AiDevWorkerPromotionReceiptAcceptanceService` persists AUTHORIZED only; it explicitly does not move a Git ref or mark the parent attempt APPLIED.
- V255 continues to reject generic APPLIED writes until a trusted apply receipt and independent repository HEAD/tree readback path exist.

PR #1376 records the exact gap and safe implementation sequence. It is documentation only; no promotion executor was implemented. Maven/JUnit, PostgreSQL, Ops Python, and end-to-end temporary-Git acceptance: NOT_RUN.

## Current PR state correction (refreshed 2026-12-05)
- Backend #1371 is CLOSED **and MERGED**; merge commit `a0d2c1497d8f04483fa99614476a4705086aa34f`. Earlier note saying CI pending/open is stale.
- Backend #1373 remains Draft/open; exact-head Run #8443 / 47485483701 has Alert adapter security smoke SUCCESS, Unit tests QUEUED, PostgreSQL integration tests QUEUED.
- Backend #1374 remains Draft/open; exact-head Run #8445 / 47485754502 is PENDING and Jobs API currently returns no jobs.
- Backend #1375 remains Draft/open; exact-head Run #8446 / 47486161276 has Unit tests, Alert adapter security smoke, PostgreSQL integration tests all QUEUED.
- Backend #1376 is a new Draft documentation PR. It is not acceptance evidence.
- Local Maven/JUnit/PostgreSQL/Ops Python and end-to-end acceptance remain NOT_RUN in this environment.
- AI Studio remains independent; no new AI Studio code or acceptance was performed in this batch.


## Worker CAS primitive follow-up (2026-12-05)

A second Ops source pass refined the #1377 scope:

- Ops `workspace_promote_candidate_cas` already implements exact configured-target allowlisting, canonical candidate-ref validation, candidate-parent == expected-HEAD validation, pre-CAS target HEAD comparison, atomic `git update-ref target candidate expected-old`, and post-CAS independent target commit/tree readback.
- Existing temporary-Git tests cover successful CAS/readback, concurrent target movement, unconfigured target rejection, and checked-out target rejection.
- Therefore do not rewrite the CAS primitive or duplicate these tests. The missing piece is the separate authenticated/replay-protected/signed promotion-apply protocol handler: v2 request routing currently dispatches only `handle_promotion_stage_request`, which stages and returns STAGED; the CAS helper is not protocol-invoked.
- Backend still needs a durable authorized apply intent before side effects, an independent trusted target HEAD/tree readback path, and a narrow guarded APPLIED persistence transition.
- Updated Backend Issue #1377 with this narrowed implementation sequence.

Exact-head workflow refresh:
- #1373 / Run 47485483701: Alert adapter security smoke SUCCESS; Unit tests QUEUED; PostgreSQL integration tests QUEUED.
- #1374 / Run 47485754502: PENDING; Jobs API returns no jobs.
- #1375 / Run 47486161276: Unit tests, Alert adapter security smoke, PostgreSQL integration tests QUEUED.
- #1376 / Run 47486603722: Unit tests, Alert adapter security smoke, PostgreSQL integration tests QUEUED.
- Admin #374 / Run 47473053375: Typecheck and build FAILURE; AI Studio/video E2E and AI Dev isolation E2E SKIPPED. Root cause still not exposed by Jobs API.
- Local Ops Python, Maven/JUnit, PostgreSQL, frontend and cross-process acceptance: NOT_RUN.
