# AI 配置：ComfyUI 配置

- feature_key：ai-configuration.comfyui
- route：/ai/configuration/comfyui
- route key：aiComfyUi
- 页面：AiComfyUiConfigurationPage（复用 AiStudioEnginesPage(mode=comfyui)）
- 菜单权限：ai:config:comfyui:read
- 状态：PARTIAL（独立只读页面和查询 API 已存在；配置写入/发布/回滚未提供）

## 页面职责

展示 ComfyUI 部署配置与运行状态、服务连通性、GPU/实例、节点元数据和模型资源信息。该菜单属于 AI 配置导航目录，但 ComfyUI 服务运行、工作流编译、调度和媒体生成仍归 AI Studio。

## API

- GET /ai/v1/studio/providers/comfyui/status：读取 Provider 状态。
- GET /ai/v1/studio/providers/comfyui/nodes/{nodeType}：读取节点信息。
- GET /ai/v1/studio/comfyui/runtime-config/active：读取当前活动配置版本（ai:config:comfyui:runtime:read）。
- GET /ai/v1/studio/comfyui/runtime-config/versions?limit=50：列出版本，limit 1–200。
- GET /ai/v1/studio/comfyui/runtime-config/versions/{versionId}：查看版本详情。
- GET /ai/v1/studio/comfyui/runtime-config/audit?limit=100：读取审计，limit 1–500（ai:config:comfyui:runtime:audit）。

## 写入边界

- 当前页面明确标记配置由部署环境管理，浏览器端不编辑 endpoint URL、Secret 或实例池参数。
- 当前后端运行时配置 Controller 是只读接口；写入、发布、回滚必须由独立事务服务提供，不能绕过版本/审计边界直接改表。
- 服务地址/凭据不能暴露给无权用户；Secret 只返回是否配置及版本元数据。
- Ollama 本地模型管理不属于此页；Ollama 保留在 AI Studio 统一模型中心。

## 验收

ComfyUI 不可达/未安装提示、GPU/实例状态、节点信息、模型依赖、版本历史、审计可见性、权限拒绝和页面不发起 Ollama/Model Agent 请求。真实 ComfyUI 生成与配置发布回滚均 NOT_RUN。
