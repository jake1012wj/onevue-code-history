# RBAC 生产角色权限与成员替换双向竞态测试

## 基线与提交

- Backend main 基线：`474887ef1ca3c8233e55fd3c6824d47954675960`
- 验收测试 PR：[onevue-webflux#1656](https://github.com/jake1012wj/onevue-webflux/pull/1656)
- 当前 head：`23720f8b66542d4856914d1024fb7c8e2f9c43d0`
- PR 状态：Draft / OPEN；最新 Hosted Run `48847310972` 已完成，三个 Job 均 success。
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
- PR 仍为 Draft / OPEN，未合并；本次 Hosted CI SUCCESS 不代表整个权限模块完成验收。


## CI 首轮覆盖门禁修复

- 初始测试文件提交 head `1ebab7f2f7103292f23a5922ee3173f00b7948a7` 的 Run `48846404283` 在 PostgreSQL Job 的 `Verify PostgreSQL suite coverage` 失败，报告 `MISSING RolePermissionMembershipRacePostgresIT`。这是新测试类尚未加入 workflow 显式 `-Dtest` 列表导致的覆盖门禁失败，不是测试断言失败；数据库测试步骤均被跳过。
- 已将该类加入 `.github/workflows/backend-ci.yml` 的 RBAC 用户授权 PostgreSQL 测试命令。
- 最新 head：`d15e34d307e7ab14b94c00e3433ddc72d5065bd8`。
- 最新 Run `48846956038`：Unit tests IN_PROGRESS；PostgreSQL integration tests QUEUED；Alert adapter security smoke QUEUED。最新SHA尚无完整验收结论。
- 不将首轮覆盖门禁失败记为竞态测试FAIL，也不将后续排队记为PASS。


## 最新 CI 结果（2026-12-12）

- Backend PR head：`23720f8b66542d4856914d1024fb7c8e2f9c43d0`。
- Run：`48847310972`，workflow `backend-ci`，结论 SUCCESS。
- PostgreSQL integration tests Job：`150205051917`，SUCCESS；Unit tests Job：`150205052524`，SUCCESS；Alert adapter security smoke Job：`150205052209`，SUCCESS。
- Job checkout 的 PR merge ref SHA：`5c7e2c14c79031824e77f2adf80f5176ba7f8c5b`，该 merge ref 包含上述 PR head。
- CI coverage gate 输出：Java 测试类 520、PostgreSQL 测试类 34、CI 显式声明测试类 61、`SUITE_COVERAGE=COMPLETE`。
- RBAC suite summary 明确报告：`RolePermissionMembershipRacePostgresIT: tests=2 failures=0 errors=0 skipped=0`；`RoleServiceAuthVersionOutboxPostgresIT: tests=2 failures=0 errors=0 skipped=0`；`RoleRepositoryUserScopePostgresIT: tests=4 failures=0 errors=0 skipped=0`。
- PostgreSQL Job 中 RBAC 用户授权、角色授权与认证版本 Outbox 同事务、Outbox Worker PostgreSQL + Redis 故障恢复、角色仓储行锁并发、Gateway JWT/Redis 认证版本过滤器等步骤均 SUCCESS。
- CI 最终 Job 结论 SUCCESS，但诊断 artifact 上传阶段遇到 GitHub Actions artifact storage quota，诊断包未上传；已通过 Job logs 核对 suite summary。该存储问题不改变已完成测试步骤的结果，但降低了可下载诊断材料的留存。
- 本轮没有本地执行记录，Local Runner 仍为 NOT_RUN；Hosted CI PASS 不等于 Local PASS。

## 后续补强

- 当前新增竞态测试使用 Mockito Outbox Producer 闸门，断言生产服务传入 `recordUserChanges` 的 `ROLE_PERMISSION` 用户集合；不是实际 Outbox 表、Worker、Redis、Gateway 的端到端测试。
- 真实 Outbox Producer 的数据库原子写入由现有 `RoleServiceAuthVersionOutboxPostgresIT` 等测试独立覆盖；本次 suite summary 该类 2 个测试通过，但没有证明新增双向竞态中的 Outbox 表事件与成员快照一致。
- 下一批补本竞态与真实 Outbox 表联合的版本/事件集合断言，并覆盖 Outbox 插入失败时角色权限与成员事务回滚。
- 继续独立验证 JWT authVersion、Outbox Worker、Redis故障恢复、Gateway fail-closed 与 BFF Session revoke；不能将 BFF Session 撤销等同于旧 JWT 撤销。


## 2026-12-12 第二轮补强：真实 Outbox 写入纳入双向竞态

- Backend PR #1656 最新 head：`c2e721200ca8d24dd02abce50ece55efb391ae99`。
- 将原先 Mockito Outbox Producer 闸门替换为真实 `AuthVersionOutboxProducer`；测试子类只在调用真实 Producer 完成 DB `auth_version` 递增及 `onevue_auth_version_outbox` INSERT 后设置事务内闸门，确保并发事务在前一事务提交前等待。
- Fixture 增加用户 `auth_version` 和真实 Outbox 表结构；两个竞态方向分别断言真实 `ROLE_PERMISSION` 与 `ROLE_MEMBERSHIP` 事件的用户集合、递增版本、tenant_id 和 PENDING 状态，并继续断言最终成员及权限关系。
- PR 描述已同步，明确当前覆盖是 PostgreSQL 真实生产 Producer/角色服务双向竞态，不是 Worker/Redis/Gateway/BFF 全链路。
- 新 head 的 Hosted Run：`48918454210`，当前 PENDING；尚无该新版本测试结论。Local Runner：NOT_RUN。
- 现有 `RoleServiceAuthVersionOutboxPostgresIT` 已单独覆盖真实 Outbox 插入失败时角色权限和 auth_version 回滚；本轮双向竞态测试暂未将失败注入并入并发场景，仍列为下一项。
