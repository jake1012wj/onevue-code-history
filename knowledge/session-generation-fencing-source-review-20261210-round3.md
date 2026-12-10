# 2026-12-10 第三轮：Session generation fencing 与 authVersion Outbox 调用链复核

## 基线与范围

- Backend 仓库：`jake1012wj/onevue-webflux`
- 读取分支：`main`
- 已知 main 基线：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- 本记录仅基于 GitHub 当前 main 源码静态读取；未在本地检出仓库、未执行 Maven/Redis/PostgreSQL/Gateway 测试。
- 目标：补充 Cookie/BFF Session generation fencing 的接口、实现、测试差距；核对 JWT authVersion Outbox 的已有可靠性边界。

## 精确源码证据

| 文件 | Blob SHA | 静态观察 |
|---|---|---|
| `onevue-auth/.../session/RedisAuthSessionStore.java` | `9004e30efbe4b8a19a6dfc7fc9915fc1a62a472f` | save 为 SET Session → SADD user index → EXPIRE；find 只 decode/检查绝对过期；deleteAll 先 members 快照，再逐项删除/发布，最后删除索引 |
| `onevue-auth/.../session/AuthSessionStore.java` | `8ab6b5c91eb809c83315dc9604c13634ccaa0e6d` | 接口只有 save/find/delete/deleteAllByUserId/findAll；没有 generation-fenced create、refresh CAS、advance-generation |
| `onevue-auth/.../session/AuthSession.java` | `07eec90e9db6f078fa7f77c41a738de0fb0b73e5` | 只有 session 自身 version；touch/withInternalJwt/withSessionId/withAuthLevel 保留 version；withVersion 仅构造新对象，不是存储 CAS |
| `onevue-auth/.../session/AuthSessionCodec.java` | `2ca2cac12c2571448d343c5a59351bb7e33eb529` | JSON 直接序列化 record；新增 generation 字段需明确旧 JSON 缺字段时的兼容策略，安全上不得默认信任旧会话 |
| `onevue-auth/.../outbox/AuthVersionProjectionStore.java` | `0a42ecce55f43c5392222f6641637f808abee4c7` | PostgreSQL 是权威源；Redis Lua 单调推进 user-global authVersion，避免旧登录投影回退 |
| `onevue-auth/.../outbox/AuthVersionOutboxWorker.java` | `86d6452bed4feba0cfe16527cccf631d4440c3b3` | Worker 只有显式 `onevue.auth.version.outbox.worker.enabled=true` 才注册；Redis 投影成功/已更高后才 ACK；失败按次数 RETRY/DEAD |
| `onevue-auth/.../outbox/AuthVersionOutboxRepository.java` | `25d7722f1787069f4300bb6a8f726ed7ea209f4b` | PostgreSQL SKIP LOCKED 认领；claim_token fencing；过期 lease 回收；ACK/Retry/Dead 均要求 worker/token/未过期 lease |
| `onevue-auth/.../outbox/ClaimedAuthVersionEvent.java` | `6a074be48a2e088f9f4fcfb3f3ccf624d86e91ac` | 事件包含 userId/authVersion/tenantId/eventType/aggregateKey 与 claim token |
| `onevue-auth/src/test/java/com/onevue/auth/session/RedisAuthSessionStoreTest.java` | `e893f277f5b6c6b8f06f54faee024540d045a5da` | Mock 单测覆盖 Redis 读写失败、基础 save/index、find、过期、删除、deleteAll；未覆盖 SET 成功后 SADD 失败补偿、索引快照并发创建、generation 登录/撤权竞争或 refresh CAS |

## 新增结论

1. Session 自身 `version` 目前没有被存储层用作比较交换条件。对象方法 `withVersion` 不提供并发保护；接口没有 CAS 操作。
2. Session JSON 兼容是实施风险：若增加 generation 后旧 JSON 反序列化默认值可被接受，会造成旧会话绕过 fencing。升级策略应明确为旧会话失效/重新登录，或使用可验证迁移；不能隐式填入当前 generation。
3. JWT authVersion Outbox 已具备一套 PostgreSQL→Redis 单调投影、租约 claim_token fencing、过期 lease 回收和失败重试/DEAD 机制。这是可复用设计经验，但它**不等于** BFF Session generation fencing 已完成。
4. Outbox Worker 默认关闭。运行部署必须验证配置是否显式开启、所有实例是否有一致配置、Worker 停止/失败时监控与告警是否覆盖；代码存在不代表生产已启用。
5. JWT authVersion 是 user-global Redis key；Session generation 是否复用该版本仍需评估：若复用，需证明所有 BFF Session 撤销原因都会递增 DB auth_version 并写入 Outbox；若独立 generation，需定义权威 DB 字段、租户粒度、Redis key 与事件类型。不能把 tenantId 字段存在事件中误当成版本已 tenant-scoped。
6. 现有 RedisAuthSessionStoreTest 的基础 deleteAll 只验证静态列表删除；不能证明并发登录时用户索引不会丢失，也不能证明 Redis 多键原子操作/Cluster slot 兼容。

## 下一步实施前必须补齐

- 全部 Session 创建/刷新/升级/注销入口及所有 `save/find/deleteAllByUserId` 调用点清单（本轮 GitHub code search 未返回结果，不能声称已完成全调用点枚举）。
- 登录创建协议：读取权威 generation 后，原子校验 generation + 写 Session + 登记索引；撤权推进 generation 与创建并发必须有线性化顺序。
- Refresh/upgrade：generation + Session version CAS；任何撤权前开始的旧请求不得在撤权后写回。
- 全量撤权：先推进 generation，再异步幂等物理清理；持久化任务需可恢复、可重试、可告警。
- Redis 拓扑：当前源码不能证明 Redis Cluster 多 key Lua/事务操作兼容；需实际拓扑与 slot 设计。
- 旧 JSON/旧 Cookie Session 的兼容与失效策略。
- Outbox Worker 默认关闭的部署配置证据及健康监控。
- 差异化测试：SET/SADD 部分失败、索引快照后并发创建、generation 与登录/refresh 并发、旧版本 CAS 写回失败、Worker lease 崩溃接管/ACK 失败；复用已有基础测试，避免重复覆盖。

## 验收状态

- 源码顺序竞态：`CONFIRMED_BY_CODE_ORDER`
- Session generation fencing：`NOT_IMPLEMENTED / NOT_VERIFIED`
- Outbox 机制代码：`PRESENT_IN_SOURCE`
- Outbox Worker 运行时启用状态：`NOT_VERIFIED`
- 全部调用点枚举：`NOT_VERIFIED`
- Maven/Redis/PostgreSQL/Gateway 集成：`NOT_RUN`
- Redis Cluster：`NOT_VERIFIED`
- 未创建 PR、未合并、未部署。
