# 授权撤权运行时实施契约与分批落地清单（2026-12-09）

> 状态：实施前技术契约 / REVIEW_REQUIRED  
> 性质：设计与任务拆分，不是运行时代码修复  
> Backend 基准：`main` = `42d49971297a056982a6da7c131c3042caf4f61f`

## 1. 本轮状态校正

Backend PR #1560 元数据为 CLOSED 且 `merged_at=null`，但 Backend main 的 `42d4997` 提交信息为 `docs(authz): authorization version transactional outbox design (#1560)`，且设计文件已存在于 main。因此准确表述是：PR 对象未合并，但设计内容通过 main 提交进入主线。不得再说设计文档完全不在 main；也不得把文档进入 main 误判为运行时代码已实现。

Backend 当前设计文件：
`doc/architecture/AUTH_VERSION_TRANSACTIONAL_OUTBOX_DESIGN_20261208.md`

文件状态明确写着“尚未实现产品代码”。#1559 P0 仍需以代码和测试证据关闭。

## 2. 不可妥协的系统不变量

1. **唯一权威源**：PostgreSQL `onevue_user.auth_version`；Redis 永远只是可丢弃、可重建的投影。
2. **原子提交**：影响用户有效身份/授权的 DB 变更、每个受影响用户的 auth_version 递增、对应 Outbox 事件必须在同一 PostgreSQL 事务。
3. **无漏用户**：角色权限、角色成员、角色数据范围变更时，受影响用户集合必须与授权关系写入处于同一事务快照/锁定协议。
4. **单调投影**：Redis 版本只能增大，不能被旧事件、重复事件或并发消费者回退。
5. **类型隔离**：普通用户 JWT、File delegated Token、服务身份/任务 Token 必须按明确类型分别验证；不能把缺少普通 JWT claim 当作 delegated Token 豁免。
6. **失败关闭**：对受保护请求，身份/版本/租户属性不可验证时拒绝；公开端点按明确 allowlist 独立处理。
7. **撤权承诺诚实**：异步 Outbox + Redis 投影提供最终一致性，不等于零窗口即时撤权。
8. **审计可追踪**：每次决策可关联用户、租户、auth_version、事件 ID、Token 类型和策略版本；不得记录 Token 原文、密码或敏感秘密。

## 3. Outbox 数据契约细化

沿用 Backend 主线设计的 `onevue_auth_version_outbox`，实现前必须落实以下契约。

### 3.1 建议字段

| 字段 | 约束/用途 |
|---|---|
| event_id UUID | 主键；生产者生成 |
| user_id BIGINT | 受影响用户 |
| auth_version BIGINT | DB 事务中递增后的版本，必须大于 0 |
| tenant_id BIGINT NULL | 变更来源租户；user-global 版本允许为空的系统级事件 |
| event_type VARCHAR | 固定枚举，不接受任意客户端字符串 |
| aggregate_key VARCHAR | 稳定聚合标识，仅用于追踪/分组 |
| status VARCHAR | PENDING / CLAIMED / RETRY / DELIVERED / DEAD |
| attempt_count INTEGER | 非负 |
| available_at TIMESTAMPTZ | 可重试时间 |
| claimed_by VARCHAR NULL | Worker 标识 |
| claim_token UUID NULL | 每次认领唯一 fencing token |
| claimed_until TIMESTAMPTZ NULL | 租约截止时间 |
| delivered_at TIMESTAMPTZ NULL | 成功投影时间 |
| last_error_code VARCHAR NULL | 脱敏错误码 |
| created_at / updated_at | UTC 时间 |

### 3.2 幂等键与约束

