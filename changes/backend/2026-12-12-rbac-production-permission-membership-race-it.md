# RBAC 生产角色权限与成员替换双向竞态测试

## 当前状态（2026-12-12）

- Backend PR：[onevue-webflux#1656](https://github.com/jake1012wj/onevue-webflux/pull/1656)，Draft / OPEN，未合并。
- 最新 PR head：`c2e721200ca8d24dd02abce50ece55efb391ae99`。
- 最新 Hosted Run：`48918454210`，当前 PENDING；尚未取得该 head 的测试结果。
- 上一版 head：`23720f8b66542d4856914d1024fb7c8e2f9c43d0`；对应 Run `48847310972` 已 SUCCESS，但该结果不能替代最新 head 的验收。
- 上一版 Run 的 PR merge ref：`5c7e2c14c79031824e77f2adf80f5176ba7f8c5b`。
- Local Runner：NOT_RUN。

## 测试目标与实现

补齐生产路径 `RoleServiceImpl.assignPermissionsAndReportChange()` 与 `RoleServiceImpl.assignUsers()` 在同一角色上的双向竞争测试。

测试类：`onevue-common/onevue-common-database/src/test/java/com/onevue/database/repository/RolePermissionMembershipRacePostgresIT.java`

1. 成员替换先取得角色行锁，完成成员关系写入和真实 Outbox 写入；并发权限替换必须在 PostgreSQL 中等待，随后权限事件应使用新成员集合。
2. 权限替换先取得角色行锁，完成真实 Outbox 写入；并发成员替换必须等待，随后权限事件应使用旧成员集合。

测试使用独立 Schema、maxSize=4 的 R2DBC 连接池、真实 Spring Data `RoleRepositoty`、真实 `RoleServiceImpl`、真实 `AuthVersionOutboxProducer` 和事务代理。测试子类只在真实 Producer 完成 DB `auth_version` 递增与 `onevue_auth_version_outbox` INSERT 后设置事务内闸门；通过 `pg_stat_activity.wait_event_type='Lock'` 观察另一事务确实等待数据库锁。

测试对真实 Outbox 表断言：
- `ROLE_PERMISSION` 与 `ROLE_MEMBERSHIP` 的用户集合；
- authVersion 递增值、tenant_id 与 PENDING 状态；
- 最终角色成员集合及权限码集合。

## 已验证证据：上一版 head（不是当前 head）

Run `48847310972` 对应 head `23720f8b66542d4856914d1024fb7c8e2f9c43d0`，workflow 结论 SUCCESS：
- PostgreSQL integration tests Job `150205051917`：SUCCESS；
- Unit tests Job `150205052524`：SUCCESS；
- Alert adapter security smoke Job `150205052209`：SUCCESS；
- PostgreSQL suite summary：`RolePermissionMembershipRacePostgresIT: tests=2 failures=0 errors=0 skipped=0`；
- `RoleServiceAuthVersionOutboxPostgresIT`：2 tests，0 failures/errors/skipped；
- `RoleRepositoryUserScopePostgresIT`：4 tests，0 failures/errors/skipped；
- coverage gate：`SUITE_COVERAGE=COMPLETE`，Java 测试类 520、PostgreSQL 测试类 34、CI 显式声明 61。

该旧 head 的日志明确显示新竞态类已执行，而不只是编译或覆盖门禁通过。

## CI 诊断材料问题

Run `48847310972` 的测试步骤和 Job 结论成功，但末尾上传 PostgreSQL 诊断 artifact 时遇到 GitHub Actions artifact storage quota，诊断包未能上传。测试摘要已从 Job 日志核对。该存储配额问题不改变已完成测试步骤的结果，但影响诊断材料下载与留存。

## 证据边界与后续工作

- 上述旧 head 测试证明双向生产路径竞争、真实 Producer 写入、真实 Outbox 事件快照和最终关系状态；不代表 Worker、Redis、Gateway JWT、BFF Session 的端到端撤权已经完成。
- 现有 `RoleServiceAuthVersionOutboxPostgresIT` 独立覆盖真实 Outbox 插入失败时角色权限与 auth_version 回滚；双向竞态测试本身尚未将失败注入并入并发场景。
- 继续独立验证 Outbox Worker 重试/死信、Redis 故障恢复、Gateway fail-closed、旧 JWT 失效和 BFF Session revoke；不可把 BFF Session 撤销等同于 Bearer JWT 撤销。
- 明确 user-global authVersion 的跨租户影响范围，未经语义决策不得擅自切换 tenant-scoped key/claim。
- 最新 head `c2e721200ca8d24dd02abce50ece55efb391ae99` 的 Run `48918454210` 仍 PENDING；取得该 SHA 的真实 Job 与测试报告前保持 NOT_VERIFIED。
- Local Runner 未执行，保持 NOT_RUN。Hosted CI PASS 不等于 Local PASS，也不代表整个权限模块验收通过。
