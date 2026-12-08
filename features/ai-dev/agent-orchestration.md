# AI Dev：Agent 角色与开发工作流编排

- feature_key: `ai-dev.agent-orchestration`
- module: `ai-dev`
- status: PLANNED_OR_PARTIAL (configurable role model is a product requirement; actual menu/API state must be verified)
- menu_key / route / component: UNKNOWN
- source: AI Dev product boundary and project requirements; exact source SHA NOT_VERIFIED

## 目标
通过可配置角色协同完成 Java 开发任务，角色包括需求分析、代码编写、验收/评审和测试；编排与工具授权必须可控。

## 角色配置边界
- 需求分析模型
- 代码编写模型
- 验收/评审模型
- 测试模型
- 每个角色记录 provider/model、能力约束、上下文/输出限制、超时与回退策略；凭证由平台公共配置提供，不在 AI Dev 重复管理。

## 编排依赖
MCP 配置、插件配置、向量数据库配置、项目工作区配置和受控 Worker。每种工具必须声明权限、输入输出 schema、租户范围、审计和失败策略。

## 安全约束
Agent 默认无 Shell/网络/Git 写入权限；通过明确授权和隔离 Worker 执行。模型输出不能直接作为已验收结果或可信 Runner 证据。

## 验收
角色隔离、模型切换、MCP/插件授权、工具 schema、超时/取消、上下文隔离、审计、拒绝越权、失败恢复和多 Agent 并发。

## 待核实
实际 Agent/工作流菜单、配置持久化实体/API、MCP/插件/向量库集成现状及当前验收证据。


## 2026-12-02 source reconciliation — current scope is PARTIAL, not merely planned

Verified against Backend main source:

- Agent profile domain exists in `AgentController/AgentService/AgentDtos`; supported role codes are `PLANNER`, `DEVELOPER`, `REVIEWER`, `TESTER`, `REFLECTION`. Agent records have a tenant-scoped modelRoute/systemPrompt/enabled flag and versioned update semantics. This is profile/configuration CRUD, not proof that all five roles are fully orchestrated in a production task graph.
- Seven stage model routes exist: `REQUIREMENT_ANALYSIS`, `PLAN_DESIGN`, `CODE_IMPLEMENTATION`, `CODE_REVIEW`, `TEST_DESIGN`, `TEST_EXECUTION`, `ACCEPTANCE_ANALYSIS`. Task runtime resolution reads the immutable task snapshot and fails closed if a stage route is absent. Current snapshot contract is stageRoutes-only; it does not yet bind the full MCP/plugin/vector/workspace authorization graph.
- Versioned workflow definitions and DAG validation/update APIs exist. This is workflow-definition persistence, not a claim that arbitrary workflow nodes can execute with unrestricted tools.
- MCP server registry, versioned tool manifests and tool grants/audit domain exist; plugin and vector-store registries exist. These are configuration/manifest/authorization building blocks. Existing registries and UI deliberately expose `executionEnabled=false`; no claim of live plugin invocation, MCP discovery or vector indexing/retrieval is permitted without trusted Worker acceptance.
- Frontend has a dynamic configuration center at the AI Dev Agents navigation route. The authenticated E2E `e2e/ai-dev-configuration-center.spec.ts` uses mocked API responses for CRUD/UI behavior; it is not live backend integration evidence.
- Therefore current feature status: **PARTIAL — profile and stage-route configuration, workflow definitions and resource registries exist; end-to-end multi-agent execution and full task snapshot-bound resource authorization remain incomplete**.

### Remaining implementation slices
1. Consolidate Agent profile role assignment with stage route resolution; ensure each stage actually invokes the configured profile/model and records provenance.
2. Extend immutable task runtime snapshots to include authorized MCP tool manifest versions/grants, plugin versions/capability scopes, vector-store references and project workspace binding; no secret material.
3. Implement trusted Worker discovery/invocation only behind explicit grant + schema + side-effect policy gates; keep disabled by default.
4. Implement project workspace binding and path validation on the trusted Runner side; reject traversal and symlink escapes.
5. Replace frontend mocked-only config-center coverage with authenticated API E2E against real backend and disposable PostgreSQL.
6. Record exact-head local Maven/Flyway/PostgreSQL and Ops Runner evidence; hosted CI is supplemental, not a substitute for local acceptance.


