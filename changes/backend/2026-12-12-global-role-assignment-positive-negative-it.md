# GLOBAL 角色分配正反向集成测试补齐

日期：2026-12-12  
项目：onevue-webflux  
关联：Backend PR #1673、Issue #1558、Issue #1559

## 背景

当前主干 `AdminServiceImpl.assignRoles` 对目标角色执行状态、软删除、作用域和受保护角色校验。合法 GLOBAL 角色要求 `scope_type='GLOBAL'` 且 `tenant_id IS NULL`，并且只有平台管理员可以分配。此前主干已有 GLOBAL 作用域字段矛盾的拒绝测试，但缺少“合法 GLOBAL 角色由平台管理员允许、由普通租户管理员拒绝”的成对覆盖。

## 本次测试变更

分支：`test/rbac-global-role-assignment-positive-20261212`  
PR：https://github.com/jake1012wj/onevue-webflux/pull/1673  
最新提交：`7c6faa359e39f481a09c756709ffc0b96446ea4c`  
基线 main：`827520630c743f94fd43152e3f4ddc0da1e898ce`

新增两条 PostgreSQL 集成测试：

1. `rejectsGlobalRoleForTenantAdminAndDoesNotWriteRevocationEvent`
   - 构造合法 GLOBAL 角色（`tenant_id IS NULL`）。
   - 普通租户管理员尝试分配时应返回 `ROLE-ASSIGN-FORBIDDEN`。
   - 原角色关系保持不变，不产生 `USER_ROLE_ASSIGNMENT` Outbox 事件。

2. `allowsPlatformAdminToAssignGlobalRoleToTenantMember`
   - 平台管理员在目标租户上下文为该租户成员分配合法 GLOBAL 角色。
   - 断言关系表按当前操作租户记录关联。
   - 断言产生 `USER_ROLE_ASSIGNMENT` Outbox 事件。

本次只补测试，没有修改生产业务逻辑，也没有改变 user-global authVersion 语义。

## 验收证据

- 最新 Head SHA：`7c6faa359e39f481a09c756709ffc0b96446ea4c`
- 在线 CI：Run #9973 / Run ID `48945945095`，状态 `pending`，尚无可读取 Jobs 结果。
- 本地 PostgreSQL 集成测试：`NOT_RUN`，未连接 onevue-mac 本地 Runner/测试数据库。
- PR #1673：Draft、Open、未合并、未部署。
- 静态差异检查已完成；不能替代编译和集成测试。

## 后续门禁

1. 等待 Run #9973 实际结束并检查 Unit、PostgreSQL IT、Security smoke 三个 Job 的结果和日志。
2. 在本地 PostgreSQL Runner 对同一 SHA 执行对应 IT，并记录命令、退出码、测试数、失败数和日志路径。
3. 明确 GLOBAL 角色关系记录使用操作租户归属的业务语义，并核查跨租户成员的授权快照。
4. 独立验证 Outbox Worker 在目标环境的开关、实例数、积压和 DEAD 事件；配置未知时保持 `NOT_VERIFIED`。
5. 继续完成旧 JWT 在角色变更后的失效端到端测试。不得将 BFF Session 撤销等同于 Bearer JWT 撤销。

## 状态

测试代码已提交 PR 待验收；生产权限实现没有因本次测试变更而宣称完成。


## 后续测试隔离修复（2026-12-12）

复核 `@AfterEach removeFixture()` 时发现，GLOBAL 用例把 fixture 角色 `roleANew` 的 `tenant_id` 置空，而原清理语句只按租户 ID 删除角色，可能留下 GLOBAL 测试角色污染后续测试。

已在 PR #1673 增加清理前恢复逻辑：将 `roleANew` 的 `tenant_id` 恢复为 `tenantA`、`scope_type` 恢复为 `TENANT`，随后执行原有租户范围删除。

- 修复提交：`6b48b1644d92e08cb814a46088aa85cfc106f6b0`
- 最新在线验收：Run #9974 / ID `48946184732`，pending，Jobs 暂无返回。
- 本地 PostgreSQL IT：`NOT_RUN`。


## 菜单数据策略执行链路复核（2026-12-12）

复核主干后，需要修正“菜单数据策略尚未接入业务查询”的笼统判断：

### 已有的实际执行链路

- `AdminServiceImpl.resolveUserQueryScopeSnapshot` 在用户目录查询前解析 `USER_DIRECTORY` 资源策略快照。
- `MenuDataPolicyExecutionSwitch.verify` 校验服务端执行开关。
- `MenuDataPolicyExecutionPlanFactory.createUserDirectoryConstraint` 将已启用的 `ORG_SCOPE` 配置转换为只追加限制的组织范围约束。
- `MenuDataPolicySqlPredicateFactory.create` 生成固定列名、绑定参数的 SQL 谓词。
- `AdminServiceImpl.queryUsers` 将谓词追加到列表 SQL；countOnly 路径也复用相同查询条件，因此总数与列表过滤条件一致。
- 该首期资源只注册 `USER_DIRECTORY`，当前覆盖用户目录查询，不代表所有业务 Repository/PEP 均已接入。

### 当前仍被明确关闭的原因

- V285 `menu_data_policy_revisioned_storage` 的数据库约束 `chk_menu_data_policy_disabled` 强制 `enabled = FALSE`。
- `MenuDataPolicyRepository.save` 创建策略时固定写入 `enabled=FALSE`，更新时也不改变 enabled。
- `MenuDataPolicyService` 当前没有启用/发布操作。
- `application.yml` 中执行总开关默认值为 `ONEVUE_SYSTEM_MENU_DATA_POLICY_EXECUTION_ENABLED:false`；local/dev 文件未声明覆盖。运行环境环境变量/Nacos 的实际值仍需运行态验证。

因此当前准确状态是：**用户目录的查询执行链路已接入，但数据库策略无法启用，服务端执行总开关默认关闭；其他业务资源尚未证明接入。** 不能把它称为“数据权限已经全面生效”，也不能把它称为“完全没有查询执行代码”。

### 需要修正的历史注释

V285 migration 顶部仍写“在查询执行器接入前不得将配置视为已生效”，而当前主干已存在用户目录执行计划和 SQL 谓词接入；`MenuDataPolicyResourceResolver` 的类注释仍称“不将菜单策略直接拼入业务 SQL”。这两处描述已过时，但数据库禁用约束本身仍是安全门禁，不应在没有完整发布方案、回滚方案和真实数据验收前移除。

### 后续验收门禁

1. 为用户目录策略补真实 PostgreSQL 查询级验证：启用态 SQL 过滤、列表/count 一致、空维度 deny-all、跨租户不可见、非法配置 fail-closed。
2. 先明确策略启用/发布的权限、审批、版本、审计、回滚语义，再决定是否调整 V285 数据库约束；不得直接删除约束。
3. 运行态核实环境变量/Nacos 中 `ONEVUE_SYSTEM_MENU_DATA_POLICY_EXECUTION_ENABLED` 的实际值。
4. 扩展到其他业务资源前逐个注册资源键、固定 SQL 列白名单和 Repository 测试，不能宣称通用 PEP 已完成。

## PR #1673 最新验收状态复核

- 最新提交：`6b48b1644d92e08cb814a46088aa85cfc106f6b0`
- Run #9974 / ID `48946184732`：`pending`，Jobs API 当前为空。
- 本地 PostgreSQL IT：`NOT_RUN`。


## 角色授权并发撤权验收缺口（2026-12-12）

### 静态审查确认的锁语义

- `RoleServiceImpl.assignPermissionsAndReportChange`、`assignUsers`、`assignMenus`、`assignDataDepts` 均先通过 `requireManagedRoleForUpdate` 锁定角色行。
- 角色权限变更在写权限关系前读取受影响成员快照；角色成员替换也在同一角色锁下读取旧成员、校验新成员、替换关系并写 Outbox。
- `AdminServiceImpl.assignRoles` 先按角色 ID 排序执行 `FOR SHARE` 作用域校验，再锁用户行替换用户角色关系。当前静态代码路径没有证明锁顺序存在死锁，但必须通过真实并发 PostgreSQL 场景验证。
- 已有 `AdminServiceRealOutboxAtomicPostgresIT` 覆盖角色分配事务 commit、no-op、Outbox 写入失败回滚；没有发现角色权限变更与成员替换同时竞争的真实 PostgreSQL 测试。

### P0 并发测试要求

