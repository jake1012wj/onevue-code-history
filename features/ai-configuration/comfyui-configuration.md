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
- GET /ai/v1/studio/comfyui/runtime-config/summary：读取脱敏环境摘要，仅含活动版本、generation、实例/启用/凭据引用计数和更新时间；不查询或返回 endpoint URL、Secret 引用原文、secret version、runtime options（ai:config:comfyui:runtime:read）。
- GET /ai/v1/studio/comfyui/runtime-config/active：读取当前活动配置版本（ai:config:comfyui:runtime:read）。
- GET /ai/v1/studio/comfyui/runtime-config/versions?limit=50：列出版本，limit 1–200。
- GET /ai/v1/studio/comfyui/runtime-config/versions/{versionId}：查看版本详情。
- GET /ai/v1/studio/comfyui/runtime-config/audit?limit=100：读取审计，limit 1–500（ai:config:comfyui:runtime:audit）。

## 写入边界

- 当前页面明确标记配置由部署环境管理，浏览器端不编辑 endpoint URL、Secret 或实例池参数。
- 当前后端运行时配置 Controller 是只读接口；写入、候选验证、发布、回滚必须由独立事务服务提供，不能绕过版本/审计边界直接改表。
- `summary` 是通用概览的首选接口；`versions/{versionId}` 是受限的版本详情接口，会返回 endpoint URL 和连接参数，但不返回 Vault secret reference 原文。不得用版本详情接口替代通用环境概览。
- 服务地址/凭据不能暴露给无权用户；Secret 只返回是否配置及版本元数据。
- Ollama 本地模型管理不属于此页；Ollama 保留在 AI Studio 统一模型中心。

## 验收

ComfyUI 不可达/未安装提示、GPU/实例状态、节点信息、模型依赖、版本历史、审计可见性、权限拒绝和页面不发起 Ollama/Model Agent 请求。真实 ComfyUI 生成与配置发布回滚均 NOT_RUN。

## 2026-12-12 主干源码复核补充

- 复核基线：`onevue-webflux/main` SHA `cc8cfa7fcbc46610bd57bce72bc29e483cc974`。
- `ComfyUiRuntimeConfigurationController` 当前仅提供 `summary`、`active`、`versions`、`version`、`audit` 五类 GET 接口；未见写入/候选验证/发布/回滚 API。
- `ComfyUiRuntimeConfigurationRepository` 以 R2DBC 只读查询版本状态、版本实例与审计；版本详情返回 endpoint URL、连接超时/并发等参数及 Secret 是否配置/版本号，不返回 Vault secret reference 原文。
- 对应 Controller 单测覆盖摘要 DTO 脱敏字段、权限声明、版本列表/详情和审计读取；`ComfyUiRuntimeConfigurationRepositoryIT` 覆盖摘要查询的 PostgreSQL 集成路径，但测试执行状态必须以 exact-HEAD CI Job 为准。
- 当前结论：版本化存储、只读 API、审计读取和摘要脱敏已经存在；写入、候选安全验证、DNS pinning/防 rebinding、发布状态机、事务审计写入、运行时快照原子切换、回滚和任务 drain 仍未从当前 Controller/Repository 证明已实现。不能再将该模块笼统描述为“只有只读配置页面”，也不能将只读能力误报为完整可编辑发布能力。
- 静态源码复核不是测试执行；本轮未运行 Maven、PostgreSQL、JWT 权限或真实 ComfyUI E2E，均为 NOT_RUN / NOT_VERIFIED。
