# AI Studio：模型与生成引擎

- feature_key: `ai-studio.engines`
- menu: 模型与生成引擎
- path: `/ai/studio/engines`
- component: `ai/AiStudioEnginesPage`
- permission: `ai:studio:workflow:read`
- status: IMPLEMENTED (menu and route registered; behavior acceptance is separate)
- source: Backend V188 + React AdminLayout/routes; exact source SHAs in `knowledge/menu-inventory.md`

## 目标
管理/查看 AI Studio 使用的生成引擎与 Provider 能力，作为工作流可用能力的入口。

## 边界
引擎目录和模型库存、Ollama 本地模型运维、工作流设计、执行历史分别属于独立页面；不要将它们误写为同一页面已实现。

## 验收
Provider 能力/状态展示、不可用提示、权限、租户范围、分页筛选（若支持）、与工作流节点可用能力一致性。

## 待核实
实际 CRUD 能力、字段/API、Provider 状态刷新、角色授权矩阵和当前本地验收。
