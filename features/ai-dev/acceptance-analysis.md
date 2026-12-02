# AI Dev：ACCEPTANCE_ANALYSIS 验收分析

- feature_key: `ai-dev.acceptance.analysis-orchestration`
- module: `ai-dev`
- status: PARTIAL (immutable receipt/evaluator implementation exists; paired trusted execution and local acceptance gates remain)
- menu_key / route / component: UNKNOWN; verify actual menu vs task workflow step
- canonical history: `knowledge/ai-dev-acceptance-lifecycle.md`

## 目标
根据不可变需求计划、人工接受的 TEST_DESIGN 和可信 Runner 逐用例结果，生成可追溯的逐验收标准 PASS/FAIL/NOT_RUN 结果。

## 输入与约束
- 读取 READY task plan 和 requirement catalog digest。
- 必须存在 ACCEPTED TEST_DESIGN，且其 plan digest 与当前计划完全一致。
- 每个 TEST_DESIGN testCase 的 executionSelectors 必须映射到 Runner 的可信 test IDs。
- 只读取与 tenant/task/runtime snapshot/grant/target SHA 完全绑定且 HMAC 校验通过的持久化 Runner evidence。
- CODE_REVIEW 仅为 advisory evidence，不能替代 Runner 测试证据。
- 缺失、过期或不匹配的证据为 NOT_RUN；确认失败为 FAIL；不能推断 PASS。

## 输出与持久化
- 每个 requirement 独立输出 PASS/FAIL/NOT_RUN，并生成 overall verdict。
- 生成不可变、幂等 receipt，绑定 tenant/task/plan digest/design ID/patch attempt/target SHA/evidence IDs/evaluator version。
- 复用现有 V248 receipt service，不重复创建 evidence ledger、HMAC verifier 或 grant lifecycle。

## 当前实现与验收
- Backend PR #1111 已合并并有本地证据记录：unit 1735/0，full IT exit 0。
- Backend PR #1113 已有 evaluator/immutable receipt 实现；当前主线与最新授权修正、精确本地报告仍需按 canonical history 核验。
- Backend PR #1116 负责把人工 executionSelectors 正确持久化；workflow 46798439621 SUCCESS，local acceptance NOT_RUN。
- Runner 真实 Linux bubblewrap 注册 workspace dispatch 仍是独立未完成门禁。

## 验收
plan/design digest mismatch、未审核设计、selector 缺失/重复/跨 case、签名失效、grant/runtime/target SHA 不匹配、部分/全部 SKIPPED、测试失败、幂等重复、并发 receipt、租户隔离、不可变性和 PostgreSQL 迁移。
