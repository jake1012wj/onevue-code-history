# 2026-12-10 Admin Run #2982 失败分类与当前主线修复优先级

## 基线

- Admin main：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`。
- exact-head Push Run #2982（ID `48383335470`）：overall FAILURE。
- Issue #435：OPEN。
- PR #436：CLOSED / NOT MERGED；不重开、不创建替代 PR 绕过关闭决定。
- 基础 typecheck/build、page standard、page standard unit jobs SUCCESS。Video failed-segment retry 独立 SUCCESS，保留 PASS，不重复执行。

## AI Dev Job：17 个失败用例的真实分类

1. MCP Tool Grant 三个用例无法找到“授权管理”按钮：先检查登录权限码、Server/Manifest 查询、授权入口条件渲染，不改 locator 规避权限。
2. Task plan/pause/cancel 和 Proposal race 用例集中在初始 task fixture 不可见：先核对 projects → sessions → tasks 请求链、mock route hit、响应 envelope、projectId/sessionId 和列表数据。
3. TEST_DESIGN 找不到 mock project 选项：检查项目选择器的数据来源和当前选中上下文。
4. Workbench API flow 等待 workspace-binding GET 超时：当前主线监听器对 `/workspace-binding` 使用 URL `endsWith`，query string 会导致漏匹配；应改为 pathname + method + project path 精确匹配。
5. 分页用例 0 行：核对数据是否进入目标表格、分页当前页和 total，不直接修改分页断言。
6. Requirement analysis 等待 365 秒，日志显示 `dispatched=[]`、`requestFailed=[]`：浏览器没有观察到预期模型请求派发。优先检查按钮 handler、页面状态、请求分发和代理入口，不能归因为模型推理慢。
7. Proposal/request race 失败集中在 fixture 初始可见性，不应将其计作已进入业务竞态阶段。

## AI Chat / AI Studio Job

- 首先失败：AI Chat picker 等待 `GET /ai/v1/chat/providers/chat-local/models` 120 秒超时。
- 当前测试 mock 已在交互前注册，但没有 route-hit、request、requestfailed、response status/body 的可验证证据。
- 下一步记录 Provider list 和 provider models 请求命中次数、响应 envelope、最终 options、pageerror、console error、requestfailed。
- 独立 video retry 已 PASS；后续被 workflow dependency 跳过的 AI Studio/video 步骤不能算 PASS 或 FAIL。

## 修复顺序

1. pathname matcher 修复：workspace-binding、runtime-config-snapshot、acceptance latest/rework、cancel、agents、workflows 等监听器统一按 URL.pathname + method 匹配。
2. Fixture 链路诊断：projects/sessions/tasks 分层记录 route-hit、status、envelope、data count、最终 UI state。
3. MCP 授权入口：补权限/数据加载诊断，确保测试不绕过授权条件。
4. Requirement analysis：捕获用户动作、前端 dispatcher、真实网络请求，不扩大 timeout。
5. AI Chat provider catalog：route-hit + status/body + options + browser errors。
6. 对修复提交运行 exact-head local Playwright；未执行继续 NOT_RUN。

## 本轮边界

本轮仅远端读取 Admin main、Issue #435 和当前测试文件；未修改 Admin 产品代码或 E2E 文件，未运行 Playwright。
