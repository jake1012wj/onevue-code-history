# 岗位管理

- feature_key: `system.post-management`
- module: `system`
- status: IMPLEMENTED (README-documented; full source reconciliation pending)
- menu_key: UNKNOWN
- route/component: UNKNOWN
- source: `jake1012wj/onevue-admin/README.md`
- source commit SHA: NOT_VERIFIED

## 目标与边界
维护岗位基础资料；岗位不是租户角色，也不等同于用户权限。

## 页面能力（已知）
- 岗位列表
- 新增、编辑、删除

## API
- `GET /system/post/list`：岗位列表
- `POST /system/post/save`：新增/编辑岗位
- `DELETE /system/post/{code}`：删除岗位

## 权限与数据
管理接口角色：ADMIN / TENANT_OWNER / TENANT_ADMIN。租户隔离由后端 JWT tenantId / Reactor Context 实施；实际权限码待核实。

## 验收
列表、分页/筛选（若页面提供）、新增编辑校验、删除约束、用户/员工岗位关联一致性、租户隔离。

## 待核实
菜单 ID/层级、路由/组件、岗位字段、重复编码策略、被引用岗位删除规则、分页/排序和权限码。

## Route source reconciliation
- Backend menu path: `/system/post`; component: `system/PostPage`; permission: `system:post:list`.
- React route key `posts` maps to `PostPage`.
