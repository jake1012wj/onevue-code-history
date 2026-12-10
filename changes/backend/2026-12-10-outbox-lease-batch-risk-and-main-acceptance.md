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


## 九、P0 授权撤权主链复核：修正历史缺口描述（2026-12-10）

本轮沿 main 当前源码继续追踪 Issue #1559，发现此前 2026-12-08 基线中的两条“未见版本递增”描述已被后续实现推进，必须以当前 main 为准：

### 已接入事务化 Outbox 的授权入口
- `AdminServiceImpl.saveUserDataPermissions`：用户数据范围真实变化后，在当前事务链调用 `authVersionOutboxProducer.recordUserChanges(..., "USER_DATA_SCOPE", ...)`。
- `AdminServiceImpl.assignRoles`：经 `replaceRolesAndRecord` 比较旧/新角色集合，仅实际变化时替换关系并调用 `recordUserChanges(..., "USER_ROLE_ASSIGNMENT", ...)`。
- `RoleServiceImpl.assignPermissions`：权限码变化后调用 `recordRoleAuthorizationMemberChanges(..., "ROLE_PERMISSION")`。
- `RoleServiceImpl.assignMenus`：菜单关系变化后写入角色成员授权变更事件。
- `RoleServiceImpl.assignDataDepts`：角色自定义机构范围变化后写入 `ROLE_DATA_SCOPE`。
- `RoleServiceImpl.assignUsers`：仅对角色成员集合差异用户写入 `ROLE_MEMBERSHIP`。
- `RoleServiceImpl.update`：角色编码、状态、数据范围、业务范围、字段权限等授权属性发生变化后，按角色作用域收集受影响用户并写 `ROLE_PERMISSION`。

### 生产端关键事务语义
`AuthVersionOutboxProducer` 使用主 PostgreSQL 的 `transactionManager`，对每个受影响用户执行 `UPDATE onevue_user SET auth_version = auth_version + 1 ... RETURNING auth_version`，随后插入 Outbox；事件写入行数不为 1 或版本更新失败会报错。其意图是让调用方授权变更、DB 权威版本递增和 Outbox 插入在事务中一起提交/回滚。Redis 投影由异步 Worker 完成，不能把 DB 事务提交等同于 Redis 投影已即时完成。

### 仍需审查的边界
- `AdminServiceImpl.assignRolePermissions` 在 `roleService.assignPermissions` 事务完成后，再逐用户执行 `sessionRevoker.revokeAll`。角色权限变更现已由 RoleService 的 DB Outbox 保障 authVersion 投影可重试；但 BFF Session 清理仍是后续独立步骤，必须确认失败时的重试/补偿、会话认证链是否同时检查 authVersion，以及该操作是否会造成旧 BFF Session 在 Redis 投影前继续可用。
- DB auth_version / Redis authVersion key 仍是 user-global（`onevue:auth:user:auth-version:<userId>`）；事件携带 tenantId 不等于 Redis key 已 tenant-scoped。需要明确跨租户权限变更时全局撤权是否为预期语义，并量化影响。
- 必须继续核对所有授权写入口、用户停用/删除/密码/MFA、全局角色成员、角色删除、租户成员关系等是否全部进入同一可靠 Outbox 机制；不能仅凭以上入口已接入就宣称全仓闭环。
- `AuthVersionFilter` 对 OneVue JWT 缺少 userId/authVersion 或 Redis key 缺失均 fail-closed；Redis 访问异常返回 503。仍需验证每种 Token 签发链都携带 claim、公开路径白名单无受保护端点误放行、BFF Session 和 Bearer JWT 两种链路行为一致。
- 当前 Outbox worker 的批量租约时序风险仍独立存在；本轮发现的授权入口 Outbox 接入不能替代前一节慢投影/多事件租约测试。

### 更正
此前历史记录中“assignRoles 与 saveUserDataPermissions 当前方法未见 authVersion bump/outbox”的表述属于旧基线观察；在当前 main 上已不再准确。请以本节源码 blob 为准：
- AdminServiceImpl：`29a64b6fa72987fd4ca611b3b08226b681b1476b`
- AuthVersionOutboxProducer：`26a3c87c4d3db0090d472eba979ad958bafc563c`
- RoleServiceImpl：`359b87de56f66cf471202054466d5901ddcdc04f`
- AuthVersionStore：`f509fc5efd25c61bbfb0914bc24f88be583548c0`
- AuthVersionFilter：`f87061b4f0855650e3e42a9ed6105c17d353f9f8`

执行边界：本节为 main 源码静态审查；未修改产品代码，未执行新增测试，未验证生产 Redis/Worker/BFF Session 实际运行态。


## 十、2026-12-10：BFF Session 撤权链第二轮复核

