# Outbox 租约丢失取消传播覆盖补强

日期：2026-12-10

## 背景

此前已覆盖续租空响应和投影总 deadline 的取消传播，但仍有两个独立分支缺少直接断言：
- 第一次续租成功、第二次续租返回 false；
- 续租请求本身永不响应，达到续租 timeout。

仅验证 Worker 返回租约续期错误，不能替代对底层投影 Publisher cancel 的观察。

## 修改

在 `AuthVersionOutboxWorkerTest` 中为上述两个场景添加 `doOnCancel` 探针，并断言取消信号确实到达投影 Publisher：
- `secondRenewalFailureMustAbortProjectionAfterEarlierSuccessfulHeartbeat`
- `renewalThatNeverRespondsMustTimeoutAndAbortProjection`

既有无 ACK / 无 RETRY 断言保留。

## 代码

- 仓库：`jake1012wj/onevue-webflux`
- 分支：`fix/auth-version-outbox-empty-renewal-fail-closed`
- HEAD：`8f3ebdf87837941a6c815c2ec559ce52ddb3e8a2`
- 相对 Backend main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde)：待 compare。

## 验收

- 静态修改检查：完成。
- Maven 单测：NOT_RUN。
- PostgreSQL / Redis 联合 IT：NOT_RUN。
- Flyway V292/V293：NOT_RUN。
- exact-head Push workflow：待查询。
- 未创建 PR、未合并、未部署。