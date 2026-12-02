# 数据监控

- feature_key: `system.data-monitor`
- menu: 数据监控
- path: `/system/data-monitor`
- component: `system/DataMonitorPage`
- permission: `system:monitor:data`
- status: IMPLEMENTED (route and menu seed exist)

## 目标
查看已授权数据源的运行指标和数据监控信息。

## 安全约束
监控查询只访问已登记且授权的数据源；不可显示连接凭证或执行任意 SQL。

## 验收
数据源授权过滤、连接状态、指标刷新、超时/断连、分页和租户隔离。
## 待核实
具体指标、轮询周期、告警能力和查询 API。
