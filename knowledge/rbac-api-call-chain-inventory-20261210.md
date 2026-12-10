# RBAC 接口调用链注释追踪（2026-12-10）

## 本轮目标

落实新增接口文档规则：每个后端 Controller 接口方法的 Javadoc 中必须写明真实调用位置，至少追踪到前端 API 包装函数；能够确认时继续追踪到页面/组件/处理函数。没有找到真实调用者时明确写“未检索到/待核实”，禁止推断或伪造调用链。

## 已完成范围

Backend 分支：`fix/user-status-auth-version-outbox-20261210`

| Controller | Mapping 接口数 | 已写调用位置 |
|---|---:|---:|
| `UserController` | 20 | 20 |
| `AdminController` | 39 | 39 |
| `AuthorizationResourceCatalogController` | 2 | 2 |
| `MenuController` | 8 | 8 |
| `MenuDataPolicySummaryController` | 1 | 1 |
| `MenuDataPolicyController` | 2 | 2 |
| **合计** | **72** | **72** |

说明：UserController 有 21 个 public 方法，其中 20 个带 Spring Mapping；另一个 public helper 也保留了调用位置注释，所以文件检查显示 21/21 public 方法均有注释。

## 真实前端调用链样例

### 用户管理

- `POST /system/user/save`：`onevue-admin/src/api/admin.ts#createUser` → `src/pages/admin/UserPage.tsx` 用户保存新建分支。
- `GET /system/user/page`：`fetchUsersPage` → `UserPage.tsx#loadUsers`。
- `PUT /system/user/{id}/status`：`updateUserStatus` → `UserPage.tsx#handleToggleStatus`。
- `POST /system/user/batch-delete`：`deleteUsers` → `UserPage.tsx` 批量删除处理。
- `PUT /system/user/{id}/roles`：`assignUserRoles` → `UserPage.tsx` 用户角色分配保存。
- 当前用户资料：`updateOwnProfile`、`changeOwnPassword`、`updateOwnSecurityQuestion` → `ProfileCenterModal.tsx` 对应保存处理函数。
- 当前用户详情：`onevue-admin/src/api/auth.ts#fetchUserInfo` → `ProfileCenterModal.tsx` 初始化资料。

### 角色与权限目录

- 角色分页/保存/删除：`fetchRolesPage`、`saveRole`、`deleteRole` → `RolePage.tsx`。
- 角色权限分配：`assignRolePermissions` → `RolePage.tsx` 权限保存处理。
- 角色菜单分配：`assignRoleMenus` → `RolePage.tsx` 菜单保存处理。
- 角色机构范围：`assignRoleDepts` → `RolePage.tsx` 机构范围保存处理。
- 角色成员：`fetchRoleUserIds` / `assignRoleUsers` → `RolePage.tsx` 成员分配弹窗。
- 权限目录分页、新增、删除、批量删除：`fetchPermissionsPage`、`savePermission`、`deletePermission`、`batchDeletePermissions` → `PermissionPage.tsx`。

### 统一授权资源与菜单

- `fetchRoleAuthorizationTree` → `RolePage.tsx#loadRoleAuthorizationResources`，读取角色菜单、按钮权限及机构授权快照。
- `fetchAuthorizationResourceCatalog` 对应统一授权资源目录 API 包装；当前页面调用点尚未确认，注释已明确标记待核实。
- `fetchUserMenus` → `AdminLayout.tsx` 侧边栏菜单加载。
- `saveMenu` / `deleteMenu` → `MenuPage.tsx` 菜单维护。

## 明确发现的兼容接口与路径差异