1. 权限变更先锁角色，成员替换并发进入：验证成员替换等待角色锁；权限变更事件快照不会遗漏旧成员；成员替换完成后的新增成员按最终授权语义正确失效。
2. 成员替换先锁角色，权限变更并发进入：验证权限变更等待成员替换，快照覆盖最终成员集合。
3. 同一用户跨多个角色并发授权：验证 auth_version 单调递增、Outbox 不丢事件、无死锁。
4. GLOBAL 角色跨租户成员并发变更：验证所有租户成员均进入快照，且 user-global authVersion 语义一致。
5. 每个场景断言最终关系表、受影响用户 auth_version、Outbox event_type/tenant_id/aggregate_key、无孤儿事件，并记录 PostgreSQL SQLSTATE、超时与事务回滚结果。

### 验收状态

- 静态代码审查：已完成。
- 角色权限/成员并发 PostgreSQL IT：`NOT_VERIFIED`（当前主干未找到对应测试覆盖）。
- 本地 Runner：`NOT_RUN`。
- PR #1673 Run #9974 / ID `48946184732`：当前查询仍 pending，Jobs API 返回空数组。
- 不修改生产锁策略，先补确定性并发测试，确认缺陷后再修改生产代码。

Issue #1558 跟踪评论：`7647167238`。


## 主干复核纠正与 GLOBAL 测试清理修复 PR #1674（2026-12-12）

### 纠正此前并发测试覆盖判断

此前记录“主干未找到角色权限变更与成员替换并发 PostgreSQL 测试”不准确。复核发现主干已存在：

`onevue-common/onevue-common-database/src/test/java/com/onevue/database/repository/RolePermissionMembershipRacePostgresIT.java`

包含两个确定性竞争方向：
- 权限替换先持有角色锁，成员替换等待；
- 成员替换先持有角色锁，权限替换等待。

测试使用真实 PostgreSQL、真实 `RoleServiceImpl`、真实 `RoleRepositoty` 和真实 `AuthVersionOutboxProducer`，通过事务内 Outbox 闸门和 `pg_stat_activity` 锁等待检测验证顺序，并断言最终成员、权限关系及 Outbox/auth_version。该测试文件存在不等于已执行通过；本地 PostgreSQL 状态仍为 `NOT_RUN`，CI 运行结果需按具体 SHA 核对。原有 issue 中“未发现对应测试”的表述应以本节为准。

### PR #1673 关闭状态及主干实际吸收范围

PR #1673 已于 2026-12-12 07:22:14Z 关闭且未合并。主干当前 SHA 为 `517d22628c0de7babda4f2f6d9e1bdb0d9f137e3`，包含其 GLOBAL 正向测试提交，但未包含原 PR 分支后续的合法 GLOBAL 负向测试与 fixture 清理修复。

主干 `AdminServiceRoleIsolationIT.allowsPlatformAdminToAssignGlobalRoleToTenantMember` 会临时将 `roleANew.tenant_id` 更新为 NULL、`scope_type='GLOBAL'`；原 `@AfterEach removeFixture` 仅按 `tenant_id IN (tenantA, tenantB)` 删除角色，因此 GLOBAL 测试角色会逃逸租户范围清理。该问题已通过新 PR 修复，不重开 #1673。

### 新 PR #1674

- PR: https://github.com/jake1012wj/onevue-webflux/pull/1674
- Branch: `fix/test-global-role-fixture-cleanup-20261212`
- Base SHA: `517d22628c0de7babda4f2f6d9e1bdb0d9f137e3`
- Head SHA: `060ae2f56a1a3f02f3f37cff878c1bedd1832796`
- 修改：`AdminServiceRoleIsolationIT.java`，+33 行。
- 在 `removeFixture` 删除租户角色前恢复 `roleANew` 到 tenantA/TENANT，且在测试失败/异常时也执行清理。
- 新增合法 GLOBAL 角色由普通租户管理员分配时必须拒绝、原有关联不变且不写 Outbox 的 PostgreSQL IT。
- 静态 diff 检查完成；本地 PostgreSQL IT `NOT_RUN`。
- PR #1674 Run #9980 / ID `48946740836`：当前 `queued`，尚未执行完成；不得标记 PASS。
- Draft、未合并、未部署。

本轮发现属于测试隔离/验收质量问题，不修改生产授权逻辑。


## Outbox Worker 开关配置面复核（2026-12-12 后续）

对 Worker 条件装配与仓库内配置重新逐文件核查，修正“仓库开发配置未声明 Worker 开关”的不完整表述：

- `AuthVersionOutboxWorker` 通过 `@ConditionalOnProperty(prefix="onevue.auth.version.outbox.worker", name="enabled", havingValue="true")` 条件创建；没有 true 时不会创建 Worker Bean。
- `onevue-auth/src/main/resources/application.yml`、`application-local.yml`、`application-dev.yml` 均未声明该开关。
- 仓库 Nacos 开发配置 `doc/nacos/onevue-auth-dev.yaml` 已明确声明：
  `onevue.auth.version.outbox.worker.enabled: ${ONEVUE_AUTH_VERSION_OUTBOX_WORKER_ENABLED:true}`。
  即开发 Nacos 配置默认开启，环境变量可以覆盖。
- 因此开发配置设计默认开启；但实际 Nacos 发布内容/版本、运行环境变量覆盖值、Auth 实例激活 profile 与配置加载结果、Worker 实例数、调度执行日志和 Outbox backlog 均未从目标环境读取，实际运行态保持 `NOT_VERIFIED`。
- 本地 profile 文件没有声明该开关，不能仅凭本地文件推断 Worker 已创建；外部环境变量/配置中心覆盖仍未知。
- 仓库 Nacos 文档中未发现独立 `onevue-auth-prod.yaml`，不能推断生产环境已启用。
- 不直接修改默认值、不部署、不重启；先取得目标环境实际配置与 Worker 运行/积压证据。

关联问题 #1558 最新补充：comment `7647242417`。

## 本轮验收状态

- PR #1674 Run #9980 / ID `48946740836`：最近查询仍为 queued，jobs 为 Unit tests、PostgreSQL integration tests、Alert adapter security smoke，均未开始；不标记通过。
- PR #1674 Head SHA：`060ae2f56a1a3f02f3f37cff878c1bedd1832796`。
- 本地 PostgreSQL Runner：`NOT_RUN`。
- 角色双向竞争测试源码存在，但仍未取得实际运行通过证据。


## 既有 GLOBAL 快照与跨模块旧 JWT 测试覆盖复核（2026-12-12）

全仓测试树复核发现，此前将 GLOBAL 跨租户成员快照和旧 JWT 闭环列为“缺少测试”不准确，主干已有以下测试：

1. `RoleServiceAuthVersionOutboxPostgresIT.globalRoleAuthorizationChangeInvalidatesMembersAcrossTenantsWithNullTenantOutbox`
   - GLOBAL role 的 tenant_id=NULL；
   - 角色成员关系跨 tenant 7/8，且同一用户跨租户关联；
   - 角色授权修改后验证所有受影响用户 auth_version 递增；
   - Outbox event_type 为 `ROLE_PERMISSION`、aggregate_key 为 `role:<id>`、tenant_id 为 NULL；
   - no-op 保存不重复写事件。
2. `RoleServiceAuthVersionOutboxPostgresIT.globalRoleAuthorizationOutboxFailureRollsBackRoleAndAllMemberAuthVersions`
   - 验证 GLOBAL 角色 Outbox 写入失败时角色授权和全部成员认证版本一起回滚。
3. `AuthVersionRevocationCrossModuleIT.outboxWorkerRevokesBffSessionAndGatewayRejectsOldSignedJwt`
   - 真实 PostgreSQL Outbox、Redis、Worker；
   - 断言事件 DELIVERED、Redis authVersion 推进、BFF Session 删除、WebSocket 撤销标记；
   - 同一 Gateway Filter 拒绝旧版本签名 JWT，并放行当前版本 JWT。

### 当前覆盖矩阵（源码覆盖，不代表执行通过）

| 场景 | 已有测试源码 | 真实执行验收 |
|---|---|---|
| 角色权限/成员替换双向行锁竞争 | RolePermissionMembershipRacePostgresIT 两用例 | NOT_VERIFIED |
| GLOBAL 角色跨租户成员快照 | RoleServiceAuthVersionOutboxPostgresIT | NOT_VERIFIED |
| GLOBAL Outbox 失败原子回滚 | RoleServiceAuthVersionOutboxPostgresIT | NOT_VERIFIED |
| Worker→Redis/BFF→Gateway 旧 JWT 拒绝 | AuthVersionRevocationCrossModuleIT | NOT_VERIFIED |
| GLOBAL 普通租户管理员拒绝及测试 fixture 清理 | 新 PR #1674 | CI queued；本地 NOT_RUN |

