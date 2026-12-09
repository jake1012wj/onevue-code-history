# OneVue 统一授权资源模型与 RBAC → ABAC 重构方案

- 方案编号：AUTHZ-RESOURCE-MODEL-2026-02
- 日期：2026-12-10
- 状态：DESIGN_PROPOSAL / 待 Phase 0 数据库与调用链盘点、架构评审
- 适用仓库：`onevue-webflux`、`onevue-admin`、`onevue-ops`、`onevue-code-history`
- 上位计划：Backend #1555；Phase 0 #1556；兼容语义 #1557；租户与撤权 #1558；撤权修复 #1559

> 本文是允许重构表结构后的目标模型提案，不代表已完成数据库盘点、已创建这些表、已切换生产授权或已删除旧表。所有表名为逻辑候选名；最终 DDL 必须以当前 main 的全部 Flyway、实体、Repository 和实际 PostgreSQL schema 核对后确定。

## 1. 目标与核心决策

把 OneVue 授权从“角色—菜单—按钮—数据范围”的隐式耦合，升级为统一的资源与策略模型：

- **Subject（主体）**：用户、租户成员关系、角色、组织和可信主体属性。
- **Resource（资源）**：导航目录、菜单、页面、按钮动作、API、业务数据对象、字段。
- **Action（动作）**：READ、CREATE、UPDATE、DELETE、APPROVE、EXPORT、DOWNLOAD、ASSIGN、MANAGE 等服务端白名单动作。
- **Policy（策略）**：针对主体、资源、动作和可信环境属性的可版本化规则。
- **PDP（决策点）**：纯授权决策，输出 ALLOW / DENY / INDETERMINATE。
- **PEP（执行点）**：API、应用服务、Repository/Query、字段序列化、导出/下载等实际强制执行。
- **PIP（属性提供）**：从可信数据库、认证上下文、租户上下文和服务端环境解析属性。
- **PAP（策略管理）**：资源目录、策略定义、绑定、测试、发布、回滚和审计。

**关键原则：菜单是导航资源，不是安全边界；按钮是 UI 操作入口，不是 API 授权；数据策略必须绑定业务数据资源，并在服务端查询/写入边界执行。**

前端统一资源树只是管理体验与授权配置视图，不等于授权执行器。

## 2. 资源类型与关系

### 2.1 资源类型

| 类型 | 含义 | 典型标识 | 运行时职责 |
|---|---|---|---|
| NAV_GROUP | 导航目录/分组 | `system.admin` | 导航组织，不直接授权业务数据 |
| MENU | 菜单项 | `system.user.menu` | 控制导航可见性 |
| PAGE | 页面/路由视图 | `system.user.page` | 页面访问体验；直达路由仍需后端 API 授权 |
| ACTION | 页面按钮/交互动作 | `system.user.export` | UI 显示/隐藏；必须映射服务端动作 |
| API | 后端 API 资源 | `system.user.query-api` | API/方法级 PEP 强制鉴权 |
| DATA_OBJECT | 业务数据对象/查询域 | `system.user-record` | 行级数据授权的绑定对象 |
| FIELD | 数据对象字段 | `system.user-record.mobile` | 字段读取、写入、脱敏约束 |
| JOB | 后台任务/异步消费者 | 稳定任务资源键 | 任务执行时重新建立可信 Subject/Resource Context |

资源不能只依赖 URL 或数据库自增 ID。每个资源需要稳定且不可随意复用的 `resource_key`，并具有资源类型、所属域、作用范围、状态和版本。

### 2.2 关系类型

统一资源关系至少支持：

- `CONTAINS`：目录包含菜单、页面包含按钮。
- `NAVIGATES_TO`：菜单导航到页面/路由。
- `IMPLEMENTS`：按钮动作由一个或多个 API/服务端动作实现。
- `PROTECTS`：API/动作保护某个业务资源。
- `DATA_POLICY_FOR`：行级数据策略作用于 DATA_OBJECT。
- `FIELD_POLICY_FOR`：字段策略作用于 FIELD。
- `USES_ATTRIBUTE`：策略依赖某个 Subject/Resource/Environment 属性。

同一个 API 可以被多个页面/按钮调用；一个业务数据资源也可以被列表、详情、导出、后台任务等多个 API 使用。因此资源之间不能只依赖单一 parent_id 表达所有关系。

### 2.3 页面和按钮的安全边界

- 菜单隐藏只影响导航，不阻止直接调用 API。
- 页面路由守卫只改善用户体验，不承担服务端鉴权。
- 按钮 permission code 用于 UI 呈现，但其服务端动作必须有 API/Service PEP。
- 页面资源与 API 资源通过关系映射，不要求一对一。
- 数据权限绑定 DATA_OBJECT/查询域，而不是简单绑定菜单 ID。
- 管理端可以在菜单/页面节点下展开关联的按钮、API、数据策略摘要，但这是投影视图，不改变策略的真实归属。

## 3. 逻辑数据模型（候选）

### 3.1 主体与角色层

| 逻辑表 | 主要字段 | 用途 |
|---|---|---|
| `onevue_user`（现有） | user_id、状态、auth_version 等 | 用户身份事实来源 |
| `onevue_user_tenant`（现有，待核实） | user_id、tenant_id、member_status | 用户租户成员关系 |
| `onevue_role`（现有） | role_id、role_code、scope_type、status | 角色作为主体属性/策略分配组 |
| `onevue_user_role`（现有） | user_id、role_id、tenant scope | 用户角色分配 |
| `auth_subject_attribute`（候选） | subject_type、subject_id、attribute_key、typed_value、source、valid_from/to、revision | 仅当已有用户/组织模型无法表达受控扩展属性时使用；不得复制可直接从权威表计算的字段 |

角色保留，不把每个权限都永久固化在角色字段。用户可以通过多个角色获得策略绑定；临时用户授权、组织授权和平台授权需明确主体类型、租户范围、有效期及审批来源。

### 3.2 资源目录与动作层

| 候选表 | 主要字段 | 约束/用途 |
|---|---|---|
| `auth_resource` | id、resource_key、resource_type、domain_key、name_key、scope_type、tenant_id、status、revision | 资源唯一标识；租户/全局边界；资源元数据 |
| `auth_resource_relation` | source_resource_id、relation_type、target_resource_id、revision | 多对多关系；禁止环；关系类型白名单 |
| `auth_action` | action_key、name_key、risk_level、status | 服务端动作字典 |
| `auth_resource_action` | resource_id、action_key、required_mfa、status | 资源允许的动作目录；不是直接授予 |
| `auth_api_endpoint` | resource_id、service_key、http_method、route_template、handler_key、version | API 资源与代码执行点映射；禁止仅凭模糊 URL 匹配放行 |

