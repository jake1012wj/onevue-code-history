## 2026-12-10：Admin E2E 诊断分支可用性复核

Admin main：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`。Issue #435 仍 OPEN，Run #2986 exact head `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a` 为历史 FAILURE 证据；不是当前 main 的新运行结果。

### AI Chat Provider catalog 诊断分支
- `fix/admin-ai-chat-provider-catalog-e2e-diagnostics` HEAD `4697f6476e6cb75ad48ba232aacc91e1acc196e4`
- 相对 main：ahead 1 / behind 46；exact-head push workflow 无记录。
- 单提交只改 `e2e/ai-chat-per-conversation-model-picker.spec.ts`，新增 providers/models route-hit 计数、pageerror/console/requestfailed 日志及 options 诊断。
- 当前断言要求 catalog route hit 精确等于 1；如果页面合法重取目录，该断言可能过度约束。重建/移植时建议断言至少命中一次，同时记录所有 response status/body 摘要和最终 option 数，而不是只观察 route hit。

### AI Dev tasks 请求诊断分支
- `test/ai-dev-task-list-refresh-diagnostics` HEAD `e4065ea557f1aeb12686220a6af4b9f154ae4799`
- 相对 main：ahead 2 / behind 46；exact-head push workflow 无记录。
- 其一提交将 response URL 的 `endsWith('/tasks')` 改为 `new URL(response.url()).pathname.endsWith('/tasks')`，避免 query string 使 pathname 匹配失败。该测试监听方式改进可以单独移植，但旧分支不能直接合并。
- 需继续记录 POST 创建任务、GET 列表请求的 route-hit、query、状态码、envelope、data 数量和最终 projectId/sessionId/taskCount。

### 其他 AI Studio 诊断分支
- `feat/ai-studio-gop-diagnostics` 与 `feat/ai-studio-media-quality-diagnostics` 分别落后 main 2089/2090 commits，仅各自领先 1 个旧提交，不能作为当前 main 的可用候选。

### 执行边界
本轮只读取 GitHub 源码、分支 compare 和 workflow 元数据；没有运行 Playwright，没有修改 Admin 产品代码，没有创建或重开 PR。PR #436 继续 CLOSED / NOT MERGED。所有未执行测试为 NOT_RUN。
