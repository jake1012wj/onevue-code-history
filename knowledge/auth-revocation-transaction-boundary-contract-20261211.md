# 认证撤权与 PostgreSQL 事务边界契约（2026-12-11）

## 1. 文档目的与审查基线

本文记录用户状态、用户删除、密码变更相关的认证撤权边界，作为实现、审查和验收契约。本文不是实现完成证明，也不授权提前移除现有同步撤权。

后端审查基线已更新为 `jake1012wj/onevue-webflux` 的 `main`，提交 `e18dc165bc878e44c133d079a037d8b65d4ab272`。该主线已包含 PR #1614 的改密事务与 Outbox，以及 PR #1615 的角色权限 Outbox 回归测试。

已核对实现文件：`onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`。

## 2. 当前实现事实与风险

| 方法 | 当前实现事实 | 风险/缺口 |
|---|---|---|
| `updateUser(Long, UserSaveRequest)` | 使用主 PostgreSQL `transactionManager`；状态变化写 `USER_STATUS` Outbox；流程中调用 `sessionRevoker.revokeAll` | 远程撤权位于数据库事务响应链内，外部副作用不能随数据库回滚 |
| `deleteUser(Long)` | 使用主 PostgreSQL `transactionManager`；删除租户成员关系/用户主体并写 `TENANT_MEMBERSHIP` 或 `USER_DELETION` Outbox；流程中调用 `sessionRevoker.revokeAll` | 远程撤权位于数据库事务响应链内；数据库回滚无法恢复已撤销的远程会话 |
| `resetPassword(Long, String)` | 校验新密码策略后同步撤权，再保存密码和密码历史 | 当前方法未见主 PostgreSQL 事务及 `PASSWORD_CHANGE` Outbox 原子提交 |
| `changeOwnPassword(String, String)` | PR #1614 已合入当前 main：主 PostgreSQL `@Transactional(transactionManager = "transactionManager")`，密码、密码历史与 `PASSWORD_CHANGE` Outbox 同事务提交 | **远程 `sessionRevoker.revokeAll` 仍位于该事务响应链内**；事务提交失败无法恢复已撤销的远程会话。仍需拆分编排与事务职责 |

以上为指定 SHA 的静态代码审查事实，不等同于运行时验证结果。特别注意：PR #1614 已合入并补齐改密 Outbox，但没有解决远程撤权位于数据库事务内的问题。

## 3. 必须保持的架构不变量

1. **数据库原子性**：用户密码/状态/租户成员关系的业务写入、`auth_version` 递增和对应 Outbox 事件必须在同一个主 PostgreSQL 事务中提交或回滚。
2. **远程副作用隔离**：不得在持有主 PostgreSQL 事务的响应式链中执行 Redis/BFF 远程撤权。数据库事务回滚不能回滚远程系统，二者不能伪装成一个原子事务。
3. **Fail-closed 保持**：在可靠 Outbox Worker 的 projection、BFF session 删除、ACK/retry 闭环经过独立验收之前，不能删除现有同步撤权保护。
4. **幂等与可恢复**：重复请求、Worker 重试、进程中断和部分失败不得导致授权状态被错误恢复；所有撤权事件必须可追踪。
5. **作用域准确**：用户级事件按真实受影响用户写入；租户成员关系变化与全局用户主体删除不得混用错误的 tenant 作用域。
6. **调用方可追溯**：新增/修改 API 时，接口方法注释或 Swagger 注解上方必须明确写出调用位置/调用方；服务层契约也应注明实际调用入口。

## 4. 推荐的职责拆分

禁止通过在仍调用远程撤权的复合方法上简单添加 `@Transactional` 来掩盖边界问题。

### 4.1 数据库事务服务

独立事务服务负责：
- 重新读取并锁定目标用户/租户成员关系，校验变更前置条件；
- 写入用户状态、密码、密码历史或成员关系变更；
- 在同一事务中递增 `auth_version`；
- 在同一事务中写入 `USER_STATUS`、`USER_DELETION`、`TENANT_MEMBERSHIP` 或 `PASSWORD_CHANGE` 事件；
- 返回已提交的事件标识/用户标识，不在事务内访问 Redis、BFF 或远程 session 服务。

### 4.2 事务外编排服务

编排服务负责：
- 执行身份、租户、目标用户和密码策略校验；
- 根据每种业务的安全策略安排同步撤权与数据库事务的先后；
- 调用独立事务服务完成原子提交；
- 处理“远程撤权已成功但数据库事务失败”的补偿/重试语义；
- 不得因数据库失败而恢复可能已失效的旧会话；
- 保留可审计的操作结果和幂等键。

