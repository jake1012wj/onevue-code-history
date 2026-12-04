# AI Studio：图片与视频创作工作台

- feature_key：ai-studio.media-workbench
- module：onevue-ai-studio
- service：onevue-ai-studio，默认端口 8087
- menu root：/ai/studio
- 状态：PARTIAL（媒体工作流、执行账本、资产与版本模块存在；真实 ComfyUI/模型生成和本地全链路验收需独立证据）
- Backend main：ccef2184ab86982d6abf764ab731fa2955f28133
- Frontend main：35ac8ff8c4dcee98c6dd2ebe46859e58fbf14312

## 功能页面

- 模型与生成引擎：/ai/studio/engines。
- 统一模型中心：/ai/studio/models；旧 Ollama 页面 hash 仅作为兼容别名。
- 工作流编排：/ai/studio/workflows。
- 执行历史/批次：/ai/studio/executions。
- 创作版本管理：/ai/studio/versions。
- AI 资产库：/ai/studio/assets。
- 模型任务资源画像：/ai/studio/model-profiles。

各页面细节分别见同目录下 engines.md、model-center.md、workflow-orchestration.md、execution-history.md、creative-version-workspace.md、asset-library.md、model-resource-profiles.md。

## 业务边界

- 拥有图片/视频/ComfyUI 工作流、扩散模型资源、输入输出媒体资产、执行批次/尝试、创作版本与生成历史。
- ComfyUI Provider/运行时配置属于 Studio 运行时；AI 配置目录只提供独立只读入口。
- Ollama 模型运维并入统一模型中心；不再作为 AI 配置下的 LLM Provider。
- Provider 凭证和通用 LLM Provider 清单由 AI Configuration/平台配置管理，Studio 不复制独立凭证注册表。
- AI Dev 的 Java 项目、会话、任务、Runner 证据、Git 交付不进入 Studio。

## 验收

工作流图校验、模型依赖、资产引用/授权、执行批次幂等、并发/取消/恢复、版本 lineage/restore、图像/视频输出探测、Provider 缺失提示、真实 ComfyUI 消费输入和输出回读。真实生成/部署验收未执行的项保持 NOT_RUN。
