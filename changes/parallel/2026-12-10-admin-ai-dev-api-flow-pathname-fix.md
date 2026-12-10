# 2026-12-10 Admin AI Dev API flow pathname matcher 实施记录

## 基线与提交

- Admin main：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`
- 分支：`fix/admin-ai-dev-e2e-pathname-matching`
- HEAD：`6a8345c628c3ad03f1aed884bf471324fabf1f19`
- 相对 main：ahead 1 / behind 0。
- PR #436 CLOSED / NOT MERGED；未创建 PR。

## 实施

文件：`e2e/ai-dev-workbench-api-flow.spec.ts`

新增 helper：

```ts
function responsePathnameEndsWith(response: import('@playwright/test').Response, suffix: string) {
  return new URL(response.url()).pathname.endsWith(suffix)
}
```

将 14 处 `response.url().endsWith(...)` 改为基于 URL pathname 匹配，覆盖 workspace-binding、runtime-config-snapshot、acceptance latest/rework、cancel、agents、workflows 等 waitForResponse 监听。

此修复避免 query string 改变完整 URL 后缀，但不替代更严格的 method/path 参数验证，也不修复 API fixture 数据本身。

## 验收边界

- exact-head push workflow 查询为空。
- Playwright：NOT_RUN。
- 仅修复响应监听器；Run #2982 其他失败（MCP 权限入口、project/session/task fixture、分页 0 行、模型请求未派发、AI Chat provider models 超时）仍需逐项证据诊断。
- 未创建 PR、未合并、未部署。
