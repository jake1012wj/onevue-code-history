# 二级管理员

- feature_key: `system.second-admin-management`
- menu: 二级管理员
- path: `/system/second-admins`
- component: `system/AdminLevelPage`（memberRole=ADMIN）
- permission: UNKNOWN
- status: IMPLEMENTED (route and menu seed exist)

## 目标
管理具有平台二级管理员级别的成员账号和授权范围。

## 安全约束
不得越权授予 GLOBAL ADMIN；管理员角色变更、停用、MFA 重置和会话撤销必须审计并受 step-up 认证保护。

## 验收
列表/筛选、管理员成员绑定、角色范围、权限边界、租户访问限制、撤销会话和审计。
## 待核实
可分配角色、具体授权字段、API 和平台管理员层级规则。