关联问题 #1558 最新补充：comment `7647252854`。验收策略从“重复补写已存在测试”转为“取得并核验每个已有 IT 的真实本地/在线执行证据，针对实际缺口修复”。


## 菜单数据策略首期 PEP 执行路径与启用门禁复核（2026-12-12）

本轮沿真实调用链复核，不再使用“完全没有查询接入”的旧结论：

### 已接入路径

`AdminServiceImpl.resolveUserQueryScopeSnapshot` → `MenuDataPolicyResourceResolver.resolve(USER_DIRECTORY)` → `MenuDataPolicyExecutionSwitch.verify` → `MenuDataPolicyExecutionPlanFactory.createUserDirectoryConstraint` → `MenuDataPolicySqlPredicateFactory.create` → `AdminServiceImpl.queryUsers` SQL。

- ResourceRegistry 当前只注册 `USER_DIRECTORY`，绑定服务端 path `/system/user`、type=2、permission=`system:user:list`，支持 `ORG_SCOPE`。
- ResourceResolver 使用可信 TenantContext，按服务端菜单资源特征唯一解析；未知、缺失、重复、跨租户或 Schema 不支持均失败关闭。
- 用户列表 SQL 附加固定列名 `e.office_code`、`e.company_code` 的 AND 条件；组织编码只通过 bind 参数传入。
- 列表和 countOnly 使用同一不可变权限快照及相同谓词构建路径。
- 单测已覆盖维度组合、空维度 deny-all、未知字段、非法/重复编码、上限、绑定参数防注入。

### 当前启用阻断点

- V285 `chk_menu_data_policy_disabled CHECK (enabled = FALSE)` 强制数据库持久化策略全部关闭。
- `MenuDataPolicyRepository.save` 创建时固定写 `enabled=FALSE`，更新不改变 enabled。
- `MenuDataPolicyService` 明确只管理配置，未提供启用/发布/停用/回滚接口。
- 服务端总开关默认 false；即使配置 true，也不能绕过数据库约束和 repository 的关闭写入。
- `MenuDataPolicyRepositoryPostgresIT` 已验证租户隔离、revision 乐观锁和数据库拒绝 enabled=true；AdminService 的 PostgreSQL IT 目前没有验证启用策略后的真实列表 SQL 与 count SQL 过滤结果。

### 正确状态与后续实现门槛

准确状态：USER_DIRECTORY 首期 PEP 查询链路已接线，但策略发布/启用门和端到端 SQL 验收未完成；其他业务资源未接入。不能称全系统 ABAC/PBAC 已完成。

下一步先设计可审计状态机（草稿→校验→发布→停用/回滚），并补真实 PostgreSQL enabled policy 的列表/count 一致性、跨租户不可见、空维度 deny-all、非法配置 fail-closed 测试；随后才可安全调整 V285 约束。不得直接删除约束、打开总开关或宣称策略已生效。

关联问题 #1558 最新补充：comment `7647288624`。本轮源码追踪完成，PostgreSQL IT 未执行验收。


## 角色授权分区保存语义复核（2026-12-12）

复核仓库：`jake1012wj/onevue-admin` 主干 RolePage.tsx / api/admin.ts；`jake1012wj/onevue-webflux` 主干 AdminServiceImpl.java / RoleServiceImpl.java。

### 前端交互事实

角色菜单、权限码、机构数据范围是三个互斥弹窗，各自独立提交：
- `PUT /system/role/{id}/menus`
- `PUT /system/role/{id}/permissions`
- `PUT /system/role/{id}/depts`

每次弹窗从同一角色授权树快照取数，单维度保存成功即关闭并失效缓存。用户现有语义允许分次保存各维度；不是一个全量编辑后统一提交的授权表单。

### 后端事务事实

三条写操作各自由 RoleServiceImpl 的 R2DBC `@Transactional(transactionManager="transactionManager")` 管理。菜单/权限码写入角色授权关系并在真实变化时写 ROLE_PERMISSION Outbox；机构数据范围写入机构关联并写 ROLE_DATA_SCOPE Outbox。权限码端点还会触发受影响用户 SessionRevoker。三者事件及撤权传播语义并不完全相同。

### 设计结论

不应为了接口统一而直接合并现有三条 PUT，这会改变当前分区保存语义。兼容的演进方向：
1. 三个分区写端点保留。
2. 统一授权快照 revision/authVersion，三个写端点都携带 expectedRevision，锁定角色后进行版本比较、资源预校验、关系替换、Outbox/audit 原子提交。
3. 并发版本冲突返回明确错误并要求重新读取快照，避免两个管理员用旧快照互相覆盖。
4. 只有未来明确新增“全量授权编辑”工作流时，才新增一次性跨维度事务命令；不破坏当前分区弹窗。
5. 持续保证 BUTTON 只作为 MENU 子节点，不成为平行页面或独立授权主键。

本轮为静态源码审查；revision/authVersion 是否已完整覆盖三个分区写端点仍待核实，不能标记为已实现。
关联问题 #1558 comment `7647321778`。


### 授权 revision 缺口进一步确认

进一步检查 `OnevueRole`、`TenantEntity`、`BaseEntity` 和 `RoleRepositoty.findByIdForUpdate`：
- 三类授权替换已通过 `SELECT ... FOR UPDATE` 锁定角色行，具备同角色写操作串行化。
- 角色实体及父类没有 authorization revision/version 字段；授权树快照和三个 PUT 也没有 expectedRevision。
- 用户 authVersion 用于成员撤权传播，不能代替角色授权快照 revision。
- 因此存在 stale-write 风险：旧快照的后到请求可在等待角色行锁后覆盖前一次授权变更。当前有行锁，但没有旧快照版本冲突检测。

后续需独立的 role authorization revision：读取授权树返回 revision；三个分区 PUT 携带 expectedRevision；在角色行锁内比较，并与授权关系、Outbox/audit 同事务递增；冲突返回稳定错误码，前端重新加载；增加 PostgreSQL stale snapshot 冲突 IT。不得混用 user authVersion，不改 Core login/JWT/TenantContext。
关联问题 #1558 comment `7647333305`。静态审查完成，未提交代码改动，未运行测试。


### 角色授权树跨表读取一致性补充

继续追踪 `AuthorizationResourceTreeService.load(roleId)` 与 DTO：
- 先调用 `getRoleMenuSnapshot(roleId)`，再由 `Mono.zip` 并行读取菜单目录、权限目录、角色权限码、角色机构范围和机构目录。
- 聚合服务未声明覆盖这些读取的统一只读事务，DTO `AuthorizationResourceTree` 没有 revision/snapshotVersion。
- 这意味着并发授权写入可能导致菜单选择状态与权限码/机构范围来自不同时间点；行锁只保护写入，不会自动让多个独立读取组成一致快照。
- 不能简单给当前聚合结果事后附加 revision，也不能未经验证就加 `@Transactional(readOnly=true)`：必须确认 R2DBC 事务上下文传播到所有并行 publisher，并评估 PostgreSQL READ COMMITTED 多语句快照语义。必要时使用 REPEATABLE READ 或单条聚合 SQL。
- 读取端应在一个一致性边界中取 role/menu/permissions/depts 并返回 authorizationRevision；写端 expectedRevision 比较、关系变更、revision 递增、Outbox/audit 原子提交。无实际变化不递增。
- PostgreSQL IT 覆盖读取中并发写、旧快照竞争、无变化不递增、Outbox 失败回滚 revision 和关系。

关联问题 #1558 comment `7647357004`。本轮静态审查，未改代码、未运行测试。


### 角色授权 revision：数据库与事务边界核验（主干静态审查）

- V1 baseline 的 `onevue_role` 无 authorization_revision/version；V8 只增加 sort；当前 migration tree 到 V291，没有既有角色授权 revision migration。
- `OnevueRole`、`AuthorizationRoleResource` 均无 revision 字段。
- 三个分区写入 `assignMenus` / `assignPermissionsAndReportChange` / `assignDataDepts` 都是独立 R2DBC 事务，并通过 `requireManagedRoleForUpdate` 锁角色行。保留三个 API 和各自部分保存语义。
- 角色快照读取 `findRoleMenuSnapshot` 未声明事务，仅读 role + menuIds；`AuthorizationResourceTreeService.load` 后续独立读取 permissionCodes/deptCodes 等，确认不存在统一读取快照。
- 建议新增 `onevue_role.authorization_revision BIGINT NOT NULL DEFAULT 0`（版本号以迁移树实时核验），不复用 user.auth_version。三个写 API 增加 expectedRevision，锁内比较，实际变化时关系、revision、Outbox 同事务递增；无变化不递增。
- 读端将 role/menuIds/permissionCodes/deptCodes 置于一个明确 PostgreSQL 一致性边界；不建议在同一 R2DBC 事务内直接 `Mono.zip` 并行执行多条 SQL，优先顺序读取或单 SQL/CTE 聚合，并用真实 PostgreSQL IT 验证。
- 角色目录/菜单目录/权限目录的变更属于另一层目录快照，需防止目录与已选关系的映射漂移。
- issue #1558 comment `7647394453` 记录本轮结论。仅静态审查，未改业务代码、未执行测试。


