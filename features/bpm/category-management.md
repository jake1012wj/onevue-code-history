# BPM：流程分类管理

- feature_key: `bpm.category-management`
- menu: 流程分类管理
- path: `/workflow/control/categories`
- component: `bpm/CategoryPage` / React `BpmCategoryPage`
- permission: `bpm:category:list`
- status: IMPLEMENTED (menu seed and route exist)

## 目标
维护流程模型/定义使用的分类树。

## 验收
分类 CRUD、层级约束、排序、引用保护、流程模型筛选和租户隔离。
## 待核实
分类字段、是否多租户和删除策略。
