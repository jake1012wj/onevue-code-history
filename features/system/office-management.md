# 机构管理

- feature_key: `system.office-management`
- module: `system`
- status: IMPLEMENTED (README-documented; full source reconciliation pending)
- menu_key: UNKNOWN
- route/component: UNKNOWN
- source: `jake1012wj/onevue-admin/README.md`
- source commit SHA: NOT_VERIFIED

## 目标与边界
维护租户组织机构树及机构基础资料；不等同于公司或岗位管理。

## 页面能力（已知）
- 机构树 + 列表
- 新增、编辑、删除、新增下级

## API
- `GET /system/office/list`：机构列表
- `POST /system/office/save`：新增/编辑机构（按 officeCode upsert）
- `DELETE /system/office/{code}`：删除机构；存在下级时拒绝

## 权限与数据
管理接口角色：ADMIN / TENANT_OWNER / TENANT_ADMIN。租户隔离依 JWT tenantId 和后端 Reactor Context/SQL 约束；菜单/API 权限码待核实。

## 验收
树层级、列表同步、新增下级、officeCode upsert、删除有下级拒绝、租户隔离、空态/异常/分页筛选。

## 待核实
菜单层级/ID、路由/组件、字段 DTO、树排序、父子循环校验、关联员工删除约束、分页及 API 权限码。

## Route source reconciliation
- Backend menu path: `/system/office`; component: `system/OfficePage`; permission: `system:office:list`.
- React route key `offices` maps to `OfficePage`.
