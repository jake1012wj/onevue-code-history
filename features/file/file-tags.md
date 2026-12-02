# 标签管理

- feature_key: `file.file-tags`
- menu: 标签管理
- path: `/extension/files/file-tags`
- component: `system/FilePage` (section=tags)
- permission: `system:file:list`
- status: IMPLEMENTED (menu seed and route section exist)

## 目标
管理文件标签及文件与标签的关联关系。

## 验收
标签 CRUD、名称唯一/规范化、批量绑定/解绑、标签筛选、租户隔离和引用保护。
## 待核实
标签作用域、颜色/分类、API 和批量操作。
