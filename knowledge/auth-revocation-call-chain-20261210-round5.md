# 2026-12-10 授权撤权调用链第五轮：纠正已接入 Outbox 的路径，收敛真实缺口

## 基线

- Backend main：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- 静态源码 blob：
  - AdminServiceImpl.java：`29a64b6fa72987fd4ca611b3b08226b681b1476b`
  - RoleServiceImpl.java：`359b87de56f66cf471202054466d5901ddcdc04f`
  - AuthVersionOutboxProducer.java：`26a3c87c4d3db0090d472eba979ad958bafc563c`
  - PasswordResetService.java：`50ca38b0a810a5276a30545c5333f72fe1382f2b`
  - BffSessionService.java：`60133acfcee5e444c7c6ea35198713092c2007f0`
  - RedisAuthSessionStore.java：`9004e30efbe4b8a19a6dfc7fc9915fc1a62a472f`
  - AuthSessionStore.java：`8ab6b5c91eb809c83315dc9604c13634ccaa0e6d`
  - BffSessionServiceTest.java：`3a36a4b2127ee765b501e4bdbaa3fe3f97b0a525`

本轮只读取 GitHub main 源码；没有本地检出，没有运行测试。

## 重要纠偏：以下授权路径当前已接入事务 Outbox

此前 Issue 中部分旧结论需要更新，不能继续按“缺少 authVersion bump”处理：

| 变更入口 | 当前实现证据 | 初步状态 |
|---|---|---|
| 用户角色分配 | AdminServiceImpl.assignRoles → replaceRolesAndRecord → USER_ROLE_ASSIGNMENT | 已接入 |
| 用户数据范围 | AdminServiceImpl.saveUserDataPermissions → USER_DATA_SCOPE | 已接入 |
| 角色权限码 | RoleServiceImpl.assignPermissions → ROLE_PERMISSION | 已接入 |
| 角色菜单 | RoleServiceImpl.assignMenus → ROLE_PERMISSION | 已接入 |
| 角色自定义机构范围 | RoleServiceImpl.assignDataDepts → ROLE_DATA_SCOPE | 已接入 |
| 角色用户成员 | RoleServiceImpl.assignUsers → ROLE_MEMBERSHIP | 已接入 |
| 角色自身 dataScope/bizScope/fieldPermissions/status/role code | RoleServiceImpl.update → recordRoleAuthorizationChanges → ROLE_PERMISSION | 已接入 |

### 事务证据

- `AdminServiceImpl.assignRoles` 标注 `@Transactional`，其 helper 在比较真实差异后执行关系替换，再调用 `recordUserChanges(USER_ROLE_ASSIGNMENT)`。
- `AdminServiceImpl.saveUserDataPermissions` 标注 `@Transactional(transactionManager = "transactionManager")`；用户数据范围 DELETE/INSERT 后调用 `recordUserChanges(USER_DATA_SCOPE)`。
- `RoleServiceImpl` 的 assignPermissions/assignMenus/assignDataDepts/assignUsers/save 均使用 `@Transactional(transactionManager = "transactionManager")`；实际变更后按角色影响用户集合写入 Outbox。
- `AuthVersionOutboxProducer.recordUserChanges` 对用户 ID 去重，逐个执行 DB `auth_version = auth_version + 1 RETURNING` 和 Outbox INSERT，并使用主 PostgreSQL transactionManager 的 TransactionalOperator；失败应回滚同一事务。
- 对 GLOBAL 角色变更使用全局成员查询，对 TENANT 角色按 tenantId 查询，避免只撤销当前租户而遗漏 GLOBAL 成员。

### 仍需核实的边界

- AdminServiceImpl.assignRolePermissions 外层在 RoleServiceImpl.assignPermissions（事务内完成关系+Outbox）后调用 AuthSessionRevoker HTTP 端点。HTTP BFF Session 删除是附加副作用，不是 Outbox 原子事务的一部分；其失败不能回滚已提交的 DB 权限+Outbox。需验证 Outbox worker/Redis 投影是否及时使 JWT 失效，并明确 Session 删除失败的最终清理策略。
- Outbox producer 内部 TransactionalOperator 与调用方 @Transactional 的嵌套参与关系应由 TransactionalProxy/数据库集成测试验证，不只依赖注解推断。
- Outbox Worker 的生产 enabled 配置和重启/Redis 丢失重建状态仍需部署证据。

## P0-A：PasswordResetService.reset 缺少事务与 PASSWORD_CHANGE Outbox

文件：`onevue-auth/src/main/java/com/onevue/auth/password/PasswordResetService.java`，blob `50ca38b0a810a5276a30545c5333f72fe1382f2b`。

