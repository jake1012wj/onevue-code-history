# 2026-12-10：合并后 main 验收跟踪与 Outbox 租约过期风险审计

## 一、合并后 main exact-head CI

- 验收 SHA：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- GitHub Actions Run：`48496768330`（Run #9755）
- 当前观察状态：尚未完成，不能给整组 PASS/FAIL。
- Alert adapter security smoke Job `148982507539`：SUCCESS。
- Unit tests Job `148982507965`：QUEUED。
- PostgreSQL integration Job `148982508148`：IN_PROGRESS。
- PostgreSQL Job 中 RBAC 用户授权、角色授权与认证版本 Outbox 同事务、机构授权、菜单数据策略、Outbox 状态机、R2DBC 并发仓储、Worker PostgreSQL + Redis 故障恢复、Gateway signed JWT + Redis 过滤器等步骤均已 SUCCESS。
- AI Dev task/workspace lifecycle PostgreSQL IT 步骤当时 IN_PROGRESS；其后的 patch approval、Provider 双 PostgreSQL、AI Redis、File staging、AI Dev Worker Stage Outbox 等步骤尚未执行。
- 旧 main Run #9754 的 2530 Unit + 576 PostgreSQL + 18 Alert smoke PASS 仅作为历史基线，不替代合并后 SHA 的最终验收。

## 二、发现 Outbox Worker 的租约/批处理风险（需优先处理）

本轮读取 Backend main 中以下源码：
- `onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionOutboxWorker.java`，blob `86d6452bed4feba0cfe16527cccf631d4440c3b3`。
- `onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionOutboxRepository.java`，blob `25d7722f1787069f4300bb6a8f726ed7ea209f4b`。
- `onevue-auth/src/main/java/com/onevue/auth/config/AuthVersionOutboxSchedulingConfiguration.java`，blob `c5a51e7f7fab7429844b0a2cfd32c877c3d40bd0`。

### 源码事实

1. Worker 默认参数为 batch-size=50、lease-duration=PT30S、max-attempts=12、fixed-delay=2000ms。
2. `claimBatch` 一次将整批最多 50 条事件置为 CLAIMED，统一写入 `claimed_until = CURRENT_TIMESTAMP + leaseDuration`，并在认领时立即 `attempt_count = attempt_count + 1`。
3. Worker 使用 `concatMap(this::deliver)` 顺序处理已认领批次；Redis 投影调用没有在 Worker 中调用仓储已有的 `renewLease`。
4. `releaseExpiredLeases` 将过期 CLAIMED 事件转为 RETRY；当 `attempt_count >= maxAttempts` 时直接转为 DEAD。
5. `renewLease` 仓储方法存在，但本轮读取的 Worker 主路径没有使用它。

### 风险推导（静态分析，尚非生产复现）

在 Redis 慢响应、网络抖动或单批处理时间超过 30 秒时，整批后半部分事件可能在轮到 `concatMap` 处理前就已过期。后续轮询会回收这些尚未完成投影的事件。由于 attempt_count 在 claim 时递增，而非确认 Redis 投影确实执行失败后才递增，重复租约过期可能逐步耗尽 maxAttempts，使部分事件在未真正完成 Redis 投影前进入 DEAD。

这意味着当前 lease token fencing 能阻止过期 Worker 错误 ACK，但并不能避免“批量预认领 + 顺序消费 + 固定短租约”造成的无效重试/误入 DEAD 风险。正常快速 Redis 下未必触发；尚无真实运行态证据证明已发生。

### 建议修复方向

- 优先考虑小批量/按需认领，避免在处理前为大量事件同时启动租约。
- 或采用有界并发并在投影前/执行中续租，确保续租失败时停止 ACK。
- 将“认领次数”与“实际投影失败次数”区分，租约自然过期不能无条件消耗投递失败预算。
- 增加确定性测试：模拟前序事件延迟超过 lease，证明后续已认领事件不会在未投影前连续耗尽 maxAttempts；覆盖续租失败、旧 claim token fencing、Redis 慢响应和多实例并发。
- 指标/告警同时区分投影失败、租约过期、ACK 失败和 DEAD，避免只看 DEAD 总数。

不得直接调大 timeout 掩盖根因；先明确批处理与租约的时序不变量。

## 三、部署配置证据更新

