# RBAC 统一授权资源树 Phase 0 真实模型与调用链盘点

## 审计基线与范围

- Backend 仓库：`jake1012wj/onevue-webflux`
- Backend main：`62bb5a9379fac14d0425a511e9d14d848c480f8a`
- Admin 仓库：`jake1012wj/onevue-admin`
- Admin main 盘点基线：`688e0597b94cd1d70e63d23cae6286f3f3ea41e0`
- 本文是 GitHub 源码静态盘点，不是运行时验收；Maven、PostgreSQL、Controller HTTP、Playwright、Local Runner 均 `NOT_RUN`。
- 不修改登录、Session、TenantContext、Security、RBAC evaluator、数据库 schema 或历史 Flyway。

## 1. 菜单与按钮目录的真实所有权

### 1.1 菜单树

- `MenuController`：`onevue-system/src/main/java/com/onevue/system/controller/MenuController.java`，Blob `85b9a4b406a100ea53773acdfef18598ad52bdb1`。
- `MenuVO`：`onevue-system/src/main/java/com/onevue/system/dto/MenuVO.java`，Blob `7fe1aa103e7b05dccfb9428f14f6967d6f7e80d2`。
- `OnevueMenuRepository`：Blob `3f9b9eaa33497dec226583806b2ccf2dc3ca9efe`。
- `OnevueMenuServiceImpl`：Blob `f38fe00b9e7f7770442488451a7110d8e6d6f2a4`。

已确认：
1. 管理端菜单目录由 `MenuController.findAllList()` 和 `findAllListPage()` 返回；均从服务端 `TenantContext.requireTenantId()` 取得租户上下文。
2. `OnevueMenuRepository.findAllList(tenantId)` 使用递归 CTE，从 `parent_id = 0` 开始，限定 `scope_type = 'GLOBAL'` 或 `tenant_id = 当前租户`，按层级和排序返回目录。
3. `MenuVO` 只有菜单字段、单个 `permission` 和 `children`，没有 `resourceType`、稳定 `resourceKey`、data-scope schema 或 grants 字段。
4. type=3 是按钮菜单节点；其父菜单关系由 `parent_id` 表达，不应通过 permission code 字符串推断。

### 1.2 菜单与权限目录双写

`MenuController.save()` 在 `onevueMenuService.save()` 之后调用 `syncPermission()`：
- type=3 且 permission 非空时，将 permission code/name/status 同步到 `onevue_permission`。
- 不存在记录则插入，已存在则更新。
- 删除按钮节点后调用 `removeOrphanPermission()`，无其他 type=3 菜单引用时清理对应权限目录记录。

因此，按钮节点的菜单目录和 `onevue_permission` 是现有双写/兼容关系。第一阶段必须保留两边，新增只读 Adapter 和一致性校验；不得直接删除权限表、历史授权或同步逻辑。

额外风险：上述菜单保存、权限同步、删除、孤儿清理在 Controller 中串联；当前代码没有显式统一事务边界证据。不能把“调用顺序连续”当作原子事务。

## 2. 角色授权数据的真实所有权

### 2.1 角色与授权表

- `OnevueRole`：`onevue-common/onevue-common-database/src/main/java/com/onevue/database/entity/OnevueRole.java`，Blob `b1e405656c4edeb933e325ca6dfdf8d6a0b6063d`。
- `RoleRepositoty`：Blob `008fd9e0f8fb9318b14a5c40d9aa3e8b0a7fad82`。
- `RoleServiceImpl`：Blob `a82bdfed914e31eb985a442383f9cab7ce8a5446`。
- `PermissionRepositoty`：Blob `b017a38c7ae8bc65dc53856c69e4dac789f223b3`。

真实数据所有权：
- 菜单 grant：`onevue_role_menu(role_id, menu_id)`。
- 按钮/权限码 grant：`onevue_role_permission(role_id, permission_code)`。
- 角色数据范围：`onevue_role.data_scope`，枚举 ALL/DEPT/COMPANY/SELF/CUSTOM。
- 角色业务范围：`onevue_role.biz_scope`，公司编码逗号分隔。
- 角色字段白名单：`onevue_role.field_permissions`，资源/字段 token 逗号分隔。
- 角色自定义机构范围：`onevue_role_dept(role_id, tenant_id, office_code)`。

当前没有 `menu_id -> data_scope` 或 `resource_key -> policy` 持久化绑定。因此：
- 可以在同一响应中聚合角色级 dataScope/bizScope/fieldPermissions/officeCodes；
- 不能声称每个菜单已经有独立数据范围 grant；
- 若要实现菜单/业务资源级策略，必须另立 resourceKey-policy binding 模型、追加 Flyway 和回滚/迁移方案。

### 2.2 旧写入行为和原子性风险

`RoleServiceImpl` 当前行为：
1. `assignMenus` 先筛选当前租户可见菜单 ID，再删除角色全部旧菜单映射并逐条插入；请求中无效 ID 可能被静默过滤。
2. `assignPermissions` 先筛选当前可见 permission code，再删除旧映射并逐条插入；未知 code 可能被静默过滤。
3. 首次给角色分配 `ai:studio:workflow:write` 时，会自动附加可见 workflow template 权限；后续编辑保持手工选择。统一写入必须保留此历史兼容行为并增加回归测试。
4. `assignDataDepts` 对输入机构编码去空、去重、最多保留 500 个，过滤不属于当前租户的机构后，再删除旧范围并逐条插入；无效值可能被静默过滤。

`R2dbcMultiDataSourceConfig` Blob `785e80ff839d775dc88546524eb87b928c488253` 确实注册了 `R2dbcTransactionManager`，但仅存在事务管理器不等于以上授权替换方法已处于事务中。当前方法没有可见的 `@Transactional` 或显式 `TransactionalOperator` 边界。