### PR #1674 合并与验收状态校准

- PR #1674 已合并，merge commit/current main SHA：`c5a880566489454669cf41bc57b38c05e68e7ff8`。
- 主干 `AdminServiceRoleIsolationIT.java` 已包含 GLOBAL 测试 fixture 清理修复：先把临时 GLOBAL 的 `roleANew` 恢复为 TENANT，再按租户范围清理。
- 关联 Actions Run `48946740836`，head SHA `060ae2f56a1a3f02f3f37cff878c1bedd1832796`，仍 QUEUED；Unit tests / PostgreSQL integration tests / Alert adapter security smoke 均未完成。
- 验收口径：PR MERGED；CI NOT_VERIFIED（queued）；本地 PostgreSQL IT NOT_RUN。不能因代码合并而记 PASS。
- issue #1558 comment `7647406805`。


### 前后端授权保存 API 合同核验

- AdminController 和 Admin API 现有三种 body 形态不同：菜单为 `number[]`，权限码为 `string[]`，机构范围为 `{ officeCodes: string[] }`。
- RolePage 三个 handler 都只传角色 ID 和选择集合；没有传统一快照版本。统一授权树 DTO 也没有 authorizationRevision。
- 保存成功后前端会清理当前缓存，但这只能处理本地缓存，不能阻止另一管理员的旧快照在服务端等待行锁后覆盖新数据。
- 版本元数据不应重构三个 body 或合并接口。建议在 HTTP `If-Match`/ETag 与必填 `expectedRevision` query 参数中择一；优先检查 HTTP helper 对 headers 的支持和 412 错误映射后再定。只采用一种合同。
- 读端 RoleService 应在一个 REPEATABLE_READ 事务中顺序读取 role/menuIds/permissionCodes/deptCodes；避免在同一 R2DBC 连接上 `Mono.zip` 并行发 SQL。目录读取可分层，但不能冒充授权关系快照版本。
- issue #1558 comment `7647436060`。本轮静态审查，未改业务代码、未运行测试。


### revision 元数据传输合同选择

- `src/api/admin.ts` 的 `getData(url, params)` 已支持 query params，`putData(url, body)` 可通过可选 Axios config 扩展。
- 全局请求元数据拦截器只允许固定 X-Client-* 白名单，不应为此扩大公共 header 白名单。
- 建议三个现有 PUT 保持 body 不变，增加必填 `expectedRevision` query 参数：menus body `number[]`，permissions body `string[]`，depts body `{officeCodes:[]}`。
- Controller 以必填 `@RequestParam` 接收；前端三个 handler 从同一个授权树快照取 revision；缺失 revision 不得默认 0 或绕过。
- 冲突使用稳定业务码 `ROLE-AUTHORIZATION-REVISION-CONFLICT`；HTTP status 以 GlobalResponseHandler 实际契约为准。
- 需要前后端同步发布或明确版本兼容策略，不能让旧客户端无 revision 写入。
- issue #1558 comment `7647447718`。本轮合同审查，未改代码、未执行测试。


### 角色授权 revision 开始实施（Backend #1675 / Admin #453）

- Backend Draft PR: https://github.com/jake1012wj/onevue-webflux/pull/1675
- Admin Draft PR: https://github.com/jake1012wj/onevue-admin/pull/453
- Backend V292 新增 `onevue_role.authorization_revision BIGINT NOT NULL DEFAULT 0`，并增加非负约束；该字段与用户 `auth_version` 独立。
- 授权树角色 DTO 将 revision 作为字符串返回，避免 JavaScript 对 64 位整数的精度损失。
- 三个授权 PUT 的请求体保持原状，统一新增必填 `expectedRevision` query 参数。
- RoleService 在角色行锁后校验版本；菜单、权限码、机构范围真实关系变更后递增；no-op 不递增；关系、revision、现有 Outbox 处于同一事务链。
- 兼容旧内部调用签名的默认 revision 为 0；已升级角色不会被旧调用静默绕过。
- 新增 RoleServiceImplTest：覆盖三类 stale revision 拒绝、菜单实际变更递增、菜单 no-op 不递增。
- Admin RolePage 三个独立授权弹窗从同一授权树缓存读取 revision 并传递；检测到业务冲突码时提示重新加载。
- Issue #1558 comment `7647621328`。
- 当前 Backend SHA `e4e29f95875ff3b19020b86a711724343ef2ade6` Run `48948941389` PENDING（无 job 结果）；Admin SHA `6c35f28d5f6e08b7501db64cfea2b239c1aeadd7` Run `48948994562` PENDING（三个 job QUEUED）。
- 本地 Maven/PostgreSQL、前端 lint/typecheck/build 均 NOT_RUN。尚未合并、未部署。
- 待补 PostgreSQL 并发竞争、Outbox 失败回滚和 V292 Flyway 升级集成测试。


### revision 分支最新验收快照

- Backend #1675 最新 SHA `702078b6f51491959b40007f31ab44dc40545d71`，Run `48949161743` PENDING（尚无 job 结果）。
- Admin #453 最新 SHA `6c35f28d5f6e08b7501db64cfea2b239c1aeadd7`，Run `48948994562` PENDING（三个 job QUEUED）。
- revision 已改为字符串 JSON 传输和前端十进制字符串回传，避免 64 位整数经 JavaScript Number 丢失精度。
- Swagger 已注明 expectedRevision 参数和冲突码；测试新增三类 stale revision 拒绝、菜单真实变更递增、菜单 no-op 不递增。
- Issue #1558 comment `7647642897`。
- 本地 Maven/PostgreSQL、lint、typecheck/build 均 NOT_RUN；CI 尚未 PASS；Draft PR 未合并、未部署。


### 最新 revision 分支状态（补充）

- Backend #1675 SHA `ab97c10e25578510855d58de406d956285913962`，Run `48949269425` PENDING（无 job 结果）。
- Admin #453 SHA `7f7ce12c0cd466aaa3bd8963309b54f484971a4e`，Run `48949330653` QUEUED。
- Admin 的 `unwrapEnvelope` 现在保留业务 `msgCode` 属性，RolePage 能可靠识别 revision 冲突，而不依赖国际化 message 文案。
- Backend 旧内部授权保存签名默认 revision=0；已升级角色失败关闭，防止绕过并发控制。
- Issue #1558 comment `7647688344`。本地测试仍 NOT_RUN；CI 未 PASS；PR 未合并、未部署。


### revision 并发验收与快照一致性加固（Backend #1675）

- Backend 最新 SHA：`46fe66f537c0c6cb8430816ea4e7592efd40d692`。
- 新增真实 PostgreSQL 同 revision 并发写入测试：第一个事务在 Outbox 闸门持有角色行锁，第二个事务确认等待锁；首个提交后第二个必须收到 `ROLE-AUTHORIZATION-REVISION-CONFLICT`；最终 revision=1 且关系只包含首个写入。
- PostgreSQL Outbox 成功场景断言 revision 与关系一起提交；Outbox 失败场景断言 revision 回滚为 0；stale revision 场景断言关系/revision/Outbox 均不变化。
- 修正旧内部 RoleService 调用：先在事务内锁角色读取当前 revision，再通过标准写入路径复核，不再固定传 0。
- 角色自身授权属性（角色编码、状态、保护标记、数据范围、业务范围、字段权限）真实变化时递增 revision。
- 授权树聚合读取后复核 revision；并发变化时自动重读一次，持续变化则失败关闭。
- 补齐 PostgreSQL 自定义测试夹具中的 revision 列，并增加授权树重试、角色属性 revision 递增单测。
- Issue #1558 comment `7647862683`。
- 在线 Run `48950334325` 对应 SHA `46fe66f537c0c6cb8430816ea4e7592efd40d692`，当前 PENDING、无 job 结果；本地 Maven/PostgreSQL NOT_RUN。PR 仍 Draft，未合并、未部署。


### 最新代码复核与配套验收状态（2026-12-12 16:09 +08:00）