## 2026-12-02 — Mainline E2E race retry status

- Main merge SHA `25f149102f499036f5c44096c3239f5298bfa1b3` passed Typecheck/build and AI Studio/video E2E.
- AI Dev navigation/configuration/MCP grant suite passed 21 with 2 skipped. Proposal/request race suite first attempt passed 14, skipped 1, failed 1 at login setup for the final revocation-close test: POST `/auth/session/login` response was not observed within 120 seconds. The test never reached the revocation race assertion.
- Selective rerun of the failed job is active. Treat as an unresolved authenticated E2E setup flake until retry evidence determines whether it reproduces. Do not classify as product behavior PASS or change the test to skip.
- The feature remains PARTIAL for full end-to-end orchestration: existing Agent profile and stage route configuration do not prove production multi-agent task execution or snapshot-bound MCP/plugin/vector/workspace authorization.


### 2026-12-02 — Mainline selective retry result

- Frontend main push run `46816504830`, merge SHA `25f149102f499036f5c44096c3239f5298bfa1b3`, attempt 2 completed SUCCESS across all three jobs.
- AI Dev navigation/configuration/MCP suite: 21 passed, 2 skipped. Proposal/request race suite: 15 passed, 1 skipped. The one login-response timeout from attempt 1 did not reproduce on selective retry; retain it as a transient E2E login/session setup flake, not a confirmed product defect.
- AI Studio/video E2E also PASS on main. This confirms the merge SHA's hosted mainline E2E, but local Playwright and live external-provider tests remain NOT_RUN.


## 2026-12-02 — Agent profile / stage route runtime mismatch confirmed

A focused source trace found a concrete orchestration gap to fix before claiming role-specific model selection:

- `TaskPlanningService.plan` loads `AgentService.runtimeConfig(PLANNER)`, but only consumes `systemPrompt()`; it resolves `PLAN_DESIGN` from the immutable stage-route snapshot and invokes inference with that stage route.
- The Agent profile's `modelRoute()` is not used in this execution path.
- `TaskRuntimeConfigSnapshotService.validateSnapshot` validates `stageRoutes` and other resource arrays, but has no Agent profile snapshot section. Thus task execution does not carry a versioned immutable profile binding/provenance for the PLANNER role.
- This means the configured PLANNER profile can contribute live prompt guidance, while its modelRoute field does not select the actual model. It also means the role prompt can change after task creation unless separately copied elsewhere.

Status: confirmed source-level mismatch, not yet fixed. Do not advertise Agent profile modelRoute as an effective per-role model selector. Next implementation slice: define one canonical role-to-stage binding; snapshot profile ID/version, role, prompt digest and resolved provider route (no secret material) at task creation; make planning consume that immutable binding; add tests proving profile version/model route are honored and cannot drift after task creation. Apply the same explicit mapping to DEVELOPER, REVIEWER and TESTER stages before claiming full orchestration.


## 2026-12-02 — Runtime role/model mismatch audit recorded

- Confirmed `TaskPlanningService` reads the PLANNER Agent profile but only consumes its system prompt; actual model selection comes from the task's PLAN_DESIGN stage route.
- Agent profile modelRoute is currently not effective in that path, and task runtime snapshots do not include a versioned Agent profile binding.
- Recorded the required follow-up: canonical role-to-stage mapping, immutable profile ID/version/prompt digest and resolved route provenance in task snapshot, then apply to Planner/Developer/Reviewer/Tester with tests. No source fix claimed yet.


## 2026-12-02 — Task-time Agent Profile snapshot implementation opened

Backend PR #1124: https://github.com/jake1012wj/onevue-webflux/pull/1124

- Branch `feat/ai-dev-agent-profile-task-snapshot-20261202`, base main `cdd70b76b479f7baaa9253fc6cd134cf62542264`, exact HEAD `bcdd8805f2e53195417054cb2c0ecab4fd1c30b3`.
- New tasks now capture runtime snapshot version 3; existing version 2 documents remain valid because `agentProfiles` is optional in the reader.
- Captures the effective latest enabled profile per role, matching AgentService's updated_at/id ordering. Captured fields: profile ID/key/role, model route, system prompt, MD5 prompt digest, enabled flag and profile version. Secret material and Secret references are excluded.
- Snapshot reader validates role enum, one effective profile per role, positive ID, non-negative version, model route syntax, prompt bound and digest format.
- Adds focused snapshot validator unit coverage.
- Exact-head CI run `46820986035` is queued/in progress; local Maven/PostgreSQL NOT_RUN.
- Important boundary: this PR only makes immutable role configuration available in the task snapshot. It does not yet make stage execution consume profile modelRoute/prompt. Follow-up must wire PLANNER first, then DEVELOPER/REVIEWER/TESTER, and test config drift after task creation.


