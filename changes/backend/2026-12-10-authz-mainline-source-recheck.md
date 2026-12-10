# 2026-12-10 授权撤权主线源码复核

## 范围与基线

- 仓库：`jake1012wj/onevue-webflux`
- 分支：`main`
- 精确 HEAD：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- 对照问题：Backend #1559（P0 AUTHZ）
- 本记录类型：GitHub 源码静态复核；没有修改产品代码，没有执行 Maven/PostgreSQL/Redis 测试。

## 已在当前 main 确认的 JWT authVersion Outbox 路径

1. `AdminServiceImpl.saveUserDataPermissions`：锁定用户行，读取旧数据范围并与规范化目标值比较；仅实际变化时替换 `onevue_user_data_scope`，随后调用 `AuthVersionOutboxProducer.recordUserChanges(..., "USER_DATA_SCOPE", ...)`。
2. `AdminServiceImpl.assignRoles`：入口本身使用 `@Transactional`，调用 `replaceRolesAndRecord`；该 helper 在替换 `onevue_user_role` 后调用 Outbox 生产端。因此从当前源码结构看，用户角色关系、auth_version 递增和 Outbox 插入处于同一个调用方事务边界，仍需真实 PostgreSQL 回滚测试确认。
3. `RoleServiceImpl.assignPermissions`：使用 `@Transactional(transactionManager = "transactionManager")`；角色权限码发生实际变化时，调用 `recordRoleAuthorizationMemberChanges`，GLOBAL 角色枚举全部租户成员，TENANT 角色按租户查找成员，再写入 Outbox。
4. `AuthVersionOutboxProducer.recordUserChanges`：对用户去重，逐用户递增 PostgreSQL `onevue_user.auth_version`，并插入 `onevue_auth_version_outbox`；生产端使用主库 `transactionManager`。
5. `AuthVersionStore.set`：使用 projection `advance`，避免登录请求读取旧 DB 版本后覆盖 Redis 中更高的撤权版本。
6. `AuthVersionFilter`：对普通 `OnevueAuthenticationToken` 检查 JWT `userId/authVersion`；缺 claim、Redis key 缺失时拒绝放行，Redis 故障返回 503。

以上仅证明源码中存在这些实现路径，不证明生产 Redis 投影时延、事务传播、故障恢复或端到端撤权 SLA。

## 尚未关闭的风险

### Cookie Session 与 Bearer JWT 是两条独立撤权链

当前 main 的 `AdminServiceImpl.assignRolePermissions` 在 `roleService.assignPermissions(...)` 后调用 `concatMap(sessionRevoker::revokeAll)`。独立分支 `fix/role-permission-revoke-all-sessions-on-error` 的 delay-error 改动尚未进入 main；该分支测试仍需执行。JWT authVersion Outbox 不能代替 Cookie Session 删除，Session 删除也不能代替旧 Bearer JWT 失效。

### Cookie 撤权缺少持久化补偿证明

同步远程撤权失败后，仍需证明有持久化重试/补偿任务、幂等键、最大重试与告警。仅在当前请求中继续尝试后返回错误，不覆盖进程崩溃或服务重启场景。

### Reactive 事务传播需运行时验证

当前源码显示 `assignRoles`、`saveUserDataPermissions` 和 `RoleServiceImpl.assignPermissions` 都使用主库 `transactionManager` 的 `@Transactional`；前两者在事务链中调用 `AuthVersionOutboxProducer`，角色权限码由 RoleService 自身事务调用生产端。生产端内部还创建 `TransactionalOperator`。因此事务传播路径在代码结构上已对齐，但必须用真实 PostgreSQL 故障注入测试验证业务写入、auth_version 递增、Outbox 插入三者的原子回滚；静态注解不能代替运行时证明。

### BFF 开关配置一致性

独立分支 `fix/system-bff-session-revoker-conditional` 将 System 的 SessionRevoker Bean 与 `ONEVUE_AUTH_BFF_ENABLED` 对齐，并添加装配与 HTTP 错误映射测试。Auth 与 System 的部署环境是否设置相同值仍为 `NOT_VERIFIED`。

## 分支与验收快照

| 分支 | 相对 main | exact-head Push workflow | 测试 |
|---|---:|---:|---|
| `fix/system-bff-session-revoker-conditional` HEAD `38a8239ca5d812078d30a5f78540ee36acff7687` | ahead 6 / behind 0 | 0 | Spring/Maven NOT_RUN |
| `fix/global-role-cookie-session-revocation` HEAD `75a79dba5cda5f296dd817c171b28173133530bd` | ahead 7 / behind 0 | 0 | PostgreSQL IT NOT_RUN |
| `fix/role-permission-revoke-all-sessions-on-error` | 本轮未重新核对 | 本轮未重新核对 | Maven NOT_RUN |
| Admin `test/admin-ai-chat-provider-catalog-diagnostics-on-timeout` HEAD `24f131ec6872ccf7e0f6ead086d0eaa5aee952df` | ahead 4 / behind 0 | 0 | Playwright NOT_RUN |

