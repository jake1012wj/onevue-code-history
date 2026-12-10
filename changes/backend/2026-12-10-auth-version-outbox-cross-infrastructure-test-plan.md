# 认证版本 Outbox 跨基础设施验收方案

> 建立日期：2026-12-10  
> 状态：测试设计已核实；新增跨基础设施测试尚未实施，运行状态为 `NOT_RUN`。  
> 基线：Backend main `608899c194e80187daccdfd7dbf3546e803937c5`。

## 一、目标与禁止重复项

目标不是再次证明单个 Store、Repository、Worker 或 Filter 的局部逻辑，而是验证以下真实链路：

1. 业务授权变更、用户 `auth_version` 递增、Outbox 插入在同一个 PostgreSQL 响应式事务中提交或回滚。
2. Worker 使用真实 PostgreSQL Repository 与真实 Redis ProjectionStore 投影版本；PostgreSQL ACK 失败后，事件可重领、重复投影幂等、最终 Delivered。
3. 授权版本变化经 Worker 投影后，Gateway 对旧 JWT 实际拒绝；Redis 不可用时 API fail-closed。

已有测试，不重复新增同类测试：

| 已有测试 | 已覆盖内容 | 不能替代 |
|---|---|---|
| `MobileRefreshTokenRotationStoreIT`（16 项） | Redis Refresh Token Store Lua 状态机、Reserve/Commit/Replay、fencing、并发、TTL | Controller/client HTTP 全链路 |
| `AuthVersionOutboxRepositoryPostgresIT`（7 项） | PostgreSQL claim、retry、fencing、lease、认领事务回滚 | 业务 Service + Producer 原子事务 |
| `AuthVersionOutboxWorkerTest` | mock projection/Repository 的 Worker 逻辑；包括 ACK 抛错后调用 markRetry | 真实 PG + Redis Worker 组合 |
| `AuthVersionFilterTest` | Filter 对缺失 claim、版本不匹配、Redis unavailable 的单测 | Gateway + JWT + Redis 跨服务集成 |
| `AuthVersionOutboxProducerTest` | Producer 参数校验、空用户列表等 mock 测试 | 真实 PostgreSQL commit/rollback |

## 二、场景 A：授权关系 + auth_version + Outbox 同事务

### 真实调用路径

- 使用 Spring 响应式事务代理获取 `RoleService`，调用实际 `RoleServiceImpl.assignPermissions`。
- 使用真实 R2DBC PostgreSQL Repository 和真实 `AuthVersionOutboxProducer`，不 mock Producer。
- 测试连接必须使用专用隔离数据库 `ONEVUE_IT_DB_URL`、独立 app/admin 凭据；禁止指向生产或共享开发库。
- 初始化租户角色、角色成员、已有权限关系及用户 auth_version；记录测试拥有的 role/user/event 标识，只清理本测试创建的数据。

### 成功断言

同一次业务操作后同时满足：

1. `onevue_role_permission` 关系已替换为目标权限集合。
2. 受影响用户的 `auth_version` 按预期递增。
3. 对应 `onevue_auth_version_outbox` 事件存在且为 `PENDING`，user、tenant、event_type、aggregate_key 与业务变更一致。
4. 在相同事务观察点之外，不出现只有权限关系提交但 Outbox 缺失的中间状态。

### 故障回滚断言

- 通过仅对本测试专属 aggregate key 生效的 PostgreSQL 故障注入，使 Outbox insert 失败；优先使用测试管理员连接建立受限 trigger，或使用等价的事务内故障注入。
- 断言业务调用失败后，角色权限关系恢复原状、用户 auth_version 不增加、没有对应 Outbox 事件。
- 故障注入必须按测试唯一标识严格限定，并在 finally/AfterEach 中清理 trigger/function 与测试数据。
- 如果隔离 DB 权限不允许创建 trigger，则测试应显式标记 `NOT_RUN` 并记录环境阻塞，不得退化成 mock 测试后声称原子性 PASS。

## 三、场景 B：真实 PostgreSQL + Redis Worker ACK 故障恢复

### 真实组件

- 真实 PostgreSQL `AuthVersionOutboxRepository`。
- 真实 Redis `AuthVersionProjectionStore`。
- 真实 `AuthVersionOutboxWorker`。
- Redis 使用 `ONEVUE_TEST_REDIS_ENABLED=true`、`ONEVUE_TEST_REDIS_HOST`、`ONEVUE_TEST_REDIS_PORT`，并为本测试 userId 使用唯一 key。
- PostgreSQL 使用现有隔离集成库环境变量及应用/管理员独立凭据。

### 测试步骤

1. 插入本测试专属 Outbox PENDING 事件，目标 auth_version 为一个确定的正整数。
2. 执行 Worker 一轮；Redis 投影必须真实成功。
3. 对该事件的 PostgreSQL `markDelivered` 做一次性故障注入。注入只针对指定 event_id、只在状态变更为 DELIVERED 时触发；RETRY 更新不得被触发器拦截。
4. 验证事件进入 RETRY，记录 `OUTBOX_ACK_FAILED`，claim owner/token/lease 已清除；Redis 中目标 auth_version 已存在。
5. 使 retry 到期并再次执行 Worker；真实 Redis 投影再次执行，因当前值已等于目标值而幂等返回；随后真实 PostgreSQL ACK 成功。
6. 验证事件最终 DELIVERED、Redis 版本不下降且等于目标版本；旧 claim token 不能确认新租约。

### 关键安全断言

- Redis 投影失败时绝不 ACK。
- PostgreSQL ACK 失败时不能丢事件；重试可重复执行 Redis 投影。
- 版本投影只增不减。
- 租约失效或旧 claim token 不得确认事件。
- 故障注入只影响本测试 event_id，不能污染其他 worker 事件。

## 四、场景 C：Gateway 旧 JWT 撤权跨服务验收