- `event_id` 是消息投递幂等主键。
- 第一阶段每次用户 auth_version 递增只产生一条“该用户新版本已生效”事件，因此建议增加 `UNIQUE(user_id, auth_version)`，而不是把 event_type/tenant_id 放入唯一键导致同一版本可能被多条事件重复表示。
- 若实现确实需要同一版本多种独立副作用（例如 Session revoke 与 JWT projection），应将它们建模为同一授权版本事件的独立消费者/投递目标，或单独的 side-effect 表；不得为同一用户同一版本重复递增或让多个事件争夺版本权威。
- 版本递增必须返回数据库实际写入的新版本；不能由应用先读后加，也不能使用 Redis INCR 生成权威版本。
- 状态约束：CLAIMED 必须同时具有 claimed_by、claim_token、claimed_until；非 CLAIMED 必须清空租约字段；DELIVERED 必须有 delivered_at。
- 只允许服务端受控 event_type；事件不携带 JWT、Session ID、密码、MFA 秘密、完整权限快照。

## 4. 事务与并发协议

### 4.1 单用户授权变更

在一个 R2DBC 事务内：
1. 校验操作者、目标用户、租户成员关系及角色租户归属。
2. 对目标授权聚合执行必要的行锁/乐观版本检查。
3. 写入角色/数据范围/权限关系。
4. 执行数据库原子递增：`UPDATE onevue_user SET auth_version = auth_version + 1 WHERE id = :userId RETURNING auth_version`。
5. 使用返回的新版本插入 Outbox。
6. 事务提交。

任何一步失败，授权关系、版本和事件全部回滚。不得在事务内调用远程 Session revoke 或 Redis 网络操作。

### 4.2 角色级变更与受影响用户集合

角色权限、角色成员、角色机构范围等变更会影响多名用户。必须解决“先查成员、后改权限”之间的 TOCTOU：

- 先对角色聚合行取得稳定锁（或使用经证明等价的串行化/乐观冲突协议）。
- 在同一事务中查询该角色受影响的有效用户集合。
- 对角色授权关系执行替换。
- 对受影响用户 ID 去重、稳定排序，按固定顺序递增 auth_version 并写 Outbox，降低死锁概率。
- 角色成员新增/删除必须同时纳入旧成员与新成员集合：旧成员需要撤销被移除的角色权限，新成员需要让新签发 Token 读取新权限。
- 角色级数据范围变更影响该角色全部有效成员。
- 若租户成员状态、用户停用或密码重置发生变化，按对应身份影响范围递增用户版本。

**规模门禁**：在测量最坏角色成员数量、事务耗时、锁等待和 WAL 影响之前，不设定臆测的固定批量阈值。超过实测安全阈值时，必须先设计不会漏授权窗口的分片协议；禁止先提交角色权限，再异步慢慢递增用户版本，却声称即时撤权。

### 4.3 R2DBC 事务注意事项

- 先核对实际注入的 `ReactiveTransactionManager`、事务注解是否作用于代理边界、返回类型是否为 Publisher。
- 所有 DatabaseClient/R2dbcEntityTemplate/Repository 操作必须参与同一 Reactor Context 事务。
- 不允许在事务链中调用 `.subscribe()`、`.block()` 或启动脱离上下文的异步任务。
- 测试必须证明在第 N 个用户版本递增或 Outbox 插入失败时，前面的角色关系、版本递增和事件全部回滚。
- 仅看到 `@Transactional` 不算事务正确证据；必须用 PostgreSQL 集成测试验证。

## 5. Outbox Worker 状态机

### 5.1 认领

- 在短事务内使用 `FOR UPDATE SKIP LOCKED` 选择到期 PENDING/RETRY 事件和租约过期 CLAIMED 事件。
- 每次认领生成新的 claim_token，递增 attempt_count，写入 claimed_by/claimed_until。
- 事务提交后再访问 Redis；不持有数据库行锁执行网络调用。

### 5.2 投影

Redis Lua/CAS 的逻辑必须等价于：

```text
current = GET(key)
if current is absent or incoming_version > current:
    SET(key, incoming_version)
else:
    keep current
return stored_version
```

- 只有返回存储版本大于等于事件版本，才可继续 ack。
- Worker ack 必须条件匹配 event_id、claim_token、CLAIMED 状态及租约有效性。
- 旧 Worker 租约过期后即使迟到，也不能覆盖新版本或确认新 Worker 的任务。
- Redis 成功但 DB ack 失败时允许重复投递，CAS 保证幂等。
- Redis 写失败则 RETRY；达到阈值进入 DEAD 并告警，不能静默丢弃。

