# AI 配置：MCP Server

- feature_key：ai-configuration.mcp-servers
- route：/ai/configuration/mcp-servers
- route key：aiConfigMcpServers
- 页面：AiMcpServersConfigurationPage → AiConfigurationPage(section=mcp-servers)
- permission：ai:config:mcp:read / ai:config:mcp:write
- API：/ai/v1/config/mcp-servers
- 状态：PARTIAL（配置 CRUD 与连接检查存在；Worker 真实执行未开放/未验收）

## 功能范围

配置 MCP Server 的 server key、名称、传输类型、Worker Profile 引用、Secret 引用/版本、超时、启用状态、连接状态和版本。当前传输类型为 WORKER_STDIO、WORKER_HTTP。

## API

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | /ai/v1/config/mcp-servers | 列表 |
| POST | /ai/v1/config/mcp-servers | 创建 |
| PUT | /ai/v1/config/mcp-servers/{serverId} | 更新 |
| POST | /ai/v1/config/mcp-servers/{serverId}/test-connection | 连接检查 |
| GET | /ai/v1/config/mcp-servers/{serverId}/tools | 查看工具 Manifest |
| POST | /ai/v1/config/mcp-servers/{serverId}/tools | 注册工具 Manifest |

## 数据和安全

- 当前服务类位于 onevue-ai-dev 的 McpServerService，数据表为 ai_dev_mcp_server_config；尚未迁入 Config 独立 schema。
- 按当前租户读取和写入；可选绑定项目范围，创建/更新前验证项目属于当前租户。
- Server key、Worker Profile ref、Secret ref 有格式与长度约束；Secret 必须成对提供 ref/version。
- 初始启用状态为 NOT_TESTED；未启用状态为 DISABLED。连接检查状态不等同于 Worker 执行授权。
- 当前页面展示 executionEnabled，不能因连接 AVAILABLE 就自动开放执行。

## 验收

租户/项目隔离、重复 key、并发版本更新、连接不可达、Secret 清除/替换、连接状态过期、Worker 未授权拒绝和审计。真实 Worker STDIO/HTTP 连接验收 NOT_RUN。
