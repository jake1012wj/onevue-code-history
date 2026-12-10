# 2026-12-10 Cookie Session fencing 协议与 Outbox 活性审查

## 精确基线

- Backend main：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- Outbox 候选：`fix/auth-version-outbox-single-claim-safety`，HEAD `13250c784a626a6e03545bc3a6d2c1d8d5773889`
- Backend #1559：OPEN。
- 本文为远端源码静态审查，不代表本地测试或生产运行验证。

## 一、Cookie Session 当前实现与竞态

### 1. 五个写入点

当前 main 的 `BffSessionService` 共有五处 `sessionStore.save()`：

| 行 | 路径 | 写入语义 |
|---:|---|---|
| 252 | confirmMfaEnrollmentRotate | 创建新 sessionId |
| 280 | verifyMfaRotate | 创建新 sessionId |
| 310 | verifyMfaSession | 原 sessionId 更新 |
| 443 | refresh | 原 sessionId 更新 |
| 696 | upgradeSession | 原 sessionId 更新 |

必须同时覆盖，不能只修 refresh。

### 2. Redis store 现有写/删序列

当前 `RedisAuthSessionStore.save()`：

1. SET Session key（带 TTL）
2. SADD user session index
3. EXPIRE user index

当前 `deleteAllByUserId()`：

1. SMEMBERS user session index
2. 对读到的每个 session key 执行 DEL
3. 写 WebSocket revoke tombstone 并 Pub/Sub
4. DEL user session index

由此存在两个不同竞态：
- stale refresh：refresh 先读取 Session；管理员撤权删除 Session；refresh 随后按相同 sessionId 执行无条件 SET，可能复活旧会话。
- index orphan：save 先 SET Session；deleteAll 在 save 的 SADD 前读取 index，漏掉该 session；save 随后 SADD；deleteAll 最后 DEL index。Session key 可能存活但不再被 user index 管理。

两者均为源码时序推断，未在 Redis 中运行复现。

### 3. 接口语义必须分离

现有 `AuthSessionStore` 只有 `save/find/delete/deleteAllByUserId/findAll`，缺少 generation 和 CAS 语义。建议重构为明确操作（命名仅作设计建议）：

- `createIfGenerationMatches(session, expectedUserGeneration)`：仅允许当前用户代际下创建新 session，必须防止 sessionId 冲突覆盖。
- `compareAndSet(session, expectedUserGeneration, expectedSessionVersion)`：仅允许当前 generation 与 session version 同时匹配时更新。
- `revokeAllAndAdvanceGeneration(userId)`：先原子推进用户 generation，再使旧代际 Session 全部失效；不能依赖仅遍历当前索引的删除来建立安全边界。
- `find` 必须验证 Session generation 与用户当前 generation 一致；索引/缓存不一致时 fail-closed。

MFA rotate 的“创建新 Session + 删除旧 Session”必须在 generation fencing 下设计失败语义，不能因旧 Session 删除失败而让两代会话长期并存。

### 4. Redis Cluster 兼容是协议前置条件

不能直接把多 key Lua 脚本视为通用方案。当前 key：
- `onevue:auth:session:<sessionId>`
- `onevue:auth:user:sessions:<userId>`

没有共同 hash tag。Redis Cluster 中跨 slot Lua/EVAL 会触发 CROSSSLOT。实现前必须读取实际生产 `onevue.redis.mode`（standalone/sentinel/cluster）与连接配置。

若采用 Lua/CAS，需要先明确：
- Session、user generation、user index 如何保证同 slot；
- 通过 sessionId 查询时如何安全定位 userId；
- locator 和主 Session 写入部分成功时如何 fail-closed 与修复孤儿 key；
- Sentinel/Standalone 与 Cluster 是否共用同一协议，还是使用不同 adapter。
不能在未知生产拓扑时选定 Lua key 结构。

## 二、Outbox Worker 候选：续租仍缺整体 deadline

候选分支已做：
- batch-size 强制为 1；
- Redis 投影期间每 leaseDuration/3 续租；
- renew false/timeout/DB error 时终止投影；
- ACK/RETRY/DEAD 使用 event_id + worker_id + claim_token + 未过期租约 fencing；
- failure_count 与 lease_expiration_count 分开统计。

但 `deliver()` 调用 `projectionStore.advance()` 没有显式整体 deadline。heartbeat 持续成功时，永不终止的投影可能无限保持 CLAIMED。应补充总 deadline，deadline 到期取消投影并停止心跳，最终按明确策略进入 RETRY/DEAD；不能让心跳无限延长业务任务。

### 必须补的测试矩阵

| 场景 | 预期 |
|---|---|
| 投影很慢但在 deadline 内完成，续租成功 | 单次 ACK，状态 DELIVERED |
| 投影永不完成，续租持续成功 | 总 deadline 取消投影，最终 RETRY/DEAD |
| renewLease 返回 false | 立即取消投影，不使用旧 token ACK/RETRY/DEAD |
| renewLease 超时或 DB error | 立即取消投影，交给过期租约回收 |
| deadline 与 ACK 并发 | 只能一个有效终态；旧 claim token 不得 ACK |
| Redis 已投影、ACK 失败 | 重试幂等，较高版本不回退 |
| 两个 Worker 抢同一事件 | 只有当前 token 可以续租和 ACK |

Migration 测试需在真实隔离 PostgreSQL 执行 Flyway，不应只断言 SQL 文本。

## 三、生产开关边界

候选 application.yml 中 BFF 默认 `onevue.auth.bff.enabled=false`；Worker 由 `onevue.auth.version.outbox.worker.enabled=true` 条件创建，配置文件未提供 true 默认值。实际 Nacos/env 未读取，因此生产是否启用均为 NOT_VERIFIED。

## 四、本轮验收状态

- 源码：远端静态读取。
- Cookie Session 并发竞态：静态推断，未运行复现。
- Outbox deadline：候选缺口，未实施。
- Maven / PostgreSQL / Redis / Flyway：NOT_RUN。
- Admin Playwright：NOT_RUN。
- 产品代码修改、PR 创建、合并、部署：均未执行。
