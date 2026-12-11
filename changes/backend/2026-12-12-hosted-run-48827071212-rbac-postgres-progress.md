# Backend PostgreSQL 验收进展补充（Run 48827071212）

更新时间：2026-12-12

## 精确验收对象

- 仓库：`jake1012wj/onevue-webflux`
- 工作流 Run：`48827071212`
- PostgreSQL Job：`150146262697`
- Unit tests Job：`150146262075`
- Alert adapter security smoke Job：`150146262727`
- 证据来源：GitHub Actions 最新 Job/Step 状态。Job 日志接口返回 `BlobNotFound`，不补造测试命令、测试数或日志路径。

## 已核验结果

### Unit tests

Job `150146262075`：`completed / success`。可见 AI domain/database boundary 检查、AI domain boundary regression tests、Maven 模块引用检查、Run unit tests、OneVue model Agent tests、WAL retention regression、测试摘要发布与诊断保留均成功。

### Alert adapter security smoke

Job `150146262727`：`completed / success`。`Alert adapter and render smoke`、`Publish alert smoke result`、`Preserve alert diagnostics` 均成功。此前原始日志曾报告 Artifact storage quota hit；不能据 Job 成功推断诊断 Artifact 可用。

### PostgreSQL integration tests

Job `150146262697`：最新状态仍为 `in_progress`。以下步骤均为 `completed / success`：

- Flyway empty/upgrade IT
- Ollama model lifecycle PostgreSQL IT
- Auth persistence and MFA concurrency IT
- Tenant role isolation IT
- PostgreSQL routing IT
- RBAC 用户授权 PostgreSQL 集成测试
- RBAC 角色授权与认证版本 Outbox 同事务 PostgreSQL 集成测试
- RBAC 机构授权 PostgreSQL 集成测试
- RBAC 菜单数据策略 PostgreSQL 集成测试
- 授权版本 Outbox PostgreSQL 状态机集成测试
- 授权版本 Outbox R2DBC 仓储 PostgreSQL 并发集成测试
- 授权版本 Outbox Worker PostgreSQL + Redis 故障恢复集成测试
- 权限仓储行锁 PostgreSQL 并发集成测试
- Auth Redis session multi-instance IT
- Gateway 签名 JWT 与 Redis 认证版本过滤器集成测试
- Auth Redis limiter IT
- Mobile Refresh Token rotation Redis IT
- AI Studio workflow persistence IT
- ComfyUI runtime summary PostgreSQL IT
- AI Studio model resource estimate review IT
- AI Studio convergence and probe fencing IT
- AI Dev snapshot lease and parent admission PostgreSQL IT
- AI Dev acceptance receipt PostgreSQL IT
- AI Dev MCP, Plugin and Vector registry PostgreSQL IT

当前活动步骤：`AI Dev task and workspace lifecycle PostgreSQL IT`（步骤 40，IN_PROGRESS）。

后续仍待执行：AI Dev patch approval/grant lifecycle、AI Configuration Provider dual-PostgreSQL migration、AI Redis shared-state、File object staging/cleanup、全局 Outbox 前置检查、Worker Stage Outbox dispatcher、XML gate regression 与诊断归档。

## RBAC 覆盖边界

上述 RBAC/Outbox 专项步骤已 SUCCESS，是有效的 Hosted PostgreSQL 验收进展。但仅凭步骤名称和 SUCCESS 不能证明角色权限替换与成员替换双向交错的业务竞态已覆盖。

仍需单独核实或补充真实 PostgreSQL 场景：使用真实事务代理调用生产 `assignPermissionsAndReportChange` 与 `assignUsers`，覆盖两种锁竞争顺序；观察 PostgreSQL 锁等待；断言权限 Outbox 的 affected-user 集合等于锁内成员快照；验证成员替换提交后另一事务读取新快照；覆盖失败回滚和 no-op 不发事件/不撤销 Session。

已有 `concurrentAssignmentsWaitForTheSameRoleRowLock` 证明角色行锁互斥，但锁持有方为手工 SQL `SELECT ... FOR UPDATE`，不能替代上述生产方法双向交错验收。

## 其他工作流

- Admin Run `48816391891`：Typecheck and build SUCCESS；Changed admin page standard 仍 IN_PROGRESS，但目前只显示 Set up job；Admin page standard unit tests、AI Development Workbench isolation E2E、AI Studio and video E2E 仍 QUEUED。
- Ops Issue #114 仍 OPEN，主题为核心影响差异门禁；此前 Ops attempt6 四个 Job FAIL 且无 steps/logs，不能证明具体脚本已执行。停止同 SHA 无证据盲目重跑。
- Local Runner：`NOT_RUN`。Hosted Actions 结果不得冒充本地验收结果。

## 下一步

1. 继续刷新 PostgreSQL Job，跟踪 AI Dev task/workspace、patch approval/grant、Provider 双 PostgreSQL migration、Redis 与 Worker suites。
2. 对 RBAC 双向生产竞态单独查明测试类/测试方法是否存在；没有则增加独立 PostgreSQL IT。
3. Provider 双 PostgreSQL migration IT 必须结合生产入口是否真正接入有界分页/租约/检查点判断，不能仅凭 suite 成功认定生产迁移闭环。
4. Admin 排队任务只跟踪，不重复派发相同验收。
5. Ops 先恢复 Runner/job 初始化与日志证据，再决定最小修复。