### 5.3 运维与恢复

必须提供：
- pending 数量、最老事件年龄、重试数、dead 数、投递延迟、租约过期数、Redis 错误率。
- DEAD 事件人工重放入口，重放保留原 event_id 与版本，不重新 bump DB。
- Redis key miss 按 DB auth_version 回源并 CAS 重建。
- Redis 全量丢失时按 DB 当前版本批量重建；未投递 Outbox 继续重放。
- DB 不可用时受保护请求拒绝或采用明确经过安全评审的短时策略；不得默认版本 1 或静默放行。

## 6. Gateway 校验与 Token 分类

| Token 类型 | 必需校验 |
|---|---|
| 普通用户 Access JWT | 签名、issuer/audience、token type、userId、authVersion、租户/成员状态 |
| File delegated Token | 专用 audience、精确 purpose allowlist、scope、asset/execution 绑定、jti/单次消费、短 TTL |
| 服务身份 Token | 独立主体类型、服务 audience、最小权限、调用方身份和撤销版本 |
| 异步任务 Token | 任务主体、任务资源绑定、执行时重新检查用户/租户授权，不因入队时授权有效就永久有效 |

- 缺少普通用户 JWT 必需 claim 的 Token 必须拒绝；File delegated Token 只允许进入独立、严格验证的过滤链。
- Redis miss 先回源 DB 当前 auth_version；回源成功后 CAS 重建。DB miss/error 不得降级成放行。
- 版本不一致立即拒绝并记录脱敏审计原因。
- 任何本地缓存必须定义 TTL、失效传播和节点重启行为。
- 若产品承诺严格即时撤权，必须采用请求时 DB 权威校验或经过论证的同步强一致机制；若采用异步投影，必须声明并监控最大撤权延迟，超 SLA 时 fail-closed。

## 7. 代码落地分批顺序

| 批次 | 变更范围 | 前置条件 | 必须交付 |
|---|---|---|---|
| A | Outbox Migration、实体、Repository、约束 | 刷新 Flyway 最大版本、确认 DB/模块归属 | DDL、Repository、PostgreSQL 约束测试 |
| B | 单用户入口：assignRoles、saveUserDataPermissions | 验证事务管理器与调用代理 | 事务内 bump + Outbox；回滚测试 |
| C | 角色级入口：assignRolePermissions、assignUsers、assignDataDepts | 定义角色锁、受影响用户查询 | 并发成员变更测试、全用户版本递增 |
| D | 身份安全入口：停用、删除租户成员、重置密码、本人改密 | 确认跨租户语义和账号生命周期 | Token/Session 分离撤权测试 |
| E | Auth Outbox Worker + Redis CAS | A 完成；共享契约不引入 System→Auth 反向依赖 | 租约、重试、死信、乱序/重复消费测试 |
| F | Gateway 版本校验和 DB 回源 | Token 类型清单完整 | claim 缺失、Redis miss、DB 故障和 delegated token 回归 |
| G | 全链路并发/故障/安全验收 | A-F 独立完成 | 可复现报告、精确 SHA、命令、退出码、测试数和日志 |

每批独立 PR；未完成某批不得把依赖批次描述为完成。优先以本地可信 Runner 执行，Hosted CI 只作为补充证据。

## 8. 必须覆盖的验收矩阵

### 事务原子性
- 授权关系写入失败：auth_version 和 Outbox 不变。
- auth_version bump 失败：授权关系回滚。
- Outbox insert 失败：授权关系和 auth_version 回滚。
- 批量影响第 N 个用户失败：所有用户版本与角色授权关系全部回滚。

### 并发
- 同一角色两次并发权限更新。
- 角色成员增删与角色权限变更交错。
- 同一用户被两个角色同时影响。
- 事件按新→旧、旧→新顺序消费。
- Worker A 租约过期，Worker B 接管，A 迟到 ack。

### 故障
- Redis 不可用、超时、key miss、全量清空。
- DB 不可用、Outbox backlog、dead letter。
- Redis 成功但 DB ack 失败。
- Worker 重启、重复投递、租约过期。

