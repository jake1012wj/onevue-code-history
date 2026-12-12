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


## 2026-12-12：重新打开后的 CI 刷新与权限写路径审计

### Run 48921441636（PR #1656 当前 head）
- PR head 仍为 `c2e721200ca8d24dd02abce50ece55efb391ae99`。
- Unit tests Job `150461375745` 已 completed / SUCCESS；Run unit tests、OneVue model Agent tests、WAL retention regression、summary 与 diagnostics 全部成功。
- Alert adapter security smoke Job `150461376189` 已进入 IN_PROGRESS，尚未完成。
- PostgreSQL integration tests Job `150461376106` 仍 QUEUED。
- 因此该 Run 尚未全绿，不能把旧 Run 或 main Run 的 PASS 迁移到本次重开后的验收。Local Runner 仍 NOT_RUN。

### main 代码的授权写路径审计（只读核对）
已核对 main 上 `RoleServiceImpl`（blob `bebc3df0bb170b2955e65aff4ddec0f3162afd07`）和 `AdminServiceImpl`（blob `a862699d95c735a960594853fdeb3eae48d399c6`）：
- 角色自身授权属性变化：`recordRoleAuthorizationChanges` 按 GLOBAL/TENANT 角色范围选择成员，事件为 `ROLE_PERMISSION`；GLOBAL 使用全角色成员查询且 Outbox tenant_id 为 null。
- `assignDataDepts`：角色行锁后比较机构集合，发生变化才写 `ROLE_DATA_SCOPE`。
- `assignMenus`：角色行锁后比较菜单集合，发生变化才替换菜单；需进一步核对其 Outbox 事件写入及真实 PG 断言。
- `saveUserDataPermissions`：用户行锁后比较数据范围集合，变化时写 `USER_DATA_SCOPE`。
- `replaceRolesAndRecord`：用户行锁后比较角色集合，变化时写 `USER_ROLE_ASSIGNMENT`。
- 现有 `RoleServiceAuthVersionOutboxPostgresIT`（blob `17f9431320f2394eb615f28cc8eeda3837603815`）通过真实 Producer 和真实 PostgreSQL 验证了角色权限写入与 Outbox/auth_version 同事务提交，以及 Outbox INSERT 失败时权限关系、auth_version 和 Outbox 整体回滚；它目前不是上述所有写路径的通用覆盖证明。
- `RoleRepositoryUserScopePostgresIT` 的真实 PG 覆盖包含用户授权替换失败回滚和角色行锁并发，但其自身部分用例不等于真实 Outbox 事件断言。
- `RoleRepositoryOfficeScopePostgresIT` 主要验证机构编码集合展开及租户/状态过滤，不等于 `ROLE_DATA_SCOPE` 写入与 Outbox 验收。

### 下一批真实 PostgreSQL + Outbox 覆盖优先级
1. `ROLE_DATA_SCOPE`：真实 `assignDataDepts`、集合变化/不变、Outbox 事件字段、失败回滚。
2. 角色属性更新：dataScope、bizScope、fieldPermissions、status、role code/保护标记变化；GLOBAL 跨租户成员快照与 tenant_id=null。
3. 菜单替换：真实 `assignMenus` 的菜单关系、授权版本与 Outbox 同事务断言。
4. `USER_DATA_SCOPE`：真实 `saveUserDataPermissions` 变化、不变、失败回滚。
5. `USER_ROLE_ASSIGNMENT`：真实用户角色替换变化、不变、失败回滚。
6. 保持 Worker → Redis → Gateway JWT 与 BFF Session 端到端撤权为独立验收层，不由数据库 Outbox 测试替代。

### 基线安全
PR 分支仍 ahead 4 / behind 1，只有竞态测试文件一个差异。没有执行 rebase、force-push、merge 或关闭 PR；基线更新仍待遵循仓库所有者授权边界。

## 2026-12-12：建立无 rebase 基线更新验收分支

为遵守不擅自 rebase/force-push 的安全边界，未改写旧 PR #1656 分支；从 main SHA `9cec25b56e83e2e74ca5689ae3c4040a170c2d7c` 新建分支 `test/rbac-production-permission-membership-race-mainline-20261212`，仅移植旧 PR 的唯一变更文件 `RolePermissionMembershipRacePostgresIT.java`。

- 新 PR #1657：https://github.com/jake1012wj/onevue-webflux/pull/1657，OPEN / Draft / 未合并。
- 新 head：`15748f2a3bb520d9cda3077aa195693acb6ebe84`。
- compare main：ahead 1 / behind 0；仅一个文件变更（64 additions / 21 deletions）。
- 新 SHA 的 Hosted Run `48922173855` 已创建，当前 QUEUED；所有测试结果均须以该新 SHA 的 Run 为准。
- 旧 PR #1656 保持 OPEN，未关闭、未合并、未改写。
- 原 PR #1656 重开后的 Run `48921441636`：Unit SUCCESS、Alert smoke SUCCESS；PostgreSQL Job 已完成依赖启动和schema初始化，正在执行剩余 Flyway migrations，RBAC及后续数据库测试尚未执行完成。
- Local Runner 仍 NOT_RUN。

此方案避免了旧分支历史改写，同时让真实 Producer 双向竞态测试基于当前 main 的精确基线重新验收。

## 2026-12-12：原 PR PostgreSQL Job 与新 PR Run 再次刷新

- 原 PR #1656 Run `48921441636`：Unit SUCCESS、Alert SUCCESS；PostgreSQL Job IN_PROGRESS。已完成 Flyway migrations、空库/升级迁移 IT、Ollama model lifecycle IT；当前运行 Auth persistence and MFA concurrency IT。后续 Tenant isolation、routing、RBAC、Outbox/Worker/Gateway 等数据库测试仍待执行。
- 新 PR #1657 head `15748f2a3bb520d9cda3077aa195693acb6ebe84` 的 Run `48922173855` 已创建，PostgreSQL、Unit、Alert 三个 Jobs 均 QUEUED。
- 新分支相对 main ahead 1 / behind 0，只有 `RolePermissionMembershipRacePostgresIT.java` 一个文件变更。
- Issue #1559 最新验收同步评论：`7642875735`。
- Local Runner 仍 NOT_RUN；新旧 PR 的 CI 结果严格按各自 SHA 记录。

## 2026-12-12：第三轮补强——ROLE_DATA_SCOPE 真实 PostgreSQL + Outbox

新建 Backend Draft PR #1658：https://github.com/jake1012wj/onevue-webflux/pull/1658
- 分支：`test/rbac-role-data-scope-outbox-postgres-20261212`
- base main：`0b114fd842ccbb386f066a916028719aefb2ffc0`
- head：`a3495afd1ddd6fbdb10748a8c9890063d2319cee`
- ahead 2 / behind 0；仅修改现有 PostgreSQL IT 文件 `RoleServiceAuthVersionOutboxPostgresIT.java`，该类已在 CI 显式测试清单中，无需增加新的 suite 注册。
- 新增两项真实 `RoleServiceImpl.assignDataDepts` 测试：
  1. 成功替换机构集合，断言 `onevue_role_dept` 关系和真实 `ROLE_DATA_SCOPE` Outbox 的 user_id/auth_version/tenant_id/event_type/aggregate_key/status；随后以重复输入和不同顺序重放相同集合，断言 no-op 不再次递增 auth_version、不重复插入事件。
  2. 通过 Outbox 表约束注入 INSERT 失败，断言机构关系、auth_version 和 Outbox 均回滚。
- 临时 office / role_dept 表纳入fixture创建和清理。
- Hosted Run `48922548279` 已触发，PostgreSQL、Unit、Alert 三个 Job 初始均 QUEUED；尚无该 SHA 测试结论。Local Runner NOT_RUN。
- PR 保持 Draft / OPEN / 未合并。

