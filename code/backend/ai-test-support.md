# onevue-ai-test-support：AI 集成测试环境支撑

- Maven 模块：onevue-ai-test-support
- Backend main：964229da7c01119952fe0f4b7b44790997cbb01d
- 代表文件：IntegrationTestEnvironment.java blob 98dc49b28ae27c3a7d3a7dbaad7c48dcf4713bd3
- 状态：SOURCE_RECONCILED（测试辅助模块入口已核对）

## 功能范围

- 读取必需环境变量，缺失或空白时 fail closed，错误消息不泄露变量值。
- 解析 PostgreSQL JDBC URL，要求显式 host/port/database，拒绝 URL 内嵌账号密码。
- 校验测试数据库名称必须匹配 onevue_it 或 onevue_it_*，避免集成测试误连开发/生产库。
- 使用独立凭证构建 R2DBC ConnectionFactory；测试文件/目录与外部服务连接由测试环境变量控制。

## 依赖边界

- 仅作为 test scope 依赖；生产运行模块不得依赖 ai-test-support。
- 测试环境必须使用独立数据库和凭证，不允许静默回退本机默认数据库。
- 连接字符串、用户名、密码和 Token 不得打印到测试日志。

## 验收

缺失变量、非法 URL、内嵌凭证、缺少端口、非法端口、非 onevue_it 数据库、IPv6 host、URL query、R2DBC 工厂和敏感信息脱敏。当前 Maven/集成测试 NOT_RUN。