### 当前精确基线
- Backend main：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`。
- 本节只记录该 main 的只读源码事实；不代表产品代码已修改或新增测试已执行。

### 关键事实

1. **Gateway JWT 版本过滤器已是 fail-closed。** `AuthVersionFilter` 对 `OnevueAuthenticationToken` 要求同时存在 `userId` 与 `authVersion`；缺少任一 Claim 即拒绝。Redis key 不存在时拒绝，Redis 访问异常返回 503。公开白名单为精确路径集合，当前不包含 `/auth/oauth2/authorize` 和 `/auth/oauth2/consent`。
2. **版本投影为 user-global。** `AuthVersionProjectionStore` key 为 `onevue:auth:user:auth-version:<userId>`，Lua 脚本按十进制字符串单调推进；`AuthVersionStore.set` 不会以较低登录版本覆盖 Redis 已有高版本。事件中的 tenantId 不改变 key 粒度。
3. **角色权限写 Outbox 与 BFF Session revoke 分属两个阶段。** `RoleServiceImpl.assignPermissions` 在其事务中按角色成员写 `ROLE_PERMISSION` Outbox；随后 `AdminServiceImpl.assignRolePermissions` 串行调用 `sessionRevoker.revokeAll`。因此后续 Session revoke 失败不会回滚已完成的角色权限/DB auth_version/Outbox 事务。JWT 可在 Outbox Worker 投影后按新版本被拒绝，但 Cookie-only BFF Session 是否失效仍取决于 Session 撤销及其自身校验链。
4. **SessionRevoker 生产恢复机制尚未证明。** 接口约定撤销失败时返回错误，并提供仅供测试装配的 `noop()`；当前已读到的 `AuthOnlineSessionClient` 负责在线会话查询/踢出，不足以证明生产 `SessionRevoker` Bean 的完整实现、持久重试或失败补偿。
5. **Cookie-only 与 Bearer JWT 必须分开验收。** `AuthVersionFilter` 只对 `OnevueAuthenticationToken` 做版本校验；无此认证类型的 Cookie-only 请求不会由该过滤器校验 JWT Claim。因此不能把 stale Bearer JWT 集成测试等同于 Cookie-only BFF Session 已撤权。
6. **Outbox Worker 慢投影批量租约风险仍独立存在。** 当前主路径仍是 `claimBatch → concatMap(deliver)`，默认批量 50、租约 30 秒，未调用 Repository 的 `renewLease`。本轮没有复现、修复或运行相关测试。

### 下一批闭环任务

- 找到生产 `SessionRevoker` Bean 唯一实现及 auth 内部撤销端点，确认超时、非 2xx、网络中断和部分成功语义。
- 追踪 auth 端点实际失效的 Redis Session key、索引和 refresh token；确认是否有持久化重试、补偿或死信告警。
- 增加确定性集成测试：角色权限事务成功后模拟 Session revoke 超时/失败；分别验证旧 Bearer JWT 在 Redis 投影后被拒绝，以及 Cookie-only BFF Session 的最终行为符合明确契约。
- 对 user-global 版本语义作出业务决策并量化跨租户影响；未经决策不得直接修改 Redis key 或 JWT claim。
- 继续增加多事件慢投影/租约过期确定性测试；不得以现有单事件 Worker IT 替代。

### 源码证据

- AdminServiceImpl：`29a64b6fa72987fd4ca611b3b08226b681b1476b`
- SessionRevoker：`a4b7e545890258673a846fb0a23aacbfd61abdf1`
- AuthOnlineSessionClient：`73aad170c5ee6ca036632f3e5813e23e97e336c0`
- RoleServiceImpl：`359b87de56f66cf471202054466d5901ddcdc04f`
- AuthVersionFilter：`f87061b4f0855650e3e42a9ed6105c17d353f9f8`
- AuthVersionProjectionStore：`0a42ecce55f43c5392222f6641637f808abee4c7`
- AuthVersionOutboxWorker：`86d6452bed4feba0cfe16527cccf631d4440c3b3`

执行边界：GitHub main 源码静态审查；未修改产品代码、未新增或运行测试、未访问生产环境。生产 SessionRevoker 实现与 Cookie-only Session 运行态保持 `NOT_VERIFIED`。


## 十一、2026-12-10：生产 BFF Session 撤销实现定位与持久补偿缺口

### 生产调用链（main 源码）

1. `onevue-system/.../client/AuthSessionRevoker.java` blob `8d52255a0a2a8484533998639e0f67183b5f238c` 是 `@Component` 生产实现。通过 WebClient 调用 auth 的 `DELETE /internal/session/user/{userId}`，携带 `X-Internal-Token`，超时 3 秒；网络、超时、非 2xx 映射为 `ADMIN-SESSION-REVOKE-FAILED`。当前实现没有重试或持久化任务。
2. `onevue-auth/.../controller/InternalSessionController.java` blob `0f4a60ac0f7a5d3e23037d3e5c18048a5b3d7eb7` 仅在 BFF 开启时注册；校验内部令牌后直接调用 `sessionStore.deleteAllByUserId(userId)`。
3. `onevue-auth/.../session/RedisAuthSessionStore.java` blob `9004e30efbe4b8a19a6dfc7fc9915fc1a62a472f` 按用户 Session Set 索引逐条执行 Session key 删除、WebSocket 撤销 tombstone 写入与 Pub/Sub 通知，最后删除用户索引。任一步骤报错会中止 Reactor 链，索引删除不会继续。
4. 角色权限事务先于 `AdminServiceImpl.assignRolePermissions` 中的 Session revoke 完成；后续 HTTP 撤销失败不能回滚已提交的角色权限、DB auth_version 与 Outbox。当前没有发现该通用 revoke 路径创建 durable retry/outbox 的实现。

### 已有测试与真实覆盖范围

- `AuthSessionRevokerTest` blob `19221db122bcb09a495734355ea11c85b19110da` 覆盖 DELETE 路径、内部令牌、5xx 错误映射；未覆盖超时后的持久补偿。
- `InternalSessionControllerTest` blob `3b18812ece0a946b272375a28056a07dade4ce5d` 覆盖合法/非法内部令牌与存储调用。
- `RedisAuthSessionStoreIT` blob `3f59dbf0ae57866eb0d0f59b8000cd1b273520ef` 覆盖跨实例撤销、并发幂等、Redis 不可用 fail-closed，以及恢复后由测试显式再次调用撤销收敛。最后一项证明调用方重试可恢复，不证明生产有自动持久化重试调度。
- `RevocationStatusStore` blob `ec05794b5700d559660b9454bbc1398677192237` 属于管理员 MFA Reset 的 Session/WebSocket 两阶段状态，不是通用授权变更 Session revoke 的补偿队列。

### 静态风险推导

- Redis 在批量撤销中途故障时，前面的 Session 可能已删除，后面的 Session 仍在；用户索引保留，使后续重试可再次遍历，但生产客户端没有自动重试/持久任务。若调用方不重试，剩余 Session 会持续存在至过期或其他机制撤销。
- 角色授权 DB 事务与 BFF Session revoke 之间仍有独立失败窗口。异步 Outbox authVersion 投影可在之后拒绝旧内部 JWT，但不能证明 Redis 投影完成前 Cookie Session 已即时失效。
- WebSocket tombstone/PubSub 已在删除链中，但 Pub/Sub 丢失后的连接端最终收敛 SLA 尚未证明。

### 下一批任务

1. 为通用 Session revoke 建立持久化任务（与授权 DB 变更同事务 Outbox 或等价可靠任务），按 userId 幂等重试，记录 PENDING/PROCESSING/DELIVERED/DEAD 与失败原因。
2. 增加确定性部分失败测试：至少两个 Session，第一条删除成功，第二条在 tombstone/PubSub 处失败；恢复 Redis 后由 Worker 自动重试，确认所有 Session key、索引和 WS tombstone 最终状态。
3. 覆盖 3 秒 HTTP 超时但 auth 端已执行、响应丢失的场景；重试不得复活或误删其他用户 Session。
4. 单独验收 Cookie-only BFF Session 与内部 JWT 完整请求链，量化 DB Outbox 提交至 Redis authVersion 投影期间的旧会话窗口。
5. 对 authVersion 投影延迟和 Session revoke 队列分别建立指标、告警与 SLA。

执行边界：本节为 GitHub main 源码与现有测试静态审查；未修改产品代码、未新增或运行测试、未访问生产 Redis/容器。自动补偿缺口是静态审查结论，生产运行态仍为 NOT_VERIFIED。

## 十二、2026-12-10：密码、停用与租户成员关系写入口的 Bearer JWT 撤权缺口

### 精确基线
- Backend main：c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde。
- 本节只记录已读取源码的方法体；未运行测试或访问生产环境。

### 新增静态发现
1. AdminServiceImpl.resetPassword：先执行 SessionRevoker，再保存新密码与密码历史；读取的方法体未见 PASSWORD_CHANGE Outbox 或 DB auth_version bump。
2. AdminServiceImpl.changeOwnPassword：先执行 SessionRevoker，再保存新密码；读取的方法体未见 authVersion Outbox。
3. PasswordResetService.reset：密保自助重置直接更新 onevue_user.password、写密码历史，再调用 AuthSessionStore.deleteAllByUserId；该服务未注入 AuthVersionOutboxProducer，未见 DB auth_version bump 或 Outbox，也未将密码更新、历史、Session revoke 包在同一事务。
4. AdminServiceImpl.updateUser：status=0 时先 revoke Session，再更新 onevue_user.status；读取的方法体未见 USER_STATUS Outbox。
5. AdminServiceImpl.deleteUser：先 revoke Session，再删除当前租户 onevue_user_tenant 成员关系；仅当该用户不再属于任何租户时才删除全局用户。读取的方法体未见 TENANT_MEMBERSHIP 或 USER_DELETION Outbox。
6. AuthVersionOutboxProducer 的 EVENT_TYPES 已允许 USER_STATUS、TENANT_MEMBERSHIP、PASSWORD_CHANGE、USER_DELETION、MFA_RESET；但白名单允许不代表写入口已调用。
7. UserServiceImpl.bumpAuthVersion 当前将调用写为 MFA_RESET 事件，不能作为所有密码、停用、成员关系变更的通用版本更新证明。
8. Gateway AuthVersionFilter 的 fail-closed 比较只有在 DB auth_version 经 Outbox 投影推进后，才会使旧 Bearer JWT 因版本不匹配被拒绝；删除 BFF Session 不能替代 Bearer JWT 撤销。

### 影响与边界
- 上述写入口的 Session revoke 成功只证明 BFF Session 清理尝试完成，不证明已签发 Bearer JWT 已撤销。
- 用户只移除一个租户成员但保留其他租户成员时，user-global authVersion 应如何反映 tenantId 范围的授权变化，需要结合各下游服务的租户成员过滤逐一验收。
- 当前结论是静态审查发现；没有复现生产安全事件，也没有声称所有其他写入口均不存在 Outbox。

### 下一批修复与测试
1. 将 PASSWORD_CHANGE Outbox 接入管理员重置密码、本人改密、密保自助重置；密码、DB auth_version、Outbox 共用主库事务。
2. 将 USER_STATUS Outbox 接入用户状态真实变化路径；状态改变应按明确策略递增版本。
3. 将 TENANT_MEMBERSHIP Outbox 接入成员关系删除/状态变更；明确 user-global 版本与 tenantId 语义。
4. 全局用户最终删除写 USER_DELETION，并设计 Outbox 保留/外键策略，避免先删用户导致事件无法提交。
5. 增加 stale Bearer JWT 测试覆盖三种密码变更、用户停用、租户成员移除、全局用户删除；Cookie-only Session 独立验收。
6. 所有写入口使用统一事务、用户行锁、幂等重试；不可只在 Session revoke 前后添加非事务 Outbox。

执行边界：只读 main 源码静态审查；未修改产品代码、未新增或运行测试、未访问生产环境。
## 十三、2026-12-10：Outbox Producer 事务边界、Worker 默认关闭与最终删除顺序复核

### 重要补充
1. AuthVersionOutboxProducer.recordUserChanges 使用 TransactionalOperator(transactionManager) 包裹 auth_version 递增与 Outbox 插入；这两步自身是同事务原子操作。
2. 但 AdminServiceImpl.resetPassword、changeOwnPassword、updateUser、deleteUser 未见外层 @Transactional(transactionManager="transactionManager")；不能认为 Producer 自身事务会自动包住先前独立提交的密码/状态/成员关系写入。修复必须将业务写入和 Producer 调用放在同一 Reactive TransactionalOperator / 同一事务上下文。
3. PasswordResetService.reset 当前无外层事务；密码更新、密码历史、Session 删除不是一个 DB 原子事务。
4. AuthVersionOutboxWorker 和 AuthVersionOutboxSchedulingConfiguration 均由 onevue.auth.version.outbox.worker.enabled=true 条件启用；application.yml 未将其默认设为 true，application-dev.yml 仅导入 Nacos 配置。仓库源码无法证明实际 Nacos/生产实例启用了 Worker。部署开关与运行指标必须实查，否则标记 NOT_VERIFIED。
5. AdminServiceImpl.deleteUser 在最后一个租户成员移除时先删密码历史再删 onevue_user。V290 onevue_auth_version_outbox.user_id 是 BIGINT NOT NULL CHECK，未声明指向 onevue_user 的外键；因此可以在删除前同事务写 USER_DELETION 事件并保留事件记录。不能在删用户后再调用 Producer，因为 incrementVersion 需要更新 onevue_user 并 RETURNING auth_version。
6. 删除非最后一个租户成员与删除全局用户必须区分；前者是 TENANT_MEMBERSHIP，最后一个成员触发 USER_DELETION。V290 目前明确 tenant_id 是审计信息，认证版本采用 user-global 语义。

### 下一批具体实现约束
1. Admin 密码重置、本人改密、用户状态更新、租户成员删除/最终删除必须增加明确外层事务；确认 R2DBC TransactionManager、DatabaseClient、UserRepository 共用同一连接工厂。
2. 同事务完成业务字段/成员关系/密码历史写入、auth_version 递增、Outbox 插入；Outbox 插入失败必须回滚业务变更。
3. 密保自助重置注入 Producer，同事务完成密码、历史、PASSWORD_CHANGE；Redis Session revoke 应设计为提交后可靠补偿，不让远程 Redis/HTTP 调用破坏 DB 原子性。
4. 全局用户删除前先写 USER_DELETION 与 auth_version；确认 Outbox 保留、审计和投影策略。
5. 部署验收核对 Nacos/环境开关 enabled=true、Worker 实际运行、PENDING/RETRY/DEAD backlog、Redis 投影滞后与告警；无运行证据标 NOT_VERIFIED。
6. 增加确定性 PostgreSQL IT：Outbox insert 故障时业务写入回滚；覆盖删除事件留存、密码/状态/成员变更后的 stale JWT，以及 Worker 关闭时 backlog 告警。

执行边界：只读 main 源码、配置模板与迁移 SQL；未改产品代码、未运行测试、未访问实际 Nacos/生产配置或 Worker 指标。
## 十四、2026-12-10：Worker 批量认领租约未续期的时序风险与迁移纠正

### 源码事实
1. AuthVersionOutboxWorker.runOnce 调用 releaseExpiredLeases(batchSize,maxAttempts)，然后 claimBatch(workerId,batchSize,leaseDuration)，最后 concatMap(this::deliver) 顺序处理整个批次。
2. Worker 默认 batch-size=50、lease-duration=PT30S、max-attempts=12、fixed-delay=2000ms。deliver 的 Redis 投影后才 markDelivered；Worker 主链没有调用 Repository 已提供的 renewLease。
3. Repository.renewLease 已实现 event_id + worker_id + claim_token + 未过期租约约束；仓储 IT 验证了错误 worker、过期 lease 和旧 token 无法续租/ACK。但 Worker 本身不使用续租接口。
4. Redis/Postgres Worker IT 的 ACK 故障幂等用例只插入一条事件，未覆盖多事件慢投影；仓储 IT 也不能替代批次 Worker 时序验收。
5. 静态推导：批次前序事件耗时过长时，后续未处理事件的 30 秒租约仍在流逝；后续事件可能被 releaseExpiredLeases 回收，重复认领消耗 attempt_count，达到 12 次进入 DEAD。此为源码时序风险，未生产复现。

### 下一批确定性修复
1. 最小安全方案可先将 Worker claim batch-size 限制为 1；或实现逐事件/未处理事件续租机制。若保留批量认领，必须在首条慢投影期间确保后续事件 lease 不过期。
2. 新增 3 条以上同批事件测试，使用可控 ProjectionStore 阻塞首事件，确定性验证后续事件不会在未投影前耗尽 attempt_count 或进入 DEAD；禁止依赖 sleep。
3. 覆盖 Redis 慢响应、超时、ACK 故障、Worker 中断、续租失败与 claim token fencing。
4. 增加 claim、renew failure、expired lease、RETRY/DEAD backlog、最老事件年龄和投影延迟指标，并为 DEAD 配置告警与人工重放。

### 迁移版本纠正
- V290 文件本身的 event_type CHECK 不含 MFA_RESET；但 V291__auth_version_outbox_mfa_reset_event.sql 已 DROP/ADD CHECK 加入 MFA_RESET。
- AuthVersionOutboxMigrationTest 明确检查 V291 增加 MFA_RESET。完整迁移序列已允许 MFA_RESET，因此这不是当前 schema 缺陷；此前仅读取 V290 时的判断不完整，现正式纠正。

### 测试边界
- Worker Redis/Postgres IT 覆盖单事件 ACK 失败后的幂等重试；Repository Postgres IT 覆盖租约回收与 fencing；Producer 单测仅验证参数边界。
- 尚无证据证明 Worker 多事件批次自动续租，也尚无真实 PostgreSQL IT 证明 Admin 密码/状态/成员关系业务写入与 Producer Outbox 跨调用同事务回滚。
- 本轮只读源码、迁移和测试；未修改产品代码、未运行测试、未访问生产环境。
## 十五、2026-12-10：角色授权事务与 Cookie Session 撤销边界、密码/停用/成员撤权缺口

### 1. 角色权限变更的双链路边界
- `RoleServiceImpl.assignPermissions` 使用 `@Transactional(transactionManager = "transactionManager")`；权限关系变化后调用 `recordRoleAuthorizationMemberChanges`，在该调用链内执行 `AuthVersionOutboxProducer.recordUserChanges`。
- Producer 使用同名 `transactionManager` 创建 `TransactionalOperator`，将 `onevue_user.auth_version` 递增和 Outbox 插入放在事务操作中。按相同 Reactive TransactionManager/上下文语义，该调用应参与角色服务事务；仍需真实 PostgreSQL rollback IT 验证跨仓储失败时完整回滚。
- `AdminServiceImpl.assignRolePermissions` 等待 RoleService 方法返回后，才执行受影响用户的 `sessionRevoker.revokeAll`。因此角色权限和 JWT 版本 Outbox 已提交后，Cookie Session 撤销仍在事务外。
- 如果后续同步 Session revoke HTTP 调用失败，角色授权变更可能已提交，但 API 返回失败；客户端重试不能把它视为业务事务回滚。JWT authVersion 投影与 Cookie Session 删除必须分别验收。

### 2. 密码/停用/租户成员变更写入口
- `AdminServiceImpl.resetPassword`、`changeOwnPassword` 当前顺序是先 Session revoke，再更新密码/密码历史；方法体未调用 PASSWORD_CHANGE Outbox，未见外层同事务包裹。
- `PasswordResetService.reset` 直接更新密码、写历史，再调用 `sessionStore.deleteAllByUserId`；没有 AuthVersionOutboxProducer 调用。
- `AdminServiceImpl.updateUser` 在 status=0 时先 revoke，再更新用户状态及相关资料；当前方法没有外层 `@Transactional`，方法体未调用 USER_STATUS Outbox。
- `AdminServiceImpl.deleteUser` 先 revoke，再删租户成员关系；最后一个租户成员移除时再删密码历史和用户；方法体未调用 TENANT_MEMBERSHIP / USER_DELETION Outbox，也未见外层事务。
- Session revoke 不能替代 Bearer JWT authVersion bump。以上路径应将业务写入、auth_version 递增、Outbox 插入放入同一个 Reactive Transaction；最终删除用户应在删除 user row 前记录 USER_DELETION。

### 3. Session revoke durable outbox 设计建议
- Session 删除任务与 authVersion Redis 投影事件是不同副作用，不应复用 auth_version_outbox 的投影语义。
- 建议独立 session revoke outbox：event_id、user_id、event_type、aggregate_key、status、attempt_count、available_at、claimed_by、claim_token、claimed_until、last_error_code、created_at、delivered_at；增加幂等键、状态机约束、待处理/过期租约索引和事件身份不可变约束。
- 授权/密码/停用/成员变更事务内写入持久事件；Auth Worker 幂等调用 `deleteAllByUserId`，通过 event_id + worker_id + claim_token fencing，成功 ACK、失败退避、超限 DEAD 告警与人工重放。
- 现有同步 SessionRevoker 可暂留快速路径，但不能作为唯一持久化保证。实现前确认 system/auth 是否共享主 PostgreSQL ConnectionFactory 与 transactionManager，并用事件契约/端口避免模块循环依赖。

### 4. Outbox Worker 批量租约风险仍未修复
- Worker 默认 batch-size=50、lease-duration=PT30S、max-attempts=12；`runOnce` 顺序执行 releaseExpiredLeases、claimBatch、concatMap(deliver)，Worker 主链未调用 Repository.renewLease。
- 多事件慢投影确定性 Worker IT 仍缺失；建议先 batch-size=1 降低未处理事件持有租约风险，再实现/验证 fencing 续租。

### 5. 证据边界
- 本节基于 main 源码静态读取；没有产品代码修改、没有测试执行、没有生产 Redis/Nacos 检查。
- Backend main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde` 的 Run #9755 SUCCESS 仅证明该 SHA 对应 Workflow 的结果，不证明生产 Worker enabled、Session revoke SLA 或所有 Bearer JWT 撤权入口已闭环。
- `AuthVersionOutboxSchedulingConfiguration` 使用 `@ConditionalOnProperty(... enabled=true)`；未取得生产配置与运行指标前，Worker 启用状态必须保持 NOT_VERIFIED。
## 十六、2026-12-10：角色权限与 AuthVersion Outbox 同事务 PostgreSQL IT 证据补齐（纠正前述遗漏）

