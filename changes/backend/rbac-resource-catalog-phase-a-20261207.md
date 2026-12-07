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
