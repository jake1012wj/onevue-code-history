# AI Dev 工作台页面滚动与表格分页规范

- scope: AI Dev canonical eight pages
- feature group: `ai-dev.*`
- status: REQUIRED_UI_CONTRACT
- related menu inventory: `knowledge/menu-inventory.md`

## 1. 页面垂直滚动

所有 AI Dev 页面内容区域必须可垂直滚动，不能依赖浏览器整页滚动或让内容被固定高度裁切：

- 页面根容器使用明确的可用高度约束（通常 `height: 100%; min-height: 0`）。
- 根内容区设置 `overflow-y: auto`（或等价的 `overflow: auto`），横向使用 `overflow-x: hidden` 或按表格容器处理。
- Flex/Grid 父容器必须允许子项收缩（`min-height: 0`）；不能因为默认 min-content 高度阻止内部滚动。
- 长 JSON、日志、patch、Modelfile 等详情块应有最大高度和内部滚动，不能撑开整个页面。
- 弹窗/抽屉内容应有自身最大高度和滚动，不应造成背景页面无法操作。

## 2. 所有表格必须分页

所有 AI Dev 页面中的 Ant Design `Table` 都必须提供分页，包括嵌套详情表和 TEST_DESIGN 用例表：

- 默认 pageSize 10。
- 可选 pageSize：10、20、50、100。
- 显示总条数。
- 表格横向内容使用 `scroll.x` 或固定列宽；必要时给嵌套表设置 `scroll.y`。
- 不允许以 `pagination={false}` 作为“数据通常很少”的理由。
- 只有明确受限且固定数量的纯展示列表（不是 Table）才可不分页；必须在 feature contract 中说明上限。
- API 若提供 page/size/total，则使用受控服务端分页；若只返回有限集合，可使用 AntD 本地分页，但不得一次无界加载大集合。

## 3. 页面覆盖范围

| canonical route | page | 滚动容器 | 表格要求 |
|---|---|---|---|
| `/ai-dev/overview` | `AiDevOverviewPage` | `.ai-dev-overview-page` | 所有表格分页 |
| `/ai-dev/project-space` | `AiDevWorkbenchPage` projects | `.p-6` | 项目表分页 |
| `/ai-dev/sessions` | `AiDevWorkbenchPage` sessions | `.p-6` | 会话表分页 |
| `/ai-dev/plans` | `AiDevWorkbenchPage` tasks/plans | `.p-6` | 任务/计划/TEST_DESIGN 用例表分页 |
| `/ai-dev/agents` | `AiDevWorkbenchPage` agents + config | `.p-6` | Agent、路由、MCP/插件/向量配置表分页 |
| `/ai-dev/automation` | `AiDevWorkbenchPage` workflows | `.p-6` | 工作流表分页 |
| `/ai-dev/execution` | `AiDevWorkbenchPage` executions | `.p-6` | 执行、授权、审计事件表分页 |
| `/ai-dev/delivery` | `AiDevDeliveryPage` | `.ai-dev-delivery-page` | 交付记录表分页 |

## 4. 验收

- 静态检查：AI Dev 页面源码中不允许出现未解释的 `pagination={false}`。
- E2E：覆盖 TEST_DESIGN 详情中的 test case 表分页；遍历八个 canonical route，验证滚动容器可见、计算高度大于 0、overflow-y 为 auto/scroll。
- 回归：筛选、分页切换、pageSize、空数据、超长字段、窄视口、弹窗/抽屉和键盘操作。
- 变更后运行 frontend typecheck/build/ESLint 和 AI Dev 相关 Playwright；记录精确 SHA。没有运行的项目必须标记 NOT_RUN。

## 5. 维护规则

新增 AI Dev 页面/表格时必须更新本规范和对应 feature contract；不能只在已有八个页面上修复一次。AI Studio 媒体页面有自己的页面/表格契约，不自动继承本规范。


## 2026-12-02 implementation audit
- Frontend source audit: `AiDevWorkbenchPage.tsx` has 15 tables; 14 already used pagination, one TEST_DESIGN selected test-case table used `pagination={false}`.
- Fixed the remaining table to use `AI_DEV_TABLE_PAGINATION` (10/20/50/100 + total).
- `AiDevConfigurationPage.tsx` has 4 paginated tables and is nested in the scrollable Agents section; `AiDevOverviewPage` and `AiDevDeliveryPage` already have explicit vertical scroll roots.
- Frontend PR #311: `feat/ai-dev-workbench-pagination-scroll`, exact HEAD `bffeccbce5b5b51d9781370ff51560bc59557fc7`, 3 ahead / 0 behind main. E2E adds pagination assertion to TEST_DESIGN detail and iterates all 8 canonical routes to verify vertical scrolling.
- Local frontend build/ESLint/Playwright NOT_RUN; no exact-head workflow run observed yet. Keep Draft.