继续核对 Backend Run #9755 的 PostgreSQL integration job steps，发现该 Job 已执行 `RBAC 角色授权与认证版本 Outbox 同事务 PostgreSQL 集成测试`，Step SUCCESS。对应测试源码：
`onevue-common/onevue-common-database/src/test/java/com/onevue/database/service/impl/RoleServiceAuthVersionOutboxPostgresIT.java`。

测试使用真实 PostgreSQL、同一个 R2DBC ConnectionPool、同一个 R2dbcTransactionManager，并明确验证：
1. 正常提交时，角色权限关系变更、onevue_user.auth_version 从 9 增至 10、插入 PENDING ROLE_PERMISSION Outbox 事件同时成功。
2. 人为触发 Outbox 插入 CHECK 约束失败后，角色权限仍为旧值、auth_version 仍为 13、Outbox 事件数为 0，证明该角色权限路径的业务写入、版本递增和事件插入一起回滚。

因此此前“没有真实 PostgreSQL IT 证明角色授权与 Outbox 原子回滚”的概括不准确，现正式纠正。现有测试证明的是 `RoleServiceImpl.assignPermissions` 这条角色权限路径，不覆盖 AdminService 的密码修改、用户停用、租户成员删除，也不覆盖事务提交后的 Cookie Session HTTP 撤销。

