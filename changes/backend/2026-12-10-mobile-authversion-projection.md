# Mobile AuthVersion Redis 投影门禁修复（2026-12-10）

## 代码范围

- Repository：`jake1012wj/onevue-webflux`
- Base：`main@b67023b6f4038da808b0b6a917c2dd6d5f4262c1`
- Branch：`fix/mobile-authversion-projection`
- Exact HEAD：`189c0022c9c7d687e273badc5b7d5b1c22281df1`
- PR：[#1599](https://github.com/jake1012wj/onevue-webflux/pull/1599)，Draft/Open。

## 根因与修复

Mobile login/refresh 均通过 AuthService 获得当前 AuthContext，但 `issue()` 原先直接 TokenService 签发并写 Refresh Token/设备索引，没有在签发前显式推进 Gateway 使用的 Redis authVersion 投影。Redis key miss 时 Gateway fail-closed 会拒绝刚签发的 Access Token。

本次：
1. MobileLoginController 注入已有 `AuthVersionStore`。
2. `issue()` 校验 userId 与 authVersion 均有效（authVersion 不可为空/小于 1）。
3. 先等待 `authVersionStore.set(userId, authVersion)` 完成，再调用 TokenService 签发。
4. 复用现有 AuthVersionProjectionStore.advance 单调推进语义，不会覆盖 Redis 中更高版本。
5. Login 和 Refresh 统一经过 `issue()`，不分叉投影行为。

## 安全边界

- 不更改 Gateway AuthVersionFilter，不放宽 JWT 校验，不允许缺版本默认值签发。
- 不解决 Refresh Token 先删除后认证/签发的恢复/并发双兑换问题；该项仍需独立原子兑换/幂等协议。
- 这不是 Redis+Gateway 联合验收，不证明运行时 Redis 投影可用。

## 验收

| suite_key | 状态 | 说明 |
|---|---|---|
| authz.mobile.authversion-projection.source-review | SOURCE_REVIEW | 检查 issue() 的 token 签发顺序与 AuthVersionStore.advance 单调语义 |
| authz.mobile.authversion-projection.compile-unit | NOT_RUN | PR 精确 HEAD checks queued，尚无实际测试结果 |
| authz.mobile.authversion-projection.redis-gateway | NOT_RUN | 真实 Redis miss/behind/ahead/failure 与 Gateway 行为未执行 |
| authz.mobile.refresh-rotation-recovery | NOT_VERIFIED | 本 PR 不涉及 refresh 轮换恢复 |

当前未发现既有 MobileLoginController 单元测试；本 PR 尚未新增 controller-level test。精确 SHA 的 Maven/JUnit 运行结果待 CI，不能把 QUEUED 记为 PASS。


## 精确 PR CI 增量结果（2026-12-10）

- PR #1599 exact head：`189c0022c9c7d687e273badc5b7d5b1c22281df1`。
- Workflow：`backend-ci` Run #9687 / ID `48375815449`，event=pull_request，head_sha 与 PR head 完全一致；实际 checkout 的 PR merge commit：`a8d93621c35ef50c9837f1c77ef41cf6081acdb6`。
- Unit tests Job ID `148560095508`：completed/success；Runner `onevue-mac-webflux-2`；命令 `./mvnw -B -ntp test`；summary `tests=2504 failures=0 errors=0 skipped=5`。Run unit tests step、OneVue model Agent tests、WAL retention regression 均 completed/success。
- Alert adapter security smoke Job ID `148560096091`：completed/success。
- PostgreSQL integration Job ID `148560096154`：仍 in_progress；当前正在 `Flyway empty/upgrade IT`，不能标记 PostgreSQL suite PASS。
- Unit diagnostics artifact 上传时遇到 GitHub Actions storage quota hit；但 Unit tests Job 最终 conclusion=success，Maven test step completed/success，artifact 上传是独立诊断步骤。无 artifact 不能反向否定 Maven 测试成功，也不能声称 artifact 已保存。
- 此 CI 只证明 PR #1599 的编译/单测范围（未有 Mobile controller 专项测试），不证明真实 Redis+Gateway 投影联动，也不证明 Refresh Token 轮换恢复。


## 完整 PostgreSQL CI 结果

- Workflow：backend-ci Run #9688 / ID `48375815449`，event=pull_request，head SHA 精确匹配 `189c0022c9c7d687e273badc5b7d5b1c22281df1`，结论 SUCCESS。
- Unit tests Job `148560095508`：`./mvnw -B -ntp test`，2504 tests / 0 failures / 0 errors / 5 skipped，SUCCESS。
- PostgreSQL integration Job `148560096154`：SUCCESS；日志汇总 `TOTAL: tests=553 failures=0 errors=0 skipped=1`，AI Dev 子集 `AI_DEV_TOTAL: tests=123 failures=0 errors=0 skipped=1`。
- PostgreSQL 完成包含 Flyway empty/upgrade、RBAC 用户/机构/菜单策略、AuthVersion Outbox 状态机、Outbox R2DBC 并发仓储、权限仓储行锁、Auth Redis session multi-instance、AI Studio/AI Dev 多项生命周期与 Outbox 套件。
- Job logs 的测试报告路径示例：`/Users/davey/actions-runner-webflux/_work/_temp/onevue-ci-reports/integration/48375815449-1/onevue-ai-dev_TEST-com.onevue.ai.dev.worker.AiDevPatchApprovalLifecyclePostgresIT.xml`；日志输出包含所有套件的独立 XML 路径。
- Workflow 全部 SUCCESS。CI 未覆盖新增 Mobile Controller 专项测试、真实 Redis+Gateway Mobile AuthVersion 联动和 Refresh Token 两阶段轮换；这些仍 NOT_RUN/NOT_IMPLEMENTED。