当前可见顺序：
1. 查询用户与密保答案；
2. UPDATE onevue_user.password / must_change_password / pwd_update_time；
3. INSERT / DELETE onevue_password_history；
4. sessionStore.deleteAllByUserId。

该 Service 当前未注入 `AuthVersionOutboxProducer`，未调用 `recordUserChanges(..., "PASSWORD_CHANGE", ...)`，类/方法也未见 `@Transactional` 或显式 `TransactionalOperator`。因此：
- 旧 JWT authVersion 没有从此调用路径获得数据库版本递增和持久 Outbox 事件的证据；
- 密码更新与密码历史、会话清理之间也没有本方法内的事务原子性证据；
- sessionStore.deleteAllByUserId 是 Redis Session 清理，不能替代 Bearer JWT 版本撤权。

应把密码更新、密码历史维护和 PASSWORD_CHANGE authVersion+Outbox 放入同一个主 PostgreSQL 事务；事务提交后再异步投影 Redis/清理 BFF Session。不能将 Redis 操作放入 PostgreSQL ACID 事务的成功假设。

## P0-B：recoverMfa 删除全部 Session 后又以旧 sessionId 保存

文件：`BffSessionService.java` blob `60133acfcee5e444c7c6ea35198713092c2007f0`。

调用顺序：
`requireSession(oldId) → consumeRecoveryCode → deleteAllByUserId → upgradeSession(oldSession) → refreshAuthorizationSnapshot → save(oldSession.sessionId)`。

`refreshAuthorizationSnapshot` 构造新对象时保留旧 sessionId；`upgradeSession` 普通 save。因此恢复码流程会在全量删除后重新创建同一个 session key。

现有 `BffSessionServiceTest.recoverMfaRevokesOtherSessionsAndRequiresRebinding`（test blob `3a36a4b2127ee765b501e4bdbaa3fe3f97b0a525`）明确断言原 `s1` 仍存在，说明这是当前被测试固化的产品行为，不是偶发推测。若全量撤权要求旧 ID 永久失效，测试和实现都必须改变：恢复码成功后保留受限恢复会话时，使用新 sessionId，并通过 generation-fenced create 绑定新 generation。

## P0-C：generation fencing 仍未实现

- AuthSessionStore 仅有 save/find/delete/deleteAllByUserId/findAll，无 generation read/advance/create-if-generation-match/refresh CAS API。
- RedisAuthSessionStore.save 先 SET session，再 SADD user index，再 EXPIRE index；中间失败会留下孤儿 Session。
- deleteAllByUserId 读取 members 快照后逐个删除，最后删除 user index；并发创建可能在快照后写入，或在 index 删除后留下未索引 Session。
- find 只解码和检查 expiresAt，没有对比用户级 generation。
- BffSessionService.refresh：find → refreshAuthorizationSnapshot → token mint → 普通 save，无 CAS。
- logoutAll/internal revoke 仍只依赖 deleteAllByUserId。
- 普通 Session.version 不是用户 generation，也没有由存储层执行的 CAS。

建议统一 Redis Lua/原子脚本协议：用户 generation 权威值 + generation 条件写入 session key/index + refresh CAS；全量撤权先原子 advance generation，再异步清理索引和 key。具体协议须兼顾 Redis Cluster key slot 和 PostgreSQL Outbox 投影，不可直接将 user-global authVersion 假设为 Session generation。

## 本轮收敛后的优先级

1. P0：PasswordResetService 接入事务化 PASSWORD_CHANGE Outbox，并覆盖旧 JWT/Gateway 测试。
2. P0：设计并实现 Session generation fencing，先修复 recoverMfa 旧 ID 重写；登录/refresh/upgrade/logout/revoke 统一协议。
3. P0：为 generation 及 Outbox 补 Redis/PostgreSQL 并发、部分失败、Worker 接管和故障恢复测试。
4. P1：验证角色/用户授权变更的事务 Outbox 真实回滚行为、Worker 生产启用状态、HTTP session revoker 失败后的最终一致性。
5. 不重复把已接入 Outbox 的 assignRoles/saveUserDataPermissions/RoleService 权限变更标记为“未实现”。

## 验收状态

- 用户角色/用户数据范围/角色权限与范围入口 Outbox 调用：`CONFIRMED_BY_SOURCE`
- 同一 PostgreSQL 事务真实回滚验证：`NOT_RUN`
- Outbox Worker 生产 enabled/Redis 重建：`NOT_VERIFIED`
- PasswordResetService PASSWORD_CHANGE Outbox：`NOT_IMPLEMENTED_IN_THIS_PATH`
- recoverMfa 删除后旧 sessionId 重写：`CONFIRMED_BY_CODE_ORDER_AND_TEST`
- Session generation fencing：`NOT_IMPLEMENTED`
- 并发 Redis/PostgreSQL/Gateway 测试：`NOT_RUN`
- 未修改产品运行时代码、未创建 PR、未合并、未部署。