Run #9755 exact head 为 `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`；Unit、PostgreSQL integration、Alert adapter security smoke 三个 Job SUCCESS。

## 十七、2026-12-10：按当前 main exact SHA 复核 Worker 实际实现

### 精确基线与源码
- Backend main：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`（本轮复核未发现新提交）。
- Worker：`onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionOutboxWorker.java`，blob `86d6452bed4feba0cfe16527cccf631d4440c3b3`。
- 调度配置：`onevue-auth/src/main/java/com/onevue/auth/config/AuthVersionOutboxSchedulingConfiguration.java`，blob `c5a51e7f7fab7429844b0a2cfd32c877c3d40bd0`。

### 本轮直接读取源码确认
1. Worker 默认 batchSize=50、maxAttempts=12、leaseDuration=PT30S。
2. `runOnce()` 先执行 `releaseExpiredLeases(batchSize, maxAttempts)`，再执行 `claimBatch(workerId, batchSize, leaseDuration)`，最后使用 `concatMap(this::deliver)` 顺序处理整批。
3. `deliver()` 执行 Redis `projectionStore.advance`，成功后调用 `markDelivered`；当前 Worker 主链没有调用 Repository 的 `renewLease`。
4. 调度配置要求显式设置 `onevue.auth.version.outbox.worker.enabled=true`；本轮未访问生产 Nacos、容器环境变量或运行指标，生产 Worker 实际启用状态仍为 NOT_VERIFIED。

### 当前风险判断
批次事件在开始串行投影前已同时认领并开始计算租约。若前序投影耗时超过租约时长，后续尚未进入投影的事件也可能先过期，并被其他轮询回收。该问题仍为源码时序推导，未证明生产已发生，也没有新增多事件慢投影测试或产品代码修复。

### Actions 与问题状态
- Backend Run #9755：ID `48496768330`，精确 SHA `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`，Unit、PostgreSQL integration、Alert adapter security smoke 三个 Job 均 SUCCESS。
- PostgreSQL Job 的 Worker Redis/Postgres 故障恢复、Outbox 仓储并发、角色授权与 Outbox 同事务步骤均 SUCCESS；这些测试没有覆盖同批多事件慢投影导致后续事件在投影前过期的时序。
- Backend Issue #1559 仍 OPEN；本轮新增评论 ID：`7579699936`。
- Admin Issue #435 仍 OPEN，评论数 44；Admin main 仍为 `b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`。
- 关闭 PR #436、#1608 的边界不变；本轮没有重开或创建替代 PR。

### 下一批修复顺序
1. 评估逐条/小批量认领作为最小安全方案，或设计覆盖等待队列的续租；不允许只扩大 timeout。
2. 增加确定性多事件测试：首事件通过可控 Reactor 闸门延迟，后续事件尚未进入投影时跨越租约边界；断言不会仅因排队等待耗尽 attempt_count 进入 DEAD。
3. 覆盖续租失败、旧 claim token fencing、Worker 中断、多实例竞争及 ACK 失败。
4. 增加租约过期、续租失败、投影失败、ACK 失败、DEAD backlog 和最老事件年龄指标。
5. 生产 Worker 开关、运行实例数、pending/retry/dead backlog、Redis 投影延迟与告警继续保持 NOT_VERIFIED，直到获得真实部署证据。

### 执行边界
本轮仅进行 GitHub 远程源码、Issue 与 Actions 元数据读取，并写入 Issue 评论及 Code History；没有修改产品代码，没有运行本地 Maven/PostgreSQL/Redis/Playwright 测试，也没有访问生产环境。所有未实际执行的验收保持 NOT_RUN / NOT_VERIFIED。


## 十八、Outbox Worker 默认单条认领的最小缓解（独立分支，未合并）

### 产品代码变更
- Backend 基线：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`。
- 分支：`fix/auth-version-outbox-single-claim-safety`。
- 提交：`c0898d4703debffd0212a52bb89c05e4456f5546`。
- 文件：`onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionOutboxWorker.java`。
- 将配置默认值 `batch-size` 从 50 调整为 1；在 `runOnce()` 方法文档中说明：默认逐条认领，避免未开始投影的后续事件在串行排队期间提前消耗租约；若需提升吞吐，必须先验证续租覆盖等待队列后再显式调大。

