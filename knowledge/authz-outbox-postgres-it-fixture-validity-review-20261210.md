# 权限事务验收夹具真实性复核（2026-12-10）

## 复核对象

Backend 分支：`fix/user-status-auth-version-outbox-20261210`

复核文件：
- `onevue-system/src/test/java/com/onevue/system/admin/service/impl/AdminServiceRoleIsolationIT.java`
- `onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`
- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/AuthVersionOutboxProducer.java`

## 关键发现：现有 AdminServiceRoleIsolationIT 不能证明 AuthVersion Outbox 真实事务集成

该 IT 的 TestConfig 明确将 `AuthVersionOutboxProducer` 注册为 Mockito mock，并将 `RoleService` 注册为 Mockito mock。AdminService 构造时注入的也是 `mock(RoleService.class)`。

因此：
1. 现有 `rollsBackRoleDeletionWhenRoleInsertionFails` 验证的是测试夹具中的角色关联 SQL 失败回滚；它不能证明真实 RoleService 的 `replaceRolesAndRecord` 调用 Producer。
2. 由于 Producer 是 mock，该测试夹具不能证明 `AuthVersionOutboxProducer` 的 `TransactionalOperator` 与 AdminService 的 `transactionManager` 使用同一个连接事务。
3. 现有数据范围测试可以验证 AdminService SQL 替换失败时数据库回滚，但同样没有验证真实 Outbox 写入。
4. 即使新增 Producer mock 抛错并断言 rollback，也只能验证异常传播和外围事务代理，不能证明真实 Producer 的 SQL 与调用方共享事务。

这一区分很重要：不能把已有 PostgreSQL IT 的“角色关系回滚”描述为“角色关系 + auth_version + Outbox 一起回滚”。

## 当前实现中的事务管理器选择

`AuthVersionOutboxProducer` 构造函数使用 `@Qualifier("transactionManager") ReactiveTransactionManager` 创建 `TransactionalOperator`。

本轮 Backend 提交 `9fad375ec0457cc5e93ac414d6076a22c443b6de` 已将 `AdminServiceImpl.assignRoles` 改为显式指定同名 `transactionManager`。`AdminServiceImpl.assignRoles` 本身直接执行角色关联 SQL，并已在本轮显式指定同名事务管理器；`RoleServiceImpl` 不存在该 `assignRoles` 方法。其他调用 AuthVersion Outbox 的 RoleService 入口仍应逐一检查事务注解与 Producer 的事务管理器是否一致，不能把某一个入口的修复外推为所有入口均已证明。

## 正确的下一阶段验收夹具

新增独立的真实 PostgreSQL/R2DBC IT，避免沿用上述 mock 夹具来证明 Outbox：
1. 使用真实 `AuthVersionOutboxProducer`，注入真实 `DatabaseClient` 与同一个 `R2dbcTransactionManager`。
2. 使用真实 `RoleServiceImpl` 和实际 Repository / SQL 路径；不 mock Producer。
3. 准备用户、租户、角色和角色关联测试数据。
4. 触发角色关系替换，在 Outbox INSERT 阶段注入可控失败（例如测试专用触发器），断言：
   - 原角色关系仍完整；
   - 新角色关系没有残留；
   - `onevue_user.auth_version` 未递增；
   - `onevue_auth_version_outbox` 没有对应事件。
5. 成功路径断言角色关系、auth_version 与 Outbox 事件共同提交。
6. 同时覆盖多个受影响用户时中途失败，确保前序用户版本递增与事件也全部回滚。

如果测试夹具必须保留 mock RoleService，则应明确将它限定为 AdminService tenant-isolation 测试，不将其纳入 Outbox 事务验收。

## 分支状态复核

相对 Backend `main`（当前 HEAD `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`）：
- `fix/password-reset-auth-version-outbox-20261210`: ahead 2 / behind 0
- `fix/mfa-recovery-session-id-rotation-20261210`: ahead 6 / behind 0
- `fix/admin-mfa-session-scan-fail-closed-20261210`: ahead 4 / behind 0
- `fix/self-password-change-auth-version-outbox-20261210`: ahead 3 / behind 0
- `fix/user-status-auth-version-outbox-20261210`: ahead 9 / behind 0

上述比较均以当前 main HEAD 为基线，尚未代表这些分支已验收或可合并。

## 验收状态

- 测试夹具源码复核：REVIEWED。
- 本轮未修改测试代码。
- Maven/JUnit/PostgreSQL/R2DBC/Redis/Gateway：NOT_RUN。
- Producer 与调用方共用真实连接事务：NOT_VERIFIED。
- 未创建 PR、未合并、未部署。
