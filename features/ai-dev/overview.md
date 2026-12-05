# AI Dev：开发总览

- feature_key: `ai-dev.overview`
- menu: 开发总览
- path: `/ai-dev/overview`
- component: `ai-dev/AiDevOverviewPage`
- permission: `ai:dev:workbench:read`
- status: IMPLEMENTED (menu and route registered; dashboard data acceptance pending)
- source: Backend V212 + React route mapping

## 目标
汇总当前用户可访问的开发项目、会话、任务计划、Agent 工作流和执行/验收状态。

## 边界
只汇总 AI Dev 开发工作台数据，不混入 AI Studio 图片/视频任务和媒体资产统计。

## 验收
租户隔离、权限过滤、状态统计口径、空态、分页/最近活动、失败任务提示、数据刷新和跨项目不可见。

## 待核实
实际卡片/指标、API、筛选时间范围和当前 E2E。


## 2026-12-04 当前模块功能总览补齐

AI Dev 是独立软件开发产品模块，不是 AI Studio 的扩展页面。当前八个 canonical 页面为：

| 页面 | route | feature_key | 详细契约 |
|---|---|---|---|
| 开发总览 | /ai-dev/overview | ai-dev.overview | 本文件 |
| 项目空间 | /ai-dev/project-space | ai-dev.project-workspace | project-workspace.md |
| 开发会话 | /ai-dev/sessions | ai-dev.session-management | session-management.md |
| 任务与计划 | /ai-dev/plans | ai-dev.task-plans | task-plans.md |
| Agent 团队 | /ai-dev/agents | ai-dev.agent-orchestration | agent-orchestration.md |
| 自动化工作流 | /ai-dev/automation | ai-dev.automation-workflows | automation-workflows.md |
| 执行与验收 | /ai-dev/execution | ai-dev.execution-and-acceptance | execution-workspace.md |
| 代码交付 | /ai-dev/delivery | ai-dev.code-delivery | code-delivery.md |

### 端到端能力分层

1. 项目与工作区：项目登记、仓库元数据、受控工作区绑定和快照；项目登记不自动 clone/访问远端仓库。
2. 会话与任务：项目会话、任务创建/查询、服务端状态机、乐观锁 pause/cancel。
3. Agent 与模型路由：Agent profile、七个 stage route、不可变任务运行时快照；配置存在不代表每个角色已在生产 DAG 中实际生效。
4. 自动化与工具：Workflow DAG、MCP Server、Tool Manifest、Grant、Plugin Registry、Vector Store 配置；配置存在不等于 Worker 执行已开放。
5. 执行与验收：受信 Runner、签名逐用例结果、CODE_REVIEW advisory evidence、ACCEPTANCE_ANALYSIS 不可变 receipt。
6. 交付：Git 连接/分支/提交/PR 读取与受控 patch promotion；必须依赖明确授权、签名、审批和回执，不允许模型直接写 Git。

### 共享配置边界

Provider/MCP/Plugin/Vector 的新菜单归属 AI Configuration；AI Dev 仍保留历史兼容 API/实现。新功能不得在 AI Dev 中复制 Provider 凭证管理页面。MCP/Plugin/Vector 服务代码迁移到中立共享配置模块仍是待完成项。

### 当前验收限制

Backend main ccef2184ab86982d6abf764ab731fa2955f28133、Frontend main 35ac8ff8c4dcee98c6dd2ebe46859e58fbf14312。本地 Maven/PostgreSQL/Worker/Git 写入验收均 NOT_RUN；Mock E2E 不能替代真实后端/Worker 验收。
