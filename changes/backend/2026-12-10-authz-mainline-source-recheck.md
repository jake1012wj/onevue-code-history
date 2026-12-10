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
