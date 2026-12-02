# 栏目管理

- feature_key: `cms.category-management`
- menu: 栏目管理
- path: `/content/categories`
- component: `system/CmsPage` (section=categories)
- permission: `system:cms:list`
- status: IMPLEMENTED (menu seed and route section exist)

## 目标
维护 CMS 内容栏目树、排序、状态及站点归属。

## 验收
树形 CRUD、父子约束、排序、栏目类型、文章关联、删除保护、站点/租户隔离。
## 待核实
栏目层级、路由规则、API 和文章迁移约束。
