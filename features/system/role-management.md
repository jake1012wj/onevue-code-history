# 角色管理

- feature_key: `system.role-management`
- menu: 角色管理
- path: `/system/role`
- component: `system/RolePage` / React `RolePage`
- permission: `system:role:list`
- status: IMPLEMENTED (route/page and menu seed exist)

## 目标
管理平台/租户角色及其菜单权限、操作权限和数据范围。

## 功能边界
平台 GLOBAL ADMIN、租户 OWNER/ADMIN、普通成员角色具有不同作用域；不可仅凭角色名称推断跨租户权限。

## 验收
角色 CRUD、系统内置角色保护、角色菜单授权、按钮/接口权限授权、数据范围、租户隔离、角色删除约束、权限缓存刷新和审计。
## 待核实
完整表单字段、角色类型矩阵、API DTO 和当前授权页面操作。
