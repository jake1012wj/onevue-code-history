# V290 认证版本 Outbox 消费者与 Redis 单调投影实施设计（Draft，2026-12-09）

## 1. 文档状态与边界

- 状态：**Draft / 待架构、安全与数据库评审**。
- 本文是实施设计，不代表已批准改变生产认证行为。
- 本文不修改 V290 表结构，不改变第一阶段 user-global `auth_version` 语义。
- `tenant_id` 仅记录触发变更的租户上下文，不是 tenant-scoped 版本键。
- 不把 Redis 投影成功等同于数据库事务提交；不把异步 Outbox 等同于即时撤权。
- 不复用 `onevue-fencing` 的阻塞式 `JdbcTemplate` 消费者作为实现模板。

基线：
- Backend main：`a434debf855c0fbf4e0924eb4d78a563adf7502f`
- V290 migration：`onevue-system/src/main/resources/db/migration/V290__auth_version_transactional_outbox.sql`，blob `3722b4514304f70b00c0789058163e8193268d5f`
- `AuthVersionStore`：blob `fadc9e8f83d36b7b870e56533dc07dc4b4d3103e`
- Gateway `AuthVersionFilter`：blob `f32f0fd3218a630613f47ad3a7faaf0a33034b7b`
- 当前主线 Git tree 尚未发现消费 `onevue_auth_version_outbox` 的生产 Worker/Dispatcher。

## 2. 当前契约与已知边界

V290 表包含：
- 身份：`event_id`、`user_id`、`auth_version`、`tenant_id`、`event_type`、`aggregate_key`；
- 状态：`PENDING`、`CLAIMED`、`RETRY`、`DELIVERED`、`DEAD`；
- 重试/租约：`attempt_count`、`available_at`、`claimed_by`、`claim_token`、`claimed_until`；
- 结果：`delivered_at`、`last_error_code`、时间戳；
- 唯一约束：`UNIQUE(user_id, auth_version)`；
- 触发器约束事件身份不可变、状态迁移、租约字段、attempt_count 和 DELIVERED 终态。

数据库 `onevue_user.auth_version` 是权威版本。Redis key 当前约定为：

```text
onevue:auth:user:auth-version:{userId}
```

现有 `AuthVersionStore.set/bump` 只写 Redis（`bump` 为 Redis INCR），不是数据库权威版本递增，也没有写 V290 Outbox。迁移到 DB 权威模型前必须审计其全部调用方、登录签发、缓存预热和回滚路径；禁止直接删除或改变旧 API 语义。

## 3. 目标组件边界

建议在认证/授权基础设施中提供以下独立组件，最终模块归属需架构评审：

1. **OutboxClaimRepository（R2DBC）**：只负责领取、续租、确认、重试、死信和过期租约回收。
2. **AuthVersionProjection（Reactive Redis）**：只负责将数据库权威版本单调投影到 Redis。
3. **AuthVersionOutboxWorker**：编排批次、并发度、退避、超时、优雅关闭和指标；不承载授权业务规则。
4. **AuthVersionAuthorityReader（R2DBC）**：从 PostgreSQL 主库读取当前 `onevue_user.auth_version`，禁止从只读副本或可能延迟的缓存读取。
5. **ReconciliationJob**：可恢复 Redis 丢失/漂移；按用户分页从主库读取权威版本重建投影，不依赖历史事件仍全部保留。

所有数据库访问使用当前应用的 R2DBC `DatabaseClient` / `R2dbcEntityTemplate` 和同一连接工厂；不得在 WebFlux Worker 中引入阻塞 `JdbcTemplate`、`.block()`、手工 `.subscribe()`。认领事务应短小，Redis 网络调用不得持有数据库事务和行锁。

## 4. 认领与租约状态机

### 4.1 正常领取

单次领取在一个短 R2DBC 事务中完成：
- 选择 `PENDING/RETRY` 且 `available_at <= now()` 的事件；
- 按 `available_at, created_at, event_id` 稳定排序；
- 使用 `FOR UPDATE SKIP LOCKED` 避免多 Worker 争抢同一事件；
- 更新为 `CLAIMED`，设置 `claimed_by`、新 UUID `claim_token`、`claimed_until`，并将 `attempt_count` 精确增加 1；
- 返回完整事件与 token；
- 立即提交事务，再执行 Redis 操作。

SQL 结构示意（需按实际 R2DBC 方言/绑定方式验证）：

```sql
WITH candidates AS (
  SELECT event_id
  FROM onevue_auth_version_outbox
  WHERE status IN ('PENDING', 'RETRY')
    AND available_at <= CURRENT_TIMESTAMP
  ORDER BY available_at, created_at, event_id
  FOR UPDATE SKIP LOCKED
  LIMIT :batch_size
)
UPDATE onevue_auth_version_outbox o
SET status = 'CLAIMED',
    attempt_count = o.attempt_count + 1,
    claimed_by = :worker_id,
    claim_token = gen_random_uuid(),
    claimed_until = CURRENT_TIMESTAMP + :lease_interval,
    last_error_code = NULL,
    updated_at = CURRENT_TIMESTAMP
FROM candidates c
WHERE o.event_id = c.event_id
RETURNING o.*;
```

生产实现必须验证 PostgreSQL 对 CTE、`UPDATE ... RETURNING` 和 R2DBC 映射的兼容性，并以真实 PostgreSQL IT 证明并发领取不重复。

### 4.2 过期租约回收必须遵循 V290 触发器

V290 触发器不允许一个仍为 `CLAIMED` 的事件直接替换其 `claim_token`。因此不得使用“过期 CLAIMED 直接更新为新 CLAIMED 并换 token”的伪 fencing 方案。

