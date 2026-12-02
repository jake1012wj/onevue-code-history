# AI Dev：TEST_DESIGN 人工评审与执行选择器

- feature_key: `ai-dev.test-design.review-lifecycle`
- module: `ai-dev`
- status: PARTIAL (review lifecycle merged; end-to-end local acceptance not yet confirmed)
- menu_key / route / component: UNKNOWN; menu exposure must be checked against actual dynamic menu and frontend route
- canonical history: `knowledge/ai-dev-acceptance-lifecycle.md`

## 目标
让需求分析产出的测试设计进入人工审核；审核人确认测试用例与 Runner 执行标识映射后，才能用于后续验收分析。

## 核心契约
- 仅允许 READY task 和已持久化不可变 plan 进入评审。
- 决策绑定精确 plan digest；保存审核人身份/时间和 ACCEPTED/REJECTED 状态。
- 相同决策及相同 selector 映射允许幂等重试；冲突决策或不同映射拒绝。
- 人工提交的 executionSelectors 必须覆盖并绑定有效 testCase ID；未知 ID、格式错误、重复 selector 和超限映射拒绝。
- 应先清空模型建议的 selector，再写入人工确认映射；缺少映射的设计不能作为执行就绪。
- 评审状态、审计字段和 selector JSON 必须在同一事务中原子持久化。

## 跨层依赖
- Frontend #308 已合并，提交 `f2d2386c965d60951a5b33b82f49e9b074126733`。
- Backend #1116 精确 HEAD `842785c61e6f012ae4108efdf9710b004bc8b603`；workflow `46798439621` 三个 job SUCCESS；本地 JUnit/Maven/PostgreSQL 验收仍 NOT_RUN。
- 复用 V248 immutable AcceptanceAnalysisReceiptService；不得另建第二套验收 evaluator。

## 验收
`feature_key=ai-dev.test-design.review-lifecycle`；覆盖 READY/非 READY、plan digest 变化、接受/拒绝、相同重试、冲突重试、未知/重复 selector、清空模型 selector、事务回滚、并发评审、租户隔离和真实 PostgreSQL。

## 待核实
菜单 ID/路由、UI 页面入口、菜单权限码、完整 API DTO、当前 HEAD 本地验收报告。


## 2026-12-02 Backend selector API integration
- Frontend PR #308 is merged to main at `f2d2386c965d60951a5b33b82f49e9b074126733`; its accepted TEST_DESIGN review UI sends `executionSelectors: Record<TC-ID,string[]>` as reviewer-controlled mapping.
- Backend PR #1116 accepts and persists that field atomically with ACCEPTED review, clears model-proposed selectors before applying human mapping, rejects unknown/duplicate/malformed selectors and oversized mappings, and includes PostgreSQL transaction coverage.
- Latest observed Backend #1116 exact HEAD: `842785c61e6f012ae4108efdf9710b004bc8b603`; base `bcde1ca57c94334cb9d7278a689bb96657036809`; Draft. The branch is behind later mainline changes (including verifier repair #1114) and must be rebased before final exact-head acceptance.
- Focused JUnit, full Maven and PostgreSQL transactional review acceptance: NOT_RUN. Do not infer that frontend-sent selector data is persisted until this backend PR is accepted.