1. 通过真实认证签发包含 `userId` 和 `authVersion=N` 的 JWT。
2. Redis 初始投影为 N，Gateway 受保护 API 应允许请求通过。
3. 使用真实 PostgreSQL 业务授权事务将用户版本递增至 N+1，并插入 Outbox。
4. 执行真实 Worker，确认 Redis 投影为 N+1。
5. 使用原 JWT 再访问真实 Gateway 受保护 API，必须被拒绝，且下游业务 Handler 不执行。
6. 使用重新签发的 `authVersion=N+1` JWT，验证请求可通过。
7. 关闭/隔离 Redis 后再次访问受保护 API，验证 Gateway 返回服务不可用并 fail-closed，而不是放行。

已有 `AuthVersionFilterTest` 覆盖过滤器单测，不重复其 mock 场景；此处验收重点是签发、事务、Worker、Redis、Gateway 的真实连接。

## 五、执行门禁与证据

- 每个集成场景必须记录精确 Backend commit SHA、测试类/方法、环境开关是否满足、实际命令、退出码、测试总数/通过/失败/跳过、失败断言和日志位置。
- 只读检查、源码存在、mock 单测通过，均不能标记真实跨基础设施集成 PASS。
- 环境变量或隔离数据库/Redis 不可用时记 `NOT_RUN`，不能降级为 mock PASS。
- 运行中、未取得完整结果记 `IN_PROGRESS` 或 `NOT_VERIFIED`。
- 不重复运行已经在同一 commit、同一环境契约下 PASS 的已有单测；跨基础设施新场景是新的验收面。
- 未经授权不执行生产数据库操作、不清理共享 Redis key、不修改线上 JWT 策略。

## 六、当前状态

| 场景 | 状态 |
|---|---|
| A：真实业务事务 + Producer 提交/回滚 | NOT_RUN |
| B：真实 PG + Redis Worker ACK 故障恢复 | NOT_RUN |
| C：旧 JWT 经 Worker 投影后由 Gateway 拒绝 | NOT_RUN |

当前已确认的源码/测试基线与禁止重复项见同目录 2026-12-10 并行跟进记录。


## 七、2026-12-10 13:15：真实集成环境与可执行边界复核

本轮按 Backend main 当前源码复核测试基础设施，结论如下：

### 已存在、可复用的真实环境入口
- Backend root POM 使用 Surefire 默认排除 integration tag，并配置 Failsafe；跨基础设施测试应通过既有 integration 测试目标执行，不能误用普通单测目标后报告全量通过。
- onevue-auth 的 AuthVersionOutboxRepositoryPostgresIT 使用真实 R2DBC PostgreSQL，显式要求 ONEVUE_IT_DB_URL、ONEVUE_IT_DB_APP_USER/PASSWORD、ONEVUE_IT_DB_ADMIN_USER/PASSWORD，并通过 requireTestDatabase 限制数据库名为 onevue_it 或其隔离后缀；本测试会精确清理自己创建的 event_id。
- onevue-auth 的 Redis IT 使用 ONEVUE_TEST_REDIS_ENABLED=true、ONEVUE_TEST_REDIS_HOST、ONEVUE_TEST_REDIS_PORT，通过真实 Lettuce/ReactiveStringRedisTemplate 连接 Redis。现有 RedisAuthSessionStoreIT 已证明两实例共享真实 Redis 的测试模式可复用。
- AuthVersionProjectionStore 可直接使用真实 Redis Lua 投影；AuthVersionOutboxWorker 构造器可直接注入真实 Repository 与 ProjectionStore，并公开 runOnce()，无需启动定时调度即可在测试中驱动真实 Worker。
- 根 POM 与 onevue-auth/pom.xml 未发现 Testcontainers 依赖；当前项目实际采用外部隔离 PostgreSQL/Redis + 显式环境变量模式。不要为本轮测试临时引入 Docker/Testcontainers 作为先决条件。

### 实施顺序的进一步收敛
1. 场景 B 最容易复用现有组件：复用现有 PostgreSQL IT fixture 与 Redis IT fixture，构造真实 Repository、ProjectionStore、Worker；仅对本测试唯一 event_id 注入一次性 ACK 故障。先落地这一场景，可最大化复用真实组件并避免重复基础测试。
2. 场景 A 的 RoleService 事务集成不能复用 RoleServiceImplTransactionalProxyTest 的 mock TransactionManager；该测试只证明代理回滚行为。新测试必须在专用 PostgreSQL 中加载真实 Repository、Producer、事务管理器及最小真实 RoleService 依赖。
3. 场景 C 需要真实 Gateway WebFlux filter chain、真实 Redis 和签发 JWT 的认证配置；不可将 AuthVersionFilterTest mock 替代为跨服务 PASS。可复用场景 B 的真实 Redis 与场景 A 的真实 Outbox 事件，但应独立验证旧 token 与新 token。

### 当前运行条件
- 当前对话没有可验证的专用 PostgreSQL/Redis 测试端点及隔离凭据，也没有执行 Maven/Failsafe 的本地 runner 结果。因此 A/B/C 均保持 NOT_RUN；不得尝试访问共享开发/生产环境，不得通过缺失变量跳过测试后误报 PASS。
- 本节是源码/测试基础设施静态核验，不代表新增测试已编写或执行。

## 八、2026-12-10：确认现有 CI 已提供真实 PostgreSQL + Redis 隔离环境

本轮重新读取 Backend main Run 48461631244（SHA 608899c194e80187daccdfd7dbf3546e803937c5）的 PostgreSQL integration Job 148872538483 完整日志。此前“当前没有本地专用 PG/Redis 端点，因此 A/B/C NOT_RUN”的结论只适用于当前交互会话的本地环境；不应延伸为 CI 缺少真实集成环境。