- Backend PR #1675 最新 head SHA：`46fe66f537c0c6cb8430816ea4e7592efd40d692`；PR 保持 Draft/Open。
- Backend Run `48950334325`：`pending`，Jobs API 返回空数组；CI 未完成，不能记 PASS。
- Admin PR #453 head SHA：`7f7ce12c0cd466aaa3bd8963309b54f484971a4e`；PR 保持 Draft/Open。
- Admin Run `48949330653`：`queued`；Changed admin page standard、Admin page standard unit tests、Typecheck and build 三个 Job 全部 queued。
- 本轮静态复核确认三个授权分区在角色行锁后比较 expectedRevision；实际关系变化与 revision/Outbox 位于同一事务链；no-op 不递增；stale revision 在 no-op 判断前拒绝。
- 授权树读取前后比较 revision，最多重读一次，仍变化则失败关闭。
- 新增 PostgreSQL IT 源码覆盖同版本并发写、Outbox 成功提交、Outbox 失败回滚、stale revision 不改关系/revision/Outbox；测试源码存在不等于测试已通过。
- 前后端 PR 已分别补充代码复核评论：Backend comment `7647945242`，Admin comment `7647945691`。
- 发布约束：Backend 与 Admin 必须协调发布；旧客户端缺少 expectedRevision 时会被拒绝，不能单独部署其中一端。
- 本地 Maven/PostgreSQL、Admin lint/typecheck/unit/build：均 `NOT_RUN`。
- 本轮没有合并、部署、重跑 queued/pending workflow，也未更改 Runner 配置。

### 后端授权 revision 已进入 main 的状态纠正（2026-12-12）

此前记录将 Backend PR #1675 标为 Draft/Open。最新 GitHub API 核验显示 PR #1675 元数据实际为 CLOSED、merged=false；但不能据此推断实现未进入主干：

- `onevue-webflux/main` 当前 SHA：`04962af1115d0f48dca4c37f25e9ba8d600b3041`。
- 该提交标题：`feat(authz): optimistic revision for role authorization writes (#1675)`。
- 该提交为双父提交，父节点分别为原 main `c5a880566489454669cf41bc57b38c05e68e7ff8` 和实现提交 `e4a44b2d91a80d854b01e9c6f2ba28bdef0c50de`；提交文件差异包含 RoleService expectedRevision、OnevueRole revision 字段、AdminController/API、测试夹具与 V292 migration。
- 已直接从 main 读取并确认 `onevue-system/src/main/resources/db/migration/V292__role_authorization_revision.sql` 存在。
- 准确表述：**Backend 实现已进入 main；原 PR #1675 记录为 CLOSED / merged=false（不是 GitHub PR merge 状态）**。
- main SHA 对应 push Run `48950739604`，当前 PENDING，Jobs API 暂无结果；不得记 PASS。
- 原分支 PR Run `48950334325` 仍 PENDING/无 jobs，已不是 main 验收的唯一依据。
- Admin PR #453 仍 OPEN/DRAFT，SHA `7f7ce12c0cd466aaa3bd8963309b54f484971a4e`；与 Admin main 比较 ahead 10、behind 0，涉及 API、HTTP envelope 错误处理和 RolePage 三个文件。
- Admin Run `48949330653` 仍 QUEUED，三个 Job 均未开始。
- Admin PR 评论 `7647981184` 已同步后端主干状态与前后端协调发布门禁。
- 本地 Maven/PostgreSQL 与前端 lint/typecheck/unit/build 均 NOT_RUN；未部署。
### revision PostgreSQL 集成测试覆盖纠偏（2026-12-12）

逐项核对 Backend main 提交 `04962af1115d0f48dca4c37f25e9ba8d600b3041` 的完整文件清单后，纠正此前“新增 PostgreSQL 同 revision 并发写入 / Outbox 回滚 IT 已提交”的记录：

- 提交包含 `RoleServiceImplTest.java` 单元测试增强。
- `RolePermissionMembershipRacePostgresIT.java` 与 `RoleServiceAuthVersionOutboxPostgresIT.java` 仅有既有测试调用新 expectedRevision 签名的适配；未在提交差异中看到新增 revision 专项并发竞争测试方法。
- 完整文件清单没有新增 `RoleAuthorizationRevisionPostgresIT`。因此不能声称本提交新增了同 revision 双写 PostgreSQL 集成测试或 revision+关系+Outbox 原子回滚 PostgreSQL 集成测试。
- 后端生产实现和单元测试已进入 main；数据库并发冲突、Outbox 成功/失败原子性、V292 升级的专门 PostgreSQL 验收仍是待补缺口。
- Issue #1558 纠偏评论：`7647996368`；Admin #453 同步评论：`7647996857`。
- Backend main SHA `04962af1115d0f48dca4c37f25e9ba8d600b3041` Run `48950739604` PENDING、无 Jobs；本地 Maven/PostgreSQL NOT_RUN。
- 后续需新增真实 PostgreSQL IT 并执行，不得把既有锁竞争测试或单元测试当成 revision 专项集成验收。
### 新发现并修复：角色自身授权属性变更漏增 revision（2026-12-12）

逐行复核 main `04962af1115d0f48dca4c37f25e9ba8d600b3041` 的 `RoleServiceImpl.update` 时发现实际缺陷：该方法已计算 `authorizationChanged` 并写入成员 Outbox，但原路径直接保存角色，没有递增 `authorization_revision`。仅修改 dataScope/bizScope/fieldPermissions/status/role code/protected 标记时，旧授权树 revision 可能仍匹配，存在并发一致性漏洞。

已建立修复 Draft PR #1676：
- PR：https://github.com/jake1012wj/onevue-webflux/pull/1676
- Branch：`fix/rbac-role-attribute-revision-increment-20261212`
- Head：`32bc7946b1d298ba9813da3187c2285a66441ae6`
- 授权属性变化时，先调用 `incrementAuthorizationRevision(existing)` 保存 revision，再写角色成员 Outbox；沿用事务链。
- 租户角色和 GLOBAL 角色单元测试增加 revision 由 0 递增到 1 的断言。
- PR 保持 Draft，未合并、未部署；本地 Maven NOT_RUN；该 SHA 暂无 Actions Run。
- Issue #1558 记录评论：`7648028634`。
- 该缺陷说明关系授权 revision 保护不自动覆盖角色自身策略属性更新；需将所有授权属性写入口纳入 revision 变更审计。

### PR #1676 后续测试加固（2026-12-12）

- 最新 Backend PR Head：`a5803af62eefff1371b39c9087f23540e7a20614`。
- 新增非授权字段回归：仅修改角色名称/排序，authorization_revision 从初始 4 保持 4，且不写成员 Outbox。
- 租户角色、GLOBAL 角色授权属性变更测试断言 revision 从 0 变为 1。
- PR #1676 仍为 Draft；CI Run `48951401398` pending，Jobs API 暂无 job 记录；本地 Maven NOT_RUN。
- Issue #1558 追加评论 `7648054828`。
- PostgreSQL revision 专项测试仍缺并发同版本写入冲突、revision+角色属性+Outbox 原子回滚、V292 Flyway 升级验证。

### PR #1676 revision 溢出保护加固（2026-12-12）

- 最新 Backend PR Head：`49e78fd647cf591e4bff455f185234c108ba03c0`，与 main ahead 4 / behind 0。
- 新增测试：revision 为 `Long.MAX_VALUE` 时修改授权属性，必须失败并返回 `ROLE-AUTHORIZATION-REVISION-EXHAUSTED`，不得保存角色或写 Outbox。
- 当前单测覆盖：租户/GLOBAL 角色授权属性变更递增；名称/排序等非授权字段不递增；版本溢出 fail-closed。
- PR #1676 仍 Draft；最新 Head 暂未发现 Actions Run；旧 Run `48951401398` 属于旧 SHA，不作为当前验收证据。本地 Maven NOT_RUN。
- Issue #1558 追加评论 `7648085885`。
- PostgreSQL 同版本并发冲突、Outbox 失败原子回滚、V292 Flyway 升级仍待补专项验收。

### PR #1676 组合授权策略变更回归（2026-12-12）

- Backend PR #1676 最新 Head：`5b4b5d394e9331602a1d54c4a8cdbb26bc173d9f`，与 main ahead 5 / behind 0。
- 新增组合更新测试：业务范围、字段权限、启停状态同时变化时，revision 从 5 递增至 6，仅递增一次；同时校验租户成员 Outbox。
- 现有测试还覆盖租户/GLOBAL 策略变更递增、非授权字段不递增、`Long.MAX_VALUE` 溢出拒绝。
- Issue #1558 评论 `7648118301`。
- 最新 Head 暂未发现 Actions Run；旧 Run `48951579204` 对应前一 Head，不作为最新验收证据。本地 Maven NOT_RUN。
- PostgreSQL 同 revision 并发写、Outbox 失败原子回滚、V292 Flyway 升级仍待补专项验收。PR 保持 Draft，不合并、不部署。

