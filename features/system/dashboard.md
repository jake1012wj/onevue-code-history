# 系统仪表盘

- feature_key: `system.dashboard`
- module: `system`
- status: IMPLEMENTED (README-documented; source route/component not yet reconciled)
- menu_key: UNKNOWN
- route/component: UNKNOWN
- source: `jake1012wj/onevue-admin/README.md`（正式 React 管理端功能说明）
- source commit SHA: NOT_VERIFIED

## 目标与边界
展示当前租户的运营概览，不承担用户/机构/公司/岗位数据维护。

## 页面能力（已知）
- 用户、机构、公司、岗位统计
- 流量趋势、转化率、访问来源、成交占比
- README 另列员工数量作为后端 dashboard summary 聚合项；具体图表字段与口径待核实

## API
- `GET /system/dashboard/summary`：用户/机构/公司/岗位/员工数量
- 统计图表对应的其他 API：UNKNOWN，需从前端 API 调用和后端 Controller 核实

## 权限与数据
- 管理接口文档使用 `hasAnyRole('ADMIN','TENANT_OWNER','TENANT_ADMIN')`
- 业务数据按 JWT `tenant_id` 隔离；平台管理员跨租户能力需显式授权并核验
- 实际菜单权限码/API 权限码：UNKNOWN

## 验收
- 页面加载、空数据、统计口径、租户隔离、异常与图表渲染需要独立覆盖
- suite_key 与当前精确 SHA：待从验收证据索引关联
- 本文不是当前 HEAD 验收 PASS 证明

## 待核实
菜单 ID/层级、路由、组件、统计 API 完整列表、指标计算口径、时间范围筛选、图表交互。

## Route source reconciliation
- React route key: `dashboard`; component: `Dashboard`.
- Database menu path and menu permission still need runtime/source verification.
