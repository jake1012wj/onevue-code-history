# 撤权版本 Outbox A3 生产端源码审计（2026-12-09）

## 审计范围与证据基线

本轮从 `jake1012wj/onevue-webflux` 的 `main` 读取以下真实源码，作为 A3 事务生产端接入前的审计依据：

- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/impl/RoleServiceImpl.java`
- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/repository/RoleRepositoty.java`
- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/impl/UserServiceImpl.java`
- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/repository/UserRepository.java`
- `onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`
- `onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionOutboxRepository.java`

以上是源码阅读结果，不代表已执行测试。源码 SHA 见本次审计记录（后续应在实现 PR 中重新核验 main 基线）。

## 已确认的撤权相关写路径

### 1. 角色本体与授权策略变更

`RoleServiceImpl.save` 当前使用 reactive `@Transactional(transactionManager = "transactionManager")`，创建/更新角色并可修改：

- `status`（启停）
- `data_scope`
- `biz_scope`
- `field_permissions`
- `scope_type` / 保护属性

这些字段直接影响角色成员的授权决策。创建角色通常不会立即撤销现有成员，但角色更新、停用/范围收窄需要识别该角色当前成员并生成对应用户撤权版本事件。不能只递增操作管理员自己的版本。

### 2. 角色菜单授权

`RoleServiceImpl.assignMenus` 已有事务与角色行锁，采用先校验菜单可见性、再替换 `onevue_role_menu` 的流程。变更影响该角色所有成员的菜单权限，应在同一事务内为受影响用户写入 auth-version Outbox 事件。

### 3. 角色权限码授权

`RoleServiceImpl.assignPermissions` 已有事务与角色行锁，采用完整校验后替换 `onevue_role_permission`。权限码变更影响该角色所有成员，应生成受影响用户事件。自动补齐 AI Studio 模板权限的分支也属于同一授权变更，不应遗漏。

### 4. 用户状态、租户成员关系和资料更新

`AdminServiceImpl.createUser` 创建用户后串行执行成员关系、员工档案、资料与密码历史写入；当前源码片段未显示该方法声明 `@Transactional`。创建用户不一定需要旧 token 撤销，但其用户与成员关系的一致性边界需要单独核实。

`AdminServiceImpl.updateUser` 可更新用户状态、安全问题、租户成员角色和员工组织信息；停用用户前先调用 `sessionRevoker.revokeAll`。当前读取到的方法声明未见 `@Transactional`，且用户状态/成员角色更新没有在同一 SQL 事务里写入 auth-version Outbox。必须先核实类级/调用链事务代理与事务管理器，再设计原子写入，不能假定现有会话撤销等同于 JWT auth-version 递增。

`AdminServiceImpl.deleteUser` 会撤销会话、删除员工与租户成员关系；当用户不再属于任何租户时删除用户和密码历史。此路径需要定义多租户语义：删除单个租户成员关系是否只影响该租户上下文，彻底删除用户则影响该用户所有租户会话。当前源码片段未见方法级事务声明，需补充事务边界审计。

### 5. 用户认证版本现有能力

`UserRepository.bumpAuthVersion(id)` 当前只执行 `UPDATE onevue_user SET auth_version = auth_version + 1`，没有插入 Outbox 事件，因此不能作为完整的 A3 生产端使用。单独 bump 与 Outbox insert 分开执行会产生丢失事件或版本不一致窗口。

`AuthVersionOutboxRepository` 当前职责明确为认领、续租、状态持久化；类注释明确不负责生产事件。A3 应新增事务生产端（或扩展同一仓储职责边界），以一个 PostgreSQL 事务完成用户版本递增并返回新版本、插入带相同 user_id/auth_version/tenant_id/event_type 的 Outbox 事件。

## A3 接入设计约束

1. **同库同事务**：`UPDATE onevue_user ... RETURNING auth_version` 与 Outbox `INSERT` 必须处于同一 R2DBC 事务；任一失败整体回滚。
2. **用户级事件**：角色菜单/权限/数据范围变化时，先在事务内解析受影响角色成员（去重 user_id），再对每个用户递增版本并写事件；不能只对发起操作的管理员发事件。
3. **批量边界**：为大角色设置受控批量上限/分批事务策略，但不得出现“授权已提交、只写入部分撤权事件”的成功状态。超限应失败关闭或采用可靠的分片事务状态机。
4. **租户语义**：同一用户可属于多个租户。当前 Redis 投影键与 worker 事件模型必须明确是用户全局版本还是用户-租户版本；在 schema、JWT claim、查询与缓存键统一之前，不得擅自将 tenant_id 当成版本隔离维度。
5. **无变化不递增**：若替换后的菜单/权限/范围与原值相同，优先避免无意义版本递增；但需以数据库实际差异为准，不靠请求体猜测。
6. **删除/停用**：用户停用、删除租户成员、彻底删除用户的事件语义分别定义；事件写入必须先于数据行删除或使用事务内可稳定引用的身份标识。
7. **测试**：增加 PostgreSQL 真实事务测试，验证 Outbox insert 失败时 auth_version 回滚；角色授权变化对全部成员产生事件；跨租户用户去重与语义正确；事务回滚不留下事件；并发授权修改不丢失递增。
8. **现有 A2 Worker**：保持 worker 默认关闭、租约 fencing、Redis 单调投影；A3 不激活生产 worker。

## 当前结论与未完成项

