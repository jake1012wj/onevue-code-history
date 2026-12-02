# 审计日志

- feature_key: `system.audit-log`
- menu: 审计日志
- path: `/system/audit`
- component: `system/AuditPage` / React `AuditPage`
- permission: `system:audit:list`
- status: IMPLEMENTED (route/page and menu seed exist)

## 目标
查询关键业务与管理操作的审计事件，支持问题追踪和安全审查。

## 关键约束
审计日志只读、追加式；敏感凭证/密码/完整 token 不得记录。查询必须按租户/授权范围过滤。

## 验收
分页筛选、操作者/资源/动作/时间查询、租户隔离、审计记录不可篡改、敏感字段脱敏和大数据量查询。
## 待核实
事件 schema、保留周期、导出、索引和数据范围。
