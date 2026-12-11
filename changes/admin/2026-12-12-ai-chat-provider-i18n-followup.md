# 2026-12-12 AI Chat Provider 诊断修复与验收进展

## 背景与分工

Admin AI Chat 模型选择器 E2E 曾在等待动态模型选项时超时。生产页面源码显示 Provider registry 在组件挂载后无条件请求，成功后再逐个加载模型目录；旧实现对 registry 失败静默清空 options。因此必须分别验证页面挂载、registry 请求、model catalog 请求和选项组装，不能只延长超时。

## 并行变更

### PR #444：E2E 请求可观测性
- 地址：https://github.com/jake1012wj/onevue-admin/pull/444
- Head：`ee62f6fc5de0abfef9f8c323a725aaa65afc92a6`
- 仅修改 `e2e/ai-chat-per-conversation-model-picker.spec.ts`。
- 分别记录 Provider registry `/ai/v1/chat/providers` 和模型目录 `/ai/v1/chat/providers/chat-local/models` 请求命中情况。
- 通过请求计数、状态和 pathname 断言拆分失败层级。
- Hosted Run `48839878518` 最新查询仍为 `queued`，三个 Job 未启动；没有测试结论。

### PR #445：生产错误可见化与国际化
- 地址：https://github.com/jake1012wj/onevue-admin/pull/445
- 最新 Head：`9693a622dc83da6784cfa0b13f0a14de56b2faaa`
- 修改 `src/pages/admin/AiAssistantPage.tsx`：registry 失败展示 alert；单个 Provider 模型目录失败记录供应商名称、保留默认模型（如有）并展示部分失败提示。
- 错误提示已接入 `src/i18n/locales/zh-CN.ts` 和 `src/i18n/locales/en-US.ts`，页面通过 `useI18n().t` 参数插值，不再硬编码中文。
- 保持 API、权限语义、模型选择与默认模型回退不变。
- Hosted Run `48841316842` 查询时为 `pending`，三个 Job 均 `queued`；没有测试结论。

## 验收纪律与剩余工作

- 两条 PR 均为 Draft、未合并。Queued/Pending 不等于执行或通过。
- Local Runner：`NOT_RUN`。本轮仅通过 GitHub 仓库 API 更新分支文件，没有运行 TypeScript、构建、单测或 Playwright。
- 补充 registry 整体失败、单 Provider 模型目录失败的组件级测试，覆盖 alert 文案、默认模型保留和部分失败行为。
- Hosted Job 启动后按失败项最小定位；不要重复已成功的共享检查。
- 不将请求 mock 命中等同于真实后端集成通过。