### 原 PR #1656 Run 48921441636 进展刷新
- Unit SUCCESS，Alert SUCCESS。
- PostgreSQL Job 已完成 RBAC 用户授权、角色授权与 Outbox 同事务、机构授权、菜单数据策略、Outbox 状态机、R2DBC 并发、Worker Redis 故障恢复、权限行锁、Auth Redis session、多实例 Gateway JWT、Auth Redis limiter、Mobile Refresh Token rotation，以及 AI Studio/ComfyUI 等步骤。
- 当前 step 39 `AI Dev MCP, Plugin and Vector registry PostgreSQL IT` IN_PROGRESS；后续数据库步骤仍待执行，PostgreSQL Job 尚未完成。
- PR #1657 Run `48922173855` 三个 Jobs 仍 QUEUED。
- Issue #1559 最新同步评论：`7642941806`。

保持约束：不修改生产授权语义或部署开关；不 rebase/force-push；未执行不标 PASS；新 SHA 结果不继承旧 SHA；未获批准不合并/关闭 PR。

### Run 48921441636 后续步骤推进（再次刷新）
- PR #1656 PostgreSQL Job 仍 IN_PROGRESS，step 41 `AI Dev patch approval and grant lifecycle PostgreSQL IT` 正在执行。
- step 1–40 均 SUCCESS；其中 RBAC/权限与撤权链路步骤 21–32 全部 SUCCESS（RBAC 用户、角色/Outbox、机构、菜单、Outbox状态机/R2DBC并发、Worker Redis恢复、权限行锁、Auth Redis session、Gateway JWT、Auth Redis limiter、Mobile Refresh Token）。
- AI Studio/ComfyUI 和 AI Dev 前序数据库步骤 33–40 也全部 SUCCESS。
- 后续 Provider migration、AI Redis、文件对象、global Outbox、Worker dispatcher 与最终诊断仍待执行；PostgreSQL Job 整体尚未结束。
- PR #1658 新 Run `48922548279` 三个 Job 仍 QUEUED；PR #1657 Run `48922173855` 三个 Job 仍 QUEUED。
- Issue #1559 最新同步评论：`7642953112`。


## 2026-12-12：RBAC 双向竞态验收合入与菜单 Outbox 测试扩展

### PR #1656 最终结果
- PR #1656 已合并，merge commit：`c1039415dd7f7ca15e8ac73cc0cd33686fac12ca`。
- 精确 Run `48921441636` 的 PostgreSQL integration、Unit、Alert 三个 Jobs 均 completed / SUCCESS。
- PostgreSQL Job 51 个步骤全部 SUCCESS，包括 RBAC 用户/角色/机构/菜单、Outbox 状态机/R2DBC并发、Worker Redis恢复、权限行锁、Auth Redis session、Gateway JWT、Auth limiter、Refresh Token，以及 AI Studio、ComfyUI、AI Dev、Provider migration双库、AI Redis、文件对象和最后 Worker Stage Outbox dispatcher、XML gate。
- 这是一条真实 Hosted CI 全绿记录；Local Runner 仍 NOT_RUN，不能写成 Local PASS。

### PR #1657 收尾
- PR #1657 已 CLOSED 且 merged=false；GitHub body 说明变更已被当前 main 合入，无剩余 diff。它不是独立合并 PR，不将其 QUEUED Run 记为 PASS。

### 第四轮补强：角色菜单替换 Outbox
新建 Draft PR #1659：https://github.com/jake1012wj/onevue-webflux/pull/1659
- head `962bc5eb9877fff168910f7c2a4f84ec09531eab`，base main `0b114fd842ccbb386f066a916028719aefb2ffc0`，ahead 1 / behind 0。
- 仅改 `RoleServiceAuthVersionOutboxPostgresIT.java`，新增两个真实 `RoleServiceImpl.assignMenus` 测试：
  1. 清空已有菜单后验证关系删除、`ROLE_PERMISSION` Outbox 的用户/版本/租户/事件/聚合键/PENDING；重复清空验证 no-op。
  2. Outbox INSERT 约束失败时，验证旧菜单关系保留、auth_version 不变、Outbox 无记录。
- 使用空菜单输入路径，不触发 Mock 菜单校验仓储；RoleRepository、事务代理、Producer 和 PostgreSQL 均为真实实例。
- Run `48922962348` 三个 Jobs 初始 QUEUED；PR 未合并，尚无该 SHA 测试结果。Local Runner NOT_RUN。

### ROLE_DATA_SCOPE PR #1658 验收状态
- head `a3495afd1ddd6fbdb10748a8c9890063d2319cee`，Run `48922548279` 三个 Jobs仍QUEUED。
- 变更/no-op/失败回滚测试尚未取得 Hosted 或 Local 执行结果。

### Issue 同步
- Issue #1559 最新评论：`7643022920`。
- Issue #1655 Provider 迁移生产入口仍 OPEN；其明确要求生产 `migrate()` 接入有界分页、源快照身份、租约 fencing、页级事务和断点恢复。#1656 的双 PostgreSQL Provider migration IT SUCCESS 不能替代该生产入口改造。


### Provider Migration Issue #1655 证据同步
- Issue #1655 最新评论：`7643049690`。
- PR #1656 Run `48921441636` 中 `AI Configuration Provider dual-PostgreSQL migration IT`（step 42）SUCCESS。
- 该结果只证明已登记的双 PostgreSQL IT 在 PR #1656 精确验收版本通过；不证明 main 生产 `ProviderMigrationExecutor.migrate()` 已接入 bounded keyset、稳定源快照、lease fencing、原子页提交、checkpoint CAS 或断点恢复。
- 生产入口缺口继续独立追踪，迁移开关默认关闭，不执行真实数据迁移。

Issue #1559 最新评论更新为 `7643022920`。


## 2026-12-12：ROLE_DATA_SCOPE 基线确认与角色菜单替代 PR #1660

### #1658 状态核正
- PR #1658 当前 CLOSED / merged=false，不能把 PR 状态写成 merged。
- 当前 Backend main SHA：`ed752411832dfc716b849cd2f32f9fc9255a30ab`。
- main 文件 `RoleServiceAuthVersionOutboxPostgresIT.java` blob `b87530c4a52cad55ceb063c718e5a0b0ed9fe8ce` 已包含 `ROLE_DATA_SCOPE` 变更/no-op 和 Outbox 失败回滚两项测试；因此后续从当前 main 继续叠加，不依赖 #1658 PR 状态。
- main push Run `48923398795` 触发后未取得 Jobs 结果；#1658 PR Run `48922548279` 三 Jobs仍QUEUED。该新测试没有可声明的 PASS 证据。

### #1659 原分支验收
- PR #1659 保持 OPEN / Draft；当前 base 已落后，mergeable=false。不 rebase、force-push 或关闭。
- Run `48922962348` PostgreSQL Job 目前 step 17 Ollama model lifecycle IT IN_PROGRESS；RBAC steps 21–32 尚未开始，Unit/Alert 仍 QUEUED。

### 新建无 rebase 替代 PR #1660
- URL：https://github.com/jake1012wj/onevue-webflux/pull/1660
- base main：`ed752411832dfc716b849cd2f32f9fc9255a30ab`
- head：`feee42a2b8b3549caa0103c3063703ab00e3e78b`
- branch：`test/rbac-role-menu-outbox-postgres-mainline-20261212`
- 单文件测试变更，新增真实 `assignMenus` 菜单删除 + `ROLE_PERMISSION` Outbox字段断言、no-op不重复递增、Outbox失败时菜单关系与auth_version回滚。
- Run `48923572671` 三个 Job 初始 QUEUED；新 SHA NOT_VERIFIED，Local Runner NOT_RUN。
- Issue #1559 最新评论：`7643128661`。