唯一性建议：
- `resource_key` 全局稳定；GLOBAL 与 TENANT 资源按明确 scope 规则建立唯一约束。
- `auth_resource_relation` 对 (source, relation_type, target) 唯一。
- API route template + method + service key 不得出现歧义映射。
- 资源删除采用停用/迁移状态；有策略、审计或引用时禁止物理删除。

### 3.3 策略定义与绑定层

| 候选表 | 主要字段 | 用途 |
|---|---|---|
| `auth_attribute_definition` | attribute_key、value_type、source_type、trust_level、tenant_scoped、nullable、freshness_seconds | 属性字典和可信来源注册 |
| `auth_policy` | policy_key、policy_type、effect、combining_algorithm、status、owner_domain | 策略定义主记录 |
| `auth_policy_version` | policy_id、version、dsl_schema_version、policy_ast、checksum、created_by、created_at | 不可变策略版本 |
| `auth_policy_binding` | policy_version_id、subject_type、subject_key、resource_key、action_key、tenant_scope、priority、valid_from/to | 策略与主体/资源/动作绑定 |
| `auth_policy_publication` | policy_id、version、environment、publish_state、approved_by、published_at、rollback_from | 草稿、审批、发布和回滚 |
| `auth_policy_test_case` | policy_version_id、case_key、request_fixture、expected_decision、expected_reason | 发布前策略测试 |
| `auth_decision_audit` | request_id、subject_ref、tenant_id、resource_key、action_key、decision、reason_code、policy_revision、trace_id、created_at | 决策审计；敏感属性需脱敏/摘要化 |

策略 DSL 必须是受限、类型检查的 AST；禁止任意 Java、SpEL、脚本和 SQL。策略输入不得包含客户端可伪造的 tenantId、roles、officeIds、MFA/设备可信标志。策略版本发布不可原地覆盖，需保留可审计版本与回滚点。

### 3.4 数据范围与字段策略

| 候选表/对象 | 主要字段 | 用途 |
|---|---|---|
| `auth_data_policy_binding`（可并入通用 binding，待评估） | policy_version_id、data_resource_key、query_profile、scope_mode | 将策略绑定到业务数据对象/查询域 |
| `auth_field_policy_binding`（可并入通用 binding，待评估） | policy_version_id、field_resource_key、read_mode、write_mode、mask_profile | 字段读写和脱敏策略 |
| `auth_query_profile`（可选） | profile_key、domain_key、schema_version、allowed_predicates | 领域注册的查询谓词 schema，不保存任意 SQL |

数据权限必须在领域服务/Repository/Query 层执行，覆盖列表、详情、创建、更新、删除、统计、导出、下载、批量、消息消费者和后台任务。分页总数必须与同一授权快照的过滤条件一致。字段权限需覆盖响应 DTO、导出列、批量写入和审计日志。

策略配置可以在 Admin 资源树中显示在相关页面下，但真实绑定键应是 DATA_OBJECT/FIELD 资源，不是菜单 ID。

## 4. 旧 RBAC 到新模型的兼容映射

旧表和字段的实际存在、DDL、外键和唯一约束以 Phase 0 盘点为准。当前已知需要核对的旧事实来源包括：

- `onevue_user`、`onevue_user_tenant`、`onevue_role`、`onevue_user_role`。
- `onevue_menu`、`onevue_role_menu`。
- `onevue_permission`、`onevue_role_permission`。
- 角色机构关联表（实际表名/约束待核实）。
- `onevue_user_data_scope`。
- 角色字段 `data_scope`、`biz_scope`、`field_permissions`（实际列与序列化契约待核实）。
- 已存在的菜单数据策略表、资源注册表、策略执行开关和相关 Flyway（完整清单待核实）。

兼容映射：
- 旧菜单目录/菜单 → NAV_GROUP/MENU。
- 旧页面 path/component → PAGE（映射而非把 React/Vue 组件名当授权凭证）。
- 旧菜单 type=3 / permission code → ACTION，保留旧 permission code 为 alias。
- 旧 API 注解/权限码 → API + Action 映射；逐个核实实际 Controller/Service PEP。
- 旧 role_menu、role_permission → RBAC Compatibility Adapter 产生的策略绑定视图。
- 旧 data_scope、biz_scope、field_permissions、role_dept、user_data_scope → 数据/字段策略兼容输入；先完整保留 as-is 语义，不得自行收紧或放宽。

**现有语义兼容约束（待 Phase 0 对照当前 main 再确认）：**
- 多角色 dataScope 目前按 ALL > COMPANY > DEPT > CUSTOM > SELF 的最宽范围组合。
- bizScope 与 fieldPermissions 当前存在并集/空值宽松语义。
- user_data_scope 的 OFFICE、COMPANY、USER、ROLE 维度为 AND。
- 已启用且可解析的 MenuDataPolicy 作为附加 AND 谓词。
- Tenant 必须是最外层硬过滤，任何角色或普通策略都不能扩大跨租户访问。

上述 as-is 行为和目标安全语义分开记录；空值宽松规则不得在迁移中静默变成拒绝，也不得未经业务确认保留为永久 unrestricted。

## 5. API 与前端交互重构

### 5.1 三类接口视图，不混为一个 API

1. **管理端资源目录**：全量、按当前管理者可管理 scope 过滤，返回资源关系树、动作目录、数据/字段策略 schema 和 revision。
2. **角色授权编辑快照**：基于一个 roleId 返回资源树 + 已分配 grants + 兼容数据范围配置 + revision。复用现有 `GET /system/authorization/resource-tree/{roleId}`，不另造重复 GET。
3. **当前用户有效授权快照**：只返回当前可信 Subject 的导航树、页面访问摘要、按钮 action keys、授权 revision/过期信息；不得暴露策略内部敏感属性和全量策略 DSL。

### 5.2 统一写入命令

新增版本化授权命令（候选）：

`PUT /system/authorization/roles/{roleId}/snapshot`

请求包含：
- `expectedRevision`
- 资源 grants（resourceKey + actionKeys）
- 角色级兼容范围配置
- 策略绑定变更（policyKey/version/resourceKey/actionKey）
- 变更原因/审批引用（敏感授权操作要求）

后端一次事务完成：租户和资源归属验证、角色锁定、revision 比较、旧/新受影响成员集计算、关系替换、auth_version 递增、Outbox 事件写入和审计记录。任一步失败整体回滚。Redis 投影、Session revoke、缓存通知在数据库事务外通过可靠 Outbox/Worker 完成。

旧 `assignRoleMenus`、`assignRolePermissions`、`assignRoleDepts` 暂时保留并委托同一领域服务，防止旧客户端绕过新版本/撤权逻辑。迁移后旧接口可弃用，但不得在兼容期形成双重事实来源。

### 5.3 Admin 页面