- 已定位明确 A3 入口：`RoleServiceImpl.save/assignMenus/assignPermissions`、`AdminServiceImpl.updateUser/deleteUser`，以及用户租户成员关系写路径。
- 已确认 `UserRepository.bumpAuthVersion` 不是 Outbox 生产端。
- **尚未修改业务生产代码**；尚未确认所有间接调用、类级事务配置、用户角色关系增删入口、密码重置/安全凭据写入入口。
- 尚未执行编译、单测、PostgreSQL/Redis 集成测试；全部标记 `NOT_RUN`。
- 下一步先补齐调用链和 `onevue_user_role` 写入路径清单，再实现可复用的事务化 producer，并逐条接入；禁止在未证明事务原子性的情况下批量替换旧 `bumpAuthVersion`。

## 总体进度快照

- Admin PR #412：HEAD `c13239dc56b4cde11b56e4bfdcaac3b2b5b37749`；CI run `48229365304` Failure，Job logs/steps 不可读，根因 `NOT_VERIFIED`。
- Admin PR #411：HEAD `be15c101f651db6214edea458001fd1e39557d1a`；仍 Draft，滚动行为验收 `NOT_RUN`。
- Backend PR #1573：HEAD `b026c8aa34c88b259aca0b707c14b0c20891aee1`；CI run `48231207558` Pending，尚无可读取 Job。
- Code History PR #30：本文件将追加在该文档分支；保持 Draft。
- 未合并、未部署。


## 第二轮调用链补充（同日追加）

进一步读取完整方法体后，补充以下已确认入口：

- `RoleServiceImpl.assignDataDepts`：事务内替换角色自定义机构范围；影响角色成员的数据范围。
- `RoleServiceImpl.assignUsers`：事务内替换 `onevue_user_role` 角色成员关系；应同时覆盖被加入和被移除的用户。
- `RoleServiceImpl.delete`：事务内删除未被使用的角色；需确认关联菜单/权限/数据范围清理策略与缓存撤权语义。
- `AdminServiceImpl.assignRoles`：`@Transactional` 更新单个用户的角色集合，是用户级角色授权变更入口；需在替换前后计算差异，用户本人版本必须与关联变更原子提交。
- `AdminServiceImpl.assignRolePermissions`：先查询角色成员，再替换角色权限码，随后逐个调用 `sessionRevoker.revokeAll`。目前会话撤销不是 auth-version Outbox 事件；并且成员快照读取与角色权限写入不是一个可证明原子的一致性窗口，应将成员解析、授权替换、版本递增和事件插入收敛到同一事务服务。
- `AdminServiceImpl.saveUserDataPermissions`：事务内替换 `onevue_user_data_scope`，应对该 user_id 写入撤权事件。
- `AdminServiceImpl.resetPassword` 与 `changeOwnPassword`：密码更新前先撤销会话，但当前方法声明未见事务注解，也没有调用 `bumpAuthVersion`；密码凭据变化应纳入安全事件策略，避免只依赖在线会话撤销。
- `AdminServiceImpl.updateOwnProfile` 与 `updateOwnSecurityQuestion`：前者更新昵称/邮箱/手机号，后者更新密保；应由事件分类明确哪些字段影响授权/身份风险，不能把所有资料更新都不加区分地当作权限撤销。

### 事务接入优先级

1. **P0 用户本人的授权集合**：`assignRoles`、`saveUserDataPermissions`。
2. **P0 角色成员关系**：`assignUsers`（加入与移除两侧用户）。
3. **P0 角色授权策略**：`save`、`assignMenus`、`assignPermissions`、`assignDataDepts`；按角色成员集合为所有受影响用户生成事件。
4. **P1 用户安全凭据/状态**：`updateUser` / `updateUserStatus`、`deleteUser`、`resetPassword`、`changeOwnPassword`；先统一数据库事务边界和事件分类。
5. **P2 用户非安全资料**：昵称/联系方式等字段不应无差别导致所有访问令牌失效，需按 claim 使用方式和风险策略确定事件类型。

### 关键实现警戒

- `assignRolePermissions` 当前的“读取成员 → 改权限 → 逐个撤销会话”存在跨操作窗口，不能直接把每个 `sessionRevoker` 替换成 producer 而保留原顺序。
- `assignUsers` 变更成员时必须同时通知新增成员和被移除成员；仅对新集合发事件会漏掉被移除用户。
- `assignRoles` 需要基于目标用户 auth_version 递增，不是角色 ID 递增。
- 所有上述方法必须确认由同一个 reactive transaction manager 管理；不能在事务外并行调用 `Mono.when` 后误以为具备原子性。
- 角色写入时的成员集合应在角色行锁/同一事务快照下读取，防止并发成员变更导致漏通知。对全局角色跨租户成员的批量策略需要明确规模上限与可重试语义。


## 设计基线交叉核验：租户维度已由 V290 明确

追加核对 `onevue-system/src/main/resources/db/migration/V290__auth_version_transactional_outbox.sql` 与 `doc/architecture/AUTH_VERSION_TRANSACTIONAL_OUTBOX_DESIGN_20261208.md` 后，修正前文“需先确认版本粒度”的未决表述：

- **第一阶段版本粒度已经明确为 user-global**：`onevue_user.auth_version` 是唯一权威值；任一租户中的授权变化递增用户全局版本。
- Outbox 的 `tenant_id` 是触发变更的租户审计字段，不是 Redis key 或 auth_version 的隔离维度。
- 同一用户跨租户的旧 JWT 也会失效，这是设计已接受的安全性过度撤权。
- 迁移唯一约束为 `UNIQUE (user_id, auth_version)`，因此同一用户同一版本只能有一个事件。生产端必须一次版本递增对应一个事件，并通过 event_type/aggregate_key 表达来源；不可在一个版本上插入多个角色明细事件。

因此 A3 的多租户设计不再是“选择 user-global 还是 tenant-scoped”，而是严格遵循既有 user-global 设计，确保触发租户只用于审计。

## 对 A3 实现的进一步约束

