# 修改记录留痕

- feature_key: `system.change-log`
- menu: 修改记录留痕
- path: `/system/change-logs`
- component: `system/ChangeLogPage`
- permission: `system:change:log`
- status: IMPLEMENTED (route and menu seed exist)

## 目标
查询重要业务实体的字段变更记录，支持前后值对比和追溯。

## 约束
记录应追加写入；敏感字段脱敏；修改者、租户、实体标识和时间准确关联。

## 验收
按实体/操作者/时间查询、字段 diff、分页、脱敏、不可篡改、租户隔离和审计。
## 待核实
采集范围、字段白名单、保留周期、API 和导出。
