# OneVue 授权边界第三轮核查：租户、角色分配与撤权（2026-12-08）

> 基线：Backend main `18c1042f4147dda3125abba8f5db9edc08a4d699`。本轮只静态读取源码，不构成构建、集成或安全验收。

## 1. 当前用户与租户关系模型

### UserRepository
路径：`onevue-common/onevue-common-database/src/main/java/com/onevue/database/repository/UserRepository.java`
- `findByEmailAndTenantId` 通过 `onevue_user_tenant` 关联，且要求 membership.status=1、user.is_deleted=0。
- `findByPhoneAndTenantId` 同样有租户成员关系。
- 同时存在不带 tenantId 的 `findByEmail`、`findByUsername`，必须逐调用方判断是否仅用于全局认证/唯一性，不能在业务查询中误用。
- `bumpAuthVersion(id)` 直接递增 onevue_user.auth_version。

### OnevueUserTenantRepository
路径：`onevue-common/onevue-common-database/src/main/java/com/onevue/database/repository/OnevueUserTenantRepository.java`
- 同时提供 userId + tenantId、用户全部有效租户、租户全部有效成员查询。
- 需要进一步确认用户停用/成员关系变更是否同步撤销当前租户权限缓存和 token。

### TenantContextWebFilter
路径：`onevue-system/src/main/java/com/onevue/system/tenant/TenantContextWebFilter.java`
- JWT 中 tenantId 是默认租户上下文。
- 只有 LoginUser.platformAdmin=true 才允许 X-Tenant-Id 切换；普通用户携带该请求头被拒绝。
- 切换租户时查询目标租户并要求 status=1。
- TenantContext 写入 Reactor Context，包含 tenantId/userId/platformAdmin/memberRole。
- 文件域另有注释说明不得通过 X-Tenant-Id 跨租户切换；需分别验证不同服务是否共享一致的租户过滤语义。

## 2. 角色生命周期与分配边界

### RoleServiceImpl
路径：`onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/impl/RoleServiceImpl.java`
- 新建角色默认 scopeType=TENANT；只允许 GLOBAL/TENANT。
- GLOBAL 和 isProtected 角色仅 platformAdmin 可创建；TENANT 角色要求 tenantId。
- GLOBAL 角色 tenantId=null；TENANT 角色写入当前 tenantId。
- 更新时再次验证全局/受保护角色权限和租户归属。
- 数据范围缺省由 validScope(null/blank) 归一化为 ALL；fieldPermissions 空值归一化为 null。
- 角色菜单分配：先锁定角色行，再验证所有 menuId 唯一、非空、可见且 scope 与角色兼容；验证完才删除旧关联并逐条插入，整个替换使用事务。
- 角色权限码分配：先锁定角色；拒绝空白/重复 code；验证权限码对当前租户和角色 scope 可见；再替换旧关系。
- validateManagedRole 要求角色 status=1、未删除、scope/tenant 匹配；GLOBAL/受保护角色仅平台管理员可管理。

## 3. 授权撤销和缓存一致性：已知线索与未核实点

- OnevueUser 含 authVersion；UserRepository.bumpAuthVersion(id) 可递增。
- Gateway AuthVersionFilter 读取 JWT authVersion/userId，并对 Redis `onevue:auth:user:auth-version:{uid}` 做比较；Redis 缺失时 defaultIfEmpty(false)，即拒绝该携带版本的 token。
- 但过滤器对 JWT 缺失 authVersion 或 userId 的情况返回 true；旧 token 兼容策略和生产签发覆盖率必须核实。
- UserServiceImpl 暴露 bumpAuthVersion，但本轮尚未追踪所有角色权限变更、用户角色关联变更、租户成员禁用/退出是否递增版本、清理角色权限缓存或强制刷新导航快照。
- 尚未发现并验证完整 PDP decision cache；ABAC 不应先引入 decision cache，必须先定义缓存键包含 tenant/user/resource/action/policyRevision/attributeVersion，且撤权有可靠失效。

## 4. Admin API 边界抽样

UserController 当前有：
- 当前用户 profile/security question 等 isAuthenticated 端点。
- 用户列表、分页、导出等 system:user:list/edit 权限码。
- 用户编辑/删除/批量删除/状态变更等角色约束 + system:user:* 权限码。
- 用户角色读取、角色分配、用户数据权限读取和保存等独立权限点。
- 用户数据权限接口文档明确说明它是用户级约束，不等于角色级或菜单级策略。

MenuController 当前有：
- 菜单管理操作使用 system:menu:* 权限码。
- 当前用户菜单端点只要求 isAuthenticated，并按当前 SecurityUtils userId + TenantContext tenantId 获取菜单。
- 菜单新增/删除路径还执行权限码同步/孤儿权限清理。

## 5. 对 ABAC 迁移的硬约束

1. Subject 必须拆分 user identity、tenant membership、role assignments、platform admin capability；不能把 JWT 中一个 role 字符串当成所有授权事实。
2. Resource 必须携带 tenant/scope ownership；GLOBAL/TENANT 资源匹配必须显式建模，不能让 GLOBAL 资源成为跨租户绕过路径。
3. Role/menu/permission assignment 写操作必须在事务中先验证完整目标集合，再替换关联；ABAC policy binding 应继承此原子性要求。
4. 用户/租户/角色权限变更必须有授权版本或事件机制，确保缓存撤权及时；仅有 authVersion 字段并不足以证明每种变更都触发撤权。
5. 旧 JWT 没有 authVersion 的兼容放行属于待审计事项，不能直接照搬到 ABAC PDP cache。
6. 对平台管理员 bypass 必须按资源域、动作和目标租户逐项授权，不能设计一个不受限的通用 ABAC bypass。
7. Auth 服务内部 Token/HMAC/IP allowlist/replay protection 与业务 ABAC 是两道不同边界，必须保留各自职责。

## 6. 尚未验证
- authVersion 签发、Redis 初始化、所有 bumpAuthVersion 调用方、Redis 不可用行为和旧 token 兼容策略：NOT_VERIFIED。
- 所有用户角色/租户成员变更与权限撤销传播：NOT_VERIFIED。
- 文件域、AI Dev、AI Studio 等模块的租户隔离一致性：NOT_VERIFIED。
- 所有 Controller 权限点全量清单：NOT_VERIFIED。
- 本地构建、测试、PostgreSQL、API、E2E、独立安全审查：NOT_RUN。
