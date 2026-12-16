# 2026-12-17 权限审计最新状态（前端三个门禁 Job 完成）

## 前端 PR #549

- HEAD：`424b7b3f2647e2f8502be7f393c2f6b5b45a74e4`
- Workflow：`49910026112`（frontend-ci #3453）
- Typecheck and build（Job `153820496856`）：SUCCESS。
- Admin page standard unit tests（Job `153820497640`）：SUCCESS，122 tests / 122 pass / 0 fail / 0 cancelled / 0 skipped。
- Changed admin page standard（Job `153820497830`）：SUCCESS；本 PR 检查 1 个变更页面文件，识别列表页 1、标准入口 0、特殊例外 1，门禁通过。
- Authenticated AI Studio/video E2E（Job `153821463790`）：QUEUED。
- Authenticated AI Dev isolation E2E（Job `153821463830`）：QUEUED。
- 因此目前三个静态/单测/变更文件门禁通过，但认证业务 E2E 仍无结果。
- 122 项单测日志还包含按钮/菜单源码追踪与对账类测试；这些源码测试不能证明数据库真实挂载。
- 全量页面盘点是单测 Job 中 continue-on-error 的非阻断步骤：候选92、识别列表页63、标准入口10、特殊例外8，多个历史页面尚未接入 AdminListPage。该迁移欠账需独立跟踪。
- 孤儿/循环菜单新增检查仍为源码契约，不是 buildTree 运行时行为测试；待补正常树、缺失父级、无根循环、无丢失节点和搜索防环的实际行为测试。
- 历史 E2E 代理配置失败的根因是仓库 Actions Variable `E2E_PROXY_ORIGIN` 为空；本轮两个 E2E Job 仍排队。需在 Settings → Secrets and variables → Actions → Variables 配置，不可硬编码。
- PR 评论：7786505844、7786525767、7786535622。
- PR 继续 Draft / 未合并。

## 后端 PR #2010

- HEAD：`a6082c0a67a4f03bbe2e3c4112ec111c1b17c6b7`；workflow `49908549927`。
- Unit tests：SUCCESS，3122 tests / 0 failures / 0 errors / 5 skipped；MenuAuditCatalogContractTest 3/3。
- PostgreSQL integration tests Job `153815043150`：QUEUED。
- Alert adapter security smoke Job `153815043277`：QUEUED。
- PostgreSQL 双租户隔离、软删除过滤、孤儿菜单读回、HTTP WebTestClient 授权仍 NOT_RUN/NOT_VERIFIED。
- PR 评论：7786506680。
- PR 继续 Draft / 未合并。

## 后端 PR #2009

- HEAD：`99fa86eb2e9386f225f2f9074f60a787508d40bd`；workflow `49907873812`。
- Alert adapter security smoke、Unit tests、PostgreSQL integration tests 三个 Job 仍 QUEUED。
- 评论：7786515574。
- 不重复派发等价重型 CI。

## 历史记录提交

- `b6fea6de90161a73d7e94653863bcbdbb2bf5d9c`：新增 continuation-2。
- `bf2815b1d722073dd054f7f817af16285159f8ba`：新增 continuation-3。
- 本文新增记录前端三个门禁最终状态。

## 总体结论

前端 PR #549 的 TypeScript/lint/build、122 项单测、变更文件标准检查已通过；认证 E2E 仍排队，且真实树行为测试未补。后端 #2010 只有单测通过，PostgreSQL 与安全 Smoke 仍排队；#2009 全部 Job 排队。真实同租户同 revision 菜单快照未提供，所有生产按钮挂载、BUTTON.parentId 和角色授权关系仍 NOT_VERIFIED。所有 PR 保持 Draft，不合并，不改生产数据。
