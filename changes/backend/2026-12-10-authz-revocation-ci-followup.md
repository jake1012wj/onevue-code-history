# 2026-12-10：授权撤权主线与 Gateway 验收状态刷新

## Backend 主线精确证据

- Backend main SHA：`1e88afce2bf2a07de9635efe1ac30df1092af968`。
- Push workflow Run #9750：`48488693608`，head SHA 与 main 精确匹配，最终 `completed / success`。
- Unit tests Job `148953915301`：SUCCESS；日志汇总 420 tests，0 failures，0 errors，0 skipped。
- PostgreSQL integration Job `148953915648`：SUCCESS；日志汇总 576 tests，0 failures，0 errors，1 skipped。真实 run-scoped disposable PostgreSQL + Redis 启动、迁移、清理步骤均成功。
- Alert adapter security smoke Job `148953915818`：SUCCESS。
- 新增 `AuthVersionFilterSignedJwtRedisIT`：4 tests，0 failures，0 errors，0 skipped。它覆盖真实签名 JWT、Nimbus decoder、AuthVersionFilter 与 Redis；不等同完整 Gateway SecurityWebFilterChain / route forwarding E2E。
- 以上三个 Job 现已全部 SUCCESS；纠正此前“Alert Job 仍 QUEUED”的中间状态。已通过的 4 项 Filter+Redis IT 与共享基础检查不重复执行，除非相关逻辑变更。

## PR #1607 与后续 OAuth 白名单复核

- PR #1607：CLOSED / NOT MERGED，head `be6f695a230951d8e70a7d944dbec8ac386239ed`。不重开、不修改关闭分支、不合并、不部署。
- 关闭前 Run #9749 的 Unit Job 曾在新增 IT 的 testCompile 阶段失败（cookie 参数类型及 AssertJ overload ambiguity）；该旧 SHA 失败保留为历史，不覆盖主线 Run #9750 已通过的修正结果。
- 后续 OAuth BFF 会话端点审计发现 `/auth/oauth2/authorize` 与 `/auth/oauth2/consent` 需要 BFF Session，不应被当作无会话公开白名单。PR #1609 当前 OPEN / Draft，head `672963e4cbbdc5aa4d2cf0ea058644b344249d04`，base main `1e88afce2bf2a07de9635efe1ac30df1092af968`。
- PR #1609 对应 Run #9753 / `48491248464`：Alert adapter security smoke Job `148962405451` SUCCESS；Unit Job `148962405776` QUEUED；PostgreSQL integration Job `148962405842` QUEUED。新增 OAuth 路由测试仍 NOT_RUN / NOT_VERIFIED；不得从主线 Run #9750 继承 PASS。
- PR #1609 是后续白名单审计变更，必须独立按 exact-head 验收；不将其当作 PR #1607 的重开或替代验收，也不自动合并。

## 尚未完成的授权传播工作

- Issue #1559 仍 OPEN。用户角色分配、用户数据范围变更与 JWT authVersion/会话撤销传播仍是主线待完成问题；既有场景 A 的真实 PostgreSQL Outbox 原子性 PASS 和场景 C 的 Gateway Filter+Redis PASS 只覆盖各自明确边界，不代表全部撤权入口、BFF/JWT 跨层行为完成。
- 仍需补齐授权变更入口到持久化 auth_version/outbox、Redis 投影、Gateway 旧 JWT 拒绝的端到端调用链；同时核实失败补偿、重试幂等、Redis 重建与跨租户版本语义。
- Issue #1600 的 Mobile Refresh Controller 接入、客户端 Idempotency-Key 契约和响应丢失恢复仍未完成；Store 级 16 项 Redis 测试不能代替 HTTP Controller 全链路。

## 执行边界

本次只刷新 GitHub Issue/PR/Actions Job 元数据并归档；没有本地 checkout、Maven 执行或连接 CI Redis/PostgreSQL。任何未在 exact-head Job 中实际执行的测试均保持 NOT_RUN / NOT_VERIFIED。