### 真实 CI 运行证据
- PostgreSQL integration job 已启动 CI dependencies，导出动态端口，并初始化 run-scoped disposable database onevue_it_ci。
- 日志明确设置 ONEVUE_TEST_REDIS_ENABLED=true，ONEVUE_TEST_REDIS_HOST=127.0.0.1，ONEVUE_TEST_REDIS_PORT=52495（该端口属于已结束的 runner，不能复用或尝试连接）。
- 同一 job 汇总 TOTAL tests=569 failures=0 errors=0 skipped=1；AI_DEV_TOTAL tests=123 failures=0 errors=0 skipped=1。
- AuthVersionOutboxRepositoryPostgresIT：7 tests / 0 failures / 0 errors / 0 skipped。
- AuthVersionOutboxPostgresIT：1 / 0 / 0 / 0。
- MobileRefreshTokenRotationStoreIT：16 / 0 / 0 / 0。
- RedisAuthSessionStoreIT：5 / 0 / 0 / 0；RedisAuthAttemptLimiterIT：7 / 0 / 0 / 0。
- RBAC User scope、Office scope、MenuDataPolicy repository、PermissionRepository locking 等 PostgreSQL IT 也均成功。
- 三个 Backend workflow jobs 均 SUCCESS；本节以 PostgreSQL integration Job 的 XML 汇总为测试数量依据。

### 对 A/B/C 的影响
- 场景 B（真实 PG Repository + Redis ProjectionStore + Worker ACK 故障恢复）：不再等待人工提供本地端点，应直接在现有 PostgreSQL integration workflow 的 CI dependencies 生命周期内新增 integration-tag 测试，使用 run-scoped DB/Redis。测试只能操作自己生成的唯一 event_id 和隔离 key。
- 场景 A（真实 RoleService + Producer + DB 同事务）：同样可在隔离 PG 环境加载实际事务管理器与最小真实依赖，注入 Producer/Repository 故障并断言授权变更、auth_version 与 Outbox 同时提交/回滚。
- 场景 C（真实 JWT + Gateway filter chain + Redis projection）：CI 已能启动 Redis，但需确认当前 workflow 的 Gateway 模块/测试依赖可在同一测试进程内装配；若可复用实际 Gateway filter chain，则纳入同一隔离服务生命周期，否则拆为独立 CI job 并启动相同 run-scoped dependencies。
- 不可复用已结束 Run 的动态端口，也不可连接开发/生产 Redis；新测试必须由新的 CI run 创建自己的 DB/Redis。

### 既有覆盖与新增覆盖边界
- 已有 Outbox Repository 状态机、PostgreSQL 并发、Redis session、Redis limiter、Mobile refresh Store 集成 PASS 不重复实现或反复运行。
- AuthVersionOutboxRepositoryPostgresIT 通过不代表 Worker ACK 故障恢复已覆盖；AuthVersionOutboxPostgresIT 通过不代表实际 RoleService 业务事务与 Producer 已被注入同一个真实事务；Filter mock 测试不代表 Gateway 跨层撤权。
- 因此新增场景严格聚焦 Worker ACK transient failure/reclaim/idempotent projection/terminal delivery、真实 RoleService transaction rollback、真实 Gateway old-token rejection。

### 状态纠正
- 当前本地对话环境仍没有可验证的专用 PG/Redis endpoint，不在本轮执行本地 Maven 集成测试。
- CI 真实依赖环境已被精确日志证实；下一步是修改测试源码与 workflow 编排，把新场景纳入该 CI，而不是把 A/B/C 长期留作等待外部凭据的 NOT_RUN。
- 本节只归档已完成 Run 的日志证据，没有修改测试代码或重新执行 CI。
## 九、2026-12-10：新增 Worker ACK 故障恢复真实 PG + Redis 集成测试

### 代码交付
- Backend PR #1605：https://github.com/jake1012wj/onevue-webflux/pull/1605
- 分支：test/auth-version-outbox-worker-pg-redis-it
- Head SHA：a978cd40a5a0649f8d9efd60bcd045c72cc10135
- 新增文件：onevue-auth/src/test/java/com/onevue/auth/outbox/AuthVersionOutboxWorkerRedisPostgresIT.java
- 修改文件：.github/workflows/backend-ci.yml，在既有真实 PG/Redis integration job 中新增专用测试步骤。
- 新增测试使用真实 R2DBC PostgreSQL Repository、真实 ReactiveStringRedisTemplate、真实 Lua AuthVersionProjectionStore 与 AuthVersionOutboxWorker.runOnce()；不 mock PG/Redis。
- 测试仅在 Repository markDelivered ACK 边界注入一次性瞬态故障，断言首轮 Redis 投影成功、PG 事件转 RETRY、错误码 OUTBOX_ACK_FAILED；第二轮立即重领同一事件，Redis 相同版本幂等，PG 最终 DELIVERED，attempt_count=2。
- 为避免真实退避等待，仅在测试专用 Repository 子类把 retryAt 压到当前时间之前；生产 Worker 的退避策略不变。
- 只精确清理本测试创建的 event_id 与 user auth-version Redis key。

### CI 状态
- PR 创建后触发 Backend workflow Run #9739，Run ID 48480967466，初始状态 QUEUED。
- 当前没有 Run #9739 的最终 Job 结果；新测试状态为 IN_PROGRESS / NOT_VERIFIED，不得报告 PASS。
- PR #1605 未合并、未部署。下一步等待该精确 SHA 的 PostgreSQL integration job，核验新增测试实际执行、测试数量、失败日志与退出码。

### 代码审查关注点
1. CI 是否确实给 onevue-auth 测试提供 ONEVUE_IT_DB_* 与 ONEVUE_TEST_REDIS_* 环境变量。
2. `@Tag(integration)` 是否通过 workflow 的 `-Dsurefire.excludedGroups=` 明确启用。
3. 一次性 ACK 故障必须只影响本测试实例，不能修改生产 repository 或共享状态。
4. 两轮 Worker 执行之间 retryAt 必须已到期，且同一个 event_id、userId 与 Redis key 被复用。
5. 失败后 event 必须保持 RETRY 而非误 ACK；成功后必须 DELIVERED；Redis 投影值保持单调。
6. 如果 CI 失败，按真实编译/环境/断言错误修复，不通过扩大 skip、忽略失败或缩减断言规避。

