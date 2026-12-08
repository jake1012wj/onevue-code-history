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


## 2026-12-02 — Current main source reconciliation

- Backend main SHA `03d2e5376d7ef7549ea4993255a1ffc4e274858d` contains `V249__ai_studio_navigation_consolidation.sql`: the legacy Ollama menu is hidden (row/grants retained), and the existing `/ai/studio/assets` menu label is updated to `AI资产库` without changing path/component/permission or asset data.
- Frontend main SHA `25f149102f499036f5c44096c3239f5298bfa1b3` contains the asset route and both Chinese aliases in `navI18n.ts`; Frontend PR #310 is merged. Backend PR #1117 itself is CLOSED / merged=false, so do not cite that PR as the merge vehicle; rely on current main source and its migration.
- Source implementation status: IMPLEMENTED. Local Flyway/PostgreSQL acceptance is NOT_RUN in this environment; do not promote to accepted until current-main local migration evidence exists.


## 2026-12-02 — Current backend mainline status

- Backend main SHA `0beaadb2e69e02d1be277a216aa12cfe23293157` includes V249 AI Studio navigation consolidation and V250 REQUIREMENTS_ANALYST role migration.
- V249 renames the existing /ai/studio/assets menu to AI资产库 and hides the legacy Ollama menu row while retaining grants; current React main keeps the same assets route and both old/new Chinese i18n aliases.
- Frontend PR #310 is MERGED; backend PR #1117 itself is CLOSED / merged=false, so source status is derived from current main, not the old PR metadata.
- Implementation present in source. Local Flyway/PostgreSQL acceptance remains NOT_RUN; do not call it accepted until verified.
