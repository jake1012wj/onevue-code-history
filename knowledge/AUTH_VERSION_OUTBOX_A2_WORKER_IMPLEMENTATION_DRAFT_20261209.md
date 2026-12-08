# V290 认证版本 Outbox A2 Worker 实施拆分与验收门禁（2026-12-09）

> 文档性质：实施 Draft。本文将 A2 Worker 切分为可独立审查的生产代码与验收步骤；不批准授权写入口、Gateway 或撤权 SLA 的运行时变更。未完成评审前，不得把本文件视为生产启用授权。

## 1. 本轮源码基线与新增发现

本轮直接读取 Backend 默认分支以下文件，后续实施前必须重新读取并记录完整 40 位 checkout SHA，不能仅凭 blob SHA 判断主线未变化。

| 文件 | 本轮读取 Blob SHA | 本轮确认事实 |
|---|---|---|
| `onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionOutboxRepository.java` | `25d7722f1787069f4300bb6a8f726ed7ea209f4b` | A1 Repository 已在 main；提供 claim/release/renew/delivered/retry/dead API |
| `onevue-auth/src/main/java/com/onevue/auth/outbox/ClaimedAuthVersionEvent.java` | `6a074be48a2e088f9f4fcfb3f3ccf624d86e91ac` | 事件携带 event/user/auth_version/租户上下文/worker/token/租约截止 |
| `onevue-auth/src/main/java/com/onevue/auth/AuthApplication.java` | `8f4af3af2f3c21716d7acdb653eb3773cd6e076d` | `@SpringBootApplication(scanBasePackages = {"com.onevue"})` |
| `onevue-auth/src/main/resources/application.yml` | `0c99e014bc50b362674852271da5df29a530b846` | `spring.application.name=onevue-auth`，运行时配置可由 Nacos 刷新 |
| `onevue-auth/pom.xml` | `149b17cd5c6bfbe5ce1a8d63082bbd9366dfbd0e` | auth 模块已有 WebFlux/R2DBC 依赖链，不应另建 JDBC/连接池 |

### 1.1 重要启动隔离风险

`AuthApplication` 与 `SystemApplication` 都扫描 `com.onevue`。仅将 Worker 类放在 `com.onevue.auth.outbox` 包下，不足以证明它只在 onevue-auth 启动。

A2 必须同时满足两道门禁：

1. `spring.application.name` 必须精确等于 `onevue-auth`；
2. `onevue.auth-version.outbox-worker.enabled` 必须显式为 `true`，默认值必须为 `false`。

建议通过专用配置类 + 自定义 Condition/配置校验实现，不建议把复杂表达式散落在多个 Bean 注解。启动日志必须输出应用名、开关最终值和 worker 实例标识，不输出凭据。开关不得进入所有服务共享的 Nacos common 配置；只允许 auth 服务专属配置显式开启。

即使 system 扫描到 Worker 相关类，也必须验证不会创建 Worker Bean、不会注册调度任务、不会连接/认领 Outbox。

## 2. A2 代码范围与建议文件

所有生产类仍放在 `onevue-auth`：

- `AuthVersionOutboxWorker.java`：调度触发、批次处理、异常边界、关闭处理。
- `AuthVersionOutboxWorkerProperties.java`：启用开关、worker-id、批量大小、固定延迟、租约、最大尝试次数、重试退避、单批处理超时。
- `AuthVersionOutboxWorkerConfiguration.java`：双启动门禁、属性绑定、Bean 装配。
- `AuthVersionOutboxProjection.java`：A2 与 A3 的窄接口契约；A3 实现尚未交付前不得提供伪成功实现。
- 测试：Worker 单元测试、Spring Context 启动隔离测试、PostgreSQL Worker 生命周期 IT。

禁止新增 JDBC Repository、第二套 ConnectionFactory、第二套 TransactionManager，必须复用 A1 Repository 与项目现有 R2DBC 主库事务资源。

## 3. Worker 处理协议

### 3.1 单轮生命周期

