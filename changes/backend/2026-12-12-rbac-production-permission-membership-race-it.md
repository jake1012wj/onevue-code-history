# RBAC 生产角色权限与成员替换双向竞态测试

## 当前状态（2026-12-12）

- Backend PR：https://github.com/jake1012wj/onevue-webflux/pull/1656，当前 CLOSED，merged_at=null，未合并。
- PR head：c2e721200ca8d24dd02abce50ece55efb391ae99。
- 该 head 的测试源码使用真实 AuthVersionOutboxProducer；真实 Producer 改造尚未进入 main。
- main 当前提交：9cec25b56e83e2e74ca5689ae3c4040a170c2d7c。该 main 版本中的竞态测试仍使用 Mockito Mock Producer。
- Local Runner：NOT_RUN。

## Hosted CI 最新状态（Run 48918454210，head c2e721200ca8d24dd02abce50ece55efb391ae99）

以 Workflow Job/Step API 实时状态为准（Workflow Run summary API 曾返回 queued，与已创建 Jobs 状态不一致）：
- PostgreSQL integration tests Job 150452843532：SUCCESS；52 个步骤 SUCCESS，0 个失败。包括最后的 AI Dev Worker Stage Outbox dispatcher PostgreSQL IT、PostgreSQL XML gate regression tests、scheduled suite XML verification、diagnostics 与 Complete job。
- Unit tests Job 150452843776：IN_PROGRESS；刚完成 runner setup/checkout，单元测试步骤尚未开始执行，不能记为 PASS。
- Alert adapter security smoke Job 150452843807：QUEUED。
- 因 Unit 与 Alert Job 尚未完成，整个 Run 仍 NOT_VERIFIED / IN_PROGRESS，不能标记整体 SUCCESS。
- 另一个 main push Run 48919100354 仍 QUEUED。
- PR #1656 当前 CLOSED、merged=false，不得把其 head 测试结果算作 main 已具备能力。

## 测试目标与实现

测试类：onevue-common/onevue-common-database/src/test/java/com/onevue/database/repository/RolePermissionMembershipRacePostgresIT.java

PR head c2e721200ca8d24dd02abce50ece55efb391ae99 的实现核验结果：
1. 使用真实 Spring Data RoleRepositoty、真实 RoleServiceImpl、事务代理和真实 PostgreSQL。
2. 创建真实 AuthVersionOutboxProducer，通过测试子类覆写 recordUserChanges，先调用 super.recordUserChanges(...) 完成真实 DB auth_version 递增与 Outbox INSERT，再在同一外层事务内设置闸门。
3. 使用 pg_stat_activity.wait_event_type='Lock' 观察另一个事务确实等待角色行锁。
4. 两个竞争方向分别验证：成员替换先行时，后续权限事件使用新成员快照；权限替换先行时，后续成员事件遵守锁序和对应快照。
5. 真实 Outbox 表查询断言 event type、用户集合、auth_version、tenant_id 与 status；membership 事件也断言 tenant_id 和 status。
6. 测试仍对 PermissionRepository、菜单仓储等非目标依赖使用 Mock；这不等于 Outbox Producer 是 Mock。Producer 本身是真实实例并调用真实 DB 写入。

注意：PR head 的真实 Producer 实现不能倒推到 main。已核对 main 提交 9cec25b... 中的测试文件，其 Producer 仍通过 Mockito mock(AuthVersionOutboxProducer.class) 创建，recordUserChanges 仅在内存记录事件。因此 main 上当前测试只证明角色行锁与成员快照竞争，不证明该竞态下真实 Outbox 表写入。

## 历史验收证据边界

- 旧测试提交 23720f8b66542d4856914d1024fb7c8e2f9c43d0 对应源码仍使用 Mockito Mock Producer。
- 旧 Run 48847310972 对应旧测试实现通过，不能证明真实 Producer/Outbox 双向竞态通过。
- 最新 head c2e7212... 的 Hosted Run 48918454210 已完成 PostgreSQL Job（52 步 SUCCESS），但 Unit Job 尚在执行初始化，Alert Job 仍排队。不能把部分 Job SUCCESS 描述为整个 Run SUCCESS。
- 此前记录将旧 Run 的测试结果描述为真实 Outbox 写入，属于证据边界错误，本文件已更正。

## 后续工作

1. 查明 PR #1656 关闭原因；未经授权不自行重开或合并。
2. 等待 48918454210 的 Unit tests 与 Alert smoke 对同一 SHA 取得最终结论。
3. 在同一真实竞态测试中增加 Outbox INSERT / auth_version 更新失败注入，验证角色权限/成员变更与授权版本事件整体回滚。
4. 补齐 GLOBAL/TENANT 角色成员快照、ROLE_DATA_SCOPE、角色属性更新及跨租户影响边界。
5. 分层验证 Outbox Worker、Redis、Gateway JWT 与 BFF Session；Bearer JWT 撤销与 BFF Session 撤销不可混为一谈。
6. Local Runner 未执行，保持 NOT_RUN。Hosted CI 结果不能替代 Local Runner，也不能代表整个权限模块验收完成。

## 2026-12-12 02:43 UTC：同一 SHA 的 Unit Job 更新

Run `48918454210`，head `c2e721200ca8d24dd02abce50ece55efb391ae99`：PostgreSQL integration tests SUCCESS（52/52 steps）；Unit tests SUCCESS（Run unit tests、OneVue model Agent tests、WAL retention regression、summary 与 diagnostics 均成功）；Alert adapter security smoke 仍 QUEUED。因此两个 Job 已通过，整个 Run 仍未完成。PR #1656 CLOSED、merged=false；Local Runner NOT_RUN。