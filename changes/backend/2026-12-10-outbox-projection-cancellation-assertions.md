# Outbox 投影取消语义测试加固

日期：2026-12-10

## 复核发现

Worker 的空续租 fail-closed 和总体 projection deadline 已分别有单测，但只验证错误分类/重试或终止结果，未直接证明取消信号传递到了 Redis Projection Publisher。对永不结束的 Publisher，取消传播是资源释放和停止无效工作的关键验收条件。

## 修改

在两个虚拟时间测试中增加 `AtomicBoolean` 取消探针：
- `emptyLeaseRenewalMustAbortProjectionWithoutAcknowledgement`：续租返回 `Mono.empty()` 后，验证投影 Publisher 收到 cancel。
- `projectionThatNeverCompletesMustBeBoundedEvenWhenLeaseRenewalSucceeds`：25 秒总体 deadline 到达后，验证投影 Publisher 收到 cancel。

原有断言仍保留：续租失败不 ACK/RETRY/DEAD；deadline 走 `REDIS_PROJECTION_TIMEOUT` RETRY，不 ACK。

## 代码

- 仓库：`jake1012wj/onevue-webflux`
- 分支：`fix/auth-version-outbox-empty-renewal-fail-closed`
- HEAD：`6ec8ffc68bf0997925995da3980766c841ff4a18`
- 相对 Backend main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`：待 compare 确认。

## 验收

- 静态代码复核：完成。
- Maven 测试：NOT_RUN。
- PostgreSQL / Redis 联合 IT：NOT_RUN。
- Flyway V292/V293 实际迁移：NOT_RUN。
- exact-head Push workflow：待查询。
- 未创建 PR、未合并、未部署。