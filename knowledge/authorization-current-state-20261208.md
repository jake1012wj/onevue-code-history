# OneVue 授权现状盘点（2026-12-08）

> 本文是 RBAC → ABAC 迁移计划 AUTHZ-ABAC-2026-01 的 Phase 0 初步源码盘点。它不是完整授权调用图，也不是本地验收报告。所有结论仅对应下列精确 main SHA。

## 精确基线

| 仓库 | 分支 | SHA |
| --- | --- | --- |
| onevue-webflux | main | 18c1042f4147dda3125abba8f5db9edc08a4d699 |
| onevue-admin | main | 42bf14e018f206ae06933353bf3e7d9bfef5f16e |
| onevue-ops | main | ee2d1a09f3561f68c4f6791e9cba04d11fb2784d |

本轮仅静态读取 GitHub 源码。Maven/JUnit、PostgreSQL、API、前端和本地 Runner 均未执行，状态 NOT_RUN。

## 已确认模型

### RBAC 核心实体和关系

- OnevueRole 映射 onevue_role，含 scopeType、isProtected、dataScope、bizScope、fieldPermissions。
- OnevuePermission 映射 onevue_permission。
- OnevueUser 含 platformAdmin、authVersion；roles、permissions 为 transient 字段。
- OnevueOffice 含 officeCode、parentCode、officeType、tenantId。
- V1 基线迁移包含 onevue_menu、onevue_permission、onevue_role、onevue_role_dept、onevue_role_menu、onevue_role_permission、onevue_user_role。
- 关联表承载角色-机构、角色-菜单、角色-权限码、用户-角色关系；不可在首期删除或重建这些旧关系。

### 角色级范围字段

V2 迁移为 onevue_role 增加 field_permissions。OnevueRole 当前仍包含 dataScope、bizScope、fieldPermissions。因此这些字段不是可以直接替换的空壳；必须追踪所有读写方、授权组合语义和实际 SQL/查询消费方。

### 菜单数据策略当前边界

- V285 新增 onevue_menu_data_policy，以 tenant_id + menu_id 为主键，保存 schema_key、policy_config、revision、enabled。
- V285 约束 enabled 必须为 FALSE；注释说明它不替代角色 dataScope、用户级范围和租户级无归属策略。
- MenuDataPolicyService 只负责租户隔离、Schema 校验、配置序列化、revision 冲突；注释明确当前不将配置注入业务查询。
- MenuDataPolicyExecutionSwitch 默认 false。
- ResolvedMenuDataPolicySnapshot 只证明资源和菜单策略绑定，不代表角色/用户/租户数据范围已组合，也不能单独作为查询放行依据。
- MenuDataPolicyExecutionPlanFactory 能为 USER_DIRECTORY 生成组织范围附加约束；MenuDataPolicySqlPredicateFactory 使用固定列名和绑定参数。
- 本次尚未证明这些执行组件已被所有目标查询消费，也未证明详情、导出、统计、写入和后台任务全覆盖。

### 授权资源树的实际语义

AuthorizationResourceTreeService 的 SCOPE_LEVELS 明确表示：
- menus = RESOURCE
- buttonPermissions = MENU_CHILD_WITH_ROLE_PERMISSION
- dataScope / bizScope / fieldPermissions / officeCodes = ROLE
- menuDataPolicy = MENU_CONFIGURATION_ONLY_NOT_ENFORCED

因此统一资源树是管理端目录/快照聚合，不是 ABAC PDP/PEP；菜单策略摘要不是已生效的数据授权。

### 租户上下文

TenantContext 使用 Reactor Context 保存 tenantId、userId、platformAdmin、memberRole。TenantContextWebFilter 在认证后从 LoginUser/JWT 读取租户身份；普通用户携带 X-Tenant-Id 会被拒绝，平台管理员切换租户需验证目标租户启用状态。TenantContext.requireTenantId() 在缺失时失败，避免无租户条件退化为全表查询。

## 源码定位

