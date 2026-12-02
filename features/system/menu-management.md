# 菜单管理

- feature_key: `system.menu-management`
- menu: 菜单管理
- path: `/system/menu`
- component: `system/MenuPage` / React `MenuPage`
- permission: `system:menu:list`（页面操作另有 `system:menu:edit` / `system:menu:delete`）
- status: IMPLEMENTED (route/page and menu seed exist)

## 目标
管理动态菜单树、导航路径、组件映射、权限码、可见状态和排序。

## 页面能力
树形表格、名称/路径搜索、父菜单选择、目录/页面/按钮类型、组件、图标、permission、sort、status、visible、keepAlive、scopeType；新增、编辑、删除、启停、子菜单和按钮权限创建、批量排序保存；分页加载。

## 关键约束
- 菜单管理的数据库树是侧边栏的事实来源，不能只改前端静态路由。
- 菜单权限与按钮/API 权限分开；菜单可见不代表 API 获得授权。
- 删除有子节点的菜单必须拒绝或要求显式迁移；不能产生孤儿节点。
- path/component 必须与 AdminRoute/Page mapping 一致。

## 验收
菜单树、分页搜索、CRUD、启停、排序、父子关系、组件映射、权限过滤、隐藏/停用、租户 scope、删除保护、动态刷新和角色授权。
