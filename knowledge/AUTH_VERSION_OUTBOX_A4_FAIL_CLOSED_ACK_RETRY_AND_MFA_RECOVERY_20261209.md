# 认证版本 Outbox A4：登录 fail-closed、主库路由与 ACK 重试验收边界（2026-12-09）

## 本轮代码基线

- Backend 仓库：`jake1012wj/onevue-webflux`
- PR：[#1582](https://github.com/jake1012wj/onevue-webflux/pull/1582)
- 分支：`fix/auth-version-login-projection-rebased-20261209`
- 当前记录 HEAD：`1dac7dadea12e4cfa721107b2a76cd35f991d2ab`
- Base：`4a9921b755696e21271df192d033cfd169c3128a`
- PR 状态：OPEN / DRAFT；不合并、不部署。

## 已落地的源代码变化

1. `AuthServiceImpl.authenticate` 在密码校验之后拒绝 null、0 或负数 `authVersion`，不再将缺失值补成 1。
2. `authenticateExternal` 先读取用户，再通过 `UserService.findAuthVersion` 重新取得数据库权威版本并覆盖用户对象版本，防止从只读副本取得的旧用户对象版本被签入 JWT。
3. `UserServiceImpl.findByUsername` 和 `findAuthVersion` 显式使用 `DsContext.with("master")`；认证版本查询还拒绝非正数。
4. `AuthVersionStore.set` 对非法 userId/version fail-closed，再调用 Redis Lua 单调投影。
5. `AuthVersionOutboxWorker` 区分 Redis 投影失败、PostgreSQL ACK 失败和租约丢失。Redis 投影成功但 `markDelivered` 失败时按 `OUTBOX_ACK_FAILED` 安排重试。
6. 测试覆盖登录缺失版本、外部登录非法版本、外部登录读取最新版本、投影参数非法、Redis 成功后 ACK 失败重试。

## 测试断言加固经验

最初的主库测试使用 `context.getOrDefault("ds", "master")`。这类断言存在假阳性：即使服务没有显式设置数据源，也会因为默认值而通过。

已改为：
- 在调用链上游主动注入 `ds=slave`；
- 在 Repository 的 `Mono.deferContextual` 中断言 `context.hasKey("ds")`；
- 再断言 `context.get("ds") == "master"`。

这才验证了服务主动覆盖继承的副本上下文，而非只验证缺省行为。后续所有“必须走主库”的响应式数据源测试均应采用此模式。

## 当前精确验收证据

- 最新 HEAD：`1dac7dadea12e4cfa721107b2a76cd35f991d2ab`。
- 对该 SHA 查询 `pull_request` workflow runs：空数组。
- Commit Status：`pending`，`total_count=0`，没有已发布的状态检查。
- Run #9632（ID `48289491262`）属于旧 SHA `b42ba7a7d63056fbe75f1f10af907c1bcf950731`，已取消；不得把它计入当前 HEAD 验收。
- Maven Unit、PostgreSQL Integration、Flyway V291、Auth/Gateway E2E：当前精确 HEAD 均为 NOT_RUN。
- Backend workflow `.github/workflows/backend-ci.yml` 支持 `workflow_dispatch`，输入 `expected_sha` 必填。手动触发时必须核对 Runner checkout 的 SHA 与本记录 HEAD 完全相等。
- GitHub 工作流触发不应被推测为成功；如果当前提交没有关联 Run，保留 NOT_RUN，并使用显式 SHA 的手动验收流程。

## 尚未关闭的安全缺口

### MFA 管理员重置恢复

当前顺序为：校验管理员 step-up → 创建撤权状态记录（若 RevocationStatusStore 可用）→ DB 事务记录 auth_version + Outbox → 主库读回版本 → Redis 即时投影 → 删除目标 Session → 重置 MFA → 发布撤销状态。

仍存在跨系统恢复缺口：如果 Outbox 已提交且 Redis 即时投影成功，但删除 Session 或 MFA reset 随后失败，Outbox Worker 只负责认证版本投影，不能恢复 MFA 重置剩余步骤。若 Redis 即时投影失败，Outbox Worker 恢复投影后也不会自动继续 Session 删除/MFA reset。

需要设计独立持久化 MFA reset operation 状态机，至少包含：
- 稳定的 operation/idempotency key；
- 操作人、目标用户、原因和 step-up 证明关联（不得保存 TOTP 明文）；
- PENDING / AUTH_VERSION_RECORDED / SESSION_REVOKED / MFA_RESET / COMPLETED / FAILED_RETRYABLE / FAILED_TERMINAL 等可审计状态；
- 每一步幂等执行与租约 fencing；
- 恢复 Worker 能从已持久化状态继续执行，而不是重复递增 auth_version；
- 对管理员接口明确返回处理中/可恢复状态；
- 失败注入覆盖 DB commit、Redis projection、Session deletion、MFA reset、状态 ACK 和重复请求。

不要把 RevocationStatusStore 的 WebSocket 发布状态当作 MFA 操作状态机；两者语义不同。

### Outbox PostgreSQL ACK 窗口

已增加单元测试：Redis projection 成功、PostgreSQL `markDelivered` 抛错时安排 `OUTBOX_ACK_FAILED` 重试。仍需 PostgreSQL 集成测试验证：
- Redis 已推进、DB ACK 失败；
- 事件重新认领后 Lua CAS 不回退；
- 第二次 ACK 成功后状态为 DELIVERED；
- claim token 过期/替换后旧 Worker 不得 ACK；
- 多 Worker `FOR UPDATE SKIP LOCKED` 不重复获得同一有效租约。

## 其他并行验收状态（2026-12-09）

### Admin PR #420 合并后的 Run #2947

- Run ID：`48280197524`
- 基础检查：Changed admin page standard、Admin page standard unit tests、Typecheck and build 均 PASS。
- Authenticated AI Dev isolation E2E：仍在执行；Runner 初始化、checkout、Node、凭证检查、依赖安装、Chromium 安装、前端启动和登录预检已 PASS；导航/配置/MCP grant 测试 IN_PROGRESS，需求分析和竞态测试 PENDING。
- Authenticated AI Studio and video E2E：QUEUED。
- 不得把登录预检 PASS 当作整组 E2E PASS；测试必须使用独立 BrowserContext/storageState，不得刷新真实用户浏览器会话。

### Ops PR #131

- HEAD：`769f26ddb18d23f648be4b39a13596757dbac096`
- Run #1522 ID：`48285588596`，attempt 2，四个 Job 均 FAILURE。
- Job logs 返回 `BlobNotFound`，无可审查步骤输出；不能据此归因到 Compose 业务变更。
- 开发/生产 Compose 配置解析、多 Auth 实例租约/重投/死信运维验证仍 NOT_RUN；不部署。

## 下一批执行规则

1. 避免连续逐文件小提交造成每个中间 SHA 的 CI 被取消或排队；先完成一个相关修复批次，再形成可验收 HEAD。
2. 每次验收以 PR 最新 HEAD 精确 SHA 为准；旧 SHA Run 一律不继承。
3. 当前 Backend HEAD 应优先触发显式 expected_sha 验收，再按实际失败修复。
4. MFA reset operation state machine 是下一项独立安全设计，不要在缺少幂等/恢复设计时直接做半成品实现。
5. 所有验收报告写明 branch、40 位 SHA、run/attempt、Job、命令、退出码、测试数、失败摘要和日志位置；缺失证据标 NOT_RUN / NOT_VERIFIED。