### Token 与租户
- 旧 authVersion JWT 拒绝，新版本 JWT 通过。
- 缺 userId/authVersion/token type 的普通 JWT 拒绝。
- File delegated Token 的合法与非法 purpose/scope/asset/jti。
- 用户在租户 A 被撤权，不得错误授予其在租户 B 的权限；user-global 版本允许跨租户过度撤权，但不能跨租户放宽。
- 用户退出租户后，租户成员状态必须在受保护请求中被验证。

## 9. 当前验收状态

| 项目 | 状态 |
|---|---|
| Backend main 设计文件存在性 | 已核实 |
| 撤权入口抽样静态审计 | 已完成（范围见入口审计文档） |
| 全仓库授权写入点扫描 | NOT_VERIFIED |
| Outbox Migration / Worker 实现 | NOT_RUN（尚未实现） |
| Backend 构建 | NOT_RUN |
| 单元 / PostgreSQL 集成 | NOT_RUN |
| 并发 / 故障注入 | NOT_RUN |
| Gateway / API / E2E | NOT_RUN |
| 独立安全验收 | NOT_RUN |

## 10. 下一轮直接执行清单

1. 刷新 Backend main 和 Flyway 最大迁移版本，读取现有 Outbox/任务表的 DDL 与 Worker 模式。
2. 逐一定位所有授权写入口，生成 Controller → Service → Repository → SQL → 受影响用户集合的全链路索引。
3. 先为 Outbox DDL 与约束建立单独实现 PR，不同时改 Gateway，缩小回滚面。
4. 评估 Outbox 存放在 system 数据库模块的实际依赖与迁移机制；共享契约放在低层模块，禁止 system 依赖 auth。
5. 在实现 PR 中附带真实本地 Runner 命令与结果；未执行保持 NOT_RUN。



## 11. 2026-12-09 主线与实施状态增量校正

> 本节为后续增量状态记录；前文第 1、9、10 节中的旧 Backend 基线和旧 PR 状态应以本节为准。架构不变量仍有效。

### 11.1 当前 Backend 主线

- Backend `main` 当前基线：`04ab9825739a406a5500b94d7527fb74a87f40be`。
- 该主线已包含 `onevue-system/src/main/resources/db/migration/V290__auth_version_transactional_outbox.sql`、`AuthVersionOutboxMigrationTest` 和 `AuthVersionOutboxPostgresIT`。
- V290 明确第一阶段仍采用 user-global auth_version；`tenant_id` 仅记录触发变更的租户上下文，不表示 tenant-scoped 版本隔离。
- V290 约束事件唯一性为 `UNIQUE(user_id, auth_version)`，并通过数据库 trigger 限制事件身份不可变、状态转换、认领次数、claim_token fencing 和 DELIVERED 终态不可变。
- V290 只提供数据契约，不等于生产授权写入口、Worker、Redis CAS 或 Gateway DB 回源已实现。

### 11.2 Backend 当前开放 Draft PR

| PR | HEAD | 当前范围 | 当前验收状态 |
|---|---|---|---|
| #1563 | `ea1881bbe8c30f89d7edc0c7f9ab16820e5ffbe8` | 用户数据权限 DELETE+INSERT 的响应式事务原子性与 PostgreSQL 故障注入测试 | Hosted backend-ci queued；Maven/PostgreSQL IT/本地可信 Runner NOT_RUN |
| #1564 | `075eba419e38f0512b158473f8cd2f69e518be3c` | 普通 API JWT 缺失 Claim fail-closed、Redis miss 拒绝、Redis 故障 503、fallback Mono.defer | Hosted backend-ci pending；Gateway Maven/单测/本地可信 Runner NOT_RUN |
| #1565 | `45e466379d971de34a7e213ab4efdaf2b028d045` | V290 测试命名与注释修正 | Hosted backend-ci queued；Maven/PostgreSQL IT/本地可信 Runner NOT_RUN |

以上均为 Open/Draft；workflow queued/pending 不得记为 PASS。#1563 只保证数据权限替换原子性；#1564 只修复 Gateway 验证端，当前 Redis miss 仍 fail-closed，不包含 DB 回源；#1565 不改变运行时行为。