- 新生产端应在一个 SQL/事务流程中先递增 `onevue_user.auth_version` 并取得返回值，再插入单条 Outbox 事件；推荐由同一 PostgreSQL 事务封装，不能依赖 Redis INCR。
- 角色变更影响多名用户时，对每名用户分别递增一次并插入一个事件；批次必须整体原子提交，或设计明确可恢复的事务分片协议，不能半批成功。
- 角色权限码、菜单、数据范围等若在同一业务操作中同时变更，同一用户在该事务内只递增一次，并用一个明确事件类型/聚合来源记录该授权变更，避免违反唯一约束。
- 迁移 V290 与设计文档已定义事件类型集合、user-global 语义和唯一约束；实现时必须以这份已合并 schema 为准，不得再新建第二套语义。


## A3 第一批产品代码接入（2026-12-09 后续）

已在 Backend PR #1573 分支新增/修改以下代码：

1. 新增 `onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/AuthVersionOutboxProducer.java`：
   - 使用现有响应式 `transactionManager` 创建 `TransactionalOperator`。
   - 逐用户执行 `UPDATE onevue_user SET auth_version = auth_version + 1 ... RETURNING auth_version`。
   - 使用返回的 DB 权威版本插入一条 V290 Outbox 事件。
   - 对输入 user_id 去重；事件类型按 V290 白名单校验；任一更新/插入失败使整个生产操作失败。
   - 不使用 Redis INCR，不改变 worker 默认关闭策略。

2. 接入 `RoleServiceImpl.assignUsers`：
   - 角色行锁后先读取旧成员，再校验新成员并替换关联。
   - 对旧成员集合与新成员集合的并集发出 `ROLE_MEMBERSHIP` 事件，覆盖被加入和被移除的用户。
   - 成员集合相同（仅请求顺序变化）时不递增版本。
   - 新增单测覆盖新增/移除两侧与集合无变化。

3. 接入 `AdminServiceImpl.saveUserDataPermissions`：
   - 数据范围删除与重建完成后写入 `USER_DATA_SCOPE` 事件。
   - 方法已有 `@Transactional(transactionManager = "transactionManager")`，生产端使用相同响应式事务管理器参与事务。

### 当前提交与验证边界

- Backend PR #1573 最新已提交代码 SHA：`d76b6855ceb5d9cab4ac0dfb380e543d71ef469b`。
- 本轮新增 producer、角色成员接入、用户数据范围接入及角色服务单测/事务代理测试更新。
- 编译、单测、PostgreSQL rollback IT、真实事务提交/回滚验证均 **NOT_RUN**；当前代码仅完成提交，不能标记验收通过。
- 尚未接入：`assignRoles`、角色菜单/权限码/自定义机构/角色字段范围变更、用户状态、租户成员删除、密码重置/修改。
- 重要风险：`saveUserDataPermissions` 当前每次保存均会递增版本，即使提交内容与现有数据完全相同；后续应增加规范化前后值比较，避免无变化写入导致不必要的全局 token 失效。
- 重要风险：Producer 的事务参与行为需要通过 Spring 响应式事务代理测试与 PostgreSQL 集成测试证明；不能仅凭使用相同 transaction manager 就视为已验收。


### 第二批 A3 测试补强与最新状态

- 在 `RoleServiceImplTransactionalProxyTest` 增加 Outbox 生产失败时成员关系事务回滚测试：验证旧成员快照、新成员替换完成后，生产端错误会触发外层响应式事务 rollback，且不 commit。
- Backend PR #1573 最新 HEAD 更新为 `b026c8aa34c88b259aca0b707c14b0c20891aee1`。
- 对应 backend workflow `48231207558` 当前 Pending；尚无本地 Maven 执行结果。
- 新增测试是已提交的测试代码，不代表已运行通过；RoleServiceImpl 单测、事务代理测试、PG Producer 原子性测试仍为 NOT_RUN。


## 第三轮源码与迁移核验（2026-12-09 12:54+08:00）

### V290 schema 与 Producer 对照结果

本轮从 Backend PR #1573 分支重新读取并逐字段对照：

- 迁移：`onevue-system/src/main/resources/db/migration/V290__auth_version_transactional_outbox.sql`
- 生产端：`onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/AuthVersionOutboxProducer.java`
- 角色服务：`onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/impl/RoleServiceImpl.java`
- 管理服务：`onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`

已确认 V290 的事件列包括 `event_id`、`user_id`、`auth_version`、`tenant_id`、`event_type`、`aggregate_key`、`status`、`attempt_count`、`available_at`、`created_at`、`updated_at`；Producer 的 INSERT 列名与 V290 一致。V290 的事件类型白名单与 Producer 白名单一致。V290 还定义 `UNIQUE(user_id, auth_version)`，因此同一用户一次版本只能写一条事件；Producer 当前按去重用户逐个递增并插入一条事件，符合该约束。

V290 对 `tenant_id` 允许 NULL 或非负值；Producer 在 NULL 时使用 `bindNull`，否则绑定 Long。事件初始状态必须为干净的 `PENDING`，Producer 显式写入 `PENDING`、`attempt_count=0`，其他租约/交付/失败字段依赖数据库默认 NULL。时间列有默认值，Producer 使用 `CURRENT_TIMESTAMP` 显式赋值。

**核验边界**：这证明静态列名/事件类型/初始状态与迁移定义一致，不证明 SQL 已在真实 PostgreSQL 执行成功，也不证明 TransactionalOperator 与 Spring 外层事务实际共享同一连接/事务上下文。Producer 与迁移对应的真实事务集成测试仍为 `NOT_RUN`。

### 本轮重新发现的 A3 漏接点