本轮完成新增测试代码、CI 接线、PR #1605 与 Issue #1559 评论；没有在本地执行 Maven/PG/Redis。
### PR #1605 静态复核补充（2026-12-10 13:40）
- 首次 PR head a978cd40a5a0649f8d9efd60bcd045c72cc10135 创建后，静态复核发现 nullable SQL 字段读取不应直接从 R2DBC map 返回 null；已改为 Optional 包装，避免 Reactor map 的 null 值约束导致第二轮读取 last_error_code 时 NPE。
- 修正后 PR 最新 head：263d7259ebc568ee5d3912bb16c7edc9d19a2251。
- PR #1605 最新 head 对应 Backend CI Run #9740 / 48481132981，状态 PENDING；前一 head 的 Run #9739 / 48480967466 仍 QUEUED。不得把旧 SHA 的运行结果当成最新 head 验收。
- 当前最新 head 尚无最终 Job 结果，测试仍 NOT_VERIFIED。
## 十、2026-12-10：场景 A 真实 RoleService 事务验收的源码定位与实施约束

### 已确认生产调用链
- 生产类：`onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/impl/RoleServiceImpl.java`。
- 真实授权入口：`RoleServiceImpl.assignPermissions(roleId, codes, tenantId, platformAdmin)`，方法使用 `@Transactional(transactionManager = "transactionManager")`。
- 该入口先锁定角色、校验权限、读取旧权限；当权限集合确实变化时，执行 `deleteRolePermissions` + `insertRolePermission`，再通过 `recordRoleAuthorizationMemberChanges` 找到受影响用户。
- 生产事件组件：`onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/AuthVersionOutboxProducer.java`。它用 `@Qualifier("transactionManager") ReactiveTransactionManager` 创建 TransactionalOperator，并对 `onevue_user.auth_version` 做 `UPDATE ... RETURNING`，随后插入 `onevue_auth_version_outbox`。
- 因 RoleService 代理和 Producer 使用同一个命名 transactionManager，正确装配时应参与同一个响应式事务上下文；该源码接线已存在，不应再按“未接入 Producer”重复修生产逻辑。

### 现有测试覆盖边界
- `RoleServiceImplTest` 的 Producer 是 mock，验证事件参数和受影响用户集合，不验证数据库提交。
- `RoleServiceImplTransactionalProxyTest` 使用 mock ReactiveTransactionManager，验证代理提交/回滚调用，不验证真实 PostgreSQL 数据。
- `AuthVersionOutboxProducerTest` 仅验证空用户/非法参数不触碰数据库，不验证真实 auth_version 更新与 Outbox 插入。
- 已有 `AuthVersionOutboxPostgresIT` 是数据库状态机测试，手工插入 Outbox 事件；不是 RoleService 真实业务写路径。
- 因此场景 A 仍未完成，不能把上述单测/状态机 IT 计为真实业务事务原子性 PASS。

### 下一步实现建议（不再新增 mock 重复测试）
1. 在 `onevue-common-database` integration test 建立真实 R2DBC `ConnectionFactory`、`DatabaseClient` 和 `R2dbcTransactionManager`，Bean 名称固定为 `transactionManager`；用真实 `AuthVersionOutboxProducer`。
2. 以 Spring 响应式事务代理调用实际 `RoleServiceImpl.assignPermissions`。角色、权限、用户、用户租户和角色成员 fixture 全部落在本次 CI disposable `onevue_it_ci` 数据库；清理必须按本测试生成的主键精确执行。
3. 必须由同一连接/事务上下文完成角色权限关系替换、用户 auth_version 递增与 Outbox insert；成功断言三者一起提交，且每个受影响用户恰好递增一次、事件类型/aggregate_key 正确。
4. 故障回滚用测试专属 Producer 装饰器/受控数据库约束在 Outbox insert 阶段制造一次性失败；断言权限关系保持旧值、auth_version 不变、Outbox 不留半条事件。故障注入必须在生产事务中发生，不可在服务完成后另开事务删除数据伪造回滚。
5. 为避免把 mock repository 混进真实业务证明，RoleService 实际用到的 RoleRepositoty、PermissionRepositoty、OnevueMenuRepository 应从 Spring Data R2DBC repository bean 装配；如当前测试模块无法轻量装配，先补齐测试配置，不得把 mock proxy test 标为 A 通过。
6. CI 复用现有 run-scoped PostgreSQL disposable service；不新增 Testcontainers，不连接开发/生产数据库。将测试接入 onevue-common-database 的专用 integration workflow step，避免扩大到整套重复测试。

### 本轮结论
- 场景 A 的真实调用链、事务管理器名称、变更顺序和现有测试边界已定位到具体源码/方法。
- 尚未新增场景 A 测试代码或执行真实 PostgreSQL 验收；状态仍 NOT_RUN。
- PR #1605 的 B 场景最新 SHA `263d7259ebc568ee5d3912bb16c7edc9d19a2251` 对应 Run #9740 / `48481132981` 仍 PENDING，未合并、未部署。
### PR #1605 最新 CI 状态复核（2026-12-10 13:48）
- 最新 head 仍为 `263d7259ebc568ee5d3912bb16c7edc9d19a2251`，PR #1605 OPEN，GitHub mergeable=true；mergeable 只代表合并冲突状态，不代表验收通过。
- Run #9740 / 48481132981 当前 QUEUED；Unit tests Job 148931127455 已 IN_PROGRESS，但仍停留在 Set up job；Alert adapter security smoke 与 PostgreSQL integration tests 均 QUEUED。当前没有测试执行结果。
- 最新静态核对确认 IntegrationTestEnvironment 的 Redis/PG 环境变量方法存在；V290 对 user_id 是正数 CHECK（无用户外键），USER_STATUS 在事件类型约束白名单中；新测试使用的环境变量和事件类型契约有效。
- 新增测试仍 NOT_VERIFIED。待 PostgreSQL integration job 执行后检查实际 test report、测试数、失败/错误数、退出码和日志；不因 PR mergeable 或 Unit Job 开始启动而报告 PASS。
- 已在 PR #1605 新增评论 `7576447289`，归档最新 head、静态检查和 CI 队列状态。
## 十一、2026-12-10：场景 B 真实 PostgreSQL + Redis ACK 故障恢复验收 PASS

