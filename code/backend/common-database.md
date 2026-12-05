# onevue-common-database：共享数据库访问基础

- Maven 模块：onevue-common/onevue-common-database
- Backend main：964229da7c01119952fe0f4b7b44790997cbb01d
- 代表文件：R2dbcMultiDataSourceConfig.java blob 838f5b2cc7ad1bd0d9c3e3248fa7a4ace19c367a
- 状态：SOURCE_RECONCILED；历史共享实体/Repository 与多数据源基础均存在，跨域收敛仍需治理

## 功能范围

- R2DBC master/slave ConnectionFactory 构建与 RoutingConnectionFactory。
- R2dbcProperties、R2dbcConnectionFactoryBuilder、DsContext 和读写路由。
- PostgreSQL JSON/JSONB 与 Jackson JsonNode 读写转换器。
- R2dbcEntityTemplate、MappingR2dbcConverter、ReactiveTransactionManager 等基础 Bean。
- 数据源健康生命周期/状态。
- 历史平台实体、TenantEntity/BaseEntity、Repository 和 Service（用户、租户、菜单、角色、权限、字典、组织、员工、消息、Prompt 等）。

## 关键风险与边界

- 当前 R2dbcMultiDataSourceConfig 使用宽泛 repository 扫描包 com.onevue.**.repository；需核对各服务实际组件扫描和 EntityOperations 绑定，防止跨域 Repository 被误注册。
- common-database 中存在多业务域历史 Entity/Repository，不代表新 AI 配置域可以复用这些 Repository；AI Config 必须使用独立 schema、ConnectionFactory、Flyway history 和最小权限账号。
- 多数据源路由上下文不能代替业务级租户条件；每个租户查询必须明确注入 tenant_id。
- Master/Slave 路由、事务管理和连接池配置需要按服务启动配置验证，不能仅凭 Bean 存在标记通过。

## 验收

多数据源绑定、事务读写一致性、读写路由、JSONB、租户过滤、Repository 扫描范围、独立 schema/role 和数据源健康检查。当前 Maven/PostgreSQL NOT_RUN。