回收分两步：
1. 对 `status='CLAIMED' AND claimed_until <= now()` 的事件执行条件更新：转为 `RETRY`，清空 `claimed_by/claim_token/claimed_until`，写入受控错误码（例如 `LEASE_EXPIRED`），设置可立即或退避后的 `available_at`。
2. 后续由正常领取路径从 `RETRY` 转为新的 `CLAIMED`，生成新 token，attempt_count 按触发器要求增加 1。

回收/确认/失败更新都必须携带 `event_id + status='CLAIMED' + claim_token` 条件。旧 Worker 即使晚到，也不能确认或覆盖新 Worker 的租约。

### 4.3 续租

续租只允许同一个 token 延长 `claimed_until`，不得替换 token。条件更新必须匹配 event_id、CLAIMED、claim_token；更新影响行数为 0 表示租约已丢失，Worker 必须停止对该事件进行状态确认。续租不可无限延长，应有最大处理时长和告警。

## 5. Redis 投影：数据库权威读取 + 十进制字符串单调 CAS

### 5.1 不直接把事件版本写入 Redis

消费旧事件时，Redis 可能已经包含更高版本；更重要的是 Redis key 可能因故障/清理而丢失，而数据库用户版本已推进到远高于该旧事件的值。

因此每个事件处理时：
1. 由事件取得 `user_id`；
2. 从 PostgreSQL 主库读取该用户**当前** `onevue_user.auth_version`；
3. 将这个当前权威版本投影到 Redis；
4. 确认 Redis 中的版本大于或等于本次读取的权威版本后，才允许将当前事件标记为 DELIVERED。

若用户已删除，必须按用户删除语义评审 tombstone/拒绝策略；不能将“查无用户”静默当成成功，也不能未经设计删除 Redis key 使旧 JWT 再次可用。

### 5.2 CAS 必须避免 Lua number 精度丢失

PostgreSQL BIGINT 可超过 JavaScript/Lua IEEE-754 双精度整数安全范围。Redis Lua 中 `tonumber(version)` 比较可能在大整数下丢失精度，禁止以数值转换比较 BIGINT 版本。

建议 Lua 将正整数规范化为无前导零的十进制字符串：
- 先校验仅包含数字；
- 去除前导零（保留单个 0；auth_version 正值约束意味着实际应大于 0）；
- 长度较长者更大；
- 长度相同按字典序比较；
- 仅当 incoming 大于 current 时 SET；
- incoming 等于 current 时返回幂等成功；
- incoming 小于 current 时不覆盖，返回当前更高值。

脚本在单次 Redis 原子执行中完成比较和写入。不得在应用层先 GET 再 SET，以免并发覆盖。需要对 Redis Cluster key slot、脚本缓存/重载和异常响应做集成验证。

### 5.3 DELIVERED 判定

投影脚本返回的 Redis 当前版本必须可解析且满足：

```text
redis_version >= db_authoritative_version
```

这里的比较使用同一套精确十进制字符串比较语义。只有满足条件才能标记当前事件 DELIVERED。若 Redis 已有更高版本，当前事件可视为已被更高权威版本覆盖；若 Redis 低于权威版本且脚本未成功更新，则必须 RETRY。

## 6. 事件确认、失败和死信

### 成功确认

`UPDATE ... SET status='DELIVERED', delivered_at=now(), 清空租约字段, last_error_code=NULL`，必须匹配当前 claim_token。影响行数为 0 表示 fencing 失败，记录指标并停止旧 Worker 后续动作；不能覆盖新租约。

### 失败重试

- 只允许白名单错误码写入 `last_error_code`，不存储凭证、Token、用户隐私或原始异常文本。
- `CLAIMED -> RETRY` 时清空租约字段，写入错误码与指数退避后的 `available_at`。
- 退避建议采用有上限的指数退避并加入随机抖动；具体参数由运行容量评审确定。
- attempt_count 在每次成功领取时递增，不在失败状态更新时递增。
- Redis 超时、连接异常、DB 主库不可用等可重试故障与非法事件/不可恢复约束错误必须区分。

### DEAD 与人工恢复

达到最大尝试次数或明确不可恢复条件时，条件更新为 DEAD，清空租约并记录错误码。必须有死信数量、最老事件年龄和按错误码分类的告警。

人工重放必须通过受审计的管理动作将 DEAD 转 RETRY（符合触发器允许状态迁移），保留原事件身份，不得修改 user_id/auth_version/event_id。若需要新业务事件，必须由业务事务产生新版本和新 Outbox 行。

## 7. 顺序、并发和幂等

- `UNIQUE(user_id, auth_version)` 保证每个用户版本最多一个事件。
- Redis 投影按 user_id 的 DB 当前权威版本单调 CAS，不依赖事件到达顺序。
- 不要求所有事件全局串行；可按用户或分片控制并发，但必须避免单个用户大量事件造成无界队列。
- 多个 Worker 可以重复处理同一用户的不同版本；DB 权威读取 + Redis max-CAS 保证不降级。
- DELIVERED 事件由 V290 触发器保护为不可变。
- claim_token 只 fencing Outbox 行状态更新；Redis CAS 本身以版本单调性 fencing，不依赖 claim_token 作为 Redis 值。
- 处理流程按至少一次投递设计，不能假设 exactly-once。数据库提交与 Redis 写入之间的崩溃由租约超时和重试恢复。

## 8. 即时撤权一致性：当前 Gateway 不能仅依赖异步 Worker

