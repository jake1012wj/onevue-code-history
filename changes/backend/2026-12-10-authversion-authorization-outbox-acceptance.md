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