1. 定时触发后先执行有限批量的 `releaseExpiredLeases(batchSize, maxAttempts)`。
2. 调用 `claimBatch(workerId, batchSize, leaseDuration)`；A1 保证认领事务提交后才发出事件。
3. 对每个事件调用 A3 投影接口；在 A3 未实现或 Bean 不存在时 Worker 不得启用。
4. 只有投影明确返回“DB 主库当前版本已成功单调投影到 Redis”才调用 `markDelivered(eventId, workerId, claimToken)`。
5. 投影超时、Redis 断连、脚本错误、DB 读取失败等可重试异常，使用受控错误码与退避时间调用 `markRetry`。
6. 达到最大尝试次数后由租约回收规则进入 DEAD；DEAD 必须告警和可审计，不能静默丢弃。
7. markDelivered 返回 false 表示租约/token 已失效；不能覆盖状态，记录 fencing 冲突指标并结束该事件处理。
8. Worker 每轮必须有批量上限和总时限，不能无限拉取。

### 3.2 幂等与并发

- 多个 auth 实例允许同时启用；数据库 `FOR UPDATE SKIP LOCKED` + claim_token 是跨实例协调真值。
- 单实例内应防止同一调度轮次重叠；可用 Reactor 串行调度/受控 in-flight 门禁，不能依赖 JVM 锁解决跨实例竞争。
- 批内处理默认串行；只有在明确计算租约预算、Redis连接池容量和DB负载后才允许配置有限并发。
- Worker 不得把 `tenant_id` 当作 auth_version 的作用域；user-global 版本语义保持不变。
- Worker 不递增 auth_version、不创建 Outbox 事件、不调用旧的 Redis INCR、不主动撤销会话。
- 禁止 `.block()`、手动 `.subscribe()` 和跨线程丢失 Reactor Context 的实现；调度入口采用当前 Spring/Reactor 版本支持的响应式调度模型。

### 3.3 租约与超时

- 单事件投影超时必须小于可用租约预算；批次总处理时间必须计入租约预算。
- 对可能超过租约的处理，必须在仍持有有效 token 时续租；续租失败立即停止后续投影/确认，不能以旧 token 继续写状态。
- 不能只按本地时钟判断租约有效；PostgreSQL 的条件更新结果是最终 fencing 依据。
- 过期回收只执行 CLAIMED -> RETRY/DEAD；新 token 只能由下一次 RETRY -> CLAIMED 生成。
- 进程关闭时停止新认领，等待有限时间完成当前事件；未完成事件依靠租约回收，不做无 token 的强制状态更新。

## 4. 重试策略与错误分类

建议错误码使用稳定白名单，不将异常消息、URL、token 或凭据写入 last_error_code。

| 故障 | 处理 |
|---|---|
| Redis 连接超时/断连 | RETRY，退避 |
| Lua 脚本执行错误/返回非法结果 | RETRY，记录受控错误码并告警 |
| PostgreSQL 读取当前 auth_version 失败 | RETRY |
| Redis CAS 成功但 markDelivered 失败 | 不回滚 Redis；事件重试后幂等收敛 |
| claim token 已失效 | 不再修改事件，记录 fencing 冲突 |
| 无效事件数据/不支持的投影请求 | 按安全策略进入 DEAD 或隔离告警，禁止伪标记 DELIVERED |
| Worker 配置不合法 | 应用启动失败或 Worker Bean 不创建；禁止以不安全默认值运行 |

退避必须有最大上限并加入随机抖动；避免大量事件在同一时间重试。配置刷新不能在一次正在处理的事件中途改变该事件的租约/重试语义。

## 5. 指标、日志与运维

最低指标：

- outbox_worker_enabled、轮次耗时、当前 in-flight、认领数量；
- lease_released_retry、lease_released_dead；
- projection_success、projection_retry、projection_dead；
- renew_success、renew_lost、ack_fenced；
- 最老 PENDING/RETRY 事件年龄、CLAIMED 租约剩余时间；
- DB/Redis 错误分类计数。

结构化日志只允许 event_id、user_id（按项目审计规范脱敏）、attempt_count、worker_id、错误码、耗时与结果；不得记录 claim_token、JWT、Redis 密钥或连接串。告警至少覆盖 DEAD 增长、最老事件年龄超过阈值、连续投影失败、租约丢失率异常、Worker 未运行但开关已启用。

