# Auth Session generation fencing：主线源码调用链与落地门禁（2026-12-10）

## 本轮基线与结论

- Backend 仓库：`jake1012wj/onevue-webflux`
- 分支：`main`
- 精确 HEAD：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- 当前结论：Redis Session 写入/全量撤销存在可由源码顺序证明的竞态；Auth Session generation 尚未实现。
- 本轮仅进行 GitHub 源码读取和静态协议审查；未运行 Maven、JUnit、PostgreSQL、Redis 或 Gateway 联调。

## 精确源码证据

| 文件 | Blob SHA | 本轮确认 |
|---|---|---|
| `onevue-auth/src/main/java/com/onevue/auth/session/AuthSessionStore.java` | `8ab6b5c91eb809c83315dc9604c13634ccaa0e6d` | 抽象只有 save/find/delete/deleteAllByUserId/findAll；没有 generation advance、带 generation 的 create 或 CAS refresh |
| `onevue-auth/src/main/java/com/onevue/auth/session/RedisAuthSessionStore.java` | `9004e30efbe4b8a19a6dfc7fc9915fc1a62a472f` | save 是 SET Session → SADD user index → EXPIRE；deleteAll 是读取 members 快照 → 逐个 DEL/发布撤销 → DEL user index；find 不比较用户 generation |
| `onevue-auth/src/main/java/com/onevue/auth/session/AuthSession.java` | `07eec90e9db6f078fa7f77c41a738de0fb0b73e5` | 只有 Session 自身 version，没有用户级 generation |
| `onevue-auth/src/main/java/com/onevue/auth/bff/BffSessionService.java` | `60133acfcee5e444c7c6ea35198713092c2007f0` | login/loginExternal、MFA verify/upgrade、refresh 均调用 sessionStore.save；logoutAll/recovery/admin MFA reset 调用 deleteAllByUserId；refresh 使用已读取 Session 快照重签后 save |
| `onevue-auth/src/main/java/com/onevue/auth/service/AuthVersionStore.java` | `f509fc5efd25c61bbfb0914bc24f88be583548c0` | JWT authVersion 通过 AuthVersionProjectionStore 单调投影；它不是 Session generation，不能直接复用 Session.version 或无评审地合并语义 |

## 已确认的竞态（静态推导，尚未运行时复现）

1. **孤儿 Session**：save 的 SET 成功而 SADD 失败时，Session key 可能存在但不在 user index 中。
2. **全量撤销丢失并发创建**：deleteAll 读取 members 后，另一个请求创建 Session 并 SADD；随后 deleteAll 删除整个 user index，新的 Session key 可能残留且不可由索引发现。
3. **旧快照复活**：refresh/MFA upgrade 先读取旧 Session，撤销路径完成物理删除后，旧请求仍可能 save 旧快照。
4. **读取无代际校验**：find 仅验证 JSON、绝对过期时间，没有比较当前用户撤权代际；因此物理清理失败或竞态残留时没有第二道拒绝门。

以上是源码调用顺序和接口缺口证明，不是 Redis 运行时复现，不可标记为运行时 FAIL/PASS。

## 落地协议必须先解决的架构决策

### 1. 版本语义

- Session generation 与 JWT `auth_version` 分开定义；JWT authVersion 服务于已签发 Bearer/internal JWT 的授权版本拒绝，Session generation 服务于 Cookie Session 的创建、读取和撤销 fencing。
- `AuthSession.version` 继续表示单个 Session 的乐观版本，不可改作用户级 generation。
- 首轮候选粒度为 user-global，但必须评估跨租户登录是否应一起失效；不能直接把 JWT authVersion 改为 tenant-scoped。

### 2. 权威源与提交顺序

不能只写一个 Redis generation key 就宣称可靠：
- 若 PostgreSQL 是权威源，必须证明 DB generation 变更与 Redis Session create/find 的并发时序；普通 Outbox 最终投影存在延迟窗口，不能把异步最终一致性说成即时撤权。
- 若 Redis 是 Session generation 权威源，必须定义持久化、备份恢复、全量丢失重建、故障切换及撤权任务失败时的 fail-closed 语义。
- 若权限变更要同步推进 Session generation，必须定义 DB 事务失败、Redis 推进成功、DB commit 失败时的安全行为；允许额外撤销，但不能允许旧授权快照在提交窗口创建可继续使用的 Session。
- Redis 不可用时，不得静默放行，也不得留下“授权写入已提交但撤权任务未持久化”的窗口。

### 3. Redis Cluster 原子性与 key schema