Admin #435 仍 OPEN。没有创建 PR、没有合并、没有部署。历史 Run #2982 与 Run #9755 不作为上述新分支 SHA 的验收证据。

## 下一步

1. 为 Outbox 生产端和调用方事务传播增加真实 PostgreSQL 回滚测试。
2. 将 Cookie Session 撤销纳入持久化补偿/重试协议，并覆盖进程中断、重复执行与多用户部分失败。
3. 运行 BFF 条件装配与错误映射测试。
4. 运行 GLOBAL 角色跨租户 SQL IT。
5. 验证 Auth/System 的 BFF 环境变量/Nacos 配置一致性。
6. 对每个新 exact-head SHA 运行针对性本地 runner；未执行前保持 `NOT_RUN`。


## 追加复核：密码重置 Outbox 分支

分支 `fix/password-reset-auth-version-outbox` 相对 Backend main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde` ahead 8 / behind 0。当前可见差异包括 `PasswordResetService.reset`、`AdminServiceImpl` 和新增的 `AuthVersionOutboxProducerPostgresIT`。

### 已覆盖的测试设计（未执行）

新增 PostgreSQL IT 包含五个场景：
- 外层业务事务中 Outbox 冲突时，业务状态、auth_version 和 Outbox 一起回滚。
- Producer 单独提交时，版本递增与事件同提交。
- 并发用户变更串行分配版本，每个版本对应事件。
- 多用户处理遇到不存在用户时，前面用户版本递增整体回滚。
- 用户删除后，USER_DELETION 事件仍保留。

所有场景当前均为 `NOT_RUN`；没有 Maven/PG/Redis exact-head 执行记录。

### 密码重置 Cookie 撤权风险

`PasswordResetService.reset` 依次执行密码更新、密码历史写入、`PASSWORD_CHANGE` authVersion Outbox、`sessionStore.deleteAllByUserId`。这将 JWT 版本事件与 Cookie Session 清理纳入一个方法调用链，但不能把 PostgreSQL 与 Redis 操作视为一个原子事务。

静态审查未看到重置流程读取用户时使用 `SELECT ... FOR UPDATE`。因此，若并发登录在全量 Session 删除扫描之后创建新 Session，仍可能留下新会话。需要用户级 generation/epoch 栅栏，而不是只增加删除次数：
- Session 创建必须带预期 generation，并原子校验后写入。
- Session 刷新必须 CAS 校验 generation 与 Session version，拒绝旧请求复活 Session。
- 全量撤权先原子推进用户 generation；清理旧 Session 可以异步执行。
- Session 读取时比较 Session generation 与当前用户 generation，不一致或 generation 状态不可用时 fail-closed。
- generation 推进必须有持久化事件/重试/审计；进程重启后仍能恢复。
- Redis Cluster 下先核实 key hash tag 与 CROSSSLOT，不能假设跨 key Lua 可用。

另需验证 Redis 部分删除失败时 PostgreSQL 事务回滚的行为，以及“Redis 删除成功但 DB commit 失败”时的安全性与可观测性。后者会造成额外登出，但不应恢复旧授权。

Issue #1559 评论 `7583618049` 已记录上述静态发现与下一步。

## 追加复核：RedisAuthSessionStore 并发索引竞态（2026-12-10）

本节基于 Backend main 的精确文件 SHA：
- `RedisAuthSessionStore.java`：`9004e30efbe4b8a19a6dfc7fc9915fc1a62a472f`
- `AuthSessionStore.java`：`8ab6b5c91eb809c83315dc9604c13634ccaa0e6d`
- `AuthSession.java`：`07eec90e9db6f078fa7f77c41a738de0fb0b73e5`

### 已确认代码顺序

`save`：Redis `SET sessionKey` → `SADD userSessionsKey` → `EXPIRE userSessionsKey`，是多个独立命令。

`deleteAllByUserId`：`SMEMBERS userSessionsKey` → 对已读成员逐个 `DEL sessionKey` + tombstone/PUBLISH → `DEL userSessionsKey`。

因此存在一个由源码顺序直接推导的竞态：撤销方读取完 `SMEMBERS` 后，新登录执行 `SET` 并在撤销方最终删除索引前完成 `SADD`；撤销方随后删除用户索引，新 Session key 留存但已脱离用户索引。后续按 userId 撤销无法再通过索引发现它。该竞态目前是静态证明，尚未在 Redis 实例中运行时复现。

### Generation 缺失

- `AuthSession` 没有 user generation/epoch 字段。
- `AuthSession.version` 是会话自身版本；`touch`、`withInternalJwt`、`withSessionId` 都保留它，不能代表用户级撤权 generation。
- `AuthSessionStore` 没有 generation-fenced create、CAS refresh 或 advance-generation API。
- `find` 只检查解码和过期时间，不检查用户级 generation。
- `AuthServiceImpl.authenticate` 在后续 BFF Session 创建前完成认证上下文准备；仅在密码重置读取用户时加行锁，不足以阻止已在途登录在撤销后创建 Session。

### Redis Cluster 注意事项

现有 key 分别为 `onevue:auth:session:<id>`、`onevue:auth:session-pending:<id>`、`onevue:auth:user:sessions:<userId>`，没有共同 hash tag。当前实现没有多 key Lua；后续若引入 Lua 原子操作，必须先确认 standalone/sentinel/cluster 拓扑并设计 hash slot，避免 CROSSSLOT。实际生产拓扑仍为 `NOT_VERIFIED`。

### 必须落实的修复协议

1. Session 持久化 user generation。
2. 创建 Session 原子校验 generation，并原子写 Session 与用户索引。
3. refresh/upgrade 用 generation + Session version CAS，拒绝旧请求复活。
4. 撤权先原子推进 generation，物理清理旧 Session 可以异步进行。
5. find 比较当前 generation；缺失、读取失败或不匹配均 fail-closed。
6. 持久化撤权意图、worker lease、重试、幂等和告警，跨进程重启恢复。
7. 覆盖 SET/SADD 中断、SMEMBERS 后并发创建、索引删除竞态、refresh/revoke 并发、worker 重启与 Redis 故障。

Issue #1559 已追加评论 `7583679258`。本轮没有 Redis/Maven 执行，均保持 `NOT_RUN`；没有 PR、合并或部署。


## 追加复核：现有 Redis Session IT 的覆盖边界

Backend main 的 `RedisAuthSessionStoreIT` SHA `3f59dbf0ae57866eb0d0f59b8000cd1b273520ef` 使用 `RedisStandaloneConfiguration`，两个 Store 实例共享 Redis。当前覆盖：
- 双实例共享读写和全量撤销可见性；
- 两实例并发撤销幂等；
- Redis 不可用时读取/撤销 fail-closed；
- Redis 故障后显式重试可收敛。

当前没有覆盖：
- SET 成功后 SADD 失败的孤儿 Session；
- SMEMBERS 后并发 SET/SADD 与最终 DEL user index 的竞态；
- generation mismatch 拒绝读取；
- refresh/upgrade CAS 与 revoke generation 推进竞争；
- durable revoke worker lease、进程中断、lease 接管、重复处理；
- tombstone/PubSub 部分失败重试；
- Redis Cluster hash-slot。现有 IT 是 standalone 配置，不能作为 Cluster 验收。

Redis Store 单测 SHA `e893f277f5b6c6b8f06f54faee024540d045a5da` 主要验证顺序调用和异常传播，未验证上述竞态。

因此现有测试可以证明基础共享、幂等、fail-closed 和显式重试行为（执行前仍 NOT_RUN），不能证明并发登录/撤权安全或自动补偿闭环。Issue #1559 评论 `7583704040` 已补充该测试矩阵。


## 追加复核：PasswordResetService Outbox 分支的并发撤权边界（2026-12-10）

重新对照 Backend main 与 `fix/password-reset-auth-version-outbox`：
- Branch `PasswordResetService.java` SHA：`39df79b6febbb2f2ab63e73ee57a9895a3382c93`
- Main `PasswordResetService.java` SHA：`50ca38b0a810a5276a30545c5333f72fe1382f2b`
- Branch 相对 main：ahead 8 / behind 0，变更文件 3 个。

分支增加了事务 Outbox 记录 `PASSWORD_CHANGE`，并新增 5 个 PostgreSQL IT 场景（事务回滚/提交、并发版本事件、缺失用户回滚、删除用户事件保留）。这些是正向进展，但仍有边界：

1. 读取重置用户的 SQL 仍是普通 SELECT，没有 `FOR UPDATE`；更新密码按 id 更新。
2. Redis `deleteAllByUserId` 仍在 PostgreSQL 事务链中执行。数据库回滚不能恢复已删除的 Redis Session；Redis 部分失败也可能使 PG 回滚但 Redis 已产生部分副作用。
3. 即使补充行锁，也不足以阻止已在途、已完成密码校验但尚未创建 Session 的登录请求，在撤权之后创建新 Session。
4. 必须在 Session 创建时原子校验持久化 user generation；撤权先推进 generation，旧登录上下文随后创建 Session 必须失败。refresh/upgrade 也必须 CAS 校验 generation。
5. 当前五个 PostgreSQL IT 不覆盖 BFF Session 登录/撤权并发、Redis 部分删除、进程中断补偿。

因此该分支只能描述为“密码变更已接入 authVersion Outbox，并有 PostgreSQL 事务测试代码”；不能描述为“并发 BFF Session 撤权闭环完成”。Issue #1559 新增评论 `7583816346` 记录了该边界。分支 PostgreSQL IT/Maven/Redis 仍 NOT_RUN；未创建 PR、合并或部署。