## 6. A2 验收矩阵

| 编号 | 验收场景 | 预期结果 |
|---|---|---|
| A2-01 | application.name=onevue-system，开关 true | 不创建 Worker、不调度、不认领 |
| A2-02 | application.name=onevue-auth，开关缺省/false | 不创建 Worker、不认领 |
| A2-03 | application.name=onevue-auth，开关 true | Worker Bean 与调度任务按配置创建 |
| A2-04 | 两个 auth 实例同时启动 | SKIP LOCKED 认领不重叠 |
| A2-05 | 投影成功，当前 token 有效 | 仅此时 DELIVERED |
| A2-06 | Redis 超时/异常 | RETRY，不得 DELIVERED |
| A2-07 | DB 主库版本读取失败 | RETRY，不得写旧版本 |
| A2-08 | Redis CAS 已成功，DB ack 失败 | 事件重试后幂等收敛 |
| A2-09 | 投影期间租约过期 | 续租/ack fencing 生效，旧 Worker 不得覆盖 |
| A2-10 | Worker 处理中关闭/重启 | 不认领新批次，未完成租约可回收 |
| A2-11 | 达到最大尝试次数 | DEAD + 告警，不静默丢失 |
| A2-12 | Reactor 调度错误/单事件异常 | 不终止整个后续调度循环 |
| A2-13 | Nacos common 配置刷新 | 不误开启 system Worker，不破坏正在执行的租约 |
| A2-14 | Worker 禁用 | 无 DB 认领查询、无 Redis 投影副作用 |

必须包含 PostgreSQL 多实例并发 IT；Redis 故障注入和 CAS 验收由 A3 联合验收。只通过 Mockito 单元测试不足以证明跨实例租约正确性。

## 7. A2 实施顺序与合并门禁

1. 先完成 A1 第二轮 PR #1572 边界验收，重点确认外层事务回滚测试是否真实加入 Repository 的事务上下文。不得把 QUEUED 当作通过。
2. 从最新 Backend main 创建 A2 分支，记录完整 40 位 base SHA、每个源文件 blob SHA 和分支备注。
3. 第一切片仅实现双启动门禁、属性、Worker 生命周期与无副作用上下文测试；默认关闭。
4. 第二切片实现真实 PostgreSQL 认领/处理/重试/关闭 IT，投影接口必须失败关闭，不能注入空实现冒充成功。
5. A3 Redis CAS 实现完成并通过独立 Redis 集成测试后，才允许 A2 的端到端投影成功路径联调。
6. Draft PR 至少要求代码审查、启动隔离矩阵、双实例 PostgreSQL IT、Redis 故障注入和证据报告；未批准前不合并、不启用部署开关。

## 8. 验收证据要求

每个验收记录必须包含：

- 精确 40 位 checkout SHA、branch、PR、workflow/run ID；
- Java/Maven、PostgreSQL、Redis 版本；
- 实际执行命令、exit code、测试类/方法、tests/failures/errors/skipped；
- Surefire XML 路径、完整日志路径、故障注入结果；
- NOT_RUN / NOT_VERIFIED 明确列出；
- Artifact 上传失败与测试结果分开记录。

Hosted CI queued/in_progress 不是 PASS。CI 完成但没有本地 Runner 证据时，本地验收仍为 NOT_RUN。

## 9. 与其他阶段的不可越界关系

- A2 只消费已存在的 V290 Outbox 事件；不增加生产写入口，不递增 DB auth_version。
- A3 只从 PostgreSQL 主库读取当前 user-global auth_version 并单调投影 Redis；不能用事件内旧版本直接覆盖 Redis。
- D 阶段授权写入口必须等待锁序、完整受影响用户集合与 user-global 版本事务评审批准。
- E 阶段 Gateway 缓存旧值窗口、DB 回源和撤权 SLA 必须独立评审；Worker 完成不能被描述为事务提交时即时撤权。
- File delegated JWT 的 audience/purpose/scope 验证保持独立，不扩大普通 API JWT audience。

## 10. 本轮状态

