# 数据源管理

- feature_key: `system.data-source-management`
- menu: 数据源管理
- path: `/system/datasources`
- component: `system/DataSourcePage`
- permission: `system:datasource:list`
- status: IMPLEMENTED (route and menu seed exist)

## 目标
登记可供数据监控/元数据工具使用的数据源连接配置。

## 安全约束
连接密码/Token 必须加密存储和脱敏展示；连接测试不得在错误信息或日志中泄露凭证；数据源访问需受角色权限约束。

## 验收
数据源 CRUD、连接测试、驱动/地址校验、凭证脱敏、启停、连接超时、租户/平台范围和审计。
## 待核实
支持的数据库类型、凭证加密、连接池配置、API 和权限细分。
