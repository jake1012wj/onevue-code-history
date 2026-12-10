# 2026-12-10：授权撤权主线与 Gateway 验收状态刷新

## Backend 主线精确证据

- Backend main SHA：`1e88afce2bf2a07de9635efe1ac30df1092af968`。
- Push workflow Run #9750：`48488693608`，head SHA 与 main 精确匹配，最终 `completed / success`。
- Unit tests Job `148953915301`：SUCCESS；日志汇总 420 tests，0 failures，0 errors，0 skipped。
- PostgreSQL integration Job `148953915648`：SUCCESS；日志汇总 576 tests，0 failures，0 errors，1 skipped。真实 run-scoped disposable PostgreSQL + Redis 启动、迁移、清理步骤均成功。
- Alert adapter security smoke Job `148953915818`：SUCCESS。
- 新增 `AuthVersionFilterSignedJwtRedisIT`：4 tests，0 failures，0 errors，0 skipped。它覆盖真实签名 JWT、Nimbus decoder、AuthVersionFilter 与 Redis；不等同完整 Gateway SecurityWebFilterChain / route forwarding E2E。
- 以上三个 Job 现已全部 SUCCESS；纠正此前“Alert Job 仍 QUEUED”的中间状态。已通过的 4 项 Filter+Redis IT 与共享基础检查不重复执行，除非相关逻辑变更。

## PR #1607 与后续 OAuth 白名单复核

- PR #1607：CLOSED / NOT MERGED，head `be6f695a230951d8e70a7d944dbec8ac386239ed`。不重开、不修改关闭分支、不合并、不部署。
- 关闭前 Run #9749 的 Unit Job 曾在新增 IT 的 testCompile 阶段失败（cookie 参数类型及 AssertJ overload ambiguity）；该旧 SHA 失败保留为历史，不覆盖主线 Run #9750 已通过的修正结果。
- 后续 OAuth BFF 会话端点审计发现 `/auth/oauth2/authorize` 与 `/auth/oauth2/consent` 需要 BFF Session，不应被当作无会话公开白名单。PR #1609 当前 OPEN / Draft，head `672963e4cbbdc5aa4d2cf0ea058644b344249d04`，base main `1e88afce2bf2a07de9635efe1ac30df1092af968`。
- PR #1609 对应 Run #9753 / `48491248464`：Alert adapter security smoke Job `148962405451` SUCCESS；Unit Job `148962405776` QUEUED；PostgreSQL integration Job `148962405842` QUEUED。新增 OAuth 路由测试仍 NOT_RUN / NOT_VERIFIED；不得从主线 Run #9750 继承 PASS。
- PR #1609 是后续白名单审计变更，必须独立按 exact-head 验收；不将其当作 PR #1607 的重开或替代验收，也不自动合并。

## 尚未完成的授权传播工作

- Issue #1559 仍 OPEN。用户角色分配、用户数据范围变更与 JWT authVersion/会话撤销传播仍是主线待完成问题；既有场景 A 的真实 PostgreSQL Outbox 原子性 PASS 和场景 C 的 Gateway Filter+Redis PASS 只覆盖各自明确边界，不代表全部撤权入口、BFF/JWT 跨层行为完成。
- 仍需补齐授权变更入口到持久化 auth_version/outbox、Redis 投影、Gateway 旧 JWT 拒绝的端到端调用链；同时核实失败补偿、重试幂等、Redis 重建与跨租户版本语义。
- Issue #1600 的 Mobile Refresh Controller 接入、客户端 Idempotency-Key 契约和响应丢失恢复仍未完成；Store 级 16 项 Redis 测试不能代替 HTTP Controller 全链路。

## 执行边界

本次只刷新 GitHub Issue/PR/Actions Job 元数据并归档；没有本地 checkout、Maven 执行或连接 CI Redis/PostgreSQL。任何未在 exact-head Job 中实际执行的测试均保持 NOT_RUN / NOT_VERIFIED。