- onevue-common/onevue-common-database/src/main/java/com/onevue/database/entity/OnevueRole.java
- onevue-common/onevue-common-database/src/main/java/com/onevue/database/entity/OnevuePermission.java
- onevue-common/onevue-common-database/src/main/java/com/onevue/database/entity/OnevueUser.java
- onevue-common/onevue-common-database/src/main/java/com/onevue/database/entity/OnevueOffice.java
- onevue-framework/src/main/java/com/onevue/framework/context/TenantContext.java
- onevue-system/src/main/java/com/onevue/system/tenant/TenantContextWebFilter.java
- onevue-system/src/main/java/com/onevue/system/admin/service/AuthorizationResourceTreeService.java
- onevue-system/src/main/java/com/onevue/system/service/MenuDataPolicyService.java
- onevue-system/src/main/java/com/onevue/system/service/MenuDataPolicyExecutionSwitch.java
- onevue-system/src/main/java/com/onevue/system/service/MenuDataPolicyExecutionPlanFactory.java
- onevue-system/src/main/java/com/onevue/system/service/MenuDataPolicySqlPredicateFactory.java
- onevue-system/src/main/java/com/onevue/system/service/MenuDataPolicyResourceResolver.java
- onevue-system/src/main/java/com/onevue/system/service/MenuDataPolicySchemaRegistry.java
- onevue-system/src/main/resources/db/migration/V1__baseline_schema.sql
- onevue-system/src/main/resources/db/migration/V2__field_permissions_and_password_policy.sql
- onevue-system/src/main/resources/db/migration/V285__menu_data_policy_revisioned_storage.sql

## Flyway 目录初步观察

在 Backend main 的 onevue-system/src/main/resources/db/migration 目录中，静态树扫描发现 281 个 SQL 文件，版本编号范围 V1–V288，存在版本号不连续。最大文件版本不能证明实际数据库 schema history 已执行到该版本；必须与目标数据库 flyway_schema_history 交叉核对。V285 是菜单数据策略配置迁移；V286–V288 是按钮字典/国际化及数据总线相关迁移，不应误认为 ABAC 迁移。

## 尚未完成的盘点（NOT_VERIFIED）

1. 全部 Repository/Service/Controller 的 RBAC 数据读写调用图。
2. 所有权限注解、权限码校验、Gateway/Auth/System SecurityConfig 的职责与覆盖路径。
3. 角色 dataScope/bizScope/fieldPermissions、role_dept、role_menu、role_permission、user_role 的所有消费方。
4. 菜单数据策略执行开关、解析器、执行计划、SQL 谓词的真实调用链和业务覆盖面。
5. 详情、导出、统计、批量、下载、后台任务的行级/字段级数据授权。
6. Admin 菜单管理、角色授权、当前用户导航/路由/按钮的所有 API 消费方。
7. 缓存刷新、撤权传播、策略版本、审计链路和并发更新语义。
8. 数据库实际 Flyway schema history 与迁移文件的版本/校验和一致性。
9. 适合作为首个 ABAC 垂直试点的真实业务模块。
10. 本地可信 Runner 的测试执行证据与独立安全审查。

## 下一批任务

1. 按表、字段、Repository、Service、API 建立授权数据流矩阵。
2. 建立 Subject/Resource/Action/Environment 属性字典与可信来源矩阵。
3. 检查 Gateway/Auth/System 三处 SecurityConfig 和全部方法/API 权限检查。
4. 查清菜单数据策略执行组件的真实调用链，禁止把 helper 类存在误判为业务已接入。
5. 对照真实数据库 Flyway history，核实空库安装和升级路径。
6. 完成试点候选评估、威胁模型和可重放攻击测试矩阵。
7. Phase 0 退出评审通过前，不接入生产 PDP/PEP，不更改现有放行/拒绝行为。


## 2026-12-10 后续复核：撤权 Outbox 接线纠偏（Backend main 静态源码）

