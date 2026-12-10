# 2026-12-10：用户停用与租户成员删除接入认证版本 Outbox

## 任务与基线

- 关联：Backend #1559（P0 授权变更后的 JWT / Session 撤权传播）。
- 仓库：`jake1012wj/onevue-webflux`。
- 基线：`main` / `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`。
- 分支：`fix/password-reset-auth-version-outbox`。
- 本节记录提交：`b2b92cfcb631e345f61c7e78e329fd80d0e0c545`。
- 分支当前相对 main：ahead 3 / behind 0；未创建 PR，未修改 main。

## 本轮代码变更

文件：`onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`

1. `updateUser()`
   - 加入 `@Transactional(transactionManager = "transactionManager")`，使用户状态更新、关联员工/Profile 更新和授权版本 Outbox 写入处于同一主库事务。
   - 仅当状态真实变化时写 `USER_STATUS`。
   - 仅在真实转换为停用状态时调用 Cookie Session revoke，避免普通资料更新或重复停用无意义地反复撤销。
   - Outbox 写入位于业务更新链末尾；若 Outbox 失败，事务应回滚业务状态（需集成测试确认）。

2. `deleteUser()`
   - 加入同一主库事务。
   - 删除当前租户成员关系后检查用户剩余租户成员数。
   - 若仍有其他租户成员，写 `TENANT_MEMBERSHIP`。
   - 若已无租户成员，先在用户行仍存在时写 `USER_DELETION`（Producer 需要更新 `onevue_user.auth_version`），再删除用户行。
   - 继续保留原有先撤销 Cookie Session、撤销失败则不执行删除的 fail-closed 顺序。

3. Producer 现有事件白名单已包含 `USER_STATUS`、`TENANT_MEMBERSHIP`、`USER_DELETION`，本轮未重复修改 Producer。

## 验证与限制

- GitHub commit diff 静态检查：PASS（确认只改上述 AdminServiceImpl 文件，改动点与预期一致）。
- 分支 compare：PASS（ahead 3 / behind 0，base SHA 与本节基线一致）。
- Push workflow 查询：未返回记录；不能作为测试通过证据。
- Maven compile / unit tests / PostgreSQL rollback + Outbox integration tests / Redis Session integration tests / 本地 Runner：NOT_RUN。
- 生产配置、Outbox Worker 实际启用状态、Redis 投影与撤权 SLA：NOT_VERIFIED。
- 事务注解与 Producer 使用同一 `transactionManager` 是代码层接线；Reactive 事务传播、真实 Flyway schema、最终删除时 Outbox 事件保留语义仍需 PostgreSQL 集成测试验证。
- Cookie Session Redis revoke 仍是事务外部副作用：若 Session 删除成功而后续 DB 事务失败，会产生安全侧 fail-closed 的提前登出；这不等于跨系统原子，也不等于 durable revoke compensation 已闭环。
- `auth_version` 当前为 user-global。移除单个租户成员会使该用户其他租户的旧 JWT 也失效，这是现有全局版本语义下的预期过度撤权成本，尚未改为 tenant-scoped。

## 下一步门禁

1. 为三个密码变更入口、用户状态变更、成员移除和最终删除补 PostgreSQL 集成测试：验证 Outbox 插入失败时业务变更回滚、最终删除事件保留、无状态变化不写重复事件。
2. 增加并发状态更新/并发成员删除测试，确认事件不会因竞态误写或漏写。
3. 验证 Cookie Session revoke 失败与 DB 回滚边界；独立设计持久化 Session revoke 补偿，不能用 JWT Outbox 替代。
4. 所有未执行测试继续标记 NOT_RUN；未验证的部署配置和撤权 SLA 继续标记 NOT_VERIFIED。
5. 不创建 PR、不合并、不修改 main，等待明确授权及本地 exact-head 验收证据。


## 后续增补：Producer 事务传播与最终删除事件 PostgreSQL IT

