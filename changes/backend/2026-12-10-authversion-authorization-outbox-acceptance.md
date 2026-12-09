# AuthVersion 授权变更撤权链路复核（2026-12-10）

## 关联工作项

- [#1559 授权变更后的 JWT 与会话撤权传播](https://github.com/jake1012wj/onevue-webflux/issues/1559)
- [#1586 Outbox Redis 成功后 PostgreSQL ACK 失败恢复](https://github.com/jake1012wj/onevue-webflux/issues/1586)
- [#1582 历史 MFA Reset 修复分支](https://github.com/jake1012wj/onevue-webflux/pull/1582)（CLOSED、未合并）

## 当前 main 静态源码发现

本轮重新读取当前 main 的 `onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`：

1. `saveUserDataPermissions` 使用 `@Transactional(transactionManager = "transactionManager")`。先锁定用户行并比较 scope 集合；真实变化时重建 `onevue_user_data_scope`，随后调用 `authVersionOutboxProducer.recordUserChanges(List.of(userId), tenantId, "USER_DATA_SCOPE", "user:" + userId)`。
2. `assignRoles` 使用 `@Transactional`，通过 `replaceRolesAndRecord` 锁定用户行、比较角色集合；真实变化时更新角色关联并调用 `recordUserChanges(..., "USER_ROLE_ASSIGNMENT", ...)`。
3. 因此旧验收记录中“上述两个方法未见 authVersion bump/Outbox”的静态结论已过期。当前只能标记为 STATICALLY_WIRED，不能据此宣称数据库事务、Redis 投影或 Gateway 旧 JWT 撤销已通过。
4. `assignRolePermissions` 仍表现为先调用 `roleService.assignPermissions`，再对用户列表执行 `concatMap(sessionRevoker::revokeAll)`；当前方法未见直接 Outbox 调用或自身事务声明。必须继续确认 roleService 是否在角色权限变更事务内为全部受影响用户写入持久化 Outbox。若仅依赖逐用户 Session revoke，中途失败可能造成部分用户旧 Bearer JWT 继续有效。

## 历史失败必须正确归类

- PR #1582 历史 SHA `1dac7dadea12e4cfa721107b2a76cd35f991d2ab` 的 testCompile AssertJ 重载歧义属于该历史提交。
- 后续 SHA `4123089747eef4a17796bc20f60e08fcc3113544` workflow 为 CANCELLED，不是 PASS。
- 当前 main 的 `UserServiceImplAuthVersionTest.java` 已不包含历史报错表达式；不能将旧分支失败说成当前 main 故障。
- MFA Reset Outbox 的 V291 Flyway/PostgreSQL 事务和 Worker 恢复仍 NOT_VERIFIED。

## 必须补齐的验收

- 在真实 PostgreSQL 中证明用户角色/数据范围更新与 auth-version Outbox 插入原子提交。
- 证明 Worker 投影成功后 ACK 失败、进程崩溃、租约过期和重试后的最终一致性。
- 证明 Redis auth_version 更新后 Gateway 拒绝旧 JWT；不能把 BFF Session 删除等同于 Bearer JWT 撤权。
- 覆盖角色权限码变更的并发成员变化、Outbox 覆盖完整性和部分失败恢复。
- 验证 Redis 缺失/超时/重启、DB/Redis 版本不一致时 fail-closed 语义。
- 每次验收记录精确 SHA、实际命令、退出码、测试数量、日志路径；未执行保持 NOT_RUN。

## 当前分类

| 工作项 | 状态 |
|---|---|
| saveUserDataPermissions -> Outbox | STATICALLY_WIRED |
| assignRoles -> Outbox | STATICALLY_WIRED |
| 上述两条真实 PostgreSQL 原子性 | NOT_VERIFIED |
| Worker -> Redis -> Gateway 旧 JWT 拒绝 | NOT_VERIFIED |
| assignRolePermissions 完整 Outbox 覆盖 | NOT_VERIFIED |
| MFA Reset V291/PostgreSQL 恢复 | NOT_VERIFIED |

本轮只读取源码并更新验收知识，没有提交产品代码，没有运行 Maven、PostgreSQL、Redis 或 Gateway 测试。

---

# Auth Version Outbox 跨组件恢复验收（2026-12-10）

## 关联工作项

- [#1586 Outbox Redis 成功后 PostgreSQL ACK 失败集成恢复测试](https://github.com/jake1012wj/onevue-webflux/issues/1586)
- [#1559 授权变更后的 JWT 与会话撤权传播](https://github.com/jake1012wj/onevue-webflux/issues/1559)

## 当前 main 源码锚点

| 文件 | 当前 main blob SHA |
|---|---|
| `AuthVersionOutboxWorker.java` | `86d6452bed4feba0cfe16527cccf631d4440c3b3` |
| `AuthVersionOutboxRepository.java` | `25d7722f1787069f4300bb6a8f726ed7ea209f4b` |
| `AuthVersionOutboxRepositoryPostgresIT.java` | `91c68e835dda516334120a598fcb85398a88b7d5` |
| `AuthVersionOutboxWorkerTest.java` | `7c9457b024d2247dc6b1d3ba2e2a675836059810` |

## 已有覆盖边界

- Worker Mockito 单测 `acknowledgementFailureAfterSuccessfulProjectionMustScheduleRetry` 已覆盖 projection 成功、markDelivered 抛错、调用 `markRetry(OUTBOX_ACK_FAILED)`。
- PostgreSQL Repository IT 已覆盖并发 claim、attempt_count、claim token fencing、lease 过期、RETRY/DEAD、旧 token 不可 ACK。
- 两者尚未组合为真实 PostgreSQL + Redis + Worker 跨组件测试；不能把 Mockito 单测或 Repository IT 记为端到端恢复 PASS。

## 新发现的可观测性风险

`AuthVersionOutboxWorker.recordFailure` 对 `repository.markRetry(...)` / `markDead(...)` 返回的 Boolean 使用 `.then()` 丢弃了更新结果。当租约已失效、fencing 更新返回 false 时，本轮 Worker 仍可能正常结束，掩盖当前 Worker 已失去租约的事实。

建议保留 token fencing 语义，并补充：
- 检查 false 更新结果，记录结构化日志/指标；
- 区分“ACK 提交失败但事件已 DELIVERED”的不确定提交结果与“仍持有租约可转 RETRY”；
- 不允许旧 token 将 DELIVERED 降级为 RETRY；
- 测试断言状态迁移失败不会被记为成功恢复。

## 建议集成测试矩阵

1. 使用真实隔离 PostgreSQL 与真实 Redis projection store，写入唯一 user/event。
2. 使用仅测试代码中的一次性 repository decorator：第一次 `markDelivered` 抛错，后续调用委托真实 PostgreSQL Repository；生产代码不增加故障注入开关。
3. 第一次 Worker 执行后，断言 Redis auth_version 已推进；读取 Outbox status、attempt_count、last_error_code、claimed_by、claim_token、claimed_until、delivered_at。
4. 让 RETRY 到期后再次运行 Worker；重复投影相同或更低版本，断言 Redis CAS 不回退，最终事件 DELIVERED 且 claim 字段清空。
5. 覆盖 ACK 实际已提交但客户端观察到异常的不确定提交；旧 token 的 markRetry 必须无法覆盖 DELIVERED。
6. 覆盖 Redis 投影成功后 Worker 崩溃、租约到期、另一 Worker 重领并幂等投影的恢复。
7. 测试清理仅删除当前测试 event_id 与隔离 Redis key；禁止 FLUSHDB、KEYS、通配符或 tenant-wide delete。

## 当前状态

- Worker mock ACK failure：UNIT_COVERED。
- PostgreSQL Repository lease/token 测试：SOURCE_PRESENT，实际 CI 执行状态按精确 SHA 单独记录。
- PostgreSQL + Redis + Worker recovery：NOT_RUN。
- Crash / ambiguous ACK commit recovery：NOT_VERIFIED。
- 本轮未运行 Maven、Redis 或 PostgreSQL 测试。


---

## 2026-12-10 重复验收去重与复用登记

### 本轮执行规则
本轮复核先读取 agents/verification.md、knowledge/unified-acceptance-rules.md、knowledge/repeated-issues.md 和本文件既有记录。后续不得按 Issue/PR/会话重新跑一遍所有 Outbox 测试；必须按 suite 依赖与变更路径选择。

### 授权撤权 suite 去重矩阵

| feature_key | suite_key | 已有证据/覆盖 | 本轮策略 | 触发重验条件 |
|---|---|---|---|---|
| authz-outbox | authz.outbox.postgres-state-machine | PostgreSQL IT 源码覆盖 claim、fencing、lease、retry/reclaim、delivery、终态不可变；历史记录未提供本轮实际运行命令与报告 | REUSE_SOURCE_COVERAGE，不重复设计同一组状态机用例；实际执行状态仍 NOT_RUN/NOT_VERIFIED | Repository SQL、状态约束、lease/token 或迁移变化 |
| authz-outbox | authz.outbox.producer-unit | Producer 参数边界测试源码已存在 | REUSE_SOURCE_COVERAGE，不重写相同参数边界测试 | Producer 参数、事件白名单、版本 bump/insert 编排变化 |
| authz-authorization | authz.authorization.transaction-proxy | Mock TransactionManager 代理/rollback 测试源码存在 | REUSE_SOURCE_COVERAGE；不能当真实事务 PASS | 事务注解、manager、传播或代理调用方式变化 |
| authz-authorization | authz.authorization.postgres-atomicity | 尚无真实授权关系 + auth_version + Outbox 联动证明 | NEW / NOT_RUN | 需新增 PG 成功、失败回滚、批量回滚、外层事务 join、并发测试 |
| authz-outbox | authz.outbox.redis-worker-recovery | Worker Mockito ACK failure 与 PG Repository 状态机分别存在 | TARGETED；只补真实 PG+Redis+Worker 跨组件恢复，不重复两边既有单层覆盖 | Worker/Redis projection/ACK/租约恢复实现变化 |
| authz-gateway | authz.gateway.jwt-revocation | Gateway filter 与 Redis fail-closed 有源码/局部测试线索；真实旧 JWT 拒绝 E2E 未证明 | TARGETED / NOT_RUN | JWT claims、AuthVersionFilter、Redis projection/fail-closed 或路由链变化 |
| auth-session | authz.session.core-isolation | PR #1594 Controller mock Cookie 测试已合并；真实 Redis+PG+BFF+Gateway E2E 未运行 | REUSE mock layer；真实跨层 suite 单独保留 NOT_RUN | Auth session store、AI lease、Bean/transaction/Reactor Context、Redis namespace 或 cleanup 变化 |

### 防止重复劳动的硬约束
1. PostgreSQL Outbox state-machine、Producer 参数边界、Mock transaction proxy 不得每轮从零重新设计或重复声称覆盖原子性。
2. 新增 authz.authorization.postgres-atomicity 必须使用真实业务写入口和真实 PostgreSQL；不得把已有状态机 IT 扩写成含糊的“全链路通过”。
3. Redis Worker recovery 与 Gateway JWT revocation 是两个独立 suite；Worker 投影成功不能替代 Gateway 对旧 JWT 的拒绝。
4. AI Session isolation 与 AuthVersion Outbox 不合并成一个巨大测试；只对共享依赖和实际变更边界执行必要回归。
5. 每次新增验收记录先引用本表，再写精确 SHA、命令、exit code、用例数、日志路径；本轮未执行的仍为 NOT_RUN。


---

## 2026-12-10 BFF 内部 JWT 续期与 Mobile 版本投影复核（Backend main）

### 精确基线

- Backend main commit：`b67023b6f4038da808b0b6a917c2dd6d5f4262c1`。
- `BffSessionService.java` blob：`7583e6c9fedd5808ade8c85d22b40710d7fb585b`。
- `AuthSession.java` blob：`07eec90e9db6f078fa7f77c41a738de0fb0b73e5`。
- `TokenServiceImpl.java` blob：`889f9052cedd2bb9fde4a181d511935dfd200719`。
- `MobileLoginController.java` blob：`2f088861fd3e7ec54159dcf3e19a4ac0b9a0d296`。
- `AuthVersionFilter.java` blob：`61cc19898d4ff127ba5cbd60cf3f1db3adea41ef`。

### 已确认缺口

1. BFF 登录链路会在认证后调用 AuthVersionStore.set，并将当时的内部 JWT 存入 AuthSession；但 AuthSession record 没有持久化数据库 authVersion 字段，只有独立的 session.version。
2. BffSessionService.toAuthContext(session) 只恢复 userId、username、tenantId、memberRole、platformAdmin、roles、permissions，没有恢复 authVersion。
3. BFF refresh、me 自动续期，以及 MFA verify/upgrade/rotate 等重签路径复用 toAuthContext(session)。TokenServiceImpl.generateToken 对缺失 authVersion 默认签发 1。
4. Gateway AuthVersionFilter 对普通 API JWT 要求 userId/authVersion，Redis key 缺失或版本不匹配均拒绝；Redis 故障返回 503。因此用户 auth_version 大于 1 后，BFF 续期路径可能签发 authVersion=1 的内部 JWT 并被 Gateway 拒绝，形成会话续期可用性问题。
5. 修复不能只是把 session.authVersion 复制进旧 roles/permissions 后重新签名：若权限已变化，这会用最新版本给旧授权快照盖章。BFF 每次重新签发必须重新从 AuthService 按 userId + tenantId 加载当前用户状态、成员关系、roles、permissions 和 DB authVersion，再用该新鲜 AuthContext 签发，并将会话授权快照同步更新；MFA 级别/会话 ID 等状态应保留。
6. MobileLoginController 的 login/refresh 都通过 AuthService 获取带 DB authVersion 的 AuthContext，但 issue() 只 generateToken 并写 Refresh Token/设备索引，没有调用 AuthVersionStore.set，也未见对当前投影版本的显式确认。若 Redis projection key 尚未建立，Gateway 按 fail-closed 会拒绝该 Mobile Access Token；需在签发前确保投影至少推进到认证上下文版本，且投影必须单调，不能覆盖更高版本。
7. Mobile refresh 当前先删除旧 Refresh Token，再 authenticateExternal 和签发新 Token；认证、签名或后续 Redis 写入失败会消耗旧 Refresh Token 且没有新 Token。需设计原子轮换/幂等恢复，不能简单把删除挪到最后而不处理并发双重兑换。

### 变更与验收策略

- 新 suite：`authz.session.bff-authversion-refresh`，覆盖 auth_version>1 的 refresh/me 自动续期/MFA step-up，验证重签 JWT 的 authVersion 与当前 roles/permissions 一致；权限收紧后旧 Session 不得重新签出旧权限。
- 新 suite：`authz.mobile.authversion-projection`，覆盖 Redis key 缺失、投影落后、投影领先、Redis 故障及签发顺序；不得以仅生成 JWT 证明 Gateway 可用。
- 新 suite：`authz.mobile.refresh-rotation-recovery`，覆盖 refresh 兑换并发、认证失败、签名失败、Refresh Token 写入失败和重试幂等。
- 复用现有 BffSessionServiceTest / MobileLoginControllerTest 的 mock 编排覆盖；只补 authVersion>1、新鲜授权快照与真实 Redis+Gateway 行为，不重复跑未变化的普通登录表单校验。
- 真实 Redis + Gateway JWT 仍 NOT_RUN；目标 PostgreSQL/Redis runtime 状态 NOT_VERIFIED。

本轮为当前 main 源码静态审查与历史更新；没有修改 Backend 产品代码或测试源码，没有运行 Maven、PostgreSQL、Redis、Gateway 或 E2E。上述新 suite 均 NOT_RUN。


---

## 2026-12-10 Backend main Push CI 实际结果（精确 SHA）

- Repository：`jake1012wj/onevue-webflux`
- Branch：`main`
- Commit SHA：`b67023b6f4038da808b0b6a917c2dd6d5f4262c1`
- Workflow：`backend-ci`，Run #9683 / ID `48351557427`，event=`push`，结论 `success`。
- Runner：`onevue-mac-webflux-2`，runner_id=`22`，labels=`self-hosted, macOS, ARM64, onevue-mac`。
- Unit tests Job ID `148503099738`：completed/success。
- Alert adapter security smoke Job ID `148503100282`：completed/success。
- PostgreSQL integration tests Job ID `148503100331`：completed/success。
- PostgreSQL job 中 RBAC 用户授权、RBAC 机构授权、RBAC 菜单数据策略、授权版本 Outbox PostgreSQL 状态机、授权版本 Outbox R2DBC 仓储并发、权限仓储行锁等步骤均为 completed/success。
- Workflow API 当前没有发布 artifacts（total_count=0）；本轮读取到的 job/step 元数据未提供每个测试套件的命令行、测试总数/通过数及日志文件路径。因此记录为 **PUSH_CI_SUCCESS（工作流/Job/列出步骤成功）**，不把它伪装成带完整命令/计数/日志的本地验收证据。
- 该 Run 的 Outbox 覆盖限于现有状态机和 R2DBC 仓储并发步骤；不能替代本文件中的 `authz.authorization.postgres-atomicity`、真实 Redis+Worker 恢复、Gateway 旧 JWT 撤权或 BFF/Mobile 新增 suite。

Admin main commit `fcc557386d2684c035f3e0ce97d64e392881d99d` 的 Push Run #2977 / ID `48352181188` 在本轮读取时仍 queued；三个 Job 的 steps 为空，保持 QUEUED/NOT_RUN，不记 PASS。


---

## 2026-12-10 BFF 重签授权快照修复 PR #1598

### 代码基线与范围

- Repository：`jake1012wj/onevue-webflux`
- Base：`main@b67023b6f4038da808b0b6a917c2dd6d5f4262c1`
- Branch：`fix/bff-session-fresh-auth-context`
- Exact HEAD：`31f099acf1afa86f057dc64ef1c9ae4d5a5bfaf8`
- PR：[#1598](https://github.com/jake1012wj/onevue-webflux/pull/1598)，Draft/Open。
- Compare：ahead 4 / behind 0；2 files：BffSessionService.java、BffSessionServiceTest.java。

### 修复说明

- BFF 内部 JWT 每次重签前调用 `AuthService.authenticateExternal(userId, tenantId)` 重新加载当前授权上下文，包含当前角色、权限、DB authVersion 与租户成员状态。
- 新鲜 roles/permissions、memberRole、platformAdmin、tenant code/name 同步更新 AuthSession，再传给 TokenService；拒绝身份/租户漂移，不允许旧权限快照搭配新版本。
- 覆盖 refresh、MFA verify/upgrade、confirm enrollment rotate、verify rotate 等重签路径；保留 MFA/session 生命周期字段。
- 测试调整为验证 refresh 后会话角色/权限从当前认证上下文刷新，并验证调用 authenticateExternal。

### 验收状态

- Suite：`authz.session.bff-authversion-refresh`，当前代码已包含定向单测，但未获得运行结果。
- PR workflow：`backend-ci` Run #9687 / ID `48374776875`，event=pull_request，精确 HEAD 如上。
- PostgreSQL integration tests Job ID `148556406310` 已开始执行；初始读取时仍在 checkout 阶段，后续所有 PostgreSQL suite pending。Unit tests Job ID `148556406835` queued；Alert adapter smoke Job ID `148556407103` queued。
- 本地 Maven/JUnit：NOT_RUN。真实 Redis + Gateway 撤权：NOT_RUN。尚无 completed conclusion、测试计数、exit code 或日志文件路径。
- 不将 workflow queued/in_progress 标记为 PASS；该 workflow 的全量 PostgreSQL job 也不能自动替代本次 BFF Redis+Gateway 端到端验收。

### 风险与后续

- 本 PR 不更改 Auth 登录入口、Gateway filter、JWT audience、租户隔离策略；认证上下文重载失败时 fail-closed。
- 需要在精确 HEAD 上等待 Unit tests Job 执行，核对 BffSessionServiceTest 的编译与测试结果；如失败只针对该 suite 修复。
- 后续单独补真实 Redis + Gateway：权限收紧后旧 session refresh 不得签出旧权限；authVersion 与新鲜授权快照必须一致。

### 精确 HEAD 增量修正

- 新增 fail-closed 回归测试：当前认证上下文无法加载时，refresh 不得签发 Token，旧 Session JWT 不变。
- 最终当前 PR HEAD：`90310ae2040e8fc43ea4e5fd60cd806c332788fc`；ahead=5 / behind=0；仍仅 2 个文件。
- Run #9687（旧 HEAD `31f099...`）只适用于旧提交，不作为最终 HEAD 结果。
- 最终 HEAD 对应 workflow run ID `48375067525`，当前 status=PENDING，尚未生成 jobs；无执行步骤、exit code、测试计数或日志。
- 因此最终 HEAD 的 `authz.session.bff-authversion-refresh` 仍 NOT_RUN；本地 Maven/JUnit 与 Redis+Gateway E2E 仍 NOT_RUN。

### authVersion 透传修正（必须作为当前实现依据）

静态复核发现若仅把 fresh AuthContext 中的 roles/permissions 复制到 AuthSession，再调用旧 `toAuthContext(session)`，会丢失 LoginUser.authVersion，TokenService 仍可能走默认版本。已在同一 PR 内修正：

- `refreshAuthorizationSnapshot` 返回 `FreshAuthorizationSnapshot(AuthSession session, AuthContext context)`。
- TokenService 直接接收原始 fresh AuthContext（包含 DB authVersion）；AuthSession 副本只用于持久化最新授权展示快照。
- 删除旧的 Session→AuthContext 重建方法，避免再丢失 authVersion。
- 测试现在断言 TokenService 实际收到 authVersion=7，并增加认证上下文加载失败时 fail-closed、旧 JWT 不变的测试。
- 当前最终 HEAD：`097cb00f640940cc37206d51dcbfc8cc520a535f`；base `b67023b6f4038da808b0b6a917c2dd6d5f4262c1`；ahead=8 / behind=0；2 files。
- 最终 HEAD workflow run ID `48375384074` 当前 PENDING，尚无 jobs；本地 Maven/JUnit NOT_RUN。此前 run 对旧 SHA 的状态不得外推到当前 SHA。

### 精确 SHA testCompile 失败及修复追踪

- SHA `097cb00f640940cc37206d51dcbfc8cc520a535f` 的 Unit tests Job `148560072804` 在 Maven `testCompile` 阶段失败，编译器定位 `BffSessionServiceTest.java:332`：缺少 `argThat` 静态导入。此为测试源码编译错误，不是业务断言失败。
- 同一 Job 在失败前已完成 209 个测试（0 failures/errors/skipped），但这些模块测试不包括编译失败的 onevue-auth 测试类，不能宣称整个 Unit suite PASS。
- 已补入 `import static org.mockito.ArgumentMatchers.argThat;`。
- 最新 HEAD：`8d063a43ef3b12b5730da1965c8316909b33c7b3`，ahead=9 / behind=0，2 files。
- 对应 PR workflow Run #9689 / ID `48376062116` 当前 PENDING、尚无 jobs；修复后 testCompile 尚未复验。artifact storage quota 在旧 run 中耗尽，导致 artifact upload step 失败；应区分 Maven test step 与 artifact upload step。

### 最新 fail-closed 校验与精确 HEAD

- 在 fresh context 校验中增加 DB authVersion 非空且 >=1 的硬条件；缺失时拒绝签发，不能依赖 TokenService 的默认版本。
- BFF 测试 fixture 显式提供 authVersion=1；新增缺少 authVersion 时拒绝 refresh、旧 JWT 不变的回归用例。
- 前一 SHA `097cb00f640940cc37206d51dcbfc8cc520a535f` 的 `argThat` 静态导入编译错误已在后续提交补齐。
- 当前最终 HEAD：`797937125df9c143721cba811b32b7334fbb6dc0`，ahead=12 / behind=0；2 files。
- 对应 workflow Run #9691 / ID `48376333444` 当前 PENDING，尚无 jobs；因此 testCompile 和定向 BFF suite 仍待重新执行。


### BFF PR #1598 最终 HEAD CI 复验结果（2026-12-10）

- Exact HEAD：`797937125df9c143721cba811b32b7334fbb6dc0`，与 backend-ci Run #9691 / ID `48376333444` 的 `head_sha` 完全一致，event=pull_request，workflow conclusion=success。
- Unit Job `148568050129`：completed/success；命令 `./mvnw -B -ntp test`；`TOTAL: tests=2506 failures=0 errors=0 skipped=5`。报告目录：`/Users/davey/onevue-ci-reports/unit/48376333444-1`（869 files）。
- PostgreSQL Job `148568049568`：completed/success；`TOTAL: tests=553 failures=0 errors=0 skipped=1`；AI Dev 子集 `AI_DEV_TOTAL: tests=123 failures=0 errors=0 skipped=1`。报告目录：`/Users/davey/actions-runner-webflux/_work/_temp/onevue-ci-reports/integration/48376333444-1`（113 files）。
- Alert adapter security smoke Job `148568050523`：completed/success。
- Unit/PostgreSQL 报告来自 self-hosted runner 工作目录；当前 job wrapper 未返回 runner_id/name，故不补猜测 runner 名称。
- 这是 HOSTED_CI / CI_SUPPLEMENTAL PASS，不是 LOCAL_ACCEPTANCE PASS。当前本地 Maven/JUnit 未执行；真实 Redis + Gateway Mobile AuthVersion 联动仍 NOT_RUN。
- 此次成功修复了此前 testCompile 缺少 `argThat` 静态导入的问题；最终 SHA 的 Unit testCompile 和测试均通过。