约束：不把旧 SHA 结果继承给新 SHA；不把 QUEUED 当 PASS；旧 PR #1659 保持 OPEN，不擅自 rebase/关闭/合并。


### 第五轮权限写路径：assignMenus + assignUsers
在替代 PR #1660 的同一个测试文件变更中继续增加角色成员替换覆盖，避免多个分支同时修改同一测试类：
- 最新 head：`5d33b8f769f22409657e0cc3de2e0635002bdd81`，base main：`ed752411832dfc716b849cd2f32f9fc9255a30ab`。
- `assignMenus` 两项测试：删除后 ROLE_PERMISSION Outbox 字段断言/no-op；Outbox 失败时菜单关系和 auth_version 回滚。
- `assignUsers` 两项测试：成员替换只对移除/新增用户写 ROLE_MEMBERSHIP 事件，校验双方 auth_version 和事件字段；重复提交 no-op；Outbox INSERT 失败时角色成员关系及双方 auth_version 回滚。
- 增加 onevue_user_tenant 临时 fixture，并按生产查询字段补充 onevue_user.status/is_deleted 默认值。
- 最新 SHA Run `48923776737` 已创建，首次查询未分配 Jobs，尚无测试结果；此前 SHA 的 Run `48923572671` 仍为旧版本 QUEUED，不可继承。
- PR #1660 Draft / OPEN / 未合并；Local Runner NOT_RUN。
- Issue #1559 最新评论：`7643170667`。


## 2026-12-12：AI Studio 取消与 dispatcher claim 竞态失败修复

### 失败证据
- Backend PR #1659 Run `48922962348` PostgreSQL Job FAIL。
- 唯一失败测试：`ExecutionLedgerIT.cancellationAndWorkerClaimCannotBothWinTheQueuedExecutionRace`，line 5236，断言 `claimed.size() + cancellationCompleted == 1`，实际为 2。
- 同一 Job RBAC PostgreSQL steps 21–32 全部 SUCCESS。
- 源码核对 `ExecutionLedgerRepository.CANCEL_QUEUED`：当 dispatch attempt 为 `NOT_STARTED` 且 provider request 未开始时，允许取消已被 dispatcher claim 的执行，并把 attempt 更新为 `ABANDONED`。其他现有 IT（`cancelsQueuedExecutionsUntilProviderRequestStarts`、`cancellationRequestCancelsClaimedDispatchBeforeProviderRequestStarts`）已明确覆盖该契约。
- 结论：失败测试把“claim 返回”误当作“provider request admission”，与生产取消契约不一致；不应为让测试通过而禁掉合法的未启动取消。

### 修复 PR #1661
- URL：https://github.com/jake1012wj/onevue-webflux/pull/1661
- branch：`test/ai-studio-cancel-claim-race-fencing-20261212`
- base main：`ed752411832dfc716b849cd2f32f9fc9255a30ab`
- head：`9aa9058d194cecd56b61a222863c2be53a4fda00`
- 仅修改 `ExecutionLedgerIT` 的竞态测试契约：取消必须完成，最终状态必须 CANCELLED；claim 可未返回或先返回；若先返回，则必须验证 dispatch attempt 被标记 ABANDONED，且 `beginDispatchAttempt` 被拒绝。
- 不改生产 SQL/业务逻辑。
- Run `48924087002` 已创建，当前 QUEUED；新 SHA NOT_VERIFIED，Local Runner NOT_RUN；PR Draft / OPEN / 未合并。

### 本轮并行权限推进
- PR #1660 最新 head `5d33b8f769f22409657e0cc3de2e0635002bdd81`，扩展真实 PG `assignMenus` 与 `assignUsers` Outbox/no-op/失败回滚验收；Run `48923776737` pending，尚未分配 Jobs。
- Issue #1559 最新评论：`7643217448`。


## 第六轮：AdminService 用户数据范围与角色替换验收

### Draft PR #1662
- URL：https://github.com/jake1012wj/onevue-webflux/pull/1662
- base main：`e6d43d05bb28fef6372a4fc0dec38c1d52e63d3b`
- head：`07b993f43c9bed1a019f4d25067e086ac809488e`
- 仅修改 `onevue-system/src/test/java/com/onevue/system/admin/service/impl/AdminServiceRoleIsolationIT.java`；该 PostgreSQL IT 类已在 backend-ci 的显式 `-Dtest=AdminServiceRoleIsolationIT` 测试命令中。
- 新增 `saveUserDataPermissions` 成功写入测试：真实 AdminServiceImpl + PostgreSQL；验证 OFFICE/COMPANY 范围规范化（空白、重复、排序）、`USER_DATA_SCOPE` producer 调用及相同集合 no-op 不重复调用。
- 新增 `assignRoles` 成功写入测试：真实 AdminServiceImpl + PostgreSQL；验证当前租户角色替换、其他租户角色关系保留、`USER_ROLE_ASSIGNMENT` producer 调用及重复角色输入 no-op。
- 保留已有范围替换中途 INSERT 失败回滚、角色插入失败回滚和跨租户角色拒绝测试。
- 明确边界：该 IT 的 Outbox producer 是 Mockito mock，验证真实服务的 Outbox 调用契约；不声称验证真实 Outbox SQL。真实 Outbox SQL/事务原子性由其他 producer/role-service PostgreSQL IT 覆盖。
- Run `48924425515` 的 PostgreSQL、Unit、Alert 三个 Job 均 QUEUED；新 SHA NOT_VERIFIED，Local Runner NOT_RUN。
- Issue #1559 最新评论：`7643279037`。

### 并行分支状态
- PR #1660 head `5d33b8f769f22409657e0cc3de2e0635002bdd81`，base `ed752411832dfc716b849cd2f32f9fc9255a30ab`，main 已前进，当前 mergeable=false；不 rebase/force-push。
- PR #1661 head `9aa9058d194cecd56b61a222863c2be53a4fda00`，同样因 main 前进而 mergeable=false；Run `48924087002` 三 Job 仍 QUEUED。
- PR #1660 最新 head Run `48923776737` 当前未分配 Jobs。


## 第七轮：GLOBAL / TENANT 角色授权属性撤权验收

### Draft PR #1663
- URL：https://github.com/jake1012wj/onevue-webflux/pull/1663
- base main：`e6d43d05bb28fef6372a4fc0dec38c1d52e63d3b`
- 最新 head：`e93bc6597759961cc338df7d66fd6f350e56c6e9`
- 仅修改 `RoleServiceAuthVersionOutboxPostgresIT`，该类已纳入 backend-ci PostgreSQL integration 显式执行。
- GLOBAL：跨租户成员（同一用户跨租户重复关系）验证 DISTINCT 用户失效、auth_version +1、Outbox tenant_id=NULL。
- TENANT：只使当前 tenant 成员失效，其他 tenant 的关联用户不变。
- GLOBAL 相同授权属性重复保存验证 no-op。
- Outbox INSERT 约束失败验证 role 属性、成员 auth_version、Outbox 同事务回滚。
- 使用真实 RoleServiceImpl / R2DBC Repository / AuthVersionOutboxProducer / 响应式事务管理器。
- 最新 SHA Run `48924875527` pending，尚无 Jobs 结果；旧 head Run `48924794586` 三 Job QUEUED，不可继承。PR Draft / OPEN / 未合并；Local Runner NOT_RUN。
- Issue #1559 最新评论：`7643354160`。

### 并行验收队列
- PR #1662 最新 head `07b993f43c9bed1a019f4d25067e086ac809488e`，Run `48924425515` PostgreSQL/Unit/Alert 三 Job QUEUED。
- PR #1661 head `9aa9058d194cecd56b61a222863c2be53a4fda00`，Run `48924087002` 三 Job QUEUED。
- PR #1660 head `5d33b8f769f22409657e0cc3de2e0635002bdd81`，当前无可确认的最新 SHA Jobs 结果。
- 均保持 Draft；Local Runner NOT_RUN。