### 11.3 最新 P0 源码审计

基于 Backend `main=04ab9825739a406a5500b94d7527fb74a87f40be`：

1. `AdminServiceImpl.assignRoles/replaceRoles` 仍未在同一事务内锁定用户与租户成员、递增 `onevue_user.auth_version` 并插入 V290 Outbox。
2. `AdminServiceImpl.assignRolePermissions` 仍先读取角色成员集合，再更新角色权限并逐用户远程撤销 Session；存在成员集合 TOCTOU 风险，Session revoke 不等于 JWT 撤权。
3. 现有 `FencingOutboxConsumer` 消费的是另一张 `onevue_fencing_outbox_event`，不是 V290 的 `onevue_auth_version_outbox`，不能作为认证撤权 Worker 已实现的证据。
4. `AuthVersionStore` 的 Redis SET/INCR 不是数据库权威版本的单调 CAS 投影。
5. `AuthVersionFilter` 的 PR #1564 暂时采用 Redis miss 拒绝；契约要求的 DB 回源和 CAS 重建仍是后续独立实现项。
6. 普通 API JWT 与 File delegated Token 必须继续按 audience/purpose/scope 隔离验证。

### 11.4 下一批不可跳过的交付门槛

- B 批：用户角色关系、DB auth_version bump、Outbox INSERT 同事务；用户行/租户成员行锁与跨租户并发测试。
- C 批：角色权限和角色成员变更共用锁序/代际协议；旧成员与新成员均进入受影响用户集合。
- E 批：独立消费 V290 表的 Worker，覆盖短事务认领、租约过期重领、新 claim_token、Redis 单调 CAS、条件 ACK、重试和死信。
- F 批：Gateway Redis miss DB 回源、回源失败拒绝、缓存重建及 Token 类型隔离。
- 每批必须记录精确 SHA、实际命令、退出码、测试数、失败详情和日志路径；未执行写 NOT_RUN，静态审查写 NOT_VERIFIED。


## 12. 2026-12-09 PR #1563 合并与主线状态再次校正

### 12.1 Backend 主线精确基线

- Backend `main` 已从 `04ab9825739a406a5500b94d7527fb74a87f40be` 前进到 **`be5bc6a3871a3629e3e66956bc00e12dd73d8808`**。
- 主线 HEAD 提交：`fix(authz): atomic user data permission replacement transaction (#1563)`。
- 合并提交的第一父提交为旧 main `04ab9825739a406a5500b94d7527fb74a87f40be`，第二父提交为 PR head `ea1881bbe8c30f89d7edc0c7f9ab16820e5ffbe8`。
- 因此 PR #1563 的准确状态是 **CLOSED / merged=true**；不得再将它列为 Open/Draft。

### 12.2 已合入的真实范围与剩余边界

PR #1563 已将 `AdminServiceImpl.saveUserDataPermissions` 标注为 `@Transactional(transactionManager = "transactionManager")`，并增加 PostgreSQL 故障注入测试，验证后续数据范围 INSERT 失败时前序 DELETE/INSERT 回滚。当前配置中的 `transactionManager` 是基于 `routingConnectionFactory` 的 `R2dbcTransactionManager`。

该合并**没有**将撤权闭环接入数据范围更新：当前主线该方法仍只做数据范围 DELETE/INSERT，尚未在同一事务中递增 `onevue_user.auth_version` 并插入 V290 Outbox。该缺口仍属 P0，不能因事务原子性修复而关闭。

### 12.3 PR #1564 / #1565 必须先同步主线

以 Backend main `be5bc6a3871a3629e3e66956bc00e12dd73d8808` 为 base 比较：

| PR | HEAD | 相对当前 main | 结论 |
|---|---|---|---|
| #1564 | `075eba419e38f0512b158473f8cd2f69e518be3c` | ahead 6 / behind 3，diverged | 先 rebase/更新到当前 main，再重新检查冲突与行为 |
| #1565 | `45e466379d971de34a7e213ab4efdaf2b028d045` | ahead 2 / behind 3，diverged | 先 rebase/更新到当前 main，再重新检查迁移测试 |

