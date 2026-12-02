# 租户管理

- feature_key: `system.tenant-management`
- menu: 租户管理
- path: `/system/tenant`
- component: `system/TenantPage` / React `TenantPage`
- permission: `system:tenant:list`
- status: IMPLEMENTED (route/page and menu seed exist)

## 目标
管理租户生命周期、基础资料、状态和租户管理员关系。

## 关键约束
- 租户边界必须由服务端 JWT tenantId / Reactor Context / 数据访问层强制执行。
- 租户管理员不能自行跨租户读取或修改租户。
- 平台 GLOBAL ADMIN 的跨租户操作必须显式授权并审计。

## 验收
租户创建/编辑/停用、租户管理员绑定、租户隔离、停用租户登录、跨租户访问拒绝、角色授权和审计。
## 待核实
租户配额/状态字段、删除/停用语义、API DTO 和租户切换策略。