## 2026-12-12 11:26 +08:00：主干合入与第七轮验收复核

### 主干变化
- Backend main 当前 SHA：`29240967bebb21cb778fd7d801e6a6f703034b7a`。
- PR #1660 已由 GitHub 标记 CLOSED / merged=true，merge commit：`e2b886d804406bad65d8db23fc03d797b77d43de`；main 的提交为 `29240967bebb21cb778fd7d801e6a6f703034b7a`（merge commit message：test(rbac): role menu and member replacement Outbox acceptance (#1660)）。
- #1660 的角色菜单替换与角色成员替换真实 PostgreSQL + Outbox/no-op/失败回滚测试现已进入 main。此为主干已合入事实，不代表该新 main SHA 的 Hosted CI 已完成。

### 当前验收刷新
- PR #1663 head：`e93bc6597759961cc338df7d66fd6f350e56c6e9`，base SHA 仍为 `e6d43d05bb28fef6372a4fc0dec38c1d52e63d3b`，相对最新 main 已落后；保持 Draft，不 rebase/force-push。
- Run `48924875527` 对应 #1663 精确 head，workflow status pending，Jobs API 当前返回空数组（尚未分配 Jobs），不是 QUEUED Job，更不是 PASS。
- #1662 Run `48924425515`：PostgreSQL、Unit、Alert 三 Job 仍 queued。
- #1661 Run `48924087002`：PostgreSQL、Unit、Alert 三 Job 仍 queued。
- #1660 已合入，旧 PR run 不再作为 main 当前 SHA 的验收证据。
- Local Runner：NOT_RUN；本轮没有本地执行记录。

### 接下来
1. 以 main `29240967...` 新建分支，优先补 AdminService 用户授权写路径的真实 Outbox DB 原子提交/回滚覆盖；现有 #1662 仅验证真实 AdminService + PG 与 mock Producer 调用契约，不得夸大为真实 Outbox SQL 验收。
2. 对 #1663 的 GLOBAL/TENANT 角色属性测试进行静态审查，重点确认 GLOBAL 用户去重、tenant_id NULL、TENANT 成员过滤和失败注入 fixture；待 CI 对精确 SHA 真正启动后再记结果。
3. 单独推进 Outbox Worker → Redis → Gateway JWT → BFF Session 端到端撤权链；数据库 Outbox 测试不能替代运行时链路验收。
4. 继续跟踪 AI Studio #1661 的取消/claim 竞态测试，但不为测试绿灯改变已确认的生产取消语义。


## 2026-12-12 11:30 +08:00：GLOBAL/TENANT 验收迁移到最新主干

- 新建 Draft PR #1664：`https://github.com/jake1012wj/onevue-webflux/pull/1664`。
- 分支：`test/rbac-global-tenant-authz-outbox-mainline-20261212`。
- Base SHA：`29240967bebb21cb778fd7d801e6a6f703034b7a`（当前 main）。
- Head SHA：`52dd676b78d4ae05ef1e863898a51e2526e0a38a`。
- 仅修改 `RoleServiceAuthVersionOutboxPostgresIT.java`，新增 4 项 PostgreSQL 集成测试：
  1. GLOBAL 角色成员跨租户失效、重复成员去重、Outbox tenant_id 为 NULL；
  2. GLOBAL 授权属性重复保存 no-op；
  3. TENANT 角色只失效当前租户成员；
  4. TENANT 与 GLOBAL Outbox 失败时角色属性、相关用户 auth_version、Outbox 一起回滚。
- 失败注入约束扩展覆盖 `role:63` 与 `role:64`。
- 本次将 #1663 的测试改动基于当前 main 重新建立，未 rebase、force-push 或关闭 #1663。
- PR #1664 初始状态 OPEN / Draft / mergeable=true / merged=false；创建时 GitHub 尚未为 head SHA 返回 workflow run（Runs API 空数组）。Hosted CI：NOT_STARTED/NOT_VERIFIED；Local Runner：NOT_RUN。没有 PASS 结论。
- 测试仅覆盖服务/数据库事务，不代表 Worker→Redis→Gateway JWT→BFF Session 的运行时撤权端到端链路已验收。


## 2026-12-12 11:36 +08:00：#1664 失败注入静态复核修正

- 对 #1664 初始提交 `52dd676b78d4ae05ef1e863898a51e2526e0a38a` 做逐段静态审查时发现：临时 Outbox 表的 `ck_test_outbox_failure` 原约束只覆盖 role:52/54/56/58，未覆盖新增 role:63/64。新增的 TENANT/GLOBAL 失败回滚测试因此无法触发预期约束错误。
- 已在同一 PR 分支补齐约束：`role:63`、`role:64`。
- 修正提交 SHA：`47ef209630abd106199534bf7c28fc86b63f3d34`。
- PR #1664 仍 OPEN / Draft / mergeable=true / 未合并。
- 初始 SHA 的 Run `48925377984` 为 QUEUED；该结果不能用于修正后 SHA。修正后 SHA 的 PR workflow Runs API 当前为空，尚无 CI 证据。
- Local Runner：NOT_RUN。修正后新增用例仍需 PostgreSQL CI 实际执行验证。
- 此次为测试夹具修复，不涉及生产代码或授权语义变更。


## 2026-12-12 11:40 +08:00：#1664 修正后 SHA 已创建独立 CI Run

- 修正提交：`47ef209630abd106199534bf7c28fc86b63f3d34`。
- 对应 Hosted CI Run：`48925573412`（backend-ci，run_number 9912），当前 `PENDING`；Jobs API 暂无已分配 Job。
- 旧 SHA `52dd676...` 的 Run `48925377984` 三个 Job 仍为 QUEUED；不得继承为修正后 SHA 的验收。
- PR #1664：OPEN / Draft / 未合并；base main `29240967bebb21cb778fd7d801e6a6f703034b7a`。
- Local Runner：NOT_RUN。
- 本轮静态复核 Worker → Redis → BFF session 的现有覆盖：`AuthVersionOutboxWorkerRedisPostgresIT` 使用真实 PostgreSQL、Redis Lua ProjectionStore、RedisAuthSessionStore，覆盖 ACK 故障重试收敛、ACK 已提交但响应丢失、auth version 投影、session key/user index 删除及 WebSocket tombstone；`AuthVersionFilterSignedJwtRedisIT` 覆盖真实签名 JWT 的旧版本拒绝、新版本放行和 Redis 不可用 fail-closed；`RedisAuthSessionStoreIT` 覆盖双实例、并发撤销、Redis 故障和恢复重试。
- 边界：以上是分层集成覆盖，不等同于跨服务部署拓扑下的单条端到端系统测试；该端到端证据仍待补齐。


## 2026-12-12 11:52 +08:00：新增 #1665，AdminService 接入真实 Outbox PostgreSQL 验收

- 新 PR：`https://github.com/jake1012wj/onevue-webflux/pull/1665`，OPEN / Draft / 未合并。
- 当前 head SHA：`ab3bd5370d5d14ec6d5402983554669306789aba`；base SHA：`29240967bebb21cb778fd7d801e6a6f703034b7a`。
- 新增 `AdminServiceRealOutboxAtomicPostgresIT`，复用 AdminService 测试配置，但通过 `@Primary` 注入真实 `AuthVersionOutboxProducer`，其 DatabaseClient 与 AdminService 使用同一个 app ConnectionFactory / transactionManager。
- 成功用例验证真实 USER_DATA_SCOPE 替换、auth_version 从 41 到 42、真实 Outbox PENDING 事件写入，以及规范化 no-op 不重复递增/发事件。
- 故障用例通过 PostgreSQL Outbox BEFORE INSERT trigger，在数据范围替换完成且 Producer 已开始写版本/事件后注入异常；断言原数据范围恢复、auth_version 保持 41、无 Outbox 事件。
- 仅新增测试文件；未修改生产代码。
- PR 创建后 head 的 Hosted workflow Runs API 当前为空；CI 仍 `NOT_STARTED / NOT_VERIFIED`，Local Runner `NOT_RUN`。不得将 PR 创建或静态审查记作测试通过。
- 该测试补足 #1662 的边界：#1662 仍使用 Mockito Outbox Producer，仅验证服务调用契约；#1665 直接验证真实 PostgreSQL Outbox 持久化及同事务失败回滚。


