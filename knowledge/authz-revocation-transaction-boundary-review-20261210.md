# 权限撤权事务边界补充复核（2026-12-10）

## 本轮基线与变更

Backend 分支：`fix/user-status-auth-version-outbox-20261210`

本轮新提交：`9fad375ec0457cc5e93ac414d6076a22c443b6de`

分支比较：`main...fix/user-status-auth-version-outbox-20261210`，ahead 9 / behind 0；merge-base 为 `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`。

### 修复：统一用户角色分配的事务管理器

`AdminServiceImpl.assignRoles` 之前使用无 qualifier 的 `@Transactional`，方法内 `replaceRolesAndRecord` 最终会调用 `AuthVersionOutboxProducer.recordUserChanges`。Producer 明确注入 `@Qualifier("transactionManager") ReactiveTransactionManager` 并通过 `TransactionalOperator` 执行 auth_version 更新和 Outbox INSERT。

现已将 `assignRoles` 显式改为：

```java
@Transactional(transactionManager = "transactionManager")
```

使用户角色关系变更入口与 Producer 明确选择同一个命名事务管理器，避免依赖 Spring 默认事务管理器解析顺序。该修改降低事务管理器错配风险，但仍需通过真实 PostgreSQL/R2DBC IT 证明关系更新、auth_version 递增和 Outbox INSERT 共用同一连接事务，并在 Outbox 约束失败时整体回滚。

## 继续确认的撤权风险

### 1. assignRolePermissions 的 BFF Session 清理不具备持久化补偿

当前调用顺序为：
1. 查询角色当前受影响用户；
2. 调用 `RoleService.assignPermissions`；
3. RoleService 在其事务中更新权限关系并写 AuthVersion Outbox；
4. RoleService 返回后，AdminService 逐用户调用 `sessionRevoker.revokeAll`。

因此数据库授权与 authVersion Outbox 已可能提交，而 BFF Session 清理仍可能部分失败。该路径不能宣称“权限更新和 BFF Session 删除原子完成”。此外，当前 AdminService 在权限集合没有变化时仍会对预先查询到的用户逐个 revoke，可能造成无必要的 Session 清理。后续应明确变更结果契约，并为确有必要的 BFF 清理建立提交后持久化任务、幂等重试、失败告警和审计；不要把 JWT authVersion Outbox 与 BFF Session 删除混为同一职责。

### 2. deleteUser 仍在 PostgreSQL 事务提交前执行远程撤权

当前 `deleteUser` 在删除租户成员关系、写入 TENANT_MEMBERSHIP / USER_DELETION Outbox 及物理删除用户之前调用 `sessionRevoker.revokeAll`。若后续 SQL 或 Outbox INSERT 失败，数据库事务回滚无法恢复已经删除的 Redis Session。反向失败窗口也需要覆盖：DB 已提交但 Session 清理失败时，必须有可重试的持久化补偿。

### 3. GLOBAL 跨租户同步撤权集合已修复，但仍未运行测试

`RoleServiceImpl.findUserIds` 已按角色 scope 分流，GLOBAL 使用全租户查询，TENANT 使用当前租户查询。测试 `globalRoleAffectedUsersMustIncludeMembersFromEveryTenant` 已添加，但仍为 ADDED_NOT_RUN。

## 验收证据

- 源码静态复核：REVIEWED。
- Backend 分支比较：ahead 9 / behind 0，merge-base `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`。
- 本提交 push workflow runs：空列表；不代表测试通过。
- Maven/JUnit/PostgreSQL/R2DBC/Redis/Gateway：NOT_RUN。
- 真实数据库事务连接绑定及 Outbox 失败回滚：NOT_VERIFIED。
- 未创建 PR、未合并、未部署。

## 后续验收门禁

1. PostgreSQL IT：assignRoles 修改关系后 Producer Outbox INSERT 失败，断言角色关系与 auth_version 均回滚。
2. PostgreSQL IT：saveUserDataPermissions、updateUser、deleteUser 的关系/用户/Outbox 多表事务失败回滚。
3. BFF Session revoke 必须有提交后持久化补偿，不允许仅依赖请求内 concatMap。
4. 覆盖 Session revoke 部分用户失败、重复消费、Redis 暂时不可用、重试耗尽/DLQ/告警。
5. 对无权限变化的角色权限提交，不应触发无意义的全员 Session 清理。