- 新增测试：`onevue-auth/src/test/java/com/onevue/auth/outbox/AuthVersionOutboxProducerPostgresIT.java`。
- 测试提交：`383766e6a4f3a937e91e0deb5aa1b61129860a0b`（后续清理修正：`f28147c677f29078fb9dbcc8eec6794b321e1775`、`a2bb01973e4ece85469dc19d96d0556685d85573)、`6f5ac2f3984ee305614fa987d4adb33e74a10d9b`）。
- 用例 A：预置同一用户下一版本的唯一键冲突，在外层业务事务中更新用户状态并调用 Producer；预期 Producer 插入失败时，状态和 auth_version 一起回滚，预置事件保留。
- 用例 B：成功调用 Producer 后，断言 auth_version 与 PENDING Outbox 事件同一提交可见。
- 用例 C：写入 USER_DELETION 后删除用户行，断言 Outbox 事件仍保留。
- 清理只按本测试随机生成的 user_id 删除该用户的事件及用户行，避免清理其他集成数据。
- 静态读取 V290 Migration 确认 outbox.user_id 没有声明指向 onevue_user 的外键；最终删除事件不会因用户行删除而被 FK cascade 删除。仍保留真实 PostgreSQL IT 作为运行门禁。
- 当前测试代码已静态复核无残留 eventIds 字段引用；但尚未执行 Maven 或 PostgreSQL，本组测试状态仍为 NOT_RUN，不能写 PASS。
- Backend 分支当前 compare：ahead 7 / behind 0，基线仍为 `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`；未创建 PR、未合并、未修改 main。


## 继续增补：Producer 并发版本分配与批量原子回滚

- Backend 分支新增提交：`a2a6912959d34c4757c328e61ead9609eaa77af3`。
- 扩展 `AuthVersionOutboxProducerPostgresIT`，增加两项真实 PostgreSQL 用例：
  1. 同一用户并发提交两种授权变更，验证 PostgreSQL 行锁串行化版本递增，最终版本从 1 到 3，且版本 2、3 各有且仅有一个事件。
  2. 一次批量事件先处理有效用户、后处理不存在用户，验证 Producer 内部事务回滚前一个用户的版本递增与 Outbox 插入，不留下半批数据。
- 测试类目前共 5 个用例：外层业务事务回滚、Producer 独立成功提交、并发版本分配、批量中途失败回滚、最终删除事件保留。
- 本轮精确 HEAD：`a2a6912959d34c4757c328e61ead9609eaa77af3`；compare main：ahead 8 / behind 0，base 仍为 `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`。
- 静态复核：测试文件 223 行、5 个 `@Test`，新增两项用例存在；commit diff 仅增加测试代码。
- Maven 编译、PostgreSQL IT、本地 Runner 仍 NOT_RUN；对应 Push workflow 查询为空，不能将测试源代码视为 PASS。
- 未创建 PR、未合并、未修改 Backend main；Admin PR #436 仍 CLOSED / NOT MERGED，不重开、不创建替代 PR。


## Cookie Session 撤权新增并发登录竞态风险（待验证，非已确认线上故障）

基于 main 源码再次核对 `RedisAuthSessionStore`：

- `save(AuthSession)` 依次写 Session key、加入用户 Session Set、刷新索引 TTL。
- `deleteAllByUserId(userId)` 读取用户 Set，逐个删除 Session 并发布 tombstone/PubSub，最后删除 user index。
- 当前所读实现没有展示 save 与全量撤权之间的用户级 generation/epoch 栅栏或原子协调协议。

由此识别出需验证的并发窗口：新 Session 若在撤权扫描/遍历期间完成保存，可能不在本轮撤权快照内。此处仅是代码级风险假设，必须继续追踪所有 Session save 调用点，并以 Redis 并发集成测试证实，不能写成已发生故障。

后续 durable revoke 设计约束：
1. 先持久化撤权意图，带稳定 operation ID、状态、重试、租约/claim token、完成时间。
2. Session save 与 revoke 必须通过用户级 generation/auth epoch 或 Redis 原子脚本/栅栏协调；不能仅依赖 Set 遍历。
3. 覆盖 Redis 部分失败、Pub/Sub 丢失、worker 崩溃、重复投递、租约过期、登录与撤权并发。
4. 明确 JWT auth_version 与 Cookie Session generation 的一致性策略，不能假设 DB 与 Redis 原子提交。

记录到 Backend #1559 评论：`7581043927`。本轮只做源码静态风险识别与问题记录，没有修改产品代码，也没有运行 Redis/PostgreSQL/并发测试。


## Session 撤权竞态追踪补充：refresh 可能复活已撤销的 sessionId

本轮沿 main 的 BFF 调用链追踪，确认需要优先防护的不是只有“新登录与撤权并发”，还包括旧 Session refresh：

- `BffSessionService.doLogin()` 和 `loginExternal()` 创建新会话后调用 `sessionStore.save()`。
- `refresh()` 先 `find(sessionId)`，刷新授权快照/内部 JWT，随后对同一个 sessionId 调用 `sessionStore.save(refreshed)`。
- MFA enrollment/verify rotate 路径也有保存新会话、删除旧会话或原 sessionId 升级写回。
- `logoutAll()` 调用 `deleteAllByUserId()`。

因此存在需由并发 IT 验证的旧凭证复活竞态：refresh 先读取旧 Session，撤权随后删除它，而 refresh 最后可能再次 SET 同一 sessionId。修复必须以用户级 generation/version fencing 拒绝陈旧 refresh 写入；Java 层先读版本再 SET 不足以避免 TOCTOU，generation 校验与写 Session 必须原子完成。

Redis 当前 save 命令顺序为 SET Session → SADD 用户索引 → EXPIRE；deleteAll 为 SMEMBERS → 逐个 DEL Session/写 tombstone/PUBLISH → DEL 用户索引。两者没有同一用户维度的原子条件写入。

额外边界：
- 仓库 application.yml 中 `onevue.auth.bff.enabled` 默认 `false`；实际 Nacos/环境覆盖值未核验，不能声称 BFF 已在生产启用。
- `PENDING_PREFIX` 是 MFA Pending Session key 前缀，不是 durable revoke marker。
- `RevocationStatusStore` 当前用于管理员 MFA reset/WebSocket 两阶段状态，不能直接当作通用撤权重试队列。
- 在选 Lua/CAS/锁协议前，必须核实 Redis standalone/sentinel/cluster 拓扑与 key hash-tag 约束，避免跨 slot 脚本和租约过期问题。

Backend #1559 新评论：`7581111337`。本轮仅静态追踪，没有修改产品代码，也没有运行 Redis IT。

## Redis 拓扑核对：不能直接假设多 key Lua 可用于生产

继续读取 `onevue-framework/config/redis/ReactiveRedisConfiguration` 与 `ReactiveRedisProperties`，框架明确支持 `standalone`、`sentinel`、`cluster` 三种 mode，默认值为 standalone。

因此，跨用户索引、Session key、tombstone 的多 key Lua 脚本不能在生产拓扑未确认时直接采用：Redis Cluster 要求脚本访问的所有 key 位于同一 hash slot，而现有 key 命名没有统一 user hash-tag，可能触发 CROSSSLOT。当前 Redis IT 使用 RedisStandaloneConfiguration，不足以证明生产为 standalone。

实施前必须核验运行环境/Nacos 的 `onevue.redis.mode` 与 `onevue.auth.bff.enabled`。若生产是 cluster，需设计兼容的 per-user fencing/数据布局迁移，或有租约续期与 fencing token 的协调协议；单纯 SET NX + TTL 锁不能保证租约过期后互斥。

Backend #1559 补充评论：`7581134130`。本轮仅静态读取框架配置，不代表已读取运行时 Nacos/生产环境值；未修改产品代码，未运行 Redis IT。


## 本轮复核：五处 Session save 写入点与 Outbox IT 静态审查

2026-12-10 再次刷新 Backend 分支与验收：
- `fix/password-reset-auth-version-outbox` HEAD 仍为 `a2a6912959d34c4757c328e61ead9609eaa77af3`，相对 main ahead 8 / behind 0。
- Backend #1559、Admin #435 仍 OPEN。
- 当前 HEAD 的 push workflow 查询为空；旧 SHA 的历史 Run #9755 不能作为当前分支验收。
- 本轮未运行 Maven、PostgreSQL、Redis 或 Playwright。

main 的 `BffSessionService.java` 当前共有 5 处 `sessionStore.save(...)`，位于源码行 252、280、310、443、696。后续 generation/fencing 改造必须覆盖全部写入点，不能只保护普通 refresh；MFA 新旧 Session rotate 也必须遵守同一用户撤权状态。

再次静态审查 `AuthVersionOutboxProducerPostgresIT` 的五个测试方法：
1. 外层事务冲突回滚；
2. Producer 独立提交版本与事件；
3. 同一用户并发版本分配；
4. 多用户批量中途失败回滚；
5. 用户行删除后 USER_DELETION 事件保留。
测试使用相同 ConnectionFactory 构造事务管理器以验证事务参与关系，但未实际执行，所有场景仍 NOT_RUN。

Backend #1559 新增复核评论：`7581189874`。


## 进一步确认：refresh 无版本 CAS，撤权竞态可能留下 orphan Session

精读 main 的 `BffSessionService.refresh()`、`AuthSession`、`RedisAuthSessionStore` 后确认：

- refresh 先 `find(sessionId)`，生成内部 JWT 后对同一 sessionId 调用 `save(refreshed)`，没有携带读时版本，也没有存储层 compare-and-set。
- `AuthSession.withInternalJwt()` 和 `touch()` 都保留 session-local `version`。现有字段不是 user-level revoke generation，不能阻止旧 refresh 写入。
- save 命令顺序为 SET Session → SADD user index → EXPIRE user index。
- deleteAll 命令顺序为 SMEMBERS user index → 遍历 DEL Session/tombstone/PubSub → DEL user index。

源码顺序推导出的风险（尚未通过真实 Redis 并发测试复现）：
1. refresh 在 deleteAll 读取 members 后写回同一 sessionId，可能在删除步骤完成后重新创建 Session。
2. refresh 在 deleteAll 删除 Session 后、删除 user index 前执行 SET/SADD，最后的 DEL user index 可能移除新索引而留下仍存在的 Session key（orphan Session）。
3. refresh 在 index DEL 后执行，则 Session 与新索引均可能重新出现。

验收不能只检查一次 find 为空；必须同时核对 Session key、用户索引成员、generation、tombstone 与 Pub/Sub 通知，并覆盖交错顺序。

修复要求：user-level generation/fencing 作为权威撤权版本；refresh 携带读取时 generation，由存储层原子校验后写入；区分新建 Session 与基于旧 Session 的更新，所有五处 save 写入路径均需纳入。不能复用现有 session-local version 充当 user generation。Redis Cluster 同槽约束仍需满足。

Backend #1559 新评论：`7581233782`。结论来自源码顺序推导，未通过真实 Redis 并发测试证明运行时发生；BFF 生产开关与 Redis mode 仍 NOT_VERIFIED。本轮未改产品代码、未运行测试。


## 五处 BffSessionService.save() 精确分类与存储接口契约

按 main 的五处 `sessionStore.save(...)` 调用上下文逐一分类：

1. `confirmMfaEnrollmentRotate()`：`withSessionId(generate())`，新 Session ID。
2. `verifyMfaRotate()`：`withSessionId(generate())`，新 Session ID。
3. `verifyMfaSession()`：原 Session ID 更新。
4. `refresh()`：原 Session ID 更新。
5. `upgradeSession()`：原 Session ID 更新。

写入协议不能一概而论：
- 两个 MFA rotate 应采用 CREATE-if-absent，并校验当前 user generation。它们虽然写新 ID，仍可能与全用户撤权并发，不能绕过撤权 fencing。
- 两个 rotate 当前先保存新 ID、再删除旧 ID；旧 ID 删除失败可能导致新旧并存。需要明确失败补偿/幂等清理，并保证全用户撤权能覆盖并发创建的新 Session。
- 三个原 ID 更新应使用 CAS：读取时捕获 user generation 与 session-local version，写入时原子验证；成功更新时 session-local version 单调递增。
- user-level generation 与 session-local version 必须分离。应用层“先读 generation、再普通 SET”仍存在 TOCTOU。
- 当前 `AuthSessionStore` 只有 `save/find/delete/deleteAllByUserId/findAll`，未区分 create、CAS update、generation-fenced revoke；接口契约需先补齐。

Backend #1559 评论 `7581278330` 记录了以上五条路径与要求。该轮为源码静态分析，未修改产品代码、未执行测试；生产 Redis topology/BFF 配置仍 NOT_VERIFIED。