在当前 PR #1573 的 RoleServiceImpl 分支源码中，`assignUsers` 已接入；但以下仍是实际授权写入口且尚未调用 Producer：

- `assignMenus`：替换角色菜单，影响该角色全部成员。
- `assignPermissions`：替换角色权限码，影响该角色全部成员。
- `assignDataDepts`：替换角色自定义机构范围，影响该角色全部成员。
- `save/update`：角色的 `status/data_scope/biz_scope/field_permissions` 等授权策略变化。
- `delete`：角色删除流程需检查成员约束、关联授权与撤权语义。

AdminServiceImpl 当前确认的缺口：

- `assignRoles`：用户角色集合替换，尚未调用 Producer。
- `updateUser/updateUserStatus`：状态及成员角色写入尚未与 Outbox 原子衔接。
- `deleteUser`：删除成员关系/彻底删除用户的事件语义与事务边界尚未接入。
- `resetPassword/changeOwnPassword`：密码变更目前撤销在线会话，但尚未写 `PASSWORD_CHANGE` Outbox 事件；并需先建立数据库事务边界。
- `saveUserDataPermissions` 已接入，但每次保存都递增版本，尚未做旧/新规范化集合差异判断。

### 本轮处理决定

本轮不基于未经执行的推断盲目扩展代码：先完成 V290 静态 schema 对照，并将上述遗漏入口记录为下一批 P0/P1 接入清单。下一次代码变更应按“一个业务事务内先锁定聚合、读取旧值/成员、校验并写授权、按实际差异对受影响用户去重、每用户递增一次并插入唯一事件”的顺序实现；角色成员变化和角色权限变化若同属一次事务，同一用户不得重复递增两次。

### 最新验收状态（本轮刷新）

- Backend PR #1573 HEAD：`b026c8aa34c88b259aca0b707c14b0c20891aee1`；workflow run `48231207558` 仍为 `PENDING`，jobs 列表暂不可读。
- Admin PR #412 HEAD：`c13239dc56b4cde11b56e4bfdcaac3b2b5b37749`；workflow run `48229365304` 为 `FAILURE`。最新 attempt 的 3 个核心 job 均失败，2 个认证 E2E 因依赖失败而跳过；logs/steps 不可读，根因仍为 `UNKNOWN / NOT_VERIFIED`。
- Admin PR #411 仍只有既有一条说明评论，无 review/thread；滚动验收仍 `NOT_RUN`。
- Backend PR #1573 与 Code History PR #30 本轮未发现新增评论、Review 或行内 review thread。
- 本轮没有执行 Maven、Node、PostgreSQL、Redis 或本地 runner 测试；相应验证继续标记 `NOT_RUN`。
- PR 均保持 Draft；未合并、未部署。


## 12:55 状态纠偏：重新读取 GitHub PR 元数据

本轮通过 GitHub issue/PR 元数据再次核对后，发现此前文档中的“Open / Draft”状态已经过期。当前实际状态如下（以本次 API 返回为准）：

- Admin PR #412：`closed`，未返回 `merged_at`，因此记录为 **Closed / Not merged**；HEAD 仍以最后已知 SHA `c13239dc56b4cde11b56e4bfdcaac3b2b5b37749` 为准，CI 仍 Failure。
- Admin PR #411：`closed`，存在 `merged_at=2026-12-09T04:52:59Z`，因此该 PR **已合并**。这是本轮状态刷新发现的既成事实；本轮未执行合并操作。
- Backend PR #1573：`closed`，未返回 `merged_at`，因此记录为 **Closed / Not merged**；最后已知 HEAD `b026c8aa34c88b259aca0b707c14b0c20891aee1`，workflow `48231207558` Pending。
- Code History PR #30：`closed`，存在 `merged_at=2026-12-09T04:54:51Z`，因此知识库增量文档 **已合并**。本轮追加的第三轮核验内容已提交到文档分支，随后该 PR 状态查询显示已合并。

注意：PR 的关闭/合并状态变化不是本轮工具调用执行的动作。当前不自动重开任何 PR；后续先确认关闭原因及目标分支是否包含对应提交，再决定是否创建新 PR 或继续既有分支。未执行部署。


## 第四轮：真实入口审计与分支/CI 状态刷新（2026-12-09）

### 后端授权写入口审计

本轮重新读取 Backend PR #1574 分支的 `RoleServiceImpl.java`、`AdminServiceImpl.java` 和 V290 迁移，确认：

- `RoleServiceImpl.assignMenus`、`assignPermissions`、`assignDataDepts` 均有响应式事务注解，但目前未向角色成员 fan-out 写入撤权 Outbox。
- `AdminServiceImpl.assignRoles` 会替换用户角色关联，但未比较旧/新角色集合并发出 `USER_ROLE_ASSIGNMENT`。
- `updateUserStatus` 复用 `updateUser`；当前未形成 `USER_STATUS` 撤权事件闭环。
- `deleteUser`、`resetPassword`、`changeOwnPassword` 尚未形成明确的事务化 Outbox 写入闭环；密码与成员撤销不能仅在现有方法尾部拼接 Producer 调用，必须先建立并验证事务边界。
- `saveUserDataPermissions` 每次保存都 DELETE + 重建并发事件；尚未规范化旧/新数据范围并比较，因此相同内容重复提交仍可能递增 user-global auth_version。

建议的共同实现规则：锁定业务聚合 → 读取旧快照 → 校验新输入 → 计算实际变化 → 对所有受影响用户去重 → 每用户在同一 PostgreSQL 事务中 bump 一次并插入一条 Outbox。多个授权维度在同一业务事务内同时变化时，必须先合并受影响用户集合，避免同一用户在同一事务重复 bump 并触发唯一约束冲突。

### 最新分支基线核对

