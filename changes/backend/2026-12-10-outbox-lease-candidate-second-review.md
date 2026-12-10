## 2026-12-10：Outbox 租约候选二次代码审查补充

复核基线：
- Backend main：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- 候选 `fix/auth-version-outbox-single-claim-safety`：`13250c784a626a6e03545bc3a6d2c1d8d5773889`（ahead 35 / behind 0）
- 候选 exact-head push workflow 查询仍无记录。

### 已确认的改进
1. Worker 在 Redis 投影期间调用 PostgreSQL `renewLease`，续租失败/超时/数据库错误时终止当前投影，不用旧 claim token 写 ACK/RETRY/DEAD。
2. 默认并强制 batch-size=1，避免一次 claim 多条后 concatMap 排队耗尽后续事件租约。
3. V292 分离 `failure_count` 与 `lease_expiration_count`；V293 通过 CHECK + trigger 约束计数和状态转换。
4. Repository 的 renew/ACK/retry/dead 都使用 event_id + worker_id + claim_token，并校验租约尚未过期。

### 新增的候选分支缺口：投影整体时限
Worker 的 `deliver()` 对 `projectionStore.advance()` 没有显式的整体 timeout/deadline；heartbeat 只对 PostgreSQL renew 请求设置单次 timeout。若 Redis 投影 Publisher 长时间不终止、而 PostgreSQL 续租持续成功，当前事件可以无限保持 CLAIMED，租约回收器也无法接管。这是静态代码推断，不是已复现故障。

建议候选补充：
- 为一次 Redis projection 设置有限的总 deadline（与租约/运维 SLA 配套），超时后按投影失败记录；
- 确保 projection deadline 到期时取消 Redis 操作并停止 heartbeat；
- 测试“projection 永不返回但 renewLease 一直成功”的场景，验证最终进入 RETRY/DEAD 而不是无限续租；
- 真实 Redis + PostgreSQL IT 覆盖慢投影续租成功、投影总时限、续租 DB 失败、ACK 失败后幂等收敛。

### Migration/测试边界
- V292/V293 migration test 是读取 SQL 文件并断言关键字符串，不是执行 Flyway/真实 PostgreSQL migration。
- PostgreSQL Repository IT 覆盖租约过期计数、续租 fencing、过期 token 拒绝和事务回滚。
- PostgreSQL + Redis Worker IT 当前主要覆盖 ACK 故障后重试及 Redis 单调投影幂等收敛；没有完整的真实 PG+Redis 慢投影续租 IT。
- 所有测试本轮未执行，保持 NOT_RUN；不把源码中存在测试方法当成 PASS。

### Cookie Session 独立 P0
当前 main 的 `BffSessionService` 精确存在五处 `sessionStore.save()`（行 252、280、310、443、696）；`AuthSessionStore` 没有 create/CAS/generation 操作，`RedisAuthSessionStore.save()` 仍是 SET Session → SADD user index → EXPIRE index。refresh 读取后原 sessionId 写回的复活窗口仍存在。必须从接口和存储协议整体修复五个写路径，不能把 Outbox 租约修复误认为 Session fencing 已完成。

### 生产状态
Worker 仍由 `onevue.auth.version.outbox.worker.enabled=true` 条件创建；application.yml 未设置 enabled=true，实际 Nacos/env 未核实。BFF 配置默认 `onevue.auth.bff.enabled=false`；实际环境覆盖未核实。生产 Worker 是否启用与 BFF 是否启用均为 NOT_VERIFIED。
