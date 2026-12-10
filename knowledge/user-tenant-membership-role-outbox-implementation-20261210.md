# 用户租户成员角色变更接入 TENANT_MEMBERSHIP Outbox（2026-12-10）

## 变更归属

- Backend 仓库：`jake1012wj/onevue-webflux`
- 分支：`fix/user-status-auth-version-outbox-20261210`
- 本轮提交：`16df41a0e97ae89eeead7bb8170bf865b18712cf`
- 对比基线：Backend `main` = `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- Compare：ahead 2 / behind 0
- 修改文件：`onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`
- 关联任务：Backend #1559

## 实现内容

在 `AdminServiceImpl.updateUser` 中，租户成员角色更新改为差异写入：

1. 请求未提供 `memberRole` 时不更新成员角色。
2. 使用 PostgreSQL `member_role IS DISTINCT FROM :role` 判断实际变化，避免重复提交产生无意义写入。
3. 读取更新行数；只有实际更新行数大于 0 才调用 `AuthVersionOutboxProducer.recordUserChanges`。
4. 事件类型为 `TENANT_MEMBERSHIP`，tenantId 使用当前租户，aggregate key 为 `tenant-membership-role:{userId}:{tenantId}`。
5. 保留同一方法已有的 `USER_STATUS` 事件逻辑。

静态核对 Producer 源码确认 `TENANT_MEMBERSHIP` 已在 `EVENT_TYPES` 白名单中；Producer 在主 PostgreSQL transactionManager 上执行版本递增与 Outbox INSERT。

## 事务与风险边界

- `updateUser` 标注 `@Transactional(transactionManager = "transactionManager")`，但当前仍需真实 PostgreSQL IT 证明业务更新与 Producer 内部 TransactionalOperator 共享同一事务连接。
- 当前方法仍在数据库事务提交前调用远程 `sessionRevoker.revokeAll`。远程 Redis/HTTP 副作用不能由 PostgreSQL 回滚；提交后清理、持久化重试、幂等与告警尚未实现。
- 仅覆盖 `updateUser` 内的成员角色修改；租户成员新增、移除、状态变化等其他写入口仍需全仓盘点，不得据此宣称所有租户成员变更均已覆盖。
- 当前 auth_version 是 user-global；tenant_id 是事件上下文，不代表 tenant-scoped 版本。

## 验收证据

- 静态源码复核：REVIEWED（仅核对变更方法、事务注解和 Producer 白名单）。
- PostgreSQL 提交/回滚测试：NOT_RUN。
- 重复提交不递增 auth_version 测试：NOT_RUN。
- Outbox INSERT 失败回滚测试：NOT_RUN。
- Maven/JUnit/Redis/Gateway 联调：NOT_RUN。
- 精确提交 SHA 的 push workflow：未发现运行记录。
- PR/合并/部署：未执行。

## 下一步

1. 增加真实 Producer + PostgreSQL IT：member_role 变化后关系、auth_version、Outbox 同事务提交。
2. 重复提交同一 member_role 时断言无额外版本递增和事件。
3. 注入 Outbox INSERT 失败，断言 member_role 更新和 auth_version 一起回滚。
4. 评估租户成员新增/移除/停用写入口，按实际受影响用户写入对应事件。
5. 将远程 Session 撤销从事务内迁移到提交后可靠补偿链路。