这是上线前必须单独决策的安全边界：

- 授权事务提交后，Outbox Worker 才能异步更新 Redis；在投影完成前，Gateway 可能仍看到旧 Redis 版本并接受旧 JWT。
- 因此“授权写入 + Outbox 同事务”解决的是事件不丢，不自动保证提交瞬间的请求撤权。
- 当前 Gateway `AuthVersionFilter` Redis 命中且版本相等就放行；只有 miss 才 fail-closed，Redis 异常返回 503。仅增加异步 Worker 会留下事务提交到 Redis 投影之间的可见窗口。
- 若产品安全要求为严格即时撤权，必须在部署前选择并证明额外机制，例如 Gateway 对版本缓存设置严格上限并在关键请求回源主库、使用带一致性证明的同步失效/写穿策略，或将敏感操作的授权决策绑定到 DB 权威版本。任何缓存 TTL 方案只能给出明确的最大撤权延迟，不可称为即时。
- Redis key 丢失/重建期间必须 fail-closed 或主库回源，不能因为旧事件投影较低版本而恢复旧 Token。
- Redis 不可用时维持当前 fail-closed/503 行为；不得改为放行。

此处需要安全负责人确认撤权 SLA（严格即时还是可接受的最大延迟），再确定 Gateway DB 回源和缓存策略。Worker 不能单独关闭该风险。

## 9. 可观测性与运维

最低指标：
- outbox_pending_count、outbox_retry_count、outbox_claimed_count、outbox_dead_count；
- oldest_pending_age_seconds、oldest_claimed_age_seconds；
- claim_batch_size、claim_conflict_count、lease_expired_count；
- projection_success/failure、projection_lag（DB 权威版本与 Redis 版本差距）；
- retry_count by error_code、dead_letter_count；
- worker_loop_lag、DB/Redis latency、R2DBC pool saturation。

日志字段：
- event_id、user_id（如合规要求需脱敏）、auth_version、worker_id、claim_token 的不可逆摘要、attempt_count、错误码。
- 不记录 JWT、密码、Redis 凭证、原始异常中可能包含的 SQL 参数和个人数据。

告警：
- DEAD > 0；
- 最老 PENDING/RETRY 超过撤权 SLA；
- CLAIMED 租约持续过期；
- Redis 投影低于 DB 权威版本；
- DB/Redis 不可用或 Worker 连续失败；
- Redis key 重建/全量校准未完成。

## 10. 故障恢复与对账

- Worker 重启：依赖租约过期回收，不需要内存 checkpoint。
- Redis 清空/故障恢复：以 PostgreSQL `onevue_user.auth_version` 为唯一权威源分页重建；在重建完成前 Gateway 必须采用 fail-closed/DB 回源策略。
- Outbox 历史归档：DELIVERED 归档策略必须保留审计所需证据；不能删除仍需重试或对账的事件。
- 对账任务比较数据库权威版本与 Redis 当前版本；Redis 小于 DB 时向上修复，Redis 大于 DB 时不得自动向下覆盖，先报警并按数据恢复策略确认。
- 用户删除：设计明确 tombstone 生命周期与 key 清理时机，确保删除前签发的 JWT 不会因 key 被删除而绕过校验。

## 11. 必需 PostgreSQL / Redis 集成验收

### PostgreSQL IT
1. 两个 Worker 并发领取同一批事件：无重复有效 claim。
2. SKIP LOCKED 在事务锁持有期间能领取其他事件。
3. claim_token 变化后，旧 Worker 的 DELIVERED/RETRY 更新影响 0 行。
4. 过期 CLAIMED 必须先转 RETRY，再由新 token 领取；验证触发器拒绝直接替换 token。
5. attempt_count 每次领取恰好 +1，失败更新不增加。
6. RETRY 到期才可领取；退避时间正确。
7. DEAD 可审计重放为 RETRY；事件身份不可修改。
8. 所有状态迁移均满足 V290 CHECK/trigger。

### Redis 集成测试
1. Redis key 不存在时正确初始化为 DB 权威版本。
2. 新版本覆盖旧版本；旧版本不能覆盖新版本。
3. 相同版本重复投影幂等。
4. 并发投影乱序最终保持最大版本。
5. BIGINT 超过 2^53、接近 BIGINT 上限时字符串比较正确。
6. Redis 超时/断连不会将事件标记 DELIVERED。
7. Redis key 被清空后，旧 Outbox 事件仍读取 DB 当前版本，不得投影旧事件版本。

### 端到端验收
1. 授权写入事务提交后 Outbox 行可见，事务回滚时无事件。
2. Worker 投影后旧 JWT 被 Gateway 拒绝，新 JWT 按新版本行为正确。
3. 明确测量提交至 Gateway 拒绝旧 Token 的最大时间窗口。
4. Redis 不可用、Worker 停机、数据库主库不可用、租约过期、重启恢复均 fail-closed。
5. File delegated Token 仍按独立 audience/purpose/scope 验证，不误入普通 API authVersion 逻辑。

## 12. 评审决策清单

- [ ] Worker 模块归属与启动/关闭生命周期。
- [ ] R2DBC 事务管理器与 DatabaseClient 是否同一连接工厂。
- [ ] 认领批量大小、租约长度、续租周期、最大尝试次数、退避上限。
- [ ] 错误码白名单与 DEAD 人工重放权限。
- [ ] Redis Lua 十进制字符串 CAS 实现与 Redis Cluster 兼容性。
- [ ] Redis 重建与用户删除 tombstone 语义。
- [ ] Gateway 撤权 SLA、DB 回源/缓存策略及最大可见窗口。
- [ ] 监控、告警、审计保留与容量压测。
- [ ] 与授权写入口统一锁序、DB auth_version 原子递增、Outbox 同事务方案联合评审。