## 2026-12-12 12:05 +08:00：#1665 扩展为 AdminService 两类真实 Outbox 事务验收

- PR：`https://github.com/jake1012wj/onevue-webflux/pull/1665`，OPEN / Draft / 未合并。
- 当前 head SHA：`9b45a268d84e0706d24911054ee4edffd61b7bf3`；base SHA：`29240967bebb21cb778fd7d801e6a6f703034b7a`。
- 真实 Producer 与 AdminService 共享 `appDatabaseClient` 对应的 `transactionManager`，测试上下文仍复用原有 AdminService 组件装配。
- 四条 PostgreSQL 集成验收：
  1. USER_DATA_SCOPE 成功提交：数据范围、auth_version 递增、PENDING Outbox 事件一致。
  2. USER_DATA_SCOPE 规范化 no-op：不递增版本、不重复发事件。
  3. USER_ROLE_ASSIGNMENT 成功提交及 no-op：角色关联、auth_version、Outbox 一致，重复分配无重复事件。
  4. 两种授权写路径分别注入 Outbox INSERT 故障，验证数据范围/角色关联、auth_version 和 Outbox 同事务回滚。
- Outbox 故障由测试专用 PostgreSQL BEFORE INSERT trigger 注入；夹具清理成员关系、角色关联、范围、Outbox、用户、角色、租户和 trigger/function。
- 仅新增测试代码，未改生产授权语义。
- 最新 head 对应 Hosted CI Run `48927140767` 状态 PENDING，Job 尚未分配；Local Runner NOT_RUN。静态审查和 PR 创建均不算 PASS。


## 2026-12-12 12:18 +08:00：#1666 在最新 main 重建真实 Outbox 集成验收

- 新 PR：`https://github.com/jake1012wj/onevue-webflux/pull/1666`，OPEN / Draft / 未合并 / mergeable=true。
- Head SHA：`95eed55127435c9bf57a584c07dde71614a619f6`。
- Base SHA：`6dd8ef0033d2c4ffcc54a93603e826910caade79`，即当前 main（已包含 #1662 的 Mock Producer 服务调用契约测试）。
- 为避免继续依赖旧 base 的 #1665 分支，本轮从最新 main 新建独立分支，并重建同一真实 Producer 集成验收；未 rebase 或改写旧 PR。
- 唯一新增文件：`onevue-system/src/test/java/com/onevue/system/admin/service/impl/AdminServiceRealOutboxAtomicPostgresIT.java`，349 行新增。
- 四条路径：USER_DATA_SCOPE 成功/no-op/失败回滚；USER_ROLE_ASSIGNMENT 成功/no-op/失败回滚。真实 Producer 与 AdminService 共用 app DatabaseClient 和 transactionManager；PostgreSQL trigger 在 Outbox INSERT 阶段注入失败。
- 角色夹具显式提供 `scope_type/is_protected/data_scope/biz_scope/field_permissions/sort/status/is_deleted`，与现有 PostgreSQL 角色集成测试字段契约一致。
- PR Run：`48927501645`，已分配 PostgreSQL integration、Unit tests、Alert adapter security smoke 三个 Job，当前均 QUEUED；尚无测试执行结论。
- Local Runner：NOT_RUN。禁止将 QUEUED 记为 PASS。
- 仅测试代码，无生产授权逻辑修改。


## 2026-12-12 12:35 +08:00：主干验收刷新与下一阶段覆盖边界

- Backend main 最新 SHA：`08ab9d910f0dcabe59615fa3651e7ffe5c4b017e`。
- #1662、#1663 已关闭并合入 main。当前主干已包含 AdminService 写路径契约验收，以及 GLOBAL/TENANT 角色授权属性的 Outbox 成功、no-op 和故障回滚测试。
- 复核 `RoleServiceAuthVersionOutboxPostgresIT`（当前文件 SHA `d0f1743f3c7f88429424e5d8d9749c7adf6495fa`）：已覆盖 ROLE_DATA_SCOPE、ROLE_MENU/ROLE_PERMISSION、ROLE_MEMBERSHIP 的真实 PostgreSQL Outbox 提交、no-op 与失败回滚；不应重复增加相同覆盖。
- #1666 仍 OPEN / Draft / 未合并，Head `95eed55127435c9bf57a584c07dde71614a619f6`，Base `6dd8ef0033d2c4ffcc54a93603e826910caade79`。main 比其基线前进 6 个提交；未 rebase、合并或关闭。Hosted Run `48927501645` 仍 QUEUED，三个 Job 均未开始；Local Runner NOT_RUN。
- Runtime 撤权分层验收复核：Worker IT 使用真实 PostgreSQL + Redis，覆盖投影/会话撤销后 ACK 失败重试收敛、ACK 已提交但响应丢失不降级；Gateway IT 使用签名 JWT + Redis，覆盖过期版本拒绝、当前版本放行、受保护 OAuth/BFF 路径和 Redis 故障 fail-closed。仍未证明一个跨服务部署拓扑下的完整 PostgreSQL→Worker→Redis→Gateway JWT/BFF Session 单链路 E2E。
- Provider Migration Issue #1655 最新复核 main `08ab9d910f0dcabe59615fa3651e7ffe5c4b017e`、源码 SHA `9299de56749a98f70c90f3786c5acd2f8f026995`：生产 `migrate()` 仍执行 `.all().collectList().flatMap(this::migrateSnapshot)`；Keyset 分页、`writePage`、`commitPage` helper 未串接到生产入口。已向 #1655 添加评论 `7643917115`，明确生产路径缺口和设计顺序。
- RBAC Issue #1559 评论 `7643917723` 已记录最新 main、合入覆盖边界、#1666 CI 等待状态及后续跨服务 E2E 方向。


## 2026-12-12 13:02 +08:00：跨服务撤权验收的模块依赖边界

- 复核 `onevue-gateway/pom.xml`：Gateway 不依赖 `onevue-auth`，当前模块依赖方向不允许把 Auth Worker 测试类直接搬入 Gateway IT；不得为了拼接测试而引入循环依赖或改变生产模块依赖。
- 已有 auth 层真实 PostgreSQL + Redis Worker IT 覆盖 Outbox 投影、BFF Session/index/tombstone 撤销、ACK 失败重试及响应丢失收敛。
- 已有 gateway 层真实签名 JWT + Redis Filter IT 覆盖旧版本 JWT 拒绝、当前版本通过、OAuth/BFF 受保护路由和 Redis fail-closed。
- 两段测试仍不是一个完整部署拓扑的端到端 PASS。建议独立 integration-test/部署级编排：启动 PG/Redis，写 Outbox，运行 Auth Worker，核对 Redis 投影与会话撤销，再通过 Gateway HTTP 入口发送旧/新签名 JWT 并验证下游调用次数。状态保持 NOT_IMPLEMENTED/NOT_VERIFIED，直到精确 SHA 的实际执行证据完成。
- RBAC Issue #1559 补充评论：`7643972672`。
- PR #1666 Run `48927501645` 截至本轮仍 QUEUED（三个 Job 均未开始）；Local Runner NOT_RUN。


