# BFF 用户级会话 Generation Fencing 设计评审稿

> 状态：DESIGN_PROPOSAL / NOT_APPROVED。本文只定义待评审协议与验证条件，不代表已经实现，也不授权修改认证运行时代码。

## 1. 背景与已核实基线

当前 Backend main 基线：`cc8cfa7fcbc46610bd57bcebe72bc29e483cc974`。

已读取主线源码：
- `AuthSessionStore.save(AuthSession)` 没有用户级 expected-generation 参数。
- `AuthSession.version` 是单个会话的版本，不是用户级 generation。
- `RedisAuthSessionStore.save` 分步写 Session key、用户会话索引及 TTL。
- `deleteAllByUserId` 通过用户索引枚举并删除会话。
- `AuthVersionOutboxWorker` 负责 authVersion 投影和（BFF 启用时）全用户会话撤销；其成功 ACK 不等于并发创建/刷新 fencing 已建立。

因此风险是：撤销枚举与并发创建/刷新交错时，新会话可能未被本次索引快照覆盖。此处是源码推导的竞态风险，尚无本文件所附的生产复现证据。

## 2. 必须保持独立的版本域

| 版本域 | 作用 | 禁止复用 |
|---|---|---|
| JWT authVersion | 服务端认证版本投影，拒绝旧 JWT | 不作为 BFF user generation |
| AuthSession.version | 单会话刷新/更新版本 | 不作为用户级撤销代数 |
| BFF user generation | 用户全部会话创建/刷新/撤销的 fencing 代数 | 不替代以上两者 |

generation 必须单调递增；不得因 Redis key 缺失、索引丢失或缓存重建而静默回退到旧值。

## 3. 协议必须满足的安全不变量

1. 每次创建、刷新、Pending→Full 轮换、恢复会话，都必须在写入前校验调用方持有的 expected-generation。
2. 全用户撤销必须先原子推进 generation，再清理旧会话；推进成功即使清理部分失败，旧 generation 会话也必须不可读。
3. generation 校验与 session 写入必须在同一个原子边界内完成，不能采用“先 GET generation、再 SET session”的客户端多步流程。
4. find/read、refresh、内部 JWT 更新等所有会话使用入口必须验证会话记录绑定的 generation 与当前 generation 相等；校验失败 fail-closed。
5. 过期清理、索引修复、Outbox 重试不能降低 generation，也不能复活旧 generation 会话。
6. generation 缺失、损坏、类型错误或存储不可用时，不得将其解释为初始 generation 并放行；按明确的初始化/恢复流程处理。
7. generation 与会话索引必须可修复；索引不是撤销正确性的唯一安全边界。
8. 不得在 PostgreSQL 事务未提交前触发 Redis/BFF 撤销副作用；继续通过事务 Outbox 驱动跨存储撤销。

## 4. 待选实现方案（必须先验证，本文不预先定案）

### 方案 A：Redis 原子脚本 / 单用户键空间

使用 Lua 或等价原子操作完成 generation 比较、会话写入及索引维护；撤销脚本先递增 generation，再建立清理任务或删除旧代会话。

评审重点：
- Redis Cluster 下所有同一原子脚本访问的 key 必须落入同一 hash slot。
- 现有 sessionId 查找路径是否能在不引入跨 slot 操作的情况下定位用户 generation。
- 如果需要 sessionId→userId 映射，映射的创建、过期、删除和故障恢复也必须参与安全协议。
- 大量会话删除不应把单个 Lua 脚本变成无界长任务；generation 推进与后台分批清理必须分离。
- 脚本版本升级、超时、部分客户端响应丢失必须幂等。

### 方案 B：独立权威 generation 存储 + 条件写入

将 generation 放在具备 CAS/事务语义的权威存储中，由会话创建/刷新流程执行条件更新或 fencing token 检查。

评审重点：
- 每次会话写入是否引入额外网络往返和一致性窗口。
- 权威 generation 与 Redis session cache 的失效/恢复顺序。
- 多区域/多实例下的线性化保证。
- Redis 故障、权威存储故障时是否统一 fail-closed。

### 方案 C：混合方案

权威 generation 持久化，Redis 保存可验证投影；写入由权威 CAS 签发 fencing token，Redis 只接受单调 token。

评审重点：
- Outbox 投影延迟期间，旧 token 是否仍可能被接受。
- 创建/刷新与撤销之间是否存在可被利用的延迟窗口。
- Redis 恢复、投影回滚、重复事件和乱序事件的修复策略。

## 5. 需要逐一覆盖的入口与状态迁移