- 菜单/资源管理：一份资源目录树，目录 → 菜单/页面 → 按钮动作；可展开查看关联 API、数据资源和策略摘要。
- 角色授权：一个授权工作区，不再把菜单、权限码、机构范围做成互不相关的保存流程；统一预览和提交 revision。
- 数据权限设计器：以 DATA_OBJECT/查询域为中心选择服务端已注册 scope schema；不允许用户输入任意 SQL。
- 字段权限设计器：字段读/写/脱敏规则与导出策略一致。
- 策略工作台：属性字典、策略 AST 编辑/校验、模拟测试、差异对比、审批发布、版本回滚、决策审计。
- 当前用户导航和按钮状态只消费有效授权快照；管理员目录和用户快照不可混用。
- 所有页面保持分页、可滚动、国际化；授权保存后明确显示 revision 与刷新状态。

## 6. 授权决策和撤权一致性

### 6.1 决策语义

- 默认 DENY；显式 DENY 优先。
- 属性缺失、属性来源不可信、策略损坏、PDP/PIP 故障为 INDETERMINATE，PEP fail-closed。
- Tenant 硬约束先执行，不可被普通 ALLOW 覆盖。
- 资源/动作未知、映射歧义、策略 revision 不一致时不得退回前端静态菜单放行。
- 决策结果必须带 reasonCode、policyRevision、matchedPolicyIds（按审计权限脱敏）和 request/trace 关联。

### 6.2 撤权传播

任何会改变存量 JWT 权限快照的变更均需要可靠撤权：
- 用户角色增删、角色成员变化。
- 角色资源 grant 变化。
- 角色权限码/菜单/动作状态变化。
- 数据范围、字段权限、策略版本发布/回滚。
- 资源停用、API 映射变化、租户成员状态变化。
- 可信主体属性变化。

同一数据库事务内完成授权关系、授权 revision/auth_version、Outbox 事件、审计记录。锁前成员集合仅用于候选锁；锁后重读，集合漂移必须回滚重试；旧/新成员均进入受影响集合。GLOBAL 角色变更必须计算跨租户成员，不能只按当前租户处理。

Redis CAS 投影和 BFF Session 清理在事务外执行；不能把 Session revoke 等同于 Bearer JWT 撤权。Redis 版本丢失、超时、DB/Redis 不一致需有明确 fail-closed 与重建策略。授权缓存必须按 tenant/subject/resource/revision 分区，避免跨租户命中。

## 7. 分阶段迁移路线

| 阶段 | 范围 | 允许变化 | 退出门禁 |
|---|---|---|---|
| P0 盘点 | 表、Flyway、API、PEP、数据查询、前端消费者、缓存和撤权 | 只读与文档 | 当前 main 全量证据、未知项标记、独立安全评审 |
| P1 资源模型 | 资源/关系/动作目录、唯一键、scope | 新增兼容目录，不改变生产放行结果 | 资源映射完整、租户唯一性和关系无环测试 |
| P2 管理 API/UI | 统一目录、角色快照、统一版本化写入 | 兼容 API 委托同一领域服务 | 原子保存、并发 revision、旧客户端兼容 |
| P3 PDP + RBAC Adapter | 纯 PDP、受限 DSL、RBAC 转换、影子决策 | 只记录差异，不影响真实决策 | 无未解释安全放宽、独立安全评审 |
| P4 功能 PEP | 按低风险领域逐项接入 API/Service | 资源域灰度 | 直达 API、伪造按钮、跨租户、撤权测试 |
| P5 行级数据 | DATA_OBJECT 查询策略 | 领域级灰度 | 真实 PostgreSQL 全入口一致性 |
| P6 字段/环境策略 | 字段、脱敏、MFA/设备/网络属性 | 按资源域灰度 | 字段/导出/异步任务与故障语义测试 |
| P7 旧模型收敛 | 旧表/字段/API 冗余清理 | 独立审批后删除 | 100% 对账、双读观察、备份恢复、回滚窗口关闭 |

任何阶段发现跨租户放行、INDETERMINATE 放行、授权扩大不可解释、撤权事件丢失，立即停止对应灰度并回滚。

## 8. 当前代码基线与需要纠正的旧描述

### 8.1 Admin 当前 main 的静态复核

- `src/api/admin.ts` 当前已提供 `fetchAuthorizationResourceCatalog()`，调用 `GET /system/authorization/resource-tree`。
- 同文件已提供 `fetchRoleAuthorizationTree(roleId)`，调用 `GET /system/authorization/resource-tree/{roleId}`。
- `RolePage.tsx` 已实现同一角色资源树缓存、并发请求合并；不可重复开发同类 GET。
- 角色授权写入仍分散为 `assignRoleMenus`、`assignRolePermissions`、`assignRoleDepts`；需统一事务命令。
- `MenuPage.tsx` 已读取统一资源目录和菜单数据策略摘要，但仍嵌入 `PermissionPage`，需要继续核对实际 Tabs/独立权限 CRUD 是否重复维护事实来源。
- 菜单目录和角色授权资源树是两种管理视图；不能合并为当前用户有效授权快照。

### 8.2 后端已有数据策略基础，但不是完整 ABAC

- `MenuDataPolicyResourceRegistry` 当前以服务端白名单注册资源键、菜单 path/type/permission 和支持的 schema。
- `MenuDataPolicyResourceResolver` 从可信 `TenantContext` 解析唯一菜单映射并读取策略快照；未知/缺失/重复映射失败关闭。
- `MenuDataPolicyExecutionSwitch` 默认关闭（`onevue.system.menu-data-policy.execution-enabled:false`）。
- 当前解析器注释明确：它只完成资源绑定，不替代接口授权，也不直接拼接业务 SQL。
- 目前已知首期注册资源为 USER_DIRECTORY、支持 ORG_SCOPE；这不能被描述为全系统行级授权已生效。
- 必须逐个验证执行计划是否真实接入 Repository/SQL，以及列表、详情、导出、批量、后台任务的覆盖。

## 9. Phase 0 必须补齐的交付物

1. 现有全部授权表 DDL、外键、索引、唯一约束、软删除、tenant scope、Flyway checksum 与真实 schema history。
2. 资源目录、菜单、页面、按钮权限码、API、业务数据对象、字段之间的完整映射。
3. 所有授权写入口：user-role、role-menu、role-permission、role-dept、role-user、user_data_scope、role scope 字段、policy publish、resource status。
4. 所有 PEP：Spring Security 注解、Gateway Filter、Controller、Service、Repository、SQL、导出/下载、异步任务。
5. Subject/Resource/Action/Environment 属性可信来源、可空、时效、租户范围矩阵。
6. 当前用户菜单快照、按钮权限、服务端 API 鉴权和数据查询过滤的消费者矩阵。
7. 多角色、GLOBAL/TENANT、空值、失效角色、软删除、用户多维数据范围的 as-is 兼容测试。
8. auth_version/Outbox/Redis/Session/Gateway 撤权传播调用图和并发锁顺序。
9. 真实 PostgreSQL 多租户数据访问测试基线、前端授权管理 E2E 基线。
10. 资源试点候选评估、威胁模型、回滚方案和独立安全评审记录。

