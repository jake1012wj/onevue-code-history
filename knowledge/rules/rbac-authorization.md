# RBAC 授权资源树专项规则

> 规则编号：RBAC-RULES-001
> 适用仓库：onevue-webflux、onevue-admin
> 关联任务：Backend #1464、Admin #386
> 依据：Backend Draft PR #1470 的源码审计；以下是现状兼容规则，不代表已完成生产修复。

## 1. 授权数据作用域必须显式区分

当前源码与数据模型至少存在三种不同作用域，不能在 DTO、表结构或前端展示中混为一个“数据权限”字段：

| 配置 | 所属作用域 | 已知模型/存储 | 语义 |
|---|---|---|---|
| dataScope / bizScope / fieldPermissions | 角色级 | OnevueRole | 角色数据范围、公司范围和字段白名单 |
| role_dept | 角色级 | onevue_role_dept | 角色自定义机构范围 |
| ownerless_visibility | 租户级 | onevue_data_policy | DENY / ADMIN / TENANT 的 ownerless 数据可见策略 |
| user_data_scope | 用户级 | onevue_user_data_scope | 用户级数据范围记录 |

MUST：
1. 统一资源树可以在一次 GET 响应中返回不同作用域的数据，但每个节点/字段必须带明确的 scopeLevel / scopeType、owner 和关联 ID。
2. 当前不存在 menuId → dataScope 的持久化绑定。不得将角色级 dataScope 伪造成每个 MENU 独立的 DATA_SCOPE grant。
3. 若产品要求按菜单/业务资源分别配置数据范围，必须另行设计 resourceKey -> policy 绑定模型、数据所有权、追加 Flyway 迁移、旧数据迁移/回滚及各业务域 enforcement Port；这属于新业务能力，不是简单 UI 聚合。
4. ownerless_visibility 与角色 dataScope 不是同一枚举，不得复用 DTO 字段或共享校验器。

## 2. 多角色合并语义是兼容契约

Backend AdminServiceImpl 已确认的当前行为：
- effectiveScope() 按 ALL > COMPANY > DEPT > CUSTOM > SELF 选择最宽范围，不是交集。
- bizScope 对各角色取并集；没有范围值或任一角色为空时，当前实现按“不限制”处理。
- fieldPermissions 对各角色取并集；没有白名单或任一角色为空时，当前实现返回 *（不限制）。
- 已确认上述 resolver 当前用于 queryUsers()，字段脱敏点为 applyFieldPermissions()；这不能证明全系统其他业务域都执行了数据/字段权限。

MUST：
1. 第一阶段只读聚合必须复现当前角色级配置，不得自行把最宽松/并集改成最严格/交集，也不得把空值改成默认拒绝。
2. 任何要改变多角色语义的需求，先单独给出安全影响评估、历史数据影响、兼容策略、灰度/回滚方案和跨角色测试矩阵，不能混入资源树重构。
3. 为 ALL 与 SELF 并存、COMPANY 与 DEPT 并存、CUSTOM 空值、某角色 bizScope 为空、某角色 fieldPermissions 为空建立测试；测试同时断言范围过滤结果和字段脱敏结果。
4. 对每个业务域分别盘点 dataScope / fieldPermissions 的真实执行点。只在用户列表 DTO 发现脱敏逻辑，不得宣称全系统字段级授权已落地。

## 3. 统一授权树 API 的边界
1. 当前真实授权控制器为 AdminController；组织树为 OfficeController + AdminService + tenant-scoped repository。不得假设存在 RoleController 或 PermissionController。
2. 统一 GET 可以聚合菜单、按钮权限目录、角色 grants、角色级数据范围、组织树、字段策略目录和租户级 ownerless 策略，但响应中必须区分各自作用域；不要把 ownerless 策略当作角色 grant。
3. BUTTON 必须挂在唯一有效父 MENU 下。孤儿权限码应进入兼容治理列表，不可静默丢弃。
4. 管理端资源树是授权配置视图，不是当前用户运行时有效权限快照；运行时仍由后端授权与领域查询执行。
5. 第一阶段保留旧接口、旧表和既有权限目录双写兼容；未完成对照测试、调用方迁移和回滚验证前不得删除。
6. Admin 只有在后端聚合 GET、统一 PUT、契约测试、事务回滚和 revision 冲突测试具备证据后，才能切换为单次加载/单次提交。