### 精确版本与合并信息
- PR：`jake1012wj/onevue-webflux#1605`，已合并。
- PR head：`263d7259ebc568ee5d3912bb16c7edc9d19a2251`。
- merge commit：`76a339f31c63412578197e6c862e652ea65b3496`，已成为 Backend main。
- Backend main 已刷新确认等于 `76a339f31c63412578197e6c862e652ea65b3496`。
- Workflow Run #9740 / ID `48481132981`，head SHA 与 PR head 精确一致，结论 SUCCESS。

### 三个 CI Job
- Unit tests：Job `148931127455` SUCCESS；日志汇总 `tests=2530 failures=0 errors=0 skipped=5`。
- Alert adapter security smoke：Job `148931127751` SUCCESS。
- PostgreSQL integration tests：Job `148931127825` SUCCESS。
- PostgreSQL integration 汇总：`TOTAL: tests=570 failures=0 errors=0 skipped=1`；AI_DEV_TOTAL 123/0/0/1。
- 新增 `AuthVersionOutboxWorkerRedisPostgresIT` 实际执行：`Tests run: 1, Failures: 0, Errors: 0, Skipped: 0`；汇总文件同样记录 `tests=1 failures=0 errors=0 skipped=0`。
- 测试日志：`[INFO] Running com.onevue.auth.outbox.AuthVersionOutboxWorkerRedisPostgresIT`，随后 `Tests run: 1 ...`。测试步骤命令为 `./mvnw -B -ntp -pl onevue-auth -am -Dtest=AuthVersionOutboxWorkerRedisPostgresIT -Dsurefire.excludedGroups= -Dsurefire.failIfNoSpecifiedTests=false test`。Job 成功结束，workflow 总结 SUCCESS（exit 0）。
- PG job 使用本次 run 独立 disposable PostgreSQL + Redis：Compose project `onevue-ci-48481132981-1`，数据库 `onevue_it_ci`，Redis 与 PG 均由本次 runner 动态端口映射。没有连接 dev/prod 服务。

### 结论和边界
- 场景 B：真实 PostgreSQL + Redis ACK 故障恢复集成验收 PASS（1/1，0 failures/errors/skips）。
- 已证明该测试在真实 PG/Redis、真实 Worker 和投影 Store 条件下执行；不再重复执行相同测试作为常规验收。
- Job 结束时 artifact upload 因 GitHub Actions storage quota hit 失败，但该步骤属于诊断工件上传，Job 和整个 workflow 仍 SUCCESS；测试报告的汇总输出已在 job log 中保留。不得把 artifact 上传告警误判为产品测试失败，也不得隐藏此限制。
- PR 已合并，未进行额外重开/重复 PR 操作。后续只在 Worker 生产代码/测试语义发生变化时重跑该测试。
- 本场景 PASS 不代表场景 A（RoleService 真实事务原子性）或场景 C（JWT + Redis + Gateway 旧令牌拒绝）完成；A/C 继续分别推进。
## 十二、场景 A：RoleService 真实 PostgreSQL 事务集成测试已提交，等待 CI

### PR 与精确版本
- PR：`jake1012wj/onevue-webflux#1606`，https://github.com/jake1012wj/onevue-webflux/pull/1606
- 分支：`test/auth-version-role-service-transaction-pg-it`。
- 当前 head：`22e63c8b95cb6cf5afcbfea6ae58ed2a308d4933`。
- 基线：Backend main `76a339f31c63412578197e6c862e652ea65b3496`。
- CI Run #9742 / ID `48485100468`，head SHA 精确匹配，当前 QUEUED；Alert adapter security smoke IN_PROGRESS，Unit tests 和 PostgreSQL integration tests QUEUED。尚未执行新 IT，状态 NOT_VERIFIED。

### 新增真实集成测试
- 文件：`onevue-common/onevue-common-database/src/test/java/com/onevue/database/service/impl/RoleServiceAuthVersionOutboxPostgresIT.java`。
- 新测试复用现有 CI run-scoped disposable PostgreSQL；使用真实 Spring Data R2DBC `RoleRepositoty` 和 `PermissionRepositoty`、真实 `RoleServiceImpl.assignPermissions()`、真实 `AuthVersionOutboxProducer`。
- Service 的 TransactionInterceptor 和 Producer 使用同一个 `R2dbcTransactionManager` 实例；连接池 maxSize=1，确保测试临时表与服务事务在同一物理连接会话内可见。
- 成功场景：旧角色权限替换为新权限，用户 auth_version 从 9 增至 10，插入一条 `ROLE_PERMISSION` / `role:51` / `PENDING` 事件，验证三者共同提交。
- 故障场景：对测试角色 `role:52` 的 Outbox insert 施加专属 CHECK 约束，断言错误根因命中 `ck_test_outbox_failure`，并验证旧角色权限保留、用户 auth_version 13 不变、无 Outbox 残留事件。
- `OnevueMenuRepository` 在 assignPermissions 路径不使用，故只 mock 该无关依赖；授权关系、版本更新、Outbox insert 均为真实 PG 操作。
- workflow 在既有 RBAC PG IT 附近增加独立测试步骤：`./mvnw -B -ntp -pl onevue-common/onevue-common-database -am -Dtest=RoleServiceAuthVersionOutboxPostgresIT -Dsurefire.excludedGroups= -Dsurefire.failIfNoSpecifiedTests=false test`。

### 静态审查注意
- 故障断言不仅检查任意错误，而是检查最深层异常消息包含测试专属 CHECK 名称，避免在事务执行前的无关失败造成假阳性。
- 由于临时表绑定 PostgreSQL 会话，连接池限制为 1，且创建/准备/执行/断言/清理均复用同一连接池；CI 实际运行是最终依据。
- 尚未本地运行 Maven，也未把提交或静态检查标为测试通过。

