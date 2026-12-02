# 缓存监控

- feature_key: `system.cache-monitor`
- menu: 缓存监控
- path: `/system/cache-monitor`
- component: `system/CacheMonitorPage`
- permission: UNKNOWN
- status: IMPLEMENTED (route and menu seed exist)

## 目标
查看缓存实例/命中率/内存等运行信息，定位缓存异常。

## 安全约束
监控页面不得暴露 Redis 密码、连接 URI 或敏感 key/value；清理/flush 等写操作必须独立授权，默认只读。

## 验收
实例状态、命中率、内存、连接数、异常状态、刷新和凭证脱敏。
## 待核实
实际指标、是否支持缓存清理、操作权限和 API。