- Backend PR #1574：当前 open/draft；分支相对 main 为 ahead 12 / behind 2，compare status 为 diverged，PR mergeable=false。暂停在该分支叠加新产品提交，需先处理两条主线提交的冲突/集成。
- Admin 统一框架分支：相对 main ahead 0 / behind 5；框架代码已在 Admin main 中，后续页面迁移应直接基于最新 main 新建工作分支，不能继续在已落后旧分支开发。
- Code History PR #31：相对 main ahead 2 / behind 1，compare status diverged；本轮审计文档已追加在该 PR 分支，需同步主线后再考虑合并。
- Backend workflow `48231207558` 当前 Queued；Job `148060458093` PostgreSQL integration tests、`148060458599` Unit tests、`148060458622` Alert adapter security smoke 均 Queued，尚未开始/无结论。
- Backend Maven/PG/Redis/本地 runner 执行状态仍不可标记通过；等 Hosted jobs 真正结束后仍需本地可信 runner 复核。
- 本轮未合并、未部署、未强推任何分支。


## 第五轮：CI 再检查与当前决策（2026-12-09 13:xx +08:00）

### 后端 CI 当前状态

再次读取 Backend workflow `48231207558` 与三个 Job：

- workflow `backend-ci`：`queued`。
- `PostgreSQL integration tests`（Job `148060458093`）：`queued`。
- `Unit tests`（Job `148060458599`）：`queued`。
- `Alert adapter security smoke`（Job `148060458622`）：`queued`。
- Job steps 尚不可读取，尚无测试执行结果，不能标记 PASS 或 FAIL。

### 分支基线再次核对

- Backend PR #1574：head `b026c8aa34c88b259aca0b707c14b0c20891aee1`；base main 当前为 `c9498745d9cbf30c6590eb60f19a78d92141c307`；ahead 12 / behind 2，diverged，mergeable=false。禁止将该分支直接 fast-forward 到 main；需要在隔离分支完成显式 merge/rebase 冲突审查后再继续。
- Code History PR #31：head `32d2f3fd868cfd93381c0543e0b84831d7bdc329`；base main `74b7d761540b4e735ffbb63cd6e49f23d6d04cc9`；ahead 3 / behind 1，diverged，但 GitHub PR metadata 当前 mergeable=true。仍保持 Draft，不自动合并。
- Admin 框架代码已在 main；旧框架 PR #412 已关闭且未合并，后续页面迁移须从 main 新建分支。

### 本轮动作边界

本轮没有执行 rebase、merge、force-push、部署或新的产品代码写入。Backend PR #1574 的两个主线提交差异尚未取得逐文件冲突解决证据，因此继续暂停该分支产品代码扩展。所有本地 Maven/Node、PostgreSQL、Redis、多实例、Playwright 和 Self-hosted Runner 验收继续为 `NOT_RUN`。


### 第五轮补充：PR Patch 级代码审查发现的验证缺口

本轮读取 Backend PR #1574 的完整 patch（7 个文件）后，进一步确认：

1. `RoleServiceImplTransactionalProxyTest.roleMembershipOutboxFailureRollsBackMembershipTransaction` 使用的是 Mock `AuthVersionOutboxProducer`。它能验证外层事务代理在 Producer 返回错误时调用 rollback，但不能验证真实 `DatabaseClient` 更新 `onevue_user.auth_version` 与 INSERT Outbox 是否加入同一个 PostgreSQL 事务。
2. `AuthVersionOutboxProducer` 自己创建 `TransactionalOperator`，构造参数为注入的 `ReactiveTransactionManager`。仍需核对 Spring 容器内该 Manager 与 `@Transactional(transactionManager="transactionManager")` 的实际 Bean 是否为同一实例/同一连接工厂；若容器存在多数据源或多个 ReactiveTransactionManager，不能只凭类型注入推断参与外层事务。
3. 应新增真实 R2DBC + PostgreSQL 集成测试：先确保用户行存在并设定 auth_version；触发事件写入成功后断言版本+1且 outbox 一条；再用数据库约束/测试故障注入使 outbox insert 失败，断言 auth_version 回滚；批量两个用户第二条失败时，断言第一用户版本与事件也全部回滚。
4. 当前测试新增覆盖集中于角色成员替换；Producer SQL 本身没有看到真实数据库集成测试证据。Maven / PG tests 仍 NOT_RUN（Hosted job 仍 Queued）。

因此当前“外层事务失败会 rollback”的测试只属于代理/编排层单测，不得写成“PostgreSQL 真实原子性已证明”。下一批开发应先建立可执行的 Producer integration test 和事务管理器明确限定，再扩大授权写入口 fan-out。


## 第六轮：PR 实际状态复核与状态纠偏（2026-12-09）

### Admin PR

- #411 实际 Closed / Merged，merge commit `f99137b5f87cea6ae6c93ad78b2d31f7dc2daaa5`。已将 PR 描述纠正为已合并，并明确仅完成路由滚动兜底，未证明完整 E2E。
- #412 实际 Closed / Not merged。已将 PR 描述纠正为关闭未合并，后续页面迁移须从 main 建新分支。

### Code History PR

- #31 在本轮复核期间实际已 Closed / Merged，merge commit `9698580cbb045acc16f726fa809550223819d0f8`。之前文档中“仍 Open / Draft”的表述属于合并前状态，现以 GitHub 实际状态为准。
- 合并发生后追加到原分支的第六轮 21 行内容未包含在 #31 的合并提交中。本轮从最新 main 新建分支 `docs/auth-version-a3-sixth-review-20261209`，将状态纠偏记录纳入新变更。

### Backend PR

