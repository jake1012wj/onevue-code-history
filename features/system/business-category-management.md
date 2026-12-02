# 业务分类管理

- feature_key: `system.business-category-management`
- menu: 业务分类管理
- path: `/system/biz-categories`
- component: `system/BizCategoryPage`
- permission: `system:biz:category`
- status: IMPLEMENTED (route and menu seed exist)

## 目标
维护系统业务分类字典，供业务模块共享。

## 验收
分类 CRUD、唯一编码、层级/排序、启停、引用保护、缓存刷新和权限范围。
## 待核实
分类字段、层级深度、API 和被引用时的删除策略。