## 2026-12-12 13:14 +08:00：AdminService 并发角色替换真实 Outbox 验收扩展

- PR #1666 最新 head：`8368d13cfc6feda502b164d6a46a9a12c0dd62b0`，在原真实 Producer PostgreSQL IT 上增加并发场景。
- 新增 `concurrentIdenticalRoleAssignmentsCommitOnlyOneOutboxEvent`：两个独立 Reactor 订阅同时调用 `AdminService.assignRoles`，目标为同一用户、同一角色集合；断言最终只有一条目标角色关联、auth_version 仅从 41 增至 42、Outbox 仅有一条 USER_ROLE_ASSIGNMENT/PENDING 事件。
- 场景验证生产实现中的用户行 `SELECT ... FOR UPDATE` 与事务内当前角色集合比较共同保证并发相同请求幂等；仅测试代码，无生产授权逻辑变更。
- 原四条 USER_DATA_SCOPE / USER_ROLE_ASSIGNMENT 成功、no-op、Outbox 失败回滚路径保留。
- 新 Hosted Run `48928519439` 当前 PENDING、尚无 Job；旧 Run `48927501645` 仍 QUEUED；Local Runner NOT_RUN。未声称测试通过。
- RBAC Issue #1559 评论：`7644004592`。


## 2026-12-12 13:22 +08:00：主干再次推进后的 PR 基线状态

- Backend main 最新 SHA：`593a7291fe8a57e5b23e6cb1d4af5171c0bd81d7`，提交为 #1664 GLOBAL/TENANT 角色授权 Outbox 验收。
- PR #1666 最新 head：`8368d13cfc6feda502b164d6a46a9a12c0dd62b0`，原 base：`6dd8ef0033d2c4ffcc54a93603e826910caade79`。与当前 main 比较为 diverged：main ahead 11，PR ahead 2。
- #1666 仍 OPEN / Draft / 未合并；Hosted Run `48928519439` PENDING 且尚无 Job，旧 Run `48927501645` QUEUED；Local Runner NOT_RUN。
- 未 rebase、未关闭、未合并该 PR。后续若需要最新 main 版本，先评估重复覆盖和分支策略，使用独立新分支，不改写现有验收证据。
- RBAC Issue #1559 补充评论：`7644021785`。


## 2026-12-12 13:40 +08:00：跨模块撤权 E2E 的测试聚合模块方案

- 当前 main 已存在 `onevue-test-support`，其能力是安全校验 PostgreSQL 测试库、构建 R2DBC 连接、fixture namespace 与显式清理；不承载 Redis 或业务服务。
- Gateway 生产模块不依赖 Auth；不得将 Auth Worker 代码搬入 Gateway 或改变生产模块依赖方向。
- 建议新建测试专用聚合模块（暂定 `onevue-security-integration-tests`），仅在该模块测试依赖中同时引用 `onevue-auth`、`onevue-gateway` 和 `onevue-test-support`。生产依赖图不变，也不形成模块循环依赖。
- 测试拓扑：真实 PostgreSQL Outbox → AuthVersionOutboxRepository/Worker → Redis Projection + RedisAuthSessionStore → 真实签名 JWT → Gateway AuthVersionFilter/WebFlux 入口；断言旧 JWT 拒绝且下游 0 次、新 JWT 放行且下游 1 次。
- 故障矩阵：Redis 不可用 fail-closed、Outbox ACK 提交后响应丢失、Worker 重试幂等、重复事件与并发处理。
- 当前仅完成方案与模块边界核实，聚合模块尚未实现（NOT_IMPLEMENTED），跨服务 E2E 未执行（NOT_RUN）。RBAC Issue #1559 评论：`7644055427`。
- PR #1666 最新 Run `48928519439` 仍 PENDING、无 Job；Local Runner NOT_RUN。不得标记 PASS。


## 2026-12-12 13:48 +08:00：GitHub Actions 调度状态复核

- 当前 main SHA `593a7291fe8a57e5b23e6cb1d4af5171c0bd81d7` 的 Push Run `48928475585` 为 PENDING。
- PR #1666 head `8368d13cfc6feda502b164d6a46a9a12c0dd62b0` 的 Run `48928519439` 为 PENDING，Jobs 列表为空；旧 Run `48927501645` 为 QUEUED。
- 同期 RBAC 验收分支 Run `48927140767` 为 PENDING；此前 main Runs `48927710399`、`48926970075` 为 CANCELLED。
- 多条不同分支均未分配 Job，当前证据更符合 Runner/Actions 调度阻塞，不能推断为测试失败，也不能推断为测试通过。
- 本轮避免重复触发 Actions；Local Runner 仍 NOT_RUN。RBAC Issue #1559 已记录：`7644065321`。
- 验收下一步应恢复可执行 Runner 后，对准确 SHA 执行已有 PostgreSQL + Redis IT；记录命令、退出码、测试数、日志路径。不要用重复排队替代验收。


## 2026-12-12 14:20 +08:00：跨模块认证撤权 E2E 测试模块已提交

- 新建 Backend Draft PR #1667：`https://github.com/jake1012wj/onevue-webflux/pull/1667`。
- 分支：`test/rbac-cross-module-auth-revocation-e2e-20261212`；head SHA：`159644b470579dba097750a4d1a745aacb09101f`。
- 新增独立 `onevue-security-integration-tests` 模块，仅以 test scope 引用 Auth、Gateway 和 test-support，不改变生产模块依赖方向。
- 新增 `AuthVersionRevocationCrossModuleIT`，同一测试中串联真实 PostgreSQL Outbox Repository/Worker、Redis authVersion 投影、Redis BFF Session 撤销、签名 JWT/Nimbus 验签与 Gateway AuthVersionFilter。
- 验收断言：Outbox DELIVERED；Redis 版本推进；Session/index 删除与 tombstone；旧 JWT 被拒绝且下游 0 次；新版本 JWT 放行且下游 1 次。
- Gateway Spring Boot repackage 仅在 integration profile 跳过，默认生产打包保持不变。
- README 给出命令 `mvn -Pintegration -pl onevue-security-integration-tests -am verify` 和仓库级全部环境变量要求；测试环境 helper 拒绝非 `onevue_it*` 数据库、隐式 Redis 目标。
- 当前 main/base SHA：`c276d3085c4219528fc0d3f1f9682ad443fc6630`；分支与 main diverged（ahead 8 / behind 7），未 rebase。
- Hosted Run `48929598123` 为 QUEUED，3 个 Job 均 QUEUED；Local Maven Runner NOT_RUN。测试尚无执行结论，不得标记 PASS。
- RBAC Issue #1559 评论：`7644194945`。


## 2026-12-12 14:24 +08:00：PR #1667 跨模块撤权测试的静态复核修正

- PR #1667：`https://github.com/jake1012wj/onevue-webflux/pull/1667`。
- 最新 head SHA：`284d2b0158143b73391eb33319a5fe498b09ec20`；当前 main SHA：`fb95ae28198c68158a79cec3fa057219847d2e8c`。
- 静态复核发现聚合测试模块不能引用 Auth 模块的 test-source helper；已改为复用 `onevue-test-support` 主代码中的 `PostgresIntegrationTestEnvironment`，提交修正。
- README 明确隔离测试数据库必须预先应用 V290/V291 Flyway migration；测试不自动迁移、不重置数据库。
- Worker `runOnce()` 会认领队列事件；测试现将 batchSize 限制为 1，并在执行前断言不存在其它可认领的 PENDING/RETRY/过期 CLAIMED 事件，避免消费其它测试事件。
- Gateway repackage 仅在 integration profile 跳过；生产默认打包行为不变。
- 当前 PR base 仍为 `c276d3085c4219528fc0d3f1f9682ad443fc6630`；与最新 main diverged（ahead 13 / behind 11），未 rebase。
- 最新 Hosted Run `48930550007` 对应当前 SHA，状态 PENDING、Jobs 列表为空；Local Maven Runner NOT_RUN。旧 SHA Run 的取消结果不继承；无测试 PASS 证据。
- RBAC Issue #1559 评论：`7644356419`。