重新读取 `onevue-ops/deploy/docker-compose.yml`：
- auth 服务明确设置 `ONEVUE_AUTH_BFF_ENABLED: "true"`。
- auth 服务明确设置 `ONEVUE_AUTH_VERSION_OUTBOX_WORKER_ENABLED: "true"`。
- 生产覆盖文件 `deploy/docker-compose.prod.yml` 也显式设置 Worker=true。
- 这些是仓库部署模板证据；真实宿主机 Compose 展开、`.env.prod`、Nacos 覆盖值、容器实际环境和活跃 Worker 数仍为 NOT_VERIFIED。

## 四、执行边界

本轮只读 GitHub 源码、Actions Job 元数据和 Ops 配置；没有修改产品代码、没有执行本地 Maven/Redis/PostgreSQL 测试、没有访问生产主机/Nacos。Run #9755 尚未完成。

## 五、Run #9755 后续状态补充（2026-12-10 07:46 UTC）

本次重新读取 Run `48496768330`（精确 SHA `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`）的最新 Jobs 与 PostgreSQL 原始日志：

- Alert adapter security smoke Job `148982507539`：SUCCESS。
- PostgreSQL integration Job `148982508148`：SUCCESS。
- Unit tests Job `148982507965`：IN_PROGRESS；Jobs API 仅显示 Set up job 正在执行，尚无测试结果。
- PostgreSQL 汇总：`TOTAL tests=577 failures=0 errors=0 skipped=1`。
- AI Dev PostgreSQL 汇总：`AI_DEV_TOTAL tests=123 failures=0 errors=0 skipped=1`。
- Outbox 相关：`AuthVersionOutboxRepositoryPostgresIT` 7/0、`AuthVersionOutboxWorkerRedisPostgresIT` 1/0、`RoleServiceAuthVersionOutboxPostgresIT` 2/0、`AuthVersionOutboxPostgresIT` 1/0、`AuthVersionFilterSignedJwtRedisIT` 5/0。
- AI Dev 的 PatchApprovalLifecycle、WorkspaceBinding、PromotionPersistence、TestExecutionGrant、WorkerStageOutbox 等已运行的 PostgreSQL IT 汇总均无失败。
- PostgreSQL Job 的 artifact upload 再次失败：`Artifact storage quota has been hit`；Run artifacts API 返回空列表。测试 Job SUCCESS 不等于诊断附件成功保存。

因此，Run #9755 当前已有 PostgreSQL + Alert 两个 Job PASS，但 Unit tests 尚未完成，整组 Run 仍是 IN_PROGRESS，不能标记为 overall PASS。

Outbox 批量预认领/顺序消费/租约续期风险仍是静态推导，尚未通过新增测试复现，也没有产品代码修复。


## 六、Unit Job 持续执行状态复核（2026-12-10 07:47 UTC）

再次读取 Run #9755（`48496768330`）后，状态没有变化：
- Alert adapter security smoke：completed / success。
- PostgreSQL integration：completed / success。
- Unit tests Job `148982507965`：仍 in_progress，conclusion=null。
- Unit Job 最后可见的测试步骤 `OneVue model Agent tests`、`WAL retention regression`、`Publish unit test summaries`、`Preserve unit diagnostics` 仍为 pending；因此当前不能推断单测已开始执行或已经失败。
- Unit Job 日志存储读取接口本次返回 BlobNotFound/404，属于当前日志可读性限制，不是测试失败证据。
- Run API 仍报告 overall in_progress / conclusion=null。

本轮没有重跑已经 PASS 的 PostgreSQL 或 Alert Job，也没有重复发起新的 CI。下一次状态检查应优先确认 Unit Job 是否启动 OneVue model Agent tests / WAL retention regression；如果持续停留在 runner setup，应转查 runner/队列/Job 生命周期，而不是修改产品代码或延长测试超时。


## 七、Run #9755 最终完成：合并后 main exact-SHA 全量 CI PASS（2026-12-10）

最终复核 GitHub Actions Run API 与三个 Job：

- Run：`48496768330`（#9755）
- Head branch：`main`
- Exact SHA：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- Run status/conclusion：`completed / success`
- Unit tests Job `148982507965`：SUCCESS；原始日志汇总 `TOTAL tests=2530 failures=0 errors=0 skipped=5`。
- PostgreSQL integration Job `148982508148`：SUCCESS；此前日志汇总 `TOTAL tests=577 failures=0 errors=0 skipped=1`，AI Dev 子集 `123 tests / 0 failures / 0 errors / 1 skipped`。
- Alert adapter security smoke Job `148982507539`：SUCCESS。