两者仍 Open/Draft。#1564 的 Gateway fail-closed 修改与 #1565 的 V290 测试命名修正均未合入。不得直接合并旧 base 分支，也不得仅凭旧 PR 的 mergeable 字段判定当前可合并。

### 12.4 当前主线代码复核（Backend `be5bc6a...`）

- `AdminServiceImpl.assignRoles` 仍只有 `@Transactional`，角色范围查询未见 `FOR UPDATE`；空角色集合直接进入 `replaceRoles`。私有 `replaceRoles` 仍只对 `onevue_user_role` 执行 DELETE + INSERT，没有用户/租户成员行锁、auth_version bump 或 Outbox INSERT。
- `AdminServiceImpl.assignRolePermissions` 仍先调用 `roleService.findUserIds` 取得成员快照，再调用 `assignPermissions`，最后逐个远程 `sessionRevoker.revokeAll`；TOCTOU 与 JWT 撤权缺口仍存在。
- `RoleServiceImpl.assignPermissions`、`assignUsers`、`assignDataDepts` 虽有响应式事务和角色行锁，但尚未证明会在同事务中对全部旧/新受影响用户递增 auth_version 并写 Outbox。
- V290 的 `onevue_auth_version_outbox.user_id` 与 `auth_version` 为 BIGINT，事件唯一键为 `UNIQUE(user_id, auth_version)`；状态为 PENDING/CLAIMED/RETRY/DELIVERED/DEAD，认领字段由 CHECK/trigger 约束。事件类型必须来自 DDL allowlist；`tenant_id` 是来源租户审计字段，版本仍为 user-global。
- `R2dbcMultiDataSourceConfig.transactionManager` 返回 `new R2dbcTransactionManager(routingConnectionFactory)`。实施前仍需确认 System 使用的 DatabaseClient/连接路由与该事务管理器处于同一事务上下文，不能只依据注解推断。

### 12.5 验收证据状态

- Backend main `be5bc6a3871a3629e3e66956bc00e12dd73d8808` 的 push workflow `backend-ci` 当前为 pending；combined status 没有可记录的成功状态。
- #1564 当前 HEAD 的 Hosted workflow 为 pending；#1565 当前 HEAD 的 Hosted workflow 为 queued。它们都不是 PASS。
- 本轮未运行 Maven、PostgreSQL IT 或本地可信 Runner：一律保持 `NOT_RUN`。PR #1563 的合并状态不替代这些本地验收证据。

### 12.6 下一步执行顺序校正

1. 先将 #1564、#1565 更新到 Backend main `be5bc6a3871a3629e3e66956bc00e12dd73d8808`，分别复核 diff，避免丢失 #1563 已合入改动。
2. 建立独立 B 批 PR：只实现 `assignRoles` 的锁定协议、角色关系替换、数据库 auth_version 原子递增 RETURNING、V290 Outbox INSERT 同事务；严格核对用户/租户成员表字段与锁序后再编码。
3. 为授权关系写入失败、auth_version 更新失败、Outbox 插入失败分别增加 PostgreSQL 回滚测试，并增加同用户跨租户并发测试；所有测试未实际执行前保持 `NOT_RUN`。
4. 随后再扩展数据范围、角色权限/成员变更和身份生命周期入口；不能把 Session revoke 当作 JWT 撤权替代。


## 13. 2026-12-09 PR #1564/#1565 主线同步与 Mono<Void> 重复执行缺陷修复

### 13.1 两个 Draft PR 已同步到 Backend 最新 main

Backend main 仍为 `be5bc6a3871a3629e3e66956bc00e12dd73d8808`。

