# OneVue AI 模块边界与依赖约束

日期：2026-12-04
Backend main：ccef2184ab86982d6abf764ab731fa2955f28133
Frontend main：35ac8ff8c4dcee98c6dd2ebe46859e58fbf14312

## 模块职责矩阵

| 模块 | 负责内容 | 不负责内容 |
|---|---|---|
| AI Core | LLM 协议、Provider 适配基础、稳定 Port、HTTP/流式协议基础设施 | 产品菜单、会话、媒体/开发业务数据 |
| AI Chat | 用户对话、会话、模型偏好、SSE | Provider 凭证 CRUD、ComfyUI、代码执行 |
| AI Configuration | Provider、MCP、插件、向量库、工具清单配置入口和共享配置 Port 实现 | 媒体生成执行、AI Dev 项目/任务编排 |
| AI Studio | 图片/视频、ComfyUI、工作流、媒体执行、版本和资产 | LLM 凭证管理、AI Dev 代码工作区 |
| AI Dev | Java 项目、会话、Agent、任务/计划、受控 Worker、测试证据、验收和 Git 交付 | 媒体生成、复制 Provider 凭证管理 |

## 允许依赖方向

- Chat / Studio / Dev → Core 稳定协议与运行时 Port。
- Config → Core Port（实现 Provider 管理/运行时查询）。
- 产品模块通过稳定 API/Port 使用配置；不得依赖 Config 的数据库实现包。
- Studio 的 ComfyUI Runtime 与 Dev 的 Worker 执行保持各自产品边界。

## 禁止项

1. Core 不得依赖 Chat、Studio、Dev、Config 的实现包。
2. Chat/Studio/Dev 不得互相调用对方的 Controller/Service/Repository/Entity。
3. 禁止跨域数据库 FK、JOIN、Repository/Entity 共享；跨域只使用稳定 ID、API 或事件。
4. Provider Secret 明文不得进入 DTO、日志、快照、审计或 code-history。
5. AI Studio 的 ComfyUI/LoRA/VAE/ControlNet/媒体资产不得塞进 LLM Provider Registry。
6. AI Dev 的 Worker/工具执行必须有显式 Grant、Manifest 版本、输入输出 schema、副作用等级和可信 Worker 验证。
7. 配置菜单归属 AI Configuration，不意味着 MCP/Plugin/Vector 现有实现已完成物理迁移。

## 当前源码与差距

- onevue-ai-config 已有 Provider 独立 R2DBC/Flyway 配置和 Provider Port 实现。
- MCP Server、Tool Manifest/Grant、Plugin Registry、Vector Store Controller/Service 当前仍位于 onevue-ai-dev；这是必须继续解耦的实现债务。
- ComfyUI 状态/节点/版本配置 API 当前位于 onevue-ai-studio；其页面为只读，不能因菜单放在 AI Configuration 就把运行时归属改写为 Config。
- Chat 通过 Core 客户端和配置目录使用 Provider，不应拥有 Provider CRUD。
- 前端已将 AI Assistant、AI Configuration、AI Studio 和 AI Dev 路由分开；菜单授权仍以服务端迁移和运行时角色授权为准。

## 持续维护

每次模块间依赖、菜单、数据所有权、API Port 或迁移发生变化，必须同步更新本文件、受影响 feature contract、function-catalog、menu-inventory 和变更历史。
