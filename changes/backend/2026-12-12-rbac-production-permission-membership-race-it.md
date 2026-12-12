# RBAC 生产角色权限与成员替换双向竞态测试

## 当前状态（2026-12-12）

- Backend PR：[onevue-webflux#1656](https://github.com/jake1012wj/onevue-webflux/pull/1656)，当前 CLOSED，`merged_at=null`，未合并。
- PR head：`c2e721200ca8d24dd02abce50ece55efb391ae99`。
- 该 head 的测试源码已切换为真实 `AuthVersionOutboxProducer`；PR head 仍未取得有效的整套 CI 完成结论。
- Run `48918454210` 对应 head 正是 `c2e721200ca8d24dd02abce50ece55efb391ae99`。最新 Workflow Run API 状态为 `queued`、conclusion=null；此前 job/step API曾返回 PostgreSQL job 的进行中状态与若干成功步骤，状态接口存在不一致。不得将该 Run 标记为完成或 PASS。
- 另一个 main push Run `48919100354` 仍 QUEUED。
- main 当前提交：`9cec25b56e83e2e74ca5689ae3c4040a170c2d7c`。该 main 版本中的竞态测试仍使用 Mockito Mock Producer，不包含 PR head 后续的真实 Producer 改造。
- Local Runner：NOT_RUN。

## 测试目标与实现

测试类：`onevue-common/onevue-common-database/src/test/java/com/onevue/database/repository/RolePermissionMembershipRacePostgresIT.java`

PR head `c2e721200ca8d24dd02abce50ece55efb391ae99` 的实现核验结果：

1. 使用真实 Spring Data `RoleRepositoty`、真实 `RoleServiceImpl`、事务代理和真实 PostgreSQL。
2. 创建真实 `AuthVersionOutboxProducer`，通过测试子类覆写 `recordUserChanges`，先调用 `super.recordUserChanges(...)` 完成真实 DB auth_version 递增与 Outbox INSERT，再在同一外层事务内设置闸门。
3. 使用 `pg_stat_activity.wait_event_type='Lock'` 观察另一个事务确实等待角色行锁。
4. 两个竞争方向分别验证：成员替换先行时，后续权限事件使用新成员快照；权限替换先行时，后续成员事件遵守锁序和对应快照。
5. 真实 Outbox 表查询断言 event type、用户集合、auth_version、tenant_id 与 status；PR head 的最新提交还将 membership 事件断言扩展为包含 tenant_id 和 status。
6. 测试仍对 PermissionRepository、菜单仓储等非目标依赖使用 Mock；这不等于 Outbox Producer 是 Mock。Producer 本身是真实实例并调用真实 DB 写入。

注意：PR head 的真实 Producer 实现不能倒推到 main。已核对 main 提交 `9cec25b...` 中的测试文件，其 Producer 仍通过 Mockito `mock(AuthVersionOutboxProducer.class)` 创建，`recordUserChanges` 仅在内存记录事件。因此 main 上当前合入版本只证明角色行锁与成员快照竞争，不证明该竞态下真实 Outbox 表写入。

## 历史验收证据边界

- 旧测试提交 `23720f8b66542d4856914d1024fb7c8e2f9c43d0` 对应源码仍使用 Mockito Mock Producer。
- 旧 Run `48847310972` 即使报告竞态测试类执行成功，也只能作为该旧测试实现的通过证据，不能证明真实 Producer/Outbox 双向竞态通过。
- 真实 Producer 改造存在于 PR head 的后续提交历史中；截至本记录更新时间，PR 已关闭且未合并，Run `48918454210` 尚无可确认的完整成功结论。
- 此前记录将旧 Run 的测试结果描述为真实 Outbox 写入，属于证据边界错误，本文件已更正。

## 后续工作

1. 明确 PR #1656 关闭原因与是否应重新开放；未经授权不自行重开或合并。
2. 重新触发或恢复对 PR head `c2e7212...` 的完整 CI，确保 PostgreSQL、Unit、Alert jobs 对同一 SHA 全部取得最终结论。
3. 在同一真实竞态测试中增加 Outbox INSERT / auth_version 更新失败注入，验证角色权限/成员变更与授权版本事件整体回滚。
4. 补齐 GLOBAL/TENANT 角色成员快照、`ROLE_DATA_SCOPE`、角色属性更新及跨租户影响边界。
5. 分层验证 Outbox Worker、Redis、Gateway JWT 与 BFF Session；Bearer JWT 撤销与 BFF Session 撤销不可混为一谈。
6. Local Runner 未执行，保持 NOT_RUN。Hosted CI 结果不能替代 Local Runner，也不能代表整个权限模块验收完成。