### PR #1676 角色编码与平台保护标记回归（2026-12-12）

- Backend PR #1676 最新 Head：`3ed1f87222240f6211af95777adc65d474c7e6c4`，与 main ahead 6 / behind 0。
- 新增测试：角色编码和平台保护标记同时变化时，revision 从 2 递增到 3，并验证租户成员 Outbox 事件。
- 当前单元测试覆盖租户/GLOBAL 授权属性变化、多策略字段组合变化只递增一次、角色编码/保护标记变化、非授权字段不递增、revision 溢出拒绝。
- Issue #1558 评论 `7648145802`。
- 最新 Head 暂未发现 Actions Run；旧 Run `48951751861` 对应前一 Head，不作为最新验收证据。本地 Maven NOT_RUN。
- PostgreSQL 同 revision 并发写、Outbox 失败原子回滚、V292 Flyway 升级仍待补专项验收。PR 保持 Draft，不合并、不部署。

### 角色授权版本 PostgreSQL 专项测试补齐（2026-12-12）

- 主干最新基线：`bac5c05cb37f63f53e738be04618ee18fa8c2bf9`；角色授权属性变更递增 `authorization_revision` 的生产逻辑已在主干，本轮不重复修改生产代码。
- 此前 Backend PR #1676 已关闭且未合并；基于最新 main 新建 Draft PR #1677：`https://github.com/jake1012wj/onevue-webflux/pull/1677`。
- PR #1677 Head：`895677583f1d7d4749fc72d341d057f81e697b09`；ahead 2 / behind 0；仅修改 `RoleServiceImplTest` 与 `RoleServiceAuthVersionOutboxPostgresIT` 两个测试文件。
- 单元测试新增：多授权属性组合变更只递增一次、角色编码/平台保护标记变更递增、revision 溢出拒绝。
- PostgreSQL IT 新增：角色授权属性、revision、成员 auth_version 与 Outbox 同步提交；Outbox 约束失败时角色属性、revision、成员 auth_version 全部回滚且无残留 Outbox。
- Issue #1558 评论 `7648214186`。
- 最新提交暂未发现 Actions Run；本地 Maven NOT_RUN；PostgreSQL IT NOT_RUN（需具备 `ONEVUE_IT_DB_URL`、`ONEVUE_IT_DB_APP_USER`、`ONEVUE_IT_DB_APP_PASSWORD` 的本地 runner）。PR 保持 Draft，不合并、不部署。

### GLOBAL 角色 no-op 授权版本稳定性补充（2026-12-12）

- Backend PR #1677 最新 Head：`012911c763a2b8585224881520fa4acda91fec68`，与 main ahead 3 / behind 0；只修改两个测试文件。
- 在 `RoleServiceAuthVersionOutboxPostgresIT.globalRoleAuthorizationChangeInvalidatesMembersAcrossTenantsWithNullTenantOutbox` 中补充 no-op 后断言：`authorization_revision` 保持 1，成员 auth_version 仍为 4/9，Outbox 事件数仍为 2。
- 既有 PostgreSQL 新增用例覆盖授权属性/revision/auth_version/Outbox 原子提交，以及 Outbox 约束失败时全部回滚。
- Issue #1558 评论 `7648247491`。
- 前一 SHA `895677583f1d7d4749fc72d341d057f81e697b09` 的 Run `48952258737` 仍 QUEUED；最新 SHA 暂无 Actions Run。本地 Maven 与 PostgreSQL IT 均 NOT_RUN。PR 保持 Draft，不合并、不部署。

### 授权版本并发冲突与 V292 迁移验收代码补充（2026-12-12）

- Backend PR #1677 最新 Head：`93703a04a8629732650bbf4280b008c9916b7f9e`，基于 main `bac5c05cb37f63f53e738be04618ee18fa8c2bf9`，ahead 6 / behind 0；仅修改 4 个测试文件，生产代码未改动。
- `RolePermissionMembershipRacePostgresIT.concurrentPermissionWritesWithSameExpectedRevisionRejectTheStaleWriter`：两个事务使用相同 expectedRevision；首事务在真实 Outbox 写入后通过闸门保持角色行锁，第二事务通过 `pg_stat_activity` 确认正在等待同一行锁；释放首事务后，第二事务预期收到 `ROLE-AUTHORIZATION-REVISION-CONFLICT`，并验证最终 revision/关系/Outbox 只变更一次。
- `FlywayMigrationIT.assertRoleAuthorizationRevisionSchema`：验证 V292 的 BIGINT、NOT NULL、默认 0、非负 CHECK 约束，以及迁移前历史角色的 revision 初始化为 0、无 NULL/负值。
- 保留角色授权属性变更 Outbox 原子提交、约束故障回滚、GLOBAL no-op 稳定性和单元边界测试。
- Issue #1558 评论 `7648301053`。
- Actions Run `48952671432` PENDING，Jobs API 暂无任务明细；本地 Maven NOT_RUN，PostgreSQL IT NOT_RUN。PR 保持 Draft，不合并、不部署。

### 三个授权分区的 revision 断言补强（2026-12-12）

- Backend PR #1677 最新 Head：`2e11e71d8594a1bfb51049c9e53cd30dccb2341a`，基于 main `bac5c05cb37f63f53e738be04618ee18fa8c2bf9`，ahead 8 / behind 0；4 个测试文件，生产代码未改动。
- `RoleServiceImplTest` 现分别断言菜单、权限码、机构范围真实授权变化后，持久化角色的 `authorization_revision` 均递增到 1。
- 新增 `allAuthorizationPartitionsRejectStaleRevisionBeforeMutation`：三个分区以过期 revision 调用时均返回 `ROLE-AUTHORIZATION-REVISION-CONFLICT`；验证关系删除/插入未发生，Outbox 未写入。
- 同时保留 PostgreSQL 相同 expectedRevision 双事务锁竞争测试、Outbox 原子提交/回滚测试、GLOBAL no-op 和 V292 Flyway 迁移断言。
- Issue #1558 评论 `7648354433`；PR #1677 保持 Draft。
- 前一 Head Run `48952671432` PENDING 且 Jobs API 无任务明细；最新 Head 暂无对应 Actions Run。Maven NOT_RUN，PostgreSQL IT NOT_RUN。

### 新 PR #1678：迁移断言修正与并发验收分支重建（2026-12-12）

- 原 Backend PR #1677 已关闭且未合并；未重开。基于最新 main `8b41417bfe677b6483899442e2a3b66532e8f575` 创建新分支 `test/rbac-revision-hardening-20261212` 和 Draft PR #1678。
- 新 PR URL：https://github.com/jake1012wj/onevue-webflux/pull/1678；Head `2b20c534b3456543775173c03bf19b43003f15ef`，ahead 3 / behind 0，3 个测试文件，生产代码未修改。
- 复核 FlywayMigrationIT：`assertRoleAuthorizationRevisionSchema` 已在增量升级成功后调用；历史角色 fixture 对应 ID 1、2、990003、990004。修正 PostgreSQL 约束目录查询 SQL，将保留字/错误别名统一为 `pg_constraint c`，并用 `c.conrelid/c.conname/c.oid`。
- 承接菜单、权限码、机构范围三分区 revision 增量断言与 stale revision 拒绝测试；承接双事务相同 expectedRevision 行锁竞争测试。
- Issue #1558 评论 `7648410633`。
- 新 Head 暂无 Actions Run；本地 Maven NOT_RUN，PostgreSQL IT NOT_RUN。旧 PR #1677 的 Run 不作为新 PR 验收依据。PR #1678 保持 Draft，不合并、不部署。

### PR #1678 最新补强：过期版本必须跳过授权关系读取（2026-12-12）

- 最新 Head：`d851ffb07533f63808b2153319386d34b6fb8b26`，基于 main ahead 4 / behind 0，3 个测试文件，生产代码未修改。
- 在 `RoleServiceImplTest.allAuthorizationPartitionsRejectStaleRevisionBeforeMutation` 中，除验证三个授权分区的 stale revision 均返回 `ROLE-AUTHORIZATION-REVISION-CONFLICT`、不执行删除/插入、不写 Outbox 外，新增 `never()` 断言：不查询菜单关系、权限码关系、机构范围关系。确保版本校验发生在任何授权关系集合读取之前。
- PR #1678 描述已同步最新 SHA 与验收状态；链接：https://github.com/jake1012wj/onevue-webflux/pull/1678。
- 最新 SHA Actions Run `48953447088` PENDING，Jobs API 暂无明细；上一 SHA Run `48953238230` 仍 QUEUED，不得作为最新 SHA 验收结果。Local Maven / PostgreSQL IT NOT_RUN。
- Issue #1558 评论 `7648463293`。PR 保持 Draft，不合并、不部署。

