# 认证、授权与会话撤权安全边界规则

> 规则编号：AUTHZ-REVOCATION-RULES-001
> 生效日期：2026-12-17
> 适用范围：onevue-webflux、onevue-admin、onevue-gateway、onevue-auth、onevue-ops 及所有调用认证/授权/会话能力的模块。
> 规则级别：MUST；本文件是认证、授权版本传播、BFF Session 撤销和 MFA Refresh 的专项约束。与通用工程规则同时生效。

## 1. 核心安全原则

1. MFA 是认证强度与身份验证状态，不是授权模型；RBAC、Permission-Based PBAC、Policy-Based PBAC、ABAC 及未来 ReBAC 不得混淆。
2. 所有生产授权决策必须有可信 Subject/Resource/Action/Environment 属性，统一 PDP 决策、PEP 强制执行、PIP 提供可信属性；前端菜单/按钮隐藏不是安全控制。
3. 未经批准的 Shadow Policy 只能记录评估结果，不得连接生产 PEP、改变 Controller/业务查询结果或绕过现有 RBAC。PBAC/ABAC 从 Shadow 到生产必须经过单独评审、威胁分析、逐步放量和回滚门禁。
4. ReBAC 可作为目标架构候选，但在用户明确批准实施前，不新增生产代码、表结构、迁移或执行链路。
5. 认证版本、MFA 状态版本、BFF Session generation 是不同安全维度，不能相互替代或共用一个版本字段表达。

## 2. 撤权语义必须分级

### 2.1 强制撤销（同步、fail-closed）

适用于密码变更/重置、账号停用/删除、MFA 管理员重置、敏感身份状态变更及现有契约明确要求立即撤销的操作。

- 撤销能力不可用、Session 列表读取/SCAN/GET/解码失败、租户/用户绑定无法确认时，必须中止后续敏感操作或按该操作既定事务契约失败；禁止把失败转换为空集合、成功或“没有会话”。
- 不得吞掉异常、默认成功、降级跳过撤销，亦不得先清除安全证据再执行不可恢复操作。
- 事务内不得调用不可回滚的 Redis/HTTP Session 撤销副作用。必须明确 DB 提交前后顺序、持久化补偿与恢复语义；若历史接口契约要求“先撤销再变更”，必须先完成完整事务/补偿重构设计，不能以简单移动代码改变安全保证。
- 失败必须保留原始 cause、可观测告警和可重试/人工恢复路径。

### 2.2 Outbox 驱动的最终一致撤销

仅适用于经评审确认可依靠权威版本立即拒绝旧凭证、而 BFF Session 清理允许异步收敛的操作，例如已具备完整权威 authVersion 校验的授权变更路径。

- 授权关系、授权 revision、auth_version 更新和 Outbox 事件必须在同一 PostgreSQL 事务中提交；任一步失败整体回滚。
- Outbox 必须具备稳定事件身份、租约/并发 claim、幂等消费、重试、死信、告警、积压监控及恢复/重放操作。
- Gateway 必须以权威 authVersion 进行版本校验；版本缺失/不匹配拒绝请求，权威查询异常 fail-closed（例如服务不可用返回 503），不得仅信任 Redis 缓存或 JWT 自身声明。
- BFF Session 删除与 JWT authVersion 投影是不同副作用。不得宣称 Outbox 更新 authVersion 就等于 BFF Session 已删除；必须分别追踪、重试和验收。
- 只有证明旧 Bearer Token 会被权威版本检查即时拒绝，才可将 BFF Session 清理定义为异步收敛。若 BFF Session 可独立建立有效认证，必须另有在线请求 fencing，不能只依赖最终删除。
- Worker 未启用、无实例、积压/死信或实际生产配置未知时，状态必须标为 NOT_VERIFIED；源码有 Worker 不等于生产已运行。

### 2.3 两类撤销不得混用

- 不得把所有 `SessionRevoker.revokeAll` 改成 best-effort，也不得全局吞掉其错误。
- 应通过显式接口/策略区分“强制撤销”和“Outbox 最终一致撤销”，并盘点所有调用方；接口名称、JavaDoc、返回类型和调用契约必须能表达语义。
- 改密、停用、删除等强制撤销规则不得因修复角色授权 API 而弱化。
- 角色权限更新不能因为 Outbox 已提交就误报“BFF Session 已同步撤销”；也不能因为事务外 Session 清理失败而向客户端返回普通失败，使客户端误以为数据库授权回滚。

## 3. 已提交但后置副作用失败的 API 契约

当 DB 授权/状态与 Outbox 已提交，而事务外 Session 清理失败时：

1. 禁止返回一个语义上表示“整个业务操作未成功/已回滚”的普通失败，除非接口明确提供“已提交但撤销未完成”的结构化结果。
2. 可选择两种契约之一，必须由业务明确选择并保持稳定：
   - **异步收敛契约**：事务提交即表示授权变更已提交；返回操作标识/提交 revision，异步撤销通过 Outbox 状态追踪。
   - **同步完成契约**：返回明确的“DB 已提交、会话撤销处理中/失败”状态，并提供 operationId、幂等键、查询状态与安全重试；不能将后置失败伪装成事务回滚。
