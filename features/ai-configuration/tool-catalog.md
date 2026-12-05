# AI 配置：工具清单

- feature_key：ai-configuration.tool-catalog
- route：/ai/configuration/tools
- route key：aiConfigTools
- 页面：AiToolsConfigurationPage → AiConfigurationPage(section=tools)
- permission：菜单读取 ai:config:mcp:read；注册使用 ai:config:mcp:write；Grant 单独使用 ai:config:mcp:grant:read/write
- API：MCP Server 子资源 /ai/v1/config/mcp-servers/{serverId}/tools
- 状态：PARTIAL（Manifest 和 Grant 持久化存在；Worker 端执行未开放/未验收）

## 功能范围

工具清单绑定 MCP Server，记录 tool key、显示名、说明、Manifest 版本、输入/输出 JSON Schema、READ/WRITE 权限等级、副作用等级和启用状态。

Manifest Schema 当前允许有限字段集合，限制 JSON 最大字节数与嵌套深度；不接受任意 schema 扩展。新建记录默认 execution_enabled=false，注册成功不代表可执行。

## API

- GET /ai/v1/config/mcp-servers/{serverId}/tools：列出工具。
- POST /ai/v1/config/mcp-servers/{serverId}/tools：注册工具 Manifest。
- GET /ai/v1/config/mcp-servers/{serverId}/tools/{manifestId}/grants：列出授权。
- POST /ai/v1/config/mcp-servers/{serverId}/tools/{manifestId}/grants：创建授权。
- POST /ai/v1/config/mcp-servers/{serverId}/tools/{manifestId}/grants/{grantId}/revoke：撤销授权。

## 授权边界

- Grant 绑定租户、Server、Manifest、可选 Project、READ/WRITE 范围和操作者。
- 创建 Grant 要求 Manifest 已启用，操作者必须为已认证用户；撤销记录撤销人、时间并递增版本。
- Grant 存在仍不代表 Worker 已启用执行；运行时必须再次校验工具 Manifest 版本、Grant 范围、输入输出 schema、副作用策略与可信 Worker 身份。
- MCP Server、Tool Manifest、Grant 仍属于 AI Dev 代码/数据域的过渡实现，迁出前必须建立中立共享服务契约。

## 验收

JSON Schema 限制、重复 Manifest 版本、租户/项目隔离、Grant 并发创建、撤销幂等、撤销后拒绝执行、READ/WRITE 与副作用级别校验、Worker 身份绑定和审计。真实 Worker 工具执行 NOT_RUN。
