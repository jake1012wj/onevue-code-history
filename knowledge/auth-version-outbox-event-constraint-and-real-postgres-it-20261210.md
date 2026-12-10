# AuthVersion Outbox 事件类型约束与真实事务 IT（2026-12-10）

## 本轮发现：V290 CHECK 与 Producer 白名单不一致

复核 Backend 分支 `fix/user-status-auth-version-outbox-20261210` 的：
- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/AuthVersionOutboxProducer.java`
- `onevue-system/src/main/resources/db/migration/V290__auth_version_transactional_outbox.sql`

Producer 的事件白名单为：
- `USER_ROLE_ASSIGNMENT`
- `USER_DATA_SCOPE`
- `ROLE_PERMISSION`
- `ROLE_MEMBERSHIP`
- `ROLE_DATA_SCOPE`
- `USER_STATUS`
- `TENANT_MEMBERSHIP`
- `PASSWORD_CHANGE`
- `USER_DELETION`
- `MFA_RESET`

V290 的 `onevue_auth_version_outbox.event_type` CHECK 约束漏掉了 `USER_ROLE_ASSIGNMENT`、`USER_DATA_SCOPE` 和 `MFA_RESET`。因此这些事件即使通过 Producer 白名单校验，也可能在 PostgreSQL INSERT 阶段被拒绝，连带使调用方事务回滚。此前使用 Producer Mock 的 IT 无法发现该缺陷。

## 已落地数据库迁移

新增：
`onevue-system/src/main/resources/db/migration/V291__align_auth_version_outbox_event_types.sql`

迁移删除 V290 自动生成的旧列 CHECK 约束 `onevue_auth_version_outbox_event_type_check`，并以命名约束 `ck_auth_version_outbox_event_type` 重新约束完整 Producer 白名单。

Backend 提交：
- 迁移：`26dcce5e5ad3dc14a2dd716801c99ee9d45a8453`

## 已落地真实 Producer PostgreSQL IT 改造

文件：
`onevue-system/src/test/java/com/onevue/system/admin/service/impl/AdminServiceRoleIsolationIT.java`

原 TestConfig 使用 Mockito Mock 的 `AuthVersionOutboxProducer`，本轮改为真实构造：
- 使用真实 `appDatabaseClient`
- 使用同一个 `transactionManager` 构造 `AuthVersionOutboxProducer`
- AdminService 角色替换 SQL 与 Producer 使用同一命名的响应式事务管理器和同一个 app ConnectionFactory。

新增成功路径断言：
1. 替换租户 A 角色后，租户 B 的角色关系保持不变；
2. 用户 auth_version 恰好递增 1；
3. 产生一条匹配 user aggregate key 的 `USER_ROLE_ASSIGNMENT` Outbox 事件。

新增失败路径：
1. 测试专用 PostgreSQL trigger 在 `USER_ROLE_ASSIGNMENT` Outbox INSERT 时抛错；
2. 断言原角色关系恢复；
3. 断言 auth_version 与执行前相同；
4. 断言 Outbox 事件数与执行前相同；
5. finally 清理测试 trigger；BeforeAll/AfterAll 负责函数和残留 trigger 清理。

相关提交：
- `cd0bae788cc00c2453180eb1258d73bb512ea3db`：使用真实 Producer 并增加失败回滚测试
- `2e834082ce15af6e3587e9024fa6916138ed5ab5`：增加成功路径 auth_version / Outbox 断言
- `8f2b00a0133dd3df6528f1592068ecfbbeed3f33`：补齐测试 trigger 残留清理

## 重要验收边界

此 IT 现在不再 Mock Producer，且 Producer 与外围服务共用同一 `R2dbcTransactionManager` 和 app ConnectionFactory；但尚未执行测试。因此当前只能标记为测试代码已增加、静态复核已完成（ADDED_NOT_RUN / REVIEWED），不能标记真实事务验收 PASS。

尚待验证：
- Flyway V291 在空库全量迁移；
- 从 V290 已有数据库升级到 V291；
- `AdminServiceRoleIsolationIT` 成功路径和 Outbox 失败整体回滚；
- Maven/JUnit 实际执行结果与完整日志。

## 当前分支比较

Backend `fix/user-status-auth-version-outbox-20261210` 相对 `main`：
- ahead 13 / behind 0
- merge-base：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`

本轮 push workflow runs：空列表。未创建 PR、未合并、未部署。