当前 key：
- `onevue:auth:session:<id>`
- `onevue:auth:session-pending:<id>`
- `onevue:auth:user:sessions:<userId>`

这些 key 不共享 Redis Cluster hash slot。不能直接用一个 Lua 脚本同时改 generation、Session 和 user index。

可评审的候选结构是用户维度 hash-tag，例如：
- `onevue:auth:{u:<userId>}:generation`
- `onevue:auth:{u:<userId>}:sessions`
- `onevue:auth:{u:<userId>}:session:<sessionId>`
- `onevue:auth:{u:<userId>}:session-pending:<sessionId>`

但 Cookie 请求只有 sessionId，find 需要先通过单独的 owner pointer 查出 userId，再对用户 slot 内的 generation/session 执行原子读取校验。owner pointer 的写入/删除、过期、陈旧指针、随机 sessionId 永不复用及迁移期旧 key 处理都要设计；pointer 不能参与跨 slot Lua。候选 schema 未验证前不得宣称 Cluster 兼容。

### 4. 所有写入/撤销入口必须统一

至少覆盖：
- 登录：login、loginExternal；
- MFA：confirmMfaEnrollment、confirmMfaEnrollmentRotate、verifyMfa、verifyMfaRotate、recovery；
- 内部 JWT 刷新：refresh、me 触发的自动 refresh；
- 用户主动退出：logout、logoutAll；
- 管理员：adminResetMfa、用户停用/删除、管理员 revoke；
- 密码修改/重置及授权变更引起的会话失效；
- 所有 AuthSessionStore 实现、测试替身、codec、序列化兼容与所有直接 save/find/delete 调用。

每次 save 必须是 generation 校验 + Session 写入 + user index 登记的原子操作；find 必须 fail-closed 地验证 generation；refresh/upgrade 必须同时 CAS generation 与 Session version；全量撤销先推进 generation，再异步物理清理。

## 实施前的强制差异化测试

- SET 成功、索引登记失败，不允许留下可读取 Session；
- deleteAll 快照后并发 login，撤销后新旧 Session 均符合代际规则；
- generation 推进与 login 创建并发，旧 generation 写入被拒绝；
- generation 推进与 refresh/MFA upgrade 并发，旧快照不能复活；
- find 遇到 generation 缺失、不可读、不匹配、owner pointer 缺失/陈旧时 fail-closed；
- Redis 断连、部分命令失败、Pub/Sub 丢失、Worker 崩溃/重试/ACK 失败；
- Redis Cluster 同槽校验、CROSSSLOT 回归；
- Redis 数据恢复/全量重建及旧 Session 无 generation 的迁移策略；
- 跨租户 user-global generation 语义与平台管理员切租户行为。

复用现有 Redis IT 中已经覆盖的双实例共享、并发撤销幂等、Redis 不可用 fail-closed 和显式恢复重试；新增测试只补上述差异化缺口，避免重复公共 suite。

## 当前状态

- 源码静态审查：REVIEWED
- 竞态源码证据：CONFIRMED_BY_CODE_ORDER
- Redis 运行时复现：NOT_RUN
- Auth generation 实现：NOT_IMPLEMENTED
- Redis Cluster：NOT_VERIFIED
- Maven/JUnit/PostgreSQL/Redis/Gateway：NOT_RUN
- PR/合并/部署：NOT_CREATED / NOT_MERGED / NOT_DEPLOYED

## 下一步执行门禁

1. 先完成 AuthSessionStore 所有实现/调用点、Redis standalone/sentinel/cluster 配置和旧数据迁移全量枚举。
2. 由 Auth 与授权事务两条链共同评审 generation 权威源、提交时序和跨租户粒度；评审未通过前不写半成品接口。
3. 评审通过后建立独立 Auth generation 分支，一次性接入所有写入/读取/撤销入口及 codec/测试替身。
4. 对精确 SHA 执行 targeted/full suites：backend.compile-unit、backend.reactive-runtime、backend.postgres-transaction、cross.local-stack-smoke；真实 Redis Cluster 未可用时明确不支持/未验证，不得用 standalone 测试代替。
5. 更新 #1559、Code History、功能历史和每日流水；不创建 PR、不合并、不部署，除非获得明确授权。


## 补充：测试替身、JSON Codec 与 BFF 开关核对

追加读取的 Backend main 文件：

