# 数据导入导出

- feature_key: `system.data-import-export`
- menu: 数据导入导出
- path: `/system/io-sheets`
- component: `system/IoSheetPage`
- permission: UNKNOWN
- status: IMPLEMENTED (route and menu seed exist)

## 目标
管理受控数据导入/导出任务及其执行结果。

## 安全约束
导入文件类型/大小/编码校验；导出必须按当前用户权限和租户范围过滤；异步任务应有状态、审计和清理策略。

## 验收
模板/字段映射、预览、校验错误、批量导入、导出、失败重试、幂等、防重复提交、数据脱敏和权限隔离。
## 待核实
实际支持格式、字段映射、任务队列、API 和大文件限制。
