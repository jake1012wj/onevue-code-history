# AI Dev 验收回执插入顺序一致性修复

日期：2026-12-04

## 模块与功能

模块：AI Dev / 验收分析 / FAIL 返工闭环。

### 原有契约

- 验收回执是 append-only 不可变记录。
- 回执写入和返工任务创建在 PostgreSQL 事务中使用相同的 tenant/task advisory transaction lock。
- 同一回执创建返工任务保持幂等。
- 返工任务只允许基于最新 verdict=FAIL 的回执创建；PASS、NOT_RUN 不得触发返工。
- 回执和返工关系必须受 tenant/task 作用域约束。

### 本次发现

此前最新回执查询使用 `ORDER BY recorded_at DESC, id DESC`，写入时间为 `CURRENT_TIMESTAMP`。PostgreSQL 的 `CURRENT_TIMESTAMP` 表示事务开始时间。分析事务可能先开始，在锁外完成证据读取与验证，后获得锁并插入回执；此时它的 recorded_at 可能早于已经存在的回执，造成“最后串行插入的回执”并不被查询视为最新。

### 修复实现

- `AcceptanceAnalysisReceiptService.latest()` 改为 `ORDER BY id DESC`。
- `AcceptanceFailureReworkService.loadLatestReceipt()` 改为 `ORDER BY id DESC`。
- 两条路径继续共用 `ai-dev-acceptance-task:{tenantId}:{taskId}` 事务级 advisory lock。
- 回执 ID 在持有该锁后分配，因此按 ID 倒序选择与同一任务的锁内串行插入顺序一致。
- 保留 recorded_at 作为审计时间，不依赖事务开始时间决定并发写入顺序。

### PostgreSQL 回归测试

新增 `AcceptanceAnalysisReceiptServicePostgresIT.newestInsertedReceiptWinsEvenWhenItsRecordedAtIsEarlier`：

1. 创建一条真实 FAIL 回执。
2. 使用真实 PostgreSQL 插入一条主键更大、但 recorded_at 人为设置为一天前的 PASS 回执。
3. 验证 latest API 读取主键更大的 PASS。
4. 验证返工创建拒绝旧 FAIL，不产生返工关联记录。

Backend CI 已有 `AI Dev acceptance receipt PostgreSQL IT` 白名单步骤，会执行 `AcceptanceAnalysisReceiptServicePostgresIT`。

## 文件清单

- `onevue-ai-dev/src/main/java/com/onevue/ai/dev/acceptance/AcceptanceAnalysisReceiptService.java`
- `onevue-ai-dev/src/main/java/com/onevue/ai/dev/acceptance/AcceptanceFailureReworkService.java`
- `onevue-ai-dev/src/test/java/com/onevue/ai/dev/acceptance/AcceptanceAnalysisReceiptServicePostgresIT.java`
- `doc/acceptance/AI_DEV_RECEIPT_INSERT_ORDER_20261204.md`

## 验收状态

- 源码静态复核：PASS。
- PostgreSQL 时间戳倒退回归测试：已编写，NOT_RUN。
- Maven 编译、AI Dev 单测、PostgreSQL IT：NOT_RUN。
- exact-HEAD CI：待 PR 触发和执行。
- PR 保持 Draft，不合并。

## 业务边界

本次只修正最新回执排序，不启用 MCP 工具执行，不增加 Worker、Shell、Git 写入或自动 Patch Apply 能力；AI Studio 与 AI Dev 继续独立演进。


## Exact-HEAD CI 首次调度状态（2026-12-04）

- PR #1343 HEAD：`855702199b4738093c3619dc44bbe42360ed9249`。
- Backend CI Run #8298：`47359999097`，状态 `queued`。
- 已出现 3 个真实 Job：PostgreSQL integration tests、Alert adapter security smoke、Unit tests，当前均为 `queued`；尚无步骤执行结果。
- PostgreSQL 集成 Job 包含既有 AI Dev acceptance receipt IT 白名单，预期覆盖新增回归测试，但必须等待 Job 实际运行及测试报告核验。
- 当前测试结论仍为 NOT_RUN / QUEUED，不标记 PASS。