本轮重新读取 Backend main 的 `AdminServiceImpl.java`，文件 blob SHA：`29a64b6fa72987fd4ca611b3b08226b681b1476b`。Backend 当前可见最近提交：`6ef2bd518de82695bd8471ea3f045cd0ae78089c`。

### 已确认不应再沿用的旧结论
1. `saveUserDataPermissions` 当前已有 `@Transactional(transactionManager = "transactionManager")`，先锁定用户行、读取并比较现有范围，只有实际变更才执行 DELETE + OFFICE/COMPANY/USER/ROLE 插入，随后调用 `authVersionOutboxProducer.recordUserChanges(..., "USER_DATA_SCOPE", ...)`。因此 2026-12-08 旧评论“未见 authVersion bump/Outbox”已过期。
2. `assignRoles` 当前通过 `replaceRolesAndRecord` 锁定用户行、比较角色集合，真实变化后执行关系替换，再调用 `recordUserChanges(..., "USER_ROLE_ASSIGNMENT", ...)`。因此旧评论“未见版本递增/Outbox”已过期。
3. `assignRolePermissions` 当前仍是先调用 `roleService.assignPermissions`，再逐用户 `concatMap(sessionRevoker::revokeAll)`。本轮源码尚未证明权限关系写入、用户版本事件与撤销传播在同一可靠事务/Outbox 闭环中；仍保留为重点审查项，不得把 BFF Session revoke 等同于普通 JWT 撤权。
4. 上述均为源码静态证据，不是 PostgreSQL、Redis Worker、Gateway 或 E2E 运行验收；Outbox 消费端投影、失败重试、Redis 重建、旧 JWT 实际拒绝仍需独立套件。

### 本轮验收去重与剩余差距
- 不重复设计/重复实现用户角色分配和用户数据范围变更的基础 Outbox producer 接线；下一步只核查事务代理、producer SQL、Outbox worker 与 Gateway 投影的跨层闭环。
- 优先补 `assignRolePermissions` 的授权关系 + 持久化撤权事件一致性，覆盖角色权限码变化、多用户、部分失败、并发和重复请求。
- 目标 PostgreSQL `flyway_schema_history` / checksum 仍 NOT_VERIFIED；本轮未运行 Maven、PostgreSQL、Redis、Gateway、API 或 E2E。



## 2026-12-10 13:00 JST 后续纠偏：角色权限码变更已在 RoleService 内接入 Outbox

本节**覆盖并修正**上文 2026-12-10 早先“assignRolePermissions 尚未证明权限关系与 Outbox 同事务”的判断。早先只检查了 AdminServiceImpl 调用方，没有继续追踪被调用的 RoleService 实现，证据链不完整。

### 精确源码证据
- Backend main HEAD：`608899c194e80187daccdfd7dbf3546e803937c5`。
- `RoleServiceImpl.java` blob：`359b87de56f66cf471202054466d5901ddcdc04f`。
- `AdminServiceImpl.java` blob：`29a64b6fa72987fd4ca611b3b08226b681b1476b`。
- `AuthVersionOutboxProducer.java` 本轮已读取源码：`recordUserChanges` 对用户去重，逐用户执行 DB `auth_version = auth_version + 1` 并插入 Outbox；整个序列通过主 PostgreSQL `transactionManager` 的 `TransactionalOperator` 包装。

### 正确调用链
1. `AdminServiceImpl.assignRolePermissions` 先读取角色成员，再调用注入的 `RoleService.assignPermissions`。
2. `RoleServiceImpl.assignPermissions` 带 `@Transactional(transactionManager = "transactionManager")`，锁定/校验角色、校验权限码，比较旧权限集合；只有集合真实变化时才替换 `onevue_role_permission`。
3. 替换完成后调用 `recordRoleAuthorizationMemberChanges`，按 GLOBAL/TENANT 作用域查询受影响用户，再调用 `AuthVersionOutboxProducer.recordUserChanges(..., "ROLE_PERMISSION", "role:" + roleId)`。
4. 因而角色权限关系变更和 DB auth_version + Outbox 写入已具备同一 RoleService 响应式事务边界的源码接线；不应再把它列为“缺少 Outbox 接线”。
5. AdminServiceImpl 随后执行的 `concatMap(sessionRevoker::revokeAll)` 是额外的 BFF Session 撤销动作，位于 RoleService 方法完成之后；它不是 JWT Outbox 本身，也不应与 Outbox 混为一谈。其失败语义（授权已提交但 BFF Session 撤销失败）需要独立定义、重试与告警，不可通过删除这一步来掩盖。