## 2026-12-12 14:28 +08:00：RBAC 主干合入与双向竞态覆盖边界刷新

- PR #1666 已于 `2026-12-12T04:18:27Z` 合并；merge commit：`ed1fa98379b3c7f96a12b00c52a02e4daa4850ca`。
- 当前 Backend main SHA：`fb95ae28198c68158a79cec3fa057219847d2e8c`。
- main 上已有 `RolePermissionMembershipRacePostgresIT.java`，blob SHA：`3f0f10b298bd0cbf594ae82f2db23b673b765e6b`，包含两个真实 PostgreSQL 双向竞态：
  1. 成员替换先持有角色行锁，权限替换等待并捕获提交后的成员快照。
  2. 权限替换先持有角色行锁，成员替换等待并保持权限快照。
- 两个用例使用真实 RoleServiceImpl、真实 RoleRepositoty、真实 AuthVersionOutboxProducer/Outbox 表，并通过 pg_stat_activity 的 Lock 等待状态证明事务确实竞争同一角色行锁。
- 不再重复开发相同 ROLE_PERMISSION / ROLE_MEMBERSHIP 双向竞态测试。下一阶段优先跨模块 Worker→Redis→Gateway 撤权闭环、失败回滚组合和租户边界。
- PR #1667 仍 OPEN / Draft / 未合并；head `284d2b0158143b73391eb33319a5fe498b09ec20`，原 base `c276d3085c4219528fc0d3f1f9682ad443fc6630`，当前 main 已前进到 `fb95ae28198c68158a79cec3fa057219847d2e8c`；compare ahead 13 / behind 11。未 rebase。
- Run `48930550007` 对应 PR #1667 最新 head，状态 PENDING、Jobs 列表为空；Local Maven Runner NOT_RUN。无测试 PASS 证据。
- RBAC Issue #1559 评论：`7644406289`。


## 2026-12-12 14:36 +08:00：跨模块撤权 E2E PR 合并但尚未验收

- PR #1667 已于 `2026-12-12T04:32:32Z` 合并；merge commit：`2ad00430c036c77ea585b826b9b0228d42ebd57f`。
- 合并内容包括 `onevue-security-integration-tests` 聚合模块、真实 Worker→Redis BFF Session 撤销→Gateway JWT Filter 链路测试、Gateway integration profile repackage 配置和隔离环境说明。
- 当前 main 在合并后继续推进至 `71f801715acff57975372a0e0cea4715ba2f2e9b`。
- 对应 Hosted Run `48930550007` 仍 PENDING、Jobs 列表为空；Local Maven Runner NOT_RUN。故 E2E 验收保持 NOT_VERIFIED；合并不等于测试 PASS。
- 合并后复核发现 README 的迁移前置条件段落包含字面量 `\\n\\n`，已从当前 main 建立文档修复 Draft PR #1668：`https://github.com/jake1012wj/onevue-webflux/pull/1668`，head `95e944d9f28de5da9b33408037cfecb734786c69`。
- RBAC Issue #1559 评论：`7644538034`。


## 2026-12-12 12:42 +08:00：最新主干与调度状态纠正

- Backend main 当前 SHA：`71f801715acff57975372a0e0cea4715ba2f2e9b`。
- PR #1667 已合并（merge commit `2ad00430c036c77ea585b826b9b0228d42ebd57f`），但其 Hosted Run `48930550007` 仍 PENDING、Jobs 为空；Local Maven Runner NOT_RUN。跨模块撤权 E2E 保持 NOT_VERIFIED。
- PR #1668 仍 OPEN / Draft，head `95e944d9f28de5da9b33408037cfecb734786c69`。Run `48931635384` 已创建 3 个 Job（Alert adapter security smoke、PostgreSQL integration tests、Unit tests），但全部 QUEUED，尚无 steps/日志/测试结果。
- Backend main push Run `48931298415` 为 PENDING，Jobs 为空。
- 主干已有的双向角色成员/权限 PostgreSQL 锁竞争覆盖不重复新增；下一层重点仍是 Worker→Redis→BFF Session→Gateway JWT 真实执行、失败重试、Redis fail-closed 与租户语义。
- RBAC Issue #1559 最新状态评论：`7644641028`。Ops Runner 调度问题同步评论：`7644641470`。
- 本轮没有运行 Local Maven Runner；所有未启动/未执行测试仍为 NOT_RUN / NOT_VERIFIED，不得标记 PASS。


## 2026-12-12 继续验收：Backend Runner 状态仍未执行

- Backend main SHA `71f801715acff57975372a0e0cea4715ba2f2e9b` 的 push Run `48931298415`：PENDING，Jobs 为空。
- PR #1668 head `95e944d9f28de5da9b33408037cfecb734786c69` 的 Run `48931635384`：Alert adapter security smoke、PostgreSQL integration tests、Unit tests 三个 Job 全部 QUEUED。
- PR #1667 跨模块撤权 Run `48930550007`：Jobs 为空；Local Maven Runner 未执行。
- 所以 Outbox→Worker→Redis→BFF Session→Gateway JWT 端到端撤权仍 NOT_VERIFIED。既有角色成员/角色权限双向 PostgreSQL 锁竞争测试保持为已覆盖边界，不再重复实现。
- RBAC Issue #1559 最新评论 `7644694074`；Ops Issue #132 最新评论 `7644694503`。


## 2026-12-12 13:00 +08:00：按钮父级服务端约束进入 PR #1669

- Backend PR #1669：https://github.com/jake1012wj/onevue-webflux/pull/1669
- 分支：`feat/rbac-resource-tree-permission-governance-20261212`
- head SHA：`eec0f2c55b9376aa09c5acf16cb85871d63bca8f`
- 修改 `OnevueMenuServiceImpl.validateParent`：type=3 BUTTON 必须指定非根 parentId，父节点必须是可见的 type=2 MENU；BUTTON 不能作为任何新资源的父节点。
- 增加 4 个服务测试：根 BUTTON 拒绝、DIR 父节点拒绝、MENU 父节点允许、BUTTON 父节点拒绝。
- `AuthorizationPermissionResource` 增加 status 显式字段，序列化测试验证状态字段可用且敏感租户/审计字段仍不泄漏。
- CI Run `48933728666` 三 Job 全部 QUEUED；本地 Maven Runner NOT_RUN。不得将 PR 创建视为测试通过。


## 2026-12-12 13:02 +08:00：#1559 assignRolePermissions 生产链路重新审计（纠正过期结论）