## 10. 验收标准

每条结论绑定仓库、分支、精确 40 位 SHA、源码路径/行、执行命令、退出码、测试数量、失败细节和日志路径。静态阅读只能标记 STATICALLY_WIRED/STATIC_FINDING；未运行标 NOT_RUN；证据不足标 NOT_VERIFIED。Hosted CI 的 QUEUED/PENDING/CANCELLED 不能标 PASS。

必须覆盖：
- 跨租户资源目录读取/编辑、GLOBAL/TENANT 角色组合、平台管理员能力范围。
- 直接 API 调用、伪造按钮、页面绕过、HTTP method/route 映射歧义。
- 多角色合并、显式 DENY、缺失/伪造/过期属性、PDP/PIP 故障。
- 数据列表/详情/更新/删除/统计/导出/下载/批量/异步任务一致性。
- 字段读写、脱敏、导出列、批量写入。
- 并发授权更新、revision 冲突、锁后集合漂移、Outbox 失败与重试。
- Redis 丢失/超时、旧 JWT、旧缓存、Session revoke 与 Gateway 版本检查。
- Flyway 空库安装、现网升级、回滚/前滚、数据对账。
- 资源树单次读取、统一保存原子性、旧 API 兼容和前端快照刷新。

## 11. 本轮已复核源码（仅静态）

- Admin `RolePage.tsx` blob：`fcee304619c00cbbcf96dc40bf5d302ba1fa1c6f`。
- Admin `MenuPage.tsx` blob：`0669aa68732ef1a0aae965286f24a7d60d1af19f`。
- Admin `src/api/admin.ts` blob：`e31f1e3689f84690596a8c826c1eae66aa153ff9`。
- Backend `AdminServiceImpl.java` blob：`29a64b6fa72987fd4ca611b3b08226b681b1476b`。
- Backend `RoleService.java` blob：`850896548b7d841de89cc14451811ab5ccae5347`。
- Backend `MenuDataPolicyResourceResolver.java` blob：`b6bbc0c2a5b72527a892b8ef534e2d5a342d9995`。
- Backend `MenuDataPolicyResourceRegistry.java` blob：`c670925bf5c2d3789a1ffaef7e358a2935ad06bc`。
- Backend `MenuDataPolicyExecutionSwitch.java` blob：`4a33bf42ddbdbe1d355add726d7880868412efe2`。

这些是文件 blob SHA，不是仓库 commit SHA，也不是测试通过证据。尚未读取完整 Flyway/真实 PostgreSQL schema history，表结构盘点保持 NOT_VERIFIED；本轮没有执行 Maven、数据库或 E2E 测试。

## 12. 执行顺序与并行关系

1. 以 Backend/Admin/Ops 最新 main 重新冻结 Phase 0 精确基线；核对旧 Issue #1464/#1466/#386 与已有聚合 API 的真实差距。
2. 并行完成表/Flyway 清单、授权写入口/PEP 调用图、Admin 资源树和当前用户快照消费图。
3. 先评审资源类型、关系类型、稳定 resource_key、GLOBAL/TENANT 规则和旧 RBAC 映射。
4. 再决定新增/改造表结构；不得在 Phase 0 结束前直接删除旧表或改历史迁移。
5. 并行定义统一资源目录 DTO、角色授权快照 DTO、当前用户有效授权快照 DTO 和统一写入 revision 契约。
6. 先实现只读兼容聚合，再统一写入事务和 Outbox；旧 API 通过同一领域服务兼容。
7. PDP 纯逻辑和策略 DSL 可独立开发；生产 PEP 切换必须等待 Phase 0/1 退出门禁与独立安全审查。
8. 选择低风险垂直资源域做影子决策，再逐步接入功能、行级和字段级 PEP。
9. 每个阶段单独 PR/精确 SHA/独立验收；不得把文档 PR、静态审查或合并状态冒充功能完成。

本轮结论：**可以重构，且建议重构；但先重构授权模型与兼容适配层，再分阶段迁移执行链，绝不进行一次性删表式重写。**


## 13. 角色授权前端写入链的进一步静态核对

补充读取 Admin `RolePage.tsx` 后，确认目前不仅是菜单、按钮和机构三个弹窗分别保存，还存在以下独立写入路径：

- 菜单分配：`handleAssignMenus` -> `assignRoleMenus(roleId, checkedMenuIds)`。
- 权限码分配：`handleAssignPermissions` -> `assignRolePermissions(roleId, checkedCodes)`。
- 机构范围：`handleAssignDepts` -> `assignRoleDepts(roleId, checkedDeptCodes)`。
- 字段权限矩阵：`saveRole({...role, fieldPermissions})`，矩阵对变更角色使用 `Promise.all` 并发保存。
- 角色成员：`handleAssignUsers` -> `assignRoleUsers(roleId, checkedUserIds)`。
- 角色自身的 dataScope/bizScope 等仍由角色保存表单处理。

这些写入并非一个原子授权快照。尤其字段权限矩阵对多个角色并发保存时，若部分请求成功、部分失败，前端只显示整体异常，但服务端可能已有部分角色更新；需按每个 role 的事务/Outbox 状态核对，并设计可重放补偿。

因此统一写入命令的边界要明确：
- 单角色授权配置（资源 grants + 角色范围 + 策略绑定 + expectedRevision）作为一个原子命令。
- 角色成员分配属于主体—角色关系变更，必须使用独立但同样带 revision/事务/Outbox 的命令；不要把大量用户成员操作与单角色策略内容无差别合并。
- 多角色字段权限批量操作必须提供批次幂等键和逐角色结果，或拆为每角色独立事务并明确部分成功结果；不能使用无审计的 Promise.all 伪装全有或全无。
- 用户级 `onevue_user_data_scope` 是用户主体覆盖/附加约束，不能混入角色级 snapshot 的角色授权字段。

该发现为静态代码读取，不是并发故障测试结论。


## 14. 2026-12-10 最新基线复核与 Phase 0 退出门禁（增量）

### 14.1 精确仓库基线

- Backend jake1012wj/onevue-webflux main 最近提交记录：b67023b6f4038da808b0b6a917c2dd6d5f4262c1（2026-12-09，Swagger/security headers）。
- 该 SHA 是本次通过 GitHub 最近提交列表取得的最新可见 main 提交，不代表授权相关代码已修改。
- Admin 与 Backend 授权源码的文件 blob SHA 见第 11 节；blob SHA 不是仓库 commit SHA。
- 本文档 blob SHA：1e7a7051c4245e460edf636ca9805063e7143c30（本次更新前）；PR #35 分支仍存在。
- Backend #1556 正文基线仍指向较早提交；后续必须先冻结各仓库 main SHA，再将证据逐项绑定到对应基线。

