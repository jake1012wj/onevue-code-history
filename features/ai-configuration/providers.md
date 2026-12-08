# AI 配置：AI 供应商

- feature_key：ai-configuration.providers
- route：/ai/configuration/providers
- route key：aiConfigProviders
- 页面：AiProvidersConfigurationPage → AiConfigurationPage(section=providers)
- permission：ai:config:provider:read / ai:config:provider:write
- API：/ai/v1/config/providers
- 状态：PARTIAL（共享 API 与配置 Port 已存在；独立 DB 部署、数据迁移和运行时全链路验收未完成）

## 功能范围

租户级 LLM Provider 清单、适配器类型、端点、API path、默认模型、版本化 Secret 引用、runtime options、启用状态和乐观锁版本；支持从 Provider 动态读取模型目录。

适配器标识包括 OPENAI_COMPATIBLE、OPENAI、DEEPSEEK、QWEN、ANTHROPIC、GEMINI、OLLAMA、LM_STUDIO。协议可复用但适配器身份不可随意改写。

## API

| 方法 | 路径 | 说明 |
|---|---|---|
| GET | /ai/v1/config/providers | 当前租户 Provider 列表 |
| GET | /ai/v1/config/providers/{providerKey}/models | 查询远端模型目录 |
| POST | /ai/v1/config/providers | 新建 |
| PUT | /ai/v1/config/providers/{providerId} | 更新并校验版本 |
| DELETE | /ai/v1/config/providers/{providerId}?version={version} | 按版本删除 |

旧路径 /ai-dev/v1/model-providers 是兼容别名，不用于新 UI。

## 数据与安全

- 目标专属表：ai_config.ai_model_provider_config；唯一键为 (tenant_id, provider_key)。
- Secret 仅保存 secret_ref 与 secret_version；响应只提供 hasSecret 状态，不返回明文。
- 更新支持保留 Secret、替换 Secret、显式清除 Secret；两者不能同时执行。
- 租户条件必须进入每个查询/更新/删除；更新与删除使用 expected version 防止覆盖并发修改。
- 运行时查找只允许启用的当前租户 Provider；无效 Provider key 拒绝请求。
- Provider 地址与 DNS/loopback/redirect 约束属于运行时安全边界，不能只靠表单校验。

## 当前实现归属

- Core Port：ProviderConfigurationManagement、ProviderRuntimeLookup。
- Config 实现：DatabaseProviderConfigurationManagement，使用独立 aiConfigDatabaseClient 写 ai_config schema。
- API Controller 当前仍在 onevue-ai-dev 的 ModelProviderController；同时暴露共享路径与旧兼容路径。
- 独立连接未配置时保留 Core 兼容实现；不能声称所有环境均已切换到专属数据库。

## 验收

backend.api-security、backend.postgres-transaction、backend.postgres-migration、backend.reactive-runtime；前端执行 frontend.component-contract、frontend.e2e-feature。当前本地 Maven/PostgreSQL/真实 Provider 联调均 NOT_RUN。