### 当前真正剩余的验收缺口
- **源码已接线，运行未验收**：尚未用 PostgreSQL 故障注入证明权限关系写入、auth_version 递增、Outbox 插入同成同败。
- **Worker/Gateway 未验收**：尚未证明 Outbox 投影 Redis 后旧 JWT 被 Gateway 拒绝；Redis 成功但 PostgreSQL ACK 失败时重领幂等恢复也未在本轮运行。
- **BFF Session 撤销补偿未验收**：若 `revokeAll` 在 RoleService 事务提交后失败，需要确认可重试/可观测，不得误报整个授权变更回滚。
- **数据边界未验收**：GLOBAL 角色成员跨租户、TENANT 角色成员仅当前租户；需验证成员集合查询和 tenant_id 写入语义。

### 验收去重
不重复新增普通 Outbox producer 单元测试或 RoleService mock 测试。只新增/执行真实 PostgreSQL 授权事务 + Outbox 原子性，以及 Redis Worker + Gateway 旧 JWT 拒绝的跨层验证；已有单层覆盖引用历史即可。

本轮为 GitHub 源码静态读取；没有执行 Maven、PostgreSQL、Redis、Worker、Gateway 或 E2E。状态保持 NOT_RUN/NOT_VERIFIED，不标 PASS。


## 2026-12-10：统一资源树 API 当前实现边界复核（Backend main）

本轮重新读取：
- Backend main HEAD：`608899c194e80187daccdfd7dbf3546e803937c5`
- `AuthorizationResourceTreeService.java` blob：`4f03f4a854a8114b3214a7f87bc38d35e00d95e3`
- `AuthorizationResourceTree.java` blob：`4b3646b164741311628f05746a8f7b7843c8a541`

确认现有 `AuthorizationResourceTreeService.load(roleId)` 已将当前租户菜单、权限目录、角色 permission codes、机构授权和角色范围配置聚合为单次角色授权读取。Admin #386 应复用既有 `GET /system/authorization/resource-tree/{roleId}`，不另造重复读取 API。

但不能将其描述为“菜单级数据权限已完成”：
- `dataScope`、`bizScope`、`fieldPermissions`、`officeCodes` 作用域仍为 ROLE；
- `menuDataPolicy` 为 `MENU_CONFIGURATION_ONLY_NOT_ENFORCED`；
- `userDataScope` 未包含在该树中；
- catalog 虽汇总 menu policy summaries，但没有建立虚构的菜单级 dataScope 关系。
因此当前是管理端只读资源聚合，不是已完成的 ABAC PDP/PEP 或菜单级行权限。

Admin #386 下一批准确工作：
1. 复用角色树 GET 与既有缓存；
2. 管理员全量目录与角色授权快照分 scope 使用，不能混为一个授权视图；
3. 修复 MenuPage 重复拉取菜单数据，兼容尚未映射到菜单节点的权限目录 CRUD；
4. 定义菜单级数据策略注册表、角色绑定模型及真实领域 PEP 执行边界；
5. 不删除旧 permission 表、不改变旧鉴权行为、不把机构授权硬塞为菜单子节点。

本轮仅静态源码读取；未运行 PostgreSQL、API、前端构建或 Playwright。

## 2026-12-10：Admin MenuPage 读取状态再次纠偏（Admin main）