### 14.2 当前已知差距的优先级

| 优先级 | 范围 | 已知事实 | 退出证据 |
|---|---|---|---|
| P0-A | DB/Flyway | 尚未取得全部迁移文件清单、DDL、checksum 与目标库 flyway_schema_history | 迁移文件与真实数据库版本逐项对账；无目标库访问时保持 NOT_VERIFIED |
| P0-B | 授权写入 | Admin 角色授权编辑仍有多条独立写入；统一 GET 不代表统一事务写入 | 所有写入口调用图、事务边界、revision/Outbox 契约及旧 API 委托测试 |
| P0-C | 撤权 | assignRoles、saveUserDataPermissions 缺少已证明的版本递增/持久化撤权闭环；assignRolePermissions 存在关系写入与逐用户 revoke 分离 | DB 事务 + Outbox 原子性、失败重试、Redis 单调投影、Gateway 旧 JWT 拒绝的真实集成证据 |
| P0-D | 授权消费 | 当前确认 USER_DIRECTORY 的一条真实行级查询消费链；不能外推为全域 ABAC | 按 DATA_OBJECT 列出查询、写入、count、导出、下载、异步任务所有 PEP |
| P0-E | 前端资源树 | 已有目录 GET 和角色授权 GET；MenuPage 仍需核实 PermissionPage 独立 CRUD/重复事实源；当前用户有效授权快照需独立盘点 | 首屏网络请求断言、三类 API scope 契约、revision 一致性 E2E |

### 14.3 不可破坏的兼容语义

1. 多角色 dataScope 的现有最宽范围合并及 CUSTOM 部门并集。
2. bizScope / fieldPermissions 的当前并集与空值宽松语义；迁移不得静默改为 DENY，也不得未经业务决策将 unrestricted 当作新模型的永久默认。
3. onevue_user_data_scope 的 OFFICE/COMPANY/USER/ROLE 维度 AND 语义，继续作为用户级约束单独处理。
4. MenuDataPolicy 只作为额外 AND；Tenant 是不可覆盖的硬隔离。
5. 旧 JWT 缺少 authVersion/userId 的兼容放行行为必须列入安全决策与淘汰计划；在确认 token 签发覆盖率前，不可直接切换为全量拒绝造成登录/服务中断，也不可忽略其绕过风险。
6. BFF Session revoke 不等于 Bearer JWT 撤权；Redis key 丢失、超时与版本不一致必须有明确的 fail-closed/恢复协议。

### 14.4 本阶段执行限制与下一批工作

- 本次只完成 GitHub 状态和已存在证据复核；没有修改产品代码，没有访问目标 PostgreSQL，没有运行 Maven、前端构建、API 或 E2E。
- 不允许以候选表清单替代真实 DDL；不允许在 Phase 0 结束前新增生产 PDP/PEP 切换或删除历史表。
- 下一批按并行工作流执行：①读取完整 Flyway 目录并提取授权相关 migration；②全仓枚举授权 Repository 写入口及调用方；③列出 Controller/Security 注解与 Gateway 路由保护；④核查 Admin PermissionPage 与当前用户授权快照消费；⑤以同一精确 commit SHA 生成可复核矩阵。
- 只有在所有 P0 未知项有证据或明确 NOT_VERIFIED、旧语义决策表经审查、攻击矩阵可执行后，Phase 0 才可退出。

本增量仍属于设计/静态证据整理，不是产品实现或验收通过。


## 15. 授权变更与撤权的事务协议（实施前设计）

> 本节是待评审的实现契约，不是现有代码行为。表名、锁 SQL、隔离级别和 Outbox 字段必须以 Phase 0 的实际 DDL 与数据库能力为准。

### 15.1 唯一事实源与版本分工

- 数据库用户授权版本（现有 auth_version 或经迁移确认后的等价字段）作为可恢复的持久化事实源；Redis 只作为 Gateway 快速读取的投影/缓存，不允许 Redis 单独生成权威版本。
- 一次授权变更必须在同一数据库事务内完成：授权关系变更、受影响用户版本递增、Outbox 事件持久化、审计记录。任一步失败整体回滚。
- 事务提交后，Outbox Worker 将 DB 版本单调投影到 Redis；Session 清理作为附加动作，不替代 JWT 版本校验。
- Worker 对事件重复投递必须幂等；旧版本事件不得覆盖新版本（Redis 侧只接受 max(current, event.version) 或等价 CAS）。
- Redis 投影失败必须保留待处理事件、重试、告警与可观测积压；Redis key 缺失必须能从 DB 权威版本重建，不能把缺失解释为版本 1 或直接放行。

### 15.2 授权写入分类与事务边界

不要把所有修改混成一个巨型 API。按聚合边界划分命令，但共用同一领域服务和撤权事件契约：

| 命令类别 | 典型入口 | 必须在事务内完成 |
|---|---|---|
| 用户成员关系 | assignRoles / assignRoleUsers | 旧/新角色关系、目标用户 auth_version、Outbox、审计 |
| 角色授权内容 | assignRoleMenus / assignRolePermissions / assignRoleDepts | 锁定角色、读取旧成员、更新授权、对受影响成员递增版本、Outbox、审计 |
| 用户数据范围 | saveUserDataPermissions | 用户数据范围替换、该用户 auth_version、Outbox、审计 |
| 角色数据/字段策略 | dataScope / bizScope / fieldPermissions | 角色配置更新、受影响成员版本递增、Outbox、审计 |
| 策略与资源发布 | policy publish/rollback、resource status | 计算绑定主体影响范围、递增版本或发布可比较 revision、Outbox、审计 |

角色成员变化需覆盖旧成员与新成员；角色权限内容变化需覆盖事务锁定后读取的成员集。GLOBAL 角色必须计算所有租户成员，不能以当前请求 TenantContext 缩小受影响集。

### 15.3 并发、锁与集合漂移

1. 先定义全仓唯一锁顺序（用户、角色、租户/资源聚合键排序），所有写入口必须遵守，避免成员分配与角色授权更新形成反向锁顺序。
2. 锁前成员集合只能用于候选锁和预估，不能作为最终撤权对象。
3. 获得聚合锁后重读旧成员/新成员；如果并发变更导致集合漂移，必须按既定策略重试或回滚，不能漏掉任一旧/新成员。
4. 批量影响用户时按稳定排序锁定/更新，限制单事务批量规模；超大 GLOBAL 角色变更需先设计可持久化分批工作流，不能在一次事务中静默截断。
5. 每个授权命令带 expectedRevision 或等价乐观锁条件；冲突返回明确版本冲突，不得覆盖并发保存。
6. 多角色字段权限批量保存若无法保证全批次原子性，必须有批次幂等键、逐角色状态和可重放补偿；前端不得将 Promise.all 的部分成功伪装成全有或全无。

