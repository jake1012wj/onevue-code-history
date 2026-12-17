# 2026-12-17 权限审计继续推进（CI 队列与 E2E 环境根因复核）

## 1. 前端 PR #550 新 SHA 复查

- PR：https://github.com/jake1012wj/onevue-admin/pull/550
- 分支：test/authz-menu-audit-tree-runtime-20261217
- HEAD：da46636ac301edee93d9ea24573c283917297b57
- Base：PR #549 分支，base SHA 424b7b3f2647e2f8502be7f393c2f6b5b45a74e4
- Workflow：49911500714（frontend-ci #3456）
- 最新复查三个 Job 仍 QUEUED，均无 runner steps/logs：
  - Admin page standard unit tests：153825683646
  - Changed admin page standard：153825683984
  - Typecheck and build：153825684102
- 未重新派发等价 CI，避免重复消耗 Runner。
- 旧 SHA a142023f205b3db5df14659fddc88cfcb3a656d7 的首轮结果为 127 tests / 125 pass / 2 fail；新增 5 项运行时测试全通过，2 项失败为旧源码契约位置断言过时。
- 修复提交 da46636ac301edee93d9ea24573c283917297b57 已更新旧契约并重新触发 CI，但新 SHA 结果仍 NOT_VERIFIED。
- 最新队列复查评论：7786669944。
- PR 保持 Draft。

## 2. 前端认证 E2E 环境变量根因确认

从 main 的 .github/workflows/frontend-ci.yml 复核：
- authenticated-e2e job 的 E2E_PROXY_ORIGIN 来源明确为 vars.E2E_PROXY_ORIGIN，即仓库 Actions Variables，不是 Secret。
- workflow 在代理变量为空时立即退出，错误提示要求在仓库 Actions Variables 配置。
- 需要仓库维护者在 GitHub：Settings → Secrets and variables → Actions → Variables 配置 E2E_PROXY_ORIGIN 为真实、可从 onevue-mac self-hosted runner 访问的集成后端地址。
- 同时认证用例还依赖以下 Actions Secrets：E2E_USERNAME、E2E_PASSWORD、E2E_NON_ADMIN_USERNAME、E2E_NON_ADMIN_PASSWORD。
- 不猜测或写死代理地址，不读取或暴露认证凭据，不更改核心登录/OAuth逻辑。
- 旧 workflow 49910026112 的两个认证 E2E Job 在 Verify proxy configuration 步骤失败；凭据验证、Playwright安装、前端启动及业务 E2E 全部 skipped。不能把它标成业务 E2E 失败或通过。

## 3. 后端 CI 队列复查

### PR #2010 / workflow 49908549927

- Unit tests Job 153815042424：SUCCESS；已记录汇总 3122 tests / 0 failures / 0 errors / 5 skipped。
- PostgreSQL integration Job 153815043150：仍 QUEUED。
- Alert adapter security smoke Job 153815043277：仍 QUEUED。

### PR #2009 / workflow 49907873812

- Alert adapter security smoke 153812585076：仍 QUEUED。
- Unit tests 153812585823：仍 QUEUED。
- PostgreSQL integration 153812585952：仍 QUEUED。

上述队列均无 runner steps/logs/exit code，不能视为测试通过。未重复启动等价 CI。

## 4. 生产菜单数据核验边界

- 审计目录后端查询已修复为 tenant-scoped 全量未删除菜单查询，能够保留孤儿/异常父级关系。
- 但尚未取得同一 tenant、同一 revision 的真实菜单快照。
- 因此生产数据中所有页面按钮是否已挂载、BUTTON type=3、parentId 是否直接指向所属 MENU、权限码与 API 授权是否一致、角色授权是否保留，仍为 NOT_VERIFIED。
- 不能仅凭页面源码或 API 目录实现宣称数据库数据正确。

## 5. 下一步

1. 跟踪 #550 workflow 49911500714 三个队列 Job，完成后按新 SHA 记录 exit code、测试数、失败日志。
2. 仓库维护者配置真实 E2E_PROXY_ORIGIN 与必要认证 Secrets 后，重跑认证 E2E。
3. 跟踪 #2010 PostgreSQL / 安全 Smoke 和 #2009 全部 Job；避免重复派发同等任务。
4. 继续补后端审计目录的 HTTP WebTestClient 授权和 PostgreSQL 双租户隔离测试。
5. 获取同租户同 revision 菜单快照，逐条对账页面操作、BUTTON、MENU parentId、permission、API endpoint/controller 授权与角色授权。
6. 所有相关 PR 继续 Draft，未完成全部门禁前不合并，不改生产授权数据。

## 总体结论

本轮没有伪造验收结果：#550 新 SHA 的 3 个 Job 仍排队；后端 #2010 两项 Job 与 #2009 三项 Job仍排队。已从工作流源码确认认证 E2E 缺失的是 Actions Variable E2E_PROXY_ORIGIN，并列出需要维护者核对的四个认证 Secrets 名称。生产真实菜单挂载仍需同租户同 revision 快照，保持 NOT_VERIFIED。
