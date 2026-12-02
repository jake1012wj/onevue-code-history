# AI Dev：ACCEPTANCE_ANALYSIS 验收分析

- feature_key: `ai-dev.acceptance.analysis-orchestration`
- module: `ai-dev`
- status: IMPLEMENTED_PENDING_LOCAL_ACCEPTANCE
- menu_key / route / component: task workflow API; gated endpoint `POST /ai-dev/v1/tasks/{taskId}/acceptance/analysis`
- canonical history: `knowledge/ai-dev-acceptance-lifecycle.md`

## 目标

根据不可变需求计划、人工接受的 TEST_DESIGN 和可信 Runner 逐用例结果，生成可追溯的逐验收标准 PASS/FAIL/NOT_RUN 结果，并持久化不可变 receipt。

## 输入与约束

- 读取 tenant-scoped task、READY plan、requirement catalog digest。
- 必须存在 ACCEPTED TEST_DESIGN，且其 plan digest 与当前计划完全一致。
- 每个 TEST_DESIGN testCase 的 reviewer-provided executionSelectors 必须映射到 Runner 的可信 test IDs。
- 只读取与 tenant/task/runtime snapshot/grant/target SHA 完全绑定且 HMAC 校验通过的持久化 Runner evidence。
- CODE_REVIEW 仅为 advisory evidence，不能替代 Runner 测试证据。
- 缺失、过期或不匹配的证据为 NOT_RUN；确认失败为 FAIL；不能推断 PASS。

## 输出与持久化

- 每个 requirement 独立输出 PASS/FAIL/NOT_RUN，并生成 overall verdict。
- V248 `ai_dev_task_acceptance_receipt` 按 tenant/task/design/evidence/evaluator-version 唯一键持久化。
- receipt 绑定 target commit SHA、plan/design/report SHA-256、verdict、criterion items、actor 和记录时间；数据库触发器拒绝 UPDATE/DELETE/TRUNCATE。
- 相同输入重试返回原 receipt；同一幂等键产生不同 receipt digest 时返回 CONFLICT。
- Endpoint 和 service 受 `onevue.ai-dev.acceptance-analysis.enabled=true` 配置门控；默认关闭，不推进 task 状态。
- 不在 receipt schema 中虚构 patch_attempt_id；当前实现的持久化绑定以 V248 实际列和复合外键为准。

## 当前实现

- Backend PR #1113 的实现已进入 backend main：`AcceptanceAnalysisReceiptService`、controller、V248 migration、resolver completeness hardening。
- Service 在事务中 tenant-scoped 加载 task/design/evidence，重新计算 plan digest，校验 accepted design 与完整 selector mapping，并通过 `AiDevTestExecutionResultVerifier` 对已持久化的签名 Runner report 再验证 server-derived binding。
- `AcceptanceEvidenceEvaluator.evaluateRunnerTestCases` 按 accepted selectors 逐 criterion 评估；missing/skipped/stale evidence 不会变成 PASS。
- TEST_DESIGN reviewer selector API 已合并（PR #1116，merge commit `2459b703bf0eeff6c4a3a3b8ad9a1d38e331dec4`）；PR #1118 仅补充 selector validation 边界测试，仍 Draft 且基线落后 1 commit。

## 验收缺口

当前 main 的 `onevue-ai-dev/src/test` 中没有 `AcceptanceAnalysisReceiptService` 专用服务层测试，也没有 receipt lifecycle PostgreSQL IT。现有 resolver/evaluator/verifier 单元测试不能覆盖服务与数据库事务组合。

必须补充的 PostgreSQL receipt lifecycle 场景：
1. 首次分析创建一条 receipt，字段、payload digest 与逐 criterion verdict 一致。
2. 完全相同的请求重试返回同一 receipt ID/digest，不新增记录。
3. 同一 tenant/task/design/evidence/evaluator 幂等键下输入内容发生变化时返回 CONFLICT，原 receipt 不变。
4. 其他 tenant 无法读取或创建该 task 的 receipt（NOT_FOUND / tenant isolation）。
5. receipt UPDATE、DELETE、TRUNCATE 均由数据库 append-only trigger 拒绝。
6. 多个并发相同请求最终只有一条 receipt；冲突输入不得覆盖首条记录。

