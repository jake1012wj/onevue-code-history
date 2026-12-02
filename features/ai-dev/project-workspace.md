# AI Dev：项目与受控工作区

- feature_key: `ai-dev.project-workspace`
- module: `ai-dev`
- status: PARTIAL (module boundary exists; menu and complete user workflow not verified)
- menu_key / route / component: UNKNOWN
- source: `onevue-webflux/README.md` module definition; exact source SHA NOT_VERIFIED

## 目标
管理 Java 开发项目、绑定本地/注册工作区并约束 AI Agent 可访问的代码范围。

## 边界
- 属于独立 `onevue-ai-dev`，不得混入 AI Studio 媒体资产或创作任务。
- 项目、租户、仓库地址、工作区路径和运行时快照必须有明确绑定。
- Shell、文件写入、网络和 Git 写入默认关闭；开放能力必须经过隔离 Worker、审批、授权和审计。
- 不复制平台统一的模型供应商/凭证管理。

## 功能契约（待代码核实）
项目 CRUD、仓库/分支绑定、工作区注册与校验、运行时快照、路径边界、租户隔离、权限、操作审计、工作区生命周期。

## 验收
越权路径、跨租户访问、路径穿越、未授权 Shell/网络/Git 写入、快照 SHA 变化、工作区丢失、并发注册和清理回收。

## 待核实
菜单 ID/层级、前端路由、后端实体/API、仓库访问凭证、工作区实现和当前验收证据。
