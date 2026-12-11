# Backend PostgreSQL 与 Admin 验收进展（Run 48827071212）

更新时间：2026-12-12

## 精确验收对象

- Backend：`jake1012wj/onevue-webflux`，Run `48827071212`，checkout SHA：`474887ef1ca3c8233e55fd3c6824d47954675960`
- PostgreSQL Job：`150146262697`
- Unit tests Job：`150146262075`
- Alert adapter security smoke Job：`150146262727`
- Admin：`jake1012wj/onevue-admin`，Run `48816391891`
- 证据来源：GitHub Actions Job/Step 状态与 PostgreSQL Job 原始日志。

## Backend PostgreSQL 验收最终结果

<badge>Hosted PostgreSQL Job：completed / success</badge>

Job `150146262697` 已完成，最终结论 `success`。步骤 1-51 和收尾步骤 101-103 全部结束成功（步骤 4、8为按条件跳过的步骤）。

核心覆盖的专项步骤包括：

- Flyway empty/upgrade、Ollama model lifecycle、Auth persistence/MFA concurrency、Tenant role isolation、PostgreSQL routing
- RBAC 用户授权、角色授权与认证版本 Outbox 同事务、机构授权、菜单数据策略
- 授权版本 Outbox 状态机、R2DBC 仓储并发、Worker + Redis 故障恢复、权限仓储行锁并发
- Auth Redis session multi-instance、Gateway JWT + Redis 认证版本过滤器、Auth Redis limiter、Mobile Refresh Token rotation
- AI Studio workflow persistence、ComfyUI runtime summary、model resource estimate review、convergence and probe fencing
- AI Dev snapshot lease and parent admission、acceptance receipt、MCP/Plugin/Vector registry、task/workspace lifecycle、patch approval/grant lifecycle
- AI Configuration Provider dual-PostgreSQL migration、AI Redis shared-state、File object staging/cleanup、run-scoped disposable database precondition
- AI Dev Worker Stage Outbox dispatcher
- AI Dev PostgreSQL XML gate regression、scheduled suite XML verification、诊断归档步骤

## 原始日志中的 AI Dev 测试汇总

AI Dev PostgreSQL suite XML gate 输出：

- 总计：123 tests
- failures：0
- errors：0
- skipped：1
- Worker Stage Outbox dispatcher：9 tests，0 failures，0 errors，0 skipped
- Patch Approval Lifecycle：25 tests，0 failures，0 errors，1 skipped
- Grant Lifecycle：24 tests，0 failures，0 errors，0 skipped
- MCP Server Registry：13 tests，0 failures，0 errors，0 skipped
- Plugin Registry：7 tests，0 failures，0 errors，0 skipped
- Vector Store Registry：7 tests，0 failures，0 errors，0 skipped
- Project Workspace Binding Lookup：3 tests，0 failures，0 errors，0 skipped
- Project Workspace Binding Store：6 tests，0 failures，0 errors，0 skipped
- Promotion Persistence：14 tests，0 failures，0 errors，0 skipped
- Test Execution Grant Issuer：2 tests，0 failures，0 errors，0 skipped
- Git Connection Status：3 tests，0 failures，0 errors，0 skipped
- Task Agent Profile Snapshot Drift：2 tests，0 failures，0 errors，0 skipped
- Task Planning Pause/Cancel：5 tests，0 failures，0 errors，0 skipped
- Task Test Design Review：3 tests，0 failures，0 errors，0 skipped

AI Dev suite XML gate回归测试：10 tests，0 failures，0 errors，结果 `OK`。Suite coverage checker输出 `SUITE_COVERAGE=COMPLETE`：扫描17个Java测试源码目录、519个测试类、33个PostgreSQL测试类、CI显式声明60个测试类，未纳入CI与声明但源码不存在的测试列表均为空。

注意：123是日志中 AI Dev PostgreSQL suite 汇总，不是整个Backend所有PostgreSQL套件的总测试数。

## Artifact 归档限制

原始日志明确报告 `Failed to CreateArtifact: Artifact storage quota has been hit`。因此：

- Job 与步骤执行成功；
- Artifact 上传没有成功；
- Run artifacts API 当前返回空列表；
- 不能声称诊断包可下载或归档成功。

PostgreSQL Job logs API 最初返回 `BlobNotFound`，随后重新读取成功，已取得上述原始日志摘要。

## Unit 与 Smoke

- Unit tests Job `150146262075`：`completed / success`。
- Alert adapter security smoke Job `150146262727`：`completed / success`。
- Smoke 同样存在 Artifact storage quota 限制；Job成功不等于Artifact成功。

## RBAC 覆盖边界

上述 RBAC/Outbox 专项步骤已 SUCCESS，是 Hosted PostgreSQL 验收进展。但仅凭步骤名称和 SUCCESS 不能证明角色权限替换与成员替换双向交错的业务竞态已覆盖。

仍需单独核实或补充真实 PostgreSQL 场景：使用真实事务代理调用生产 `assignPermissionsAndReportChange` 与 `assignUsers`，覆盖两种锁竞争顺序；观察 PostgreSQL 锁等待；断言权限 Outbox 的 affected-user 集合等于锁内成员快照；验证成员替换提交后另一事务读取新快照；覆盖失败回滚和 no-op 不发事件/不撤销 Session。

已有 `concurrentAssignmentsWaitForTheSameRoleRowLock` 证明角色行锁互斥，但锁持有方为手工 SQL `SELECT ... FOR UPDATE`，不能替代上述生产方法双向交错验收。

## Admin 最新状态

Run `48816391891`：

- Typecheck and build：`completed / success`。
- Changed admin page standard：`completed / success`。
- Admin page standard unit tests：现已 `completed / success`；步骤包含 guard syntax validation、unit tests、admin pages inventory。
- Authenticated AI Development Workbench isolation E2E：`queued`。
- Authenticated AI Studio and video E2E：`in_progress`，当前仅看到 Set up job 初始化。

不得把页面标准单测成功扩大解释为两组 Admin E2E 已通过。

## Ops 与 Local

- Ops Issue #114 仍 OPEN，要求将 core_impact 差异分类门禁落到本地验收计划生成器；尚未完成。
- Ops attempt6 四个 Job FAIL 且无 steps/logs，不能证明具体脚本已执行。停止同 SHA 无证据盲目重跑。
- Local Runner：`NOT_RUN`。本轮 Hosted Runner 名称为 `onevue-mac-webflux-2`，属于 GitHub Actions Runner；不得据此冒充用户本机 Local Runner 验收。

## 下一步

1. 将本次 Hosted PostgreSQL Job 完整 PASS 和 AI Dev 123 tests / XML gate 证据复用到同 SHA 的共享验收，不重复运行。
2. 仍需单独补齐 RBAC 双向生产竞态测试，不能以手工行锁测试替代。
3. Provider migration suite 已成功，但仍须结合生产入口源码确认有界分页、源快照身份、lease fencing、checkpoint与恢复逻辑已真正接入。
4. Admin 继续跟踪 AI Dev Workbench E2E 与 AI Studio/video E2E；不要重复派发同一队列任务。
5. Ops #114 先落实受保护路径清单与差异分类器，再恢复Runner/job初始化证据。
