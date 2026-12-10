# 2026-12-10 Admin E2E 当前主线复核补充

## 基线与运行证据

- Admin main：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`
- exact-head push workflow：Run #2982（ID `48383335470`），整体 FAILURE。
- Issue #435：OPEN。
- PR #436：CLOSED / NOT MERGED；不得重开或创建替代 PR 绕过关闭决定。

## AI Chat 当前主线测试的关键观察

`e2e/ai-chat-per-conversation-model-picker.spec.ts` 已在触发页面请求前注册以下 mocks：
- `/ai/v1/models`
- `/ai/v1/chat/providers`
- `/ai/v1/chat/providers/*/models`
- per-session model-selection

测试仍需增加明确的诊断证据：每个 route hit 计数、实际 response status/body 摘要、最终 provider/model options、pageerror、console error、requestfailed。仅等待某个 option 出现无法区分“目录请求没发出”“路由未命中”“响应 envelope 不匹配”“下拉数据未渲染”。

## AI Dev 当前主线的监听风险

`e2e/ai-dev-workbench-api-flow.spec.ts` 当前 workspace-binding response waiter 使用 `response.url().endsWith('/workspace-binding')`；任务列表等多个 waiter 也使用 URL 字符串后缀。若 query string 被追加，后缀匹配会漏掉真实响应。

建议统一使用：

```ts
const url = new URL(response.url())
url.pathname.endsWith('/workspace-binding')
```

对 tasks 等 endpoint 还需检查 pathname、HTTP method、project/session path 参数，避免只匹配任意同名 URL。

## 请求链诊断字段

每个失败用例至少记录：
- route-hit 次数（允许合法重取，不强制等于 1）；
- method + pathname + query；
- status + response envelope code；
- data 类型和数量；
- 页面选中的 projectId/sessionId/taskId；
- 最终表格行数/下拉 options；
- pageerror、console error、requestfailed。

对 AI Dev proposal/task fixture 问题，必须把 projects → sessions → tasks 三层请求链逐层核对，不要只增加等待时间。对 AI Chat 必须先证明 providers/models 请求已发出并命中，再判定 provider 数据与渲染。

## 执行边界

本轮只读取 GitHub main 和历史 workflow 元数据；没有运行 Playwright，没有修改产品代码，没有创建/重开 PR。未执行 E2E 保持 NOT_RUN。