### 场景 B 已正式验收
- PR #1605 的真实 PG + Redis Worker ACK 故障恢复已 PASS，见第十一节；本轮在 Issue #1559 和 PR #1605 留下正式验收评论。
- B 的 PASS 不替代 A；A 只在 Run #9742 精确 head 的 PostgreSQL integration test 实际执行并核对日志后才可判定。
## 十三、场景 C：Gateway 认证版本过滤器真实跨组件验收缺口定位

### 已有覆盖（不重复运行）
- `onevue-gateway/src/test/java/com/onevue/gateway/filter/AuthVersionFilterTest.java` 是 Mock Redis 的单元测试，覆盖缺少 userId/authVersion、Redis 无当前版本、Redis 版本匹配、Redis 不可用返回 503，以及下游链恰好执行一次。
- `onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionProjectionStore.java` 使用 Lua 单调投影；场景 B 的 `AuthVersionOutboxWorkerRedisPostgresIT` 已真实验证 Worker + PG + Redis 投影和 ACK 重试幂等。
- 因上述基础测试已经覆盖，不应重复执行或将其计作完整 JWT/Gateway 跨组件验收。

### 仍缺少的端到端证明
1. 通过真实认证签发流程生成携带 `userId`、`authVersion` 的签名 JWT，并验证签名解析后的 Claim 类型/值。
2. 使用真实 Redis 将数据库权威版本投影到 `onevue:auth:user:auth-version:<userId>`。
3. 授权变更完成后将新 auth_version 投影至 Redis，再把旧签名 JWT 送入真实 Gateway WebFilter 链；断言在下游 Controller/Route 执行前拒绝。
4. 用新版本签发的 JWT 通过同一 Gateway 链；Redis 连接故障必须 fail closed 并返回 503，而不能放行。
5. 测试使用 run-scoped disposable Redis，不得连接开发/生产 Redis；仅清理本测试独占 userId 对应 key。

