# 权限管理

- feature_key: `system.permission-management`
- menu: 权限管理
- path: `/system/permission`
- component: `system/PermissionPage` / React `PermissionPage`
- permission: `system:permission:list`
- status: IMPLEMENTED (route/page and menu seed exist)

## 目标
维护权限资源目录与权限码，供菜单、按钮、API 和角色授权使用。

## 功能边界
权限资源定义与角色授权分离；权限码必须稳定、唯一、可追溯。不能把隐藏菜单等同于删除权限。

## 验收
权限目录查询、创建/编辑（若允许）、唯一性、权限码引用、角色授权联动、删除被引用保护、租户/平台范围和缓存刷新。
## 待核实
页面 CRUD 范围、权限资源分类、API 与权限码映射、数据表字段。
