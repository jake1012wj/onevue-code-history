# 2026-12-17 权限审计追加记录（PR #550 首轮失败归因与新 SHA 重验）

## 前端 PR #550

- PR：https://github.com/jake1012wj/onevue-admin/pull/550
- 分支：`test/authz-menu-audit-tree-runtime-20261217`
- Base：PR #549 head `424b7b3f2647e2f8502be7f393c2f6b5b45a74e4`

### 首轮 workflow 49911183222（frontend-ci #3454）

- 旧 HEAD：`a142023f205b3db5df14659fddc88cfcb3a656d7`
- TypeScript project references：SUCCESS。
- Full repository lint audit：SUCCESS。
- Changed quick-sampler ESLint：SUCCESS。
- Admin page guard syntax：SUCCESS。
- Admin page standard guard：FAILURE，127 tests / 125 pass / 2 fail。
- 新增的 5 项 `menu-audit-tree-runtime.test.mjs` 全部 PASS。
- 两项失败为旧源码契约过时：
  - 仍要求 `const roots`、`orphanItems` 必须存在于 `MenuAuditPage.tsx`；
  - 仍要求 `visited`、`ancestors` 循环保护变量直接写在页面组件文件；
  - 但本次重构已把算法抽到页面实际调用的 `menuAuditTree.mjs`。
- 失败性质：测试契约位置未随重构更新，不是新增运行时行为测试失败。
- 已修改 `tools/menu-audit-page-catalog-contract.test.mjs`：
  - 断言页面调用 `buildMenuAuditTree` / `collectMenuAuditAncestors`；
  - 结构检查改为针对 `menuAuditTree.mjs`；
  - 运行时逻辑仍由新增 5 项 Node 测试直接覆盖。
- 修复 commit：`da46636ac301edee93d9ea24573c283917297b57`。

### 新 SHA workflow 49911500714（frontend-ci #3456）

- 新 HEAD：`da46636ac301edee93d9ea24573c283917297b57`
- 最新 Job 状态：
  - Admin page standard unit tests：QUEUED，Job `153825683646`。
  - Changed admin page standard：QUEUED，Job `153825683984`。
  - Typecheck and build：QUEUED，Job `153825684102`。
- 新 SHA 尚无测试结果，全部保持 QUEUED / NOT_VERIFIED。
- PR 评论：`7786611782`（运行时测试初次派发），`7786650927`（首轮失败归因和修复）。
- PR #550 保持 Draft / 未合并。

## 其他持续阻断

- PR #549 workflow `49910026112` 两组认证 E2E 都因 Actions Variable `E2E_PROXY_ORIGIN` 为空而预检失败，业务用例全部 skipped。
- 后端 PR #2010 workflow `49908549927`：单测 3122 / 0 failures / 0 errors / 5 skipped；PostgreSQL 与 Alert security Job 仍 QUEUED。
- 后端 PR #2009 workflow `49907873812`：安全 Smoke、单测、PostgreSQL 三个 Job 仍 QUEUED。
- 真实同租户、同 revision 菜单快照未提供，生产 MENU/BUTTON/parentId/role grants 仍 NOT_VERIFIED。

## 下一步

1. 跟踪新 SHA `da46636ac301edee93d9ea24573c283917297b57` 的 workflow `49911500714`，确认 127 项测试与新运行时用例是否全部通过。
2. 如新 run 再失败，按新日志定位，不将旧 SHA 结果套用。
3. 继续要求仓库维护者配置有效 `E2E_PROXY_ORIGIN` 后重跑认证 E2E。
4. 跟踪后端 PostgreSQL 与安全队列；补 HTTP WebTestClient 与双租户数据库证据。
5. 取得真实菜单快照后逐项核验页面操作→BUTTON→MENU parentId→API授权→角色授权关系。
6. 所有 PR 保持 Draft，未经完整证据不合并，不修改生产授权数据。

## 总体结论

菜单审计树真实运行时测试已在首轮 CI 实际执行并 5 项全部通过；首轮总单测因两项旧源码位置断言过时而 125/127。断言已修复并以新 SHA 重新派发 workflow `49911500714`，当前三个 Job 排队，尚未完成验收。前端认证 E2E 与后端 PostgreSQL/安全验证仍受环境配置或队列阻断；生产菜单按钮挂载仍 NOT_VERIFIED。