**重要决策点**：不能简单规定“先撤权”或“先提交”适用于所有操作。密码修改、用户停用、租户成员移除、全局用户删除需逐一评估失败窗口。方案必须证明不会在旧权限仍可用时误报操作成功，也不能把远程撤权失败隐藏在数据库成功之后。

## 5. 必须补齐的测试矩阵

| 场景 | 预期 |
|---|---|
| 旧密码错误/新密码策略不合格 | 不写密码、不写历史、不递增 auth_version、不写 Outbox；不得误撤权 |
| 同步撤权失败 | 按 fail-closed 策略拒绝敏感变更；不产生伪成功 |
| 数据库写入失败 | 密码/状态/成员关系、auth_version、Outbox 全部回滚 |
| Outbox 插入失败 | 同一事务内业务数据与 auth_version 一并回滚 |
| 远程撤权成功、数据库提交失败 | 不恢复旧会话；有可观测的补偿/重试或安全锁定策略 |
| 同一请求重放 | 幂等，不重复破坏数据，不重复产生非幂等副作用 |
| Worker 重复消费 | projection、BFF session 删除和 ACK 可安全重试 |
| Worker 撤权失败 | 不 ACK；按 retry/dead 策略处理 |
| 租户成员移除 | 只影响目标租户关系及应撤销的用户会话 |
| 全局用户删除 | 产生全局用户事件，不能错误绑定单一 tenant_id |
| 用户状态禁用/启用 | 状态变化与 USER_STATUS Outbox 原子提交；会话失效策略明确 |

## 6. 验收证据要求

每个实现 PR 必须分别报告 Local Runner、Online CI、Independent Review、Environment/Integration。必须记录精确 repo/branch/40 位 SHA、命令/exit code/测试数/失败数/日志路径，以及 workflow/run ID/event/jobs/URL。未执行分别记为 `NOT_RUN` 或 `PENDING`；queued 不得写 PASS；旧 SHA 结果不得转记到新 head。

## 7. 当前状态

- 本文审查基线更新为后端 main `e18dc165bc878e44c133d079a037d8b65d4ab272`；本文仍是架构契约与静态审查记录，不代表实现已合入或测试已通过。
- PR #1614 已补齐 `changeOwnPassword` 的事务与 `PASSWORD_CHANGE` Outbox；其事务内远程撤权问题仍存在。
- PR #1615 的角色权限 Outbox 回归测试已进入后端 main。
- **PR #1619（待验收，Draft）**：基于 main `e18dc165bc878e44c133d079a037d8b65d4ab272`，head `c6ff5874eaba06aac70827328b2093beff2c8888`，ahead=7 / behind=0。该候选将 `resetPassword` 的远程 BFF 撤权移到事务外，并新增 `PasswordResetPersistenceService`，在主 PostgreSQL 事务中保存密码、密码历史、auth_version 与 `PASSWORD_CHANGE` Outbox；事务内重新校验目标用户仍属于当前租户，并新增两项事务代理测试。
- PR #1619 验收：Local Runner `NOT_RUN`；Online CI Run `48618831215` pending（jobs API 暂无 job 记录；旧 head 的 Run `48617762138` 不转记）；Independent Review `PENDING`；真实 PostgreSQL/Redis `NOT_RUN`。PR 保持 Draft，未执行测试不得标 PASS。
- **PR #1620（待验收，Draft）**：基于后端 main `e18dc165bc878e44c133d079a037d8b65d4ab272`，head `1d29233a12cdff4d5de2d83e3e735f17dd3157b3`，ahead=5 / behind=0。该候选将 `changeOwnPassword` 的远程撤权移到事务外；事务写入器以旧密码哈希作条件更新栅栏，防止远程撤权期间并发改密覆盖，并在主 PostgreSQL 事务内写密码历史、auth_version 与 `PASSWORD_CHANGE` Outbox。
- PR #1620 验收：Local Runner `NOT_RUN`；Online CI Run `48620003717` queued（jobs `149415358092`、`149415358288`、`149415358567` 均 queued）；Independent Review `PENDING`；真实 PostgreSQL/Redis `NOT_RUN`。PR 保持 Draft。
- `updateUser` 和 `deleteUser` 的远程撤权事务边界仍需重构；PR #1619 处理 `resetPassword`，PR #1620 处理 `changeOwnPassword`，两项候选均尚未合入。
- 不得据本文将任何测试标记为 PASS。