本轮按 Admin main HEAD `b48bb799e09e4ba4f8a2633bb5197e1ea0057d77` 复核：
- `src/pages/admin/MenuPage.tsx` blob `0669aa68732ef1a0aae965286f24a7d60d1af19f`
- `src/api/admin.ts` blob `e31f1e3689f84690596a8c826c1eae66aa153ff9`
- `src/pages/admin/menuResourceCatalog.mjs` blob `a4e2e43fd862e0b86d49acbe4ea75cec7c19d6fb`

更正本文件前文“修复 MenuPage 重复拉取菜单数据”的待办：**当前 MenuManagement 已只调用 `fetchAuthorizationResourceCatalog()` 一次**，并从同一响应读取 menus 与 menuDataPolicySummaries；根节点分页和完整子树由 `filterAndPageMenuRoots` 处理。不得继续把旧版 `fetchAllMenusPage + fetchAllMenus` 双请求列为当前缺陷。

仍未完成：
1. MenuPage 根组件仍用 Tabs 分开菜单管理与 PermissionPage；独立权限目录 CRUD 尚未迁移。
2. 未映射权限仍需要兼容；不能删除旧 permission 入口或历史授权数据。
3. RolePage 角色授权读取复用 `fetchRoleAuthorizationTree(roleId)` 并缓存/合并并发请求；但菜单、权限码、机构授权写入仍是多个独立命令。
4. DATA_SCOPE 资源节点、revision + 原子授权写入、领域 PEP 执行、当前用户有效授权快照仍是不同后续工作。

Admin main Push Run #2982 / `48383335470`：Typecheck/build、Admin page standard unit tests、Changed admin page standard 三项 SUCCESS；两组认证 E2E FAILED。具体证据见 `changes/parallel/2026-12-09-admin-e2e-failure-isolation.md` 的 2026-12-10 记录。

## 2026-12-12 主干增量：撤权 Worker / BFF Session 的部署开关与菜单策略边界

Backend 精确主干：`cc8cfa7fcbc46610bd57bce72bc29e483cc974`。本节只记录本轮重新读取的源码，不替代 PostgreSQL/Redis/Gateway 运行验收。

### 1. AuthVersion Outbox Worker 的启用条件

- `onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionOutboxWorker.java` blob `9e5cd02d1648f1d3984b3654ac0588a2f7190309`。
- Worker 使用 `@ConditionalOnProperty(prefix="onevue.auth.version.outbox.worker", name="enabled", havingValue="true")`，即默认不注册，必须显式启用。
- Worker 构造参数读取 `onevue.auth.bff.enabled`，并通过 `ObjectProvider<AuthSessionStore>` 延迟获取 Session Store。
- 类注释描述：Redis authVersion 投影与 BFF 全会话撤销均成功后才确认 PostgreSQL 事件；任一步失败进入租约重试/死信流程。
- 该注释与实现意图不是部署事实。当前环境是否开启 Worker、BFF、Redis连接以及事件是否成功消费，仍需读取实际配置并运行验证。

### 2. Redis BFF Session Store 的启用条件

- `onevue-auth/src/main/java/com/onevue/auth/session/RedisAuthSessionStore.java` blob `9004e30efbe4b8a19a6dfc7fc9915fc1a62a472f`。
- Store 使用 `@ConditionalOnProperty(name="onevue.auth.bff.enabled", havingValue="true")`，默认不注册。
- 当前实现仍通过 session key、pending key、user session index 管理会话；不能把它等同于已具备用户级 generation fencing。
- 已有 RedisAuthSessionStore 单测与 Redis/PostgreSQL IT 源码不等于 exact-main 测试已运行成功。

### 3. 三处 SecurityConfig 的职责边界

