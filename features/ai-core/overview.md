# AI Core：共享 LLM 协议与运行时基础设施

- feature_key：ai-core.runtime-foundation
- module：onevue-ai-core
- 状态：PARTIAL（共享 Port/适配器/传输与流协议组件存在；跨产品运行时和配置迁移仍有过渡实现）
- Backend main：ccef2184ab86982d6abf764ab731fa2955f28133

## 职责

- 统一 LLM 请求、响应、消息、选项和推理调用契约。
- Provider adapter type、runtime descriptor、client registry 和稳定 Port。
- 共享 HTTP transport、Provider 地址/DNS 安全策略、timeout policy 和上游错误脱敏。
- SSE/NDJSON 单帧解析、终止生命周期和错误协议处理。
- 通用工具/节点执行协议与租户上下文传播。

## 关键代码

- ProviderConfigurationManagement：Provider CRUD 应用端口。
- ProviderRuntimeLookup / ProviderRuntimeDescriptor：运行时配置读取端口和脱敏描述。
- ProviderHttpClientTransport、ProviderTimeoutPolicy、ProviderHttpErrorHandler：共享 HTTP 传输/超时/错误边界。
- ProviderSseEventParser、ProviderNdjsonEventParser、ProviderStreamLifecycle：流协议基础组件。
- Provider adapter 的协议差异仍由各适配器负责，不得把 Anthropic/Gemini/Ollama 语义简化成同一 OpenAI 协议。

## 依赖规则

Core 不依赖 Chat、Studio、Dev 或 Config 的产品实现包；产品模块依赖 Core 的稳定接口。Config 可以实现 Core Port，但 Core 不得反向依赖 Config adapter。

## 验收

Core 单元/协议测试、产品调用迁移、Provider 地址/DNS、超时/取消、SSE/NDJSON 分帧、跨 buffer UTF-8、错误脱敏和真实 Provider 联调。当前本地 Maven 与真实网络验收 NOT_RUN。