## 13. 当前验收状态

| 项目 | 状态 |
|---|---|
| V290 schema 静态读取 | 已核对 |
| Outbox Worker 主线实现 | 未发现 |
| R2DBC Worker 实现 | NOT_RUN / 未实施 |
| Redis Lua CAS | NOT_RUN / 未实施 |
| PostgreSQL IT | NOT_RUN |
| Redis 集成测试 | NOT_RUN |
| Gateway 撤权 SLA 决策 | 待评审 |
| 本文 | Draft，未经批准不得作为运行时改造授权 |

## 14. 实施拆分建议

A. **基础 Worker PR**：R2DBC claim/lease/retry/dead 状态机 + PostgreSQL IT，不接 Gateway 行为。
B. **Redis 投影 PR**：精确十进制字符串 CAS、DB 权威版本读取、Redis 故障/乱序/大整数集成测试。
C. **恢复与可观测 PR**：reconciliation、metrics、alerts、死信运维入口。
D. **授权写入口 PR**：在锁序/授权代际评审批准后，逐个入口实现授权关系 + DB auth_version + Outbox 同事务。
E. **Gateway 一致性 PR**：在撤权 SLA 决策后设计 DB 回源/缓存策略，证明最大撤权延迟或严格即时语义。

每个 PR 独立验收；A/B/C 不得被授权写入口设计阻塞，但不能在 D/E 完成前宣称端到端撤权闭环。


## 15. V290 状态约束复核补充（2026-12-09）

再次逐项对照 V290 migration 的 CHECK 约束后，正常领取 SQL 必须显式清理上一次失败留下的 `last_error_code`：

- V290 的 `ck_auth_version_outbox_failure` 要求只有 `RETRY/DEAD` 状态允许 `last_error_code IS NOT NULL`。
- 因此 `RETRY -> CLAIMED` 时，如果领取语句只更新 status、attempt_count 和租约字段，却保留旧 `last_error_code`，整条 UPDATE 会违反 CHECK 约束并失败。
- 正常领取 SQL 的 SET 子句必须包含 `last_error_code = NULL`。这对 `PENDING -> CLAIMED` 是幂等清理，对 `RETRY -> CLAIMED` 则是必要条件。
- `CLAIMED -> RETRY/DEAD` 仍必须写入符合白名单格式的错误码；`CLAIMED -> DELIVERED` 必须清空错误码并满足 delivered_at 约束。

修订后的领取 SQL 关键片段：

```sql
UPDATE onevue_auth_version_outbox o
SET status = 'CLAIMED',
    attempt_count = o.attempt_count + 1,
    claimed_by = :worker_id,
    claim_token = gen_random_uuid(),
    claimed_until = CURRENT_TIMESTAMP + :lease_interval,
    last_error_code = NULL,
    updated_at = CURRENT_TIMESTAMP
FROM candidates c
WHERE o.event_id = c.event_id
RETURNING o.*;
```

这是与现有 V290 schema 一致性修正，不改变状态机、不改变运行时行为；Worker 实施时必须有 PostgreSQL IT 覆盖 `RETRY -> CLAIMED` 且旧错误码被清理的路径。


## 16. Worker 基础 PR 的可执行拆分与合并门禁（2026-12-09）

本节将第14节 A 批次细化为可独立审查的实现顺序。它是 Draft 验收契约，不是运行时授权。

### A1. 生产 Repository 契约

先定义并实现单一生产 Repository API，Worker 与 PostgreSQL IT 必须调用同一实现，不允许测试复制近似 SQL：

- `claimBatch(workerId, batchSize, leaseDuration)`：在短 R2DBC 事务中完成 PENDING/RETRY 领取并返回带 claim_token 的记录。
- `releaseExpiredLeases(now, limit)`：仅将过期 CLAIMED 转 RETRY，清空租约字段并写入受控错误码；不得直接更换 token。
- `renewLease(eventId, claimToken, leaseUntil)`：条件更新，返回受影响行数；0 行即失去租约。
- `markDelivered(eventId, claimToken, deliveredAt)`：仅当前 CLAIMED token 可确认。
- `markRetry(eventId, claimToken, errorCode, availableAt)`：仅当前 token 可失败重试。
- `markDead(eventId, claimToken, errorCode)`：仅当前 token 可进入死信。

方法签名最终按项目现有响应式风格评审；不得为方便测试暴露绕过状态条件的通用 update。

### A2. PostgreSQL 同源测试最小集合

每个测试使用真实 PostgreSQL 和独立连接/事务；必须通过生产 Repository 执行。至少覆盖：

1. PENDING 首次领取，状态、token、worker、租约、attempt_count 全部正确。
2. RETRY 再领取，旧 last_error_code 被清空，避免违反 `ck_auth_version_outbox_failure`。
3. 两个并发 Worker 领取同一批次，事件集合不重叠；批次不足时第二个 Worker 可领取其他未锁定行。
4. 领取事务提交前回滚，事件仍可由其他 Worker 领取，attempt_count 不产生已提交的虚增。
5. 过期 CLAIMED 先转 RETRY，再领取为新 token；触发器拒绝直接 CLAIMED 换 token。
6. 旧 token 的 renew / delivered / retry / dead 更新均影响 0 行。
7. 当前 token 可成功 DELIVERED，DELIVERED 终态不可被再次修改。
8. Redis 不可用与 PostgreSQL 状态更新失败分别注入，事件不能错误进入 DELIVERED。
9. worker 重启后租约回收可继续处理，不依赖进程内存状态。