- #1574 当前实际 Closed / Not merged；head 仍为 `b026c8aa34c88b259aca0b707c14b0c20891aee1`。旧分支 ahead 12 / behind 2 的历史比较不能当作当前可继续开发的开放 PR。
- workflow `48231207558` 的三个 Job 仍显示 Queued，steps 不可读；无测试结果。必须进一步确认 PR 关闭后的 workflow 是否仍有效，以及是否有更新的运行记录。
- 关闭未合并不代表代码进入 main。后续需从最新 main 建立新分支，经过逐文件移植和重新审查后再创建新的 Draft PR。

### 验收边界

- Admin 本地 build/lint/Playwright/Self-hosted Runner：NOT_RUN。
- Backend Maven、真实 PostgreSQL 原子性、Redis 多实例及故障注入：NOT_RUN。
- 未执行合并、部署或强推；PR 的实际关闭/合并状态以 GitHub 当前元数据为准。


## 第七轮：从最新主线恢复双线产品开发（2026-12-09）

### Backend A3 新主线 PR #1575

新建分支 `feat/auth-version-outbox-a3-mainline-20261209`，基于当前 main（base SHA `c9498745d9cbf30c6590eb60f19a78d92141c307`），没有复用已关闭未合并的 #1574。

本批源码变更：

1. 新增 `AuthVersionOutboxProducer`，显式注入 `@Qualifier("transactionManager") ReactiveTransactionManager`，使用 V290 白名单、按用户去重，递增 `onevue_user.auth_version` 并插入 Outbox。
2. `AdminServiceImpl.assignRoles` 在事务内锁定用户行（`FOR UPDATE`），读取旧角色集合并与排序后的目标集合比较；相同集合不产生事件，真实变化时替换关系并写 `USER_ROLE_ASSIGNMENT`。
3. 新增 Producer 参数边界单元测试（空用户集合、未知事件类型、无效用户 ID、空聚合键）。
4. 代码差异已确认 3 个文件，ahead 3 / behind 0；PR #1575 Open / Draft，GitHub metadata mergeable=true。

事务管理器源码证据：`R2dbcMultiDataSourceConfig#transactionManager` 定义主路由 ConnectionFactory 上的 `R2dbcTransactionManager`。调用方 `assignRoles` 使用默认 `@Transactional`；Producer 显式选择同名管理器并参与当前 Reactor transaction context。仍必须通过真实 PG IT 证明外层授权关联、auth_version UPDATE、Outbox INSERT 一起回滚。

未完成：数据范围集合比较/Outbox 接入；角色菜单、权限、数据范围 fan-out；用户状态、删除、密码变更；真实 PG Producer IT。新分支编译和测试尚未执行。

### Admin 统一框架：PR #413

新建分支 `feat/admin-permission-page-framework-20261209`，从最新 main（base SHA `2d6a801823ec38dd69af6ab13e6286922a8e15a7`）出发。

本批源码变更：

1. 扩展 `AdminDataView`，统一承载 query、toolbar、serverSort、footer、加载/空态、selection 和滚动。
2. 内部复用 `AdminTablePanel`，保留现有表头排序注入和固定分页区域行为。
3. `PermissionPage` 改为 `AdminPage + AdminDataView`，移除页面直接使用 Ant Design `Table` 和直接依赖 `AdminTablePanel`。
4. 保留权限筛选、模块筛选、状态筛选、服务端分页/排序、列显隐、批量删除、CRUD 对话框和权限控制。

PR #413 Open / Draft，当前 ahead 2 / behind 0，mergeable=true。仅做源码结构核验；TypeScript build、lint、AST、Playwright、Self-hosted Runner 未执行。

### 新 PR CI 观察

- Backend #1575 workflow `48234722516`：Unit tests In Progress；PostgreSQL integration tests 与 Alert adapter security smoke Queued。当前无结论。
- Admin #413 workflow `48235010780`：Typecheck and build、Admin page standard unit tests、Changed admin page standard 均 FAILURE；认证 E2E 两项 SKIPPED。三项失败 Job 日志接口返回 BlobNotFound，无法读取根因，故记为 `UNKNOWN / NOT_VERIFIED`，不得归因于本 PR 变更，也不得宣称通过。
- Admin 本地 Node/TypeScript build、lint、AST 测试、Playwright 和 Self-hosted Runner 仍 NOT_RUN。

### 第七轮动作边界

本轮建立了新的 Backend 和 Admin 产品分支及 Draft PR；没有合并、部署、强推。Hosted workflow 只记录实际状态，不替代本地验收。


### 第七轮补充：后端首轮 CI 编译错误定位与修复

Backend workflow `48234722516` 的 Unit tests Job 最终 FAILURE。已读取完整 Job 日志，根因不是 Producer SQL，也不是参数边界单测，而是 `AdminServiceImpl` 增加必需构造依赖 `AuthVersionOutboxProducer` 后，以下测试 fixture 未更新构造参数：

- `AdminServicePermissionRevocationTest` 两处构造调用。
- `AdminServiceRoleIsolationIT` 一处构造调用。

日志显示 3 处 Java 编译错误（constructor argument list mismatch）。Producer 参数边界测试 4 项通过；其它已生成测试报告的模块合计 418 项通过，但 `onevue-system` 未完成编译，因此不将 418 项报告描述为全仓测试通过。

已在 Backend #1575 最新分支修复以上三个 fixture，最新 HEAD `af30fc79ce087d2fa55a69695f47e8c6e9ea57aa`，触发 workflow `48235422876`，当前状态 Pending，等待重跑。

Admin #413 workflow `48235010780` 仍为 FAILURE：三个构建/规范 Job 失败、两个认证 E2E skipped；Job 日志接口返回 BlobNotFound，且无 artifacts，根因保持 UNKNOWN / NOT_VERIFIED。


