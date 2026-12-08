# OneVue 授权执行链第二轮核查（2026-12-08）

> 对应总控计划 AUTHZ-ABAC-2026-01，Backend Phase 0。源码基线仍为 Backend main `18c1042f4147dda3125abba8f5db9edc08a4d699`。本轮静态读取，不代表本地构建或数据库验收。

## 1. Security Filter 与授权职责边界

### Gateway
文件：`onevue-gateway/src/main/java/com/onevue/gateway/config/SecurityConfig.java`
- 配置 JWT decoder、issuer/audience validator、bearer converter。
- 除 health/info/prometheus/internal metrics、auth/oauth2/well-known 等白名单外，`anyExchange().authenticated()`。
- /auth/mfa/admin/** 有 gateway route role 限制。
- 未发现此层按业务资源/动作执行统一 ABAC；它主要承担入口认证与粗粒度路由保护。

### Auth
文件：`onevue-auth/src/main/java/com/onevue/auth/config/SecurityConfig.java`
- /auth/**、/oauth2/**、/.well-known/** 公开给 OAuth 流程。
- /internal/session/**、/internal/ai-studio/**、/internal/auth/** permitAll，但注释说明由对应 Controller 校验 internal token/HMAC/IP allowlist/Redis replay protection。
- 其余路径 denyAll。
- 这意味着内部路由的安全边界依赖端点级验证，后续 ABAC 不能替代这些服务间身份认证机制。

### System
文件：`onevue-system/src/main/java/com/onevue/system/config/SecurityConfig.java`
- 启用 `@EnableReactiveMethodSecurity`。
- WebFilterChain 除健康和 metrics 外只要求 authenticated；业务资源/动作权限主要通过 Controller 方法上的 `@PreAuthorize` 执行。
- 已抽样确认 UserController、MenuController、AdminController、OfficeController、AuthorizationResourceCatalogController、MenuDataPolicyController 等大量使用 hasAuthority/hasRole。
- 需继续全量枚举 Controller 和服务方法，确认不存在遗漏的业务入口或仅前端保护路径。

## 2. 当前功能权限执行点

抽样源码证据：
- `UserController.java`：用户列表、编辑、删除、导出、数据权限配置分别使用 system:user:* 权限码及角色约束。
- `MenuController.java`：菜单 CRUD 使用 system:menu:*；当前用户菜单列表只要求 isAuthenticated，由后端按当前用户/租户加载。
- `AdminController.java`：角色管理、角色资源树、权限目录、角色权限码分配、机构分配等使用 system:role:* / system:permission:*。
- `OfficeController.java`：机构查询/编辑/删除使用 system:office:*。
- `AuthorizationResourceCatalogController.java`：目录查询同时要求菜单和权限目录权限；角色资源树查询要求角色/菜单权限。
- `MenuDataPolicyController.java`：策略配置读取/保存要求菜单权限和管理角色，且服务端从 TenantContext 取得租户。

初步结论：现有业务功能授权分散在 Controller 方法注解中，核心权限语义是角色权限码投影到 Spring Security authorities；后续 PEP 应统一这些执行入口，但必须保留兼容的 authority 映射和端点差异。

## 3. 当前用户目录数据授权的真实执行链

本轮确认菜单数据策略并非完全没有业务调用方：`AdminServiceImpl.queryUsers(...)` 用户目录查询已把以下范围合并为一次不可变 `UserQueryScopeSnapshot`，再应用于真实 SQL：

1. 租户：`TenantContext.requireTenantId()`，SQL join `onevue_user_tenant` 限定当前 tenant。
2. 角色字段权限：`RoleRepositoty.findFieldPermissionsByUserId`，对 UserListItem 字段执行脱敏/清空。
3. 角色业务范围：`findBizScopesByUserId`，按公司编码过滤。
4. 角色数据范围：`findDataScopesByUserId` + `findDataDeptCodesByUserId`，解析 SELF/DEPT/COMPANY/CUSTOM/ALL。
5. 用户级范围：`onevue_user_data_scope` 的 OFFICE/COMPANY/USER/ROLE 类型，按 SQL 条件组合。
6. 菜单级策略：`MenuDataPolicyResourceResolver.resolve(USER_DIRECTORY)` → `MenuDataPolicyExecutionSwitch.verify` → `MenuDataPolicyExecutionPlanFactory.createUserDirectoryConstraint` → `MenuDataPolicySqlPredicateFactory.create`，最终作为固定列名、参数绑定的 AND 条件追加到用户目录 SQL。

该路径的菜单策略只在 USER_DIRECTORY 资源中被证实有真实 SQL 消费点；不得推广推断为其他业务域均已执行。

## 4. 已确认的多角色组合语义与迁移风险

### dataScope
`AdminServiceImpl.effectiveScope` 当前按最宽松范围组合：
- ALL > COMPANY > DEPT > CUSTOM > SELF。
- 多角色中只要有 ALL，结果即 ALL；否则选择当前实现优先级最高的范围。
- CUSTOM 使用用户所有角色的 role_dept 机构编码集合。
- 这不是 deny-overrides 的 ABAC 策略组合，而是历史 RBAC 的“最宽授权合并”语义。兼容 Adapter 必须精确复现并单独做业务确认，不能直接把角色 scope 变成一条 AND 策略。

### bizScope
- 平台管理员不限制。
- 普通用户多角色公司范围取并集。
- 若没有角色范围记录，或任一角色 biz_scope 为空/空白，当前实现把结果视为不限制。
- 这是“任一角色未配置即不限制”的宽松语义，迁移时需显式表达为 unrestricted，不可误解释为空集合=拒绝，也不能误收窄已有访问。

### fieldPermissions
- 平台管理员得到通配符 `*`。
- 多角色字段权限取并集。
- 若没有角色字段权限记录，或任一角色 field_permissions 为空，当前实现视为不限制全部字段。
- 有字段白名单时，UserListItem 对 username/nickname/employeeName/officeName/companyName/postName/email/phone/officePhone/status 等执行遮罩或置空。
- 这是当前 UserListItem 投影级字段处理，不能推断为全域字段授权或通用序列化层 PEP。

### user_data_scope
- 查询 SQL 中 OFFICE、COMPANY、USER、ROLE 四种用户级范围各自按 AND 组合；同一类型内部通过 IN/EXISTS 表达允许集合。
- 未配置某一类型不限制该维度；完全没有用户级范围记录时不附加限制。
- 当前只在本次用户目录查询路径得到确认。

### MenuDataPolicy
- 执行开关默认 false；策略记录即使 enabled=true，也会因服务端开关关闭而抛出错误，fail-closed。
- Resolver 仅按服务端资源注册表、可信 TenantContext、唯一菜单映射解析，不接受客户端 tenant/menu 作为可信身份。
- 用户目录查询确实消费了执行计划；目前证据只覆盖用户目录。

## 5. 对 ABAC 设计的直接约束

1. 必须建立历史语义适配层，分别表达角色范围的“最宽授权合并”、bizScope/fieldPermissions 的“空值即不限制”、user_data_scope 的维度 AND 组合，以及菜单策略的额外 AND 限制。
2. 不得把空值统一映射为 DENY 或空集合；也不得将所有旧范围统一映射为 OR/AND。
3. 先为这些语义建立 decision table 和参数化回归测试，再做 RBAC shadow decision。
4. 行级 PEP 不能只做 `authorize=true/false`；必须在真实 Repository/Query 中注入服务端谓词，覆盖 count/list/detail/export/update/delete/batch/background。
5. 现有用户目录路径可作为候选垂直试点，但须先验证列表/分页 count 共用快照、详情/导出等其他路径是否一致，并独立评估其敏感性和复杂度。
6. 功能 PEP 的首个试点也可独立选择；不能因为用户目录已经有部分数据范围代码，就直接把它当作全 ABAC 样板。

## 6. 本轮仍未验证

- 本地 Maven/Gradle 编译、JUnit、PostgreSQL IT、API、Admin UI、E2E：NOT_RUN。
- 真实数据库 flyway_schema_history：NOT_VERIFIED。
- 所有业务 Controller 的权限注解全量清单：NOT_VERIFIED。
- 全部领域查询/导出/后台任务行级范围覆盖：NOT_VERIFIED。
- 角色多重授权、空值宽松语义是否为产品预期：需业务确认和独立安全审查。