1. `AdminController.authorizationResourceTree` 的路径是 `/system/authorization/roles/{id}/resource-tree`，当前前端 `fetchRoleAuthorizationTree` 实际请求 `/system/authorization/resource-tree/{roleId}`，由 `AuthorizationResourceCatalogController.roleResourceTree` 提供。AdminController 的旧路径没有匹配的前端调用证据，已标注待核实，不应误记为当前页面调用。
2. `MenuController` 的全量菜单兼容读取包装仍存在，但当前 `MenuPage` 使用统一授权资源目录；`findAllList` 和分页版本暂未确认页面调用。
3. `/system/audit/list`、`/system/audit/export` 有前端 API 包装，但当前可见的 `AuditPage` 使用独立访问日志 API，不能将访问日志页面误标成系统审计接口调用者。
4. `fetchRoleMenuIds`、`fetchRolePermissionCodes`、`fetchRoleDepts` 等兼容包装存在，当前 RolePage 通过统一授权资源树读取快照，已标注为包装存在、页面调用未核实。
5. `passwordState`、`unlock`、`getByEmail`、用户级数据权限等若未发现页面调用，已明确写明证据边界。

## 代码提交

- UserController 调用位置：`5229002fa1cdc8f1d7108084c3b6420671b16c52`
- AdminController RBAC/权限接口：`40c30f754b091ac3914cb2a7a9a29e4c78df5cd8`
- AuthorizationResourceCatalogController：`cf70513196fc8f8f9325a42ef94c4a424c37f890`
- MenuController：`2f165962e94459dd317a6bb8ea72a91eeb2a2224`
- AdminController 其余系统接口：`2f829408555b609191513d7ac5d93b537a91b82a`
- 最新分支 HEAD：`8971a7df17b5409f13a6b2d06b8017c8f819c931`
- 相对 Backend main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`：ahead 30 / behind 0。

## 验收边界

- GitHub 文件级静态核对：完成。
- 前端调用链：基于 Admin main 当前树与源文件核对；未命中的调用方明确标记待核实。
- 编译、单元测试、接口集成测试：NOT_RUN。
- Swagger UI 实际展示与 OpenAPI operationId 唯一性：NOT_RUN。
- 该分支还保留并行迁移冲突文件 `V291__align_auth_version_outbox_event_types.sql`；需与 V294/V295 修复方案统一集成后才能做最终 Flyway 验收。
- 未创建 PR、未合并、未部署。

## 后续强制规则

新接口必须在 Controller 方法 Javadoc 或 Swagger Operation 注解上方写明：
1. 前端 API 文件及导出函数；
2. 实际页面/组件和调用处理函数；
3. 后端内部调用者（如存在）；
4. 未发现调用者时明确标记待核实；
5. 修改/删除接口时同步更新调用链记录。


## 菜单数据策略接口追加追踪

进一步补齐菜单数据策略相关入口：

| Controller | Mapping 接口 | 调用位置 |
|---|---:|---:|
| `MenuDataPolicySummaryController` | 1 | 1 |
| `MenuDataPolicyController` | 2 | 2 |

- `GET /system/menu/data-policy/summaries`：前端存在 `admin.ts#fetchMenuDataPolicySummaries` 包装；当前 MenuPage 从统一授权资源目录响应读取策略摘要，未确认此独立接口的页面调用。
- `GET /system/authorization/menus/{menuId}/data-policy`：未检索到前端 API wrapper 或页面调用。
- `PUT /system/authorization/menus/{menuId}/data-policy`：未检索到前端 API wrapper 或页面调用。
- MenuPage 当前展示摘要，不提供策略详情编辑与保存入口；这属于前端功能闭环待补项，不能误判为已完成策略管理 UI。

新增提交：
- MenuDataPolicySummaryController：`ded9b7a057707512786a78898956de7939b1819c`
- MenuDataPolicyController：`2b58118d83bf17c315bfa639f62e2b4faa02bd4e`


- 后续菜单数据策略接口注释提交：`ded9b7a057707512786a78898956de7939b1819c`、`2b58118d83bf17c315bfa639f62e2b4faa02bd4e`。
- 六个 Controller 的调用位置 Javadoc 缩进规范化提交：`945c8277ec5701d6c7cb5034f555589ae13001be`、`100a98a7791bac01c92f439d02758504dee168ef`、`3158049aa5b40e8d3844b6756c6a4f7d15cb5460`、`263ee7923faab58bee6a5c89ae41307dbed9b896`、`4675f1efa5e2468be92d862712a6a0c43575726e`、`8971a7df17b5409f13a6b2d06b8017c8f819c931`。
