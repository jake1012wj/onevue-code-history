# 公司管理

- feature_key: `system.company-management`
- module: `system`
- status: IMPLEMENTED (README-documented; full source reconciliation pending)
- menu_key: UNKNOWN
- route/component: UNKNOWN
- source: `jake1012wj/onevue-admin/README.md`
- source commit SHA: NOT_VERIFIED

## 目标与边界
维护公司树及公司资料；与组织机构、岗位分别建模，不得把三者合并为同一菜单或数据实体。

## 页面能力（已知）
- 公司树 + 列表
- 新增/编辑/删除能力是否全部开放：README 仅明确“公司树 + 列表”，需从页面源码核实

## API
- `GET /system/company/list`：公司列表
- `POST /system/company/save`：新增/编辑公司
- `DELETE /system/company/{code}`：删除公司；存在下级时拒绝

## 权限与数据
管理接口角色：ADMIN / TENANT_OWNER / TENANT_ADMIN。租户隔离依 JWT tenantId 和后端上下文强制执行。

## 验收
树与列表一致性、增改删可用性（按真实 UI 暴露能力）、删除有下级拒绝、租户隔离、异常和空态。

## 待核实
菜单 ID/层级、路由/组件、公司字段、是否支持新增下级、父子约束、分页和权限码。

## Route source reconciliation
- Backend menu path: `/system/company`; component: `system/CompanyPage`; permission: `system:company:list`.
- React route key `companies` maps to `CompanyPage`.
