# Admin AI Chat E2E 诊断采集失败隔离

日期：2026-12-10

## 背景

AI Chat Provider Catalog E2E 已在整段用例中收集 Provider List/Models 路由命中、请求方法/URL、响应状态、requestfailed、pageerror、console error 与下拉选项。此前 finally 中的 `allTextContents()` 或 attachment 失败可能覆盖原始断言失败，使根因证据丢失。

## 本轮修复

分支：`test/admin-ai-chat-provider-catalog-diagnostics-on-timeout`

HEAD：`24f131ec6872ccf7e0f6ead086d0eaa5aee952df`

变更文件：`e2e/ai-chat-per-conversation-model-picker.spec.ts`

- 页面已关闭时跳过下拉选项读取。
- 下拉选项读取异常捕获到 `diagnosticsError`，不再覆盖用例原始失败。
- attachment 自身异常单独记录 `[AI_CHAT_DIAGNOSTICS_ATTACH_FAILED]`，不抛出覆盖原始失败。
- 已收集的路由计数、网络请求/响应和浏览器错误仍尽可能附加。

## 基线与验收

- Admin main：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`
- compare：ahead 4 / behind 0。
- exact-head Push workflow：未检索到。
- Playwright：NOT_RUN。
- 未创建 PR、未合并、未部署。

## 后续

执行该 spec 的真实 Playwright 用例，优先检查诊断附件是否在 Provider List 路由未命中、Provider Models 路由未命中、页面异常/关闭等失败路径下保留；之后根据路由命中与请求状态修复真实问题，不放宽断言。
