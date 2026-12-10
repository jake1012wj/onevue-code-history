# Outbox 空续租结果 fail-closed 修复

日期：2026-12-10

## 背景

在复核 `fix/auth-version-outbox-projection-deadline` 时发现，`leaseRenewalGuard` 对 `renewLease()` 的返回值执行 `timeout()` 后，直接依赖 `filter(renewed -> !renewed)` 判断失败。若续租 Publisher 意外返回 `Mono.empty()`，该 guard 会正常完成而不是发出错误；`takeUntilOther` 不会因此中止投影。虽然当前 PostgreSQL Repository 的 `rowsUpdated().map(...)` 正常应产生布尔值，但 Worker 边界不应依赖所有实现永远非空。

## 修改

- Worker 对续租 Publisher 增加 `defaultIfEmpty(false)`。
- 空结果按续租失败处理，与显式 `false` 一样中止投影。
- 不使用旧 claim token 写 ACK、RETRY 或 DEAD。
- 增加虚拟时间单测 `emptyLeaseRenewalMustAbortProjectionWithoutAcknowledgement`。

## 代码

- 仓库：`jake1012wj/onevue-webflux`
- 分支：`fix/auth-version-outbox-empty-renewal-fail-closed`
- HEAD：`3d67ec0446a79d69ccde41b02837b981d9e14e7d`
- Worker 修改提交：`a73c83c77232f5d3b574c1734cfae9a8e96097ac`
- 测试提交：`3d67ec0446a79d69ccde41b02837b981d9e14e7d`
- 相对 Backend main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde)：ahead 40 / behind 0。

## 验收状态

- 静态源码复核：已完成本轮检查。
- Maven 单测：NOT_RUN。
- PostgreSQL / Redis 联合 IT：NOT_RUN。
- Flyway V292/V293 真实数据库执行：NOT_RUN。
- exact-head Push workflow：未检索到记录。
- 未创建 PR，未合并，未部署。

## 后续门禁

必须在 exact HEAD 上执行 Worker 单测、PostgreSQL/Redis 集成测试和 Flyway V292/V293 实际迁移；任何未执行项继续保持 NOT_RUN。