### A3. Redis 投影 PR 的强制契约

- 事件只提供 user_id；投影值必须重新读取 PostgreSQL 主库当前 auth_version。
- Lua CAS 以十进制字符串比较，测试覆盖 2^53 附近、超过 2^53、BIGINT 上限、前导零输入、非法字符、相等、乱序并发。
- Redis 写入超时/断连/脚本错误时不得 DELIVERED。
- Redis 已有高于 DB 读取值时不得降级；Redis 缺 key 时旧 Outbox 事件仍投影 DB 当前版本。
- 测试验证返回值语义，不得仅断言 Redis key 最终存在。

### A4. 合并前必须提供的证据

每个 PR 的验收报告必须记录：精确 40 位 checkout SHA、分支、PostgreSQL/Redis 版本、实际执行命令、exit code、测试类/方法、tests/failures/errors/skipped、Surefire XML 路径、日志路径、故障注入结果。Hosted CI queued/pending 不算通过；没有运行的项目写 NOT_RUN。Artifact 上传失败必须独立记录，不得覆盖测试结论。

### A5. 与授权写入口及 Gateway 的边界

- A1/A2 Worker 可以先行实施，不等待角色锁序批准；但不允许自行创建或变更 auth_version 事件生产入口。
- A3 Redis 投影可以独立实施，但不能声称授权事务提交时立即撤权。
- D 批次授权写入口仍须等锁序/授权代际评审批准。
- E 批次 Gateway 必须基于安全负责人批准的撤权 SLA，明确缓存最大陈旧时间、DB 主库回源条件和故障时 fail-closed 行为。
- File delegated JWT audience/purpose/scope 仍走独立验证路径，不得因 Worker 改造扩大普通 API JWT audience。

### A6. 当前状态

| 工作 | 状态 |
|---|---|
| A1 生产 R2DBC Repository | NOT_RUN / 未实施 |
| A2 同源 PostgreSQL IT | NOT_RUN |
| A3 Redis Lua CAS | NOT_RUN |
| A4 证据自动汇总/归档 | 部分已有；远程 Artifact 配额阻塞 |
| D 授权写入口运行时改造 | 待评审，不批准 |
| E Gateway 撤权 SLA 实施 | 待安全决策，不批准 |



## 17. Backend 主线源码复核与实现前置门禁（2026-12-09）

本轮重新读取 Backend 默认分支源码，确认以下事实（以本节记录的 blob SHA 为准）：

| 文件 | Blob SHA | 源码事实 | 影响 |
|---|---|---|---|
| `AuthVersionStore.java` | `fadc9e8f83d36b7b870e56533dc07dc4b4d3103e` | `set` 仅 Redis SET；`bump` 仅 Redis INCR | 不是 PostgreSQL 权威版本写入器，也不产生 Outbox |
| `V290__auth_version_transactional_outbox.sql` | `3722b4514304f70b00c0789058163e8193268d5f` | 创建 Outbox 表、索引、CHECK 与状态触发器 | Schema 已有，但 migration 明确不创建消费者、不改变授权写入口 |
| Backend main | `a434debf855c0fbf4e0924eb4d78a563adf7502f` | 当前已核对基线 | 后续实现分支必须从最新主线创建并记录 checkout SHA |

### 17.1 从 V290 Trigger 推导的状态迁移矩阵

| 当前状态 | 目标状态 | 允许性 | 必须满足的条件 |
|---|---|---|---|
| PENDING | CLAIMED | 允许 | attempt_count 精确 +1；设置完整租约；last_error_code=NULL |
| RETRY | CLAIMED | 允许 | attempt_count 精确 +1；设置新 token；清除 last_error_code |
| CLAIMED | CLAIMED | 仅续租 | claimed_by 与 claim_token 不变；只延长 claimed_until |
| CLAIMED | RETRY | 允许 | 清空租约；last_error_code 非空且符合错误码格式 |
| CLAIMED | DELIVERED | 允许 | 清空租约与错误码；delivered_at 非空 |
| CLAIMED | DEAD | 允许 | 清空租约；last_error_code 非空 |
| DEAD | RETRY | 允许 | 清空租约；保留合法错误码；审计重放身份不变 |
| DELIVERED | 任意变化 | 禁止 | 终态不可变 |

注意：触发器允许 CLAIMED->CLAIMED 的租约续期，但禁止在续期时改变 claimed_by/claim_token；过期租约回收不能直接换 token。状态迁移必须按两步回收并重新领取。

### 17.2 实现前必须先解决的旧 API 兼容问题

不能直接把现有 `AuthVersionStore.bump(userId)` 改为 DB UPDATE 后仍保留 Mono<Void> 而不审计调用方。必须先列全调用点、登录签发读取点、Redis key 初始化/预热点、异常补偿和回滚路径；区分“业务事务中递增 DB 权威版本并插入 Outbox”与“登录/请求读取 Redis 投影”。在完成调用图审查前，不改旧 API、不删除 Redis INCR、不进行双写试探。

### 17.3 生产代码 PR 的明确范围边界

- A1/A2 可先实现纯 Outbox 消费 Repository 与 Worker 生命周期，不新增任何 Outbox 生产入口。
- A1/A2 必须以 V290 原表/触发器执行，禁止为测试放宽 CHECK、禁用 Trigger 或引入仅测试专用 SQL。
- A3 仅负责 DB 当前版本到 Redis 的单调投影，不承担 auth_version 递增。
- D 阶段才触及用户/角色/权限写入口；必须在锁序/授权代际方案正式批准后实施。
- E 阶段才修改 Gateway 缓存/回源语义；必须先确定可接受撤权 SLA。
- 不允许将 `AuthVersionStore.bump` 的 Redis INCR 结果当成 DB 权威版本，也不允许将 Worker 异步完成时间宣称为事务提交时刻。