本轮读取以下文件：
- `onevue-auth/src/main/java/com/onevue/auth/config/SecurityConfig.java` blob `858af50431a1c177ad2b6660c5346d4f1a79a4ed`：Auth 服务公开认证/OAuth端点、内部端点由控制器额外校验，其他请求 denyAll。
- `onevue-gateway/src/main/java/com/onevue/gateway/config/SecurityConfig.java` blob `a1b4955e339f6b66c04e7c1944621eca1e35207c`：Gateway JWT资源服务器入口，需与 AuthVersionFilter 顺序和异常处理联合审查。
- `onevue-system/src/main/java/com/onevue/system/config/SecurityConfig.java` blob `78020cb6a0efe7e5043655f2482757b6b2f93d9b`：System 服务认证链启用 reactive method security；仅看此类不能证明每个 Controller/Service 都有正确权限注解。
- 不能仅凭任一 SecurityConfig 推断全系统权限覆盖完整；仍需方法注解、权限检查调用点、Gateway filter 顺序和真实API攻击测试矩阵。

### 4. 菜单数据策略仍是配置管理，不是业务 PEP

- `onevue-system/src/main/java/com/onevue/system/service/MenuDataPolicyService.java` blob `7884d2259cb3143939709b6188c84ac16e22e508`。
- 类注释明确：当前只管理策略配置，不把配置注入业务查询，也不开放启用开关。
- `summaries` 只供 `AuthorizationResourceTreeService.loadCatalog` 使用，返回轻量摘要，不返回策略正文。
- 因此即使菜单策略 CRUD、摘要和Schema registry存在，也不能声称详情/列表/导出/统计/批量/下载已执行行级或字段级 PEP。

### 5. 精确待验收项（本轮不重复创建单层 mock 测试）

1. 从部署配置/Secret 管理读取 Worker 与 BFF 两个开关的各环境真实值；配置未提供时标 `NOT_VERIFIED`。
2. 在 PostgreSQL + Redis 集成环境验证 Worker 领取、投影、BFF revoke、ACK 的完整成功路径，以及投影成功/ACK失败、Session revoke失败、租约过期、死信恢复。
3. 在 Gateway 真实请求验证 authVersion 提升后旧 JWT 被拒绝；Redis故障按既定fail-closed行为返回，不回退放行。
4. 对 Cookie Session 的并发 create/refresh/revoke 做 generation fencing 设计评审；未批准前不删除同步 revoke，也不改变撤权边界。
5. 菜单数据策略维持 `MENU_CONFIGURATION_ONLY_NOT_ENFORCED`，Phase 0 未通过前不接生产 PEP/PDP。

### 本轮状态

- 静态源码复核：完成（仅上述六个文件/职责边界）。
- Maven/JUnit：`NOT_RUN`。
- PostgreSQL/Redis：`NOT_RUN`。
- Gateway/HTTP/E2E：`NOT_RUN`。
- Worker/BFF各环境部署开关：`NOT_VERIFIED`。
- Phase 0：`OPEN`；不切生产 PDP/PEP，不改授权语义，不删历史表。
## 2026-12-12：authVersion Outbox / Gateway / BFF 撤权链最新主干复核

本节以 Backend `main` 精确 HEAD `cc8cfa7fcbc46610bd57bce72bc29e483cc974` 为准，覆盖此前 2026-12-08 的旧判断；历史段落保留用于追溯，不再作为当前状态依据。

### 关键源码证据（路径 + blob SHA）

| 层次 | 源码 | Blob SHA | 当前静态确认 |
| --- | --- | --- | --- |
| 事件生产 | `onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/AuthVersionOutboxProducer.java` | `26a3c87c4d3db0090d472eba979ad958bafc563c` | DB auth_version 递增并插入持久化 Outbox 事件 |
| Worker | `onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionOutboxWorker.java` | `9e5cd02d1648f1d3984b3654ac0588a2f7190309` | 认领批次、租约续期/心跳、Redis 投影与会话撤销成功后 ACK；失败重试/死信 |
| Redis 投影 | `onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionProjectionStore.java` | `0a42ecce55f43c5392222f6641637f808abee4c7` | 使用单调 advance，拒绝非法 userId/authVersion，投影结果为空时失败 |
| Gateway 校验 | `onevue-gateway/src/main/java/com/onevue/gateway/filter/AuthVersionFilter.java` | `f87061b4f0855650e3e42a9ed6105c17d353f9f8` | 普通 API JWT 缺 userId/authVersion 不放行；Redis key 缺失不放行；Redis 故障映射错误，不静默放行 |
| BFF 会话撤销客户端 | `onevue-system/src/main/java/com/onevue/system/admin/client/AuthSessionRevoker.java` | `8d52255a0a2a8484533998639e0f67183b5f238c` | 通过内部接口撤销指定用户会话 |
| 管理服务 | `onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java` | `92200a29f87f0eb677bd4229a857afce9839545f` | 用户角色分配、数据范围更新及若干用户状态路径已有 Outbox producer 接线；角色权限更新仍附加同步会话撤销 |