### PR #1678 验收状态纠正与静态复核（2026-12-12）

- 复核 PR #1678 仍为 OPEN / Draft / 未合并，Head SHA `d851ffb07533f63808b2153319386d34b6fb8b26`，与当前 main 比较 ahead 4 / behind 0；仍仅修改三个测试文件，生产代码未修改。
- 最新 Head 对应 Actions Run `48953447088` 状态为 `PENDING`，Jobs API 当前返回空数组；前一 Head 的 Run `48953238230` 仍 QUEUED，不作为最新 Head 的验收证据。
- 发现 PR 描述中的“最新 Head 当前暂无 Actions Run”已过时，已更新 PR #1678 描述，改为准确记录 Run PENDING、Jobs 暂无结果。
- 静态复核 RoleServiceImpl：三个授权分区写操作均在角色行锁后校验 expectedRevision；角色自身授权属性变化递增 revision 并写成员 Outbox；角色权限/成员替换使用同一角色锁保护成员快照。
- FlywayMigrationIT 的 V292 断言覆盖 BIGINT、NOT NULL、默认 0、命名非负 CHECK、历史角色初始化为 0，以及无 NULL/负值。
- 本地 Maven / PostgreSQL IT 仍为 `NOT_RUN`；Run PENDING 且 Jobs 为空，不得标记 PASS。PR 保持 Draft，不合并、不部署。


### Admin 角色授权 revision 前端 PR #453 合并状态复核（2026-12-12）

- GitHub PR API 已确认 Admin PR #453 状态 CLOSED、merged=true；合并提交/Head SHA：`7f7ce12c0cd466aaa3bd8963309b54f484971a4e`。
- 当前 Admin main 为 `d0b919c9be18f139c2f3aadba9dee05010c81d5d`；比较显示该前端提交已包含在 main（head 相对 main ahead 0、behind 3）。
- 对应 CI Run `48949330653`：Changed admin page standard Job 已 SUCCESS；Admin page standard unit tests、Typecheck and build 仍 QUEUED。不能据此宣称前端全量 CI 通过。
- 后端配套 PR #1678 仍 OPEN / Draft，Head `d851ffb07533f63808b2153319386d34b6fb8b26`，ahead 4 / behind 0；Run `48953447088` 仍 PENDING，Jobs API 空数组。
- 前后端尚未完成联合验收；本地前端 lint/typecheck/unit/build 与本地 Maven/PostgreSQL IT 均 NOT_RUN。不得部署。


### 2026-12-12 加强复核：用户授权变更 Outbox 已进入主干，修正 #1559 旧结论

- Backend main 复核 SHA：`8b41417bfe677b6483899442e2a3b66532e8f575`。
- `AdminServiceImpl.assignRoles` 已通过 `replaceRolesAndRecord` 在用户行锁保护下比较角色集合；真实变更才替换 `onevue_user_role` 并写 `USER_ROLE_ASSIGNMENT` Outbox。
- `AdminServiceImpl.saveUserDataPermissions` 已在事务中锁用户、比较规范化前后四维数据范围；真实变更才替换 `onevue_user_data_scope` 并写 `USER_DATA_SCOPE` Outbox。
- 因此 #1559 早期“上述两个入口未见 authVersion bump/outbox”的历史源码结论已经过期，本次 issue 评论已明确更正，不能继续按旧结论重复开发。
- `AuthVersionStore.set` 已通过 `AuthVersionProjectionStore.advance` 单调推进 Redis 投影；`AuthVersionFilter` 对普通 JWT 缺少 userId/authVersion 时拒绝放行，Redis key 缺失 fail-closed，Redis 故障返回 503。
- 剩余重点：角色权限变更后逐用户 BFF session revoke 与 JWT 版本撤权的边界；Outbox 投影重试/积压和 Redis 清空重建；user-global 版本跨租户影响；过滤器公开/受保护路径与 Redis 故障测试。
- Admin PR #453 已合并；其历史本地验收记录显示 SHA `0f9468f5f3da3587635652e74b322d53d526ceaf` 的标准检查、18/18 页面规范单测、5/5 RBAC catalog 单测、lint/build 均退出码 0。但该 SHA 不是当前 Admin main，也不是 PR #453 合并后完整树；对应 artifacts 后被清理，故只能作为历史 SHA 的本地验收证据，不能替代当前主干验收。
- 当前 Admin PR #453 CI Run `48949330653` 页面规范 Job SUCCESS，其余 unit tests 与 typecheck/build 仍 QUEUED；Backend #1678 Run `48953447088` PENDING，Jobs API 暂无结果；本地后端 Maven/PostgreSQL IT NOT_RUN。
- 本轮未修改产品代码、未重复触发同 SHA CI、未合并/部署。Issue #1559 评论 `7648599597`。


### PR #1678 并发验收覆盖边界澄清

- 当前真实 PostgreSQL 两事务竞争测试只覆盖权限码分区 `assignPermissionsAndReportChange`；菜单、机构范围目前覆盖 stale revision 单元测试，不应描述成已完成真实数据库并发验收。
- 已在 PR #1678 留言 `7648606671`，明确要求后续补菜单与机构范围 PostgreSQL 并发竞争用例，或提供经过审查的共用锁/版本校验集成证据。
- 该差异属于真实覆盖缺口，不改变当前 PR 代码；CI 仍 PENDING，本地 Maven/PostgreSQL IT NOT_RUN。


### 2026-12-12 合并后主干状态刷新（PR #1678）

- Backend PR #1678 已合并；merge commit 与 Backend main 当前 HEAD 均为 `1334cdc0ce633c770491754e61e5b949f3d459b0`。此前“OPEN / Draft”的记录已过期。
- PR #1678 描述已更新为合并后事实，保留实现范围和验收边界；更新结果确认 state=closed、merged=true。
- 合并后 main push Run `48954178214`，Head SHA 精确匹配 merge commit，当前 PENDING，Jobs API 返回空数组；不能将旧 PR Run `48953447088` 代替 main push 验收。
- Admin PR #453 同样已合并；Admin main 当前 `d0b919c9be18f139c2f3aadba9dee05010c81d5d`。Run `48949330653` 页面规范 Job SUCCESS，单元测试与 Typecheck/Build 两个 Job QUEUED。
- #1678 合并内容仅修改 3 个测试文件，生产代码未修改。三个授权分区 stale revision 单元测试覆盖；真实 PostgreSQL 两事务竞争仅覆盖权限码分区；V292 迁移断言已进入测试源码但尚未有运行证据。
- 本地 Maven/PostgreSQL IT NOT_RUN；前端当前主干本地完整验收 NOT_VERIFIED。合并不等于验收通过或部署。
- Issue #1558 已更新评论 `7648635644`；Issue #1464 已更新评论 `7648636046`。
- 下一步：取得精确 main SHA CI Job 结果；补菜单与机构范围 PostgreSQL 并发竞争；继续验证用户角色/数据范围 Outbox、JWT/BFF/Redis 撤权和 GLOBAL/TENANT 隔离。


### 2026-12-12 Admin MenuPage 当前主干复核（资源树与未关联权限治理）

- Admin main：`d0b919c9be18f139c2f3aadba9dee05010c81d5d`；`src/pages/admin/MenuPage.tsx` blob SHA `4f665b3e8229d2b5c75daa57b13d274bbb1d1ddb`。
- `MenuManagement.loadMenus()` 单次调用 `fetchAuthorizationResourceCatalog()`；该响应包含 menus、unmappedPermissions、menuDataPolicySummaries，不再用三次目录请求拼装菜单/权限/数据策略摘要。
- `PermissionPage` 只接收 unmappedPermissions；明确无独立按钮创建入口（`canCreate=false`），只治理历史上尚未关联菜单按钮节点的权限。正常 BUTTON 仍以菜单 type=3 子节点表达。因此这不是按钮权限重新拆页的设计缺陷，而是历史 unmapped 权限治理工作尚未完成。
- 当前 menu data policy summary 跟随资源树同一请求返回；摘要返回不等于执行已启用，USER_DIRECTORY 执行开关/disabled 限制仍需单独验收。
- Issue #1464 已更新评论 `7648651873`，澄清上述架构边界，避免重复创建“移除独立按钮权限页”任务。
- Backend main `1334cdc0ce633c770491754e61e5b949f3d459b0` 的 push Run `48954178214` 仍 PENDING，Jobs API 空；Admin Run `48949330653` 当前页面规范 Job SUCCESS、Admin page unit tests IN_PROGRESS、Typecheck/Build QUEUED。
- 本地 Maven/PostgreSQL IT NOT_RUN；Admin 当前 main 本地完整 lint/typecheck/build NOT_VERIFIED。


