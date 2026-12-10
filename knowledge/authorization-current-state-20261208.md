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