### 当前调用链与纠偏

1. 用户角色分配路径（AdminServiceImpl）在替换角色关系后调用 `recordUserChanges(..., "USER_ROLE_ASSIGNMENT", ...)`。
2. 用户数据范围变更路径在事务内替换范围关系后调用 `recordUserChanges(..., "USER_DATA_SCOPE", ...)`。
3. Outbox Worker 先认领并续租事件，再推进 Redis authVersion；按配置执行 BFF 会话撤销；上述副作用成功后才 ACK PostgreSQL 事件。失败进入 retry，达到上限进入 dead-letter。
4. Gateway 对普通 API JWT 强制要求 userId/authVersion，并将 Redis 缺键视为校验失败；Redis 故障不是静默放行。
5. 因此不能继续沿用“角色分配/数据范围变更完全没有 Outbox 接线”这一旧结论；但静态接线不等于跨层运行验收。
6. authVersion Redis key 仍是 user-global（`onevue:auth:user:auth-version:<userId>`）；跨租户过度撤权语义仍需在 Phase 0 决策，不可未经迁移设计直接改 tenant-scoped。

### 已存在的跨层测试源码（未据此声称本轮执行）

- `onevue-common/onevue-common-database/src/test/java/com/onevue/database/service/impl/RoleServiceAuthVersionOutboxPostgresIT.java`，blob `17f9431320f2394eb615f28cc8eeda3837603815`：真实 PostgreSQL 角色权限关系 + auth_version + Outbox 同事务提交/失败回滚场景。
- `onevue-auth/src/test/java/com/onevue/auth/outbox/AuthVersionOutboxWorkerRedisPostgresIT.java`，blob `f32bf6936f551760ea61c5ec5c839d2cc1d747ad`：真实 PostgreSQL + Redis 投影、会话撤销、ACK 失败后重领幂等恢复场景。
- `onevue-system/src/test/java/com/onevue/system/migration/AuthVersionOutboxPostgresIT.java`：迁移结构集成测试。
- 上述文件存在仅证明测试已编写；必须读取 exact-HEAD Workflow Job 的实际执行结果，才可标记对应 Hosted suite 成功。本次未执行本地 Maven、PostgreSQL、Redis、Gateway/API 或 E2E，Local = NOT_RUN。

### 仍需优先核实的风险与验收边界

- Producer 与业务关系变更的实际事务代理/事务管理器是否在所有调用入口一致；角色权限 PostgreSQL IT 已覆盖部分原子性，但仍需按 exact HEAD 复核执行结果。
- Outbox Worker 的租约竞争、进程崩溃、Redis 成功而 ACK 失败、重试耗尽/DLQ 告警与恢复操作，需要真实 Redis + PostgreSQL 套件结果。
- Gateway 缺失 claim / Redis 缺键 / Redis 故障分支需 WebFlux/Gateway 集成证据；不能仅凭源码断言运行行为已验收。
- BFF Session 撤销与 JWT authVersion 投影是两个不同副作用；需要分别验证开关启停、失败重试与可观测性。
- GLOBAL/TENANT 角色成员集合、user-global 版本粒度和平台管理员切换语义仍需矩阵化验证。
- 不能把上述已有测试重复设计为同层 mock 测试；新增工作应聚焦缺失的 Gateway/API 端到端与真实多租户场景，先核对现有覆盖再补。