## 4. 授权写入与副作用
1. 全量验证角色、租户、菜单归属、按钮父菜单、权限码、组织编码、字段注册表和策略参数后，才允许进入写入阶段。
2. 统一替换写入必须在一个响应式事务内更新所有 grant 与 revision；任何写入失败整笔回滚。
3. ReactiveTransactionManager Bean 存在不是事务证据；必须证明 TransactionalOperator/响应式事务代理覆盖完整 Publisher。
4. Session revoke、缓存清理、事件发布等不可回滚副作用必须在事务提交后；只针对受影响主体。
5. 旧接口的历史行为与新接口严格契约分开。若旧 API 曾过滤未知 office code，新 API 应明确拒绝并保留旧 grants；不可无意改变旧客户端契约。

## 5. 必须验收的用例
- 资源树响应一次加载，数据节点作用域标识正确，无跨租户泄露。
- 按钮只作为对应 MENU 子节点，孤儿权限有治理路径。
- 角色级、租户级、用户级策略不混淆。
- 多角色范围优先级和并集/空值兼容语义完整覆盖。
- 未知、重复、跨租户菜单 ID/权限码/组织编码/字段标识整笔拒绝，原 grants 不变。
- PostgreSQL 中途失败时所有 grant 和 revision 回滚。
- 两个相同 revision 的并发写入只允许一个成功，另一个返回明确冲突。
- DB rollback 不撤销 Session；commit 后只撤销受影响主体。
- 用户列表范围过滤和字段脱敏分别验证；不能用 DTO 结构断言代替行为断言。
- Admin 网络层证明授权打开时仅一次统一 GET、保存时仅一次统一 PUT；保留旧 API 的兼容回归。
- 真实业务域 dataScope/fieldPermissions 覆盖情况逐域登记，未验证项保持 NOT VERIFIED。

## 6. 现状与待办
- Backend main 基线：39d5f017d7debc1ad918bf349d6a9622f5989f00。
- Backend PR #1470 HEAD：7f356aed803e724a1ff1478ab1e311edf0c59207，Draft、未合并；仅审计文档。
- Backend Java 生产实现：本专项尚未修改。
- Maven / PostgreSQL / Local Runner：NOT_RUN。
- Admin TypeScript / ESLint / build / Playwright：NOT_RUN。
- 全系统各领域数据范围和字段权限 enforcement：NOT VERIFIED。

## 7. 规则变更治理
任何修改本专项规则的 PR 必须说明规则编号、来源代码 SHA、影响模块、兼容/迁移方案、自动化验证和存量偏差。规则更新不等于代码已符合；审计结果必须以实际代码 SHA 和测试收据为准。

## 8. 资源树按角色读取必须使用受管理角色快照

1. RBAC 资源树等按单个角色 ID 聚合的读取接口，禁止调用全量 `listRoles()` 后在内存按 ID 过滤；必须使用按角色 ID 的查询路径。
2. 按 ID 查询不能直接暴露裸 Repository `findById`。必须复用 RoleService 的角色管理范围校验，检查租户归属以及 GLOBAL/受保护角色的平台管理员限制。
3. 当一次响应同时需要角色实体和菜单授权时，优先在同一应用服务方法内先完成一次角色管理范围校验，再读取该角色菜单授权，返回不可变快照，避免重复查询和全量角色目录加载。
4. TenantContext 的 tenantId 与 platformAdmin 标记必须由服务端上下文取得；Controller、DTO 和客户端不得自行传入并覆盖。
5. 拒绝角色访问时，不得继续读取菜单授权或其他授权目录；应通过单测验证调用顺序和无副作用。
6. 角色快照优化不代表完整授权资源树完成，也不替代实体 DTO 白名单、跨租户 PostgreSQL 集成和 Controller HTTP 验收。

### 实施记录

- Backend PR #1472：新增 `RoleMenuSnapshot` 与 `RoleService.findRoleMenuSnapshot`，并将资源树聚合服务从 `listRoles()` 全量过滤改为受管理角色快照。
- 基线：`d2086b17a552d52fdfa2cd21ee906ccdd8945bf7`；PR HEAD：`4a6c34562426c0885f3c75c589541ff145c6810d`。
- PR：OPEN / Draft；Maven、定向测试、PostgreSQL、Local Runner：`NOT_RUN`；运行时租户隔离：`NOT_VERIFIED`。


## 9. RBAC 聚合响应必须使用显式字段白名单 DTO