## 第八轮：数据范围撤权接入与主线重建（2026-12-09）

### Backend PR #1576（替代 #1575）

- #1575 已关闭、未合并；原因是开发分支期间主线出现两条仅涉及临时文件添加/撤销的提交，导致旧分支 ahead/behind 分歧。为避免带入分歧，从最新 main SHA `d0dfdf7b64ce6b9aa77c091518e1e163b736745b` 新建 `feat/auth-version-outbox-a3-mainline-r2-20261209`，将 6 个源码/测试文件移植。#1576 ahead 6 / behind 0，Open / Draft。
- 新增 `AuthVersionOutboxProducer`：显式绑定 `@Qualifier("transactionManager")`，按用户去重，在主 PostgreSQL 事务内递增 auth_version 并写入 V290 Outbox。
- `AdminServiceImpl.assignRoles`：用户行 `FOR UPDATE`，比较原角色与目标角色集合；仅真实变化才写 `USER_ROLE_ASSIGNMENT`。
- `AdminServiceImpl.saveUserDataPermissions`：用户行 `FOR UPDATE`；OFFICE / COMPANY / USER / ROLE 四类范围编码去空、去重、排序；比较原始数据库集合与规范化目标集合。无变化时不 DELETE/重建、不递增 auth_version；真实变化后写 `USER_DATA_SCOPE`。
- 新增 Producer 参数边界测试 4 项，数据范围规范化测试 3 项；同步更新两个测试文件中三个 AdminServiceImpl 构造 fixture。
- 最新 HEAD `620bde858b6218106bd0e7ed389bcfe1e361f47c`；workflow `48236293098` 的 PostgreSQL integration tests、Unit tests、Alert adapter security smoke 均 Queued，未有结果。

### 分支临时误写主线的纠正记录

一次创建数据范围规范化测试时，工具调用漏传 branch 参数，测试文件短暂写入默认分支。发现后立即从 main 删除该文件，并明确指定 feature branch 重新创建。main 上文件已确认不存在；主线留下添加与删除两条历史提交，但无该测试文件内容。为避免把这两条历史提交带入 PR，#1575 关闭，#1576 从最新 main 重建。后续所有 Contents API 写操作必须显式传入目标 branch，并在写后核对 main 与 feature branch 两侧文件状态。

### Admin #413 状态

- PR 仍 Open / Draft，ahead 2 / behind 0。
- workflow `48235010780` 的 Typecheck/build、Admin standard unit tests、Changed admin standard 均 FAILURE；两个认证 E2E SKIPPED。
- 三个失败 Job 日志下载返回 BlobNotFound，且无 artifacts，根因仍 `UNKNOWN / NOT_VERIFIED`。不能将失败归因于 PermissionPage 迁移，也不能标记通过。

### Code History PR #32

PR #32 已由 GitHub 状态刷新确认为 Closed / Merged，merge commit `902bc68be2719d38a657f4be3210ea5efc3b3cc7`。第八轮记录由新 PR 承载。

### 验收边界

- Backend 当前分支 Hosted workflow 仍 Queued；Maven/真实 PostgreSQL 原子性 IT/Redis 故障注入/本地 Self-hosted Runner 均未执行或未验证。
- Admin build/lint/AST/Playwright/本地 Self-hosted Runner 均未执行。
- 不合并、不部署、不强推。


## 第九轮：角色成员撤权 fan-out 首个入口（2026-12-09）

### Backend #1576 增量

- `RoleServiceImpl.assignUsers` 现在先读取原角色成员集合，再校验目标用户集合，计算旧/新集合对称差。
- 只有新增或移除的用户才进入 `AuthVersionOutboxProducer.recordUserChanges`，事件类型 `ROLE_MEMBERSHIP`，聚合键 `role:{roleId}`。
- 清空成员集合时也会对原成员逐个递增 auth_version 并写 Outbox；重复提交相同成员集合时跳过 DELETE/INSERT 和事件写入。
- 新增 3 项 RoleServiceImpl 测试：增删差异、集合无变化、清空成员；更新构造 fixture 注入 Producer。
- 最新 HEAD `506fee397ab8884dd6ad7caea2044f462df9380f`，workflow `48237031639` Pending，尚无测试结论。
- 当前分支 ahead 10 / behind 0，8 个文件变更；PR 保持 Draft。

### 风险与后续

- 角色菜单/权限/自定义机构变更也会影响当前角色成员，需要分别确定受影响用户集合并写事件；不能只记录角色自身而漏掉已分配用户。
- `assignUsers` 的集合读取、关联替换、版本递增和 Outbox 插入需由同一 PostgreSQL 事务覆盖，必须用真实 PostgreSQL 集成测试证明。
- 本地 Maven、Self-hosted Runner、真实 PostgreSQL 回滚测试仍 NOT_RUN。


## 第十轮：角色授权 fan-out 扩展（2026-12-09）

### Backend #1576 增量

- `RoleServiceImpl.assignMenus`：比较旧/新菜单 ID 集合，真实变化后对角色当前成员写 `ROLE_PERMISSION`。
- `assignPermissions`：比较旧/新权限编码集合；包含清空权限路径，清空后也对成员写 `ROLE_PERMISSION`。
- `assignDataDepts`：比较旧/新机构编码集合，真实变化后对角色当前成员写 `ROLE_DATA_SCOPE`。
- 三类入口共用 `recordRoleMemberChanges`，通过 `findUserIdsByRoleId(roleId, tenantId)` 找出角色当前成员，再调用 Producer 递增用户认证版本并写 Outbox。
- `assignUsers` 已计算成员集合对称差；无变化跳过关系重建，清空成员时覆盖所有旧成员。
- 新增菜单、权限、数据范围 fan-out 单测 3 项；加上前轮角色成员 3 项、Producer 4 项、数据范围规范化 3 项，累计新增测试代码 13 项。
- 最新 HEAD `42e0b12306c45c5dc711ec54fd34b8597a37377b`；workflow `48237650622` Pending；分支 ahead 16 / behind 0。