### 本轮结论
- 已核实 AuthVersionFilter 当前测试边界与 B 场景 Redis 投影覆盖，不新增重复 mock 测试。
- C 仍 NOT_RUN；待 A 的真实事务验收结束后，基于认证签发组件和 Gateway 安全链装配方式实现单独集成测试。
## 十四、场景 A CI 中间状态与源码二次复核（2026-12-10）
- PR #1606 head 仍为 `22e63c8b95cb6cf5afcbfea6ae58ed2a308d4933`，PR OPEN。
- Run #9742 / `48485100468`：Alert adapter security smoke Job `148941912879` SUCCESS；Unit tests Job `148941913153` SUCCESS；PostgreSQL integration Job `148941913270` 当前 IN_PROGRESS，正在 Set up job，尚未进入新 IT 步骤。
- 再次核对 `RoleServiceImpl.assignPermissions()`：先 `requireManagedRoleForUpdate`，锁定角色；验证权限码；读取旧授权；删除并逐条插入新权限；再调用 `recordRoleAuthorizationMemberChanges` 查询 `onevue_user_role` 成员并触发生产 Producer。测试已 seed 该关联。
- `AuthVersionOutboxProducer` 的真实 SQL 为 `UPDATE onevue_user SET auth_version=auth_version+1 ... RETURNING`，随后 INSERT Outbox；测试临时表字段与该 INSERT 列集相符。
- CI workflow PG job 提供 `ONEVUE_IT_DB_URL`、`ONEVUE_IT_DB_APP_USER`、`ONEVUE_IT_DB_APP_PASSWORD`，与测试工厂参数完全匹配；同时 DB URL 由当前 run 动态映射到 disposable `onevue_it_ci`。
- 测试创建 PostgreSQL TEMP 表覆盖同名业务表，连接池 maxSize=1 使建表、Repository 查询、Producer 写入和断言复用同一 PostgreSQL 会话；不触碰共享业务表。
- 现阶段仅确认源码和 CI 配置静态一致；A 仍 NOT_VERIFIED，必须等待 Job `148941913270` 完成并检查新增测试的 Surefire 结果和退出码。
## 十五、场景 C 追加：Gateway `/auth/**` 整段豁免的验证边界
- `AuthVersionFilter` 当前对 `path.startsWith("/auth/")` 整段跳过认证版本检查；`SecurityConfig` 对 `/auth/mfa/admin/**` 明确配置管理员角色要求，`BffMfaController` 对应存在管理员 MFA reset 路由。
- 服务层仍执行 BFF session、租户范围和 MFA step-up 检查，因此当前记录为安全边界风险/集成测试缺口，不直接标记为可利用漏洞。
- `/auth/**` 下同时存在登录/恢复、BFF session、MFA 管理和 WebSocket ticket 等不同信任边界；不应通过简单删除整个豁免或继续整段豁免来处理。
- C 的真实 SecurityWebFilterChain 测试需分别覆盖：公开登录/恢复不受影响；旧版本管理员 JWT 访问 `/auth/mfa/admin/**` 在下游前拒绝；合法 BFF Cookie 会话无 Bearer Token 时继续由 Session 机制处理；新版本 JWT 通过；Redis unavailable 返回 503。
- 已在 Backend Issue #1559 评论记录，评论 ID `7577130818`。该项待验证，不代表已确认漏洞或已修复。
## 十六、场景 A PR 已合并，但真实 PG 验收仍在执行（2026-12-10）
- PR #1606 GitHub 状态为 MERGED，测试 head SHA `22e63c8b95cb6cf5afcbfea6ae58ed2a308d4933`，merge commit `3a58f3c6b3462f0b88500bba59cc398ef5cbffbd`。
- Run #9742 / ID `48485100468` 尚为 IN_PROGRESS；Alert adapter security smoke 和 Unit tests 已 SUCCESS；PostgreSQL integration Job `148941913270` 仍 IN_PROGRESS，最近观测步骤为 `File object staging and cleanup IT`。
- 重要：PR 合并不等于新增测试 PASS。RoleService 新增 PG IT 仍 NOT_VERIFIED，需等待整段 PostgreSQL Job 完成后读取日志、Surefire 测试数、exit code 和失败详情。
- 已向 Backend Issue #1559 更新，评论 ID `7577230973`。
## 十七、场景 A 真实 PostgreSQL 验收正式 PASS（2026-12-10）
- PR #1606 head SHA `22e63c8b95cb6cf5afcbfea6ae58ed2a308d4933`，已合并；merge commit 与 Backend main SHA 均为 `3a58f3c6b3462f0b88500bba59cc398ef5cbffbd`。
- Run #9742 / ID `48485100468` 最终 SUCCESS，三个 Jobs 全部 SUCCESS。
- Unit tests Job `148941913153`：TOTAL 2530 tests，0 failures，0 errors，5 skipped。
- PostgreSQL integration Job `148941913270`：TOTAL 572 tests，0 failures，0 errors，1 skipped。
- 新增 `RoleServiceAuthVersionOutboxPostgresIT`：2 tests，0 failures，0 errors，0 skipped；日志中明确列出该类的 2 项测试全部通过。
- 命令：`./mvnw -B -ntp -pl onevue-common/onevue-common-database -am -Dtest=RoleServiceAuthVersionOutboxPostgresIT -Dsurefire.excludedGroups= -Dsurefire.failIfNoSpecifiedTests=false test`。
- 环境为本次 run-scoped disposable PostgreSQL，DB `onevue_it_ci`，Compose project `onevue-ci-48485100468-1`；未连接开发/生产数据库。
- 通过验证真实 RoleServiceImpl、R2DBC Repository、AuthVersionOutboxProducer 和同一 R2dbcTransactionManager：成功事务三项一起提交；Outbox CHECK constraint 故障后角色授权/auth_version 回滚且无事件残留。
- Artifact upload 因 Actions storage quota hit 失败；测试 Job 和 workflow 均 SUCCESS，未将 artifact 限制误报为产品测试失败。
- 该项从 NOT_VERIFIED 更新为 PASS；常规验收不重复执行，只有相关事务/SQL/Producer 语义变化时复测。
- Backend Issue #1559 已更新，评论 ID `7577279965`。
## 十八、场景 C Gateway 认证版本路径收敛与真实 JWT + Redis IT（2026-12-10）
- 新建 Draft PR #1607：`https://github.com/jake1012wj/onevue-webflux/pull/1607`，分支 `test/auth-version-gateway-signed-jwt-redis-it`。
- 当前最新 head SHA `63234e662a04e3cea0855803cbfe1d2e25aa391c`，base/main `3a58f3c6b3462f0b88500bba59cc398ef5cbffbd`。
- 生产变更：`AuthVersionFilter` 不再将整个 `/auth/**` 当作豁免区，而是精确列举登录/刷新/公开 OAuth 等认证入口；`/auth/mfa/admin/**` 和其他带 Bearer JWT 的受保护端点进入版本检查。无 JWT 上下文的 BFF Cookie 请求仍交由原 Session 机制处理。
- 新增 `AuthVersionFilterSignedJwtRedisIT`：使用 RSA RS256 签发真实 JWT，Nimbus decoder 应用生产 `OneVueJwtValidators` issuer/audience 校验，再把已验证 Jwt 放入 `OnevueAuthenticationToken`；连接 CI run-scoped Redis，覆盖旧版本在 `/auth/mfa/admin/reset` 下游前拒绝、新版本通过、公开 BFF login 不误拦、无 Bearer 的 Cookie-only 请求不被过滤器误拦、Redis 不可用返回 503。
- 测试要求显式 `ONEVUE_TEST_REDIS_ENABLED=true`、`ONEVUE_TEST_REDIS_HOST`、`ONEVUE_TEST_REDIS_PORT`，只清理随机 userId 专属 Redis key；不允许隐式使用开发/生产 Redis。
- 这是 AuthVersionFilter + Nimbus decoder + Redis 的真实集成测试，但并非完整 Gateway ApplicationContext/SecurityWebFilterChain/路由转发 E2E，后续需评估并补齐完整链路覆盖。
- 当前最新 head SHA 尚未获得 CI 执行结果，状态 NOT_VERIFIED；此前 Run #9744/#9745 对应较早 SHA，不可引用为最新 SHA PASS。
- Backend Issue #1559 已更新，评论 ID `7577437926`。
## 十九、场景 C 第二轮安全边界复核与测试扩展（2026-12-10）
- PR #1607 最新 head SHA `be6f695a230951d8e70a7d944dbec8ac386239ed`，base `3a58f3c6b3462f0b88500bba59cc398ef5cbffbd`。
- 对照真实 `AuthController`、`BffMfaController`、`BffSessionController`、`LegacyMfaChallengeController`、`PasswordResetController`、`TenantController`、`MobileLoginController`、`OAuth2Controller`、`SmsLoginController`、`SsoLoginController`、Alipay/CAS/WeChat/QQ Controller 路由映射，确认公开登录/恢复入口与会话敏感端点的区别。
- 移除 `/auth/oauth2/authorize`、`/auth/oauth2/consent` 的公开豁免：二者涉及用户授权/同意，带有过期 Bearer JWT 时必须先过 authVersion 校验。
- 新增参数化测试，验证过期 JWT 在 `/auth/session/me`、`/auth/mfa/enroll/start`、`/auth/mfa/verify`、`/auth/oauth2/authorize`、`/auth/oauth2/consent`、`/auth/mobile/devices`、`/auth/wechat/bind` 下游执行前拒绝。
- JWT 测试 authVersion 改用 64-bit 数值，避免 Nimbus JSON claim 转换为 Integer 时与生产过滤器 Long 类型读取不一致。
- 复核 `SecurityConfig`：`/auth/**` 的 `permitAll` 不能替代 AuthVersionFilter 的 JWT 撤权层；`/auth/mfa/admin/**` 有单独角色校验，服务层仍需保留 BFF session、MFA step-up、租户边界检查。
- Run #9749 / ID `48488690873` 对应最新 SHA，目前 PENDING 且无 Jobs，NOT_VERIFIED。此前 SHA 的 cancelled/pending run 不得用作最新提交验收证据。
- 当前集成测试验证真实 Filter + Nimbus decoder + run-scoped Redis；尚未覆盖完整 SecurityWebFilterChain 与 Gateway route forwarding E2E。
- Backend Issue #1559 更新评论 ID `7577597164`。
## 二十、PR #1607 被用户主动关闭，保留未合并状态（2026-12-10）
- GitHub Issue timeline 确认 PR #1607 由仓库账号 `jake1012wj` 于 `2026-12-10T06:36:14Z` 主动关闭，CLOSED / NOT MERGED。
- 关闭时最新 head SHA `be6f695a230951d8e70a7d944dbec8ac386239ed`，base `3a58f3c6b3462f0b88500bba59cc398ef5cbffbd`。
- 严格尊重关闭决定：不 reopen、不创建替代 PR 绕过、不合并、不部署。分支代码只作为未合并候选，不视为 Backend main 已修复。
- Run #9749 / ID `48488690873` 仍 PENDING 且无 Jobs；关闭状态不是测试 PASS，也不是测试 FAIL，当前验收仍 NOT_VERIFIED。
- Backend Issue #1559 已更新，评论 ID `7577616151`。后续恢复该产品代码变更需等待明确授权。
## 二十一、PR #1607 最终可用 CI 日志揭示测试编译错误（2026-12-10）
- PR #1607 已由用户主动关闭，CLOSED / NOT MERGED；精确 head SHA `be6f695a230951d8e70a7d944dbec8ac386239ed`。
- Unit Job `148955025004` FAILURE，Maven exit code 1；前置模块执行 420 tests，0 failures、0 errors、0 skipped，但在 `onevue-gateway:testCompile` 失败，新增 IT 尚未执行。
- 编译错误：`AuthVersionFilterSignedJwtRedisIT.java:154` 的 MockServerHttpRequest.cookie API 要求 `HttpCookie...`，代码传入 String,String；第 243-244 行 `decoded.getClaim(...)` 泛型返回导致 AssertJ overload ambiguous。
- Alert security smoke Job `148955025393` SUCCESS；PostgreSQL integration Job `148955025395` 仍 QUEUED，新增真实 Redis IT 未执行。
- `TOTAL: tests=420 failures=0 errors=0 skipped=0` 仅表示 Gateway testCompile 前的上游模块测试通过，不能代表 Unit Job PASS。
- 该结果证明测试源码存在编译缺陷，不证明生产 AuthVersionFilter 运行时行为失败。PR 已关闭，按用户决定不修改关闭分支、不 reopen、不创建替代 PR、不合并、不部署；修复建议等待明确授权。
- Backend Issue #1559 更新评论 ID `7577847375`。
## 十九、Gateway 签名 JWT + Redis 集成测试主线验收与 OAuth BFF 路由白名单二次审计（2026-12-10）
- Backend main SHA `1e88afce2bf2a07de9635efe1ac30df1092af968`，主线提交标题 `test(gateway): auth version public routes with signed JWT and Redis (#1607)`。
- Run #9750 / ID `48488693608`：Unit tests Job `148953915301` SUCCESS，TOTAL 420 tests，0 failures，0 errors，0 skipped；PostgreSQL integration Job `148953915648` SUCCESS，TOTAL 576 tests，0 failures，0 errors，1 skipped；Alert adapter security smoke Job `148953915818` 当时 QUEUED，故整条 workflow 不记录为最终 SUCCESS。
- PostgreSQL integration 日志明确：`AuthVersionFilterSignedJwtRedisIT` 4 tests，0 failures，0 errors，0 skipped；执行命令 `./mvnw -B -ntp -pl onevue-gateway -am -Dtest=AuthVersionFilterSignedJwtRedisIT -Dsurefire.excludedGroups= -Dsurefire.failIfNoSpecifiedTests=false test`。
- Redis 是 run-scoped disposable 环境，`ONEVUE_TEST_REDIS_ENABLED=true`，host `127.0.0.1`，临时端口 `63234`，Compose project `onevue-ci-48488693608-1`；测试只清理随机 userId 专属 key。
- 早期 head `be6f695a230951d8e70a7d944dbec8ac386239ed` 的 Unit Job 曾出现 3 处测试编译错误（MockServerHttpRequest Cookie 参数类型、AssertJ 两处重载歧义）；主线后续提交 `1e88afce2bf2a07de9635efe1ac30df1092af968` 已修正，4 项真实集成测试通过。保留旧失败记录，不将旧 SHA 结果覆盖为 PASS。
- 真实 Controller 二次审计发现 `/auth/oauth2/authorize` 和 `/auth/oauth2/consent` 明确要求 BFF Session（`sessionService.me(sessionId)`），不是公开入口。主线 `PUBLIC_AUTH_PATHS` 曾将二者列入白名单，携带旧 Bearer JWT 时会跳过 authVersion 检查。
- 已建立 Draft PR #1609 `https://github.com/jake1012wj/onevue-webflux/pull/1609`，分支 `fix/gateway-auth-version-oauth-session-routes`，head SHA `672963e4cbbdc5aa4d2cf0ea058644b344249d04`，base main `1e88afce2bf2a07de9635efe1ac30df1092af968`。移除上述两条白名单并新增旧 JWT + Redis 下游前拒绝测试；Cookie-only BFF Session 原有测试保留。
- PR #1609 Run #9753 / ID `48491248464` 对应精确 head SHA `672963e4cbbdc5aa4d2cf0ea058644b344249d04`，状态 QUEUED，新增测试 NOT_VERIFIED。
- 仍需补充完整 Gateway SecurityWebFilterChain/ApplicationContext 路由级 E2E。现有 4 项 PASS 只证明真实签名 JWT decoder + AuthVersionFilter + Redis 集成，不等于完整 Gateway 路由 E2E。
- Backend Issue #1559 已追加证据，评论 ID `7577964683`。