3. 重复请求必须具有明确幂等语义。客户端使用旧 expectedRevision 重试时，应能查询原操作结果，而不是只能收到 revision conflict 且无法知道前一次是否提交。
4. 多用户撤销中途失败、部分成功、重复撤销、Worker 后续成功、重试耗尽和死信恢复均须可追踪。
5. 对未发生真实授权变化的请求，不得触发无意义的全量 Session 撤销。

## 4. 版本与并发边界

- `authVersion`：凭证/授权撤权版本，用于 Gateway 对旧 JWT/访问凭证进行权威拒绝。
- `mfaRevision`：MFA 绑定、重置、禁用、恢复、pending secret 替换等安全状态变化版本；普通 TOTP counter 前进不应无故改变 MFA policy revision。
- `sessionGeneration`：BFF Cookie Session 的全量撤销 fencing 版本，必须覆盖登录、Refresh、MFA、logoutAll、管理员撤销等入口。
- 版本源、租户粒度、递增规则、比较位置和事务边界必须各自定义；不得用 authVersion 替代 MFA revision 或 Session generation。
- MFA 状态变化必须采用 CAS/锁/事务等并发控制，防止 pending secret 替换、激活、禁用、恢复码写入与 revision 分离。
- Refresh 必须重新评估当前 MFA policy 与用户 MFA 状态，不得盲目沿用旧 Session 的 authLevel/mfaState 快照。
- Refresh 必须是原子、幂等、具备并发控制和 replay 防护的状态转换；禁止简单“先删旧 token 再签新 token”造成 token 丢失，也禁止“先签新 token 再删旧 token”留下可重放窗口。
- Refresh locator、tokenHash、用户/租户/设备绑定、幂等键、协议版本和加密 AAD 必须共同防止跨主体替换和 replay。Redis Cluster 下 Lua 原子操作涉及的 key 必须满足同槽要求；跨 slot 的 locator/状态更新不得宣称原子。
- 所有并发窗口需覆盖 Redis 部分失败、重复请求、双并发 Refresh、Refresh 与 logout/revoke 竞态、过期与密钥轮换。

## 5. 事务与外部副作用

- PostgreSQL 业务变更、revision/authVersion、审计与 Outbox 事件必须按明确事务边界提交。
- 外部 HTTP、Redis Session 撤销、邮件、消息等不可回滚副作用不得伪装成数据库事务原子操作。
- 事务提交后的副作用必须有持久化补偿、幂等、重试、死信、告警和运维恢复流程。
- 事务失败不得执行后置副作用；提交后副作用失败不得回滚/谎报已提交的 DB 状态。
- 删除用户等存在外部撤销与物理删除顺序问题的路径，必须设计 tombstone、外键/事件约束和 Worker 用户不存在时的处理，不得假设用户行永远存在。

## 6. 必须具备的验收矩阵

至少覆盖以下场景，按变更影响选择 TARGETED/FULL；真实 PostgreSQL、Redis、Gateway/BFF 集成证据不能由纯 mock 替代：

1. 授权 DB 写入成功 + authVersion/Outbox 同事务提交；Outbox INSERT 失败时全部回滚。
2. Gateway 对旧 authVersion、缺失版本、权威存储不可用分别拒绝。
3. Worker 重复消费、并发 claim、租约过期、Redis 写失败、BFF 删除失败、重试、死信和恢复。
4. 强制撤销遇到 Session list/SCAN/GET/decode 错误时 fail-closed，敏感 DB 操作不越过门禁。
5. Outbox 提交成功但同步 BFF revoke 失败时，API 返回符合“已提交”契约的结构化结果；旧 expectedRevision 重试与 operationId 查询无歧义。
6. 多受影响用户中途失败、部分撤销、重复撤销、最终收敛和无变更请求。
7. MFA policy/绑定状态在登录后变化，旧 Refresh 必须重新评估并拒绝不再满足条件的会话。
8. 双并发 Refresh、Refresh replay、幂等重试、token 丢失/重复窗口和 Redis Cluster 同槽约束。
9. MFA revision 与 TOTP counter、恢复码、pending secret、管理员 reset 的并发一致性。
10. BFF Session generation 与登录、Refresh、MFA、logoutAll、管理员撤销之间的并发 fencing。
11. 租户隔离、GLOBAL/TENANT 角色范围、角色授权 revision 冲突和真实受影响用户集合。

## 7. 变更与发布门禁

