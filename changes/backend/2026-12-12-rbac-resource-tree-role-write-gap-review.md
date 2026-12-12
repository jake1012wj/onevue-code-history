# 2026-12-12 RBAC 统一授权资源树与角色写入差距复核

## 精确基线

- Backend main：`4d0bcc9fc8833088fba60c5083d52a6e62500376`
- Admin main：`0f9468f5f3da3587635652e74b322d53d526ceaf`
- Backend 总体任务：[#1464 统一授权资源树](https://github.com/jake1012wj/onevue-webflux/issues/1464)
- Backend 角色授权聚合任务：[#1466](https://github.com/jake1012wj/onevue-webflux/issues/1466)

## 已完成能力（不要重复开发）

### 管理端菜单资源目录

Admin `src/pages/admin/MenuPage.tsx`：
- `loadMenus()` 单次调用 `fetchAuthorizationResourceCatalog()`。
- 通过 `mapAuthorizationMenuTree(catalog.menus)` 构建菜单树；按钮资源依真实 parentId 作为菜单子节点。
- 同一响应携带 `unmappedPermissions` 与 `menuDataPolicySummaries`。
- 页面末尾的 `PermissionPage` 仅用于历史 unmapped permission 的搜索/分页/治理，不是按钮权限平行管理页；迁移完毕前不可删除历史治理能力。

Backend `AuthorizationResourceCatalogController`：
- GET `/system/authorization/resource-tree`：管理端资源目录。
- `AuthorizationResourceTreeService.loadCatalog()` 聚合当前租户菜单、权限、机构与数据策略摘要。

### 角色授权资源读取

Admin `src/pages/admin/RolePage.tsx`：
- `fetchRoleAuthorizationTree(roleId)` 单次读取角色授权快照。
- 同角色并发请求合并、缓存和失效逻辑已存在。
- 菜单、权限码、机构授权编辑复用同一份快照；不应再做多套角色 GET。

Backend GET `/system/authorization/resource-tree/{roleId}`：
- 返回角色菜单/按钮选择状态、未映射权限、机构选择和角色级数据策略字段。

## 当前真正未完成的工作

1. **角色授权写入仍拆分**：Admin 仍调用 `assignRoleMenus`、`assignRolePermissions`、`assignRoleDepts` 三个 PUT；Backend 没有一个聚合 revisioned PUT 命令。
2. **数据范围层级仍不同**：`AuthorizationResourceTreeService.SCOPE_LEVELS` 明确标注 `dataScope`、`bizScope`、`fieldPermissions`、`officeCodes` 为 ROLE 级。
3. **菜单数据策略仅为配置**：`MenuDataPolicyService` 当前负责租户校验、Schema 校验、配置序列化和 revision 冲突；源码注释明确不将配置注入业务查询、不开放启用开关。
4. **摘要不等于执行**：MenuPage 收到的 `menuDataPolicySummaries` 只有 menuId/schemaKey/revision，不是策略配置，也不代表 Repository 已执行数据过滤。
5. **机构授权保持独立语义**：不要为了 UI 形式将机构授权强行塞成 MENU 子节点。
6. 用户级 `onevue_user_data_scope` 不得误并入角色级授权命令。

## 建议实现顺序

1. 先盘点三个现有写入 Service 的校验、事务管理器、角色锁、审计、authVersion/outbox 行为。
2. 设计统一命令 DTO，至少包含 roleId、expectedRevision、menuIds、permissionCodes、officeCodes；角色级 dataScope/bizScope/fieldPermissions 需明确是更新还是仅保留现有 Role 表单字段，禁止隐式覆盖。
3. 一次完整预校验：租户与角色作用域、受保护角色、菜单有效性、BUTTON 父级、permission code 唯一性、office code 归属、数据范围枚举/字段白名单和 revision。
4. 同一 R2DBC 事务内完成所有关联替换、审计及授权版本/outbox 记录；不能把三个旧 PUT 简单顺序调用后称为原子。
5. 旧 PUT 保留兼容并委托相同领域服务；Admin 改用聚合 PUT 后，验证失败回滚、并发 revision 冲突和旧客户端兼容。
6. 菜单级数据策略执行另设领域 PEP/Repository 接入阶段；在真实业务 SQL/查询被强制过滤前不得宣称数据权限执行完成。

## 验收状态

- 本次为精确 main SHA 的 GitHub 源码静态读取与调用链复核。
- 未修改产品代码；未运行 Maven/JUnit/PostgreSQL/Admin unit/typecheck/build。
- 所有测试状态仍为 `NOT_RUN`。
- Backend PR #1671 已关闭且未合并；不擅自 reopen，也不以新 PR 绕过关闭决定。
- Admin PR #452 仍 Draft；在线最新 Run 需以该 PR 精确 HEAD 查询，排队不等于 PASS。

## Issue 同步

- Backend #1466 已追加本次准确差距与实施门禁。
- Backend #1464 已纠正 MenuPage/RolePage 已有单次 GET 的过期描述。
