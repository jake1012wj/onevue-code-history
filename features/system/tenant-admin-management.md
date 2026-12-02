# 租户管理员

- feature_key: `system.tenant-admin-management`
- menu: 租户管理员
- path: `/system/tenant-admins`
- component: `system/AdminLevelPage`（memberRole=OWNER）
- permission: UNKNOWN
- status: IMPLEMENTED (route and menu seed exist)

## 目标
管理租户 OWNER/管理员成员，绑定其所属租户并限制在租户范围内操作。

## 安全约束
租户管理员不能提升为平台管理员或访问其他租户；授权/停用/重置操作必须审计。

## 验收
租户绑定、成员角色、跨租户拒绝、租户停用、会话撤销、MFA/step-up 和权限审计。
## 待核实
OWNER 与 TENANT_ADMIN 的差异、可分配角色、API 和管理动作。
