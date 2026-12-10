# 2026-12-10：Outbox 单条认领与续租分支复核（main / branch 分层）

## 1. 精确 Git 状态

- Backend main：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`。
- 候选分支：`fix/auth-version-outbox-single-claim-safety`。
- 分支 HEAD：`13250c784a626a6e03545bc3a6d2c1d8d5773889`。
- GitHub compare：ahead 35 / behind 0；共同基点为当前 main。
- Compare 文件范围：Outbox Repository、Worker、Claimed Event、auth application.yml、Worker 单测、Repository PostgreSQL IT、Worker Redis/PostgreSQL IT、V292/V293 migration 与 MigrationTest。
- 精确 HEAD 的 push workflow 查询为空；未取得该 SHA 的 Actions 执行记录。
- 分支没有检索到关联 PR；PR #1608 已 CLOSED / NOT MERGED。不得重开、向关闭分支推送或创建替代 PR 绕过关闭决定。

## 2. main 与候选分支必须严格区分

### Backend main（仍是当前合并基线）
- Worker 仍为批量 claim（默认 batch-size=50）后 concatMap 顺序投递。
- Worker 的 deliver 主链没有调用 Repository 已存在的 renewLease。
- Repository 有 claim token、worker_id、claimed_until fencing；Redis 投影成功后才 markDelivered。
- AuthSessionStore 仍只有 save/find/delete/deleteAllByUserId/findAll，没有 generation-fenced CREATE / CAS UPDATE / REVOKE。
- RedisAuthSessionStore.save 仍执行 Session SET → user index SADD → EXPIRE；deleteAllByUserId 读取索引后逐个 DEL/tombstone/PUBLISH，再删除 user index。
- BffSessionService 当前有 5 处 sessionStore.save（源码行约 252、280、310、443、696）。refresh 在读取旧 Session、重签 JWT 后对同一 sessionId save，仍有 revoke 与 save 并发的静态竞态窗口。
- 上述竞态是源码时序推导，不是生产事故复现。

### 候选分支 fix/auth-version-outbox-single-claim-safety
- Worker 默认 batch-size=1，构造器强制 batch-size 必须为 1，直到批量续租能力完成回归验收。
- 投影期间按 leaseDuration / 3 运行 heartbeat，调用 renewLease；续租返回 false、数据库异常或续租超时都会中止当前投影，且不使用失效 token 写 RETRY/DEAD 或 ACK。
- 投影失败计数与租约过期计数分离：maxProjectionFailures 与 maxLeaseExpirations 独立配置。
- V292 新增 failure_count；V293 增加 lease_expiration_count 与状态/计数约束，避免 lease expiry 被计为 Redis 投影失败。
- Worker 单测新增批量参数拒绝、慢投影续租、续租失败/DB error/第二次续租失败/续租无响应、旧 ACK 不触发旧 token retry 等场景。
- Repository PostgreSQL IT 新增独立计数、合法/非法续租、租约过期不计投影失败、状态约束等场景。

## 3. 候选分支的剩余验收缺口

1. **没有 exact-head CI 证据**：当前 SHA 的 push workflow 查询为空；所有新增测试只能标记为测试代码已编写，运行状态 NOT_RUN / NOT_VERIFIED。
2. **Worker 续租目前只有 Mock 单测证明调用时序**：Repository 的真实 PostgreSQL IT 验证 renewLease SQL，但尚未有真实 PostgreSQL + Redis Worker IT 在慢投影期间跨租约续租的完整链路证据。
3. **V292/V293 未证明已在隔离库真实执行**：必须执行 Flyway 和 PostgreSQL IT，验证旧数据约束、触发器转换、合法 RETRY/DEAD/LEASE_EXPIRED 状态流转。
4. **heartbeat / takeUntilOther 取消语义需在实际 Reactor 版本验证**：单测已写虚拟时间场景，但当前未执行，不能从测试源码直接推断运行通过。
5. **单条认领吞吐需要量化**：batch-size=1 是保守安全策略；需观察队列深度、最老事件年龄、投影延迟、claim/ack 周期，再决定是否提升并发或改为有界并发+续租。
6. **Cookie Session fencing 未包含在该分支改动文件中**：5 个 Session save 写路径仍未获得用户 generation fence；不能将 Outbox Worker 改进等同于 Session 撤权竞态已修复。

## 4. Session fencing 目标契约（独立工作流）

- 所有会改变/新建会话的路径必须使用用户级撤销 generation。
- 新会话写入使用 CREATE-if-absent + 捕获 generation 校验。
- 对原 sessionId 的 refresh、verifyMfaSession、upgradeSession 使用 CAS UPDATE（generation + session version）。
- revokeAll 必须先推进 generation，使撤销前读取的在途写入失败；不能只删除撤销时索引中已有的 sessionId。
- MFA rotate 的新 sessionId 也必须验证 generation；随后删除旧 sessionId，删除失败仍需有明确补偿策略。
- 先确定 Redis standalone/sentinel/cluster 的生产拓扑及 key slot 设计，再选择 Lua/事务协议。不能直接使用跨 slot Lua，也不能用普通 SET NX 锁冒充 fencing。
- 需有可控并发测试：暂停 refresh 在 find 与 save 之间，执行 revokeAll，再放行 save，断言 session 不复活、索引无孤儿、tombstone/PubSub 语义符合 SLA。

## 5. 当前验收矩阵

| 项目 | 状态 |
|---|---|
| main / candidate branch 精确 compare | 已完成静态核验 |
| candidate Worker / Repository / Migration 源码回读 | 已完成静态核验 |
| candidate Worker 单测 | 测试代码已增加；NOT_RUN |
| candidate Repository PostgreSQL IT | 测试代码已增加；NOT_RUN |
| candidate Worker PG + Redis 慢投影续租 IT | NOT_RUN（尚无完整场景） |
| V292/V293 Flyway 隔离库执行 | NOT_VERIFIED |
| candidate exact-head Actions | 无运行记录 |
| main Session fencing | 未实现 |
| 生产 Redis topology / BFF 实际配置 | NOT_VERIFIED |
| 生产 Worker 运行状态与积压 SLA | NOT_VERIFIED |

## 6. 本轮执行边界

本记录来自 GitHub branch/ref/compare、源码与测试文件静态读取。没有执行 Maven、Flyway、PostgreSQL、Redis、Playwright 或本地 Runner；没有修改 Backend 产品代码；没有创建 PR、合并或部署。