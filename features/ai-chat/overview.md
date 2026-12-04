# AI Chat：对话与会话服务

- feature_key：ai-chat.conversation
- module：onevue-ai-chat
- API 根路径：/ai/v1
- 状态：PARTIAL（非流式/SSE 对话入口与会话模型偏好 API 已存在；本地与真实 Provider 验收未完成）
- Backend main：ccef2184ab86982d6abf764ab731fa2955f28133

## 功能范围

- 非流式聊天：POST /ai/v1/chat/completions。
- SSE 流式聊天：POST /ai/v1/chat/completions/stream。
- 会话模型选择读取：GET /ai/v1/chat/sessions/{sessionId}/model-selection。
- ChatOrchestrator 负责对话编排，调用 Core LLM Client/Node Registry。
- 会话模型偏好按租户、用户、session 维度保存 providerKey + modelId；显式动态选择不得静默回退旧模型类型。
- Chat 的 Provider/模型目录应是脱敏只读视图，不允许泄露 Provider URL、Secret 引用/版本和 runtime options。

## 模块边界

Chat 负责用户对话、会话上下文和消息流，不负责 Provider CRUD、AI Studio 媒体资产、ComfyUI 工作流或 AI Dev 代码执行。工具执行必须由独立授权/租户/审计策略约束，模型输出和工具返回均为不可信输入。

## 验收

登录态、会话归属、租户隔离、SSE 生命周期、取消/超时、上下文限制、模型选择持久化、Provider 不可用、工具权限和错误脱敏。当前本地 Maven/真实 Provider NOT_RUN。
