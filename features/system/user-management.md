# 用户管理

- feature_key: `system.user-management`
- module: `system`
- status: IMPLEMENTED (README-documented; full source reconciliation pending)
- menu_key: UNKNOWN
- route/component: UNKNOWN
- source: `jake1012wj/onevue-admin/README.md`
- source commit SHA: NOT_VERIFIED

## 目标与边界
管理当前租户内的用户账号与员工档案；用户角色维护受平台/租户角色边界约束。

## 页面能力（已知）
- 字段：账号、昵称、租户角色（OWNER/ADMIN/MEMBER）、员工、机构、公司、状态、联系方式
- 新增、编辑、删除、分配角色、重置密码
- 查询支持 officeCode、username、nickname、status
- 管理端通用列表具备分页、筛选；导出 CSV；导入暂未开放

## API（README 已记录）
- `GET /system/user/list`：用户 + 员工/机构/公司/岗位聚合列表
- `POST /system/user/save`：新增用户并建立员工档案
- `PUT /system/user/{id}`：编辑用户/员工档案
- `DELETE /system/user/{id}`：删除用户（级联角色，删除员工档案）
- `POST /system/user/{id}/reset-password`：重置密码（BCrypt）
- `GET /system/role/list`：角色列表
- `GET /system/user/{id}/roles`：当前用户角色 ID
- `PUT /system/user/{id}/roles`：覆盖用户角色

## 权限与数据
- 管理接口：`hasAnyRole('ADMIN','TENANT_OWNER','TENANT_ADMIN')`
- 普通租户用户不得通过 `X-Tenant-Id` 跨租户访问；平台管理员跨租户操作需显式携带并经过后端授权
- 用户删除的级联边界、角色保护规则、员工关联约束需以服务实现和 IT 为准

## 验收
分页/筛选/CRUD/角色覆盖/密码重置/员工档案一致性/租户隔离/受保护角色/删除级联/异常提示；关联 suite_key 与精确 SHA 待补。

## 待核实
菜单 ID/层级、路由/组件、API DTO 字段和响应 envelope、排序参数、前端表单规则、CSV 导出字段、数据范围规则及审计行为。

## Route source reconciliation
- Backend menu path: `/system/user`; component: `system/UserList`; permission: `system:user:list`.
- React route key `users` maps to `UserPage`.
- Source: Backend `doc/sql/onevue-menu-system-pages.sql`; React main `d977bf2677a0001c0ceed829c1afa9d32caebda9`.