- 新建 Pending 会话。
- Pending→Full 会话轮换（新 sessionId）。
- 正常登录创建 Full 会话。
- refresh token 成功轮换。
- access token 续期 / 内部 JWT 更新。
- MFA 升级或认证级别变更。
- touch/lastSeen 更新。
- 单会话退出。
- 全设备退出。
- 用户禁用、删除、改密、MFA 重置、角色/权限变更触发的撤权。
- TTL 到期、孤儿索引修复、会话索引重建。

所有会话写入/更新入口必须传递并校验 generation；只在登录入口增加校验是不完整实现。

## 6. 故障与恢复矩阵

| 场景 | 必须结果 |
|---|---|
| 撤销与新建并发 | 新建只能成功在撤销前完成并被撤销，或使用新 generation 成功；不能落入旧代并存活 |
| 撤销与 refresh 并发 | refresh 使用旧 generation 时拒绝；客户端重新认证 |
| session SET 成功、索引 SADD 失败 | 不得形成可读且不可撤销的孤儿会话；读路径 generation fencing 必须拒绝或恢复索引 |
| 索引丢失 | 不得导致旧代会话重新有效；通过 generation 检查拒绝旧代 |
| Redis 重启/数据恢复旧快照 | 不得降低权威 generation；未完成一致性恢复前 fail-closed |
| 撤销后客户端响应丢失 | 重试同一撤销事件不降低 generation、不破坏新代会话 |
| Outbox 重复/乱序 | generation 只能单调推进；旧事件不能覆盖新状态 |
| Redis Cluster CROSSSLOT | 操作失败并 fail-closed；不得回退到非原子多步写 |
| 租约过期/Worker 崩溃 | Outbox 重试幂等，旧 worker 不能继续 ACK 或覆盖新代 |
| TTL 清理与索引重建并发 | 不删除新代会话，不复活旧代会话 |

## 7. 分层验收要求

### 单元测试
- generation 比较、递增、缺失/损坏处理。
- 旧 generation 写入拒绝。
- generation 不可逆降低。
- 重复撤销幂等。

### Redis 集成测试
- 使用真实 Redis；若生产支持 Redis Cluster，必须另跑 Cluster profile。
- Lua/CAS 原子性、CROSSSLOT、脚本超时、客户端响应丢失。
- session/index 部分写失败、索引丢失与重建。

### 并发压力测试
- barrier-controlled 创建 vs revoke。
- refresh vs revoke。
- Pending→Full 轮换 vs revoke。
- 多实例并发与同用户热点。
- 每轮断言：revoke 完成后任何旧 generation session 都不可读取或刷新。

### Outbox / PostgreSQL 集成测试
- PostgreSQL commit 后响应丢失。
- Redis generation 推进成功但清理失败。
- 重试、死信、租约过期、重复投递、乱序事件。
- BFF 开关关闭/开启分别验证。

### 端到端验收
- 多设备登录、退出所有设备、用户禁用、改密、MFA 重置。
- 撤销与 refresh 同时发生，确认旧 Cookie 不可恢复会话。
- 记录精确 commit SHA、配置、Redis 版本/拓扑、命令、退出码、测试数和日志路径。

## 8. 迁移、回滚与上线门禁

- 迁移前先盘点所有 AuthSessionStore 实现、调用点、序列化格式、Redis key 结构、索引和测试替身。
- 先做只读观测或 shadow 验证，不在旧写路径旁边启用半套 generation 检查。
- 需要明确旧 session 的 generation 迁移策略：强制重新登录、一次性迁移或短期双读；不得默认给旧会话赋值后直接信任。
- 回滚必须考虑 generation 已推进而代码回退的情形；不得让旧版本服务重新接受旧代会话。
- 生产启用前完成安全评审、Redis Cluster 验证、并发测试和多实例演练。
- 未满足以上条件不得打开生产 feature flag。

## 9. 评审必须回答的问题

1. 当前生产 Redis 是否为 Cluster，hash slot/key prefix 约束是什么？
2. sessionId 查找是否可以可靠获得 userId，是否有跨 slot 映射？
3. generation 的权威来源选 PostgreSQL 还是 Redis？Redis 丢失/回档如何恢复？
4. 旧 session 采用强制失效还是兼容迁移？
5. refresh、touch、withInternalJwt、withAuthLevel、Pending→Full 的完整调用链在哪里？
6. 最大单用户会话数量与全量撤销 SLA 是多少？
7. 是否允许 Redis 暂时不可用时登录/刷新？建议 fail-closed。

## 10. 当前结论

- 本文是待评审设计稿，不是实施方案批准。
- 当前不修改 `AuthSession`、`AuthSessionStore`、`RedisAuthSessionStore`、登录/刷新 Controller 或 Outbox Worker。
- 只有在上述关键问题有证据回答、协议选择完成并获用户批准后，才进入实现阶段。
- JWT authVersion、AuthSession.version、BFF user generation 继续保持三个独立版本域。