## 2026-12-02 — PLANNER execution now consumes frozen task role binding

- Backend PR #1124 progressed beyond metadata capture. The production Spring constructor injects TaskRuntimeConfigSnapshotService; Planner reads the PLANNER profile prompt and model route from the task's immutable snapshot.
- PLANNER profile modelRoute overrides the PLAN_DESIGN stage modelRoute; stage temperature, maxOutputTokens, and contextBudgetTokens remain from the snapshotted stage route.
- Plan metadata now records the effective route used for inference, avoiding a mismatch between actual inference route and persisted plan provenance.
- Focused unit test fixture supplies a frozen PLANNER profile and asserts both the prompt guidance and model route used by inference.
- Exact PR HEAD `c1b77529a84b11fac7a01a55b502ff45f094b1f5`. Latest workflow observed before final HEAD was pending on prior commit; exact-head CI must pass before acceptance. Local Maven NOT_RUN.
- Legacy package-private constructors remain only for existing unit test compatibility; production Spring wiring uses the snapshot-backed constructor.
- Remaining: config-drift integration test, then wire DEVELOPER/REVIEWER/TESTER and ensure every stage uses its role snapshot.


## 2026-12-02 — Role execution audit after Planner wiring

Source baseline: backend PR #1124 exact HEAD `c1b77529a84b11fac7a01a55b502ff45f094b1f5`.

- `TaskPlanningService`: production path reads PLANNER prompt and modelRoute from the immutable task snapshot. This is the only audited role execution path currently consuming `agentProfiles`.
- `TaskImplementationProposalService`: already reads the task runtime snapshot, but its `CODE_IMPLEMENTATION` route is still built from `stageRoutes.CODE_IMPLEMENTATION`; DEVELOPER profile prompt/modelRoute are not consumed.
- `TaskCodeReviewService`: resolves `CODE_REVIEW` directly through `StageModelRouteService.resolveForTask`; REVIEWER profile snapshot is not read.
- `TaskTestDesignService`: resolves `TEST_DESIGN` directly through `StageModelRouteService.resolveForTask`; TESTER profile snapshot is not read.
- `TaskStageAnalysisService`: resolves `REQUIREMENT_ANALYSIS` directly from stage route. Whether this belongs to PLANNER or a distinct requirements-analysis role must be made explicit in the canonical mapping before wiring.
- Therefore current verified execution coverage is PLANNER only; DEVELOPER, REVIEWER and TESTER remain NOT_IMPLEMENTED at execution boundary. Merely capturing profile data is not proof of role-specific model selection.
- Next implementation slice: shared snapshot-backed role binding resolver, then wire DEVELOPER/CODE_IMPLEMENTATION, REVIEWER/CODE_REVIEW and TESTER/TEST_DESIGN. Preserve stage generation parameters and stage version; only role model route overrides stage model route. Add frozen-prompt/model-route tests for each role and task-creation config-drift integration coverage. Keep TEST_EXECUTION separate until an actual inference service is identified.

No source changes to those three services are claimed in this audit.


## 2026-12-02 — Developer / Reviewer / Tester frozen role binding implementation opened

Backend PR #1125: https://github.com/jake1012wj/onevue-webflux/pull/1125

