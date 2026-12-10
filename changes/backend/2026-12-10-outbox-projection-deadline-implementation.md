# 2026-12-10 Outbox projection deadline 实施记录

## 分支与基线

- 基于候选 `fix/auth-version-outbox-single-claim-safety` HEAD `13250c784a626a6e03545bc3a6d2c1d8d5773889` 新建独立分支：`fix/auth-version-outbox-projection-deadline`。
- 最新提交：`513cf68bdbf4f0bbc98c1db84c0b1091cd9dc476`。
- 相对 Backend main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`：ahead 38 / behind 0。
- exact-head push workflow 查询为空；没有创建 PR。PR #1608 CLOSED / NOT MERGED，不重开、不创建替代 PR 绕过关闭决定。

## 本轮代码变化

### Worker

`AuthVersionOutboxWorker` 新增可配置投影整体时限：
- 配置：`onevue.auth.version.outbox.worker.projection-timeout`。
- 环境变量：`ONEVUE_AUTH_OUTBOX_PROJECTION_TIMEOUT`。
- 默认：`PT5M`。
- 约束：必须大于 0，最大 24 小时。
- `projectionStore.advance()` 增加 Reactor `timeout(projectionTimeout)`；超时会取消上游投影 publisher，并结束 lease heartbeat。
- 超时单独记为 `REDIS_PROJECTION_TIMEOUT`，其他投影异常仍为 `REDIS_PROJECTION_FAILED`。
- 续租失败仍保留原有 fail-closed 语义：不使用失效 claim token 写 ACK/RETRY/DEAD。
- 增加带 `@Autowired` 的配置构造器，同时保留原 7 参数构造器以兼容现有集成测试调用。

### 测试

新增 `projectionThatNeverCompletesMustBeBoundedEvenWhenLeaseRenewalSucceeds`：
- 投影 Publisher 永不返回；
- leaseDuration=30s，projection timeout=25s；
- 预期 10s、20s 各成功续租一次；
- 25s deadline 到达后投影被取消；
- 事件按 `REDIS_PROJECTION_TIMEOUT` 进入 RETRY；
- 不允许 ACK。

### 配置

`application.yml` 增加：
`projection-timeout: ${ONEVUE_AUTH_OUTBOX_PROJECTION_TIMEOUT:PT5M}`。

## 尚未验收

- Maven 单测：NOT_RUN。
- PostgreSQL Repository IT：NOT_RUN。
- Redis + PostgreSQL Worker IT：NOT_RUN。
- Reactor virtual-time 测试行为：只有测试代码，未执行，不能标记 PASS。
- V292/V293 Flyway 真实 PostgreSQL 执行：NOT_RUN。
- 生产 Nacos/env 的实际 Worker 开关、投影 deadline、Redis 拓扑：NOT_VERIFIED。
- 需要特别验证 Reactor timeout 触发后 Redis Publisher 是否按客户端实现正确取消，以及 heartbeat 是否同步取消。
- 需要真实 PG+Redis IT 覆盖慢投影续租、整体 deadline、ACK 故障幂等收敛。

## 后续

1. 在本地 runner 执行 Worker 单测与 Redis/PostgreSQL IT，记录 exact SHA、命令、退出码、测试数和日志路径。
2. 在隔离 PostgreSQL 执行 V292/V293 Flyway。
3. 验证 deadline 与业务 SLA 的关系，PT5M 是保守默认，不代表生产 SLA 已确认。
4. 在以上证据具备前，不创建 PR、不合并、不部署，不宣称 Outbox 安全闭环。