当前 Backend main `14984353d2c73fce78792cce05f00ae087765a49` 已存在以下生产实现：
- `AdminServiceImpl.assignRolePermissions` 调用 `RoleService.assignPermissionsAndReportChange`。
- `RoleServiceImpl.assignPermissionsAndReportChange` 在角色行锁和 `@Transactional(transactionManager = "transactionManager")` 内替换角色权限，读取角色成员快照，并调用 `recordRoleAuthorizationMemberChanges(..., "ROLE_PERMISSION", affectedUserIds)`。
- `AuthVersionOutboxProducer.recordUserChanges` 在同一响应式事务中递增 DB 权威 `onevue_user.auth_version` 并插入 Outbox 事件。
- `RoleServiceAuthVersionOutboxPostgresIT` 已有真实 PostgreSQL 覆盖：`rolePermissionChangeCommitsWithAuthVersionAndOutboxInOneTransaction`、`outboxInsertFailureRollsBackRolePermissionAndAuthVersionTogether)，以及角色 dataScope、menu、成员替换、no-op 和失败回滚。
- AdminService 在事务提交后仍调用即时 `sessionRevoker.revokeAll`；该同步调用不是持久化 Outbox 的替代。需要专门验证其失败时 API 返回语义以及 Worker 最终收敛。

因此 #1559 旧描述“assignRolePermissions 缺 Outbox、非原子”已经过期；已通过评论 `7644962008` 纠正。后续验收应聚焦实际执行 PostgreSQL IT、跨模块 Worker→Redis→BFF→Gateway、普通 Bearer JWT 失效、租户过度撤权语义及即时 revoke 失败语义。

本轮为静态源码和测试用例审阅，未执行 PostgreSQL IT / Maven Runner；状态 NOT_RUN / NOT_VERIFIED。


## 2026-12-12：Backend PR #1669 PostgreSQL coverage gate 缺项已定位并修复声明

- Run #9933 / `48933728666`，PostgreSQL Job `150501957446` 在测试执行前 strict gate 失败。
- 命令：`python3 scripts/acceptance/check_postgres_suite_coverage.py --strict`
- 输出：Java 测试类 523；PostgreSQL 测试类 35；CI 显式声明 61；唯一缺项 `AdminServiceRealOutboxAtomicPostgresIT`。
- 测试源码实际存在：`onevue-system/src/test/java/com/onevue/system/admin/service/impl/AdminServiceRealOutboxAtomicPostgresIT.java`。
- 已在 PR #1669 的 `.github/workflows/backend-ci.yml` 添加单独执行 suite：`-pl onevue-system -am -Dtest=AdminServiceRealOutboxAtomicPostgresIT`。
- 修复提交：`0b90f961e44e3b620153804dd7c6bbfdc1f6d1c6`。
- 新 Run 尚未获得执行结果；旧 Run 为 coverage gate failure，不是 PostgreSQL IT 测试失败。Maven/PostgreSQL suite 仍 NOT_VERIFIED。
- Backend Issue #1464 评论 `7645301803`。


## 2026-12-12：菜单树更新路径加固——禁止非叶子 MENU 转为 BUTTON

静态复核 PR #1669 发现原校验覆盖创建 BUTTON、BUTTON 的父级类型和禁止 BUTTON 作为父级，但更新既有 MENU 的 type=3 时未检查该 MENU 是否已有子节点，可能遗留 BUTTON 下的历史子树。

已在 `OnevueMenuServiceImpl.update` 补充检查：
- 仍处于 `@Transactional(transactionManager = "transactionManager")` 与 `acquireMenuTreeWriteLock()` 串行化保护内。
- 更新后的类型为 BUTTON 时，通过 `findListByParentId(existing.getId(), tenantId).hasElements()` 检查可见子节点。
- 有子节点则拒绝 `MENU-BUTTON-CANNOT-HAVE-CHILDREN`；无子节点才允许保存。
- 新增 `rejectsConvertingMenuWithChildrenIntoButton` 回归测试，覆盖现有菜单、同租户父级及已有按钮子节点。

实现提交：`3c63cfffd976b3d49643be745b3b7ae5156b0ab1`。
测试提交：`a77a08175760e1f9812d23879c18669766f7a444`。
最新 Backend Run #9936 / `48936173181` 为 PENDING，Jobs 尚未分配；本地 Maven 未执行，测试状态 NOT_RUN。
Backend Issue #1464 评论：`7645390074`。


## 2026-12-12：菜单→按钮回归测试 mock 补齐与最新 Run

- 测试 `rejectsConvertingMenuWithChildrenIntoButton` 显式 stub `wouldCreateCycle(90L, 101L, 7L) -> Mono.just(false)`，避免 Mockito 未 stub 的响应式方法返回 null。
- 最新测试提交：`4b6b16e71c8ab38fd032d9814456a5c01cfe88b6`。
- 对应 Backend Run #9937 / `48936389232`：PENDING，尚无 Jobs；NOT_VERIFIED。
- Backend Issue #1464 最新评论：`7645410948`；Ops Issue #132：`7645410504`。


## 2026-12-12：菜单→按钮回归测试租户夹具修正

复核测试执行路径时发现，新增测试的 `menu(Long,...)` helper 默认 scopeType=GLOBAL；仅设置 tenantId 不足以满足 `canAccess` 对 GLOBAL 菜单要求 tenantId=null 的约束。因此测试会在进入待测转换分支前被拒绝。

已将 existing MENU、parent MENU、child BUTTON 三个 fixture 显式设为 `scopeType=TENANT`，保留 tenantId=7L 和 `wouldCreateCycle(90L, 101L, 7L) -> Mono.just(false)` stub。

修正提交：`c8d64678759d82ae86fad65c9cca5f9b1b3b1abf`。
Backend PR #1669 已重新打开，仍 Draft / 未合并；最新 Run #9940 / `48936656631` PENDING，尚无 Jobs，测试 NOT_VERIFIED。
Backend Issue #1464 评论：`7645455166`；Ops Issue #132 评论：`7645455613`。


## 2026-12-12：Admin #450 合并后确认资源目录 DTO 兼容

Admin PR #450 merge commit `f9c8fae911a5eb3ed67e0007ee732fbbdf0d22a5`。对照 Backend main 静态核验：
- `AuthorizationResourceCatalogController` 已提供 `GET /system/authorization/resource-tree`。
- `AuthorizationPermissionResource` 已包含 `status` 字段。
- `AuthorizationResourceTreeService.loadCatalog()` 返回未关联权限兼容目录，并通过 DTO from 映射 status。
因此 Admin 资源目录读路径不依赖 Backend #1669 的未合并写入约束；后者继续独立验收 BUTTON 树写入安全。
Admin Issue #386：`7645487022`；Ops Issue #132：`7645487639`。


## 2026-12-12：菜单资源类型白名单

继续审查菜单树写入路径发现 create/update 原先只对 BUTTON=3 做特殊约束，没有拒绝未知 type（例如 4），可能让非法资源类型进入授权树，造成服务端与前端对节点语义的分歧。

修复：`OnevueMenuServiceImpl` 创建后对最终类型、更新后对最终类型统一执行 `isSupportedMenuType` 校验，仅允许 1=目录、2=菜单、3=按钮；否则返回 `MENU-TYPE-INVALID`。新增 create/update 两个回归测试。

实现提交：`196a68b0a36977a67408e6aed94f4af5cd79b8b5`。
测试提交：`9b00df0d513baa51ecc4294294db3894ffac13b5`。
最新 PR #1669 Run #9942 / `48937066314` PENDING，Jobs 0；本地 Maven NOT_RUN。
Backend Issue #1464 评论：`7645529092`；Ops Issue #132：`7645529452`。


## 2026-12-12：父节点作用域与类型约束

继续检查菜单树写入路径发现：GLOBAL 子节点此前可能挂到 TENANT 父节点下；历史未知类型父节点也可能继续承载普通菜单子节点。已调整 `validateParent`：GLOBAL 子节点仅允许挂 GLOBAL 父节点；父节点只允许目录(1)/菜单(2)，BUTTON(3) 和未知类型均不可作为父节点；BUTTON 仍必须直接挂 MENU(2)。新增 GLOBAL→TENANT 与未知类型父节点两条回归测试。

实现提交 `7db287ec72178f2131e8d71c8d96373cfb22d722`；测试提交 `d7cd56c0034860e61de83ab27524720da2a9f5e9`。PR #1669 Run #9944 / `48937304213` PENDING、Jobs 0；本地 Maven NOT_RUN、验收 NOT_VERIFIED。Backend Issue #1464 评论 `7645569626`；Ops Issue #132 评论 `7645570145`。
