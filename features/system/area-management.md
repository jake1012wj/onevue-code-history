# 行政区划

- feature_key: `system.area-management`
- menu: 行政区划
- path: `/system/area`
- component: `system/AreaPage` / React `AreaPage`
- permission: `system:area:list`
- status: IMPLEMENTED (route/page and menu seed exist)

## 目标
维护国家/省/市/区等行政区划树及编码，为地址选择和业务表单提供统一基础数据。

## 验收
层级树、编码唯一、父子关系、导入/同步、停用、引用兼容、查询性能和国际化。
## 待核实
数据来源、更新时间、层级字段、导入策略和是否允许手工编辑。
