# Backend PostgreSQL 与 Admin 验收进展（Run 48827071212）

更新时间：2026-12-12

## 精确验收对象

- Backend：`jake1012wj/onevue-webflux`，Run `48827071212`
- PostgreSQL Job：`150146262697`
- Unit tests Job：`150146262075`
- Alert adapter security smoke Job：`150146262727`
- Admin：`jake1012wj/onevue-admin`，Run `48816391891`
- 证据来源：GitHub Actions Job/Step 状态。Backend PostgreSQL Job logs API 返回 `BlobNotFound`；该 Run 当前 artifacts 列表为空，不补造测试命令、测试数或日志路径。

## Backend 最新状态

### 已完成 Job

- Unit tests Job `150146262075`：`completed / success`。
- Alert adapter security smoke Job `150146262727`：`completed / success`。此前原始日志曾报告 Artifact storage quota hit；当前 Run artifacts 列表为空，不能宣称诊断包已归档。

### PostgreSQL integration tests

Job `150146262697` 仍为 `in_progress`。以下专项步骤目前均为 `completed / success`：

- Flyway empty/upgrade IT
- Ollama model lifecycle PostgreSQL IT
- Auth persistence and MFA concurrency IT
- Tenant role isolation IT
- PostgreSQL routing IT
- RBAC 用户授权、角色授权与认证版本 Outbox 同事务、机构授权、菜单数据策略 PostgreSQL IT
- 授权版本 Outbox 状态机、R2DBC 仓储并发、Worker + Redis 故障恢复 PostgreSQL IT
- 权限仓储行锁并发 PostgreSQL IT
- Auth Redis session multi-instance、Gateway JWT + Redis 认证版本过滤器、Auth Redis limiter、Mobile Refresh Token rotation Redis IT
- AI Studio workflow persistence、ComfyUI runtime summary、model resource estimate review、convergence and probe fencing IT
- AI Dev snapshot lease and parent admission、acceptance receipt、MCP/Plugin/Vector registry、task/workspace lifecycle、patch approval/grant lifecycle PostgreSQL IT
- AI Configuration Provider dual-PostgreSQL migration IT
- AI Redis shared-state IT
- File object staging and cleanup IT
- run-scoped disposable database precondition

当前活动步骤：`AI Dev Worker Stage Outbox dispatcher PostgreSQL IT (last DB suite)`（步骤 46，IN_PROGRESS）。

后续待执行：停止 CI dependencies、发布逐套件摘要、AI Dev PostgreSQL XML gate regression、scheduled XML verification、诊断归档和清理步骤。

## RBAC 覆盖边界

上述 RBAC/Outbox 专项步骤已 SUCCESS，是 Hosted PostgreSQL 验收进展。但仅凭步骤名称和 SUCCESS 不能证明角色权限替换与成员替换双向交错的业务竞态已覆盖。

仍需单独核实或补充真实 PostgreSQL 场景：使用真实事务代理调用生产 `assignPermissionsAndReportChange` 与 `assignUsers`，覆盖两种锁竞争顺序；观察 PostgreSQL 锁等待；断言权限 Outbox 的 affected-user 集合等于锁内成员快照；验证成员替换提交后另一事务读取新快照；覆盖失败回滚和 no-op 不发事件/不撤销 Session。

已有 `concurrentAssignmentsWaitForTheSameRoleRowLock` 证明角色行锁互斥，但锁持有方为手工 SQL `SELECT ... FOR UPDATE`，不能替代上述生产方法双向交错验收。

## Admin 最新状态

Run `48816391891`：

- Typecheck and build：`completed / success`。
- Changed admin page standard：`completed / success`。
- Admin page standard unit tests：`in_progress`，目前只看到 Set up job。
- Authenticated AI Development Workbench isolation E2E：`queued`。
- Authenticated AI Studio and video E2E：`queued`。

不得把 page guard 成功扩大解释为全部 Admin E2E 通过。

## Ops 与 Local

- Ops Issue #114 仍 OPEN，要求将 core_impact 差异分类门禁落到本地验收计划生成器；尚未完成。
- Ops attempt6 四个 Job FAIL 且无 steps/logs，不能证明具体脚本已执行。停止同 SHA 无证据盲目重跑。
- Local Runner：`NOT_RUN`。Hosted Actions 结果不得冒充本地验收结果。

## 下一步

1. 跟踪 Worker Stage Outbox dispatcher、XML gate 与诊断归档，直到 Job 最终态。
2. 对 RBAC 双向生产竞态单独查明测试类/测试方法是否存在；没有则增加独立 PostgreSQL IT。
3. Provider migration suite 已成功，但仍须结合生产入口源码确认有界分页、源快照身份、lease fencing、checkpoint与恢复逻辑已真正接入；不能仅凭测试步骤名认定生产迁移闭环。
4. Admin 跟进单测与两组 E2E，避免重复派发相同任务。
5. Ops 先恢复 Runner/job 初始化与日志证据，再决定最小修复。