## 第五轮补充：现有集成测试和 Worker 开关证据

### 已存在但本轮未执行的测试

- `RoleServiceAuthVersionOutboxPostgresIT.java` blob `17f9431320f2394eb615f28cc8eeda3837603815`：真实 PostgreSQL 验证角色权限变更与 authVersion/Outbox 同事务提交；还覆盖 Outbox INSERT 失败时角色权限和 authVersion 一起回滚。
- `RoleServiceImplTransactionalProxyTest.java` blob `020fa252958d1d8fc6e1579e6f6aad925abb92df`：验证角色服务事务代理及行锁相关行为。
- `AuthVersionOutboxWorkerRedisPostgresIT.java` blob `9df56270cdccfcd227ec942f253e85e561f90891`：真实 PostgreSQL + Redis，覆盖 Redis 已投影但 PG ACK 瞬态失败后的重试与幂等收敛。
- `AuthVersionOutboxRepositoryPostgresIT.java` blob `91c68e835dda516334120a598fcb85398a88b7d5`、`AuthVersionFilterSignedJwtRedisIT.java` blob `ef0a0a9371659474ae4b0eb1060c0564ea699696`、`AuthVersionOutboxPostgresIT.java` blob `daf51ceed9d162dc95fbed840920ebe1c7a85a0f`：分别覆盖 Repository、Gateway JWT/Redis 和迁移/Outbox 相关集成边界。

因此，角色授权 Outbox 的设计并非只有源码声明，仓库已有针对性真实 PostgreSQL 集成测试；但本轮没有执行，状态仍为 `TESTS_PRESENT_NOT_RUN`，不能升级为 PASS。

### Worker 默认关闭是代码事实

`AuthVersionOutboxWorker.java` blob `86d6452bed4feba0cfe16527cccf631d4440c3b3` 使用：
`@ConditionalOnProperty(prefix="onevue.auth.version.outbox.worker", name="enabled", havingValue="true")`，类注释明确默认关闭，只有显式设置 `onevue.auth.version.outbox.worker.enabled=true` 才注册。

本轮读取的 `onevue-auth/src/main/resources/application.yml` blob `1b713006e48d98357eb84217499831bae464b809` 没有看到该开关配置；但 Auth 配置同时启用了 Nacos 外部配置，故不能仅凭本地 application.yml 断言生产环境未开启。生产各环境/Nacos 中的最终配置及实例状态：`NOT_VERIFIED`。这是当前最重要的运行环境验收阻塞之一。

### 当前状态细化

- 角色权限 Outbox 提交/回滚测试：`PRESENT_NOT_RUN`
- Redis 投影后 ACK 失败重试测试：`PRESENT_NOT_RUN`
- Worker 默认关闭：`CONFIRMED_BY_CODE`
- 生产 Nacos/环境变量最终是否显式 enabled：`NOT_VERIFIED`
- PasswordResetService PASSWORD_CHANGE 事务 Outbox：`NOT_IMPLEMENTED_IN_THIS_PATH`
- recoverMfa 旧 sessionId 重写：`CONFIRMED_BY_CODE_ORDER_AND_TEST`
- Session generation fencing：`NOT_IMPLEMENTED`


## 第六轮补充：Ops 生产 Compose 已显式启用 Outbox Worker

本轮读取 Ops main 的 `deploy/docker-compose.prod.yml`：
- blob SHA：`a3f3ff86a19e8276db9b1f6cd6a5f07a3acee033`
- `services.auth.environment` 明确配置 `ONEVUE_AUTH_VERSION_OUTBOX_WORKER_ENABLED: "true"`，并注释“认证版本撤权 Outbox Worker 必须运行”。
- Spring Boot relaxed binding 对应 `onevue.auth.version.outbox.worker.enabled=true`，与 Worker 的 `@ConditionalOnProperty` 匹配。

因此前文“生产配置未见启用”的结论需要细化：
- 仓库生产 Compose 声明：`CONFIGURED_ENABLED`。
- 真实部署当前容器是否使用最新 Compose、是否已重建/重启、Worker 是否成功注册并持续消费：`RUNTIME_NOT_VERIFIED`。
- Auth 本地 application.yml 没有开关，不代表生产 Compose 没有覆盖。
- Nacos 外部配置也可能参与覆盖，需在真实环境检查最终 Spring Environment/Actuator 安全诊断或 Worker 运行指标，避免暴露敏感配置。

本轮未执行 Compose 部署、未读取生产容器、未连接真实 Nacos/Redis/PostgreSQL；没有生产运行状态 PASS 证据。