| 文件 | Blob SHA | 本轮确认 |
|---|---|---|
| `onevue-auth/src/main/java/com/onevue/auth/session/InMemoryAuthSessionStore.java` | `ed856dc867a29d89c6723b12810cc5aafb5b3e35` | BFF 关闭时注册；save/find/deleteAll 同样没有 generation 语义，必须与 Redis 实现同步升级，不能只修生产实现 |
| `onevue-auth/src/main/java/com/onevue/auth/session/AuthSessionCodec.java` | `2ca2cac12c2571448d343c5a59351bb7e33eb529` | 直接 Jackson 序列化/反序列化 AuthSession；新增 generation 字段后必须定义旧 JSON 缺字段行为，禁止无条件把旧会话赋成当前 generation |
| `onevue-auth/src/test/java/com/onevue/auth/session/RedisAuthSessionStoreTest.java` | `e893f277f5b6c6b8f06f54faee024540d045a5da` | 当前测试验证 SET/SADD/EXPIRE 分步行为和 deleteAll 快照清理；没有原子脚本、并发交错或 Cluster slot 测试 |
| `onevue-auth/src/test/java/com/onevue/auth/session/AuthSessionCodecTest.java` | `7037728664b7cf8b028efd53eca5eac7852300b6` | 当前只验证普通 round-trip、空/非法 JSON；没有旧版 Session JSON 迁移用例 |
| `onevue-auth/src/test/java/com/onevue/auth/bff/BffSessionServiceTest.java` | `3a36a4b2127ee765b501e4bdbaa3fe3f97b0a525` | 使用 InMemory store；generation 改造必须扩展此类对所有 BFF 写入路径的验证 |
| `onevue-auth/src/main/resources/application.yml` | `1b713006e48d98357eb84217499831bae464b809` | `onevue.auth.bff.enabled` 默认 false；Redis Store 与 InMemory Store 由该开关选择。实际生产/Nacos/环境变量开关值仍需部署配置证据，不能从默认值推断运行状态 |

### 新增迁移门禁

- AuthSession record 增加 generation 后，Jackson 对历史 JSON 的缺字段反序列化行为必须显式测试。
- 迁移策略只能选择明确的 fail-closed 失效/重新登录，或有界且可审计的双读迁移；不得缺字段默认为当前 generation。
- Redis Store 与 InMemory Store 必须共享同一接口契约和并发语义；测试替身不能弱化 generation fencing。
- BFF 默认关闭只是 application.yml 默认值；生产实际开关与 Nacos 覆盖尚未核验，标记 RUNTIME_NOT_VERIFIED。


## 再补充：管理员 MFA 重置的会话清单 fail-open

### 精确源码证据

- Backend `RedisAuthSessionStore.java` blob：`9004e30efbe4b8a19a6dfc7fc9915fc1a62a472f`
  - `findAll(now)` 扫描正式 Session 和 pending Session key，读取 JSON、解码并过滤过期记录。
  - 整个 Flux 链末尾有 `onErrorResume(error -> log.warn(...); return Flux.empty())`。
  - 因此 Redis SCAN、GET 或 JSON decode 的任何异常都会被折叠成“没有会话”，调用方无法区分“确实为空”和“清单读取失败”。
- Backend `BffSessionService.java` blob：`60133acfcee5e444c7c6ea35198713092c2007f0`
  - `adminResetMfa` 对 `sessionStore.findAll` 过滤目标用户、收集 sessionIds。
  - 收集完成后创建 revokeId/状态记录，再 bump DB authVersion、投影 Redis、执行 `deleteAllByUserId`、重置 MFA、发布撤销状态。
  - 因为 Store 已吞掉异常，清单读取失败时这里会收到空 sessionIds，仍然可能继续后续流程。
- 对照 `deleteAllByUserId`：该方法按 user index 删除 Session 并发布撤销事件；所以不能推断这一定导致目标 Session 未删除。但 WebSocket/revocation status 所需 sessionIds 可能缺失，最终状态可能错误地呈现为没有待撤销会话。

### 修复要求

1. `findAll` 不得将 Redis/解码异常转换为空结果；应向上传播错误或返回显式的 incomplete/error 结果。
2. 管理员 MFA 重置必须在会话清单不完整、扫描异常、解码异常时 fail-closed，禁止继续 MFA reset。
3. 若业务允许部分会话清单，应显式标记 incomplete，并禁止把它作为完整撤销状态报告；更安全的默认是失败终止。
4. 对 Redis SCAN 失败、单 key GET 失败、单条 JSON 解码失败分别添加测试，断言 adminResetMfa 不执行 bumpAuthVersion、deleteAll、MFA reset 或 publish。
5. 还需评估 `findAll` 的扫描一致性：Redis SCAN 本身不是快照，运行中创建/删除的 Session 可能使列表不完整。管理流程不应把 SCAN 结果当作可靠撤销全集；可改用用户索引枚举并与 generation/DB 授权版本结合，或直接使用持久化撤销事件清单。