### 17.4 本轮状态

本轮只完成默认分支源码复核和 Draft 契约补充，没有修改 Backend 产品代码，没有执行 Maven、PostgreSQL 或 Redis 测试。A1/A2/A3 均为 NOT_RUN；生产写入入口与 Gateway 行为维持原样。


## 18. Backend 主线真实授权写入口复核（2026-12-09，基线 SHA）

本节基于 Backend main `a434debf855c0fbf4e0924eb4d78a563adf7502f` 的递归 Git Tree 与 Blob 内容复核；以下 SHA 均为该主线对应文件的 Blob SHA。

| 文件 | Blob SHA | 复核范围 |
|---|---|---|
| `AdminServiceImpl.java` | `83ceb3835b87ab023fe4b0fc9cc1d5fea7fef0d1` | 用户状态、删除、数据权限、密码、角色分配入口 |
| `RoleServiceImpl.java` | `c5834465b981d94148bfddeb8fe50ab00a3a6aa4` | 角色权限、角色成员、角色数据范围替换 |
| `UserRepository.java` | `aa7247f48f9b9a04990569100fcbb8ebcd207c8e` | DB auth_version 更新 API |
| `AuthVersionStore.java` | `fadc9e8f83d36b7b870e56533dc07dc4b4d3103e` | Redis 版本 SET/INCR |
| `AuthVersionFilter.java` | `f32f0fd3218a630613f47ad3a7faaf0a33034b7b` | Gateway 版本校验 |

### 18.1 已确认的真实缺口

1. `AdminServiceImpl.assignRoles`：存在 `@Transactional`，但读取待分配角色后调用 `replaceRoles`；本方法没有显式锁完整旧/新角色集合及受影响用户集合，也没有在同一事务内调用 `bumpAuthVersion` 或插入 V290 Outbox。
2. `assignRolePermissions`：先读取角色成员快照，再执行角色权限替换，最后逐用户调用远程 `sessionRevoker.revokeAll`。成员快照与实际变更之间存在竞态窗口；远程撤销不是 DB auth_version/Outbox 原子提交。
3. `RoleServiceImpl.assignPermissions`：事务内锁定/校验角色并替换权限，但未看到对完整受影响用户集合的锁定、user-global 版本递增及 Outbox 插入。
4. `RoleServiceImpl.assignUsers`：事务内调用角色更新校验、检查请求用户租户成员资格并替换成员；没有先锁定完整旧成员 + 新成员集合并递增这些用户的版本/写 Outbox。空集合分支同样需要覆盖旧成员。
5. `RoleServiceImpl.assignDataDepts`：事务内替换角色数据范围，但未看到受影响用户集合的版本/Outbox闭环。
6. `AdminServiceImpl.saveUserDataPermissions`：显式事务内删除并重建用户数据范围，但没有 auth_version/Outbox。
7. `updateUserStatus`：委托 `updateUser`；停用分支先调用远程 Session revoke，再更新用户/成员资料。需把状态变更与版本事件纳入 DB 原子事务，不能把远程撤销当作版本投影。
8. `deleteUser`：先远程撤销会话，再删除租户成员/用户关系；未见同事务 auth_version/Outbox。用户最后一个租户成员被删除时尤其需要明确 user-global 版本与用户行删除的事务语义。
9. `resetPassword` / `changeOwnPassword`：先远程撤销，再保存密码和密码历史；未见同事务版本递增/Outbox。
10. `UserRepository.bumpAuthVersion(Long)` 只返回 `Mono<Integer>` 影响行数；不能提供递增后的权威版本，也不插入 Outbox。
11. `AuthVersionStore.bump(Long)` 是 Redis INCR；不能代替数据库权威版本。Gateway 当前从 Redis 读取，Redis miss fail-closed，但 Redis 仍保存旧版本时仍可能放行。

### 18.2 必须进入回归矩阵的并发交错

- 角色成员变更与角色权限变更并发：成员快照必须在保护锁下重读，不能先读快照再修改角色。
- 角色成员变更与角色数据范围变更并发：必须覆盖旧成员、新成员、交集、空集合及成员迁移。
- 两个角色同时变更且用户集合重叠：按 user_id 升序锁完整用户集合，防止反向锁序。
- 用户直接数据范围变更与角色继承权限变更并发：同一用户版本不能丢失递增。
- 密码/状态/删除与角色授权变更并发：共享 user 行锁及 user-global 版本必须有统一协议。
- 锁后集合漂移：必须整事务回滚并在新事务重试，不能在原事务中追加锁形成锁序倒置。

### 18.3 结论与实施边界

这些发现证明当前撤权闭环仍未完成，但不构成批准运行时变更。A1/A2 Worker 可独立实现，不得伪造/补发授权事件；D 阶段必须先通过锁序与授权代际评审，再一次性改造所有生产写入口。E 阶段须独立决策撤权 SLA 和 Redis 旧值窗口。

本轮没有修改 Backend 产品代码；未执行 Maven/PostgreSQL/Redis 测试，全部专项仍为 NOT_RUN。


## 19. A1 Worker 生产落点与可实施接口冻结（2026-12-09）

