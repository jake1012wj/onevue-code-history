# Backend main RBAC 只读聚合 API 静态审查记录

> 审查日期：2026-12-07
> 仓库：`jake1012wj/onevue-webflux`
> 审查分支：`main`
> 精确基线：`d2086b17a552d52fdfa2cd21ee906ccdd8945bf7`
> 范围：RBAC 统一授权资源树 GET 第一阶段
> 类型：GitHub 源码静态读取；不是本地构建或运行时验收

## 1. 读取文件与 Blob SHA

| 文件 | Blob SHA |
|---|---|
| `onevue-system/src/main/java/com/onevue/system/admin/dto/AuthorizationResourceTree.java` | `3fcabfa8c10c396f2320e9c2674359cacd26d1f5` |
| `onevue-system/src/main/java/com/onevue/system/admin/service/AuthorizationResourceTreeService.java` | `89d27d60d958de880fe221b1b9286f38016bcc3b` |
| `onevue-system/src/main/java/com/onevue/system/admin/controller/AdminController.java` | `679cd93285b2d80dc1af5b4c7ab0429aaf01fc0f` |

## 2. 已确认问题

### RBAC-API-DTO-001：公共响应直接暴露持久化实体

`AuthorizationResourceTree` record 直接包含：
- `OnevueRole role`
- `List<OnevueMenu> menus`
- `List<OnevuePermission> permissions`
- `List<OnevueOffice> offices`

风险：数据库实体字段的增加、关联关系、敏感内部字段和序列化行为可能无意成为 API 契约；调用方也会与持久化模型耦合。

建议修复：
1. 新建显式响应 DTO，例如 `AuthorizationRoleItem`、`AuthorizationMenuNode`、`AuthorizationPermissionItem`、`AuthorizationOfficeNode`。
2. 逐字段白名单映射；不以 Bean 全字段自动复制作为安全边界。
3. 对字段范围、租户标识、内部审计字段和关联属性做负向序列化测试。
4. 保持现有 API 路径和授权语义；先做兼容响应字段评估，不顺带重构实体或认证链路。

状态：静态源码已确认；修复未实施；测试 NOT_RUN。

### RBAC-API-LOAD-002：聚合服务使用 listRoles() 全量列表再过滤角色

当前 `AuthorizationResourceTreeService.load()`：
- 先调用 `adminService.getRoleMenuIds(roleId)`；
- 再调用 `adminService.listRoles()`，在内存中按 roleId 过滤并取第一个；
- 随后聚合菜单、权限码、机构范围和机构树。

风险：角色目录变大时可能产生全量读取和额外内存开销；角色可管理性与租户过滤是否在 listRoles() 完整落实，需要对照实现和 PostgreSQL 测试确认。不能仅凭方法名认定越权，也不能在没有验证前宣称安全。

建议修复：
1. 复用既有租户/平台管理员上下文，增加按 roleId 查询且显式执行可管理性校验的服务方法。
2. 不在 Controller 绕过 AdminService/RoleService 直接查询 Repository。
3. 对租户 A 读取租户 B roleId、平台管理员分支、普通租户管理员角色范围做真实 PostgreSQL 集成测试。
4. 保留无效角色在目录查询前失败的行为。

状态：全量列表调用已静态确认；是否造成跨租户访问尚未证明；修复未实施；测试 NOT_RUN。

### RBAC-API-TREE-003：当前返回的是多组平级集合，不是完整的统一树

当前响应字段分别返回 menus、permissions、selectedMenuIds、selectedPermissionCodes、selectedOfficeCodes、offices 和 scopeLevels。scopeLevels 仅描述作用域，不包含服务端策略注册表、参数 schema 或可执行节点结构。

影响：
- 尚未形成 DIR/MENU/BUTTON 的树节点合同；
- BUTTON 与父 MENU 的唯一归属尚未在该 DTO 中表达；
- 当前没有持久化 menuId -> dataScope 绑定，不能伪造菜单级数据权限；
- TENANT ownerless visibility 和 USER userDataScope 继续保持独立，不得混入 ROLE grant。

建议修复：先定义版本化 resourceKey、nodeType、parentResourceKey、策略注册 schema 和授权快照 revision；只表达真实存在的数据关系。

状态：响应结构静态确认；完整树和策略节点尚未实现。

### RBAC-API-SEC-004：需要补充 Controller 安全与接口合同测试

Controller 路由为 `GET /system/authorization/roles/{id}/resource-tree`，使用 `@PreAuthorize("hasAuthority('system:role:list')")`。服务层还需验证角色可管理性、租户边界和错误响应合同。

必须覆盖：
- 无 `system:role:list` 权限拒绝；
- 有接口权限但不能管理目标角色时拒绝；
- 跨租户 roleId 不泄漏数据；
- 角色不存在/非法 ID；
- DTO 不输出未列入白名单的实体字段；
- 菜单、权限、机构目录租户边界；
- 单次 GET 的调用/响应合同。

状态：本轮未执行 Controller HTTP 测试；NOT_RUN。

## 3. CI 状态（2026-12-07 复核）

- Backend main SHA：`d2086b17a552d52fdfa2cd21ee906ccdd8945bf7`。
- Push workflow Run #9030 / ID `47780600342`。
- Jobs：Alert adapter security smoke（`146498837571`）、PostgreSQL integration tests（`146498838061`）、Unit tests（`146498838495`）。
- 最近一次查询三个 Job 均为 queued；无完成结论、无测试数、无日志。
- 本地 Maven、Local Runner、Controller HTTP、真实 PostgreSQL 租户隔离：NOT_RUN。
- 不得将 queued/pending 记录为 PASS。

## 4. 实施顺序与影响控制

1. 先新增显式 DTO 和字段白名单测试；不改 API path、不改认证登录链路、不改 TenantContext/RBAC evaluator。
2. 再增加按 roleId 查询的安全服务方法，复用既有租户/角色可管理性检查；先测试后替换全量 listRoles()。
3. 独立定义完整树 schema 和策略 registry，不假设不存在的 menuId -> dataScope 关系。
4. 统一 PUT 单独设计：全量预校验、revision CAS、R2DBC 单事务、关联表原子替换、提交后 Session revoke。
5. 每个阶段按受影响 suite_key 选择 TARGETED；未改认证核心不重复跑登录认证全量 E2E。
6. 所有代码注释使用中文；本审查仅为静态分析，没有执行产品代码改动或测试。

## 5. 当前结论

- 已完成：基于精确 main SHA 的三个源码文件静态读取；确认 DTO 直接暴露四类数据库实体、角色读取采用 listRoles() 后内存过滤、响应为平级集合。
- 未完成：生产代码修复、Maven 编译、单元测试、Controller HTTP、PostgreSQL 跨租户测试、Local Runner。
- 结论：第一阶段 GET API 已进入 main，但 RBAC 统一资源树目标仍未完成；Admin 不应据此删除旧授权流程或切换统一写入。