### 2026-12-12 撤权链路与 MenuPage 资源树二次源码复核

#### 用户级授权变更 Outbox

Backend `AdminServiceImpl.java` blob SHA `23e1551fc912c5171e83e7440503f25aa625f83f`：

- `assignRoles` 在 `@Transactional` 内锁定用户、校验成员关系和目标角色 scope/status/protected，实际关系变化才替换并写 `USER_ROLE_ASSIGNMENT` Outbox。
- `saveUserDataPermissions` 在主 transactionManager 内锁定用户、规范化 scope 并比较；仅实际变化才替换 `onevue_user_data_scope` 并写 `USER_DATA_SCOPE` Outbox。
- 角色权限码变更由 `RoleServiceImpl.assignPermissionsAndReportChange` 事务处理；实际关系变化、authorization_revision 递增和成员 Outbox 写入在同一事务链。
- 因此 Issue #1559 旧正文声称上述用户级入口“未见 Outbox”的判断过期。Issue #1559 新评论 `7648684146` 已修正：剩余重点是 worker 运行时启用、事件 DELIVERED/积压/重试/死信告警、旧 JWT/BFF 会话实效和 user-global 跨租户撤销边界。
- `AuthVersionStore.set` 使用 `AuthVersionProjectionStore.advance` 单调投影；Gateway `AuthVersionFilter` 缺 claim / Redis key 缺失 fail-closed，Redis 故障 503；Outbox Worker 只有 enabled=true 才装配，投影及 BFF（启用时）撤销成功后 ACK，失败重试/死信。运行时配置及事件积压仍 NOT_VERIFIED。
- 本轮未执行 Maven/PostgreSQL/Redis/BFF 运行验收：NOT_RUN。

#### MenuPage 当前实现

Admin `src/pages/admin/MenuPage.tsx` blob SHA `4f665b3e8229d2b5c75daa57b13d274bbb1d1ddb`：

- `loadMenus()` 单次请求 `fetchAuthorizationResourceCatalog()`，从同一响应读取 menus、unmappedPermissions、menuDataPolicySummaries。
- 菜单表显示 data policy 的 schemaKey/revision 摘要，但这不等于策略节点完整编辑能力或执行开关启用。
- `PermissionPage` 仅治理历史 unmapped 权限，不提供独立按钮创建入口；正常 BUTTON 仍为菜单 type=3 子节点。
- 旧 `fetchAllMenus()` / `fetchAllMenusPage()` API 定义仍存在，不代表 MenuPage 当前调用它们。
- 当前剩余差距：历史 unmapped 清理/审计、菜单级策略配置与执行生命周期、后端资源树的父子关系/租户/permission 唯一性验证。
- Issue #1464 新评论 `7648684588` 已修正旧正文与当前 main 不一致的问题。

#### CI 状态（刷新后）

- Backend main merge SHA `1334cdc0ce633c770491754e61e5b949f3d459b0` push Run `48954178214` 仍 PENDING，Jobs API 空。
- Admin main SHA `d0b919c9be18f139c2f3aadba9dee05010c81d5d` push Run `48951168049` QUEUED；PR #453 Run 页面规范 Job SUCCESS、单测 IN_PROGRESS、Typecheck/Build QUEUED。
- 不重复触发同 SHA 的 CI；未运行本地验收仍 NOT_RUN / NOT_VERIFIED。


#### 撤权测试源码覆盖盘点（执行状态仍独立）

- `RoleServiceAuthVersionOutboxPostgresIT.java` blob SHA `8a9a47a036b35f071d56c26dd9146dd5ee9ea125` 当前包含 14 个 PostgreSQL IT 方法：GLOBAL/TENANT 成员版本传播、角色权限/菜单/机构范围/成员关系/授权属性变更与 Outbox 原子性、no-op 幂等、Outbox 插入失败事务回滚。
- `AuthVersionFilterTest.java` blob SHA `07ad5780077756819fce86ad61fef439a14dc6fd` 当前包含 6 个 Gateway 单测：缺 userId/authVersion、Redis key 缺失、匹配放行、Redis 故障 503、非托管认证上下文下游单次执行。
- 两组测试源码已存在，但本轮没有执行 Maven/PostgreSQL/Gateway 测试，均 NOT_RUN；源码存在不等于 PASS。
- 待补/需真实环境证明：Outbox Worker + Redis + BFF 会话完整交付/重试/死信；跨服务旧 JWT 实际拒绝；user-global authVersion 的跨租户过度撤销是否为既定产品语义。
- Issue #1559 补充评论 `7648695210`。


### 2026-12-12 补齐菜单/机构 revision 真实 PostgreSQL 并发测试（Draft PR #1679）

- 新建 Backend Draft PR #1679：`test(authz): add PostgreSQL menu and dept revision races`。
- Base SHA `1334cdc0ce633c770491754e61e5b949f3d459b0`；Head SHA `7d27543cc7a9bcac888cb5093c451609891aa77d`；PR URL `https://github.com/jake1012wj/onevue-webflux/pull/1679`。
- 单文件测试改动，新增两个真实 PostgreSQL IT：菜单授权和机构范围授权均由真实 RoleServiceImpl/RoleRepositoty、R2DBC 事务执行；首事务在真实 Outbox INSERT 后保持未提交并持有角色行锁；第二事务用 pg_stat_activity 确认等待；首事务提交后第二事务应 stale revision conflict。
- 两测试断言最终 authorization_revision=1、对应授权关系仅一条、对应 Outbox 仅一条；没有修改生产代码、迁移或认证/租户核心逻辑。
- PR 目前 Draft；Head SHA 的 pull_request workflow runs 查询为空，本地 PostgreSQL IT NOT_RUN。需要 CI/本地执行验证 fixture 与 SQL，不可视为 PASS。
- Issue #1558 评论 `7648763399`；PR #1679 review 边界评论 `7648763803`。


#### PR #1679 精确 SHA CI 运行状态

- Run `48955164094`，event=pull_request，Head SHA `7d27543cc7a9bcac888cb5093c451609891aa77d`，status=queued，conclusion=null。
- Jobs：PostgreSQL integration tests queued；Unit tests queued；Alert adapter security smoke queued。
- PR #1679 仍 Draft/open/mergeable；不合并。当前 queued 不是 PASS；本地 PostgreSQL IT NOT_RUN。
- Issue #1558 评论 `7648770024` 已同步精确 Run 与 Job 状态。


### 2026-12-12 后续复核：PR #1679 测试夹具与菜单数据策略边界

- PR #1679 当前 `open` / draft=`true` / mergeable=`true`，Head SHA `7d27543cc7a9bcac888cb5093c451609891aa77d`。
- 最新 workflow Run 查询：`48955164094` queued/no conclusion。
- Run 48955164094 Jobs：`Alert adapter security smoke` queued/no conclusion; `PostgreSQL integration tests` queued/no conclusion; `Unit tests` queued/no conclusion。仍未执行完成，不是 PASS。
- 进一步对照主干源码：菜单测试 stub 对应 `OnevueMenuRepository.findVisibleForUpdateByIds` 的真实两参数接口，状态字段继承自 BaseEntity；机构测试使用真实 `findExistingOfficeCodesInTenant` 查询（status='0'、租户条件、FOR UPDATE）。授权服务在两个分区分别调用 `recordRoleMemberChanges`，事件类型分别为 `ROLE_PERMISSION` 与 `ROLE_DATA_SCOPE`，测试闸门通过真实 `AuthVersionOutboxProducer.recordUserChanges` 在 INSERT 后暂停。仍需 CI 实际执行确认完整夹具和 SQL。
- Admin MenuPage 主干只读取 `menuDataPolicySummaries` 并展示 schemaKey/revision 摘要；未见编辑/发布/停用/审计/回滚交互。Backend application.yml 中 `ONEVUE_SYSTEM_MENU_DATA_POLICY_EXECUTION_ENABLED` 默认 false；实际 Nacos 运行态 NOT_VERIFIED。Issue #1464 评论 `7648859807` 已记录，要求保持默认关闭并先设计完整生命周期。
