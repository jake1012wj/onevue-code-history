# 数据表管理

- feature_key: `system.database-table-management`
- menu: 数据表管理
- path: `/system/db-tables`
- component: `system/DbTablePage`
- permission: UNKNOWN
- status: IMPLEMENTED (route and menu seed exist)

## 目标
浏览已授权数据源的数据库表/列元数据，为实体管理和代码生成提供基础信息。

## 安全约束
只读元数据查询；不允许通过浏览页面直接执行任意 SQL 或跨租户访问未授权数据源。

## 验收
数据源选择、schema/table 列表、列信息、分页搜索、刷新、连接失败、权限和租户隔离。
## 待核实
元数据同步、缓存、API、是否支持 DDL 和 SQL 执行（默认不推断）。
