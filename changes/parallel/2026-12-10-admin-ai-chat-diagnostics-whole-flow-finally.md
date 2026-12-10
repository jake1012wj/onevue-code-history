# Admin AI Chat Provider 诊断附件覆盖整个用例流程

日期：2026-12-10

## 发现

此前 Provider Models 路由命中等待已使用 try/finally，但 Provider List 的 route-hit 等待发生在该 try 之前。若 Provider List 请求未发出或 mock 路由未命中，测试会提前失败，诊断附件仍然缺失。

## 修复

将 try/finally 外移，覆盖进入 AI Assistant 页面后的完整用例流程。以下失败均应触发诊断附件：
- AI Chat 页面不可见；
- Provider List route-hit 为零；
- 模型选择器不可见；
- Provider Models route-hit 为零；
- 后续模型选择、会话切换、消息发送或 reload 断言失败。

附件包含 Provider List/Models 命中次数、相关请求 method/URL、响应状态、requestfailed/pageerror/console error，以及当前可见下拉选项。

## 代码基线

- 仓库：`jake1012wj/onevue-admin`
- 分支：`test/admin-ai-chat-provider-catalog-diagnostics-on-timeout`
- HEAD：`b477233cf47b60da73b0b890a28d6f8f4b55c9aa`
- Admin main：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`
- Compare：ahead 3 / behind 0。

## 验收状态

- GitHub compare：已核实。
- Playwright：NOT_RUN。
- exact-head Push workflow：未检索到。
- 未创建 PR、未合并、未部署。
