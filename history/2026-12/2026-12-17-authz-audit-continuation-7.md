# 2026-12-17 权限审计追加记录（PR #550 CI 执行中）

## 前端 PR #550

- PR：https://github.com/jake1012wj/onevue-admin/pull/550
- 分支：`test/authz-menu-audit-tree-runtime-20261217`
- HEAD：`a142023f205b3db5df14659fddc88cfcb3a656d7`
- Base：`fix/authz-menu-audit-orphan-tree-visibility-20261217`（PR #549 head `424b7b3f2647e2f8502be7f393c2f6b5b45a74e4`）
- Workflow：`49911183222`（frontend-ci #3454）

### 最近一次状态复查

- Typecheck and build Job `153824528106`：IN_PROGRESS。
  - checkout：SUCCESS
  - Node setup：SUCCESS
  - dependency install：SUCCESS
  - TypeScript project references：SUCCESS
  - full repository lint audit：SUCCESS
  - changed-file ESLint：SUCCESS
  - admin page guard syntax：SUCCESS
  - 当前执行步骤：Test admin page standard guard。
  - 后续 menu resource tree single-load contract、BFF session expiry contract、admin page standard enforcement、Vite build 尚未执行。
- Changed admin page standard Job `153824528626`：QUEUED。
- Admin page standard unit tests Job `153824529220`：QUEUED。
- 运行时测试 `tools/menu-audit-tree-runtime.test.mjs` 尚未获得测试汇总与 exit code，状态 NOT_VERIFIED。不得因 TypeScript 与 lint 通过就记运行时测试 PASS。
- 当前观察到 TypeScript 与 lint 阶段通过，尚不能对整个 workflow 给出通过结论。
- PR #550 保持 Draft / 未合并。

## 其他阻断沿用

- PR #549 两组认证 E2E 均因 `E2E_PROXY_ORIGIN` 缺失在代理预检退出码 1，所有业务用例 skipped。
- 后端 PR #2010 PostgreSQL integration 与 Alert adapter security smoke 仍 QUEUED；单测 3122 / 0 fail / 0 errors / 5 skipped。
- 后端 PR #2009 三个 Job 仍 QUEUED。
- 生产菜单快照尚未提供；真实 MENU/BUTTON/parentId/角色授权关系仍 NOT_VERIFIED。

## 下一步

持续跟踪 workflow `49911183222` 的 typecheck/build、变更页门禁和 122 项单测任务，尤其核验新增的 5 项运行时测试是否真实执行并全部通过。若失败，按实际日志修复后重新提交新 SHA；不把旧 SHA 的结果套用到新提交。
