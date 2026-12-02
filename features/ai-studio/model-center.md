# AI Studio：模型中心与 Ollama 模型管理

- feature_key: `ai-studio.model-center`
- module: `ai-studio`（现有 `onevue-ai`）
- status: PARTIAL (menu consolidation requirement documented; current source/menu state must be reconciled)
- menu_key / route / component: UNKNOWN
- related rule: 模型中心与 Ollama 模型管理应统一入口，避免重复菜单；供应商/凭证仍由平台公共能力治理

## 目标与边界
统一管理 AI Studio 使用的模型清单、模型状态和本地 Ollama 模型资源。此菜单属于 AI Studio，不属于 AI Dev 项目/Agent 配置。

## 功能要求
- 模型清单、来源、能力、上下文/资源参数、可用状态和本地模型管理入口应有清晰分区。
- Ollama 不可用或未安装时展示可操作提示，不以未处理异常替代用户提示。
- 统一模型中心与 Ollama 模型管理的导航入口；旧重复菜单按迁移规则合并。
- 不在 AI Dev 中复制平台模型供应商与凭证菜单。

## 依赖
Ollama Provider、模型库存储、平台模型供应商/凭证解析；本地 Provider 缺失时明确 NOT_READY/提示，不伪造可用状态。

## 验收
模型列表、筛选/分页、Ollama 可用/不可用状态、拉取/删除等真实支持的动作、模型资源校验、租户/权限隔离和 Provider 不可用提示。

## 待核实
真实菜单 ID/层级、路由/组件、接口/表结构、具体支持的操作、当前部署开关及精确验收证据。
 
## Source reconciliation — current menu state
- V188 defines two separate sibling menu nodes under `/ai/studio`:
  - `统一模型中心` at `/ai/studio/models`, component `AiStudioModelCenterPage`.
  - `Ollama 模型管理` at `/ai/studio/ollama`, component `AiStudioOllamaPage`.
- Both currently use `ai:studio:model:inventory:read`.
- Therefore the desired “统一入口、避免重复菜单” is **not yet implemented in the database menu structure**. This contract must not state they are already merged. A future change must decide whether Ollama operations become a tab/section inside model center or remain distinct by explicit product rationale; update migration, React route, i18n and permission tests together.
- Exact evidence: Backend main `bcde1ca57c94334cb9d7278a689bb96657036809`, migration `V188__ai_studio_navigation_menu.sql`; React main `d977bf2677a0001c0ceed829c1afa9d32caebda9`.

## 2026-12-02 consolidation implementation
- Frontend PR #310 branch `feat/ai-studio-navigation-consolidation`, latest HEAD `eb90e1f225d41b2a1874b0a7e51857b8e63e7a00`: the old standalone Ollama route/component/path now normalizes to `aiStudioModels`; duplicate static sidebar item removed. The unified page already contains Ollama list/pull/delete/running/lifecycle/operations controls.
- Backend PR #1117 companion V249 hides `/ai/studio/ollama` while retaining its row/grant for audit/rollback and renames the asset menu.
- PRs remain Draft. Exact repaired-head workflow and local build/E2E NOT_RUN at this update. Do not mark consolidation complete until paired exact-head acceptance passes.


### Standalone Ollama detail parity
- The old `AiStudioOllamaPage` exposed unique model detail fields: capabilities, modified time, parameters, Modelfile and license. The initial route consolidation would have lost these.
- Frontend PR #310 now fetches `fetchOllamaModelDetails` from the unified Model Center and renders all those fields in the model detail modal. An authenticated E2E fixture checks Modelfile and license output.
- This parity check is a required gate before retiring the standalone page. Latest exact frontend SHA is recorded in the daily history; workflow/local E2E evidence remains pending.


## 2026-12-02 latest paired navigation change
- Frontend PR #310 latest observed exact HEAD: `0b42d89f39239577e524e78acff5d783384c65ef` (Draft).
- Backend PR #1117 latest observed exact HEAD: `15729aa19101e4eb9a99e3e9d3833f4775e24b42` (Draft), migration V249.
- Intended menu behavior: one Model Center entry owns model inventory and Ollama operations; the old Ollama menu row is hidden but retained for audit/rollback, and legacy hash bookmarks normalize to the Model Center.
- Exact-head local frontend build/ESLint/Playwright and backend Flyway/PostgreSQL acceptance are NOT_RUN. These PRs must be accepted and merged as one coordinated cross-repository change. Until then the source mainline still has two menu entries and this contract remains PARTIAL.


### Latest exact PR status refresh — 2026-12-02
- Frontend #310 current HEAD `ba8bd8826457d8403b330bdffbb64539c2394977`; Backend #1117 current HEAD `15729aa19101e4eb9a99e3e9d3833f4775e24b42`. Both are Draft, mergeable, and must be accepted/merged as a coordinated pair.
- Frontend #310 local build/ESLint/Playwright and Backend #1117 local Flyway/PostgreSQL acceptance remain NOT_RUN. Do not use mergeability as acceptance evidence.
