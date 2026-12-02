# AI Studio：Ollama 模型管理

- feature_key: `ai-studio.ollama-management`
- menu: Ollama 模型管理
- path: `/ai/studio/ollama`
- component: `ai/AiStudioOllamaPage`
- permission: `ai:studio:model:inventory:read`
- status: IMPLEMENTED (menu and route registered; operation behavior acceptance is separate)

## 目标
管理本地 Ollama 模型拉取、状态、生命周期和与工作流模型依赖的兼容关系。

## 边界
Ollama 运维页当前与“统一模型中心”是两个数据库菜单，不能写成已经合并。用户目标要求后续评估将 Ollama 管理作为模型中心内部功能，避免导航重复，但保留专用操作能力。

## 缺失依赖行为
Ollama 未安装/未启动/不可达时展示明确提示和检测状态；不得把连接错误直接当作模型不存在，也不得将不可用状态显示为成功。

## 验收
Ollama 可用/不可用、模型列表、pull 生命周期、取消/失败恢复、重复 pull 锁、模型存在性校验、工作流模型依赖锁、权限和租户边界。

## 待核实
真实 API/字段、拉取进度、删除策略、配置来源和当前 local Ollama acceptance。

## Consolidation status
- This standalone menu is being retired in paired PRs Frontend #310 + Backend #1117.
- The existing unified Model Center already contains Ollama inventory, pull/delete, running status, lifecycle sync and operations history. The standalone `AiStudioOllamaPage` route is mapped as a legacy alias to Model Center; the database menu row is hidden, not deleted.
- Keep this document as a sub-feature contract for Ollama operations, not as a separate active navigation page. The Modelfile details panel in the old page still needs an explicit parity decision before that component is deleted.
- Exact branch acceptance remains pending; do not claim merged.


### Modelfile detail parity requirement
The standalone page also exposed model capabilities, modified time, parameters, Modelfile and license. These are now integrated into the unified Model Center detail modal; do not delete the standalone component until the paired E2E confirms these fields remain available.