本节基于 Backend main `a434debf855c0fbf4e0924eb4d78a563adf7502f` 实际读取的模块 POM、Application、R2DBC 配置与参考 Worker 源码形成。这里只冻结实施边界与接口，不表示已创建产品代码。

### 19.1 模块落点结论：放在 onevue-auth，不放 onevue-system / common-database

证据：
- 根 POM 将 `onevue-auth`、`onevue-system` 分别作为独立可运行模块；当前根 POM Java source/target 为 25、Spring Boot 4.0.9。
- `onevue-auth/pom.xml` 已直接依赖 `onevue-common-database` 与 `onevue-framework`，且 `AuthVersionStore` 位于 auth 模块；认证服务本身就是 Gateway 版本检查所对应的认证运行时。
- `AuthApplication` 与 `SystemApplication` 都使用 `@SpringBootApplication(scanBasePackages = {"com.onevue"})`，因此 auth 包下的普通组件也会被 system 扫描。不能仅依赖包路径隔离 Worker。
- `R2dbcMultiDataSourceConfig` 在 common-database 提供主/从 RoutingConnectionFactory、主 DatabaseClient Bean 与基于同一个 RoutingConnectionFactory 的 Reactive R2dbcTransactionManager。Worker 必须注入现有主 DatabaseClient/事务管理器，不得自行创建第二套连接工厂或事务管理器。
- `onevue-system` 虽然包含 V290 Flyway migration 与 Migration IT，但它不是认证版本投影 Worker 的最佳运行时宿主；把 Worker 放入 system 会令撤权投影依赖管理后台服务生命周期。

因此建议生产类路径：
- `onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionOutboxRepository.java`
- `onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionOutboxWorker.java`
- `onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionOutboxWorkerProperties.java`
- `onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionRedisProjection.java`

### 19.2 防止 system 应用误启动的双门禁

由于两个应用都扫描 `com.onevue`，Worker 必须同时满足：
1. `spring.application.name=onevue-auth`；
2. `onevue.auth-version.outbox-worker.enabled=true`。

默认 enabled=false。只在 auth 服务专属部署配置显式开启；不得把开关写入所有服务共用的 Nacos common 配置。system 即使扫描到 Bean 类也必须因 application.name 不匹配而不创建 Worker。多副本 auth 可同时启用，依靠 `FOR UPDATE SKIP LOCKED` 与 claim_token 竞争，不使用单实例假设。

### 19.3 A1 Repository 最小 API 与 SQL 语义

Repository 仅处理 PostgreSQL Outbox，不触碰 Redis：
- `claimBatch(workerId, batchSize, leaseDuration) -> Flux<ClaimedAuthVersionEvent>`
- `releaseExpiredLeases(batchSize, maxAttempts) -> Mono<Integer>`
- `renewLease(eventId, workerId, token, leaseDuration) -> Mono<Boolean>`
- `markDelivered(eventId, workerId, token) -> Mono<Boolean>`
- `markRetry(eventId, workerId, token, errorCode, retryAt) -> Mono<Boolean>`
- `markDead(eventId, workerId, token, errorCode) -> Mono<Boolean>`

硬约束：
- Claim 只允许 PENDING/RETRY 到期行，`ORDER BY available_at, created_at, event_id LIMIT :batchSize FOR UPDATE SKIP LOCKED`；同一 SQL CTE 原子写 CLAIMED、attempt_count +1、新 UUID token、owner、lease。
- RETRY -> CLAIMED 必须清空 `last_error_code`，否则 V290 CHECK 会失败。
- CLAIMED -> CLAIMED 只续租，不得更换 owner/token。
- 过期租约回收先将 CLAIMED 转 RETRY（或超过 maxAttempts 时转 DEAD），清空租约并写合法错误码 `LEASE_EXPIRED`；下一轮再由 claim SQL 领取并换新 token。禁止直接 CLAIMED -> CLAIMED 替换 token。
- 每个 ack/retry/dead/renew SQL 必须同时匹配 event_id + status + worker_id + claim_token；只有当前且未过期租约可改变状态，旧 token 返回 false。
- 所有数据库方法返回 Mono/Flux；不使用 `.block()`、`.subscribe()`、JDBC、跨线程事务上下文或事务外副作用。
- 事务注解使用现有响应式事务管理器；集成测试显式以相同 RoutingConnectionFactory 构建 R2dbcTransactionManager 验证连接资源绑定。
- claimBatch 对外发出结果必须在事务提交后；禁止在未提交租约时启动投影。

### 19.4 A2 PostgreSQL 同源 IT 的数据库隔离要求

当前 `AuthVersionOutboxPostgresIT` 是 JDBC 状态机测试，不等于 R2DBC Repository 集成测试。A2 必须新增真实 R2DBC IT，并仅使用专用 `ONEVUE_IT_DB_URL`、APP_USER、APP_PASSWORD；Schema 管理账号只用于准备/检查，不能让业务 Repository 使用管理员凭据。

测试不可清空共享 Outbox 表；每例使用唯一 user_id/event_id，事务回滚或精确删除自己的事件。不得复制 AI Dev IT 中“全表 DELETE 清队列”的做法到共享认证 Outbox。

必须覆盖：
- 两个独立 Repository/Worker 并发领取同一批事件，领取集合不重叠；
- PENDING/RETRY claim，RETRY 错误码清空、attempt_count 精确 +1；
- 当前 token 续租、旧 token/错误 owner/过期租约 ack 均返回 false；
- CLAIMED -> RETRY -> 新 token CLAIMED 的两阶段过期回收；
- maxAttempts 边界转 DEAD；
- 事务中途故意抛错时状态/租约整体回滚；
- 数据库断连、Worker 重启后未过期租约等待，过期租约按规则回收；
- 原始 V290 Trigger/CHECK 保持启用，测试不得放宽约束或直接禁用 Trigger。

