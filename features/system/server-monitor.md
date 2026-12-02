# 服务器监控

- feature_key: `system.server-monitor`
- menu: 服务器监控
- path: `/system/server-monitor`
- component: `system/ServerMonitorPage`
- permission: UNKNOWN
- status: IMPLEMENTED (route and menu seed exist)

## 目标
查看服务节点和主机资源运行状态，辅助定位资源瓶颈。

## 验收
节点状态、CPU/内存/磁盘/网络指标、时间窗口、采样缺失、节点离线、权限和刷新。
## 待核实
采集 Agent、指标来源、告警、保留周期和 API。
