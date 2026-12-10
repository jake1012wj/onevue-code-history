# Auth Session Generation 与现有 onevue-fencing 模块复用评估（2026-12-10）

## 结论

Backend main 已包含独立 `onevue-fencing` 模块及 PostgreSQL Fencing Store / Redis Generation Mirror 实验实现，但不能直接把它接入 BFF Session 撤权路径，也不能把已有实验测试结果当作 Auth Session generation fencing 的验收。

## 已确认的现有实现

- 根 `pom.xml` 已纳入 `onevue-fencing` Maven module。
- `FencingStore` 使用 JDBC `JdbcTemplate + TransactionTemplate`，以 PostgreSQL 作为权威，提供 lease acquire、write/delete generation CAS、Outbox 等接口。
- `FencingIdentity` 是 externalEpoch、generation、fencingToken、leaseEpoch、leaseToken 五段身份。
- `FencingRedisMirror` 使用 Lua 对 generation 做单调 CAS 镜像。
- `FencingOutboxConsumer` 当前轮询 fencing 专属 Outbox，将 generation 镜像到 Redis。
- 实验报告 `R2.8.6_FENCING_CORE_IMPLEMENTATION.md` 记载隔离 PG 下 6 项 Phase 2 测试曾 PASS；Redis mirror 报告记载 1 项 Redis CAS 测试曾 PASS。该历史证据只适用于对应 Fencing 模块和报告中的 SHA/环境，不能转移成 Auth Session 集成 PASS。
- 同一目录下 `R2.8.6_FENCING_FINAL_PROTOCOL.md` 自身标记 Design — Not Implemented — Not Tested，且仍有 PG HA/PITR BLOCKED 等约束。不同阶段报告不可混为同一完成状态。

## 为什么不能直接复用

1. Auth Session 是 R2DBC/WebFlux 链路；现有 Fencing Store 是阻塞式 JDBC。直接在响应式请求路径调用会带来线程阻塞和事务边界问题。
2. 现有 Fencing 的 tag / lease / operation journal 语义针对通用对象写入，不等同于每用户的会话代际推进。
3. Auth Session 的 Redis keys 当前为：
   - `onevue:auth:session:<id>`
   - `onevue:auth:session-pending:<id>`
   - `onevue:auth:user:sessions:<userId>`
4. 当前 Redis 配置支持 standalone、sentinel、cluster 三种模式。若 Lua 同时操作 generation key、session key、user index，Redis Cluster 必须满足同 slot；现有 key 不含共同 hash tag，直接跨 key 执行脚本可能触发 CROSSSLOT。
5. 现有 `AuthSession.version` 是会话自身版本，不是用户级 generation；不可混用。
6. Auth JWT 的 `auth_version` 是另一条 user-global 版本链；Session generation 和 JWT authVersion 需要定义互相关系，但不能未经证明合并为同一字段。

## 推荐的 Auth 专属设计边界

- 明确 generation 粒度（先以 user-global 为候选，评估跨租户会话全部失效是否符合既有语义）。
- PostgreSQL 或可证明单调的 Redis 权威源只选一个；若 PG 为权威，Redis generation 只能是可重建镜像。
- 任何 Session 创建、refresh、MFA upgrade/recovery、logoutAll、管理员 revoke，必须携带 generation 并由原子脚本/事务验证。
- generation advance 必须先于异步物理清理；旧 generation Session 即使残留也不能被 find/refresh 接受。
- Redis Cluster 需要统一 hash-tag key schema，例如以用户维度同 slot 存放 generation 与 user-session index；Session key 若仍以 sessionId 分片，必须调整索引/清理协议，不能一个 Lua 脚本跨 slot。
- 设计兼容迁移：旧 Session 无 generation 时 fail-closed 或按明确过渡规则拒绝；不得默认赋当前 generation 以恢复旧会话。
- 增加 R2DBC transaction + Redis 脚本测试：deleteAll 快照后并发 login、refresh 旧快照写回、MFA recover、Redis 部分写失败、索引 TTL、Cluster CROSSSLOT、Redis 全丢重建。

## 当前 Auth 分支状态

- MFA 恢复码 Session ID / Cookie 轮换：已在独立分支实现，尚未运行测试。
- 该修复不解决并发 refresh 在 generation 变化前后使用旧快照写回的问题。
- Auth generation fencing：仍为 DESIGN_REQUIRED / NOT_IMPLEMENTED / NOT_RUN。