### 缓解边界
- 默认单条认领消除了默认配置下同一批次后续事件因排队而提前过期的风险。
- 不解决单条 Redis 投影本身超过 30 秒租约时长的问题。
- 显式配置仍可覆盖默认值；尚未实施 batch-size 硬限制或自动续租。因此不能称为完整修复。
- 尚未新增测试或执行构建；本提交测试状态为 NOT_RUN。
- 分支尚未创建 PR、未合并、未更新 main。没有触碰已关闭的 PR #1608 / Admin PR #436。

### 后续门禁
1. 增加默认配置绑定测试，确认 batch-size 未配置时为 1。
2. 增加多事件测试，确认默认逐条认领；覆盖首事件慢投影与后续事件等待边界。
3. 为单条慢投影实现带 claim token fencing 的续租，或明确可验证的租约超时策略。
4. 覆盖续租失败、旧 token fencing、Worker 崩溃、多实例竞争、ACK 失败。
5. 使用本地 Runner 对精确分支 SHA 执行相关单元与 PostgreSQL/Redis IT；当前未执行，保持 NOT_RUN。
6. 在获得测试证据前，不将分支提交标记为 PASS，也不合并。


## 十九、2026-12-10：Outbox Worker 单条认领硬约束

### 产品代码与测试变更
- Backend 分支：`fix/auth-version-outbox-single-claim-safety`。
- Worker 约束提交：`1fd3395e65c2efcbea555010c3905c09bf9b3cfb`。
- Worker 测试提交：`92381b6a8ec1e2e728dd0ca378a5e8e9e694ed52`。
- Worker 构造校验由允许 1–500 改为仅允许 `batch-size=1`；续租主链接入并完成验收前，显式配置 2 及以上会启动失败，避免配置覆盖重新打开批量预认领风险。
- Worker 单测统一使用单条认领参数，并新增大于 1 必须拒绝的测试。

### 证据边界
- 已回读两笔提交的真实 diff；测试参数同步为 1。
- Maven、PostgreSQL/Redis IT 和本地 Runner 均未执行，测试状态为 `NOT_RUN`。
- 若 Nacos 或环境变量仍显式配置 batch-size 大于 1，Worker Bean 将无法创建；发布前必须核对配置并调整为 1。
- 单条投影超过 lease-duration 时仍可能过期；Worker 续租尚未接入，因此不是完整租约修复。
- 分支未创建 PR、未合并、未更新 main。


## 二十、2026-12-10：Worker 投影期间续租与失效租约 fencing

### 产品代码提交
- Worker 续租提交：`e709ba806337794711c9d31aa8e9b5a350907b59`。
- Worker 租约失效处理提交：`0d870574cdae5ee135751424a577a91d837f0763`。
- 续租异常统一 fail-closed 提交：`a905d57f5fb40b153ecf3c2e52479e1ac8a464f3`。
- 测试提交：`473d2ada937ee0d2497cfbb421ec03a10e4d567f`、`35d8d89afb920b4fb1e8c5fb9cc6af36c094122e`。

### 实现行为
- `AuthVersionOutboxWorker` 在 Redis 投影仍未完成时，按 lease-duration 的三分之一周期调用仓储 `renewLease(eventId, workerId, claimToken, leaseDuration)`。
- 续租返回 false 或数据库异常时，统一转换为租约续期失败，终止当前投影处理，不执行 ACK，也不使用可能已失效的 claim token 写 RETRY/DEAD；事件交由过期租约回收流程处理。
- ACK 返回 false 表示租约已失效，Worker 不再拿同一旧 token 尝试写 RETRY。
- `markRetry` / `markDead` 返回 false 时不再静默当作成功，而是报租约失效。
- Worker 对 lease-duration 增加 3 毫秒至 24 小时的边界校验。
- 新增虚拟时间 + Sinks 闸门测试，覆盖慢投影期间续租、续租返回 false、续租数据库异常、旧租约 ACK 失败不再尝试旧 token RETRY。

### 仍需验证的边界
- GitHub Commit API 已回读提交 Diff；尚未运行 Maven、PostgreSQL/Redis IT 或本地 Runner，所有新增测试保持 `NOT_RUN`。
- 当前续租周期基于 Reactor `Flux.interval`；必须通过本地真实 Reactor 测试验证虚拟时间、取消传播、数据库慢响应及投影取消语义。
- Redis 投影操作若在续租失败时被取消，需确认其副作用具备幂等性；当前设计依赖版本单调推进及重复投影安全性。
- 若续租数据库错误，Worker 会停止本轮并等待租约回收；需要监控该错误及租约回收延迟。
- 不代表 Redis/PostgreSQL 生产环境已验证，不代表 Worker 已在生产启用。
- 分支仍未创建 PR、未合并、未更新 main。