### 当前状态

- 静态调用链问题：REVIEWED / CONFIRMED_BY_CODE_PATH
- 运行时复现：NOT_RUN
- 修复：NOT_IMPLEMENTED
- 回归测试：NOT_ADDED


## 独立修复分支：管理员 MFA 会话清单 fail-closed（2026-12-10）

### 分支与提交

- Backend 分支：`fix/admin-mfa-session-scan-fail-closed-20261210`
- 基线：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- 当前 compare：ahead 3 / behind 0
- 生产代码提交：`6fe780453d2a73d697f7fe7b456db878afbc1ebf`
- Redis Store 测试提交：`9c72a4975c6b76cdc738f376a411d18ba00a3cf6`
- BFF 管理员流程测试提交：`cd91822a9d92cb54557118d99724c87a6c1d4a48`

### 实际代码变更

1. `RedisAuthSessionStore.findAll` 移除吞错的 `onErrorResume(... Flux.empty())`。SCAN、GET、JSON decode 错误现在向调用方传播，不再伪装成空会话清单。
2. `RedisAuthSessionStoreTest` 新增三项差异测试：
   - SCAN 失败向上传播；
   - 单条 Session GET 失败向上传播；
   - JSON decode 失败向上传播。
3. `BffSessionServiceTest` 新增管理员 MFA 重置清单异常测试：注入 findAll 失败的 AuthSessionStore，断言错误向上游传播、目标 Session 保留、authVersion bump/投影和 MFA reset 均不执行。

### 验收状态

- GitHub 源码变更已提交：YES
- 精确分支 compare：ahead 3 / behind 0
- 静态变更审查：REVIEWED
- Maven compile：NOT_RUN
- RedisAuthSessionStoreTest：ADDED_NOT_RUN
- BffSessionServiceTest：ADDED_NOT_RUN
- 真实 Redis / WebSocket / Gateway：NOT_RUN
- GitHub Actions 精确 SHA 结果：NOT_CHECKED
- PR / merge / deploy：NOT_CREATED / NOT_MERGED / NOT_DEPLOYED

注意：该修复消除 findAll 错误被吞成空清单的问题，但 Redis SCAN 不是原子快照；并发创建/删除期间的全集完整性仍需 generation/user-index 协议解决。该分支不是 Auth Session generation 的替代实现。


### 分支验收状态刷新（精确 SHA）

