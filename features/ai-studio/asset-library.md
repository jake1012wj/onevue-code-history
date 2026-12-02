# AI Studio：AI 资产库

- feature_key: `ai-studio.asset-library`
- module: `ai-studio`（现有 `onevue-ai`）
- status: PARTIAL (rename requirement documented; implementation and all asset types require source verification)
- menu_key / route / component: UNKNOWN
- prior label: 图片资产库
- target label: AI资产库

## 目标与边界
统一管理 AI 创作过程中产生和使用的资产；资产库属于 AI Studio 媒体创作，不是 AI Dev 的代码仓库或工作区文件浏览器。

## 功能要求
- 导航显示名称统一为“AI资产库”，同步中文/英文 i18n。
- 资产类型、来源、所属创作任务/版本、预览、元数据、生命周期和权限必须明确。
- 保留现有资产数据/API 兼容；菜单重命名不能误删资产记录。
- 图片/视频等资产是否均支持，按实际实现逐项登记，不得仅凭菜单名推断。

## 验收
导航/i18n、资产列表、筛选分页、预览、关联任务/版本、租户隔离、权限拒绝和历史资产兼容。

## 待核实
菜单 ID、路由、组件、API、资产表/对象存储契约、资产类型范围及当前实现覆盖率。

## Source reconciliation — current menu label
- V188 currently seeds the menu label as `图片资产库`, path `/ai/studio/assets`, component `ai/AiStudioAssetsPage`.
- React `navI18n.ts` accepts both `图片资产库` and `AI资产库` as aliases for the same i18n key. This is compatibility only; it does not prove the DB menu has been renamed.
- Target state remains `AI资产库`. Update the database menu row and zh/en i18n consistently, retaining the same path/component and asset data.
- Evidence: Backend main `bcde1ca57c94334cb9d7278a689bb96657036809`, V188; React main `d977bf2677a0001c0ceed829c1afa9d32caebda9`, `navI18n.ts`.

## Rename implementation status
- Backend PR #1117 adds V249 to rename the existing `/ai/studio/assets` row to `AI资产库` without changing path/component/permission or asset data.
- Frontend menu E2E in PR #310 asserts the renamed Chinese label and English `AI Asset Library`.
- PRs remain Draft; current main still seeds the old label until the paired migration is merged and applied.


## 2026-12-02 latest menu label change
- Backend PR #1117 latest observed exact HEAD: `15729aa19101e4eb9a99e3e9d3833f4775e24b42` (Draft), V249 renames `/ai/studio/assets` from `图片资产库` to `AI资产库` while preserving path, component identity, permissions and existing asset data.
- Frontend companion PR #310 exact HEAD: `0b42d89f39239577e524e78acff5d783384c65ef`; it updates the menu assertions and retains the route/component.
- Local Flyway/PostgreSQL and frontend E2E acceptance are NOT_RUN. Do not mark the rename accepted until both exact-head checks pass.


### Latest exact PR status refresh — 2026-12-02
- Frontend #310 current HEAD `ba8bd8826457d8403b330bdffbb64539c2394977`; Backend #1117 current HEAD `15729aa19101e4eb9a99e3e9d3833f4775e24b42`. Both remain Draft and require paired exact-head local acceptance.