1. 任何触碰认证、MFA、Session、Refresh、authVersion、Outbox、RBAC/PBAC/ABAC/ReBAC、Gateway 或用户删除的变更，先提交调用链、状态机、数据/事务边界、威胁模型、兼容/迁移、回滚、监控和测试矩阵。
2. 将强制撤销改成异步、将 Shadow 改为生产 PEP、修改 Redis key/slot 布局、版本语义或 Refresh 协议，必须独立评审，不得混入普通功能 PR。
3. 先检查当前 main、开放 PR、相关失败分支与既有 Code History；新工作从最新基线开始，不把旧 SHA 的测试结果移植为当前 PASS。
4. 每项证据绑定精确 40 位 SHA、命令、环境、退出码、测试数、日志；源码审查标 SOURCE_REVIEW，未执行标 NOT_RUN，生产状态未核实标 NOT_VERIFIED。
5. CI queued/running 不得重复派发同一套验收；queued、无 job steps 或无日志不算通过。
6. 未获得明确授权，不得写生产数据、改生产配置、部署、合并或删除历史证据。
7. 发现新边界时，必须同步更新本规则、相关功能契约/变更记录和 Issue；规则与实现不一致时，先报告差距，不得宣称已符合。

## 8. 当前已知差距（2026-12-17 源码复核）

| 项目 | 当前证据 | 状态 |
|---|---|---|
| 用户停用 updateUser | AdminServiceImpl.updateUser 带主 PG `@Transactional`，事务链内先调用远程 SessionRevoker 再写用户状态/Outbox | GAP_CONFIRMED：保持 fail-closed，但远程 HTTP 不应在 DB 事务上下文内执行；需分阶段协议与并发 fencing |
| 用户删除 deleteUser/deleteUsers | deleteUser 带主 PG `@Transactional`，deleteUsers 批量入口也带事务并复用 deleteUser；远程 revoke 在 DB 删除/Outbox 写入前执行 | GAP_CONFIRMED：PG 回滚无法恢复已撤销 Session；批量 PG IT 明确验证外部撤销不随 DB 回滚，需设计可恢复的两阶段安全协议 |
| 角色权限授权 DB + authVersion Outbox | RoleService 授权变化在事务内写 Outbox | SOURCE_REVIEW |
| 角色授权后 BFF Session revoke | AdminService 在授权事务返回后串行 revoke；失败可能造成 DB 已提交但 API 返回错误 | GAP_CONFIRMED |
| 强制撤销调用方分级 | AdminServiceImpl 中已定位 updateUser 停用、deleteUser/deleteUsers、resetPassword、changeOwnPassword 四类强制撤销路径；角色授权两处为事务后撤销 | PARTIAL：仍需全仓调用方盘点及每条完整调用链核对 |
| Gateway 权威 authVersion | 源码已有权威版本校验；本轮未执行端到端验证 | SOURCE_REVIEW / NOT_RUN |
| Outbox Worker 生产启用与积压 | 实际环境开关、实例、PENDING/RETRY/DEAD 未核实 | NOT_VERIFIED |
| 移动端 Refresh Controller | 两阶段组件存在，但 HTTP Refresh 尚未接入完整轮换与 MFA freshness | GAP_CONFIRMED |
| MFA revision | 尚未形成完整 revision CAS 与所有状态迁移闭环 | GAP_CONFIRMED |
| BFF Session generation | 历史主线有设计/审查记录；当前 main 的完整落地需重新核实 | NOT_VERIFIED |
| PBAC/ABAC 生产执行 | Shadow-only；生产 PEP 未完成 | NOT_IMPLEMENTED |
| ReBAC | 仅作为未来架构候选 | DEFERRED |

本轮额外源码复核（Backend main `104e80683d7b029e47966d818cdd6a2518d2c378`）定位到 AdminServiceImpl 的六处 SessionRevoker 调用：updateUser 停用（约 1572 行）、deleteUser（约 1633 行）、resetPassword（约 2660 行）、changeOwnPassword（约 2721 行）、saveRoleAuthorization（约 2989 行）、assignRolePermissions（约 4868 行）。其中 updateUser、deleteUser 均在带主 PostgreSQL `@Transactional` 的响应式 Publisher 链中调用远程撤销；deleteUsers 自身也带事务并复用 deleteUser。现有 `AdminServiceBatchDeleteAtomicityPostgresIT`（blob `7d7516dde1f3456f863b60c8b3fc06a9f35a1f93`）在 Outbox 失败回滚时仍断言 SessionRevoker 已调用，说明外部撤销不受数据库回滚恢复。该测试只证明副作用边界，不证明事务时序符合工程规则；必须设计独立的强制撤销预处理/持久化恢复与并发 fencing 协议，不能直接移动调用顺序。另需纠正该 IT 约第 185 行“同步撤销发生在事务外”的注释：`deleteUsers` 外层 `@Transactional` 覆盖其 Publisher，`this::deleteUser` 是内部调用，不能据此认定远程 revoke 在事务外；必须通过真实 R2DBC transaction context/connection 证据核验。

本规则定义未来开发必须遵守的边界，不代表上述差距已经修复。任何实施状态必须以当前精确 SHA 和真实验收证据更新。