1. Controller/API 响应不得直接返回数据库持久化实体；必须定义用途明确的响应 DTO，并由 Service 显式映射。
2. 角色、菜单、按钮权限、机构等不同资源分别定义 DTO；只公开页面或调用方实际需要的字段。
3. 默认不公开 tenantId、createUser、createDept、createTime、updateUser、updateTime、isDeleted 等持久化/审计字段；机构联系方式、地址、备注、roleCodes 等字段也不得因复用实体而自动暴露。
4. Long 类型 ID 必须遵循现有 API 字符串序列化口径，避免前端 JavaScript 精度损失。
5. 为聚合响应增加序列化负向测试，验证敏感/非必要字段不会出现在 JSON 中；仅验证 DTO 类型本身不够。
6. 新接口的 DTO 契约变更应同步更新 API 文档与前端类型；既有接口若要迁移，先盘点消费者和兼容策略，不得直接破坏旧响应。

### 实施记录

- Backend PR #1472 新增 `AuthorizationRoleResource`、`AuthorizationMenuResource`、`AuthorizationPermissionResource`、`AuthorizationOfficeResource`。
- `AuthorizationResourceTreeSerializationTest` 覆盖必要字段、Long ID 字符串序列化和敏感字段排除。
- 该 DTO 实现提交 `e913a357b55c29bea1340b496a648614e3d30122` 已成为当前 main 历史祖先；当前 main 复核 HEAD 为 `b391cf87b4a98f196e3c84313d3c709046c7d461`。Maven/定向测试仍 `NOT_RUN`。


## 10. 菜单、按钮权限与角色数据范围使用同一资源树读取

1. 角色授权编辑页打开资源配置时，菜单、按钮权限、角色数据范围、业务范围、字段权限和自定义机构范围应通过一个聚合读取接口取得；不得让页面为每类授权分别发起重复读取。
2. 菜单层级必须使用数据库真实 `parentId` 关系构建；不得根据 `system:module:action` 等权限码字符串猜测菜单归属。
3. 菜单 type=3 的按钮节点作为父菜单子节点返回，并分别表达菜单节点分配状态与权限码分配状态。两者语义不同，不得合并成一个含糊布尔值。
4. 角色级 dataScope、bizScope、fieldPermissions 随角色资源视图返回；自定义机构列表应同时包含当前角色的选中状态。
5. 权限目录中没有匹配菜单 permission 节点的项目必须显式进入 `unmappedPermissions` 等待治理，不得静默丢弃，也不得虚构父菜单。
6. 聚合响应应为不可变 DTO；通过单次接口响应测试验证菜单层级、按钮状态、角色数据策略和机构选中状态。
7. 本规则约束读取聚合，不意味着所有授权配置可以在无事务、无 revision 控制的情况下直接写入；写入仍须独立完成全量预校验、事务回滚和并发冲突控制。

### 实施记录

- Backend PR #1473 已合并：资源树使用 `AuthorizationMenuResource.buildTree` 按真实 parentId 嵌套 type=3 按钮节点。
- 菜单节点分别返回 `menuSelected`、`permissionSelected`；机构返回 `selected`；角色白名单视图携带 dataScope、bizScope、fieldPermissions。
- 未匹配菜单节点的权限显式进入 `unmappedPermissions`，生产数据覆盖率尚未核验。
- 合并提交：`8210aa5bce57ccf094c4f423b8e1f1efaa6e91e0`；当前 main 复核 HEAD：`b391cf87b4a98f196e3c84313d3c709046c7d461`。Backend Run #9056 仍 queued；自动化测试和 Local Runner 尚无执行完成证据。


## 11. RBAC 资源树主线与分支状态

- 第一阶段角色安全快照和第二阶段响应 DTO 白名单已进入 Backend 当前 main；当前 main 基线 `62bb5a9379fac14d0425a511e9d14d848c480f8a` 的祖先历史包含实现提交 `e913a357b55c29bea1340b496a648614e3d30122`。
- 原 PR #1472 已关闭且未合并，不得再将其标记为开放或合并；以当前 main 文件内容作为第一、二阶段事实来源。
- 第三阶段菜单按钮嵌套树已通过 PR #1473 合并，merge commit `8210aa5bce57ccf094c4f423b8e1f1efaa6e91e0`；后续分支必须基于当前 main。
- PR #1473 通过真实 `parentId` 组装 type=3 按钮节点，分别表达菜单分配和权限码分配状态；未匹配菜单节点的权限显式列入 `unmappedPermissions`。
- PR #1473 对应 Run #9056 的三个 Job 仍 queued，不代表 PASS；Maven、定向测试、PostgreSQL、Controller HTTP 和 Local Runner 未执行时必须保持 `NOT_RUN`。