### 15.4 Outbox 事件最小契约

事件至少携带：event_id、aggregate_type/id、授权变更类型、受影响 subject/user 标识、tenant scope（若版本按租户隔离）、持久化 auth_version、授权 revision、trace/request id、发生时间和 schema_version。

- Outbox 与业务关系/版本更新同库同事务写入。
- Worker 采用至少一次投递；消费端按 event_id 幂等，并按版本单调更新 Redis。
- Worker ACK 只能在投影与必要的持久化消费状态成功后执行；失败保留重试信息。
- 死信必须可审计、可告警、可人工重放；重放仍需幂等。
- Redis 全量丢失/恢复时，以 DB 版本批量重建并记录重建水位；重建期间 Gateway 必须采取明确的拒绝或受控降级策略，不得无版本放行。

### 15.5 Gateway 与 JWT 兼容迁移

- 新签发 Token 必须稳定包含 subject/userId、tenant scope（若适用）与 authVersion；签发时读取持久化权威版本。
- Gateway 对有版本 claim 的 Token，比较 Redis 投影版本；版本不一致拒绝旧 Token。
- Redis 缺 key 与 Redis 超时必须区分：缺 key 可按受控回源/重建流程处理；超时/不可用不能 fail-open。
- 当前静态证据指出缺少 userId/authVersion claim 的旧 Token 存在兼容放行分支。该分支是待关闭的兼容风险：先统计存量 Token 与签发来源、建立版本覆盖率，再按明确的过渡窗口拒绝无版本 Token；不能永久保留静默放行，也不能未评估就突然全量拒绝。
- auth_version 当前记录为 user-global。是否切换 tenant-scoped 必须先确定跨租户撤权语义、JWT claim、Redis key、登录初始化与数据迁移；禁止只改 Redis key 而不迁移全链路。

### 15.6 P0 回归测试矩阵（必须可重复）

| 故障/并发场景 | 必须断言 |
|---|---|
| 关系更新成功、Outbox insert 失败 | 整个 DB 事务回滚，旧关系/旧版本保持 |
| DB commit 成功、Redis 暂时不可用 | Outbox 保留待重试；旧版本 Token 不得因缓存异常被静默放行 |
| 同一事件重复投递 | Redis 版本不回退，重复消费无副作用 |
| 旧事件晚于新事件到达 | Redis 保持较高版本 |
| Redis key 丢失 | 从 DB 权威版本重建或明确拒绝，不回落默认值 |
| 角色成员并发增删 | 锁后集合重读，旧/新成员均进入版本失效范围 |
| GLOBAL 角色跨租户变更 | 所有租户受影响成员都被覆盖，Tenant 硬隔离不变 |
| 角色权限更新中途失败 | 授权关系与版本/outbox 同回滚；不出现写入成功但撤权永久丢失 |
| 无 authVersion 的旧 JWT | 按已批准迁移策略处理，不能无限期兼容放行 |
| BFF Session revoke 成功但 JWT 未过期 | Gateway 仍依据 authVersion 拒绝旧 JWT |

所有测试必须使用真实 PostgreSQL + Redis + Gateway/JWT 验证撤权链；mock SessionRevoker 仅作为单元级编排测试，不能作为撤权验收。

### 15.7 实施拆分与完成定义

- A：先补调用图和锁顺序评审，不改生产放行逻辑。
- B：实现持久化版本递增与 Outbox 原子写入，旧写 API 委托同一领域服务。
- C：实现 Redis 单调投影、重试/死信、key 重建与指标告警。
- D：接入 Gateway 版本检查和无版本旧 Token 迁移策略。
- E：用真实 PostgreSQL + Redis + Gateway 执行上述故障矩阵。
- F：最后再统一 Admin 写入体验；UI 聚合不能替代服务端事务。

完成定义：所有写入口都可追溯到同一撤权契约；授权关系、DB 版本、Outbox 原子一致；Redis 投影可重建且单调；旧 JWT 在策略规定时限内失效；并发/故障矩阵在真实依赖下通过。缺少任一项时不得标记 P0 完成。


## 16. 2026-12-10 Backend/Admin/ops 最新 main 撤权接线复核（增量）

### 16.1 本轮精确基线与文件证据

- Backend main：b67023b6f4038da808b0b6a917c2dd6d5f4262c1。
- Admin main：fcc557386d2684c035f3e0ce97d64e392881d99d。
- Ops main：b899cf845478ff2c47280825d5509ed0087c43ff。
- Backend AuthVersionOutboxProducer.java blob：26a3c87c4d3db0090d472eba979ad958bafc563c。
- Backend RoleServiceImpl.java blob：359b87de56f66cf471202054466d5901ddcdc04f。
- Backend AdminServiceImpl.java blob：29a64b6fa72987fd4ca611b3b08226b681b1476b。
- Backend AuthVersionOutboxWorker.java blob：86d6452bed4feba0cfe16527cccf631d4440c3b3。
- Backend AuthVersionProjectionStore.java blob：0a42ecce55f43c5392222f6641637f808abee4c7。
- Backend AuthVersionFilter.java blob：61cc19898d4ff127ba5cbd60cf3f1db3adea41ef。
- Backend AuthVersionStore.java blob：f509fc5efd25c61bbfb0914bc24f88be583548c0。
- Admin RolePage.tsx blob：fcee304619c00cbbcf96dc40bf5d302ba1fa1c6f；MenuPage.tsx blob：0669aa68732ef1a0aae965286f24a7d60d1af19f；PermissionPage.tsx blob：823210335f618eb7e97335260b7058fa2fa3bb80。

以上 SHA 除仓库基线外均为文件 blob SHA，不能用作 commit SHA。

### 16.2 已纠正：Outbox 已有生产端，多个写入口已经接线

V290 创建 onevue_auth_version_outbox，V291 将 MFA_RESET 加入事件白名单。V290 明确 PostgreSQL onevue_user.auth_version 是权威版本，Redis 是可重建投影；事件表具有唯一 user/version、状态约束、claim fencing、失败重试和索引。

当前 main 的 AuthVersionOutboxProducer.recordUserChanges 在同一个 TransactionalOperator 中逐用户执行 DB auth_version + 1 和 Outbox INSERT；任何一项失败应使该生产事务回滚。该方法本身有独立事务包装，真实调用方还需验证它与业务关系写入使用同一个 transactionManager/ConnectionFactory。

