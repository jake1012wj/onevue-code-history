# 参数设置

- feature_key: `system.parameter-config`
- menu: 参数设置
- path: `/system/config`
- component: `system/ConfigPage` / React `ConfigPage`
- permission: `system:config:list`
- status: IMPLEMENTED (route/page and menu seed exist)

## 目标
管理受控系统参数，提供运行配置的查询、修改和审计入口。

## 关键约束
密钥/密码/连接串等敏感配置必须脱敏；运行时配置更新需明确生效方式、缓存刷新与回滚。

## 验收
参数查询/编辑、类型与范围校验、敏感字段脱敏、配置变更审计、缓存刷新、并发更新和平台/租户作用域。
## 待核实
参数分组、敏感标记、热更新支持和 API 契约。