因此，合并后 main exact SHA 的三 Job CI 已完整 PASS。Unit Job 日志同时确认诊断附件上传步骤仍因 GitHub Actions artifact storage quota hit 失败；这是附件保存/平台额度问题，不改变测试 Job 的 SUCCESS 结论。Run artifacts 不能视为已成功归档。

更正前文第六节的“Run 仍 IN_PROGRESS”描述：该描述是 07:47 UTC 当时快照；本节是随后最终完成状态，作为当前有效结论。旧 SHA 的 Run #9754 仍仅作历史基线，不能替代本次 exact-SHA 结果。

执行边界：以上为 GitHub Actions 已执行日志与 Run API 证据，不代表本地 Runner、生产宿主机、Nacos 实际配置或生产 Worker 运行态已验收。Outbox 租约批量预认领风险仍是静态推导，尚未复现、修复或新增回归测试。


## 八、Outbox 风险进一步收敛：现有测试覆盖边界与缺失场景（2026-12-10）

再次读取 main 源码及两份真实 PostgreSQL/Redis 集成测试，补充以下可直接落地的审查结论：

### 已有保护（不重复开发）
- `CLAIM_SQL` 使用 `FOR UPDATE SKIP LOCKED`，并在同一 UPDATE 中生成 claim_token、写入 worker_id/claimed_until、递增 attempt_count。
- `markDelivered/markRetry/markDead/renewLease` 均按 event_id + worker_id + claim_token + CLAIMED 状态进行 fencing；ACK/续租还要求租约未过期。
- `AuthVersionOutboxRepositoryPostgresIT` 已覆盖并发 Worker 不重复认领、旧 token 无法 ACK、过期租约回收、attempt limit 进入 DEAD、合法/非法续租及认领事务回滚。
- `AuthVersionOutboxWorkerRedisPostgresIT` 已覆盖 Redis 投影成功但首次 ACK 故障后的幂等重试收敛。

### 当前测试未覆盖的关键时序
- Worker 的 `runOnce` 先 `claimBatch(workerId, batchSize, leaseDuration)`，再用 `concatMap(this::deliver)` 顺序投影。
- 默认 batch-size=50、lease-duration=PT30S；整批在开始消费前已同时进入 CLAIMED，后续事件的租约不会等前序事件完成才开始。
- Repository 的 `renewLease` 已实现，但 Worker 的 `deliver` 主链没有调用。
- 当前 Worker Redis/Postgres IT 只插入一个事件，不能覆盖同批后续事件在队列中等待期间过期。
- Repository 的 expired lease 测试直接把单条记录过期，并以 maxAttempts=1 验证 DEAD；没有验证“一个慢事件拖住同批其他事件、多个 Worker 周期性回收、未投影事件的 attempt_count 被认领消耗”的完整序列。

### 下一批最小确定性测试（建议先写测试，不先改 timeout）
1. 插入至少 2 条同批事件；测试 ProjectionStore 对第一条使用可控 Mono sink/闸门延迟，第二条尚未进入 advance。
2. 将第二条 claimed_until 推进到过去，另一个 Repository/Worker 执行 releaseExpiredLeases + claim，记录状态、attempt_count、claim_token。
3. 释放第一条闸门，让旧 Worker 继续处理第二条，断言旧 token 不能 ACK，且 Redis 投影是否发生、是否重复及最终状态均被明确观察。
4. 重复受控租约过期直到 attempt_count 边界，断言尚未执行投影的事件是否会进入 DEAD；该测试应避免真实 sleep，使用 DB 时间更新/可控时钟与确定性 Reactor 闸门。
5. 单独覆盖 renewLease 成功、续租失败、租约刚好到期边界；若选择续租方案，断言续租失败后绝不 ACK。
6. 对比方案：小批量/按需认领 vs 有界并发+续租。选定后再调整 Worker 实现，并补充指标（lease expired、projection failed、lease lost、ACK failed、DEAD）。

### 代码审查补充
- `recordFailure` 对 `markRetry/markDead` 的 Boolean 结果调用 `.then()`，租约已丢失时不会误 ACK，但状态更新未命中不会在 Worker 层显式区分/记录；应评估可观测性，不可将其误报为投递成功。
- `markDelivered` 返回 false 会进入 LEASE_LOST 路径；后续 `recordFailure` 仍受有效 token 与未过期租约约束，不能修改其他 Worker 的新租约。

结论：fencing 与常规重试已有测试；缺口集中在“批量预认领 + 顺序慢投影 + 租约自然过期 + 尝试次数预算”的多事件时序。风险仍为静态审计发现，不是已复现故障。本节未修改产品代码、未执行新增测试、未访问生产环境。