- PR #1564 分支 `fix/gateway-auth-version-fail-closed-20261209`：通过以旧分支 HEAD 和 main 为双父提交创建同步提交，保留原有提交历史；随后修复 Gateway 响应式链路并补测试。当前 HEAD：`c9189298d164093dfdea221c27640f3c4f861988`，base SHA 已更新为 main，compare 为 ahead 9 / behind 0，改动文件仍只有 AuthVersionFilter.java 与 AuthVersionFilterTest.java。
- PR #1565 分支 `test/auth-version-outbox-v290-alignment-20261209`：同样保留原有提交历史同步 main。当前 HEAD：`7929d3a0a74b6b4d5807666e2fb99071688a1afd`，base SHA 已更新为 main，compare 为 ahead 3 / behind 0，改动文件仍只有 V290 migration 单测与 PostgreSQL IT 注释。
- 两个 PR 仍 Open/Draft，均未合并；最新 mergeable 元数据为 true，但仍需以实际 workflow/测试/审查为准。

### 13.2 PR #1564 新发现并修复 Mono<Void> 重复调用问题

此前在 `AuthVersionFilter` 末尾使用：

```java
.switchIfEmpty(Mono.defer(() -> chain.filter(exchange)))
```

这是错误的。因为 `WebFilterChain.filter` 返回 `Mono<Void>`，正常完成就是 empty；当认证成功并执行下游链后，外层 `switchIfEmpty` 可能把该正常完成误判为“没有认证上下文”，再次执行下游链。

已改为先构造 `Mono<Boolean> authValid`，仅在认证上下文没有匹配的 OnevueAuthenticationToken 时 `defaultIfEmpty(true)`，再统一调用一次下游链；认证声明缺失或 Redis 当前版本缺失仍拒绝 401，Redis 访问异常仍映射 503。

新增/强化回归断言：
- 无匹配认证上下文时，下游链在组装阶段调用次数为 0，订阅后恰好 1 次；
- Redis 版本匹配时，下游链恰好执行 1 次；
- 缺少 userId/authVersion、Redis miss、Redis 异常时下游链不执行。

相关提交：
- Gateway 修复：`004827a93d1252659f31bfd54eeb49d341d0b5dd`
- Gateway 回归测试：`c9189298d164093dfdea221c27640f3c4f861988`

### 13.3 最新验收状态

- PR #1564 最新 HEAD workflow：`pending`。
- PR #1565 最新 HEAD workflow：`pending`。
- Backend main push workflow：`pending`。
- 本轮没有可用的本地工作树/本地可信 Runner 执行结果；Gateway Maven、V290 Maven、PostgreSQL IT 均 `NOT_RUN`。
- 不得因 mergeable=true 或 workflow pending 将 PR 标记为可合并/验收通过。

### 13.4 下一步

1. 等待或主动刷新两个 PR 的 Hosted workflow 结果；失败则读取具体 job/log，不重复盲目重跑。
2. 对 #1564 追加检查普通 API JWT 与 File delegated Token 的认证类型边界，避免把非普通 API Token 误纳入该 user-global auth_version 路径。
3. 保持 #1565 为独立迁移测试校正 PR，不与运行时撤权混合。
4. 下一项运行时 P0 仍是统一授权写入口锁序与 auth_version + V290 Outbox 同事务；本轮没有声称该闭环已实现。


## 14. 2026-12-09 R2DBC 事务绑定确认与授权写入口增量审查

### 14.1 已从源码确认 AdminService 的 DatabaseClient 与事务管理器绑定同一连接工厂

Backend main：`be5bc6a3871a3629e3e66956bc00e12dd73d8808`。

源码证据：

- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/config/R2dbcMultiDataSourceConfig.java`：
  - `databaseClient(ConnectionFactory routingConnectionFactory)` 使用 `DatabaseClient.builder().connectionFactory(routingConnectionFactory).build()`。
  - `transactionManager(ConnectionFactory routingConnectionFactory)` 使用 `new R2dbcTransactionManager(routingConnectionFactory)`。
- `onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`：通过构造器注入 `DatabaseClient`，其使用上述 Primary DatabaseClient。
- `assignRoles` 当前使用响应式 `@Transactional`；`saveUserDataPermissions` 已显式指定 `transactionManager`。

结论：当前 AdminService 注入的 DatabaseClient 与名为 `transactionManager` 的 R2DBC 事务管理器确实共享同一个 `RoutingConnectionFactory`。此前“是否同一连接工厂”的静态配置疑点已关闭。该结论只确认事务资源绑定，不等于并发锁、授权版本递增或 Outbox 已实现。

### 14.2 assignRoles 当前真实实现边界

- 入口 `AdminServiceImpl.assignRoles` 使用 `@Transactional`，先检查当前租户成员与目标用户，再查询目标角色作用域/保护标识，最后调用 `replaceRoles`。
- `replaceRoles` 仅按 `user_id + tenant_id` 删除旧 `onevue_user_role` 关系，再逐条 INSERT 新关系。
- 入口当前未锁定 `onevue_user`、`onevue_user_tenant` 或完整角色集合；角色查询没有 `FOR UPDATE`。
- 没有在该事务中执行 `auth_version = auth_version + 1`，也没有插入 V290 `onevue_auth_version_outbox`。

因此现状只能说明 DELETE/INSERT 处于响应式事务边界内，不能说明授权修改与撤权事件原子提交。

### 14.3 角色权限与角色成员变更的成员集合竞态

- `AdminServiceImpl.assignRolePermissions` 先调用 `roleService.findUserIds` 读取成员快照，再调用 `roleService.assignPermissions`，最后逐个调用远程 `sessionRevoker.revokeAll`。
- `RoleServiceImpl.assignPermissions` 使用 `requireManagedRoleForUpdate` 并在事务内替换角色权限；它的角色行锁并不会自动保护前置的成员快照查询。
- `RoleServiceImpl.assignUsers` 先锁定角色，再校验用户集合并替换角色成员关系；它当前也没有对受影响用户执行 auth_version + V290 Outbox。
- 因此成员集合在快照查询与角色权限变更之间可能变化。单纯给角色权限方法增加用户锁仍不能自动捕获新增成员；需要评审统一角色授权代际/锁协议，或在同一事务中锁角色后重新读取完整成员集合，再按统一顺序锁用户并完成版本/Outbox 写入。

### 14.4 文件委托 Token 边界复核

- Auth 服务签发的 AI Studio 委托文件 Token 使用 audience `onevue-file`，并带有 purpose/scope/executionId/assetId/jti 等窄授权声明；未签发普通 API `authVersion`。
- `onevue-file` 的 `FileSecurityConfig` 根据 `DelegatedAssetJwtValidator.isDelegatedToken` 分流：委托 Token 走严格 issuer/audience/purpose/scope/permission/主体/资源/有效期验证；普通用户 Token 走普通 API 校验器。
- Gateway 的 `AuthVersionFilter` 对转换成 `OnevueAuthenticationToken` 的普通认证链要求 userId/authVersion。Gateway 动态路由配置来自环境/Nacos，当前仓库快照不足以证明所有文件请求是否经该 Gateway 路径。
- 因此不得给文件委托 Token 人工补 authVersion，也不得在 Gateway 全局放行所有 `onevue-file` audience。需先明确文件服务实际路由拓扑，再定义仅限文件路由的委托凭证透传与下游严格校验策略。

### 14.5 本轮变更与验收

- 未修改 Backend main 运行时代码；本轮为基于源码的事务资源绑定确认、授权竞态复核与安全边界审查。
- PR #1564 新增“Redis 当前版本与 JWT Claim 不相等时拒绝请求”的回归测试，确保下游链不执行。
- Hosted workflow 仍 pending 且尚无 job 记录；Gateway Maven、PostgreSQL IT、本地可信 Runner 均 NOT_RUN。

### 14.6 下一步实施顺序

1. 先确定 Gateway 与 File 服务的实际路由拓扑及委托 Token 经过的认证链，不添加全局豁免。
2. 统一角色变更入口的锁序与授权代际方案，覆盖 assignRoles、assignPermissions、assignUsers、assignDataDepts。
3. 角色变更事务内稳定确定完整受影响用户集合，并对所有受影响用户按稳定顺序锁定；对 user-global 版本方案明确跨租户撤权影响。
4. 在同一事务中完成授权关系变更、auth_version 原子递增和 V290 Outbox INSERT。
5. 增加成员集合并发变化、旧成员/新成员撤权、事务回滚与跨租户场景的 PostgreSQL IT。
