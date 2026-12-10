# 权限变更入口 Outbox 接入静态复核（2026-12-10）

## 范围与版本

- Backend：`jake1012wj/onevue-webflux`
- 分支：`fix/user-status-auth-version-outbox-20261210`
- 复核时分支 compare：ahead 5 / behind 0
- 比较基线：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- 最新测试提交：`4ca5a677b9817355f386d9bcf318291afff01caa`

本记录是源码静态复核，不代表真实数据库事务测试通过。

## 已看到 Outbox 接入的入口

### AdminServiceImpl.assignRoles

调用 `replaceRolesAndRecord`：
- 先对 `onevue_user` 对应用户行执行 `SELECT ... FOR UPDATE`；
- 读取当前租户用户角色并排序比较；
- 仅当角色集合变化时，替换角色关联；
- 随后调用 `AuthVersionOutboxProducer.recordUserChanges` 写 `USER_ROLE_ASSIGNMENT`。

### AdminServiceImpl.saveUserDataPermissions

- 使用 `@Transactional(transactionManager = "transactionManager")`；
- 校验租户成员关系并锁定用户行；
- 读取既有数据范围，规范化目标范围并比较；
- 仅实际变化时删除/重建数据范围；
- 随后写 `USER_DATA_SCOPE` Outbox。

### RoleServiceImpl.assignPermissions

- 使用 `@Transactional(transactionManager = "transactionManager")`；
- 校验目标角色、权限码和可见范围；
- 仅权限码集合实际变化时更新关系；
- 通过 `recordRoleAuthorizationMemberChanges` 找出受影响成员；
- GLOBAL 角色跨租户查询成员且 tenantId 为空；租户角色仅查询当前租户成员；
- 通过 Outbox Producer 递增 DB auth_version 并写 `ROLE_PERMISSION`。

### Role 菜单和角色数据范围

静态检查可见：
- 角色菜单变更后调用 `recordRoleAuthorizationMemberChanges`；
- 角色数据范围变更后调用 `recordRoleMemberChanges`；
- 需要继续逐一核对所有入口、空变更分支、全局角色范围和实际事务代理边界。

## 仍需关注的风险

1. `AdminServiceImpl.assignRolePermissions` 在 `RoleService.assignPermissions` 完成后，仍逐个调用 `sessionRevoker.revokeAll`。角色权限 Outbox 与 BFF Session 清理是两条机制；后者失败时会造成接口报错，而数据库权限和 Outbox 可能已经提交。需要定义提交后清理的持久化补偿和接口语义。
2. Producer 内部创建 `TransactionalOperator`，并使用 `@Qualifier("transactionManager")`。各调用方必须确保使用相同 R2DBC TransactionManager 和连接上下文；仅看到同名注解还不足以证明跨 Bean 调用处于同一事务。
3. 当前 auth_version 为 user-global。租户内角色/数据范围变更会使用户跨租户旧 Token 一并失效，这是既有语义；不能未经迁移直接改成 tenant-scoped。
4. 必须覆盖权限变更 SQL 成功但 Outbox INSERT 失败的整体回滚、多个受影响用户中途失败、GLOBAL 角色成员跨租户、无变化不递增版本等 PG IT。

## 验收状态

- 静态源码复核：REVIEWED。
- Maven/JUnit/PostgreSQL/Redis/Gateway：NOT_RUN。
- 未创建 PR、未合并、未部署。

## 关联测试

Backend 分支新增：
- `userDeletionEventMustProjectAndDeliverWithoutUserRow`
- `staleDeletionEventMustNotDowngradeNewerRedisProjection`

提交：`4ca5a677b9817355f386d9bcf318291afff01caa`。
以上测试均为 ADDED_NOT_RUN。

## 追加：Outbox 失败必须回滚角色授权关系

Backend 后续提交：`4ecad84b120a49e394e2b28a2d2fc7f702f00fad`

在 `RoleServiceImplTransactionalProxyTest` 新增：
`reactiveTransactionalAdviceRollsBackWhenOutboxWriteFailsAfterMenuMutation`

测试通过 Spring 响应式事务代理调用 `assignMenus`，模拟：
1. 角色行锁定成功；
2. 菜单关系删除成功；
3. 新菜单关系插入成功；
4. 查询到两个受影响用户；
5. AuthVersionOutboxProducer 写事件失败。

断言角色菜单删除/插入与 Producer 均被调用，事务管理器收到 rollback。该用例是代理/事务边界单测，Producer 使用 Mockito 模拟，并非真实 PostgreSQL 回滚 IT；因此只证明异常传播到响应式事务代理时触发 rollback，不证明生产 R2DBC 连接绑定和数据库真实回滚。状态：ADDED_NOT_RUN。

## 追加：GLOBAL 角色同步撤销用户集合跨租户缺口及修复

发现位置：
- `AdminServiceImpl.assignRolePermissions` 先调用 `RoleService.findUserIds` 获取需要同步撤销 BFF Session 的用户集合，再执行权限更新。
- 原 `RoleServiceImpl.findUserIds` 不区分 GLOBAL/TENANT，统一调用 `findUserIdsByRoleId(roleId, tenantId)`。
- 但权限变更后的 AuthVersion Outbox helper 已正确按角色作用域分流：GLOBAL 使用 `findAllUserIdsByRoleId`，TENANT 使用当前租户查询。
- 结果是 GLOBAL 角色的认证版本 Outbox 可覆盖跨租户用户，但 AdminService 的同步 Session revoke 列表可能只包含当前租户成员，形成两条撤权路径覆盖范围不一致。

修复：
- Backend 提交 `17d520fba57b3310b7ed5143f87d6edd214e64f4`：`findUserIds` 先校验角色，再按 `scopeType` 分流。GLOBAL 使用 `findAllUserIdsByRoleId`；TENANT 保留 `findUserIdsByRoleId(roleId, tenantId)`。
- Backend 提交 `46053b576b43db95b5e47047b257945bd971c6da`：新增 `globalRoleAffectedUsersMustIncludeMembersFromEveryTenant`，断言 GLOBAL 查询返回所有租户成员且不调用 tenant-scoped 查询。

验证边界：新增测试 ADDED_NOT_RUN；未执行 Maven/JUnit/PostgreSQL/Redis/Gateway。需要真实数据库集成测试确认 `findAllUserIdsByRoleId` SQL 对 GLOBAL 用户角色关联的租户覆盖完整，并检查去重与软删除过滤。
