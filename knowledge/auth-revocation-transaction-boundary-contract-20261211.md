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


## 8. 本轮新增静态审查：用户状态与删除事务边界

审查对象仍为后端 main `e18dc165bc878e44c133d079a037d8b65d4ab272`，文件 `AdminServiceImpl.java`，重点检查 `updateUser`、`deleteUser`、`deleteUsers`。

### 8.1 已确认的代码事实

- `updateUser(Long, UserSaveRequest)` 标注主 PostgreSQL `@Transactional`。当状态从非停用变为停用时，在同一响应式链中先调用 `sessionRevoker.revokeAll(id)`，再更新用户、员工档案、成员角色、扩展资料并写 `USER_STATUS` Outbox。远程撤权仍处于数据库事务边界内。
- `deleteUser(Long)` 标注主 PostgreSQL `@Transactional`。在事务链内先调用 `sessionRevoker.revokeAll(id)`，随后删除当前租户员工档案和成员关系、统计剩余租户关系，并根据是否为最后一个成员写 `TENANT_MEMBERSHIP` 或 `USER_DELETION` Outbox；最后一个成员时再删除密码历史及用户主体。远程撤权仍处于数据库事务边界内。
- `deleteUsers(List<Long>)` 本身标注主 PostgreSQL `@Transactional`，使用 `Flux.concatMap(this::deleteUser)` 串行处理。这里是同类内部调用，不应误以为每次 `deleteUser` 都会重新经过 Spring 事务代理；批量方法外层事务是批次原子性的关键。当前每个目标的远程撤权也发生在批次数据库事务期间。
- `updateUser` 的方法注释尚未明确调用位置；本轮必须在后续代码修改中补齐真实 Controller 调用方，且同步检查 `AdminService` 接口声明和对应 Controller API 注释。不要猜测调用路径，先从 Controller 路由核实。

### 8.2 下一实现批次的安全拆分约束

**用户停用/资料更新：**
1. 事务外解析目标用户、当前租户成员关系、目标管理权限和最终目标状态；仅当状态确实发生变化且目标状态为停用时触发同步撤权。
2. 撤权成功后调用独立事务写入服务；事务内重新读取并锁定用户及当前租户成员关系，重新验证状态/目标仍满足操作前置条件，防止撤权期间并发修改导致旧快照覆盖。
3. 用户字段、员工档案、成员角色、扩展资料与 `auth_version`/`USER_STATUS` Outbox 必须保持同一主 PostgreSQL 事务。撤权失败不得继续敏感状态变更。
4. 明确远程撤权成功而数据库事务失败的可观测重试/幂等语义；不得恢复旧会话，也不得将数据库失败伪装成成功。

**单用户/批量删除：**
1. 删除前在事务外完成所有目标的租户成员关系、目标管理权限和用户主体预检；批量操作必须先对整个目标集合完成预检，再对需要撤权的用户执行同步撤权。
2. 撤权全部成功后，调用一个独立批量事务服务，在同一个事务内重新锁定/校验目标关系、删除成员关系、计算是否最后一个租户成员、写入准确事件，并按既有顺序删除密码历史和用户主体。
3. 不得把批量删除改为多个独立事务，否则会破坏当前批次原子性；也不得在持有数据库事务时逐个调用远程 BFF/Redis 撤权。
4. 同一批次包含重复 userId 时应先稳定去重；必须保留确定的处理顺序和可审计的部分撤权失败行为。远程撤权部分成功但后续失败时，数据库批次不得提交，并记录可安全重试的结果。
5. 事务内必须重新校验租户关系和用户状态；不能只依赖事务外预检。全局用户删除与租户成员移除继续分别使用 `USER_DELETION` 和 `TENANT_MEMBERSHIP`，不得混淆作用域。

### 8.3 本轮验收与开发状态