## 二、2026-12-10：授权入口主干源码复核（纠正历史待办状态）

### 当前 main 精确源码证据

- Backend main：`1e88afce2bf2a07de9635efe1ac30df1092af968`。
- `AdminServiceImpl.java` blob：`29a64b6fa72987fd4ca611b3b08226b681b1476b`。
- `AuthVersionOutboxProducer.java` blob：`26a3c87c4d3db0090d472eba979ad958bafc563c`。
- `AuthVersionFilter.java` blob：`5e9dd861d06e4ad8c53f6b6ff1ade3d07dff89e6`。

### 已经进入 main 的修复（不得重复按旧问题描述）

1. `saveUserDataPermissions` 已在事务中锁定用户行、比较规范化前后数据范围；只有发生实际变化时，替换范围记录后调用 `authVersionOutboxProducer.recordUserChanges(..., "USER_DATA_SCOPE", ...)`。
2. `assignRoles` 通过 `replaceRolesAndRecord` 锁定用户行，比较旧/新角色列表；实际变化时先替换关系，再调用 `recordUserChanges(..., "USER_ROLE_ASSIGNMENT", ...)`。入口带 `@Transactional`。
3. Producer 对 userIds 去重，逐用户执行 `UPDATE onevue_user SET auth_version = auth_version + 1 ... RETURNING auth_version`，再插入 PENDING Outbox 事件；注释明确要求授权变更、DB 版本递增和事件写入在主 PostgreSQL transactionManager 下原子回滚。
4. `AuthVersionFilter` 当前对受管理的 JWT 缺失 userId/authVersion fail-closed；Redis key 缺失拒绝放行，Redis 故障返回 503；当前 key 仍是 user-global `onevue:auth:user:auth-version:<userId>`。

### 仍存在的真实缺口

- `AdminServiceImpl.assignRolePermissions` 当前实现仍为：查询受影响用户 → `roleService.assignPermissions` → 对用户逐个 `sessionRevoker.revokeAll`。没有看到该入口调用 `authVersionOutboxProducer.recordUserChanges(..., "ROLE_PERMISSION", ...)`，而 Producer 白名单已经包含 `ROLE_PERMISSION`。
- 因此角色权限码变更目前仍依赖 BFF session revoke；不能据此宣称普通 Bearer JWT 立即失效。并且当前入口未见显式 `@Transactional`，权限关系更新与逐用户 revoke 的失败窗口仍需收敛。
- 建议修复应在同一主 PostgreSQL 事务内完成角色权限关系变更 + 所有受影响用户 auth_version bump + Outbox 插入；Redis 投影由 Outbox worker 异步、幂等推进。BFF session revoke 可作为补充，不能替代 JWT 版本失效。
- Producer 虽然支持 tenantId 作为事件审计字段，但 DB auth_version 和 Redis key 仍是 user-global。跨租户版本隔离/全局撤销策略仍需产品语义决策，不得把 tenantId 字段误认为 tenant-scoped authVersion。

### PR #1609 实时状态

- PR #1609 head：`672963e4cbbdc5aa4d2cf0ea058644b344249d04`，OPEN / Draft。
- Run #9753：`48491248464`。
- Alert adapter security smoke Job `148962405451`：SUCCESS。
- Unit tests Job `148962405776`：本次复核时 IN_PROGRESS，尚无结论。
- PostgreSQL integration Job `148962405842`：QUEUED。
- 新增 OAuth BFF 路由测试未独立确认完成前仍 NOT_VERIFIED；不继承 main Run #9750 的 PASS。

### 本轮执行边界

本轮读取远程 main 源码、Outbox Producer、Issue/PR 和 Actions Job 元数据；没有修改产品代码，没有本地 Maven/Playwright/Redis/PostgreSQL 执行。历史文档旧版中“assignRoles/saveUserDataPermissions 尚无 outbox”的表述已被本节纠正：它们已在当前 main 有实现；下一步集中解决角色权限码变更路径。