- Stacked on PR #1124 branch `feat/ai-dev-agent-profile-task-snapshot-20261202`; exact base SHA `c1b77529a84b11fac7a01a55b502ff45f094b1f5`.
- Adds `TaskAgentProfileBinding`, a shared resolver that reads only `agentProfiles` from the task snapshot. When a matching role is absent (legacy snapshot), it preserves the captured stage route and uses no role prompt.
- DEVELOPER → CODE_IMPLEMENTATION now uses the frozen Developer modelRoute and appends bounded frozen systemPrompt guidance.
- REVIEWER → CODE_REVIEW and TESTER → TEST_DESIGN now load the task snapshot and use their frozen modelRoute/systemPrompt.
- All three retain stage temperature, maxOutputTokens, contextBudgetTokens and route version; only modelRoute is role-overridden.
- Adds focused tests for role route override, stage parameter preservation and legacy fallback.
- Exact initial PR run `46823383551` was created for earlier head `7fa558efa3faca18b6a09a94d3250b5e50acf359`; after a follow-up cleanup commit, current PR head is `f153ddb055e110fb990205a754f0e679673f18ce`. Current-head CI has not yet been verified. Local Maven/PostgreSQL NOT_RUN.
- This is source implementation, not accepted completion. Config-drift PostgreSQL coverage remains outstanding; REQUIREMENT_ANALYSIS and TEST_EXECUTION role mapping remain unresolved.


### 2026-12-02 — PR #1125 exact-head workflow registration

- Current PR #1125 HEAD `f153ddb055e110fb990205a754f0e679673f18ce`; exact-head workflow run `46823481998` is PENDING with no jobs exposed yet.
- Earlier run `46823383551` belongs to superseded head `7fa558efa3faca18b6a09a94d3250b5e50acf359` and must not be used as acceptance evidence for current HEAD.
- Source wiring is in place for DEVELOPER, REVIEWER and TESTER, but acceptance remains NOT_VERIFIED pending exact-head CI and local Maven/PostgreSQL.


## 2026-12-02 — Current main refresh and task-time config drift integration coverage

- Backend PR #1123 merged to main at merge commit `de3b417f3c0dcc1f92b2ee755cb98b4a94264ad3`.
- PR #1124 was transplanted onto current main to remove the stale/diverged base. New base `de3b417f3c0dcc1f92b2ee755cb98b4a94264ad3`, current HEAD `8ff3d5869ddd7ebff8f2906a0d29bca5af533db3`. GitHub reports mergeable=true; exact-head run `46824666327` PENDING.
- PR #1125 was rebased as a clean one-commit delta on the refreshed #1124 head. Base `8ff3d5869ddd7ebff8f2906a0d29bca5af533db3`, current HEAD `8262eec676c7e559786cad067c3983e321b2295c`; GitHub reports mergeable=true; exact-head run `46824708424` PENDING.
- Added `TaskAgentProfileSnapshotDriftPostgresIT`: creates a task with DEVELOPER profile v4, updates the live profile to v5, creates a second task, and asserts the first task snapshot retains old route/prompt/version while the second captures the new values.
- Local Maven/PostgreSQL remains NOT_RUN. Integration test source is added but is not accepted until the exact-head PostgreSQL job executes.
- Historical #1125 run references to `f153ddb0` and #1124 references to `c1b77529` are superseded; only current exact HEADs above are valid acceptance targets.


## 2026-12-02 — Dedicated requirements analyst role added

- Backend PR #1126: https://github.com/jake1012wj/onevue-webflux/pull/1126. Exact base is current #1125 head `fa681914a372c439770875860c276b27778424c3`; exact HEAD `8f854987e88e137841d39f2a708c6d0a65638917`.
- Adds `REQUIREMENTS_ANALYST` to the role enum and migration V249; TaskStageAnalysisService binds it to REQUIREMENT_ANALYSIS using the task-time profile snapshot. PLANNER remains a separate PLAN_DESIGN role.
- Snapshot validation accepts the new role; focused tests cover route override and preserved stage generation parameters.
- Frontend PR #313 adds the role selector and changes the default workflow to REQUIREMENTS_ANALYST → PLANNER → DEVELOPER → REVIEWER / TESTER. Exact HEAD `fdc1e0ebe4f6c04aaf751cef0782eed766921955`.
- Backend #1126 exact-head run `46825959698` PENDING with no jobs exposed. Frontend #313 run `46825441938`: Typecheck/build SUCCESS, AI Dev isolation E2E SUCCESS, AI Studio/video E2E IN_PROGRESS. Both PRs remain Draft.
- TEST_EXECUTION is an external worker/dispatch boundary, not a model Agent role. TESTER owns TEST_DESIGN. This avoids conflating model-based test design with test runner execution.
- Local backend Maven/PostgreSQL and local frontend acceptance NOT_RUN. Feature is not accepted/released until both repositories pass current exact-head gates.