静态调用链已确认：
- 用户角色替换：AdminServiceImpl.replaceRolesAndRecord 在 assignRoles 的响应式事务内更新关系并调用 USER_ROLE_ASSIGNMENT Outbox。
- 用户级数据范围：saveUserDataPermissions 锁定用户、比较并替换 onevue_user_data_scope，变化时调用 USER_DATA_SCOPE Outbox。
- 角色自身 dataScope/bizScope/fieldPermissions/status/role code：RoleServiceImpl.update 锁定角色、比较授权字段并保存，再对受影响成员调用 Outbox；GLOBAL 角色使用全租户成员查询。
- 角色菜单：RoleServiceImpl.assignMenus 在事务内替换菜单关系，再调用 recordRoleAuthorizationMemberChanges。
- 角色权限码：RoleServiceImpl.assignPermissions 在事务内替换权限关系，再调用同一成员撤权事件生产路径。
- 角色部门范围：assignDataDepts 替换部门关联后调用 ROLE_DATA_SCOPE。
- 角色成员：assignUsers 计算旧/新成员对称差，只对变化成员写入 ROLE_MEMBERSHIP Outbox。
- 角色字段/范围通过 RolePage 的 saveRole 最终进入角色更新路径；当前不是统一授权快照命令。

因此，旧 Issue 中“assignRoles/saveUserDataPermissions 未接 Outbox”已过期；不能继续作为当前 main 的缺陷描述。

### 16.3 Worker、Redis 投影与 Gateway 的当前状态

- Worker 仅在 onevue.auth.version.outbox.worker.enabled=true 时创建；Ops main 的 deploy/docker-compose.yml 和 deploy/docker-compose.prod.yml 均显式为 Auth 容器设置 ONEVUE_AUTH_VERSION_OUTBOX_WORKER_ENABLED=true。这是部署配置证据，不等于当前运行实例已启动或积压为零。
- Worker 通过 PostgreSQL claim lease、claim_token fencing、Redis 投影成功后 ACK；失败会重试并在达到次数后进入 DEAD。
- Redis 投影用 Lua 做十进制字符串比较，保证 user-global authVersion 单调递增；登录写入的 AuthVersionStore.set 已委托同一 advance，不再普通 SET 回退。
- Gateway AuthVersionFilter 对普通 API JWT 缺少 userId/authVersion 的情况拒绝放行；Redis 缺 key 拒绝，Redis 故障返回 503，不 fail-open。
- 版本仍为 user-global；V290 的 tenant_id 是触发变更审计信息，不代表 tenant-scoped 版本。

### 16.4 当前仍未关闭的缺口

1. 生产端原子性缺少真实端到端证明：现有 Producer 单测只验证参数拒绝/空用户不访问 DB；RoleService 事务代理测试使用 mock transaction manager/producer；Outbox PostgreSQL IT 验证认领、并发、fencing、retry、ACK 状态机，不是业务授权关系 + auth_version + Outbox 同一真实事务的集成测试。
2. 完整链路缺少真实 Gateway JWT 证明：AuthVersionFilter 单测覆盖缺失 claim、Redis 缺 key、版本匹配和 Redis 故障，但没有真实签发 JWT + PostgreSQL + Redis + Gateway 的撤权 E2E。
3. 角色权限 API 有额外非持久化 Session revoke：AdminServiceImpl.assignRolePermissions 先读取成员，再调用已在 RoleServiceImpl 事务内写 Outbox 的 assignPermissions，随后串行执行 sessionRevoker.revokeAll。若后续 Session revoke 中途失败，API 会报错，但角色权限与 Outbox 可能已提交；必须明确其语义、补偿与 UI 部分失败提示，不能误认为该串行 revoke 是 JWT 撤权的唯一保障。
4. Admin 字段权限矩阵仍是多角色 Promise.all：RolePage.handleSaveMatrix 对多个角色分别调用 saveRole；每个角色可能独立提交并写 Outbox。一个请求失败不代表其他角色回滚，前端当前整体错误提示可能掩盖部分成功。需要批次幂等/逐角色结果，或明确逐角色提交与恢复。
5. 授权配置尚未统一写入：RolePage 仍分别保存菜单、权限码、部门、成员、角色字段范围；MenuPage 嵌入 PermissionPage，权限字典仍有独立 CRUD。现有聚合 GET 不等于一个 revision 化的写入快照。
6. 部署配置不等于运行时证据：Compose 已设置 Worker enabled，但仍需检查运行实例环境、Worker 日志、PENDING/RETRY/DEAD 积压和投影延迟告警。
7. 数据库实际应用版本仍未确认：已静态读取 V1/V2/V26/V50/V54/V285/V290/V291；目标 PostgreSQL 的 flyway_schema_history、checksum、失败/缺失记录仍 NOT_VERIFIED。

### 16.5 当前授权模型的真实 DDL 线索（静态）

- V1 基线已有 onevue_role：scope_type、is_protected、data_scope（默认 ALL）、biz_scope、field_permissions。
- V1 基线已有 onevue_role_dept、onevue_role_menu、onevue_role_permission、onevue_user_role。
- V2 增加/确保 onevue_role.field_permissions。
- V26 增加 onevue_user.auth_version，默认 1。
- V50 创建 onevue_user_data_scope，唯一键为 tenant_id/user_id/scope_type/scope_code。
- V54 创建租户级 onevue_data_policy 和 onevue_data_scope_visible，其中 OFFICE/COMPANY/USER/ROLE 条件采用 AND；无用户范围记录时返回 TRUE。
- V285 创建 onevue_menu_data_policy，并以 CHECK 约束强制 enabled = FALSE，明确配置存储不等于执行已启用。
- 上述是 migration 文件 DDL，不是目标数据库真实 schema history。

### 16.6 Admin 现状与实施优先级

- Admin 已有目录 GET 和角色授权 GET；继续复用，不重复造 API。
- RolePage 菜单、权限、部门、成员写入仍分离；字段矩阵为跨角色 Promise.all。
- MenuPage 嵌入 PermissionPage；PermissionPage 自身执行 permission CRUD，需决定它是资源目录维护的兼容管理视图，还是保留独立权限字典；不能同时作为两个独立事实源。
- 下一批优先级：A) 真实 PostgreSQL Flyway history/checksum；B) 真实 DB 原子事务测试（业务关系+auth_version+Outbox）；C) Worker runtime/积压/告警；D) JWT/Gateway 端到端撤权；E) Admin 部分成功语义和统一 revision 写入。
- 本轮仅完成 GitHub 源码/迁移/Compose 静态读取与文档更新；未修改产品代码、未访问目标 PostgreSQL、未运行 Maven/Redis/Gateway/E2E。上述测试均 NOT_RUN 或 NOT_VERIFIED，不得标记 PASS。


## 17. 2026-12-10 PostgreSQL 原子性验收覆盖复核（Backend main）