### 19.5 A3 投影交互的关键语义

- DB `onevue_user.auth_version` 是权威值；处理某个 Outbox 事件时从 DB primary 读取该 user 当前版本，而不是盲目将事件中的旧版本写 Redis。
- Redis 使用十进制字符串比较与 Lua 原子 CAS；禁止 JavaScript/Double/Redis 浮点比较 BIGINT。
- Redis 已有版本大于等于 DB 当前版本时视为幂等成功，不允许回退；Redis 小于 DB 当前版本时原子提升。
- Redis 故障必须令事件进入 RETRY；Redis 成功后 DB markDelivered 若失败，重试时 CAS 幂等收敛。
- 事件按 user_id 合并批次可以作为优化，但不能跳过每条事件最终 DELIVERED/DEAD 的持久状态；先以逐事件正确性实现。

### 19.6 参考代码使用边界

`AiDevWorkerStageOutboxDispatcher` 可参考 DatabaseClient + CTE + SKIP LOCKED + owner/token fencing 的编码形态；不能复制其业务状态机。AI Dev 的过期租约进入 DEAD/OUTCOME_UNKNOWN 是因为外部 Worker 可能已产生不可逆副作用；认证版本投影是可重放、单调 CAS 的幂等副作用，V290 允许 CLAIMED -> RETRY，因此认证 Worker 可按退避策略重试，语义不能混同。

### 19.7 本轮审查结论

已完成模块落点、运行时双门禁、现有 R2DBC 事务资源复用、A1 API、A2 专用数据库隔离与 A3 单调投影契约审查。尚未创建 Backend 生产类、未修改 Backend POM/配置、未运行编译或测试。A1/A2/A3 均继续标记 NOT_RUN。


## 20. A1 Repository 首个实现切片已提交（2026-12-09）

Backend Draft PR #1571：
https://github.com/jake1012wj/onevue-webflux/pull/1571

- 分支：`feature/auth-version-outbox-a1-r2dbc-repository-20261209`
- 基准：Backend main `a434debf855c0fbf4e0924eb4d78a563adf7502f`
- 当前 HEAD：`892962e70dc8cbcb346a1c6a788b9d629bcadc0b`
- 文件：`ClaimedAuthVersionEvent.java`、`AuthVersionOutboxRepository.java`、`AuthVersionOutboxRepositoryPostgresIT.java`。

实现范围：批量 SKIP LOCKED 认领、过期租约回收、续租、DELIVERED/RETRY/DEAD 状态更新；所有当前租约操作均匹配 event_id、worker_id、claim_token，并拒绝过期租约。认领先 collectList 并完成 TransactionalOperator 提交，再向调用方发出结果，避免在认领事务提交前触发投影。

IT 覆盖双 Worker 不重叠认领、RETRY 清错码并换新 token、旧 token 不能确认、过期租约达到最大次数进入 DEAD。测试使用专用 `ONEVUE_IT_DB_URL` 和 app/admin 分离凭据，仅精确删除本测试 UUID，不清空共享 Outbox 表。

安全边界：该切片不写 auth_version、不新增授权写入口、不操作 Redis、不创建调度 Worker、不启用任何服务开关、不改变 Gateway/V290 Schema。PR 保持 Draft。

验收状态：
- GitHub Actions run `48134761166` 对 SHA `892962e70dc8cbcb346a1c6a788b9d629bcadc0b` 已创建但查询时为 QUEUED，不能判 PASS。
- Maven compile / Unit / PostgreSQL IT：NOT_RUN（尚未执行本地隔离 Runner）。
- Redis / Gateway / 授权写入口集成：NOT_RUN / NOT_VERIFIED。
- 需要评审和 CI 重点核对：R2DBC PostgreSQL interval 参数绑定、SKIP LOCKED 并发、事务提交时序、V290 Trigger/CHECK 状态约束、专用数据库权限与精确清理。


## 21. A1 首轮 CI 门禁缺项定位与修复（2026-12-09）

首轮 Backend CI run `48134761166` 的 Unit Job SUCCESS；PostgreSQL Job 在第3步 `Verify PostgreSQL suite coverage` 失败。原始日志明确：
- PostgreSQL 测试类：31
- CI 显式声明：55
- 唯一缺项：`AuthVersionOutboxRepositoryPostgresIT`
- 因覆盖门禁失败，数据库依赖启动与全部 PG 测试步骤均 SKIPPED，实际 PG 测试数为0。此结果不是 Repository 测试失败，也不是通过。
- Artifact 上传失败另因 GitHub 存储配额，不能与测试结果混淆。

已修复 Backend workflow，在 V290 状态机测试后新增专用步骤，使用 `-pl onevue-auth -am` 执行 `AuthVersionOutboxRepositoryPostgresIT`，并保持统一的 `surefire.excludedGroups=` 与 `failIfNoSpecifiedTests=false` 参数。

修复提交：`325f1c21079342e3ed1ad0f5ca07d793f2cd1474`。
新 run：`48135323226`，当前 QUEUED；未完成前不得记为 PASS。

PR #1571 保持 Draft。新 run 需要进一步确认：覆盖门禁通过、R2DBC interval 参数绑定、双连接 SKIP LOCKED、V290 Trigger/CHECK、三项 PostgreSQL IT真实执行结果。若 CI 仍失败，依据新的首个失败步骤和日志修复，不得跳过门禁。