### 验收边界与风险

- 以上测试代码尚未执行；Maven、本地 Self-hosted Runner、真实 PostgreSQL IT 均 NOT_RUN。
- 需确认授权关联写、auth_version 更新、Outbox 插入共享同一响应式 PostgreSQL 事务上下文，并以真实数据库验证单条和批量失败回滚。
- 用户状态、删除、密码变更、租户成员变更仍待接入。
- Admin #413 的三个 CI Job 失败，日志下载 BlobNotFound，根因 UNKNOWN / NOT_VERIFIED；未扩大前端页面迁移。


## 第十一轮：授权 fan-out 事务边界复核（2026-12-09）

### 源码复核结论

- 复核 `RoleServiceImpl` 当前分支：`assignMenus`、`assignPermissions`、`assignDataDepts`、`assignUsers` 均显式声明 `@Transactional(transactionManager = "transactionManager")`。
- `AuthVersionOutboxProducer` 使用同名 `transactionManager` 创建 `TransactionalOperator`，设计上应加入调用上下文事务；仍需集成测试确认实际 R2DBC Connection/事务上下文确实共享。
- `recordRoleMemberChanges` 当前使用 `collectList()` 拉取角色全部成员，再由 Producer 的 `concatMap` 逐用户更新 auth_version 并插入 Outbox。功能路径已接入，但大角色的内存占用、事务时长和吞吐尚未验证。
- 当前测试仅有 Mockito/StepVerifier 单测代码，不能替代真实 PostgreSQL 事务测试。
- 最新后端 workflow `48237650622` 仍 Pending；API 当前没有返回可读取的 job 结果。前端 workflow `48235010780` 三个非 E2E job Failure、两个 E2E job Skipped，日志 BlobNotFound，根因仍 UNKNOWN / NOT_VERIFIED。

### 下一批质量门槛

1. 为 Producer 增加 PostgreSQL 集成测试：正常提交、单条 Outbox 插入失败回滚、批量中途失败回滚。
2. 为角色成员 fan-out 增加分页/批量策略评估；在确定仓储查询与事务约束前，不贸然更改为跨事务分页。
3. 测量 100、500、2000 成员规模的事件生产耗时、事务持续时间和内存。
4. 验证授权表变更、auth_version 更新、Outbox 插入在同一数据库连接事务中原子提交。
5. 前端优先恢复可读 CI 证据或本地执行，不根据 BlobNotFound 推断产品代码根因。


## 第十二轮：主线漂移与 PR 状态复核（2026-12-09）

- Backend PR #1576 仍 Open / Draft，HEAD `42e0b12306c45c5dc711ec54fd34b8597a37377b`，当前相对 main 为 ahead 16 / behind 11，GitHub 标记 mergeable=false。此前基于 `d0dfdf7b64ce6b9aa77c091518e1e163b736745b` 的“behind 0”已过期；下一步必须先同步/重建到最新主线并解决冲突，再重新验收，不能继续沿用旧基线结论。
- Backend workflow `48237650622` 当前 queued，结论为空；测试仍未证明通过。
- Admin PR #413 已于 `2026-12-09T05:42:35Z` 被 GitHub 标记 merged，merge commit SHA `6f5bd6a1f2e62bfcc341f8f718e44a6165933ad2`。该合并由 GitHub 记录，非本轮助手执行。原 workflow `48235010780` 的三个非 E2E Job Failure、两个 E2E Job Skipped，日志 BlobNotFound；合并状态不等于验收通过。
- Code History PR #33 继续 Open / Draft，HEAD `2d4db11b223574db92e4cf45a599cb3969ca19fa`。
- 本轮没有执行产品仓库合并、部署或强推。


## 第十三轮：后端撤权变更按最新主线重建（2026-12-09）

### 本轮实际代码交付

- 发现当前 main 已经包含 `AuthVersionOutboxProducer`（与旧分支文件 SHA 完全相同）及 AdminService 用户级数据范围撤权逻辑；不再重复搬运这些内容。
- 从最新 main 创建新分支 `feat/auth-version-outbox-a3-mainline-r3-20261209`，只迁移角色授权尚未进入主线的差异传播。
- 更新 `RoleServiceImpl`：角色成员、菜单、权限、数据范围集合变化时传播认证版本 Outbox；相同集合不重建、不发事件；清空成员时覆盖原成员。
- 更新 `RoleServiceImplTest`：补齐 Producer mock/默认行为及成员增删、成员清空、菜单、权限、数据范围 fan-out 测试。
- 新 PR #1577：`https://github.com/jake1012wj/onevue-webflux/pull/1577`，Draft / Open，HEAD `aafc69ce63343473ffcb70dd240e6c261cc5c582`，基于 main ahead 2 / behind 0，GitHub mergeable=true。
- 新 workflow `48238822458` 当前 queued；本地 Maven/单测和 PostgreSQL IT 仍 NOT_RUN。
- 旧 PR #1576 保留审计，当前分支 behind 11、mergeable=false，不再作为新主线工作分支。

### 前端验收状态

- Admin PR #413 已合并；其 workflow `48235010780` 最终状态为三个非 E2E Job Failure、两个 E2E Job Skipped。
- 失败日志仍无法取得（BlobNotFound），所以失败根因 UNKNOWN / NOT_VERIFIED。
- 未基于不可读日志推断源码错误，也未盲目批量迁移其他管理页。