## 2026-12-02 — Migration collision repair and current acceptance

- Backend PR #1125: exact base main `03d2e5376d7ef7549ea4993255a1ffc4e274858d`, exact HEAD `fa681914a372c439770875860c276b27778424c3`, run `46825918001` PENDING (no jobs exposed); GitHub mergeable=true; Draft.
- Backend PR #1126: current base #1125 exact HEAD `fa681914a372c439770875860c276b27778424c3`, exact HEAD `16a6e8affcb355d91ff3d060c05115ed4e19a185`, run `46826763274` PENDING (no jobs exposed); GitHub mergeable=true; Draft.
- Critical correction: backend main already owns Flyway V249 for AI Studio navigation. PR #1126's first draft also used V249; this duplicate was removed before acceptance. Requirements Analyst migration is now V250, and FlywayMigrationIT asserts the V250 check constraint includes REQUIREMENTS_ANALYST. Current PR tree contains one V249 (AI Studio) and one V250 (Agent role).
- Frontend PR #313 exact HEAD `fdc1e0ebe4f6c04aaf751cef0782eed766921955`, run `46825441938`: Typecheck/build SUCCESS, authenticated AI Dev isolation E2E SUCCESS, authenticated AI Studio/video E2E SUCCESS; GitHub mergeable=true; Draft pending backend contract acceptance.
- Local backend Maven/PostgreSQL and local frontend acceptance NOT_RUN. No merge authorized until exact-head backend gates and required local evidence pass.


## 2026-12-02 — Mainline source now includes role orchestration

- Backend main merge commit `44cb295be918ad3c0bd184b7470ebaf651bd8ba8` (message `merge: add requirements analyst role (#1126)`) has parents `03d2e537...` and `30f0f4a6...`; it contains frozen PLANNER/DEVELOPER/REVIEWER/TESTER bindings plus REQUIREMENTS_ANALYST and migration V250.
- Follow-up main commit `0beaadb2e69e02d1be277a216aa12cfe23293157` adjusts the TestDesign Postgres IT constructor cast. Current backend main SHA at this check: `0beaadb2e69e02d1be277a216aa12cfe23293157`.
- Important GitHub metadata discrepancy: PR #1125 and #1126 both report CLOSED / merged=false even though main has a merge commit whose second parent is #1126 head. Treat source as present in main, but do not rewrite the PR metadata as merged.
- Main exact-head workflow run `46827243855` for `0beaadb2...` is PENDING with no jobs exposed. Local Maven/PostgreSQL NOT_RUN. Overall role orchestration is IN_PROGRESS pending mainline CI + local acceptance.
- Follow-up test-only PR #1127 adds an explicit Flyway assertion that `ck_ai_dev_agent_profile_role_code` includes REQUIREMENTS_ANALYST. Exact HEAD `1928d682dfe766bf568d8cb0543b5f15090b7416`, run `46827376026` QUEUED, Draft.


## 2026-12-02 — Remaining Agent role gaps after mainline integration

- Current backend main SHA `0beaadb2e69e02d1be277a216aa12cfe23293157` RoleCode is PLANNER, REQUIREMENTS_ANALYST, DEVELOPER, REVIEWER, TESTER, REFLECTION.
- `AcceptanceAnalysisReceiptService` currently builds immutable receipts through `AcceptanceEvidenceEvaluator`; the evaluator is deterministic and deliberately model-free. No configurable ACCEPTANCE_ANALYST role currently consumes the task snapshot. This is a genuine gap against the original acceptance-model requirement, not a reason to replace the deterministic evidence gate.
- `ReflectionEngine` is currently only an interface in runtime package; no production implementation exists in current source tree. REFLECTION is configurable metadata only, not an executable Agent role.
- Required architecture: an optional Acceptance Analyst may explain verified evidence and produce advisory findings, but must never change PASS/FAIL/NOT_RUN, trust model-supplied evidence, or bypass runner signature / commit / digest verification. The deterministic evaluator remains authoritative.
- Next development batch: define ACCEPTANCE_ANALYST snapshot binding and a separately auditable advisory analysis endpoint; separately decide whether Reflection is needed or remove/deprecate its unused role. Do not claim either is implemented until execution services and tests exist.