另外需要覆盖：非 READY task、design 未 ACCEPTED、plan digest mismatch、selector mapping incomplete、report signature/binding mismatch、verified mapped FAIL、SKIPPED、missing evidence 的 NOT_RUN/FAIL 优先级。

## 验收状态

| Suite | 当前状态 |
|---|---|
| Requirement catalog / design resolver unit | SOURCE_PRESENT；需按 exact SHA 验证 |
| Evidence evaluator unit | SOURCE_PRESENT；需按 exact SHA 验证 |
| Runner result verifier unit | SOURCE_PRESENT；需按 exact SHA 验证 |
| Receipt service unit | PARTIAL; service-level PostgreSQL lifecycle suite added, exact-head execution NOT_RUN |
| Receipt lifecycle PostgreSQL IT | SOURCE_PRESENT; database invariants + service retry/conflict/tenant/concurrency cases; exact-head execution NOT_RUN |
| V248 Flyway fresh/upgrade + trigger behavior | NOT_RUN |
| Feature-gated API/authz integration | NOT_RUN |
| Local exact-head Maven/JUnit/PostgreSQL | NOT_RUN |

不得因 PR 合并或远端 CI 成功将本功能标记为 LOCAL_ACCEPTED。

## 2026-12-02 — PostgreSQL invariant test slice opened

- Backend PR #1119: https://github.com/jake1012wj/onevue-webflux/pull/1119
- Branch: `test/ai-dev-acceptance-receipt-postgres-20261202`
- Exact head: `5ce89cbe15d0e2bff3508fe2b72315518dd12c03`; base main `127081064b505cfb0ca0e8c8b794d17c42ca80ba`; created directly from current main (0 base drift at creation).
- Added `AcceptanceAnalysisReceiptPostgresIT` covering V248 unique idempotency key, composite tenant/task FK rejection, and database append-only UPDATE/DELETE/TRUNCATE triggers using isolated fixtures and the existing `ONEVUE_IT_DB_URL` convention.
- This is deliberately the first DB-contract slice only. It does NOT call `AcceptanceAnalysisReceiptService`; it does not yet prove same-input service retry, changed-input conflict, service-level tenant authorization, or concurrent request behavior. Those remain outstanding.
- Source was cross-checked against V223/V225/V227/V248 and existing PostgreSQL IT fixture patterns. CI run not yet returned; local focused JUnit/Maven/PostgreSQL remains NOT_RUN. PR remains Draft.


## 2026-12-02 — receipt service lifecycle test expansion

- Backend PR #1119 advanced to exact HEAD `79cb1821e5efc9b9bea003583a7a1fd1c1043e76` (2 ahead / 0 behind backend main `127081064b505cfb0ca0e8c8b794d17c42ca80ba`).
- Added `AcceptanceAnalysisReceiptServicePostgresIT`, invoking the real `AcceptanceAnalysisReceiptService` with the real tenant-scoped `TaskService`, R2DBC transaction manager, PostgreSQL database and migrated V248 schema.
- Added service scenarios: identical retry returns the existing receipt; changed persisted task plan conflicts under the same idempotency key and leaves the original receipt intact; wrong tenant receives NOT_FOUND; concurrent identical requests converge on one receipt.
- The service suite deliberately supplies an invalid unsigned report, proving the fail-closed NOT_RUN persistence path and receipt idempotency. It does not claim verified PASS/FAIL end-to-end coverage.
- Existing `AcceptanceAnalysisReceiptPostgresIT` continues to cover unique key, composite tenant foreign keys and append-only UPDATE/DELETE/TRUNCATE triggers.
- CI exact-head result pending/not observed; local Maven/JUnit/PostgreSQL NOT_RUN. Keep PR Draft.