- 已完成 Backend main 源码读取与组件扫描隔离风险确认。
- 已形成 A2 Worker 代码文件拆分、运行时双门禁、处理协议、重试、租约、指标与14项验收矩阵。
- 本轮仅形成实施 Draft，不修改 Backend 产品代码、不创建 Worker Bean、不启用任何开关。
- PR #1572 当前 CI 状态需以 Backend GitHub 最新 Workflow/Job 结果为准；新增边界测试未实际执行前仍为 NOT_RUN。
- A2 Worker、A3 Redis CAS、授权写入口运行时改造均未验收；不得标记完成。


## 11. A1 前置门禁的真实失败与修复记录（2026-12-09）

本节用于防止 A2 在 A1 边界测试尚未稳定时误进入实现验收；后续状态必须按新 SHA 和新 Workflow 更新。

### 11.1 原始边界测试结果

- PR：Backend #1572，原始 SHA：`34c3cb125a8f8e489d77d7a7e99088351d80cc88`。
- Workflow：`48137898190`。
- PostgreSQL Job：`147731242826`，结论 FAILED。
- 新增测试类：`AuthVersionOutboxRepositoryPostgresIT`，6 tests / 0 failures / 2 errors / 0 skipped。
- PG Job 汇总：55 tests / 0 failures / 2 errors / 0 skipped。
- 两个错误均为测试辅助读取 SQL NULL 时，R2DBC RowMapper 返回 Java null，Reactor map 不接受 null，抛出 `NullPointerException: data`。受影响字段为 `last_error_code` 与 `claim_token`。
- 事务回滚测试的 `status=PENDING` 断言在后续 nullable token 读取异常前已通过；由于整项测试抛错，不能据此判定完整测试通过，也不能据此宣称事务回滚机制已完全验收。

### 11.2 修复提交与独立复验

- Backend PR #1572 修复提交：`0e68494c409757c8f392bff00285960edfc91bd0`。
- 修复范围仅为测试辅助方法：使用 `Optional.ofNullable(row.get(...))` 保证 RowMapper 返回非空值，再在 Mono 终止后解包 nullable 结果。
- 没有修改生产 Repository、V290 Schema、Gateway、Redis 投影或授权写入口。
- 修复 SHA 的 Workflow：`48139257186`。
- 最近一次状态刷新：Unit Job `147737205411` IN_PROGRESS；PostgreSQL Job `147737206006` QUEUED；Alert Job `147737206282` QUEUED。
- 因 PostgreSQL Job 尚未开始，修复后的六项边界测试仍为 NOT_RUN；不得从原始 SHA 的失败/其他 Job 成功推导修复已通过。

### 11.3 A2 准入条件

A2 第一切片开始前，至少满足：

1. 修复 SHA 的 PostgreSQL Job 完成，`AuthVersionOutboxRepositoryPostgresIT` 六项测试 0 failures、0 errors；完整 PG Job 的总数和结果有日志证据。
2. 事务回滚用例不仅检查 PENDING 状态，还检查 claim_token 为空；该测试整体成功。
3. A2 自身的双启动门禁测试证明 system 应用不创建 Worker、不执行认领；auth 应用默认关闭，只有显式开启才创建 Worker。
4. 不得以 A1 已合并的三项旧测试或其他工作流的结果替代本次 SHA 的复验。

如修复后的 PG Job 仍失败，应先按新日志修复测试/生产代码的真实根因，再重新跑该 SHA；不能以跳过测试或缩减断言方式获得绿灯。


## 12. A1 修复 SHA 的 PostgreSQL 专项阶段性通过（2026-12-09）

Backend PR #1572 修复提交 `0e68494c409757c8f392bff00285960edfc91bd0`，Workflow `48139257186`。

截至本次刷新，PostgreSQL Job `147737206006` 仍 IN_PROGRESS，但以下实际执行步骤已 SUCCESS：

- `授权版本 Outbox PostgreSQL 状态机集成测试`；
- `授权版本 Outbox R2DBC 仓储 PostgreSQL 并发集成测试`；
- 前置 Flyway empty/upgrade、Ollama 生命周期、Auth/MFA 并发、Tenant role isolation、RBAC 用户/机构/菜单数据策略及权限仓储行锁步骤；
- Auth Redis session multi-instance 与 Auth Redis limiter 步骤。

