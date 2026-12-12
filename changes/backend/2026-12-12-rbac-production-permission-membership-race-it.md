# RBAC 生产角色权限与成员替换双向竞态测试

## 当前状态（2026-12-12）

- Backend PR：https://github.com/jake1012wj/onevue-webflux/pull/1656，已重新打开，仍为 Draft，未合并。
- PR head：c2e721200ca8d24dd02abce50ece55efb391ae99。
- PR 分支：test/rbac-production-permission-membership-race-20261212；相对 main 落后 1 个提交，需更新基线后再对更新后的 SHA 重新验收。
- main 当前提交：9cec25b56e83e2e74ca5689ae3c4040a170c2d7c；main 上原有竞态测试仍使用 Mockito Mock Producer，PR head 的真实 Producer 改造尚未进入 main。
- Local Runner：NOT_RUN。

## PR head 的 Hosted CI：Run 48918454210

该 Run 的 head 与 PR head 完全一致：c2e721200ca8d24dd02abce50ece55efb391ae99。Workflow Run API 已返回 COMPLETED / SUCCESS；三个 Jobs 全部成功：
- PostgreSQL integration tests：SUCCESS，52 个步骤全部 SUCCESS，0 个失败。
- Unit tests：SUCCESS；Run unit tests、OneVue model Agent tests、WAL retention regression、summary 与 diagnostics 均成功。
- Alert adapter security smoke：SUCCESS；Alert adapter and render smoke 与结果发布均成功。
- 因此该精确 SHA 的 Hosted CI 全套结果为 PASS。此结果不等于 Local Runner PASS，也不能转移到更新后的 SHA。

## PR 重新打开后的新验收

- PR #1656 曾于 2026-12-12 02:25:40Z 由仓库所有者关闭，事件记录没有给出关闭原因；本轮重新打开以恢复审查和 CI 流程。
- 重新打开后 GitHub 已创建新的 pull_request Run：48921441636，当前三个 Jobs 均 QUEUED。
- 必须以新 Run 对应 SHA 的最终结果为准；旧 Run 48918454210 的 SUCCESS 只适用于当前 c2e7212... SHA，不自动继承给后续更新。
- PR 当前仍 Draft，mergeable=true；不代表可以跳过基线更新、审查或合并门禁。

## 测试目标与实现

测试类：onevue-common/onevue-common-database/src/test/java/com/onevue/database/repository/RolePermissionMembershipRacePostgresIT.java

PR head c2e721200ca8d24dd02abce50ece55efb391ae99 的实现核验结果：
1. 使用真实 Spring Data RoleRepositoty、真实 RoleServiceImpl、事务代理和真实 PostgreSQL。
2. 创建真实 AuthVersionOutboxProducer，通过测试子类覆写 recordUserChanges，先调用 super.recordUserChanges(...) 完成真实 DB auth_version 递增与 Outbox INSERT，再在同一外层事务内设置闸门。
3. 使用 pg_stat_activity.wait_event_type='Lock' 观察另一个事务确实等待角色行锁。
4. 两个竞争方向分别验证：成员替换先行时，后续权限事件使用新成员快照；权限替换先行时，后续成员事件遵守锁序和对应快照。
5. 真实 Outbox 表查询断言 event type、用户集合、auth_version、tenant_id 与 status；membership 事件也断言 tenant_id 和 status。
6. 测试仍对 PermissionRepository、菜单仓储等非目标依赖使用 Mock；这不等于 Outbox Producer 是 Mock。Producer 本身是真实实例并调用真实 DB 写入。

注意：PR head 的真实 Producer 实现不能倒推到 main。main 提交 9cec25b... 中的测试 Producer 仍为 Mockito Mock，仅内存记录事件。因此 main 上现有测试只证明角色行锁与成员快照竞争，不证明该并发路径真实 Outbox 表写入。

## main push Run 48919100354

- 对应 main SHA：9cec25b56e83e2e74ca5689ae3c4040a170c2d7c。
- Unit tests：SUCCESS。
- Alert adapter security smoke：SUCCESS。
- PostgreSQL integration tests：IN_PROGRESS；最近一次 Step API 返回 51 个成功步骤、0 个失败，当前在 Complete job 收尾步骤。整个 main push Run 尚未完成。

## 后续工作

1. 更新 PR 分支基线（main 比 PR 分支领先 1 个提交），产生新 SHA 后重新运行全套 CI；不得继承旧 SHA 的 PASS。
2. 在真实双向竞态场景补充 Outbox INSERT / auth_version 更新失败注入，验证角色权限/成员变更与授权版本事件整体回滚。
3. 补齐 GLOBAL/TENANT 角色成员快照、ROLE_DATA_SCOPE、角色属性更新及跨租户影响边界。
4. 分层验证 Outbox Worker、Redis、Gateway JWT 与 BFF Session；Bearer JWT 撤销与 BFF Session 撤销不可混为一谈。
5. 对角色属性、机构范围、菜单、用户数据权限、用户角色替换等写路径补齐真实 PG + Outbox 断言。
6. Local Runner 未执行，保持 NOT_RUN。Hosted CI 不替代 Local Runner，也不代表整个权限模块验收完成。
7. 未经审查不合并，不修改生产授权语义。

## 2026-12-12 02:53 UTC：main push Run 完成

Run `48919100354`，main SHA `9cec25b56e83e2e74ca5689ae3c4040a170c2d7c` 的 PostgreSQL integration tests、Unit tests、Alert adapter security smoke 三个 Jobs 均 completed / SUCCESS。该结果只适用于 main SHA；main 竞态测试仍为 Mockito Mock Producer，不能视为 PR #1656 真实 Producer 改造已进入 main。

PR #1656 重新打开后触发 Run `48921441636`：Unit tests IN_PROGRESS，PostgreSQL 与 Alert jobs QUEUED。PR 分支相对 main ahead_by=4、behind_by=1，仅修改 `RolePermissionMembershipRacePostgresIT.java`（64 additions / 21 deletions）。更新基线后必须对新 SHA 重新验收。PR 保持 Draft、未合并；Local Runner NOT_RUN。
