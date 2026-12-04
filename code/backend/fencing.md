# onevue-fencing：Fencing Token 与租约写入保护

- Maven 模块：onevue-fencing
- Backend main：964229da7c01119952fe0f4b7b44790997cbb01d
- 代表文件：FencingStore.java blob fbac933a9fe02b7156d9bb541cbd9e5159d0973d
- 数据迁移：V1__fencing_token.sql
- 状态：SOURCE_RECONCILED（核心存储、身份和 Redis/outbox 组件及并发测试已定位）

## 功能范围

- FencingIdentity：承载 external epoch、generation、fencing token、lease epoch 和 lease token 的完整身份。
- FencingStore：以 PostgreSQL 事务作为正确性权威；按 tag 锁定 generation 状态、requestId 幂等获取 lease、拒绝仍有效租约、过期旧租约、分配单调 token。
- Write：校验完整 fencing 身份、generation CAS，并将操作与 outbox 记录放入事务边界。
- FencingRedisMirror：Redis 镜像/加速，不作为最终正确性权威。
- FencingOutboxConsumer：将数据库 outbox 状态传播到下游镜像。
- V1 migration：fencing token/lease/generation/epoch 等持久化基础。

## 关键语义

- requestId 重用时必须校验 tag/caller 一致；相同请求返回原获取结果，不同参数拒绝。
- 新 lease 只能在旧 lease 过期/失效后获取；token 单调递增。
- 旧持有者即使恢复运行，也必须因 token/epoch/generation 不匹配而写入失败。
- Redis mirror/outbox 消费延迟不能绕过 PostgreSQL 正确性校验。
- lease 到期、续期、删除、GC、外部 epoch 更新都必须保持事务一致性。

## 已定位的测试范围

FencingIdentityTest、FencingStoreConcurrencyTest、FencingStoreDeleteRenewTest、FencingStoreFailureTest、FencingStoreIntegrationTest、FencingStoreReadGcTest、FencingStoreStaleHolderTest、FencingOutboxConsumerTest 和 benchmark。

## 验收

并发获取、requestId 幂等、不同 caller 复用拒绝、租约过期、续期/删除竞态、stale holder 写拒绝、generation CAS、DB commit 与 outbox 原子性、Redis 延迟/失联和 epoch 轮换。当前 PostgreSQL 集成与 benchmark 未执行，NOT_RUN。
