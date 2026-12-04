# AI 助手：对话页面

- feature_key: `ai-assistant.chat`
- menu: AI对话
- path: `/ai/assistant`
- component: `ai/AiAssistantPage`
- permission: authenticated AI Assistant menu grant (V188 leaves page permission unset)
- status: IMPLEMENTED (menu and route registered; provider/tool behavior requires current acceptance)
- source: Backend V188 + React route mapping

## 目标
提供面向终端用户的 AI 对话入口，调用平台授权模型和可用工具完成问答/任务。

## 模块边界
- AI Assistant 是 `/ai` 下独立对话能力。
- AI Studio 是同级子产品分组，负责图片/视频创作、模型资源、工作流和资产。
- AI Dev 是独立根节点 `/ai-dev`，负责 Java 开发工作台。三者不能共享菜单命名空间或将媒体工作流混入开发工作流。

## 依赖与安全
- 模型/Provider 凭证由平台公共配置治理；用户只能使用被授权模型。
- 工具执行按 allowlist、租户范围、权限和审计控制。
- Provider 不可用时返回可理解错误，不伪造成功；工具输出视为不可信数据。
- 会话上下文需按用户/租户隔离。

## 验收
登录态、会话持久化、流式输出、取消、上下文限制、工具调用权限、工具错误恢复、Provider 不可用、租户隔离和审计。

## 待核实
当前工具目录/API、聊天历史存储、模型选择行为、SSE/WebSocket 传输及当前 local acceptance。


## 2026-12-04 当前实现边界补充

- Backend 当前聊天入口：`POST /ai/v1/chat/completions`（非流式）、`POST /ai/v1/chat/completions/stream`（SSE）。
- 会话模型选择读取：`GET /ai/v1/chat/sessions/{sessionId}/model-selection`；服务按当前用户/租户查找会话偏好。
- Chat 侧 Provider 列表/模型目录采用脱敏只读接口，不应向浏览器暴露 Provider endpoint、Secret 引用/版本或 runtime options。
- Chat 消费共享 Provider/Core 运行时，不拥有 Provider 管理菜单；AI Studio 媒体创作和 AI Dev 开发任务均不属于 Chat。
- 当前代码源基线：Backend main `964229da7c01119952fe0f4b7b44790997cbb01d`，`ChatController.java` blob `178b25ad098a49d282741683a85cad6c20c62abb`，`ChatOrchestrator.java` blob `961803e4a17f4718d957bfaa9fe47ca24f32cc96`。
- 本轮未运行本地 Maven、服务启动或真实 SSE/Provider 联调；运行验收保持 NOT_RUN。


## 2026-12-04 当前实现边界补充

- Backend 当前聊天入口：POST /ai/v1/chat/completions（非流式）、POST /ai/v1/chat/completions/stream（SSE）。
- 会话模型选择读取：GET /ai/v1/chat/sessions/{sessionId}/model-selection；服务按当前用户/租户查找会话偏好。
- Chat 侧 Provider 列表/模型目录采用脱敏只读接口，不应向浏览器暴露 Provider endpoint、Secret 引用/版本或 runtime options。
- Chat 消费共享 Provider/Core 运行时，不拥有 Provider 管理菜单；AI Studio 媒体创作和 AI Dev 开发任务均不属于 Chat。
- 当前代码源基线：Backend main 964229da7c01119952fe0f4b7b44790997cbb01d；ChatController.java blob 178b25ad098a49d282741683a85cad6c20c62abb；ChatOrchestrator.java blob 961803e4a17f4718d957bfaa9fe47ca24f32cc96。
- 本轮未运行本地 Maven、服务启动或真实 SSE/Provider 联调；运行验收保持 NOT_RUN。