本节基线：Backend main commit `b67023b6f4038da808b0b6a917c2dd6d5f4262c1`。以下 blob SHA 均为文件对象 SHA，不是 commit SHA。

### 17.1 已有测试实际证明的范围

| 文件 | Blob SHA | 实际覆盖 | 未覆盖 |
|---|---|---|---|
| `V290__auth_version_transactional_outbox.sql` | `3722b4514304f70b00c0789058163e8193268d5f` | Outbox 表、约束、状态迁移、租约和索引 | 业务授权表与 Outbox 的事务联动 |
| `V291__auth_version_outbox_mfa_reset_event.sql` | `05fabb5a3fc1946856dd6e61e0e4d6a324d8edfe` | MFA_RESET 事件类型扩展 | MFA 重置端到端撤权 |
| `AuthVersionOutboxProducer.java` | `26a3c87c4d3db0090d472eba979ad958bafc563c` | 主 transactionManager + TransactionalOperator；逐用户 DB auth_version bump 后 insert Outbox | 真实数据库下事务管理器/Connection 绑定和故障回滚 |
| `RoleServiceImplTransactionalProxyTest.java` | `020fa252958d1d8fc6e1579e6f6aad925abb92df` | Mock 事务管理器下代理、校验/授权写失败触发 rollback | PostgreSQL 真实事务 |
| `AuthVersionOutboxProducerTest.java` | `2add723cc07cfc806b399cc16b2545e4f36dc598` | 参数边界 | DB 写入失败与事务回滚 |
| `AuthVersionOutboxPostgresIT.java` | `daf51ceed9d162dc95fbed840920ebe1c7a85a0f` | PostgreSQL Outbox 初始状态、claim、fencing、retry、reclaim、delivery、终态不可变 | 调用 Producer；更新 onevue_user/角色关联；授权+版本+事件原子性 |

### 17.2 重要结论

不能将“存在 PostgreSQL Outbox IT”表述为“授权写入与 Outbox 原子性已通过”。当前 IT 直接操作 Outbox 表，未调用 Producer，也未触碰用户或角色授权关系。Producer 的代码使用相同命名的主 transactionManager 是正确设计方向，但仍需要真实 PostgreSQL 测试确认嵌套响应式事务确实共享连接和回滚边界。

当前验收标签：
- Outbox 状态机 PostgreSQL 测试代码：EXISTS_NOT_RUN。
- 授权关系 + auth_version + Outbox 原子提交/回滚：NOT_VERIFIED。
- 外层 RoleService/AdminService 事务与 Producer 事务 join：NOT_VERIFIED。
- Worker/Redis/Gateway JWT 端到端撤权：NOT_RUN。

### 17.3 下一项必须新增的 PostgreSQL 集成验收

1. **成功路径**：创建专用用户和授权关联，调用真实 Producer/事务管理器；验证授权关联变更、auth_version 精确递增、Outbox 存在唯一对应事件。
2. **Outbox 故障路径**：让事件插入触发可控约束错误；验证 auth_version 与授权关联同时回滚，Outbox 无残留。
3. **批量回滚路径**：批量第二个用户插入事件失败；验证第一个用户的版本与事件也回滚。
4. **外层事务路径**：经真实 RoleService 授权入口调用 Producer，验证内外层事务共享同一数据库事务。
5. **并发路径**：同用户角色替换与角色成员变更并发，验证版本单调、事件无遗漏、锁顺序无死锁；对可重试冲突定义明确重试策略。

禁止以 Mock TransactionManager、只验证 Outbox 状态机或仅检查 Compose worker 开关替代上述证明。本轮只做 GitHub 源码/测试覆盖静态复核，未运行 Maven、PostgreSQL、Redis、Gateway 测试，也未修改产品代码。


## 18. 2026-12-10 角色权限撤权与 Admin 多角色矩阵保存复核

本节基线：
- Backend main commit `b67023b6f4038da808b0b6a917c2dd6d5f4262c1`
- Admin main commit `fcc557386d2684c035f3e0ce97d64e392881d99d`

### 18.1 assignRolePermissions 双层成员快照

当前 `AdminServiceImpl.assignRolePermissions` 先通过 `roleService.findUserIds` 读取成员，再调用 `roleService.assignPermissions`，最后按先前快照逐个调用 `sessionRevoker.revokeAll`。

而 `RoleServiceImpl.assignPermissions` 在角色锁定后执行权限变更，并由 `recordRoleAuthorizationMemberChanges` 再次读取成员集合，向 AuthVersion Outbox 写入事件。因此：
- Bearer JWT 持久撤权的成员集合由 RoleService 锁内查询决定，不应依赖 Admin 层锁前快照。
- Admin 层 Session 清理快照与 Outbox 快照不是同一时点；并发成员变化可能导致 Session 清理目标过期。
- RoleService 事务和 Outbox 可能已经提交后，Admin 的同步 Session 清理才执行。若中途失败，API 报错不代表授权回滚。
- BFF Session 清理与 Gateway JWT authVersion 校验是两种不同机制，不得混为同一个撤权成功条件。

修复方向：先明确 SessionRevoker 的目的和幂等性；优先改为可重试、可观测的事务外副作用，或定义明确的部分成功响应。不得在未验证前直接删除调用。

### 18.2 RolePage 字段权限矩阵部分成功

当前 `src/pages/admin/RolePage.tsx` 对变化角色构造多个 `saveRole` 请求并使用 `Promise.all` 并发执行；每个角色成功后单独失效资源快照。任一请求失败时统一显示失败提示，没有保留逐角色结果。

这意味着多角色矩阵不是原子批量操作：部分角色可能已提交，其他角色失败，UI 却没有披露成功/失败集合。直接换成 `Promise.allSettled` 只能改善结果可见性，不会把多次独立事务变成一个原子事务。

短期：逐角色收集结果、明确成功/失败角色、仅刷新成功项、保留失败项重试状态。
长期：若业务要求全有或全无，提供服务端批量命令，以 expectedRevision + 幂等键，在单一 PostgreSQL 事务中排序锁定全部角色、统一校验/写入并写 Outbox；否则明确采用逐角色独立提交协议。

### 18.3 新增验收场景
- 角色成员在 Admin 锁前读取后并发变化：验证 Outbox 按 RoleService 锁内成员集合产生。
- SessionRevoker 在第 N 个用户失败：验证授权已提交状态清晰可见，清理任务可幂等重试。
- N 个角色矩阵中间一个失败：页面准确显示部分成功，不重复提交已成功项。
- 两个管理员并发编辑同一角色：expectedRevision 冲突后不覆盖对方更新。
- 重复请求：幂等键避免重复执行非幂等副作用，授权版本事件仍可追踪。

本节为源码静态审查和修复协议；没有修改产品代码，没有运行前端构建、Maven、PostgreSQL、Redis 或 E2E。
