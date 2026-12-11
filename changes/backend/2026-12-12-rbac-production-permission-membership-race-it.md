# RBAC 生产角色权限与成员替换双向竞态测试

## 基线与提交

- Backend main 基线：`474887ef1ca3c8233e55fd3c6824d47954675960`
- 验收测试 PR：[onevue-webflux#1656](https://github.com/jake1012wj/onevue-webflux/pull/1656)
- 当前 head：`37cab1b9757d06302561d7c8916f70a04e7e45f3`
- PR 状态：Draft；Hosted Run `48846555754` pending，尚未取得 Job 执行结果。
- Local Runner：NOT_RUN。

## 为什么要补这项测试

此前 `RoleRepositoryUserScopePostgresIT.concurrentAssignmentsWaitForTheSameRoleRowLock()` 使用测试手工 SQL `SELECT ... FOR UPDATE` 作为锁持有方，真实生产 `assignUsers()` 作为等待方。它能证明成员替换会等待角色行锁，但不能证明生产 `assignPermissionsAndReportChange()` 与 `assignUsers()` 双向竞争时的成员快照正确。

生产实现中，权限替换先调用 `requireManagedRoleForUpdate()` 锁角色行，再调用 `findRoleAuthorizationMemberIds()` 读取成员快照，随后更新角色权限并调用 Outbox Producer。成员替换也先锁同一角色行。因此必须直接执行两条生产路径交错测试。

## 新增测试

文件：`onevue-common/onevue-common-database/src/test/java/com/onevue/database/repository/RolePermissionMembershipRacePostgresIT.java`

1. 成员替换先获得角色行锁，完成成员集合写入并停在事务内 Outbox 闸门；并发权限替换必须真实等待。释放后，权限变更传入 Outbox 的成员快照应为新集合 `[102, 103]`。
2. 权限替换先获得角色行锁并停在事务内 Outbox 闸门；并发成员替换必须真实等待。释放后，权限变更传入 Outbox 的成员快照应为旧集合 `[101]`。

测试使用独立 Schema、连接池 maxSize=4、真实 Spring Data `RoleRepositoty`、真实 `RoleServiceImpl`、事务代理，并查询 `pg_stat_activity.wait_event_type='Lock'` 证明等待来自 PostgreSQL，而不是线程调度延迟。

CI 已将 `RolePermissionMembershipRacePostgresIT` 加入既有 RBAC PostgreSQL 集成测试命令，确保新增类实际被调度。

## 证据边界与后续

- 当前测试使用 Mockito Outbox Producer 闸门，断言生产服务传入 `recordUserChanges` 的 `ROLE_PERMISSION` 用户集合；不是实际 Outbox 表、Worker、Redis、Gateway 的端到端测试。
- 真实 Outbox Producer 的数据库原子写入由现有 `RoleServiceAuthVersionOutboxPostgresIT` 等测试独立覆盖。
- 尚需增加本竞态测试与真实 Outbox 表联合的版本/事件集合断言，并覆盖 Outbox 插入失败时角色权限与成员事务回滚。
- 还需独立验证 JWT authVersion、Outbox Worker、Redis故障恢复、Gateway fail-closed 与 BFF Session revoke；不能将 BFF Session 撤销等同于旧 JWT 撤销。
- PR 未执行完毕前，状态为 NOT_VERIFIED；Local Runner NOT_RUN。


## CI 首轮覆盖门禁修复

- 初始测试文件提交 head `1ebab7f2f7103292f23a5922ee3173f00b7948a7` 的 Run `48846404283` 在 PostgreSQL Job 的 `Verify PostgreSQL suite coverage` 失败，报告 `MISSING RolePermissionMembershipRacePostgresIT`。这是新测试类尚未加入 workflow 显式 `-Dtest` 列表导致的覆盖门禁失败，不是测试断言失败；数据库测试步骤均被跳过。
- 已将该类加入 `.github/workflows/backend-ci.yml` 的 RBAC 用户授权 PostgreSQL 测试命令。
- 最新 head：`d15e34d307e7ab14b94c00e3433ddc72d5065bd8`。
- 最新 Run `48846956038`：Unit tests IN_PROGRESS；PostgreSQL integration tests QUEUED；Alert adapter security smoke QUEUED。最新SHA尚无完整验收结论。
- 不将首轮覆盖门禁失败记为竞态测试FAIL，也不将后续排队记为PASS。
