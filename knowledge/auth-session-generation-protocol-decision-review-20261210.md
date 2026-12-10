# Auth Session generation 协议决策评审（2026-12-10）

> 状态：架构决策评审稿 / REVIEW_REQUIRED  
> 性质：基于 Backend main 精确源码的设计收敛，不是产品实现或运行时验收  
> Backend 基线：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`

## 1. 本轮新增确认

本轮重新读取并绑定以下 Backend main 文件：

| 文件 | Blob SHA | 确认事实 |
|---|---|---|
| `AuthVersionStore.java` | `f509fc5efd25c61bbfb0914bc24f88be583548c0` | 登录投影调用 `AuthVersionProjectionStore.advance`，不是普通 Redis SET；要求投影单调不回退 |
| `V290__auth_version_transactional_outbox.sql` | `3722b4514304f70b00c0789058163e8193268d5f` | JWT `auth_version` 第一阶段采用 user-global；`tenant_id` 只是事件审计上下文 |
| `BffSessionService.java` | `60133acfcee5e444c7c6ea35198713092c2007f0` | login/loginExternal 在创建 Session 前单调投影 authVersion；refresh/MFA 路径仍基于读取到的 Session 快照写回 |
| `AuthSessionStore.java` | `8ab6b5c91eb809c83315dc9604c13634ccaa0e6d` | 接口无 generation-aware create/find/CAS refresh |
| `AuthSession.java` | `07eec90e9db6f078fa7f77c41a738de0fb0b73e5` | 只有单 Session version，没有用户/租户级 generation |

结论：JWT authVersion 的 Redis 单调投影已有保护，但不能自动封住 Cookie Session 的旧快照复活；两者必须保持不同语义。

## 2. 不变量

1. JWT `auth_version`：已签发 JWT 的授权版本拒绝机制。
2. `AuthSession.version`：单个 Session 的乐观并发版本。
3. Session generation：用户/租户撤权 fencing，旧代 Session 即使物理残留也必须拒绝。

三个值不得复用、互相赋值或在代码/文档中混称。

## 3. 权威源方案比较

| 方案 | 安全性关键条件 | 主要代价/风险 | 当前判断 |
|---|---|---|---|
| PostgreSQL generation 权威 + 请求时强一致校验 | Session create/find/refresh 必须同步验证 DB 当前 generation；撤权事务推进 generation | 请求读路径增加 DB 负载；DB 不可用时 BFF Session 必须 fail-closed；跨库/跨租户事务要清晰 | 优先进入原型评估 |
| PostgreSQL 权威 + 异步 Outbox 镜像 Redis | 需要接受并量化投影延迟 | Outbox 最终一致性存在旧 Session 可被接受的窗口；不能宣称即时撤权 | 不可单独作为即时 fencing |
| Redis generation 权威 + DB Outbox/补偿 | Redis generation 推进与授权 DB commit 失败顺序、故障切换/恢复、丢失重建均须证明 | Redis 与 PostgreSQL 双系统协调复杂；Redis failover 丢失写入可能回退 | 暂不推荐直接实施 |
| 仅靠 Redis user index 清理 | 清单完整且所有写入与删除原子化 | 现有 SCAN/SET/SADD/DEL 分步协议存在竞态；Cluster key slot 约束 | 不足以构成安全 fencing |

本轮不作未经证据支持的最终权威源决策。优先原型评估 PostgreSQL 权威方案，必须测量其读放大、连接池压力和故障关闭行为。

## 4. 粒度与租户语义

- 现有 JWT authVersion 第一阶段是 user-global；这是现存事实，不自动决定 Session generation 粒度。
- Session generation 第一阶段候选也采用 user-global，可确保跨租户身份/授权变化时旧 Cookie Session 不继续有效，但会造成跨租户过度登出。
- 在批准前，必须明确平台管理员切换租户、用户退出租户、租户成员禁用、租户 A 撤权是否影响租户 B 会话。
- 不允许通过 tenantId 缺失、旧数据或异常回退到更宽松的 generation。

## 5. 推荐的协议原型（待评审）

### 5.1 数据模型

单独增加 Session generation 持久化字段或专用表；不要把 generation 塞进 `auth_version` 或 `AuthSession.version`。generation 必须单调递增、不可复用，初始值和用户删除/重建语义需明确。

### 5.2 撤权顺序

1. 在同一个 PostgreSQL 授权事务中锁定受影响用户/租户关系。
2. 写入授权关系变化。
3. 推进 Session generation（及按现有契约要求推进 authVersion）。
4. 写入持久化撤权 Outbox 事件。
5. 一次提交；任何一步失败全部回滚。
6. Redis Session 物理清理和 WebSocket 通知作为提交后的加速清理，失败可重试；安全拒绝不能依赖物理清理成功。

注意：若请求路径只读 Redis 镜像，则 Outbox 延迟期间不能满足即时撤权；必须先提供同步权威校验或定义明确的撤权 SLA 并获得安全接受。

### 5.3 Session 写入/读取

- login/loginExternal：获取已提交 generation；创建时必须原子校验 generation 未变化。
- refresh/me 自动 refresh/MFA upgrade/recovery：使用原 Session generation；保存时 CAS generation 与 Session.version，旧快照不得写回。
- find：generation 不可读、缺失或不匹配必须 fail-closed。
- logoutAll/admin revoke：先推进 generation，再进行可重试的物理清理。
- Redis 和 InMemory Store 必须实现同一接口语义；测试替身不得弱化 fencing。

### 5.4 Redis Cluster

现有 session、pending、user index key 不共享 hash slot，不能直接假设一个 Lua 脚本可跨 key 原子执行。若迁移为用户维度 hash-tag，必须解决 Cookie 只有 sessionId 时的 owner pointer 查找、指针过期/陈旧、sessionId 永不复用、迁移期旧 key 和 Cluster 真机验证。Standalone/Sentinel 测试不能代替 Cluster 验收。

## 6. 迁移与兼容

- AuthSession JSON 新增字段后，历史 JSON 缺字段不得默认为当前 generation。
- 允许的初始策略候选：旧 Session 一律失效并重新登录；若业务要求无感迁移，必须提供有期限、可审计、可回滚的双读迁移协议。
- 迁移必须覆盖 Redis Store、InMemory Store、Codec、所有构造器、测试替身、序列化样例。
- generation 权威记录丢失/无法读取时拒绝受保护 BFF 请求，禁止自动初始化为较宽松值。

## 7. 差异化验收矩阵

| 场景 | 预期 |
|---|---|
| generation 推进与 login 并发 | 旧 generation 创建失败；新 generation 创建成功 |
| generation 推进与 refresh 并发 | 旧快照 CAS 失败，不能复活 |
| generation 推进与 MFA upgrade/recovery 并发 | 旧代写入失败 |
| Redis SET 成功但索引登记失败 | 不产生可读孤儿 Session，或能被可靠恢复/清理 |
| 清理 members 快照后并发 login | generation 保护旧代；新代 Session 可按契约保留 |
| generation 不可读/缺失/不匹配 | fail-closed |
| Redis Pub/Sub 丢失、Worker 重试/ACK 失败 | 安全拒绝不依赖通知送达，重试幂等 |
| Redis Cluster 跨槽 | 明确拒绝非法脚本/命令，真实 Cluster 验证同槽协议 |
| Redis 数据丢失/重建 | 从唯一权威源恢复，不提升旧 Session |
| 跨租户切换/撤权 | 与批准的 user-global 或 tenant-scoped 语义一致 |

复用既有公共 suite；只新增 generation 专属差异测试，按 `feature_key + suite_key` 去重。

## 8. 当前状态与下一步

- 源码静态事实：REVIEWED
- 协议候选：DRAFT / REVIEW_REQUIRED
- 权威源最终决策：NOT_APPROVED
- generation 生产实现：NOT_IMPLEMENTED
- Maven/JUnit/PostgreSQL/Redis/Gateway：NOT_RUN
- Redis Cluster：NOT_VERIFIED
- PR/合并/部署：NOT_CREATED / NOT_MERGED / NOT_DEPLOYED

下一步先完成所有 Session Store 实现/调用点、Redis 部署模式、租户语义和授权事务锁序的完整枚举；由 Auth 与授权事务共同评审协议，再开独立实现分支。不得先加字段或半成品接口。