- 本节是对指定 main SHA 的静态代码审查和实现约束，不是修复完成证明；尚未修改后端 `updateUser/deleteUser/deleteUsers`。
- PR #1619：最新 head `c6ff5874eaba06aac70827328b2093beff2c8888`，Run `48618831215` pending，jobs API 返回空数组；Local Runner `NOT_RUN`，Independent Review `PENDING`。
- PR #1620：最新 head `1d29233a12cdff4d5de2d83e3e735f17dd3157b3`，Run `48620003717` queued；三个 job `149415358092`、`149415358288`、`149415358567` 均 queued；Local Runner `NOT_RUN`，Independent Review `PENDING`。
- Ops main 最新提交仍为 `3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb`。已知 Run `48595849642` 四项失败（Python 编译、Bash 回归、JSON Schema、Python 单测），job steps/logs 不可用，根因仍为 `NOT_VERIFIED`；不以盲目重跑替代日志定位。
- 下一后端实现候选应以当前 main 为基线，优先整体处理 `updateUser` 与 `deleteUser/deleteUsers` 的事务外编排和批量原子写入；在确认调用路径、仓储锁能力和事务代理行为前，不直接移除同步撤权或拆散批量事务。


## 9. 本轮基线纠偏与合入状态复核

本轮重新查询 PR 状态后，纠正上一版状态记录：

- 后端 PR #1619 已于 2026-12-10 18:51:43Z 合入（PR 页面状态 closed、merged=true），合入提交为 `031ca35ca46d3b15ea6ff4557484a990f5115f2e`。当前后端 `main` 已能读取新增的 `PasswordResetPersistenceService`，且 `resetPassword` 已委托该独立事务写入器。
- PR #1619 不再是待合入 PR；但其原记录的 Run `48618831215` 对应较早 head `c6ff5874eaba06aac70827328b2093beff2c8888`，当时 pending 且 jobs API 为空。对最终合入提交 `031ca35ca46d3b15ea6ff4557484a990f5115f2e` 查询未返回 workflow run。因此，**合入状态已确认，CI PASS 仍未得到证据**；Local Runner、真实 PostgreSQL/Redis 仍为 `NOT_RUN`，需补做合入后验收审计。
- PR #1620 仍开放 Draft，head `1d29233a12cdff4d5de2d83e3e735f17dd3157b3`。相对 PR #1619 的合入提交 `031ca35ca46d3b15ea6ff4557484a990f5115f2e`，compare 为 diverged、ahead=5 / behind=9。其 CI Run `48620003717` 仍 queued，3 个 Job 均 queued；该 PR 已不是最新 main 基线，**不得直接合入，必须先 rebase/重建到包含 #1619 的最新 main，再对新 head 重新验收**。
- 当前主线静态读取确认：`resetPassword` 已拆分事务；`changeOwnPassword` 仍保留在 `AdminServiceImpl` 的 `@Transactional` 响应链中执行 `sessionRevoker.revokeAll`，PR #1620 的事务外撤权修复尚未进入 main。
- 当前主线 `updateUser` 仍标注主 PostgreSQL `@Transactional`，并在事务链中调用 `sessionRevoker.revokeAll`；`deleteUser` 同样在事务链中调用远程撤权；`deleteUsers` 仍通过 `Flux.fromIterable(ids).concatMap(this::deleteUser).then()` 保持批次事务。上述静态事实未改变。
- 当前主线 `AdminService.updateUser`、`deleteUser` 接口注释尚未明确真实调用位置；实现类 `updateUser` 注释也未写调用链。后续必须从实际 Controller 路由确认后补齐，不能猜测 Controller 类名或路径。
- 当前后端主线最新已核实的代码内容包含 #1619 合入结果；GitHub 文件读取给出的文件 blob SHA 不是 commit SHA，不得误记为 main commit SHA。当前可用于本轮比较的明确提交基线是 #1619 合入提交 `031ca35ca46d3b15ea6ff4557484a990f5115f2e`，而非此前的 `e18dc165bc878e44c133d079a037d8b65d4ab272`。
