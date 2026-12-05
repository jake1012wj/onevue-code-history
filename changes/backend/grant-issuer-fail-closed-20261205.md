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


## Promotion-apply protocol follow-up — 2026-12-05 14:10 +0800

Ops PR [#102](https://github.com/jake1012wj/onevue-ops/pull/102) adds the Worker v2 promotion-apply protocol contract (documentation only). Exact head: `400a340977e5358b9c3878fbfd17d2f11426bc2d`.

A fresh source trace of Ops `ai_dev_worker.py` confirms:
- `handle_request` routes every `protocolVersion == 2` request exclusively to `handle_promotion_stage_request`.
- `consume_request_id` is a short-lived request-ID replay fence (SQLite row expiry at approximately the 120-second request TTL). It is not a durable promotion/attempt idempotency fence or an outcome journal.
- `workspace_promote_candidate_cas` remains separate from protocol dispatch. It already checks the configured target, candidate namespace/UUID, candidate parent, target expected HEAD, checked-out worktrees, atomic `git update-ref`, and resulting target readback.
- Therefore the next Ops implementation must add a distinct signed `workspace.promoteCandidateCas` handler and durable promotion/attempt outcome state, then invoke the existing CAS primitive. The staging request schema and STAGED receipt must remain separate.

Ops #102 exact-head CI Run [47487470635](https://github.com/jake1012wj/onevue-ops/actions/runs/47487470635) completed FAILURE. All four jobs report failure: Python compile, Bash deployment regression, JSON schema validation, and Python unit tests. GitHub job-log downloads returned Azure BlobNotFound 404, so the cause and relationship to this documentation-only PR are unconfirmed. This is not a pass and no source failure is inferred. Local Python and temporary-Git protocol tests: NOT_RUN.

Admin [#374](https://github.com/jake1012wj/onevue-admin/pull/374) remains at exact head `58591c6cee11f4d2f12fae121f21db44e188d750`; Run [47473053375](https://github.com/jake1012wj/onevue-admin/actions/runs/47473053375) still has Typecheck/build FAILURE and both authenticated E2E jobs SKIPPED. Step summaries were empty and log download unavailable. A status comment was added; root cause remains unconfirmed. Local TypeScript/ESLint/Vite/Playwright: NOT_RUN.

Status comments were added to Ops #102 and Admin #374. No PR was merged and no unverified acceptance was marked complete.


## CI retry outcome — 2026-12-05 14:13 +0800

Retried failed jobs for the exact-head runs:
- Ops #102 run `47487470635`, retry attempt 2: still FAILURE. Python compilation, Bash deployment regression, JSON schema validation, and Python unit tests all failed again. No workflow artifacts were published.
- Admin #374 run `47473053375`, retry attempt 3: still FAILURE. Typecheck/build failed again; both authenticated E2E jobs remained SKIPPED. No workflow artifacts were published.

Status comments were added to both PRs recording the retry and exact job outcomes. The retry confirms repeatability of the failure state, but not its root cause. The previous Ops PR contract document notes that the same four Ops CI categories also failed on the base commit, so the failure is not sufficient evidence of a regression introduced by the documentation PR. The Admin build failure remains unlocalized.

No tests are considered passed from these retries. Local Ops Python/Bash/schema, Admin TypeScript/ESLint/Vite/Playwright, Backend Maven/JUnit and PostgreSQL remain NOT_RUN. Do not merge either PR on this evidence.


## Ops fail-closed dispatch regression guard — 2026-12-05 14:16 +0800

Created draft Ops PR [#103](https://github.com/jake1012wj/onevue-ops/pull/103), commit `353b435350898e96dfdb816e9bf4a8e1cac8581e`. It adds a temporary-Git regression test that takes a valid signed v2 staging request, changes the operation to `workspace.promoteCandidateCas`, re-signs it, and verifies the current v2 handler rejects it with `OPERATION_NOT_AVAILABLE` before creating a candidate ref/staging directory or moving the configured target ref.

This is a fail-closed guard only. It does not implement the apply handler, durable promotion/attempt idempotency, signed apply result, or UNKNOWN reconciliation. Local Python unit tests and temporary-Git execution remain NOT_RUN. The PR is Draft and must not merge until exact-head CI and local acceptance are recorded.


Ops PR #103 exact-head CI result: Run [47488016793](https://github.com/jake1012wj/onevue-ops/actions/runs/47488016793) completed FAILURE; Bash deployment regression, Python compilation, JSON schema validation, and Python unit tests all failed. This matches the already documented base-branch failure pattern. It does not establish a regression and does not prove the new test passes. Local Python/temporary-Git acceptance remains NOT_RUN; PR #103 remains Draft.


## AI Studio local environment UI acceptance coverage — 2026-12-05

Admin PR #374 received a Playwright regression case in `e2e/ai-configuration-menu.spec.ts`: editing the Ollama target disables scanning until saved; the initial save omits `version` for a version-0/unconfigured target; only then is the scan endpoint called; an ONLINE result updates the UI. The test stubs API responses and does not scan a real host. The new panel component `src/pages/admin/AiLocalEnvironmentPanel.tsx` was also added to the CI ESLint target list; a duplicate existing E2E lint entry was removed.

Commits: `44cefb83f9b973b1e257b4af23b3f2890808ce20`, `fb792098df2225e821a9e7f99036a7e0f6433219`, `1feda7b57ac7e53aa4e7c56132b680ae4493fabd`.

The exact head `fb792098...` run `47488311246` failed at Typecheck and build; authenticated E2E jobs were skipped. Runner logs/artifacts could not be retrieved, so no root cause is asserted. Follow-up head `1feda7b...` had no workflow run visible at documentation time. Local TypeScript/ESLint/Vite/Playwright remain NOT_RUN. PR #374 remains Draft.

Admin PR #374 follow-up exact-head run `47488352931` on `1feda7b57ac7e53aa4e7c56132b680ae4493fabd` also failed Typecheck and build; authenticated AI Studio and AI Dev E2E jobs were skipped. Logs/artifacts remain unavailable; root cause is unknown. Local acceptance remains NOT_RUN.


## Ops durable promotion-attempt journal groundwork — 2026-12-05

Created Draft [onevue-ops PR #104](https://github.com/jake1012wj/onevue-ops/pull/104), head `7ce54e21ae7fefbc5476ca98271f09e0ab554ebf`. Added SQLite journal primitives keyed by `promotionId + attemptId`, binding identity to signed-request SHA-256, reserving before side effects, persisting APPLIED/CONFLICT/UNKNOWN terminal receipts, and permitting only identical terminal receipt replay. Added four unit tests for durable reservation, digest conflict, terminal replay, missing reservation and invalid terminal state.

This is groundwork only: it is not connected to protocol v2 dispatch and does not execute the existing Git CAS helper. Exact-head run `47488672608` failed all four jobs (JSON Schema, Bash deployment regression, Python unit tests, Python compilation). All four job-log downloads returned BlobNotFound 404; failure root cause and whether new tests executed are unknown. Local Python compile/unit/temp-Git acceptance remains NOT_RUN. PR #104 remains Draft.


Ops PR #104 follow-up: latest head is `aa988ab6ea4632e271b66f1438856ea49dda79e0`. Added explicit UNKNOWN reconciliation semantics: UNKNOWN may later transition to independently verified APPLIED or CONFLICT; verified APPLIED/CONFLICT outcomes remain immutable. Added a regression test for UNKNOWN → APPLIED. The latest exact head had no workflow run visible at update time; local Python compile/unit/temp-Git acceptance remains NOT_RUN. Earlier head run `47488672608` failed all four base CI jobs and job logs were unavailable (BlobNotFound).

Latest Ops PR #104 head `aa988ab6ea4632e271b66f1438856ea49dda79e0` run `47488776875` also completed FAILURE across JSON Schema, Python unit tests, Python compilation and Bash deployment regression. This repeats the base CI failure pattern; logs are unavailable and the new tests are not considered passed. Local Python acceptance remains NOT_RUN.


## Promotion-apply receipt signing boundary — 2026-12-05

Ops PR #104 latest head `0576b828203f254309145063c3ac1b8bd2d9b2f9` adds a separate domain-separated HMAC signer for v2 promotion-apply receipts (`ONEVUE_AI_DEV_WORKER_PROMOTION_APPLY_RESPONSE_V2`), distinct from STAGED receipts. The journal now binds receipt `promotionId`, `attemptId`, and `outcome` to the durable reservation before persisting the signed receipt. APPLIED receipt signing requires full expected/candidate/target Git object IDs, a fully qualified target ref, and `readbackVerified=true`. Added regression coverage for missing readback, signature-domain separation, identity mismatch, durable replay and UNKNOWN reconciliation.

Scope remains intentionally bounded: no apply protocol handler dispatches this receipt yet; `readbackVerified` is a receipt contract assertion, not independently verified by this helper. No claim of Git CAS execution or Backend APPLIED transition. Exact-head CI for this latest commit has not appeared at the time of update. Local Python compilation/unit/temp-Git acceptance remains NOT_RUN. Earlier exact-head CI run `47488776875` failed all four jobs and logs were unavailable.


Latest exact-head Ops run `47489087498` for `0576b828203f254309145063c3ac1b8bd2d9b2f9` completed FAILURE in all four jobs: Bash deployment regression, JSON Schema, Python compilation and Python unit tests. Run exposes zero artifacts; job log downloads return BlobNotFound 404 and job-step details are empty. No root cause can be asserted; local Python acceptance remains NOT_RUN. Admin PR #374 latest exact-head run `47488352931` still has Typecheck/build failure and authenticated E2Es skipped; despite tee logs and an always-run artifact upload in the workflow, no artifacts or step details are available. Local frontend acceptance remains NOT_RUN.


## Promotion apply v2 receipt schema — 2026-12-05

Ops PR #104 latest head `f30c56c35bf756490776057e1a9f86c79fa8b232` adds `schemas/ai-dev-worker-promotion-apply-response-v2.schema.json`. The schema constrains v2 receipt identity, outcomes, Git object IDs, target refs, and responseAuth. APPLIED requires expected/candidate/target OIDs plus `readbackVerified=true`; CONFLICT and UNKNOWN have distinct required evidence. CI now validates the schema JSON and a Python unit test checks the outcome/readback contract.

Exact-head run `47489434694` completed FAILURE in all four existing jobs (Bash deployment regression, Python unit tests, Python compilation, JSON Schema). All four job log downloads returned BlobNotFound 404. Local Python compile/unit/schema acceptance remains NOT_RUN. No apply handler dispatch, CAS invocation, or independent readback is claimed; PR #104 remains Draft.


## APPLIED receipt derived from CAS readback — 2026-12-05

Ops PR #104 latest head `4eeef27f210383107e097b57b507bce11de3f76a` adds `promotion_apply_receipt_from_cas`. The helper accepts only the existing CAS primitive's `REF_PROMOTED_READBACK_VERIFIED` result, verifies observed target commit/tree exactly match candidate commit/tree, validates full Git OIDs and a safe branch ref, and derives signed receipt targetCommit/targetTree from the observed readback. The APPLIED signer now rejects unsafe branch refs rather than accepting any `refs/*` string. Added tests for successful derivation, mismatched observed commit/tree, non-verified CAS state, and unsafe refs.

Exact-head CI run `47489661963` was QUEUED at refresh; no pass claimed. Local Python compile/unit/temp-Git acceptance remains NOT_RUN. This is a receipt-construction guard only: no authenticated apply handler or protocol CAS dispatch is implemented. PR #104 remains Draft.

Exact-head follow-up: Ops run `47489661963` for `4eeef27f210383107e097b57b507bce11de3f76a` completed FAILURE in all four jobs (Bash deployment, Python compile, JSON Schema, Python unit). All job-log downloads returned BlobNotFound 404; cause and new-test execution are unknown. No CI pass claimed; local Python/temp-Git acceptance NOT_RUN. PR #104 remains Draft.


## Worker v2 protocol-dispatched promotion apply handler — 2026-12-05

Ops PR #104 exact head `1f501f33486085c5194c5a124dfb9bd3acc31159` adds a distinct HMAC request domain `ONEVUE_AI_DEV_WORKER_PROMOTION_APPLY_REQUEST_V2\n`, strict apply request validation, and dispatch for `workspace.promoteCandidateCas` without changing the isolated staging handler. The handler reserves `(promotionId, attemptId, request digest)` in the durable SQLite journal before side effects, invokes the existing `workspace_promote_candidate_cas` only for a new reservation, persists signed terminal receipts, returns exact terminal replays, and converts a pre-existing IN_PROGRESS attempt to UNKNOWN rather than automatically repeating CAS. Added apply request schema/CI JSON syntax validation and tests for successful CAS dispatch, terminal replay, IN_PROGRESS fail-closed behavior, and invalid signature rejection before journal/CAS.

Exact-head run `47489982385` completed FAILURE in all four CI jobs (JSON Schema, Python unit tests, Bash deployment regression, Python compilation). All job log downloads returned BlobNotFound 404; root cause and test execution remain unknown. Local Python compile/unit/temp-Git acceptance remains NOT_RUN. Backend must sign this request only after durable authorized intent and independently verify target HEAD/tree before APPLIED; those Backend steps remain outstanding. Ops PR #104 remains Draft.


Worker apply handler follow-up at Ops #104 HEAD `143e7bcb79cee779279ca7245beff2e34bd20772`: moved workspace registry resolution into the post-reservation guarded block so setup failures persist signed UNKNOWN terminal state; added regression coverage for missing registry and exact replay. No exact-head Actions run was visible at refresh; local Python compile/unit/temp-Git acceptance NOT_RUN. Backend independent readback/APPLIED persistence remains outstanding.

Exact-head Ops CI update for `143e7bcb79cee779279ca7245beff2e34bd20772`: run `47490144086` completed FAILURE in all four jobs (Bash deployment, Python compile, Python unit, JSON Schema). All log downloads returned BlobNotFound 404 and job steps were empty. Root cause/test execution unknown; local Python compile/unit/temp-Git NOT_RUN. No merge; PR #104 remains Draft.


## Apply v2 authorized candidate object binding — 2026-12-05

Ops PR #104 now requires `candidateCommit` and `candidateTree` in the signed `ONEVUE_AI_DEV_WORKER_PROMOTION_APPLY_REQUEST_V2` envelope and strict request schema. The handler forwards those persisted authorization values to the existing Git CAS primitive, which compares the candidate ref's actual commit/tree before `update-ref`; mismatches fail closed without moving the target ref. Added temporary-Git regression coverage for candidate commit replacement and tree mismatch. Exact Ops HEAD `12be133641f87cde7aabee7daa5f1bb973760584`; run `47490445526` completed FAILURE in all four jobs and all logs returned BlobNotFound 404. Local Python compile/unit/temp-Git acceptance NOT_RUN. Backend must source candidate object IDs from the persisted AUTHORIZED promotion row; Backend apply request signing and independent post-apply target readback are still outstanding.

Acceptance detail for Ops exact HEAD `12be133641f87cde7aabee7daa5f1bb973760584`: run `47490445526` completed FAILURE in JSON Schema, Python compile, Python unit and Bash deployment jobs. Every log download returned BlobNotFound 404; no failing command/test can be attributed. Local compile/unit/temp-Git NOT_RUN; no merge.


## 跨仓库状态纠正与最新进展（2026-12-05 15:10 +0800）

### AI Studio / AI 配置本地环境地址

- Admin PR #374 已由 GitHub 显示为 MERGED，merge commit：`7e62cf5993e0361e3d7430a08d7b5ba69b454349`。本轮回读确认当前 main 已包含 `AiLocalEnvironmentPanel`（文件 blob SHA `85332913b0825fec3db31944714307fbac54cb38`）、API 类型/调用、AI 配置页挂载、保存后扫描 E2E 和 ESLint 目标。
- PR #374 的 exact-head frontend-ci Run #2711（`47492012922`）Typecheck/build FAILURE，两个认证 E2E Job SKIPPED；base main commit `c4987f40a7d3e8856cf0c6b4f1a61d4c19cab7b7` 的 Run #2709（`47490738247`）同样 Typecheck/build FAILURE。两个 Run 的 Jobs API 无 steps/logs/artifacts，日志 BlobNotFound。不能据此归因于 PR 变更，也不能宣称通过。
- 从旧 base 创建的重建 PR #375 已确认与合并后的 main 重复（main 已包含相同组件、API、页面、测试和 lint 变更），已关闭未合并。后续以 main 上代码为准，先恢复可诊断的 TS/ESLint/Vite 验收，再执行认证 E2E。
- Backend 本地环境 API/controller/service/repository/probe 实现和 `AiLocalEnvironmentTargetRepositoryContextTest` 已存在于当前 Backend main。旧 PR #1366 仅剩一份落后 63 commits 的测试文件增量，main 已有同名测试且覆盖更多无效扫描元数据组合，故 #1366 已关闭未合并。此源码存在不等于 Maven/PostgreSQL/租户 A/B/SSRF 运行验收通过。

### Backend AI Runtime 架构守卫

- Backend PR #1378 当前 HEAD：`e33a232e44f1e4628908905d7fcde1446347b157`。修正了 AI Config fully-qualified import 检查正则，并将 V272 migration 写入目标校验收紧为精确目标集合。
- exact-head Run #8457（`47491696551`）仍 PENDING，Jobs API 返回空；架构守卫、Maven、PostgreSQL 均没有 PASS 证据。PR 保持 Draft。

### Ops Worker v2 Promotion Apply：前次差距描述已更新

- Ops PR #104 当前 HEAD：`12be133641f87cde7aabee7daa5f1bb973760584`。当前源码已经包含独立的 `handle_promotion_apply_request`，并由 protocol v2 的 `workspace.promoteCandidateCas` 分发到该 handler；不再是“只有 journal primitives、没有 Apply Handler”。
- 已有严格 Apply 请求字段校验、独立 HMAC 请求域、promotion/attempt/request digest 持久预留、调用既有 expected-old-HEAD CAS、candidate commit/tree 精确绑定、APPLIED/CONFLICT/UNKNOWN 终态持久化、独立签名响应域、终态回放和 IN_PROGRESS 防重放逻辑。
- Ops 测试源码覆盖成功 CAS、终态回放、并发/IN_PROGRESS replay、candidate commit/tree mismatch、invalid signature、workspace lookup failure、journal identity conflict、readback receipt signing。源码静态检查不是 Python/临时 Git 运行验收。
- PR #104 描述已更正为 Ops 侧 Apply Handler 实现；exact-head Run #1211（`47490445526`）四个 Job（JSON Schema、Python compile、Python unit、Bash deployment regression）全部 FAILURE。Base main Run #1185（`47378447435`）同样四个 Job 全部 FAILURE。两者均无 steps/logs/artifacts，不能归因于 PR，也不能标记通过；本地 Python/临时 Git NOT_RUN。
- Backend Issue #1377 的剩余缺口明确为：持久化 AUTHORIZED apply intent/outbox、专用 authenticated apply transport、请求签名构造和 Worker 响应签名验证、独立可信 target HEAD/tree readback/reconciliation，以及保留 V255 通用写拒绝的窄路径 APPLIED 持久化。Worker 签名 receipt 本身不得直接将 parent attempt 标记为 APPLIED。

### 验收总边界

- Admin #374 合并、Ops #104 Handler 源码存在、Backend #1378 修改提交，均不代表相关构建/测试通过。
- Frontend TypeScript/ESLint/Vite/Playwright、Backend Maven/JUnit/PostgreSQL、Ops Python/schema/Bash/temporary-Git 仍需获取可审计运行证据。
- AI Studio 媒体工作流与 AI Dev Worker/开发工作台保持独立推进，不互相作为完成条件。


## 后续验收与 Worker Apply 边界纠正（2026-12-05 15:20 +0800）

### 最新验收刷新

- Admin main 合并提交 `7e62cf5993e0361e3d7430a08d7b5ba69b454349` 对应 push Run #2712 / `47492211948`：Typecheck and build FAILURE；Authenticated AI Studio/video E2E 与 AI Dev isolation E2E 均 SKIPPED；Artifacts 为空，Jobs API 没有 steps/log URL。失败根因仍不可见。不能将其归因于本地环境配置面板，也不能认定通过。
- Backend PR #1378 exact-head Run #8457 / `47491696551` 仍 PENDING，Jobs API 返回空；没有架构守卫、Maven 或 PostgreSQL PASS 证据。
- Ops PR #104 exact-head Run #1211 / `47490445526` 四个 Job（JSON Schema、Python compile、Python unit、Bash deployment regression）全部 FAILURE，Artifacts 为空、logs/steps 不可用。Ops base main 的 Run #1185 同样四个 Job 全部 FAILURE，说明 base 也红，但不能证明 PR 分支正确。

### Ops PR 收敛

- Ops #104 标题已改为 `feat(ai-dev): dispatch signed Worker v2 promotion apply with durable outcomes`，当前仍 Draft/open，HEAD `12be133641f87cde7aabee7daa5f1bb973760584`。
- Ops #103 原本断言 Apply operation 必须未分发；该断言与 #104 已实现的 handler 矛盾，已关闭未合并。
- Ops #102 是定义协议的旧文档 PR，内容已被 #104 实现和 Backend #1377 剩余工作覆盖，已关闭未合并。
- #104 当前 branch 的 Ops CI workflow 已增加两个新 Apply JSON Schema 的 JSON 语法校验步骤；仍需解决 base CI 红灯并取得 exact-head 运行证据。

### Backend #1377 当前准确缺口

重新读取 Backend main 的 `AiDevWorkerProcessTransport`、`AiDevWorkerStdioFrameCodec`、`AiDevWorkerStageExecutionCoordinator`、`AiDevWorkerPromotionReceiptAcceptanceService` 后确认：
- 目前进程传输公开的 exchange 路径是 snapshot 与 promotion-stage；没有 promotion-apply exchange。
- Codec 只解码 STAGED receipt，没有 Apply receipt 的 framing/schema decode。
- Stage coordinator 只执行 Stage Outbox，并验证 STAGED receipt。
- Receipt acceptance service 仍只创建 AUTHORIZED promotion sub-ledger，不触发 Apply，也不改变 parent apply attempt 的 APPLIED 状态。
- 因此 Ops Apply Handler 已存在，但 Backend 尚不能安全调用它；Issue #1377 已新增精确的代码缺口和顺序：durable authorized Apply Intent/Outbox → 基于 intent 构造专用 Apply request → dedicated transport/codec → 独立 HMAC receipt verifier → independent target HEAD/tree readback/reconciliation → narrow trusted APPLIED persistence。

### AI Studio / Admin

- Admin 本地环境地址面板已在 main；前端 push Run #2712 仍 Typecheck/build FAILURE，认证 E2E 跳过。当前不创建重复 PR；优先从 runner 诊断恢复构建。
- 前端面板继续明确“服务端扫描”语义；localhost/127.0.0.1 指向服务端主机，桌面浏览器本机扫描需要独立受控 Local Agent。
- AI Studio 媒体生成链路与 AI Dev Apply 继续分离；本轮未将任何 AI Studio 运行时验收标记为通过。

所有上述 CI 均不能替代本地验收。Frontend TS/ESLint/Vite/Playwright、Backend Maven/JUnit/PostgreSQL、Ops Python/schema/Bash/temporary-Git 当前仍无本地 PASS 证据。


## Backend Apply 通信边界第一阶段（2026-12-05 15:35 +0800）

### 新增 Draft PR #1379

- PR: https://github.com/jake1012wj/onevue-webflux/pull/1379
- Branch: `feat/ai-dev-worker-promotion-apply-codec-20261205`
- Latest HEAD: `a07f283f61f0320fa01629b8f0d0dd2fe511d6b0`
- Base main: `4a924302305f136d0b00c4c54d42ca9825c6c61d`
- Compare: 11 commits ahead / 0 behind; 6 files changed.
- 新增 Apply 请求 strict JSONL 编码，校验 protocol v2、canonical UUID、project/workspace、目标 ref、expected HEAD、candidate ref/commit/tree、120 秒内 TTL 和 auth 字段。
- 新增 Apply Receipt strict bounded decode，按 APPLIED/CONFLICT/UNKNOWN 检查必需字段、promotion/attempt identity、拒绝额外字段；APPLIED 必须 readbackVerified=true 且 target commit/tree 与 candidate commit/tree 相等。
- 新增 `AiDevWorkerProcessTransport.exchangePromotionApply` 和独立 Apply transport seam。
- 新增 `AiDevWorkerPromotionApplyResponseVerifier`：采用 Worker 侧相同的独立 domain separator `ONEVUE_AI_DEV_WORKER_PROMOTION_APPLY_RESPONSE_V2\n`、trusted keyId、HmacSHA256、constant-time signature compare，并对 immutable expected binding 做检查。
- 新增 Codec 与 verifier 测试源码，覆盖 Apply request 编码/无效 target/TTL、APPLIED readback、UNKNOWN、attempt identity、extra field、无效 HMAC、candidate/target binding mismatch。
- PR 明确不包含生产 Apply coordinator、不从不可信 task/HTTP payload 生成请求、不包含 durable Apply Intent/Outbox、不包含 parent APPLIED persistence。下一阶段仍需先实现 durable authorized intent/outbox，再由其构造请求并调用 transport，之后独立读取 target HEAD/tree 并协调。

### #1379 验收状态

- Exact-head backend-ci Run #8460 / `47493859786` 已创建，状态 PENDING；Jobs API 当前返回空，Artifacts 为空。
- 本地 Maven/JUnit/PostgreSQL 未执行（NOT_RUN）。
- 源码回读确认分支无落后 main 的提交；没有运行通过证据，不合并，保持 Draft。

### 同期状态刷新

- Admin main push Run #2712 / `47492211948` 仍 FAILURE：Typecheck and build；AI Dev 与 AI Studio 认证 E2E 均 SKIPPED，Jobs API 无 logs/steps，Artifacts 为空。
- Backend PR #1378 Run #8457 / `47491696551` 仍 PENDING，Jobs API 无 jobs。
- Ops PR #104 Run #1211 / `47490445526` 四个 Job 均 FAILURE；Ops base main Run #1185 同样四个 Job 均 FAILURE。不能将基线红灯当作 PR 通过。


## Apply Intent / Outbox 安全约束细化（2026-12-05 15:26 +0800）

### Backend #1379 复核

- 最新 HEAD a07f283f61f0320fa01629b8f0d0dd2fe511d6b0，仍 Draft/open；Exact-head Run #8460 / 47493859786 状态 PENDING，Jobs API 返回空，Artifacts 为空。
- 复核确认 #1379 只提供 bounded JSONL 编解码、专用 Apply process exchange 和独立 HMAC receipt verifier；没有生产 coordinator、durable intent/outbox、请求 signer 或 APPLIED persistence。此边界必须保持，不能提前让 HTTP/task 路径触发 Apply。
- 已在 PR #1379 留下 review 说明：ExpectedBinding 必须由不可变持久化授权快照构造；Worker 的 UNKNOWN journal outcome 不能被误认为 Backend 已完成 target reconciliation。

### Issue #1377：持久化 Apply Intent / Outbox 约束

已补充详细实现约束：
- 唯一键绑定 (promotion_id, attempt_id)、request_id 和 request digest；同身份同 digest 才允许幂等回放，不同 digest 必须冲突。
- intent 必须从 persisted AUTHORIZED promotion row 生成，快照绑定 tenant/project/workspace/grant、target ref、expected HEAD、candidate ref/commit/tree、STAGED receipt digest 和有效期；不保存 HMAC secret。
- intent 与 outbox 原子提交；worker claim 使用 lease/version；过期 claim 只能恢复同一 intent，不得生成新 attempt/request identity。
- dispatch 后超时/进程死亡进入 UNKNOWN/reconciliation-required；不得盲目重试或标记 APPLIED。
- APPLIED 必须同时满足 Worker HMAC 验签、promotion/attempt/target/candidate 绑定、独立 target HEAD/tree readback，以及保留 V255 通用 SQL guard 的窄路径可信持久化。
- 计划验收包括 PostgreSQL tenant isolation、并发重复 claim、digest replay/conflict、lease recovery、crash-after-dispatch、UNKNOWN reconciliation、CAS conflict、伪造回执和数据库 guard。

### 最新验收状态

- Backend #1379 Run #8460：PENDING；Jobs/Artifacts 空；Maven/JUnit/PostgreSQL NOT_RUN。
- Backend #1378 Run #8457：PENDING；Jobs API 空。
- Ops #104 Run #1211：4 个 Job 全部 FAILURE（JSON Schema、Python compile、Python unit、Bash deployment）；无 steps/logs/artifacts；本地 Python/temporary-Git NOT_RUN。Base main 同样红，不证明 PR 正确。
- Admin main push Run #2712：Typecheck/build FAILURE；AI Studio/video 与 AI Dev isolation E2E SKIPPED；无 steps/logs/artifacts。Frontend 本地 TS/ESLint/Vite/Playwright NOT_RUN。

不合并未验收 PR；所有 SKIPPED、PENDING、NOT_RUN 均不计作 PASS。AI Studio 媒体工作流与 AI Dev Worker Apply 保持独立。


## Backend Apply Intent / Outbox 数据库切片（2026-12-05 15:35 +0800）

### Draft PR #1380

- PR: https://github.com/jake1012wj/onevue-webflux/pull/1380
- Branch: feat/ai-dev-worker-promotion-apply-intent-20261205
- HEAD: df3e5e14b223ad9ae23c58564c03a03d949d08ee
- Migration: onevue-system/src/main/resources/db/migration/V260__ai_dev_worker_promotion_apply_intent_outbox.sql
- 新增独立 `ai_dev_worker_promotion_apply_intent`：不可变租户/任务/提案/项目/工作区/grant/目标 ref/expected HEAD/candidate ref+commit+tree 快照；绑定 stage request ID；保存 STAGED receipt、authorization snapshot、canonical request 三类 SHA-256 digest；保存 expiry、version、observed target commit/tree、verified receipt digest 和状态。
- Insert trigger 锁定并核对现有 AUTHORIZED promotion、STAGED worker stage intent、PROMOTING parent attempt 的全部身份及 Git object binding，防止由调用方 payload 自行构造 intent。
- Update trigger 约束授权快照不可变、version 每次递增 1，并限制 AUTHORIZED/CLAIMED/OUTCOME_UNKNOWN/RECONCILIATION_REQUIRED/READBACK_VERIFIED/CONFLICT/FAILED/EXPIRED 转换。
- 新增独立 `ai_dev_worker_promotion_apply_outbox`，具有 owner/token/lease/attempt count、状态、request FK 与 readiness/expiry indexes。outbox 不保存 HMAC secret 或预签名 request，后续 dispatcher 必须从不可变 intent 派生签名请求。
- 增加 outbox 对 intent 的三列复合外键，确保 event 不能指向另一个 apply_request_id。
- 明确 `READBACK_VERIFIED` 只是该 Apply intent 的回读证据，不是 parent attempt 的 APPLIED；V255 generic APPLIED guard 保持不变。

### 验收状态

- Exact-head backend-ci Run #8462 / 47494672057：QUEUED；Unit tests、Alert adapter security smoke、PostgreSQL integration tests 均 QUEUED。不是 PASS。
- PostgreSQL migration apply/rollback、Maven/JUnit、并发、租户隔离、temporary-Git end-to-end 均 NOT_RUN。PR #1380 保持 Draft。
- 已在 Backend Issue #1377 和 PR #1380 留下后续约束：digest 必须基于 server-owned persisted authorization 与 verified STAGED receipt；claim 必须 owner+token+unexpired lease fencing；dispatch invocation 后超时进入 OUTCOME_UNKNOWN；不得绕过 V255。

### AI Studio / Admin 静态状态纠正

- 当前 Admin main recursive tree 明确存在 `src/pages/admin/AiStudioVersionsPage.tsx`，创作版本管理页面并非缺失。该页面实现服务端分页（page/pageSize/total）、版本收藏/最终版本标记、版本 lineage、依赖差异比较与历史工作流恢复。
- `doc/acceptance/AI_STUDIO_TABLE_PAGINATION_20261204.md` 记录了 AI Studio 模型资产服务端分页、模型 Agent/Provider 客户端分页、批次尝试历史与工作流依赖报告分页，以及长表滚动视口的静态实现核对；并记录模型资产 45 条/每页 20 条的 Playwright 回归源码。所有 TypeScript/ESLint/Vite/Playwright/真实 API 联调仍 NOT_RUN。
- Admin `frontend-ci.yml` 当前包含 Runner diagnostics、逐步 tee 日志和 always-run diagnostics artifact 上传；但 main Run #2712 对应 Job 仍 Typecheck/build FAILURE，两个认证 E2E SKIPPED，Jobs API 没有 steps/log URLs。需要等待下一次可诊断 runner 运行，不猜失败原因。
- Ops #104 Run #1211 仍四项 FAILURE（JSON Schema、Python compile、Python unit、Bash deployment regression），日志/steps/artifacts 不可用；本地验收 NOT_RUN。

AI Studio 媒体生成与 AI Dev Worker Apply 仍是独立工作线；静态实现存在不等于运行验收通过。

## Apply Intent V260 二次安全审查与 Stage Receipt Digest（2026-12-05 15:55 +0800）

### 新增代码（Backend PR #1380，仍 Draft）

- 最新已知 HEAD：008a8da52a7440c40c36decbe3352bee76ee5b51；PR #1380 当前 6 个文件变更。GitHub 对该最新 HEAD 尚未返回 workflow run；先前 Run #8465 对应更早提交，不能代表最新代码；Jobs API 返回空。
- V260 新增 `staged_receipt_sha256` 到既有 `ai_dev_worker_stage_intent`。旧 STAGED 记录保持可读，但没有 receipt digest 的历史行不能直接授权新的 Apply Intent，必须经过可信回执重新验证/回填。
- 新增 `AiDevWorkerVerifiedStageReceiptDigest`，使用长度前缀 UTF-8 字段和固定宽度数值编码，对 verifier 产出的完整 Stage Receipt 做确定性 SHA-256；包含请求/Promotion/attempt 身份、租户/任务/提案/项目/工作区/grant、target/expected HEAD、candidate ref/commit/tree、patch、changed paths、stagingId/diffStat 和时间戳。
- 正常 Stage `markStaged` 成功路径与 OUTCOME_UNKNOWN 人工 reconciliation 成功路径都持久化同一 canonical digest；Apply intent INSERT trigger 必须验证 `stage_receipt_sha256 = NEW.staged_receipt_sha256`，并额外绑定 promotion.request_id = stage_request_id，防止同一 promotion/attempt 的错误 Stage request 被复用。
- 修复 Apply Intent 状态机与 outbox 不一致：新增 RETRY，允许 CLAIMED -> RETRY -> CLAIMED；移除错误的 CLAIMED -> AUTHORIZED 回退路径。
- 新增 Git object format 一致性约束：expected HEAD、candidate commit/tree、observed target commit/tree 必须使用相同长度（SHA-1 或 SHA-256）。
- 新增 `AiDevWorkerVerifiedStageReceiptDigestTest`，验证 digest 确定性以及 request/candidate 变更会改变 digest；更新 migration static contract test 检查 request/digest/state/parent 绑定和不绕过 V255。

### 当前真实验收边界

- 以上为 GitHub 源码提交，未在本地运行 Maven/JUnit/PostgreSQL；digest 单测和迁移静态测试均 NOT_RUN。
- 最新 HEAD `008a8da...` 尚无可见 workflow run；Run #8465 对应先前 HEAD，Jobs API 为空，不得标为 PASS。
- V260 仍需在 disposable PostgreSQL 执行 migration、rollback/forward、租户隔离、错误 Stage digest 拒绝、request mismatch 拒绝、retry/lease 并发和历史 STAGED null digest 拒绝测试。
- PR #1379 已 CLOSED，未合并；不得依赖它的代码已进入 main。Apply codec/transport/verifier 后续需从 main 重新整理为新的独立 PR，或者在新的后续分支内以可审查提交重新引入。

此轮重点先把 Stage Receipt 的可信来源持久化，再开始 Apply Intent service；避免仅存 candidate IDs 而无法证明其对应哪个已验签回执。
## V260 迁移语法修复、Stage Receipt 不可变约束与干净分支重建（2026-12-05 16:10 +0800）

### 二次审查发现并修复的问题

- 发现此前插入 staged_receipt_sha256 的 ALTER TABLE 约束在源码中与后续注释拼接，正则表达式缺少闭合引号/括号；已修复为完整 CHECK (staged_receipt_sha256 IS NULL OR staged_receipt_sha256 ~ '^[a-f0-9]{64}$')。
- 发现 V256 原有 Stage Intent update trigger 的 identity tuple 不包含新 receipt digest，意味着 digest 原本可被后续更新覆盖。V260 现在 CREATE OR REPLACE FUNCTION guard_ai_dev_worker_stage_intent_update()：仅允许在 CLAIMED -> STAGED 或 OUTCOME_UNKNOWN -> STAGED 的受信任成功转换中，从 NULL 写入合法 digest；进入 STAGED 后 digest 不可变；任何进入 STAGED 的转换都必须提供 digest。
- 历史 STAGED 行仍可读取，但没有 digest 的历史记录不能授权新 Apply；必须经过受信任的 Stage 流程重新建立证据，不允许事后直接回填字段。
- 重写 AiDevWorkerPromotionApplyIntentMigrationTest，消除一次编辑产生的重复/损坏源码；当前静态测试覆盖 SQL 列声明、digest guard、精确请求绑定、父级状态、RETRY 生命周期、Git object format 和 V255 不被绕过。
- 本轮仍没有本地 PostgreSQL/Maven/JUnit 执行，源码检查不能替代数据库验收。

### PR 分支纠偏

- 原 PR #1380 曾在后续提交尚未进入 PR head 时被关闭；重新打开后发现原分支相对当前 main 落后 16 个提交且存在分叉。
- 为避免把旧分支冲突带入后续开发，已从当前 main 新建干净分支 feat/ai-dev-worker-promotion-apply-intent-clean-20261205，仅重新应用 6 个变更文件。
- 新 Draft PR #1381：https://github.com/jake1012wj/onevue-webflux/pull/1381
- 新分支与 main 比较结果：ahead 6 / behind 0，六个文件均为预期变更；#1380 已关闭（未合并），作为旧分支归档。
- PR #1381 exact-head Run #8475 / ID 47495936709 已进入 QUEUED；不得标记 PASS。PostgreSQL migration、rollback、Maven/JUnit、并发、租户隔离和 temporary-Git E2E 仍 NOT_RUN。


## V260 重复 SQL 定义清理与候选绑定冻结（2026-12-05 16:25 +0800）

### 本轮发现与修复

- 对 PR #1381 的 V260 做完整文本结构审查时，发现 Apply Intent / Outbox SQL 块被重复写入 8 次；该文件此前的“迁移静态检查”没有覆盖定义重复问题，因此不能认为迁移可执行。
- 已重建 V260 文件：保留单份 Stage Receipt digest ALTER + Stage update trigger，并仅保留一份 Apply Intent table、insert/update trigger functions 和 Apply Outbox table。文件从约 120 KB 收敛到约 17.7 KB。
- 修复 Stage candidate tuple 的另一个不可变性缺口：candidate_ref/commit/tree 只能从全 NULL 在 CLAIMED 或 OUTCOME_UNKNOWN -> STAGED 的同一可信转换中一次性写入，且必须同时存在已验证 Receipt Digest；此后 candidate tuple 和 digest 均不可变。
- 静态迁移测试增加唯一性断言：Apply Intent table、Outbox table、insert trigger function、update trigger function 均必须在 SQL 中只出现一次；增加 candidate binding immutable 断言。
- 当前 GitHub 源码结构核对结果：Intent table 1、Outbox table 1、insert function 1、update function 1、Stage update function 1；Stage Receipt 正则未发现之前的截断拼接残留。

### PR 与验收

- Backend PR #1381 最新 HEAD：d55468e9c3941012d800f5435ba6af7dde5eb77e；Draft，GitHub 当前显示 mergeable=true。
- Exact-head Run #8478 / ID 47496349023 为 PENDING，Jobs API 暂时为空；此前 Run #8475 是更早 HEAD，不能替代本次验收。
- 本轮未执行 PostgreSQL/Flyway、Maven/JUnit 或本地 SQL parser；静态结构检查不是数据库迁移验收。
- Admin Run #2712 仍 Typecheck/build FAILURE，AI Studio 与 AI Dev E2E SKIPPED；Ops Run #1211 四个 Job 均 FAILURE。Jobs API 未提供 steps/log URLs，artifacts 为空。

本轮阻断继续扩展 Apply Service：先让 V260 在 PostgreSQL 真实执行，并补上合法/非法状态和租户隔离集成测试。


### Admin / Ops CI 重跑补充证据（2026-12-05 16:28 +0800）

- 已对 Admin Run #2712 和 Ops Run #1211 的失败 Job 发起 rerun（attempt 2）。
- 两边 attempt 2 仍然在 2 秒内完成失败；Job API 的 steps 均为空，runner_id=0、runner_name 为空，Artifacts API total_count=0。
- Admin Typecheck/build 仍 FAILURE，两个自托管认证 E2E 仍 SKIPPED；Ops JSON Schema、Python compile、Python unit、Bash regression 四项仍 FAILURE。
- 这进一步说明失败发生在可见步骤执行之前或 runner/job 初始化阶段；当前没有日志足以确定具体基础设施原因，不能归因于 PR 功能代码，也不能当作通过。下一步需要恢复可运行 runner / 诊断日志，之后再重跑。
- Backend PR #1381 exact-head Run #8478 仍 PENDING，Jobs API 当前为空。


## V260/V270 迁移版本冲突与 V274 增量升级修复（2026-12-05 16:45 +0800）

### 本轮关键发现

- 主线并非停留在 V269：已存在 V260 Worker dispatch permission、V270 ComfyUI runtime versioning、V271 provider runtime pin、V272 local environment scan permissions，以及 V273 Apply Intent/Outbox 初始迁移。
- 因此此前 PR #1381 使用 V260、随后调整为 V270 均与主线迁移版本冲突；且 V273 已经创建 Apply Intent/Outbox 表。仅改文件名不足以修复，重新创建表也会导致重复对象失败。
- 已将 PR #1381 迁移改为 V274 V274__ai_dev_worker_promotion_apply_intent_stage_receipt_digest.sql，以 V273 已有表结构为基础做增量升级，不再创建 Apply Intent / Outbox 表。
- V274 当前只做：Stage intent 增加 verified receipt digest；替换 Stage intent update guard，使 Candidate tuple 与 Digest 只能在可信 STAGED 转换时一起写入；扩展 V273 Apply Intent state CHECK 以允许 RETRY；增加 Git object format / conflict evidence CHECK；使用 CREATE OR REPLACE FUNCTION 更新已有 Apply Intent insert/update trigger 函数，insert guard 会把 Stage intent 持久化 digest 与 Apply Intent digest 精确比较。
- 迁移测试同步改为验证 V274 增量升级、禁止重复 CREATE TABLE、核对 promotion/stage/parent 精确绑定及 digest 比较。
- 源码静态核对：V274 不再 CREATE TABLE Apply Intent/Outbox；三处函数定义各一份；测试资源路径为 V274。尚未运行 PostgreSQL/Flyway，尚未证明 unnamed state CHECK 约束名、历史数据约束可验证性和 trigger replacement 在真实数据库中无误。

### 当前验收

- PR #1381 最新 HEAD：da23b820f49e7e020e4b9640ab72d6bf7c42c194，Draft/open。
- Exact-head Run #8484 / ID 47497068986：PENDING，Jobs API 空。不要把早期 HEAD 的 Run 作为最新验收。
- Admin Run #2712 attempt 3：Typecheck/build FAILURE，两个认证 E2E SKIPPED；步骤数 0、runner_id 0、无 runner 名称、Artifacts 0。
- Ops Run #1211 attempt 3：四个 Job FAILURE；步骤数 0、runner_id 0、无 runner 名称、Artifacts 0。
- Admin/Ops CI 的具体失败根因仍未知；失败在可见步骤之前，不能据此判断 PR 代码失败，也不能算通过。

### 下一步阻断

1. 对照 V273 的真实约束名确认 V274 DROP CONSTRAINT；在 PostgreSQL 上验证 CHECK 增补是否受历史行影响。
2. Flyway 从 V269 -> V273 -> V274 全链路迁移验证，验证重复升级、事务回滚和约束拒绝。
3. 运行 Stage Dispatcher / reconciliation 单测，验证 Receipt Digest 字段绑定和 Candidate tuple 原子持久化。
4. 在上述验收通过前，继续保持 PR #1381 Draft，不扩展 Apply dispatch/transport/verifier/APPLIED。


## Stage Receipt Digest 全字段绑定测试增强（2026-12-05 17:05 +0800）

- Backend PR #1381 增加 AiDevWorkerVerifiedStageReceiptDigestTest.digestBindsEveryVerifiedReceiptField。
- 测试逐项改变 request/promotion/attempt UUID、task/proposal/tenant/project、workspace/grant、target ref、expected HEAD、candidate ref/commit/tree、patch SHA-256、changed paths、staging ID、diff stat、startedAt、finishedAt，并要求每个变体 digest 都与基准不同。
- 原有 deterministic + request/candidate binding 测试保留。
- 新 HEAD fd7033d34cca27e33f541e159772cb4f1722722f，exact-head Run #8485 / ID 47497470953 当前 PENDING，Jobs API 返回空。
- Admin Run #2712 attempt 3 仍 Typecheck/build FAILURE、认证 E2E SKIPPED；Typecheck/build job steps=0、runner_id=0、runner_name 为空。
- Ops Run #1211 attempt 3 四项 FAILURE，全部 steps=0、runner_id=0、runner_name 为空。
- 仍未执行 Maven/JUnit、Flyway/PostgreSQL、temporary-Git E2E。该测试仅源码提交，不能标记通过。
- 额外核对 V273 已有 Apply Intent 表自身的 staged_receipt_sha256 NOT NULL 字段；V274 增加的是 Stage Intent 的持久化 digest，并在 Insert Guard 中精确比较两者。V273 的 state inline CHECK 对应 PostgreSQL 默认名 ai_dev_worker_promotion_apply_intent_state_check（待真实 DB 验证）。
- 风险待验证：V274 新增的 CONFLICT evidence CHECK 会验证历史 Apply Intent 行；若已有 CONFLICT 行缺少 observed_target_commit，迁移可能失败。需要 PostgreSQL fixture / migration rehearsal 验证，必要时采用兼容历史数据的迁移策略，不能假设无历史行。


## Legacy-safe V274 evidence constraints and final head refresh（2026-12-05 17:12 +0800）

- V274 的 Git object format 与 CONFLICT evidence CHECK 改为 NOT VALID：PostgreSQL 会对新 INSERT/UPDATE 强制检查，但迁移不会因为历史 Apply Intent 行不满足新增 CHECK 而直接失败。历史异常行仍需单独审计/修复后再 VALIDATE CONSTRAINT；未验证不等于历史数据已通过。
- 修正冲突约束 SQL 的括号位置，确保 NOT VALID 位于 CHECK (...) 之后。
- Migration static test 增加 NOT VALID 契约断言。
- Stage Receipt digest 单测现在对每个 verifier receipt 字段分别构造变体：request/promotion/attempt、task/proposal/tenant/project、workspace/grant、targetRef/expectedHead、candidateRef/commit/tree、patch digest、changed paths、stagingId、diffStat、startedAt/finishedAt；要求每个变体均改变 digest。
- 最新 Backend PR #1381 HEAD a785f8a21c61340db99bbf565987c6fa5d85ccad；Exact-head Run #8487 / ID 47497658554 为 PENDING，Jobs API 空。PR 仍 Draft，未合并。
- 当前六个变更文件仍仅涉及 Worker Stage receipt persistence / digest、V274 incremental migration 与对应单测。
- PostgreSQL/Flyway、Maven/JUnit、temporary-Git E2E 仍 NOT_RUN；NOT VALID 是迁移兼容策略，不是历史数据验证结果。


## PR #1381 closure status correction（2026-12-05 17:18 +0800）

- Latest GitHub metadata reports PR #1381 CLOSED with merged=false; latest head remains a785f8a21c61340db99bbf565987c6fa5d85ccad.
- Exact-head Run #8487 / 47497658554 is still PENDING with no jobs. The V274 incremental migration and digest hardening are not in main. Do not refer to #1381 as Draft/open, and do not reopen automatically. Any continuation must start from current main on a fresh branch.


## PR #1382 clean rebuild: V274 trigger-only correction（2026-12-05 17:36 +0800）

- PR #1381 已 CLOSED 且未合并；本轮没有重新打开它，而是从当前 Backend main `54433cd5ece97ae9d7d3a4ddc14c5d63a35c3b42` 创建干净分支 `fix/ai-dev-apply-intent-v274-incremental-20261205`，新建 Draft PR #1382。
- 复核 main 的 V273 发现其已经执行：`ADD COLUMN staged_receipt_sha256`、创建 Apply Intent 与 Outbox、定义包含 RETRY 的状态 CHECK、Git object format CHECK、CONFLICT evidence CHECK。
- 旧 V274 再次 ADD Stage digest 列，并重复 ADD 已存在的 Git object format/CONFLICT constraints；这会导致重复 DDL/迁移失败风险。现已从 V274 删除重复列、表、约束及状态约束 DROP/重建语句。
- 新 V274 仅 `CREATE OR REPLACE` 三个已有 trigger functions：Stage update guard 增加 candidate ref/commit/tree 与 verified receipt digest 同步写入及不可变保护；Apply insert guard 校验 AUTHORIZED promotion、STAGED receipt、task/proposal/workspace/grant/candidate 精确绑定和 PROMOTING parent；Apply update guard 保持授权快照不可变并约束状态转换。
- Migration test 改为明确区分 V273 schema owner 与 V274 trigger-only upgrade，并断言 V274 不重复 ADD COLUMN、CREATE TABLE、ADD CONSTRAINT 或 DROP state constraint。
- PR #1382 HEAD `2bd870cbf99c909e110238764d7e89b5ed40eab9`，Run #8490 / ID `47499181086` 初始状态 QUEUED；PR Draft/open、未合并。Maven/JUnit、Flyway、PostgreSQL migration chain、constraint negative acceptance 仍 NOT_RUN。
- 重要更正：此前文档曾把 V274 描述为补充 Stage digest / Git object / conflict constraints；对照当前 main V273 后，这些 schema 已在 V273 存在。新 PR #1382 是唯一修正后的候选，不要继续引用 PR #1381 旧版 V274。


## PR #1382 latest acceptance status（2026-12-05 16:34 +0800）

- PR #1382 exact HEAD `2bd870cbf99c909e110238764d7e89b5ed40eab9`；Run #8490 / `47499181086` 仍 QUEUED，Unit tests、PostgreSQL integration tests、Alert adapter security smoke 三项均 queued，Artifacts 0。
- 静态对照再次确认 V273 已拥有 Stage Receipt Digest、Apply Intent/Outbox 表、RETRY 状态及 Git object format / CONFLICT evidence checks。V274 不重复 schema DDL，仅替换 Stage update、Apply insert、Apply update 三个已有 trigger functions。
- 对比 V273 与 V274 的 Stage trigger function：V274 增加 Candidate Ref/Commit/Tree 与 verified receipt digest 同步转换保护；V273 原函数不包含同等完整 candidate tuple 约束。
- Maven/JUnit、Flyway 全迁移链、PostgreSQL 正反例验收仍 NOT_RUN；PR 继续 Draft。


## PR #1382 trigger attachment regression guard（2026-12-05 16:36 +0800）

- 新增 migration source test：确认 V256 已创建 Stage Intent Update Trigger 并绑定 `guard_ai_dev_worker_stage_intent_update()`；V273 已创建 Apply Intent Insert/Update Triggers 并绑定对应函数；V274 不得再 `CREATE TRIGGER`。
- 该测试防止后续误以为 `CREATE OR REPLACE FUNCTION` 自动建立触发器，也防止重复创建 trigger 对象。
- 最新 Backend PR #1382 HEAD `c9d2c766fc9a1731415261af54cf76be2c6ca5d2`；exact-head Run #8491 / `47500018828` 为 PENDING。Maven/JUnit/PostgreSQL/Flyway 仍 NOT_RUN，PR Draft。
