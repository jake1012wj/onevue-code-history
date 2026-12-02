# 字典管理

- feature_key: `system.dictionary-management`
- menu: 字典管理
- path: `/system/dict`
- component: `system/DictPage` / React `DictPage`
- permission: `system:dict:list`
- status: IMPLEMENTED (route/page and menu seed exist)

## 目标
维护系统/租户字典类型及字典项，为表单选项和状态展示提供统一数据来源。

## 验收
字典类型/项 CRUD、唯一编码、排序、启停、引用一致性、缓存刷新、国际化和租户隔离。
## 待核实
类型/项数据模型、导入导出、缓存策略、API 和页面字段。
