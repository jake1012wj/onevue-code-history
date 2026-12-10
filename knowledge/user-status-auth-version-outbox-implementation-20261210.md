# 用户状态变更接入 AuthVersion Outbox（2026-12-10）

## Backend 变更

- 分支：`fix/user-status-auth-version-outbox-20261210`
- 基线：Backend `main`
- 提交：`735470f4ad189dc74b48ec2c36f3c89cdf89b8bf`
- 文件：`onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`

## 本次实现

`AdminServiceImpl.updateUser` 增加主 PostgreSQL `transactionManager` 的 `@Transactional`。用户状态确实发生变化且请求显式携带 status 时，在用户、员工档案、成员角色及 Profile 更新链完成后，调用：

```java
authVersionOutboxProducer.recordUserChanges(
    List.of(id), tenantId, "USER_STATUS", "user-status:" + id + ":" + tenantId)
```

Producer 对该用户递增 DB auth_version 并插入 Outbox；事务注解旨在使业务写入与版本事件共享事务。实际连接/事务参与仍需 PostgreSQL IT 验证。

## 明确未完成与风险

1. 本次只覆盖 `USER_STATUS`；同一方法内 `onevue_user_tenant.member_role` 变化尚未接入 `TENANT_MEMBERSHIP`。不得据此宣称租户成员授权变更已闭环。
2. 停用时 `sessionRevoker.revokeAll(id)` 仍在数据库事务提交前执行。远程 HTTP/Redis 副作用不受 PostgreSQL 回滚保护，仍有“会话已撤销但 DB 更新回滚”的窗口；需设计提交后持久化清理/补偿。
3. 本提交没有增加测试；Maven compile、JUnit、PostgreSQL、Redis、Gateway 均 NOT_RUN。
4. 精确提交 SHA push workflow 查询为空；无 PR、无合并、无部署。

## Compare

相对 main：ahead 1 / behind 0；仅上述生产文件变更。

## 后续验收要求

- PostgreSQL IT：状态变更 + auth_version + Outbox 同事务提交。
- Outbox INSERT 故障：用户状态与 auth_version 一起回滚。
- 状态不变：不产生多余 Outbox。
- 普通资料更新：不错误触发 USER_STATUS。
- 同事务覆盖 employee/profile 写入。
- 增加 TENANT_MEMBERSHIP 事件并验证 member_role 变更。
- 设计 Session 撤销提交后可靠补偿，验证 Redis/远程撤销失败可重试且可审计。
