# RBAC Phase A：不依赖角色的统一资源目录单次读取

## 关联任务

- Backend Issue：[#1464](https://github.com/jake1012wj/onevue-webflux/issues/1464)
- Backend PR：[#1476](https://github.com/jake1012wj/onevue-webflux/pull/1476)
- 目标：先提供管理端不带 roleId 的统一只读资源目录，作为菜单管理与后续角色授权统一树的 Phase A 增量。

## 精确源码版本

- 仓库：`jake1012wj/onevue-webflux`
- 基线 main：`4a8d804acd70f8c7654de7958e60b6f71a0729be`
- 分支：`feat/rbac-resource-catalog-phase-a-20261207`
- 当前 HEAD：`83c6ea86480e35372d38557d11b7c879450d6f7e`
- PR：OPEN / Draft，未合并。
- PR compare：基于 main 的 4 个文件差异；PR 当前提交数以 GitHub 元数据为准。

## 本批实现

### 新接口

`GET /system/authorization/resource-tree`

返回独立的 `AuthorizationResourceCatalog`，不使用 `role=null` 伪装角色授权快照。目录包含：

- 当前租户菜单目录及按真实 `parentId` 组装的按钮子节点；
- 未映射到菜单按钮节点的历史权限目录，作为兼容孤儿保留；
- 当前租户机构目录；
- 各数据类别的真实作用域说明。

### 数据来源与隔离

聚合复用既有服务与仓储：

- `OnevueMenuRepository.findAllList(tenantId)`
- `AdminService.listPermissions()`
- `AdminService.listOffices()`

已核对 `AdminService.listPermissions()` 通过 `TenantContext.requireTenantId()` 调用权限服务；`listOffices()` 通过当前租户 ID 查询机构。菜单查询显式使用当前租户 ID。没有新增 SQL，也没有绕过已有 tenant predicate。

接口要求同时具备 `system:menu:list`、`system:permission:list`、`system:office:list`，不额外要求角色列表权限。

### 测试增量

新增 `loadsTenantCatalogWithoutLoadingRoleGrants`，覆盖：

- 当前租户菜单和 type=3 按钮按父子关系组装；
- 资源目录初始状态不包含角色选中授权；
- 已映射按钮权限不重复出现在孤儿权限列表；
- 未映射历史权限保留并标记未选中；
- 机构目录同次返回并标记未选中；
- 不触发角色快照、角色菜单、角色权限码、角色机构范围查询。

测试已编写，尚未执行。

## 重要边界：菜单级数据权限尚未实现

当前实体与存储模型中没有可证实的 `menuId -> dataScope` 持久化绑定。角色实体持有 `dataScope`、`bizScope`、`fieldPermissions`，数据范围当前真实作用域仍为 `ROLE`；租户级 ownerless visibility 和用户级数据范围是独立模型。

因此本批不把角色级数据策略伪装成菜单级配置，也未新增虚构的策略 schema、字段注册表或数据库关系。下一阶段需要先评审服务端策略注册表、resourceKey-policy 绑定模型、迁移、租户隔离和领域查询执行约束。

## 尚未交付

- 稳定 `resourceKey/resourceType` 与版本化 revision；
- 服务端 data-scope schema registry、field resource registry；
- 菜单/按钮/数据范围/组织/字段授权的 revisioned PUT 原子写入；
- 并发冲突、全量预校验、回滚和审计；
- 当前登录用户有效授权统一快照；
- Admin MenuPage/RolePage 单次 GET/PUT 切换；
- 生产按钮节点映射覆盖率与历史孤儿权限治理。

旧接口和 Admin 旧交互保持不变，避免后端契约未完整前破坏现有功能。

## 验收状态

- GitHub 源码差异与租户数据路径静态复核：已执行。
- 新增定向 JUnit：已编写，未执行。
- Hosted Run #9063 / ID `47802099620`：pending；尚无可读取的 Job 结果。
- Maven 编译、定向 JUnit、Controller HTTP 权限矩阵、PostgreSQL 跨租户测试、Local Runner：`NOT_RUN`。
- 不将代码已提交、测试已编写或 CI pending 记为 PASS。
- PR 保持 Draft，不自动合并。


## Phase 0 深入核对补充（2026-12-07）

此前“数据范围仍为 ROLE”需要更精确地区分作用域层次。进一步读取 main 精确源码后确认：

- `onevue_role.data_scope`、`biz_scope`、`field_permissions` 是角色级策略字段；`RoleRepositoty.findDataScopesByUserId/findFieldPermissionsByUserId/findBizScopesByUserId` 按用户已分配角色聚合。
- `onevue_role_dept` 通过 `RoleRepositoty.findDeptCodesByRoleId` 保存角色自定义机构集合，写入时按 tenant_id 校验机构。
- `onevue_user_data_scope`（V50）是用户级数据范围，维度包括 OFFICE、COMPANY、USER、ROLE。
- `onevue_data_policy`（V54）是租户级无归属数据可见策略，取值 DENY / ADMIN / TENANT。
- V51/V53/V54 的 `onevue_data_scope_visible` 函数及文件、消息、CMS 的归属字段/触发器承担了部分真实数据过滤；它们不是菜单级策略绑定。
- `onevue_menu` 的 `type`、`permission`、`parent_id` 是当前菜单/按钮目录来源；`onevue_role_menu` 保存菜单授权，`onevue_role_permission` 保存权限码授权。
- 当前仍没有可证实的 `menu_id -> policy/schema` 关系。因此不能把 V50 用户范围或 V54 租户策略误称为菜单级数据权限。

### 发现的现有写入风险（需单独核心变更审批）

当前 `RoleServiceImpl.assignMenus` 先从请求 ID 中筛选当前租户可见菜单，再删除全部旧菜单授权并插入筛选后的 ID；非法或越租户 ID 会被静默丢弃，而不是拒绝整个请求。

当前 `RoleServiceImpl.assignPermissions` 先过滤不存在/不可见权限码，再删除旧授权并写入过滤结果；请求中无效码被静默忽略。

当前 `RoleServiceImpl.assignDataDepts` 对机构编码去重、限量并过滤租户外/不存在机构，再删除旧授权并写入有效项；非法项同样被静默忽略。

这三个路径属于授权核心写入。后续应按“先校验全部请求、发现任何非法项整体拒绝、再在单一事务中替换”的方式修复，必须补充事务回滚、跨租户、重复项、并发和历史兼容测试；本次未修改这些方法。

### 数据模型方案约束

- 不修改 V1-V54 等已发布历史迁移；只追加新版本迁移。
- 旧角色字段和旧关系在迁移观察期保留，不能将旧 role.data_scope 无依据地复制给每个菜单。
- 菜单/按钮目录继续以 `onevue_menu` 为来源；历史权限码继续以 `onevue_permission` / `onevue_role_permission` 为兼容来源。
- 新菜单级策略绑定必须使用服务端注册的策略 ID 与参数 schema，不能接收 SQL、字段名或任意表达式。
- 新写入必须记录 revision 和审计；乐观锁冲突返回明确冲突，不允许覆盖并发变更。


## Phase A 补强：完整租户菜单目录（Backend PR #1477）

- PR：https://github.com/jake1012wj/onevue-webflux/pull/1477
- 基线 main：`34992b65943d189b361f2076a3a76f252fe243f3`
- 分支：`fix/rbac-complete-menu-catalog-20261207`
- HEAD：`1098f009b756acfeee8503755df2746a0f3e355b`
- 3 commits ahead / 0 behind；3 个文件。
- 发现 `OnevueMenuRepository.findAllList(tenantId)` 从 `parent_id=0` 开始递归，孤儿父级/不可达节点在 SQL 层就会被丢弃，DTO 树构建器无法再将其作为根节点兼容处理。
- 新增 `findAllForTenant(tenantId)`：按 GLOBAL 或当前 tenant_id 一次查完整未软删除菜单，不从根节点递归；资源目录和角色授权快照读取改用该方法。
- 新增缺失父级菜单服务测试，确保节点可到达树构建器并按兼容规则保留。
- SQL 租户过滤和软删除过滤静态复核已执行；新增 JUnit 未执行，Maven/PG/Local Runner 均 `NOT_RUN`。
- PR #1477 OPEN / Draft；不自动合并。


## 最新验收状态更正（2026-12-07 10:49 UTC）

- 旧 Phase A HEAD `83c6ea86480e35372d38557d11b7c879450d6f7e` 的 Hosted Run #9063 / ID `47802099620` 已从 pending 变为 `completed / cancelled`；Jobs API 返回空数组。此结果既不是 PASS，也没有可读取的失败步骤。
- 完整租户菜单目录修复 PR #1477 的精确 HEAD `1098f009b756acfeee8503755df2746a0f3e355b` 触发 Run #9067 / ID `47803768131`，当前 `queued`。PostgreSQL integration tests（Job `146576245145`）、Unit tests（Job `146576245628`）、Alert adapter security smoke（Job `146576245794`）均 queued，尚无执行步骤。
- 本地 Maven/JUnit/PostgreSQL/Local Runner 仍 `NOT_RUN`。
- PR #1477 保持 OPEN / Draft。


## PR #1477 最新提交补充

- PR #1477 最新 HEAD 已推进到 `558dd9dce18eda439871b5aeeea49e2d31569878`，4 commits ahead / 0 behind，4 个文件。
- 在缺失父级服务测试之外，补充 `AuthorizationMenuResourceTest.rejectsNullMenuEntry`，覆盖空节点拒绝。
- Run #9067 / ID `47803768131` 对应前一 SHA `1098f009b756acfeee8503755df2746a0f3e355b`，不能作为最新 HEAD 证据；最新 SHA 尚未检索到 Hosted workflow run。
- 最新 JUnit/Maven/PG/Local Runner 仍 `NOT_RUN`。


## 主线集成与 PR 拆分状态更正（2026-12-07）

进一步核对 Git 提交图后确认：完整租户菜单目录修复已进入 Backend main，提交为 `cd670a725211ecc182db2a067272bd2b9a2ddce2`，提交说明为 `fix(rbac): keep full tenant menu catalog and reject orphans (#1477)`，父提交包含原修复分支 HEAD `1098f009b756acfeee8503755df2746a0f3e355b`。该提交实际包含仓储、服务和服务测试三个文件的修复。

原 Backend PR #1477 的分支后来又多出空节点拒绝测试 8 行，导致 PR 与 main 分叉。为避免把已集成的核心变更重复展示：
- PR #1477 已关闭（GitHub 元数据 `merged=false`，故不称其为 PR merged）；核心代码集成依据是 main 上的提交 `cd670a725211ecc182db2a067272bd2b9a2ddce2`。
- 空菜单节点拒绝测试单独拆到 Backend Draft PR #1478：https://github.com/jake1012wj/onevue-webflux/pull/1478
- PR #1478 基线 main `cd670a725211ecc182db2a067272bd2b9a2ddce2`，HEAD `8d2ad661212f03b2ca431c17e7cb98de703b7172`，1 commit ahead / 0 behind，1 个测试文件新增 8 行。
- PR #1478 新增测试尚未执行；最新 SHA 暂无 Hosted Run；Maven/JUnit/Local Runner 均 `NOT_RUN`。

PR #1477 原分支最新 SHA `558dd9dce18eda439871b5aeeea49e2d31569878` 的 Run #9068 / ID `47804131815` 为 `pending` 且 Jobs API 0 个；该 run 不能作为 PR #1478 新 SHA 的验收证据。


## 最新 CI 证据补充（2026-12-07）

- Backend 主线集成提交 `cd670a725211ecc182db2a067272bd2b9a2ddce2` 的 Run #9069 / ID `47805039258`：`pending`，Jobs API 0 个。
- Backend Draft PR #1478 精确 HEAD `8d2ad661212f03b2ca431c17e7cb98de703b7172` 的 Run #9071 / ID `47805377932`：`queued`。
  - PostgreSQL integration tests：Job `146581841023`，queued。
  - Unit tests：Job `146581841484`，queued。
  - Alert adapter security smoke：Job `146581841562`，queued。
- 所有 Job 尚无执行步骤；Maven/本地 JUnit/PostgreSQL/Local Runner 仍 `NOT_RUN`。
- PR #1478 保持 Draft，不自动合并。


## 菜单节点测试已合并与 Phase C 新 PR（2026-12-07）

- Backend PR #1478 已确认 `closed / merged=true`，HEAD `8d2ad661212f03b2ca431c17e7cb98de703b7172`，补充空菜单节点拒绝测试。对应 main 当前基线 `dc26127f8aa26f6768efc09b536906c9bf731bb0`。
- 原 PR #1477 仍为 `closed / merged=false`；完整菜单目录修复通过 main 提交 `cd670a725211ecc182db2a067272bd2b9a2ddce2` 进入主线，不把 #1477 的 PR 元数据误报为 merged。
- Phase C 核心授权写入修复已单独形成 Backend Draft PR #1480：https://github.com/jake1012wj/onevue-webflux/pull/1480
  - 基线 main：`dc26127f8aa26f6768efc09b536906c9bf731bb0`
  - HEAD：`09c9f158e688ecc613c2bd15f902a29308128afe`
  - 4 commits ahead / 0 behind；4 个文件。
  - Run #9079 / ID `47808864415`：`queued`；最新 Job 明细尚未读取。
  - 本地 Maven/JUnit/真实 PostgreSQL 回滚/并发锁/Local Runner 仍 `NOT_RUN`。
- 设计评审与实现进度见 Code History PR #18；PR #1480 保持 Draft，不自动合并。
