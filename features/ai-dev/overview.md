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
