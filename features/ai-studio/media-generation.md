# AI Studio：图片与视频创作

- feature_key: `ai-studio.media-generation`
- module: `ai-studio`（现有 `onevue-ai`）
- status: IMPLEMENTED_WITH_PROVIDER_GATES (workflow execution and provider-specific behavior require per-provider evidence)
- menu_key / route / component: UNKNOWN
- source: `onevue-webflux/README.md` module boundary; exact source SHA NOT_VERIFIED

## 目标
承载现有 AI 图片、视频、ComfyUI 创作和工作流执行，不将媒体创作迁入 AI Dev。

## 功能边界
- 图片/视频创作任务、工作流、执行状态、输入/输出资产和 Provider 状态属于 AI Studio。
- Provider 不可用、Ollama/ComfyUI 未安装或未配置时，显示可操作提示，不将依赖缺失伪装成成功或仅抛技术错误。
- 上传输入资产成功不等于工作流真正消费输入；必须区分 upload/readback 与 workflow-consumption 验收。
- ComfyUI workflow 需使用当前安装环境适配的 API workflow，不猜测模型名或自定义节点图。

## 当前验收证据边界
- Ops PR #75 的本地验收证明上传 + 输入 readback；live provider NOT_RUN。
- Ops PR #76 exact CI 215/215 PASS，覆盖 mock workflow input binding / prompt submit / history poll / output readback；本地验收和 live ComfyUI workflow consumption NOT_RUN。
- Backend issue #982 的 I2I/Inpaint 等真实 workflow consumption 仍是单独门禁。

## 验收
任务创建、输入校验、上传、workflow 消费、执行/取消/超时、输出回读、资产入库、权限/租户隔离、Provider 缺失提示、失败重试和资源预算。

## 待核实
具体图片/视频菜单层级、路由组件、每个 Provider/工作流支持矩阵、API/数据表及当前本地验收证据。