Unit Job `147737205411` SUCCESS；Alert Job `147737206282` SUCCESS。

这已证明修复 SHA 的 A1 Repository PostgreSQL IT 所在步骤真实执行并成功，不再是 NOT_RUN。但目前尚未取得该步骤对应 XML 的精确 tests/failures/errors/skipped 数量，也未取得 PostgreSQL Job 最终结论。后续仍需等待 AI Studio、AI Dev、File 等剩余 PG 套件和报告发布步骤完成，不能把单个步骤 SUCCESS 等同整个 PG Job 或 Workflow SUCCESS。

A2 第一切片准入门槛更新为：A1 Repository 专项步骤成功已满足；完整 PG Job最终成功、测试 XML 数量与事务回滚用例独立断言仍待确认。

## 13. A1 修复 SHA 完整 Workflow 最终验收通过（2026-12-09）

本节为第11、12节历史阶段状态的最终更正；后续准入判断以本节记录为准。

### 13.1 精确执行对象

- Backend 仓库：`jake1012wj/onevue-webflux`
- PR：#1572，分支 `test/auth-version-outbox-a1-lease-boundaries-20261209`
- 完整 40 位 head SHA：`0e68494c409757c8f392bff00285960edfc91bd0`
- base branch：`main`
- base SHA：`d03e6f5036d9c86cba4cc4e388e97849d4dc7e6d`
- Workflow：`48139257186`，run number 9546，结论 `completed / success`。

### 13.2 Job 与测试汇总

| Job | Job ID | 结论 | 测试汇总 |
|---|---:|---|---|
| Unit tests | 147737205411 | SUCCESS | 2466 tests / 0 failures / 0 errors / 5 skipped |
| PostgreSQL integration tests | 147737206006 | SUCCESS | 551 tests / 0 failures / 0 errors / 1 skipped |
| Alert adapter security smoke | 147737206282 | SUCCESS | Job SUCCESS；该Job不以JUnit测试计数作为验收口径 |

专项结果：
- `AuthVersionOutboxRepositoryPostgresIT`：6 tests / 0 failures / 0 errors / 0 skipped。
- AI Dev PostgreSQL XML 子集：123 tests / 0 failures / 0 errors / 1 skipped，属于 PostgreSQL 551 总数子集，不重复累计。
- PostgreSQL XML gate、scheduled AI Dev suite XML 校验、诊断保留步骤均 SUCCESS。
- PostgreSQL 与 Unit 的 Maven 日志均报告 `BUILD SUCCESS`。

### 13.3 Artifact 与本地验收边界

- GitHub Artifact 上传因 storage quota hit 失败；这属于证据附件发布失败，不改变已完成 Job 的测试结论。
- Job logs 已可读取，已从日志提取 PG/Unit 精确汇总和 A1 专项 XML 数量。
- 本地 Maven/PostgreSQL/Redis：`NOT_RUN`。GitHub Actions 的成功不能伪装成本地 Runner 验收。

### 13.4 PR 状态与 A2 准入更新

- PR #1572 已从 Draft 转为 Ready for review，仍 Open、未合并，mergeable=true。
- 变更仅涉及 `AuthVersionOutboxRepositoryPostgresIT` 测试文件与 nullable SQL 字段测试辅助读取；没有修改生产 Repository、V290 Schema、Worker、Redis、授权写入口或 Gateway。
- A2 第一切片的 A1 前置条件现已满足：完整 PG Job SUCCESS、六项边界 IT 全部通过、外层事务回滚用例整体成功且验证 `status=PENDING` 与 `claim_token IS NULL`。
- A2 仍须遵循既定范围：第一切片只实现双启动门禁、默认关闭、生命周期与无副作用测试；不得实现/宣称 Redis 投影成功，不得修改授权写入口或 Gateway。
- A2 第二切片的生产处理/重试/关闭与双实例 PostgreSQL 验收，必须与 A3 Redis CAS 故障注入联动；没有 A3 真实实现时不得注入空投影器冒充端到端成功。
- 本次 A1 通过不代表 A2 Worker、A3 Redis CAS、写入口事务性 auth_version/Outbox 或 Gateway 撤权 SLA 完成。