- 后续补充提交 `34c212b0c5de2be28d18580c6af8507dbce47074`：每次续租调用增加不超过续租周期的响应超时，避免数据库续租请求长期悬挂导致心跳排队并错过租约窗口。该行为同样尚未执行测试验证。


## 二十一、2026-12-10：修复续租成功误触发投影取消的控制流缺陷

### 缺陷与修复
- 复核 `AuthVersionOutboxWorker` 发现：`takeUntilOther(leaseRenewalGuard(event))` 会在 guard 发出任意元素时终止上游；原续租 guard 在 `renewLease()` 返回 true 时仍发出 interval 心跳值，导致第一次成功续租就可能取消尚未完成的 Redis 投影。
- 修复提交 `434bdcd8575faa7b5935e7c549e77589f63f27f2`：续租成功值经 `filter(renewed -> !renewed)` 丢弃，只在 false 或异常时通过 guard 发出错误终止信号。
- 后续签名修正提交 `2074c2659baa1c9d2b73e863cf57837fe6ba3c4f`：使用 Reactor `handle((value, sink) -> ...)` 的双参数签名产生失败信号。
- 测试提交 `52512efa6ec94976bad036f4abcde6f54b8414b1`：慢投影虚拟时间推进 25 秒并验证成功续租两次后仍可完成投影及 ACK。
- 测试提交 `357291e1aa3fca5f11539639628c1020af6f618f`：覆盖第一次续租成功、第二次续租失败时中止，以及续租请求永久不返回时超时中止。

### 验收状态与风险
- 已回读 Worker 和测试文件内容；Push Actions 对应提交未发现运行记录。
- Maven、PostgreSQL/Redis IT、本地 Runner 均未执行，测试保持 `NOT_RUN`。
- 仍需真实验证 `takeUntilOther` 取消传播、Reactor 虚拟时间调度顺序、Redis 投影被取消后的幂等行为。
- 另一个尚未解决的设计风险：`claimBatch` 在认领时递增 `attempt_count`，而 `releaseExpiredLeases` 在租约过期且达到 maxAttempts 时直接进入 DEAD；Worker 多次崩溃/续租故障可能在投影未执行成功时消耗认领次数。需要区分认领次数与实际投递失败次数或设计单独的 crash-recovery 计数，不应直接宣称已解决。


## 二十二、2026-12-10：拆分 Outbox 认领、投影失败与租约过期计数

### 源码复核结论
- `V290` 的 `attempt_count` 在 `CLAIM_SQL` 每次认领时递增；`RELEASE_EXPIRED_SQL` 原先又用该值决定过期租约是否进入 `DEAD`。这会把 Worker 崩溃/失联消耗的认领次数混入 Redis 投影失败的最大重试次数。
- `V290` 触发器明确约束 `attempt_count` 只能在新认领时递增，因此不直接改变旧字段语义，采用向前兼容的 `V292` 新增独立计数。

### 本轮代码修改
- `V292__auth_version_outbox_failure_counters.sql`（提交 `af6036d579455769d84f6df6a91f3d9753a1ec81`）：新增 `failure_count`（投影/ACK 失败次数）和 `lease_expiration_count`（租约过期次数），均为非空、默认 0、非负约束，并添加中文数据库注释。
- `ClaimedAuthVersionEvent` 新增 `failureCount`；Repository 认领时读取该字段。
- `markRetry` / `markDead` 仅在当前有效 worker/token 条件匹配时递增 `failure_count`。
- 过期租约回收仅递增 `lease_expiration_count`，以独立计数决定是否 DEAD，不再消耗投影失败次数。
- Worker `recordFailure` 改为依据 `failureCount + 1` 判断投影/ACK 失败上限，并按失败次数计算退避；认领次数仍保留审计意义。
- 增加 PostgreSQL IT：验证租约过期不会增加 `failure_count`、会增加 `lease_expiration_count`；验证真实投递失败会递增 `failure_count`。
- 增加 V292 Migration 单测。

### 验收边界
- 已回读 Repository、Worker、DTO、V292、MigrationTest、RepositoryPostgresIT 的当前分支内容与提交 Diff。
- Maven / PostgreSQL / Redis 集成测试仍未执行，所有新增测试为 `NOT_RUN`；迁移在真实数据库的 Flyway 执行结果 `NOT_VERIFIED`。
- 当前 Worker 将同一 `maxAttempts` 数值同时作为投影失败上限与租约过期上限，但底层计数已经分离；后续可按运维指标和配置需求再拆分独立配置项。
- Worker 仍默认关闭，生产环境是否启用及 V292 是否已部署均 `NOT_VERIFIED`。


## 二十三、2026-12-10：数据库强制保护 Outbox 三类计数语义

### 本轮复核发现
- V292 已拆分 `attempt_count`、`failure_count`、`lease_expiration_count`，但 V290 原状态触发器尚未约束新字段的单调性和合法递增场景；仅有非负 CHECK 不足以阻止错误写入。
- 计数语义应满足：`failure_count + lease_expiration_count <= attempt_count`；每次认领最多对应一次有效投影失败或一次租约过期回收，两种计数不能在同一次状态转换中同时递增。

### 本轮修改
- 新增 `V293__guard_auth_version_outbox_failure_counters.sql`（`c375682b8f077617b52ea9cf149cc461b85a7203`）：增加计数总额不超过认领次数的 CHECK；替换状态触发器函数，要求 failure_count 只能在 CLAIMED -> RETRY/DEAD 的有效失败状态转换中递增 1；lease_expiration_count 只能在 CLAIMED -> RETRY/DEAD 且错误码为 LEASE_EXPIRED 的租约回收中递增 1；两类计数不能同时递增；禁止计数回退或跳增。
- MigrationTest 增加 V293 契约检查（`5bef49d645132d1fc8eb7590b2d88de4f9d61dee`）。
- PostgreSQL IT 增加直接从 PENDING 状态篡改 failure_count 必须失败的测试源码（`36dae82a2ca082a5fc138245c5752db4e2fe5df6`）。

### 验收边界
- 已回读 V290/V291/V292/V293 迁移及 V293 测试源码；仍未执行 Flyway、Maven 或 PostgreSQL IT。
- 最新提交 Actions 查询未见运行记录，不能宣称迁移或测试通过。
- 部署前必须在隔离 PostgreSQL 上验证 V293 对已有数据的约束可加、触发器替换无锁表风险/长事务问题，并验证合法的 RETRY、DEAD、LEASE_EXPIRED 更新均通过。


- V293 后续文档同步：PostgreSQL IT 前置条件从 V290–V292 更新为 V290–V293，提交 `4cc09aacf533c726e7050ffb4501c0a0ab7320d6`；确保执行说明包含新迁移。


## 二十四、2026-12-10：V293 触发器与 Repository SQL 对齐复核

### 本轮静态复核
- 对照 V290/V293 与 Repository 的 CLAIM_SQL、RELEASE_EXPIRED_SQL、renewLease、markDelivered、markRetry、markDead。
- 正常 claim 会递增 attempt_count 并清空 last_error_code；续租不替换 worker/token；过期回收会清除租约并写入 LEASE_EXPIRED；有效投影失败通过 markRetry/markDead 写入业务错误码。
- 发现 V293 原条件允许将 `failure_count` 与 `last_error_code=LEASE_EXPIRED` 同时递增，存在把租约过期误记为投影失败的计数分类漏洞。