本节是精确主干源码静态复核；未执行测试，不能标记 PASS。
## 2026-12-12：角色权限分配接口的额外撤权副作用（待方案批准）

复核基线：Backend `main` SHA `cc8cfa7fcbc46610bd57bce72bc29e483cc974`。

### 源码证据

- `onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`，blob `92200a29f87f0eb677bd4229a857afce9839545f`，约 4057-4065 行：
  - `assignRolePermissions` 先调用 `roleService.findUserIds(...)` 获取成员。
  - 再调用 `roleService.assignPermissions(...)`。
  - 无论角色权限集合是否实际变化，随后都对先前读取的成员列表执行 `concatMap(sessionRevoker::revokeAll)`。
  - 该方法本身未声明 `@Transactional`；不能据此认定成员读取、角色权限写入和远程撤销属于一个原子事务。
- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/impl/RoleServiceImpl.java`，blob `c974291fc029f0f57fdfaa404856a96b2a587fb9`，约 431-486 行：
  - `assignPermissions` 使用主 PostgreSQL `transactionManager`。
  - 权限码集合与已有集合相同则返回 `Mono.empty()`，不重复写关系，也不重复调用 `recordRoleAuthorizationMemberChanges`。
  - 真实变化才写角色授权成员变更 Outbox。
- `onevue-system/src/main/java/com/onevue/system/controller/admin/AdminController.java`，blob `64f74f13f14527947e9ffe655734d3fd3b4a856f`，约 293-315 行：
  - HTTP PUT `/role/{id}/permissions` 由 `AdminController.assignRolePermissions` 调用 AdminService。
  - 注释和 Swagger 已注明 Admin RolePage 的真实调用方。

### 可确认的问题与不可越界推断

1. 可确认：角色权限无变化时，底层 RoleService 不写授权变更 Outbox；但上层 AdminService 仍无条件对已查询成员执行远程 session revoke，存在不必要的重复撤权副作用。
2. 可确认：RoleService 的角色权限写入事务与 AdminService 随后的远程 revoke 不构成同一原子事务；远程 revoke 失败时，接口可能报错，但数据库权限变更可能已经提交。
3. 尚未确认：这是否造成用户可感知的持续登录中断、实际请求失败率或安全窗口；需要运行日志/故障注入与端到端验证，不能静态推断。
4. 不能简单删除同步 revoke：必须先确认 Outbox 对 ROLE_PERMISSION 事件的成员快照、Worker 开关、BFF 启用/关闭、JWT authVersion 校验及旧客户端兼容边界，避免出现撤权延迟或回退到不安全状态。

### 建议修复方案（待批准，不是当前实现）

- 先将角色权限更新结果显式表达为 `UNCHANGED` / `CHANGED`，并由同一 PostgreSQL 事务完成权限关系更新与成员 authVersion Outbox 记录。
- 让上层接口基于明确结果处理副作用；避免通过“先查询成员、再执行写入”形成过期成员快照。
- 评估并明确同步 BFF revoke 与异步 Outbox revoke 的职责边界；若保留同步撤销，必须定义失败响应语义和可恢复性；若移除，必须证明 Outbox Worker 在所有部署模式下持续启用且 JWT 路径有可靠版本投影。
- 补充真实 PostgreSQL + Redis + BFF 场景：无变化提交不产生新事件/不重复 revoke；真实变化所有受影响成员都撤权；Outbox 插入失败整体回滚；Worker 延迟/失败重试；BFF 开关矩阵；成员关系并发变化时不漏撤权。
- 任何运行时行为调整均须先完成影响评估、迁移/回滚策略和验收矩阵，并获得批准。

当前状态：`SOURCE_REVIEWED`；运行影响 `NOT_VERIFIED`；新增测试 `NOT_RUN`；运行时修复 `NOT_STARTED`。
