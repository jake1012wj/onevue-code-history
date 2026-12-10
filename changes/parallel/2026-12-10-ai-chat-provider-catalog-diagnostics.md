## 2026-12-10：AI Chat Provider Catalog 诊断增强候选

基于 Admin main `b48bb799e09e4ba4f8a2633bb5197e1ea0057d77` 创建独立分支：
`test/admin-ai-chat-provider-catalog-diagnostics`

提交：`86760bac0032acdf771684906a08d8276393d690`（ahead 1 / behind 0）。

文件：`e2e/ai-chat-per-conversation-model-picker.spec.ts`

新增：
- providers list / provider models route hit 计数；
- 浏览器 request / response / requestfailed 日志，记录 method、URL、HTTP status；
- pageerror / console error 记录；
- 在打开模型选择器后等待 provider models route 实际命中；
- 附加 `ai-chat-provider-catalog-diagnostics.json`，包含路由命中数、响应状态、浏览器错误及下拉 options。

诊断目标：将“下拉缺少 Local Ollama · qwen3.5:latest”拆分为请求未派发、route 未命中、响应失败、浏览器错误、options 未渲染等类别。该改动不改变产品行为，也不增加业务 timeout。

验收：exact-head push workflow 查询为空；Playwright NOT_RUN。测试仍需在配置了 E2E_USERNAME/E2E_PASSWORD 的隔离验收环境运行。