### 本轮修复
- V293 增加 `NEW.last_error_code <> 'LEASE_EXPIRED'`，明确禁止租约过期进入 failure_count。
- MigrationTest 增加对应契约断言。
- PostgreSQL IT 新增四组场景：claim 只增加 attempt_count；markDead 只增加 failure_count；旧 claim token 在租约回收后不能增加 failure_count；LEASE_EXPIRED 不能伪装成投影失败。
- 提交：V293 `8e54b483a82a7ba3cfcf78d3e8dae546b59773ac`；MigrationTest `a224db6b56b02ac4acf624bda88593b5378dd209`；PostgreSQL IT `cdb333f5a5ec9202f5dbe9029e1848e516f2f3e8`。

### 验收边界
- 已回读 Repository、Worker、DTO、V290/V292/V293、MigrationTest 与 PostgreSQL IT 源码。
- 当前分支 HEAD 为 `cdb333f5a5ec9202f5dbe9029e1848e516f2f3e8`；Push Actions 无运行记录。
- Maven、Flyway、PostgreSQL/Redis IT 均 NOT_RUN；真实数据库触发器行为 NOT_VERIFIED。
- 注意：Worker 仍把同一个 maxAttempts 配置值传给投影失败阈值与租约过期阈值；计数已拆分，但阈值配置尚未拆分。本轮未改配置语义。


## 二十五、2026-12-10：Outbox 投影失败与租约过期阈值独立配置

### 本轮推进
- 将 Worker 原 `maxAttempts` 拆为 `maxProjectionFailures` 与 `maxLeaseExpirations`：前者只控制 `recordFailure()` 的投影/ACK 失败 DEAD 阈值；后者只传入 Repository `releaseExpiredLeases()`。
- 新配置键：`onevue.auth.version.outbox.worker.max-projection-failures`、`onevue.auth.version.outbox.worker.max-lease-expirations`，默认均为 12；环境变量 `ONEVUE_AUTH_OUTBOX_MAX_PROJECTION_FAILURES` / `ONEVUE_AUTH_OUTBOX_MAX_LEASE_EXPIRATIONS` 可覆盖。Worker 仍默认关闭，启用开关仍需外部显式配置。
- Worker 单测新增两个独立阈值用例；Redis+PostgreSQL Worker IT 的构造参数从旧 batch-size=20 修正为当前安全约束 batch-size=1，并传入两个独立阈值。
- 变更提交：Worker `f78fee27f51e80cf600ac61ed8d224f1987400e7`；WorkerTest `cdacfe486211f9bc1564cd9497c8ae6f846a9fba`；application.yml `3149bed2a88c10e6b0e9e51422350ba5d10a9961`；WorkerTest桩修正 `8751e78f66e1ce6fb5005a1efc15162b101820ec`；Redis/PostgreSQL IT 构造修正 `13250c784a626a6e03545bc3a6d2c1d8d5773889`。

### 额外发现
- `AuthVersionOutboxWorkerRedisPostgresIT` 原来仍传 batch-size=20，但 Worker 构造器已强制 batch-size=1；这会在测试初始化时直接失败。已同步修正为 1，避免集成测试无法启动。

### 验收边界
- 已回读 Worker、WorkerTest、Redis/PostgreSQL Worker IT、application.yml；确认 Worker 使用两个独立阈值，测试构造参数已同步。
- 当前分支 HEAD `13250c784a626a6e03545bc3a6d2c1d8d5773889`；Push Actions 暂无运行记录。
- Maven、单测、PostgreSQL/Redis IT 均 NOT_RUN；不能宣称测试通过。
- 仍需在真实集成环境验证 Nacos/环境变量的最终配置绑定、两类阈值触发 DEAD 的实际行为及 Worker 开关运行状态。

## 二十六、2026-12-10：独立阈值分支精确状态复核与验收阻塞确认

### 精确 Git 状态
- Backend 默认分支 main 当前 ref：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`。
- 工作分支 `fix/auth-version-outbox-single-claim-safety` 当前 HEAD：`13250c784a626a6e03545bc3a6d2c1d8d5773889`。
- GitHub compare：分支相对 main `ahead_by=35`、`behind_by=0`，共同基点为当前 main；尚未创建 PR，未合并。
- 对该 HEAD 的 Push workflow 查询返回空列表；不能将其描述为 Actions 通过。
- PR #1608 CLOSED / NOT MERGED；PR #1609 CLOSED / MERGED；Admin PR #436 CLOSED / NOT MERGED。遵守关闭决定，不重开、不向关闭分支推送、不创建替代 PR 绕过。

### 本轮源码复核
- Worker 当前 blob：`a814256698a6648d5f9b147cb5722ec1b5140e71`。构造参数分别为 `maxProjectionFailures` 与 `maxLeaseExpirations`；`recordFailure` 只使用投影失败阈值，`releaseExpiredLeases` 只使用租约过期阈值；`batch-size` 默认 1 且构造器拒绝非 1。
- application.yml 当前 blob：`72d97131dc4ff8304aedf6c39e14bac6ae55952f`。已提供两个阈值的环境变量映射，Worker enabled 没有在该文件中默认设为 true；仍须从真实 Nacos/部署环境确认是否有外部覆盖。
- Worker 单测 blob：`56f9a12547dbd69a9bb8b0637c1c3be1fa3968a7`；Redis/PostgreSQL Worker IT blob：`c0ae13ab63fb0ddf1e9ffa3c0f900f0d4715705e`。静态回读确认两个独立阈值测试和 IT 的单条认领构造参数。
- 对 GitHub code search 的旧键 `max-attempts` 查询返回 `total_count=0`，但响应标记 `incomplete_results=true`，因此只能记为未发现命中，不能据此证明所有外部 Nacos/环境配置已清理旧键。
- main 上 Worker 仍是旧 `maxAttempts` / 批量认领实现；新改动仅在独立分支，不得把分支源码当作 main 已交付。

### 当前验收结论
- 静态源码回读：PASS（仅静态）。
- Maven 编译/单测：NOT_RUN。
- V292/V293 Flyway 真实执行：NOT_VERIFIED。
- PostgreSQL / Redis IT：NOT_RUN。
- Nacos/环境变量最终绑定：NOT_VERIFIED。
- Worker 生产启用状态、积压指标、Redis 投影延迟和告警：NOT_VERIFIED。
- 本地 Runner：NOT_RUN；GitHub Actions：该精确 HEAD 无运行记录。

### 下一步执行顺序
1. 在隔离 PostgreSQL 中执行 V290–V293，验证历史数据约束可加、合法 CLAIMED→RETRY/DEAD/DELIVERED、LEASE_EXPIRED 回收及旧 token fencing。
2. 执行 Worker 单测和真实 Redis+PostgreSQL IT，特别验证 ACK 瞬态故障后的幂等收敛、续租取消传播和两个独立 DEAD 阈值。
3. 从部署/Nacos 实际配置读取 worker.enabled、两个新阈值及旧键残留；不因 YAML 默认值推断生产状态。
4. 完成后再转入 AdminService 角色/数据权限/密码/停用/删除写入与 auth_version + Outbox 同事务原子性；Cookie Session 撤销补偿继续独立设计。
5. Admin #435 按已归档的诊断契约推进，但不触碰关闭的 PR #436；保留已通过的基础 Job 和 video retry，不重复运行。

本节只记录本轮 GitHub 元数据与源码静态读取；未执行任何 Maven、Flyway、PostgreSQL、Redis、Playwright 或本地 Runner 命令。
## 二十七、2026-12-10：Backend main 授权写路径与密码撤权入口复核

### 已接入 Outbox 的授权路径（修正旧 Issue 描述）
- Backend main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`，`AdminServiceImpl.java` blob `29a64b6fa72987fd4ca611b3b08226b681b1476b`。
- `assignRoles()` 使用 `replaceRolesAndRecord()`；仅当角色集合真实变化时，替换 `onevue_user_role` 后调用 Producer 写 `USER_ROLE_ASSIGNMENT`。
- `saveUserDataPermissions()` 有 `@Transactional(transactionManager="transactionManager")`；仅当数据范围集合真实变化时，替换 `onevue_user_data_scope` 后写 `USER_DATA_SCOPE`。
- `RoleServiceImpl.java` blob `359b87de56f66cf471202054466d5901ddcdc04f`：`assignPermissions()` 对角色权限集合真实变化写 `ROLE_PERMISSION`；`assignDataDepts()` 写 `ROLE_DATA_SCOPE`；`assignUsers()` 对角色成员差异集合写 `ROLE_MEMBERSHIP`。
- `recordRoleAuthorizationMemberChanges()` 区分 GLOBAL 角色全局成员与 TENANT 角色租户成员；`recordRoleMemberChanges()` 按租户收集角色成员。
- `AuthVersionOutboxProducer.java` blob `26a3c87c4d3db0090d472eba979ad958bafc563c` 的事件白名单包含 `USER_ROLE_ASSIGNMENT`、`USER_DATA_SCOPE`、`ROLE_PERMISSION`、`ROLE_MEMBERSHIP`、`ROLE_DATA_SCOPE` 等；Producer 使用 `transactionManager` 的 TransactionalOperator。