统一 PUT 的前置门槛：
- 全量校验角色、租户、菜单 ID、按钮 permission code、父子关系、组织编码、字段 token 和策略参数；
- 任意无效值整笔拒绝，不得静默过滤后继续替换；
- 所有 grant、角色数据范围、revision 和审计在同一 R2DBC 事务内提交；
- 失败全量回滚；revision 在事务内 compare-and-set；
- 权限/Session 撤销必须在数据库提交成功后触发，并保留失败补偿/可靠事件语义。

## 3. 数据范围和字段权限的实际执行边界

### 3.1 角色级范围

`AdminServiceImpl`：`onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`，Blob `4c3a1a8fbaa02245b766c787ae784b82381cc815`。

静态可见的用户列表查询 `queryUsers()`：
- 从 TenantContext 取得 tenantId。
- 调用 `resolveCurrentScope`、`resolveBizScopes`、`resolveFieldPermissions`。
- 查询机构目录时使用 `officeRepository.findAllByTenantIdOrderByTreeSortAsc(tenantId)`。
- SQL 显式连接当前租户 `onevue_user_tenant`、`onevue_employee`、`onevue_post` 并带 tenant predicate。
- 自定义机构范围和用户级 `onevue_user_data_scope` 在 SQL 过滤条件中执行。
- 字段遮罩通过 `applyFieldPermissions(UserListItem, allowedFields)` 执行。

多角色兼容语义（源码方法）：
- `effectiveScope` 优先级：ALL > COMPANY > DEPT > CUSTOM > SELF。
- `resolveBizScopes`：角色公司范围取并集；任一角色为空配置时回退为不限制。
- `resolveFieldPermissions`：角色字段权限取并集；任一角色为空配置时回退为全部字段。
- 自定义机构编码通过角色关联表查询并集。
这些语义是现有用户列表路径行为，统一授权 UI/写入不能擅自改成更严格或更宽松的合并方式。

### 3.2 字段权限执行边界

- `UserListItem`：`onevue-system/src/main/java/com/onevue/system/admin/dto/UserListItem.java`，Blob `238a5bc34c7cee1c8cc28b6eed68c87ab91188d3`。
- 后端 `applyFieldPermissions` 当前对用户列表字段执行遮罩：username、nickname、employeeName、officeName、companyName、postName、email、phone、officePhone、status。
- 这只能证明用户列表 DTO 的字段遮罩执行点；不能推断所有业务领域查询都执行 fieldPermissions。
- Admin RolePage 的字段选项需要与后端实际 token 列表做 contract test；前端 options 不能成为授权的唯一可信注册表。

### 3.3 租户级和用户级策略不是角色策略

- `DataPolicyController`：`onevue-system/src/main/java/com/onevue/system/admin/controller/DataPolicyController.java`，Blob `eaec4812932df0db89f61aa9e2ce37b031cb7ea0`。
- `ownerless_visibility` 是租户级策略，只允许 DENY/ADMIN/TENANT；不是角色 ALL/DEPT/COMPANY/SELF/CUSTOM。
- `onevue_user_data_scope` 是用户级策略；`queryUsers` 单独读取并应用。
- 管理资源树可以在一个响应中分别展示 ROLE、TENANT、USER scope，但必须明确标注作用域，不能将它们混成菜单 grant。

## 4. 当前用户导航与管理端资源目录不可混用

- `MenuController.findListByUserId()` 返回当前用户菜单树。
- `OnevueMenuRepository.findListByUserId(userId, tenantId)` 同时依赖 `onevue_role_menu` 与 `onevue_role_permission`，并限制 `ur.tenant_id`、角色 scope 和菜单 scope。
- 这是当前用户菜单可见性计算，不是管理员完整资源目录，也不返回完整 dataScope/field policy snapshot。
- 管理员菜单配置必须使用独立的 tenant-scoped resource catalog API；当前用户有效授权快照必须使用独立 scope 的 API。两种视图不可互相替代。

## 5. Phase A 建议实施顺序

1. 保留当前旧接口和双写模型，先建立只读 Adapter，聚合菜单树、按钮目录、角色 grants、角色级数据范围、组织目录、字段注册表。
2. 定义强类型 DTO：`revision`、`resourceType`、稳定 `resourceKey`、`parentResourceKey`、permission code、selected/grants、策略 schema 和 scope level。
3. 因没有 menuId-policy binding，先将 role-level dataScope/bizScope/fieldPermissions/officeCodes 表达为独立 ROLE scope section；租户级 ownerless_visibility 和用户级 user_data_scope 单独标注。
4. 未映射权限码显式进入兼容孤儿列表；按钮必须有唯一真实父 MENU；不通过 permission code 字符串猜测父级。
5. 增加 Admin 菜单管理目录与 RolePage 角色快照的 contract parity tests；后端 GET 契约可用且通过 HTTP/租户 IT 前，不切换 Admin 旧请求。
6. 统一 PUT 和 revision 原子写入作为 Phase B 独立实现，不与只读 GET 混合交付。

## 6. 明确未完成项

- 当前静态审计未完成所有领域的 dataScope/fieldPermissions enforcement 盘点。
- 未执行 Maven、Controller HTTP、PostgreSQL 多租户、并发、事务回滚或 Playwright。
- 未核验生产数据库 type=3 按钮节点覆盖率、孤儿 permission code 数量、菜单父子关系完整性。
- 未实现 revision、稳定 resourceKey/resourceType、data-scope schema registry、field registry、统一 PUT 或当前用户授权快照。
- Admin MenuPage/RolePage 仍保留旧请求；不得宣称已实现单次加载/提交。
