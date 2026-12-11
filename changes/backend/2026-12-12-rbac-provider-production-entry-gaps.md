# Backend RBAC 生产路径竞态与 Provider 迁移入口缺口（2026-12-12）

## 核验范围与纪律

- Backend main：`474887ef1ca3c8233e55fd3c6824d47954675960`
- 本记录仅依据GitHub源码静态核验；没有本地工作区、数据库或Local Runner执行能力。
- 本记录不代表新增代码已实现，也不代表任何未执行测试通过。
- Local PostgreSQL：`NOT_RUN`；Hosted本轮未触发新的Backend测试：`NOT_RUN`。

## 一、RBAC：现有行锁测试不是完整生产权限替换竞态

### 已核验文件

- `onevue-common/onevue-common-database/src/test/java/com/onevue/database/repository/RoleRepositoryUserScopePostgresIT.java`
  - blob：`faa0689e0a473097a5e8728db47be79e2651e968`
- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/impl/RoleServiceImpl.java`
  - blob：`bebc3df0bb170b2955e65aff4ddec0f3162afd07`

### 现有测试实际覆盖

`concurrentAssignmentsWaitForTheSameRoleRowLock()` 使用独立连接池（maxSize=3）、两个事务、`pg_stat_activity.wait_event_type='Lock'`，由测试线程执行手工 `SELECT ... FOR UPDATE` 持有角色行锁，等待事务执行生产 `transactionalService.assignUsers(...)`。

因此它证明：生产 `assignUsers()` 路径会等待同一角色行锁。它没有证明：生产 `assignPermissionsAndReportChange()` 与 `assignUsers()` 交错时的最终成员快照和Outbox用户集合一致。

### 生产权限替换路径

`RoleServiceImpl.assignPermissionsAndReportChange()` 的顺序为：

1. `requireManagedRoleForUpdate()` 锁定角色行；
2. `findRoleAuthorizationMemberIds()` 读取授权成员快照；
3. 校验权限码并更新角色权限关系；
4. `recordRoleAuthorizationMemberChanges()` 写授权变更Outbox；
5. 返回 `RolePermissionChange(changed, affectedUserIds)`。

### 下一批必须新增的真实PostgreSQL验收

- 两个独立事务分别执行生产 `assignPermissionsAndReportChange()` 与生产 `assignUsers()`。
- 覆盖权限替换先持锁、成员替换等待；以及成员替换先持锁、权限替换等待两个方向。
- 用独立连接和 `pg_stat_activity` Lock wait 证明确实发生数据库锁竞争，不使用固定sleep推断。
- 断言最终角色成员集合、Outbox affected user IDs、权限替换结果三者一致。
- 覆盖 no-op 不产生Outbox、不撤销会话；事务失败时权限关系与Outbox整体回滚。
- 覆盖 TENANT/GLOBAL 作用域和空成员集合边界。
- 现有测试类 `@BeforeEach` 默认连接池 maxSize=1；并发用例需使用独立 maxSize>=3 的池和隔离Schema，不能复用单连接测试池。

### 已同步跟踪

Backend Issue [#1559](https://github.com/jake1012wj/onevue-webflux/issues/1559)，评论 ID `7630140878`。

## 二、Provider Migration：分页与租约组件尚未接入生产入口

### 已核验文件

- `onevue-ai-config/src/main/java/com/onevue/ai/config/migration/ProviderMigrationExecutor.java`
  - blob：`9299de56749a98f70c90f3786c5acd2f8f026995`
- `onevue-ai-config/src/main/java/com/onevue/ai/config/migration/ProviderMigrationLeaseStore.java`
  - blob：`9a2bbf1cb321c6c3a2d5006fceb6a91ad97656f2`

### 生产入口现状

`ProviderMigrationExecutor.migrate()` 仍通过源表查询 `.all().collectList().flatMap(this::migrateSnapshot)` 获取全量快照。

同类中存在 `inspectSourceSnapshot()`、`readSourcePage()`、`readAllSourcePages()`、`writePage()`；`ProviderMigrationLeaseStore` 提供 `acquire()`、`heartbeat()`、`commitPage()`、`complete()`、`fail()`。但这些方法未被当前生产 `migrate()` 协调。

### 不可跳过的源快照身份问题

`inspectSourceSnapshot()` 在只读 REPEATABLE_READ 事务内完成摘要计算。该事务结束后，后续新事务中的Keyset分页不能继续使用原MVCC snapshot。若简单地按页开启新事务，迁移期间源端insert/update/delete可能造成漏项、重复或checksum不一致。

因此不能仅删除 `collectList()` 并接入Keyset就宣称完成断点恢复。必须先选定可恢复源快照身份，例如固定且可验证的源水位/变更序列，或固定快照内物化不可变迁移清单。

### 生产协调器接入顺序

1. 定义源快照身份、算法版本、总量与checksum，并确保重启后可验证。
2. 创建或恢复批次，校验源快照身份与checkpoint。
3. 获取租约并持续heartbeat；任何fencing失败立即停止读取与写入。
4. 使用有界Keyset读取下一页。
5. 将Provider、Mapping、Conflict写入交给 `writePage()`。
6. 通过 `ProviderMigrationLeaseStore.commitPage()` 在同一目标库事务中提交业务写入、checkpoint CAS和PAGE_COMMITTED审计。
7. 全部源记录处理完后执行受fencing保护的终态提交；失败只允许当前有效epoch更新状态。
8. 迁移开关默认关闭，保持Provider运行时配置不被迁移中途切换。

### 必须的PostgreSQL验收

- 大数据量下内存有界，无全量 `collectList()`。
- 源端insert/update/delete与快照水位边界明确。
- 两实例争抢、租约过期接管、旧epoch提交拒绝。
- 页业务写入、Mapping、Conflict、checkpoint、audit同事务原子提交/回滚。
- 页提交成功但响应丢失后重试幂等。
- 进程重启、heartbeat失败、数据库异常后的检查点恢复。
- 终态计数与源清单数量、checksum对账。

### 已同步跟踪

Backend Issue [#1655](https://github.com/jake1012wj/onevue-webflux/issues/1655)，评论 ID `7630141908`。

## 结论

当前两个工作项均有明确生产代码入口和验收缺口，但本记录只是可执行的技术核验与实施顺序，不应作为运行时修复或测试通过证据。下一次代码变更应先实现真实生产路径测试，再实现协调器；每个提交均需附精确SHA和实际测试结果。