### 仍存在的高优先级缺口
- `AdminServiceImpl.updateUser()`（main 文件约第 1331 行起）在停用时先 `sessionRevoker.revokeAll(id)`，随后更新 `onevue_user`、员工档案、成员角色与 Profile；本方法未见 `@Transactional`，未见 `USER_STATUS` Outbox 调用。Bearer JWT 的 auth_version 失效链因此仍未由该入口证明。
- `resetPassword()`：先撤销 Session，再更新密码并写密码历史；当前方法未见 `@Transactional`，未见 `PASSWORD_CHANGE` Outbox。会话撤销成功不等于已签发 Bearer JWT 失效；密码更新与历史写入也未证明同事务。
- `changeOwnPassword()`：与管理员重置密码类似，先撤销 Session，再保存密码和历史；当前方法未见 `@Transactional` 或 `PASSWORD_CHANGE` Outbox。
- `deleteUser()`：先撤销 Session，再删除员工、租户成员关系；若最后一个租户成员则删除密码历史和用户记录。当前方法未见 `@Transactional` 或 `TENANT_MEMBERSHIP` / `USER_DELETION` Outbox。最终用户删除事件必须在删除 onevue_user 前同事务写入，因为 Producer 的 incrementVersion 依赖 UPDATE onevue_user RETURNING auth_version。
- `PasswordResetService.reset()` blob `50ca38b0a810a5276a30545c5333f72fe1382f2b`：更新密码、写密码历史后调用 `sessionStore.deleteAllByUserId()`；当前类未见事务操作或 Outbox Producer 接线，仍需补同事务密码变更事件和 Cookie Session 持久化补偿设计。
- `assignRolePermissions()` 在 AdminService 中先调用已事务化的 `RoleServiceImpl.assignPermissions()`（该事务内已有 `ROLE_PERMISSION` Outbox），再串行调用 `sessionRevoker.revokeAll`。因此 JWT 版本事件与 BFF Cookie Session 撤销是两个不同副作用；Session revoke 失败可能发生在角色权限事务已提交之后，仍需独立 durable retry/outbox，不能把 JWT Outbox 当作 Cookie Session 补偿。

### 实施门禁
- 不在未核实同一 R2DBC ConnectionFactory / transactionManager 的情况下声称跨 Repository 与 DatabaseClient 已原子。
- 对 reset/change-own-password/updateUser status=0/deleteUser，先设计并实现业务写入、密码历史/成员关系写入、DB auth_version bump、Outbox 插入同一 Reactive transaction；用户最终删除必须先写 USER_DELETION 事件再删用户。
- Cookie Session 撤销另建持久化补偿语义，覆盖部分删除、Auth 端超时/响应丢失、幂等重试、Pub/Sub 丢失与最终收敛指标。
- 本节只做 main 精确 SHA 源码静态读取；没有修改产品代码或运行测试。上述路径的事务原子性、JWT 失效效果、Cookie Session 最终收敛仍需真实 PostgreSQL/Redis/API 验证。
## 二十八、2026-12-10：密码变更入口接入 auth_version Outbox（独立开发分支）

### 分支与提交
- 新建分支：`fix/password-reset-auth-version-outbox`，从 Backend main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde` 创建。
- `5e2f2c597f1bcb11c57e6675f625e5ee1a48c23e`：密保答案重置密码路径接入 `AuthVersionOutboxProducer`，添加 `@Transactional(transactionManager="transactionManager")`，密码更新、密码历史、`PASSWORD_CHANGE` auth_version + Outbox 与 Session 删除在同一 reactive transaction 链中执行。
- `139afcaf653cd6a606e2f155f17bbd787d9224fa`：管理员重置密码与本人修改密码也添加同一事务管理器的 `@Transactional`，密码保存、密码历史、`PASSWORD_CHANGE` Outbox 在同一事务链中执行；管理员重置使用租户上下文 tenantId，本人改密按 user-global 语义传 null tenantId。
- Producer 事件类型 `PASSWORD_CHANGE` 已在 main 白名单中；Producer 使用 `@Qualifier("transactionManager")` 对应的 ReactiveTransactionManager。三个入口均调用现有 Producer，不新增第二套 auth_version SQL。

### 本轮代码范围
- 修改 `onevue-auth/src/main/java/com/onevue/auth/password/PasswordResetService.java`。
- 修改 `onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java` 中 `resetPassword()` 与 `changeOwnPassword()`。
- 新分支相对 main ahead 2、behind 0；尚未创建 PR、未合并、未改 main。
- 未改 `updateUser(status=0)`、`deleteUser()`；`USER_STATUS`、`TENANT_MEMBERSHIP`、`USER_DELETION` 仍是下一批。
- Cookie Session 删除目前仍是同一调用链中的外部副作用；本改动没有建立独立 durable session-revoke outbox / retry worker，也没有证明 Pub/Sub 丢失后的最终收敛 SLA。

### 验收边界
- 静态回读确认三个密码入口都包含 `@Transactional(transactionManager="transactionManager")` 与 `PASSWORD_CHANGE` Producer 调用；仅为静态检查。
- GitHub Push workflow 对提交 `139afcaf653cd6a606e2f155f17bbd787d9224fa` 返回空列表。
- Maven 编译、单元测试、PostgreSQL rollback/Outbox IT、Redis Session revoke IT、本地 Runner：NOT_RUN。
- 必须补充验证：密码保存成功时 auth_version 与 Outbox 同事务提交；密码历史或 Outbox 插入失败时密码更新回滚；Session 删除失败时 DB 事务回滚；无效密保/密码不得产生事件；重复请求与并发改密语义。
- `PasswordResetService` 当前未发现专属测试类；需要新增测试或集成测试，不得将源码回读当作运行验收。
- 由于 Session 删除属于外部 Redis 副作用，DB 事务回滚不能恢复已成功删除的 Session；当前顺序偏 fail-closed，但不是跨系统原子事务。后续需独立 durable revoke compensation 设计。

本节仅记录源码修改、GitHub compare 与 workflow 元数据；未执行任何 Maven、PostgreSQL、Redis 或本地 Runner 测试。