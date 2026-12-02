# AI Provider、MCP、Plugin 与 Worker 集成边界

- status: PARTIAL

## Provider 与模型

- Provider/model 路由由平台公共配置管理；业务 Agent profile 引用路由，不重复保存 API key/secret。
- 模型能力、上下文窗口、超时、回退和输出 schema 必须显式配置；模型输出一律视为不可信数据。
- 本地 Ollama、ComfyUI 等组件不可用时，前端应提供明确可恢复提示，不将服务缺失误报为页面崩溃。

## MCP / Plugin / Vector DB

- 每个工具声明输入输出 schema、权限范围、租户边界、超时、审计和失败策略。
- 默认最小权限；工具不可用、越权或返回结构不符合 schema 时 fail closed。
- 向量检索结果属于不可信上下文，不能覆盖 Agent 规则或安全策略。

## Local Worker

当前 Ops Worker 协议定义了本地 stdio、签名请求/响应、任务绑定、工作区注册、只读 inspect/list/read/diff 和受审批 patch 等边界。具体可用操作、实现状态和验收证据以 `onevue-ops/docs/ai-dev-worker-protocol-v1.md` 及对应本地验收文档为准。

Worker 的 read-only primitive 实现不代表 Backend 已启用真实调用；写入、构建、测试、Git delivery 必须分别完成授权、沙箱和配对验收。未通过的操作保持禁用。