- 最新分支 HEAD：`cd91822a9d92cb54557118d99724c87a6c1d4a48`
- compare：main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde` → branch，ahead 3 / behind 0。
- `fetch_commit_workflow_runs(event=push)`：空列表（未发现该 SHA 的 push workflow run）。
- `get_commit_combined_status`：statuses 空列表。
- 本地 Maven/测试 runner：当前对话没有可执行仓库工作区，未执行；不得将空 CI 记录解释为 PASS。
- 最终验收仍为：STATIC_REVIEWED；MAVEN_NOT_RUN；RedisAuthSessionStoreTest NOT_RUN；BffSessionServiceTest NOT_RUN；Redis/WebSocket/Gateway NOT_RUN。


## 2026-12-10 再复核：管理员 MFA fail-closed 测试静态一致性

### 精确分支状态

- Backend main：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- 修复分支：`fix/admin-mfa-session-scan-fail-closed-20261210`
- HEAD：`cd91822a9d92cb54557118d99724c87a6c1d4a48`
- 当前 main compare：ahead 3 / behind 0；merge base 与 main HEAD 相同，未发现主干漂移。

### 测试代码二次静态审查

重新读取分支上的 `BffSessionServiceTest.java`、`AuthSessionStore.java`、`BffSessionService.java` 和 `UserService.java`：

1. 新增的失败 Store 替身实现了接口当前全部五个方法（save/find/delete/deleteAllByUserId/findAll），`findAll` 明确返回指定异常。
2. 管理员 MFA 流程测试通过 `ReflectionTestUtils` 注入 mock `AuthVersionStore`；目标用户存在性查询有 mock 返回值，测试不会因前置租户/用户检查而提前失败。
3. 断言清单异常原样传播、`UserService.bumpAuthVersion` 从未调用、`AuthVersionStore.set` 从未调用、`MfaService.reset` 从未调用，且目标 Session 仍存在。
4. 测试覆盖的是 findAll 失败后的流程中止，不代表 Redis SCAN 的并发快照完整性已经解决。

### 验收边界刷新

- 静态测试一致性审查：REVIEWED
- Java 编译：NOT_RUN
- `RedisAuthSessionStoreTest`：NOT_RUN
- `BffSessionServiceTest`：NOT_RUN
- Redis/WebSocket/Gateway 联调：NOT_RUN
- 精确 HEAD push workflow：空列表，无运行记录
- 精确 HEAD combined status：空列表
- PR / 合并 / 部署：NOT_CREATED / NOT_MERGED / NOT_DEPLOYED

本次复核未获得可执行仓库工作树或本地 Runner，因此不宣称编译或测试通过。下一步仍应先取得可信 Runner 的 targeted compile/test 证据，再继续 Session generation 协议实现；不得用静态审查替代运行时验收。


## 并行 P0 分支状态对照（2026-12-10 再刷新）

对三个已建立的权限/会话修复分支重新以 Backend `main` 比较，并按各自精确 HEAD 查询 push workflow 与 combined status：

| 分支 | 精确 HEAD | 相对 main | Push workflow | Combined status |
|---|---|---:|---|---|
| `fix/admin-mfa-session-scan-fail-closed-20261210` | `cd91822a9d92cb54557118d99724c87a6c1d4a48` | ahead 3 / behind 0 | 空列表 | 空列表 |
| `fix/password-reset-auth-version-outbox-20261210` | `cb9f3839bfb695196a591eefee1dd8b5c3c398b6` | ahead 2 / behind 0 | 空列表 | 空列表 |
| `fix/mfa-recovery-session-id-rotation-20261210` | `4868280933bb2a1b307c6af52b73430163aeb617` | ahead 6 / behind 0 | 空列表 | 空列表 |

三条分支的 merge base 均为当前 main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`，当前均未落后 main。所有编译、单测、PostgreSQL IT、Redis/Gateway 联调仍是 NOT_RUN；空 workflow/status 不代表通过。

### 集成顺序与冲突控制

- 密码重置分支主要改动 `PasswordResetService.java` 和新增 PostgreSQL IT，与两个 Session 分支的生产文件改动范围不同；但其 authVersion Outbox 需要和 Gateway 旧 JWT 拒绝链路联合验收。
- MFA 恢复码轮换分支改动 `BffSessionService.java`、`BffMfaController.java` 及两类测试；它解决旧 Session ID 重写和浏览器 HttpOnly Cookie 断链，不解决 generation 并发 fencing。
- 管理员 MFA fail-closed 分支改动 `RedisAuthSessionStore.java` 和 BFF/Redis Store 测试；它解决 findAll 错误吞噬，不解决 SCAN 快照一致性。
- 三条分支都从同一 main 基线分叉，不能把“各自 ahead”解释为互相包含。集成时应在临时集成分支按文件依赖顺序重放/合并并处理 BFF 测试文件重叠，再统一跑 targeted suites；未经授权不创建 PR、不合并主干。
- Auth Session generation 仍是后续统一架构改造，预计会同时触及 Store 接口、Redis/InMemory 实现、Codec、BFF 写入入口和测试。应先定协议再集成，避免先合并局部修复后反复改写同一调用链。

本轮仅刷新 GitHub compare 与精确 SHA 状态查询，没有运行本地构建或修改上述三个产品分支。


## 管理员 MFA 清单失败测试补强（2026-12-10）

在 fail-closed 分支继续补强流程级回归断言：

- 新提交：`0f80f3db113f1c54666cf4e301b124efac98922e`
- 修改：`onevue-auth/src/test/java/com/onevue/auth/bff/BffSessionServiceTest.java`
- 新增 `AtomicInteger deleteAllCalls` 计数；失败 Store 的 `deleteAllByUserId` 被调用时计数。
- 在 `findAll` 注入异常的测试中，除原有 authVersion bump/投影、MFA reset 不执行和目标 Session 保留断言外，新增 `deleteAllCalls == 0`，直接证明流程不会继续调用全量物理删除。
- 分支 HEAD 更新为 `0f80f3db113f1c54666cf4e301b124efac98922e`，相对 main ahead 4 / behind 0。
- 精确 HEAD push workflow 与 combined status 仍为空；编译及测试 NOT_RUN。

这是一项测试断言增强，不改变生产代码；不代表测试已执行。