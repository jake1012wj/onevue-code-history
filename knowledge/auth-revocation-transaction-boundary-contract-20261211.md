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

- 后端 PR #1619 已于 2026-12-10 18:51:43Z 合入，合入提交为 `031ca35ca46d3b15ea6ff4557484a990f5115f2e`。当前后端 `main` 已包含 `PasswordResetPersistenceService`，`resetPassword` 已委托独立事务写入器。
- PR #1619 最终合入提交未查到对应 workflow run。旧 head `c6ff5874eaba06aac70827328b2093beff2c8888` 的 Run `48618831215` 当时 pending，不能转记为最终合入 SHA 的 CI PASS。Local Runner、真实 PostgreSQL/Redis 仍为 `NOT_RUN`，需补做合入后验收审计。
- PR #1620 仍开放 Draft，head `1d29233a12cdff4d5de2d83e3e735f17dd3157b3` 相对 #1619 合入提交 `031ca35ca46d3b15ea6ff4557484a990f5115f2e` compare 为 diverged、ahead=5 / behind=9。Run `48620003717` 仍 queued，3 个 Job 均 queued。该 PR 不可直接合入，必须先 rebase/重建到包含 #1619 的最新 main，并处理两个事务写入器依赖与直接构造 `AdminServiceImpl` 的测试，再对新 head 重新验收。
- 当前主线静态读取确认：`resetPassword` 已拆分事务；`changeOwnPassword` 仍在 `AdminServiceImpl` 的 `@Transactional` 响应链内调用 `sessionRevoker.revokeAll`；`updateUser` 停用用户和 `deleteUser` 删除用户也仍在数据库事务链内调用远程撤权。
- `deleteUsers` 仍通过 `Flux.fromIterable(ids).concatMap(this::deleteUser).then()` 保持批次事务。重构必须先对整个目标集合做事务外预检/撤权，再由单一批量事务重新锁定、校验并原子写入，不得拆成多个逐用户事务。
- 当前主线 `AdminService.updateUser`、`deleteUser` 接口注释尚未明确真实调用位置；实现类 `updateUser` 注释也未写调用链。后续必须从实际 Controller 路由确认后补齐，不能猜测 Controller 类名或路径。
- 本轮可确认的后端比较基线是 #1619 合入提交 `031ca35ca46d3b15ea6ff4557484a990f5115f2e`。文件读取返回的 SHA 是文件 blob SHA，不得误记为 main commit SHA。


## 10. 本轮验收状态复核（2026-12-11 后续）

### 10.1 后端 PR #1620 的精确证据

- 后端 main 当前提交仍为 `031ca35ca46d3b15ea6ff4557484a990f5115f2e`；PR #1620 head 为 `1d29233a12cdff4d5de2d83e3e735f17dd3157b3`，compare 明确为 `diverged`，ahead=5 / behind=9，merge base 为 `e18dc165bc878e44c133d079a037d8b65d4ab272`。不得按旧基线合入。
- Run `48620003717`，event=`pull_request`，head SHA 精确为 `1d29233a12cdff4d5de2d83e3e735f17dd3157b3`。Run 元数据接口仍返回 `queued`，但 attempt 1 的 jobs 明细已显示 PostgreSQL integration job `149415358092` 为 `completed/failure`；其余 Alert adapter security smoke `149415358288` 与 Unit tests `149415358567` 仍为 `queued`。因此整体状态记录为 **PARTIAL_FAILURE + REMAINING_QUEUED**，不得简化为全体 queued 或 PASS。
- 失败 job 的步骤证据：Runner/Docker 诊断、依赖启动、schema 初始化、remaining schema migrations、内置 admin seed 均 success；步骤 `Flyway empty/upgrade IT`（step 16）failure，后续认证持久化、MFA、租户隔离、RBAC、Outbox、Redis 等 PostgreSQL IT 均 skipped。Run-level 元数据与 job-level 明细状态不一致，需以 job 明细记录实际失败步骤，同时保留 run API 的 queued 状态并继续核对。
- 当前可访问的 jobs 输出没有失败日志正文，artifact 列表为空；根因仍为 `NOT_VERIFIED`。不得把“remaining schema migrations”误报为失败，该步骤实际 success。
- Local Runner：`NOT_RUN`；真实 PostgreSQL/Redis 独立环境：`NOT_RUN`；Independent Review：`PENDING`。旧 head 的任何结果不得转记到变基后的新 SHA。

### 10.2 仍在并行的其他验收项

- Code History PR #40 当前 head `921b73d17fff22cdafac3b9532b51a426ff60319`，相对 Code History main `fe377257a5d1b053b0ff66407d37a36f9bddce05` ahead=1 / behind=0；Draft，mergeable=true。本文此次更新需产生新 head，并重新核对 PR 和 workflow。
- Ops Run `48595849642`，head `3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb`，四个 job 均明确 completed/failure：Python 编译、Bash 部署脚本回归、JSON Schema 校验、Python 单元测试。当前 job API 未返回步骤或日志，先记录四项失败，根因 `NOT_VERIFIED`；不得盲目重跑并声称修复。
- 后端主线当前可确认提交为 `031ca35ca46d3b15ea6ff4557484a990f5115f2e`。本轮没有执行本地 Maven、数据库或 Redis 测试。

### 10.3 开发执行边界

- PR #1620 需要在包含 #1619 的最新 main 上重建/变基；合并 `PasswordResetPersistenceService` 与 `OwnPasswordChangePersistenceService` 两个构造依赖，并检查所有直接构造 `AdminServiceImpl` 的测试。不能只更新 PR base 字段冒充 rebase。
- `Flyway empty/upgrade IT` 失败根因日志不可见，先补齐可观测日志/获取原始 Runner 日志，再判断是迁移兼容性、空库初始化还是测试断言问题；不能根据 step 名推断根因。
- `updateUser`、`deleteUser/deleteUsers` 的事务边界仍是独立开发线；批量删除保留单一事务。调用方必须从真实 Controller 路由核实后再补注释；未核实前不写猜测路径。


## 11. 本轮发现的本人改密部分合入缺口与修复候选

- 后端 main 已前进至 `b37046677f9826c5f8a77c2236982002c45ac05f`，提交标题为 `refactor(auth): isolate own password change transaction boundary (#1620)`。
- 复核该 merge commit 的实际文件变更清单：包含 `OwnPasswordChangePersistenceService.java` 与事务代理测试，但未包含 `AdminServiceImpl.java`。进一步读取 main 源码确认，`changeOwnPassword` 仍带 `@Transactional(transactionManager = "transactionManager")`，仍在同一响应链调用 `sessionRevoker.revokeAll(userId))，并直接保存用户、密码历史和 Outbox。故辅助事务写入器虽进入 main，却未接入业务入口；不得把本人改密事务边界标记为已修复。
- PR #1620 已关闭，GitHub 元数据为 `state=closed, merged=false`。此前 Run `48620003717` 的 PostgreSQL job `149415358092` 失败于 `Flyway empty/upgrade IT`，另两个 jobs 仍 queued；Run 元数据仍 queued。失败日志正文不可访问，根因 `NOT_VERIFIED`。这组旧 SHA 验收不得转记为修复候选的结果。
- 已创建后端修复 PR #1622：base `b37046677f9826c5f8a77c2236982002c45ac05f`，head `2aceafd112c848957f00f379b304c48822a5f0c3`，ahead=1 / behind=0。该 PR 只修改 `AdminServiceImpl`，接入 main 已存在的 `OwnPasswordChangePersistenceService`，移除外层事务并在远程撤权成功后进入条件更新事务。当前 Draft；Local Runner `NOT_RUN`，CI 待核对，Independent Review `PENDING`，PostgreSQL/Redis `NOT_RUN`。
- 另创建调用方注释 PR #1621：base `b37046677f9826c5f8a77c2236982002c45ac05f`，head `053eed2f17ddbabb3198988f6bfbf7428491a6f8`，ahead=2 / behind=0；根据实际 UserController 路由补齐 AdminService.updateUser/deleteUser/deleteUsers 的调用位置说明，Draft，Local Runner `NOT_RUN`，该精确 head 尚无 workflow run。
- 本轮只对 #1622 提交了静态源码修复候选，尚未运行 Maven 或真实数据库测试；不能宣称业务修复或测试通过。


### 11.1 新建候选的 CI 状态补充

- PR #1622 精确 head `2aceafd112c848957f00f379b304c48822a5f0c3`：Run `48624148667`（backend-ci #9787，pull_request）；PostgreSQL integration `149430150116`、Alert adapter security smoke `149430150596`、Unit tests `149430150731` 均 queued。Local Runner `NOT_RUN`，不得标 PASS。
- PR #1621 精确 head `053eed2f17ddbabb3198988f6bfbf7428491a6f8`：Run `48623798340`（backend-ci #9786，pull_request）；Alert adapter security smoke `149428909144`、PostgreSQL integration `149428909623`、Unit tests `149428910303` 均 queued。Local Runner `NOT_RUN`，不得标 PASS。
- Code History PR #40 新 head `e471c541c0664311f8ee9cc8ead159438cafdd55`：当前未发现对应 workflow run；Local Runner `NOT_RUN`，Independent Review `PENDING`。


## 12. 后续 CI 日志定位与修复回合（2026-12-11）

### 12.1 PR #1621：调用位置文档验收完成
- 精确 head `053eed2f17ddbabb3198988f6bfbf7428491a6f8`，Run `48623798340`（backend-ci #9786，pull_request）整体 success。
- Alert adapter security smoke `149428909144`、PostgreSQL integration `149428909623`、Unit tests `149428910303` 均 completed/success。
- PostgreSQL 完整步骤（Flyway empty/upgrade、认证/MFA、租户隔离、RBAC、Outbox、Redis、AI Studio/AI Dev 等）均 success；Unit tests、Agent tests、WAL retention 均 success。
- 仅对该文档变更 head 记录 CI PASS；Local Runner NOT_RUN，Independent Review PENDING，PR 仍 Draft。

### 12.2 PR #1622：编译失败根因已确认并修复候选
- 失败 head `2aceafd112c848957f00f379b304c48822a5f0c3`，Run `48624148667`（backend-ci #9787）。
- PostgreSQL Job `149430150116` 和 Unit Job `149430150731` 均在 `onevue-system:testCompile` 失败：新增构造依赖 `OwnPasswordChangePersistenceService` 后，3 个直接构造 `AdminServiceImpl` 的测试 fixture 未传入该依赖：
  - `AdminServicePermissionRevocationTest.java:42`
  - `AdminServicePermissionRevocationTest.java:76`
  - `AdminServiceRoleIsolationIT.java:938`
- Alert adapter smoke `149430150596` success。Unit log 显示已执行的 479 tests failures=0/errors=0/skipped=0，但 Maven testCompile 随后失败，故 Job 仍 FAIL；不得将其标成整个 Unit Job PASS。
- PostgreSQL 集成套件未启动执行，因此这不是 Flyway empty/upgrade 失败。Artifact 上传因 Actions storage quota 达上限失败，和 Maven 编译根因分开记录。
- 已在 PR #1622 分支补齐上述 3 个构造器调用；新 head `a827c5b6671c776bef499d211656271103f28e11`，compare ahead=3/behind=0。
- 新 Run `48691945743`（backend-ci #9788，pull_request）当前：Alert smoke `149669321016` success；PostgreSQL `149669321526` 正在执行 Flyway empty/upgrade IT；Unit `149669321438` queued。Local Runner NOT_RUN，Independent Review PENDING。

### 12.3 Ops 验收日志可用性
- Ops Run `48595849642` 四个 job 均 completed/failure：Python 编译 `149390934106`、Bash 回归 `149390934805`、JSON Schema `149390934816`、Python 单测 `149390934950`。
- 本轮四份 job-log 下载均返回 Azure BlobNotFound（404），根因仍 NOT_VERIFIED；不能凭 Job 名称推断修复。
- 需从 Runner 本机历史日志/归档恢复证据或有针对性地重新执行本地检查；远程 CI 失败不阻塞权限模块开发。


## 13. PR #1622 第二轮 PostgreSQL IT 失败与下一轮修复

- PR #1622 head `a827c5b6671c776bef499d211656271103f28e11`，Run `48691945743`（backend-ci #9788）。
- Alert Job `149669321016` success；PostgreSQL Job `149669321526` failure；Unit Job `149669321438` 在最后一次读取时 in_progress。
- PostgreSQL 的 Flyway empty/upgrade IT、Ollama lifecycle、Postgres auth persistence（5 tests）、AI Studio input asset/probe authority 等前序套件 success。失败发生在 `AdminServiceRoleIsolationIT`：15 tests 中 1 failure + 1 error：
  - `saveFailureAfterRevokeDoesNotReportSuccess` 仍模拟旧的 `userRepository.save` 失败路径；新实现已改为调用 `OwnPasswordChangePersistenceService`。
  - `changingOwnPasswordRevokesAllSessions` 使用未配置返回值的 writer mock，导致 `Mono.defer` 得到 null 并抛 NPE。
- 已在 PR #1622 当前分支修正该集成测试配置：将 writer mock 提升为 Spring 测试 Bean，默认返回 `Mono.empty()`；写入失败测试改为 mock writer 抛出 `DB-WRITE-FAILED` 并验证调用；成功路径验证 writer 调用；撤权失败路径验证 writer 从未调用。
- 当前 PR #1622 head `08edaebaf1fbb0312dea5d05d6f97f46d6accec9`，compare ahead=5/behind=0。该精确 head 的新 Run `48692351312`（backend-ci #9790，pull_request）已创建，状态 pending，尚未返回 jobs；旧 Run 的失败不得转记到新 head。
- Local Runner NOT_RUN；Independent Review PENDING。当前 PR 仍 Draft。


## 14. 后续复核：#1622 当前精确 CI 与权限变更拆分顺序（2026-12-11）

### 14.1 后端 main 和 PR 状态纠偏

- 后端 main 精确提交：`b37046677f9826c5f8a77c2236982002c45ac05f`。该提交有两个父提交（`031ca35ca46d3b15ea6ff4557484a990f5115f2e`、`1c58103168a0fe306319197cc1f0c657aa23c83c`），提交标题含 `(#1620)`。
- 直接查询 PR #1620 元数据返回 `closed`、`merged=false`；不要仅凭 main merge commit 标题推断 PR 元数据为 merged。
- main 的实际 tree/文件核对：`OwnPasswordChangePersistenceService.java` 与 `OwnPasswordChangePersistenceServiceTransactionalTest.java` 已存在；`AdminServiceImpl.changeOwnPassword` 当时仍有 `@Transactional`，仍调用远程 `sessionRevoker.revokeAll` 后直接保存用户/历史/Outbox。换言之，辅助事务写入器和独立事务测试已进入 main，但业务入口尚未接线。PR #1622 正是补齐该入口，不得把该问题误写成已修复。

### 14.2 PR #1622 第三轮验收

- PR #1622 仍为 open Draft，base main SHA `b37046677f9826c5f8a77c2236982002c45ac05f`，head SHA `08edaebaf1fbb0312dea5d05d6f97f46d6accec9`，compare ahead=5 / behind=0，mergeable=true。
- 精确 Run `48692351312`（backend-ci #9790，event `pull_request`，head SHA 与 PR 一致）。最新 jobs API 显示：
  - PostgreSQL integration `149671389549`：in_progress；当前在 `Apply remaining schema migrations to onevue_it_ci`，尚未到 Flyway empty/upgrade IT 或权限/认证集成套件。
  - Alert adapter security smoke `149671390231`：queued。
  - Unit tests `149671390355`：queued。
- Run 元数据 API 仍返回 `queued`，job API 则返回 PostgreSQL `in_progress` 和两个 `queued`；记录二者差异，不把 run-level queued 误读成没有 job 进度。
- Local Runner `NOT_RUN`；Independent Review `PENDING`；真实独立 PostgreSQL/Redis 环境 `NOT_RUN`。该 head 尚无完整 PASS。
- PR #1622 代码 diff 只涉及 `AdminServiceImpl.java` 和两个测试文件：入口取消外层事务，保留旧哈希条件更新，将事务写入委托给 main 已有 writer；测试补齐 3 个构造器依赖，并将角色隔离 IT 的本人改密用例改为 writer mock，验证撤权失败不调用 writer、撤权成功后调用 writer、写入失败不报告成功。

### 14.3 PR #1621 调用方注释复核

- PR #1621 的真实 diff 已核实：接口 `AdminService.java` 补充 `updateUser/deleteUser/deleteUsers` 的 Controller 调用方；实现 `AdminServiceImpl.updateUser` 补充 `UserController.update (PUT /{id})` 调用方。
- 路由类为 `com.onevue.system.controller.UserController`，类级映射 `/system/user`；方法调用已从源文件确认。PR #1621 精确 head `053eed2f17ddbabb3198988f6bfbf7428491a6f8` 的 Run `48623798340` 三个 CI Job 均 success，但 PR 仍 Draft、Independent Review pending。

### 14.4 下一开发批次：updateUser / deleteUser / deleteUsers

对后端 main `b37046677f9826c5f8a77c2236982002c45ac05f` 静态复核确认：
- `updateUser` 仍标注主事务；当用户从启用变停用时，在事务链中调用 `sessionRevoker.revokeAll(id)`，之后更新用户、员工、租户成员角色、扩展资料及 `USER_STATUS` Outbox。
- `deleteUser` 仍标注主事务，并在事务链中调用远程撤权，再删除当前租户员工档案和成员关系，判断是否最后一个租户成员，写 `TENANT_MEMBERSHIP/USER_DELETION` Outbox，必要时删除密码历史和用户主体。
- `deleteUsers` 仍以一个主事务包裹 `Flux.concatMap(this::deleteUser)`。由于内部调用不经过同类 Spring 代理，不能把单用户方法的注解误当作批量事务边界；当前批量原子性来自外层批量方法。
- 已核实实际调用链：`UserController.update` -> `AdminService.updateUser`；`UserController.delete` -> `AdminService.deleteUser`；`UserController.batchDelete` -> `AdminService.deleteUsers`。Controller 类级路由为 `/system/user`。
- 实施顺序应先完成独立事务写入器及事务外编排的设计与测试：用户更新先在事务外校验并按需撤权，再在事务内锁定并重检用户/租户成员关系；批量删除先对整个去重目标集合完成预检和远程撤权，再用单个独立事务重检/锁定并一次性删除、计算最后租户关系、写准确 Outbox。不得先移除 fail-closed 撤权，不得把批量删除拆成逐用户事务。
- 本节记录的是已核实代码事实与下一实现约束；`updateUser/deleteUser/deleteUsers` 的事务边界仍未修复，不能标 PASS。


### 14.5 PR #1622 最新失败结果：租户隔离 IT（本轮复核）

- Run `48692351312` 的 PostgreSQL Job `149671389549` 已从 in_progress 进入 completed/failure；失败步骤精确为 `Tenant role isolation IT`。
- 同一 Job 中 Schema 初始化、remaining schema migrations、Flyway empty/upgrade IT、Ollama model lifecycle PostgreSQL IT、Auth persistence and MFA concurrency IT 均 success。
- Alert adapter security smoke Job `149671390231` 在最新轮询时 in_progress；Unit tests Job `149671390355` queued。
- 失败 Job 日志下载返回 Azure BlobNotFound；Run artifact API 返回 total_count=0。失败测试名、断言、异常堆栈不可用，根因保持 `NOT_VERIFIED`。不能沿用上一轮两个测试的推断，也不能凭 suite 名称猜测失败原因。
- 已更新 PR #1622 描述并新增评论，要求恢复 Runner 本机原始 Maven 日志与 Surefire XML；恢复证据前不作猜测性代码修改。PR 仍 Draft，head `08edaebaf1fbb0312dea5d05d6f97f46d6accec9`，ahead=5/behind=0。
- Local Runner `NOT_RUN`；Independent Review `PENDING`；独立 PostgreSQL/Redis `NOT_RUN`。


#### 14.6 Run #9790 后续轮询

- PostgreSQL Job `149671389549`：completed/failure，唯一报告的失败步骤仍为 `Tenant role isolation IT`；该 Job 前面的 Schema、migration、Flyway、Ollama、Auth persistence/MFA suites success。
- Alert adapter security smoke Job `149671390231`：completed/success。
- Unit tests Job `149671390355`：in_progress，当前步骤 `Verify AI domain and database boundaries`。
- Run API 总状态仍 `in_progress`；结论为 PostgreSQL partial failure + Alert success + Unit in progress。已在 PR #1622 更新描述和评论。
- 失败日志仍 BlobNotFound，artifact list 暂为空；不做猜测性代码修改。等待 Unit 完成并尝试再次获取 PostgreSQL diagnostics/artifacts。


- 再次轮询：Unit Job `149671390355` 已进入 `Run unit tests`，仍 in_progress；PostgreSQL failure 和 Alert success 状态未变。Run #9790 仍 in_progress，artifact total_count=0。


## 15. 当前主线漂移与本人改密修复重新基线（2026-12-11）

### 15.1 后端主线与旧 PR #1622 处置

- 后端 main 已前进到 `f3764161cd1e3e1d1f4071bf9d615039dbe81d3d`，提交标题 `fix(auth): wire admin user service call sites (#1621)`；该提交的第二父提交为 #1621 head `053eed2f17ddbabb3198988f6bfbf7428491a6f8`。
- GitHub PR #1621 元数据当前为 closed、merged=false；不要写成 PR 已合并。可确认的是该 head SHA 已成为当前 main 的父提交。
- 旧 PR #1622 head `08edaebaf1fbb0312dea5d05d6f97f46d6accec9` 相对新 main `f3764161...` compare 为 diverged：ahead=5 / behind=3。旧 Run `48692351312` 最终 PostgreSQL failure（Tenant role isolation IT）、Alert success、Unit success；具体 PostgreSQL 失败日志 BlobNotFound、artifact 0，根因 NOT_VERIFIED。旧分支不可作为新基线直接验收。

### 15.2 新 PR #1623

- PR：`https://github.com/jake1012wj/onevue-webflux/pull/1623`
- Branch：`fix/auth-own-password-mainline-20261211`
- Base：`f3764161cd1e3e1d1f4071bf9d615039dbe81d3d`
- Head：`a70c1e4fcbb73c241e685f8e5d1622842503feaa`
- Compare：ahead=3 / behind=0；PR open Draft、mergeable=true。
- 重新移植本人改密入口事务外编排，保留旧密码哈希条件更新栅栏，委托 main 已有 `OwnPasswordChangePersistenceService` 在主 PostgreSQL 事务内更新密码、历史、auth_version 和 Outbox。
- 两个构造器测试夹具补齐新依赖；RoleIsolation IT writer mock 默认返回空 Mono，并断言撤权失败不调用 writer、写入失败不报告成功、成功路径调用 writer。
- 新 Run `48693290872`（backend-ci #9792，pull_request，精确 head 同上）当前 queued；3 个 Job：Unit `149673943588`、PostgreSQL `149673944003`、Alert `149673944013` 均 queued。尚无新 head 测试结果。
- Local Runner `NOT_RUN`；独立 PostgreSQL/Redis `NOT_RUN`；Independent Review `PENDING`。不得沿用旧 PR #1622 的 CI 结果为新 PR 结论。

### 15.3 权限用户变更下一阶段静态事实

- `updateUser` 当前仍有主事务注解，并在事务链中执行 `sessionRevoker.revokeAll(id)`；后续还更新用户主体、员工档案、租户成员角色、扩展资料及 `USER_STATUS` Outbox。
- `deleteUser` 当前仍有主事务注解，并在事务链中执行远程撤权、删除当前租户员工/成员关系、统计剩余租户、写 `TENANT_MEMBERSHIP/USER_DELETION` Outbox，必要时清理密码历史并删除用户主体。
- `deleteUsers` 使用单个主事务包裹 `concatMap(this::deleteUser)`；批量原子性不能被拆成逐用户事务。
- 实现注释中 `deleteUser` 只写了 batchDelete 调用路径，但它也由 `UserController.delete（DELETE /{id}）` 直接调用。下一次修改应同时修正调用方注释，明确单删和批删两条路径。
- 尚未实施 update/delete 的事务边界拆分；当前是待开发事实，不是通过项。


### 15.4 PR #1623 最新测试增强与验收触发

- PR #1623 head 已更新为 `3c3d3379f3310b3b5b1475f9f45b33480fa24183`，相对 main `f3764161...` ahead=4 / behind=0，PR open Draft、mergeable=true。
- 额外增强 `AdminServiceRoleIsolationIT.invalidOwnPasswordChangeHasNoSideEffects`：清理 writer mock 调用记录，并明确断言旧密码错误时 `persistOwnPasswordChange` 从未调用。避免继续用 `userRepository.save` 的旧路径断言新实现。
- 最新 head 对应 Run `48693469815`（backend-ci #9793，pull_request）已创建，当前 pending；Job 列表尚未发布。先前 head `a70c1e4...` 的 Run #9792 不能作为新 head 证据。
- 旧 PR #1622 已追加评论说明新 PR #1623 supersedes 其过期基线；旧 PR 保留 open 作为历史记录，不再叠加提交。


## 16. 本轮精确基线复核与本人改密写入器审查（2026-12-11）

### 16.1 后端当前主线与 PR #1623 验收状态

- 本轮重新查询后端最近提交，当前可确认 main 最新 SHA 仍为 f3764161cd1e3e1d1f4071bf9d615039dbe81d3d（fix(auth): wire admin user service call sites (#1621)）。
- PR #1623：base f3764161cd1e3e1d1f4071bf9d615039dbe81d3d，head 3c3d3379f3310b3b5b1475f9f45b33480fa24183，open / Draft / mergeable；compare ahead=4 / behind=0。
- 精确 head 对应 Run 48693469815（backend-ci #9793，event=pull_request），Run API 状态 pending；Jobs API 返回空数组。不能推断 Job 已开始执行，也不能将此状态记为 PASS。
- 本轮重新读取 PR 评论与 review threads，均为空；Independent Review 仍 PENDING。
- Local Runner NOT_RUN；独立 PostgreSQL/Redis NOT_RUN。旧 PR #1622 的失败不能转记到 #1623。

### 16.2 OwnPasswordChangePersistenceService 静态审查

本轮读取 main 上 OwnPasswordChangePersistenceService.java，blob SHA 266c7d74aedc3c05900b4a9d3def62e437cd8dfc：

- 写入器独立标注 @Transactional(transactionManager = "transactionManager")，入口参数校验后通过 SQL 条件更新 onevue_user，同时匹配 id 与调用前读取的旧密码哈希。
- 仅当条件更新影响行数为 1 时，才继续写密码历史和 PASSWORD_CHANGE auth-version Outbox；影响行数不是 1 时返回 ADMIN-PASSWORD-CHANGED-RETRY。
- 该条件更新可阻止两个并发请求都基于同一旧哈希成功覆盖；密码、密码历史与 Outbox 依赖该独立事务原子提交。
- 静态检查未发现该写入器内部访问 Redis/BFF/远程 session 服务；事务隔离边界在代码层面明确。
- 但 PR #1623 的 RoleIsolation IT 主要通过 mock 写入器验证调用顺序，不能证明真实 Spring R2DBC 事务代理、SQL 条件更新、密码历史和 Outbox 回滚在真实 PostgreSQL 上正确。必须补充/确认真实写入器集成测试，至少覆盖：旧哈希匹配成功、旧哈希已变化返回重试错误、Outbox 写入失败时密码和历史回滚、并发双改密仅一个成功。
- 上述为静态审查结论，不是数据库运行验证；不得将其标记为测试 PASS。

### 16.3 updateUser / deleteUser / deleteUsers 当前代码事实

本轮重新读取 main 的 AdminServiceImpl.java（文件 blob SHA ca5c85b85c413ec62214ed4bdca71161ae55531e）及 AdminService.java（blob SHA 1eca1caa7a0d07bd55fbc8088f7efcf18c218674）：

- updateUser 仍标注主事务。停用状态变化时在事务链中调用 sessionRevoker.revokeAll(id)，随后写用户、员工、租户成员角色、扩展资料和 USER_STATUS Outbox；远程撤权仍未从数据库事务中拆出。
- deleteUser 仍标注主事务，远程撤权后删除当前租户员工与成员关系，查询剩余租户成员数，再写 TENANT_MEMBERSHIP 或 USER_DELETION Outbox；最后成员时清理密码历史并删除用户主体。
- deleteUsers 仍以单个主事务包裹 Flux.concatMap(this::deleteUser)。批次原子性依赖外层事务；内部同类调用不应被误判为重新经过 Spring 事务代理。
- AdminService.deleteUser 接口注释已写明 UserController.delete（DELETE /{id}），但实现类 AdminServiceImpl.deleteUser 注释目前只写批量调用链，漏掉直接单删路径。后续实现应同步修正实现类注释，避免接口与实现文档不一致。
- Controller 源码路径已核实为 com.onevue.system.controller.UserController，类级路由 /system/user；不得再猜测调用方或路径。

### 16.4 下一实现批次的验收门槛

1. updateUser 采用事务外编排 + 独立事务写入器；事务内重新锁定并校验用户、租户成员关系及目标状态。用户字段、员工档案、成员角色、扩展资料、auth_version 和 Outbox 保持单事务。
2. deleteUser 和 deleteUsers 共用经过验证的批量删除事务服务；批量先稳定去重并完成全量预检/撤权，再由单一事务重新锁定并校验关系，原子完成删除、最后成员判断和 Outbox 写入。
3. 保留同步 fail-closed 撤权，直到 Outbox Worker 到 BFF session 清理的投影、ACK/retry/dead 闭环有独立验收证据。
4. 新增真实 PostgreSQL 集成测试，覆盖并发关系变化、最后租户成员竞争、重复 userId、批量中单目标校验失败、Outbox 失败回滚及远程撤权部分成功后的安全重试语义。
5. 每个接口方法注释或 Swagger 注解上方必须明确调用位置/调用方；实现类注释也需与接口声明和实际 Controller 路由一致。

### 16.5 本轮执行状态

- 本轮完成 GitHub 最新主线/PR/CI/review 查询及上述源代码静态复核。
- 未修改后端业务代码；未运行本地 Runner、Maven、PostgreSQL 或 Redis 测试。
- 本节仅更新验收事实、风险和后续门槛，不代表后端修复完成或测试通过。


## 17. 本轮并行推进：#1623 精确验收复核与 #1624 调用方注释修复（2026-12-11）

### 17.1 PR #1623 再次复核

- 后端 main 仍为 `f3764161cd1e3e1d1f4071bf9d615039dbe81d3d`。
- PR #1623 仍为 Open / Draft；Base `f3764161cd1e3e1d1f4071bf9d615039dbe81d3d`，Head `3c3d3379f3310b3b5b1475f9f45b33480fa24183`，ahead=4 / behind=0。
- Run `48693469815`（backend-ci #9793，pull_request）仍 pending；Jobs API 返回空数组；commit combined status 无状态项；PR 评论与 review threads 在本轮查询时均为空（随后已新增验收评论 `7607178766`）。
- Local Runner NOT_RUN；独立 PostgreSQL/Redis NOT_RUN；Independent Review PENDING。
- mock writer 调用顺序测试不能证明真实事务代理和数据库原子性；真实 PostgreSQL 并发双改密、Outbox 故障回滚仍 NOT_VERIFIED。

### 17.2 后端权限代码注释修复 PR #1624

- 新建分支 `docs/auth-delete-user-callers-20261211`，精确从 main `f3764161cd1e3e1d1f4071bf9d615039dbe81d3d` 创建。
- 修正 `AdminServiceImpl.deleteUser` Javadoc，明确单删 `UserController.delete（DELETE /{id}）-> AdminService.deleteUser` 与批删 `UserController.batchDelete（POST /batch-delete）-> AdminService.deleteUsers -> 本方法`。
- PR #1624：Open / Draft；Head 已更新为 `7b1fe934d0de360cc8424e128bfe2ae606333c93`，Base `f3764161cd1e3e1d1f4071bf9d615039dbe81d3d`，ahead=2 / behind=0，mergeable=true。
- 精确 Head 本轮尚未发现 workflow run；Local Runner NOT_RUN；Review PENDING。PR 保持 Draft，不合并。
- 变更仅为 Javadoc；没有改动事务逻辑。最终 diff 仍需关注 EOF 换行格式，避免无关格式变化。

### 17.3 本轮开发边界

- 已完成一项实际代码文档修复并开 PR #1624；这不代表 `updateUser/deleteUser/deleteUsers` 事务边界问题已解决。
- 下一业务实现仍需抽取事务外编排和独立事务写入器，事务内重新锁定并校验用户/租户成员关系；批量删除必须保留一个独立主事务。
- 本轮没有修改用户更新/删除业务逻辑；未运行 Maven、本地 Runner、PostgreSQL 或 Redis 测试。


## 18. CI 队列后续轮询（2026-12-11）

- PR #1623 精确 Head `3c3d3379f3310b3b5b1475f9f45b33480fa24183` 的 Run `48693469815`（backend-ci #9793）在本轮后续轮询中已发布 3 个 Jobs，均为 queued：Alert adapter security smoke `149679725090`、Unit tests `149679725415`、PostgreSQL integration tests `149679725625`。这修正了本节 17.1 首次查询时 Jobs API 空数组的瞬时状态；目前仍没有开始执行的 Job 证据，不能记 PASS。
- PR #1624 精确 Head `7b1fe934d0de360cc8424e128bfe2ae606333c93` 对应 Run `48694920050`（backend-ci #9795）状态 pending；Jobs API 仍返回空数组。PR Open / Draft / mergeable=true，评论与 Review Threads 为空。
- Code History PR #41 当前 head `33a0994f5a0fc4865cf8bc876027f1747b33106d`，相对 main `15234a043d440406acc73e7cc0a92fdb25dfc5bb` ahead=10 / behind=0；该精确 head 尚未发现 workflow run。PR 继续保持 Draft。
- Local Runner 对上述 PR 均 NOT_RUN；独立 PostgreSQL/Redis NOT_RUN；Independent Review PENDING。所有 queued/pending 项保持未验收状态。


## 19. 本人改密 PR #1623 的真实 CI 失败定位与修复移植（2026-12-11）

### 19.1 最新主线与 PR 基线变化

- 后端 main 已由 PR #1624 推进到 `a5e711e11b8a30c6785197105adbabb80da7d440`；提交标题 `fix(auth): clarify direct and batch user deletion callers (#1624)`。
- PR #1624 已合并；其精确 Run `48694920050`（backend-ci #9795）Alert、PostgreSQL、Unit 三个 Job 均 success。
- Code History PR #41 已合并，merge commit `24705999ad9924587fab2a19f091b3bb7e3abc20`；本文件后续更新必须基于该最新 main 新建分支。

### 19.2 PR #1623 旧 Head 的 CI 失败证据

- 原 PR #1623 Head `3c3d3379f3310b3b5b1475f9f45b33480fa24183`，Run `48693469815`（backend-ci #9793）。
- Alert Job `149679725090` success；Unit Job `149679725415` success；PostgreSQL Job `149679725625` failure。
- PostgreSQL Job 原始日志已成功下载，测试类 `AdminServiceRoleIsolationIT`：15 tests、1 failure、3 errors、0 skipped。
- 具体失败：
  - `revokeFailureDoesNotSavePassword` 中对 Spring 事务代理执行 Mockito verify，matcher 未被目标 mock 消费。
  - `saveFailureAfterRevokeDoesNotReportSuccess` 中对事务代理执行 Mockito doReturn/stub，触发 `InvalidUseOfMatchersException`。
  - 后续 `savingOfficeWithoutCodeReturnsTheExistingBusinessError` 和 `userStatusChangeRecordsAuthVersionEventOnlyWhenStatusChanges` 分别受到 matcher 残留和 unfinished stubbing 污染。
  - `changingOwnPasswordRevokesAllSessions` 最终在 Spring ReactiveTransactionSupport 路径出现 NPE；这是未配置 mock 返回 Publisher 的级联表现，不是 PostgreSQL 服务启动失败。
- 同 Job 中 FlywayMigrationIT、OllamaModelLifecyclePostgresIT、PostgresAuthPersistenceIT、AI Studio authority IT 均通过；不能把失败扩大解释为整个 PostgreSQL 环境故障。
- 原始日志明确报告 artifact upload 因 GitHub Actions artifact storage quota exceeded 失败；但日志已直接取回，失败细节不再是 NOT_VERIFIED。

### 19.3 已提交修复与最新 PR #1625

- 旧 PR #1623 已关闭并标记由 #1625 替代；保留旧分支和失败 Run 作为历史证据，不合并、不删除分支。
- 新分支 `fix/auth-own-password-latest-main-20261211` 从最新 main `a5e711e11b8a30c6785197105adbabb80da7d440` 创建。
- 新 PR：`https://github.com/jake1012wj/onevue-webflux/pull/1625`。
- Head `83a29c053111afcabdafc97cfe94b0ac11222530`，Base `a5e711e11b8a30c6785197105adbabb80da7d440`，ahead=4 / behind=0，Open / Draft / mergeable=true。
- 修复内容：
  1. RoleIsolation IT 用 `AopTestUtils.getUltimateTargetObject` 对 Spring 事务代理解包后再执行 Mockito stub/verify。
  2. `AdminService` 测试 Bean 显式注入同一个 `OwnPasswordChangePersistenceService` Bean，避免服务实例与测试断言引用不同对象。
  3. 每次测试前清理 writer mock invocations，防止 PER_CLASS 生命周期下调用记录污染后续用例。
  4. `OwnPasswordChangePersistenceServiceTransactionalTest` 启用密码历史写入，验证 UPDATE、密码历史 INSERT/DELETE SQL 路径；新增 Outbox 失败时 Reactive 事务代理调用 rollback 且不 commit 的用例。
- 新 PR 精确 Head 的 Run `48698284787`（backend-ci #9800）已创建，查询时为 queued；尚无测试结果。Local Runner NOT_RUN；Independent Review PENDING。
- 新增 Outbox rollback 测试使用 mock `ReactiveTransactionManager` 和 `DatabaseClient`，证明事务代理在 Outbox 异常时请求 rollback，不等同真实 PostgreSQL 的数据回滚证明。真实并发双改密与 Outbox 失败回滚仍需 PostgreSQL 集成验收。

## 20. updateUser / deleteUser / deleteUsers 事务边界完整实施方案（待确认后改核心业务）

### 20.1 当前问题和范围

本方案针对后端 `AdminServiceImpl.updateUser/deleteUser/deleteUsers`，不扩大到登录、JWT 结构、MFA 或全局认证协议：

- `updateUser` 当前在主数据库事务链内调用 `sessionRevoker.revokeAll`，之后更新用户、员工、租户成员角色、扩展资料及 `USER_STATUS` Outbox。
- `deleteUser` 当前在主事务链内调用远程会话撤销，然后删除当前租户员工记录和成员关系，计算剩余租户成员，写 `TENANT_MEMBERSHIP/USER_DELETION` Outbox；最后一个租户成员时清理密码历史并删除用户主体。
- `deleteUsers` 当前以一个主事务包裹 `Flux.concatMap(this::deleteUser)`。必须保留整批 all-or-nothing，不能拆成逐用户事务。
- 影响范围：用户资料、停用状态、员工档案、租户成员角色、租户成员关系、密码历史、auth_version、Outbox、BFF/AuthSession 撤权。目标是事务边界和重试语义调整，不改变 RBAC 权限模型或前端 API 路由。

### 20.2 目标架构

采用“事务外编排器 + 独立事务写入器 + 提交后会话撤销”的边界：

1. **事务外编排器**：读取当前租户上下文，规范化请求，做入口级权限和参数检查；不持有数据库事务，不在事务内部调用 Redis/BFF/SessionRevoker。
2. **独立事务写入器**：仅执行 PostgreSQL 读写和 Outbox 写入，显式使用 `@Transactional(transactionManager = "transactionManager")`；不调用远程会话服务。
3. **提交后撤销**：数据库事务提交后，编排器再调用 `sessionRevoker.revokeAll`。Outbox 中的 auth_version 事件是持久化撤权信号；同步撤销继续保留，直到 Outbox Worker 到 BFF session 清理的投影、ACK/retry/dead 闭环通过独立验收。
4. **幂等和重试**：用户状态/成员关系写入和 Outbox 先持久化。提交后同步撤销失败时，不能声称数据库回滚；必须返回明确的可重试错误/结果，并确保重复请求仍会触发撤销，不能只在“状态刚好发生变化”时才撤销。Outbox Worker 负责最终重放，不能依赖进程内补偿。
5. **无远程副作用入事务**：禁止在任何写入器或事务回调中执行 SessionRevoker、Redis 删除、HTTP/BFF 调用。

### 20.3 updateUser 实施步骤

- 新增 `UserUpdatePersistenceService`（命名可在实现前统一），入参包括 tenantId、userId、规范化后的请求和预期版本/状态快照；返回实际变更与是否需要撤销会话的结果。
- 写入器在单事务中按稳定顺序锁定 `onevue_user` 行（`FOR UPDATE`），重新校验用户存在、租户成员关系和目标可操作性；不能信任事务外预检结果。
- 在锁内重新读取员工档案与租户成员角色，按现有 PATCH/空值语义合并 nickname/email/phone/status、安全问题、员工姓名/机构/公司/岗位/电话、成员角色、扩展资料。
- 用户、员工、租户角色、扩展资料、auth_version 和 `USER_STATUS` Outbox 必须同事务提交；Outbox 失败时全部回滚。
- 对停用请求，即使数据库状态已是停用，也必须保留幂等的会话撤销重试路径；不能因 `statusChanged=false` 而跳过尚未成功的会话清理。
- 事务提交后再执行同步 `revokeAll(userId)`。远程撤销失败时明确记录“数据库变更已提交、会话撤销待重试”，并由持久化 Outbox Worker 继续清理；不能返回会让调用方误以为数据库未变更的普通回滚语义。

### 20.4 deleteUser / deleteUsers 实施步骤

- 单删和批删共用一个批量写入器；单删只是传入单元素集合，不能通过同类内部调用 `this::deleteUser` 拼装事务。
- 编排器先校验 ID 集合非空、去除重复并按数值稳定排序，确认当前租户和目标权限；批量目标必须全量预检，不能边删边发现无权目标。
- 写入器在一个主 PostgreSQL 事务中按 userId 升序锁定所有目标用户行及对应租户成员关系，重新校验每个目标仍属于当前租户且可删除；任一目标校验失败则整批不产生变更。
- 对每个用户删除当前租户员工记录与成员关系，计算剩余租户成员数；仍有其他租户时写 `TENANT_MEMBERSHIP` 事件，最后一个租户成员时先写 `USER_DELETION` Outbox，再清理密码历史并删除用户主体。Outbox 无用户外键这一既有前提必须保持。
- 所有用户的成员关系删除、最后成员判断、用户主体清理和 Outbox 写入必须在同一个事务提交；不能拆成 N 个独立事务。
- 事务提交后，对去重后的用户 ID 集合执行同步 `revokeAll`；部分远程失败时汇总失败对象并返回明确的可重试结果。重试必须幂等，不能因成员关系已删除就完全失去再次触发会话撤销的入口；持久化 Outbox Worker 是最终恢复路径。

### 20.5 事务一致性、并发与失败处理

- 锁顺序固定为 userId 升序，再锁 tenant membership，避免批量交叉请求死锁。
- 用户更新与删除竞争时，以同一用户行锁串行化；删除事务拿锁后重新检查状态和租户关系，不能依赖事务外快照。
- 两个并发请求删除同一用户/租户成员关系时，一个成功，另一个按明确幂等策略返回已删除或目标不存在；不得重复产生不一致的 Outbox。
- 多租户用户删除其中一个租户时，不得误删其他租户员工/成员数据；只有最后成员删除才删除用户主体和密码历史。
- Outbox 失败必须回滚所有相关数据库写入；远程撤销失败发生在 commit 后，不能伪装为数据库 rollback。
- 需要检查现有 Outbox 去重键唯一约束与 `recordUserChanges` 语义；若无法支持安全重试，先提出 operationId/receipt 的最小扩展方案和迁移回滚计划，不得直接猜测并引入新表。

### 20.6 分层验收矩阵

**单元/服务测试**
- 请求规范化、重复 ID、空 ID、租户上下文缺失、权限拒绝。
- 事务写入器不调用 SessionRevoker/Redis/HTTP。
- 编排器保证远程撤销在事务提交后执行。
- 同状态停用/删除重试仍能重新触发会话撤销。

**真实 PostgreSQL 集成测试**
- updateUser 的用户/员工/租户角色/扩展资料/Outbox 原子提交与 Outbox 故障回滚。
- updateUser 与 deleteUser 并发竞争及行锁重检。
- 单删保留其他租户成员；最后成员删除用户主体和密码历史，并正确写 `USER_DELETION`。
- 批量去重、任一目标无权/不存在时整批无变更、Outbox 中途失败整批回滚。
- 并发删除最后两个租户成员时只有一个事务正确执行最终用户删除。
- 验证提交后远程撤销；远程撤销失败后重复调用和 Outbox 重放可以恢复。

**Redis/BFF 与跨实例验收**
- auth_version projection 先推进，再清除 AuthSessionStore，再 ACK。
- Redis 故障、BFF 不可用、Worker lease 过期、重复事件、retry/dead 和多实例并发。
- 在 Worker 独立验收前，同步 fail-closed 撤销不得移除。

**接口与文档验收**
- `UserController.update（PUT /system/user/{id}）`、`delete（DELETE /system/user/{id}）`、`batchDelete（POST /system/user/batch-delete）` 调用链注释与 Swagger 注解保持准确。
- 每个新增/修改接口方法注释上方写清调用方；实现类和接口文档一致。

### 20.7 影响、回滚和分阶段发布

- 首选不新增数据库表或修改 JWT/登录协议；若 Outbox 幂等键不足以支持提交后撤销重试，必须先单独提交 schema/迁移方案，不与业务重构混在同一 PR。
- 代码回滚通过回退事务编排器/写入器接线提交；保留已写入 Outbox 事件，由兼容 Worker 消费，不删除或逆向清理已提交的 auth_version。
- 分阶段：A. #1625 本人改密真实验收；B. updateUser 写入器与服务测试；C. 单删/批删共用写入器和原子性测试；D. BFF/Redis Worker 端到端验证；E. 小流量验证后再考虑移除同步撤销。
- 本方案涉及核心用户/权限数据写入和会话撤销语义。完成方案评审前不修改 `updateUser/deleteUser/deleteUsers` 生产逻辑；当前只进行证据补齐、测试修复和文档化。


## 21. PR #1625 最新测试夹具补充（2026-12-11）

- PR #1625 最新 Head 更新为 `d764f5c7c2133088bf630c08a5cf16f26c5b1049`，Base `a5e711e11b8a30c6785197105adbabb80da7d440`，ahead=5 / behind=0。
- 追加修正 RoleIsolation IT 的 `clearInvocations`：同样必须对 `AopTestUtils.getUltimateTargetObject(ownPasswordChangePersistenceService)` 执行，不能对 Spring 事务代理直接清理调用记录。
- 旧 Head `83a29c053111afcabdafc97cfe94b0ac11222530` 的 Run `48698284787`（backend-ci #9800）不适用于当前 Head；本轮对精确 Head `d764f5c7...` 尚未查到新的 workflow run。旧 Run 的三个 queued Jobs 不可计入新 Head 的验收。
- 当前 PR 仍 Open / Draft / mergeable=true；Local Runner NOT_RUN；Independent Review PENDING。
- 本轮仅继续修复测试夹具，没有改变改密业务逻辑；真实 PostgreSQL 事务原子性仍未验证。


## 22. 最新 main 与 PR #1626 测试代理清理修复（2026-12-11）

### 22.1 后端基线重新核对

- 后端 main 最新 SHA：`8d87bf4ca6e94200c5bf8a9411f995bca5f91dae`。
- main 已包含本人改密生产代码、事务写入器接线及此前大部分代理 Mock 测试修复；旧 PR #1625 从原 base `a5e711e11b8a30c6785197105adbabb80da7d440` 落后 9 个提交并与 main 分叉。
- 逐文件对比发现 main 的 `AdminServiceRoleIsolationIT.invalidOwnPasswordChangeHasNoSideEffects` 仍将 Spring 事务代理本身传给 `Mockito.clearInvocations`；同类 stub/verify/clear 均应使用 `AopTestUtils.getUltimateTargetObject` 返回的底层 mock。
- 旧 PR #1625 已关闭并由 #1626 替代；不删除旧分支、不将旧 Run 结果转记新 Head。

### 22.2 最小修复 PR #1626

- PR：`https://github.com/jake1012wj/onevue-webflux/pull/1626`。
- 分支：`test/auth-password-proxy-clear-latest-main-20261211`。
- Base：`8d87bf4ca6e94200c5bf8a9411f995bca5f91dae`。
- Head：`89697042337c432b18cd2e2f1bdffd1a130c6b13`。
- Compare：ahead=1 / behind=0；只改 `AdminServiceRoleIsolationIT.java` 一行，将 clearInvocations 的第三个参数替换为 `ownPasswordChangePersistenceServiceMock()`。
- PR Open / Draft；最新查询 mergeable=true；没有 review、inline thread 或 PR 评论。
- Run `48699473739`（backend-ci #9803）已创建，Alert adapter security smoke Job `149695116830`、Unit tests Job `149695117221`、PostgreSQL integration tests Job `149695117283` 均 queued。尚无执行结果。
- 后端 main push Run `48698863582`（backend-ci #9802）仍 pending，Jobs API 尚无 Job 记录。
- Local Runner NOT_RUN；独立 PostgreSQL/Redis NOT_RUN；Independent Review PENDING。

### 22.3 验收纪律

- PR #1626 只有一行测试夹具修复；不能宣称本人改密真实 PostgreSQL 并发、Outbox 失败回滚或 BFF/Redis 撤权已验收。
- PR #1623 旧 Run #9793 的 PostgreSQL Job 失败证据只适用于旧 Head；主线当前版本与 #1626 必须按各自精确 SHA 重新核验。
- CI 队列不阻塞后续独立权限开发，但未执行测试不能标记 PASS。


## 23. CI 排队根因证据与本地 Runner 恢复动作（2026-12-11）

### 23.1 Runner 约束已从工作流配置确认

后端 main 的 `.github/workflows/backend-ci.yml`（blob `c5f435bc91936e6edd6a7e2f1841c083d9db71bf`）中三个主要 Job 的 `runs-on` 均为：

```yaml
runs-on: [self-hosted, macOS, ARM64, onevue-mac]
```

位置：workflow 第 30、185、250 行。当前 CI 不是 GitHub 托管 Runner，而是依赖已注册且在线的 onevue-mac 自托管 Runner。

### 23.2 PR #1626 队列证据

Run `48699473739`（backend-ci #9803）对应精确 Head `89697042337c432b18cd2e2f1bdffd1a130c6b13`。Jobs API 返回 3 个 Job：

| Job | Job ID | 状态 | Runner |
|---|---:|---|---|
| Alert adapter security smoke | 149695116830 | queued | self-hosted / macOS / ARM64 / onevue-mac |
| Unit tests | 149695117221 | queued | self-hosted / macOS / ARM64 / onevue-mac |
| PostgreSQL integration tests | 149695117283 | queued | self-hosted / macOS / ARM64 / onevue-mac |

三个 Job 的 `runner_id=0`、`runner_name=""`，且尚无 steps。Run 状态 queued。该证据说明当前验收阻塞在自托管 Runner 分配阶段，而不是测试失败；但仅凭此证据不能断言 Runner 进程退出或主机故障。

### 23.3 可执行恢复与验收动作

在用户 Mac mini 的 runner 主机执行并留存原始输出：

1. 确认 Actions Runner 服务/进程处于在线状态，标签包含 `self-hosted`、`macOS`、`ARM64`、`onevue-mac`。
2. 确认 runner 工作目录磁盘空间、网络连通、runner diagnostic 日志和服务日志。
3. 不要通过改成 GitHub 托管 Runner 来绕过项目当前本地验收环境要求；如要改 Runner 策略，应单独评估本地依赖、密钥和 PostgreSQL 环境。
4. Runner 恢复后让原 Run 自行领取队列；如 GitHub 已将其取消或超时，按 PR 精确 Head 重跑，并记录 run ID、Job ID、SHA、命令、退出码、测试统计和日志路径。
5. 继续并行推进不依赖该 Runner 的代码审查与文档工作；不得将 queued 记为 PASS，也不得把 Local Runner NOT_RUN 改成已执行。

当前结论：PR #1626 的 CI 为 `QUEUED_WAITING_FOR_SELF_HOSTED_RUNNER`；Local Runner 实际执行证据仍为 `NOT_RUN`。


## 24. 最新 main 已吸收测试代理修复，旧验收 PR 关闭（2026-12-11）

### 24.1 最新主线状态

- 后端 main 最新 SHA：`24425be246e707882ec26f4c661980a960864aaf`。
- 主线包含提交 `d764f5c7c2133088bf630c08a5cf16f26c5b1049`（`test(auth): clear writer mock through transaction proxy target`），将 `invalidOwnPasswordChangeHasNoSideEffects` 的 `clearInvocations` 参数恢复为 `ownPasswordChangePersistenceServiceMock()`。
- 此提交已进入 main，但 PR #1625 API 状态仍为 Closed / merged=false；不得错误描述为 PR #1625 正式合并。应以 main 中的精确提交 SHA 作为代码事实。
- PR #1626 因修复已进入 main，已于 2026-12-11 关闭，merged=false；分支保留，不删除。

### 24.2 当前 main CI

- Main push Run：`48700202601`（backend-ci #9804），Head 为 `24425be246e707882ec26f4c661980a960864aaf`。
- Jobs：Unit tests `149697933222`、Alert adapter security smoke `149697933716`、PostgreSQL integration tests `149697933733`，目前全部 queued。
- 旧 PR #1626 Run `48699473739` 对应旧 Head `89697042337c432b18cd2e2f1bdffd1a130c6b13`，不作为当前 main 验收结果。
- 旧 PR #1625 Run `48698851364` jobs API 当前无 Job 记录，不作为 PASS 证据。
- backend-ci workflow 的三个主要 Job 使用自托管标签 `[self-hosted, macOS, ARM64, onevue-mac]`；当前 main 验收仍等待该 Runner 分配。
- Local Runner 实际执行仍为 NOT_RUN；不能将 queued 记录成 PASS。

### 24.3 分支处置规则

- PR #1626 已关闭，原因是修复已在 main，不需要重复合并。
- 原 PR #1626 branch 保留用于审计；任何后续新修复必须从最新 main `24425be246e707882ec26f4c661980a960864aaf` 创建分支。
- 真实 PostgreSQL 并发改密、Outbox 故障回滚、BFF/Redis 多实例撤权仍 NOT_VERIFIED。


## 25. 权限服务调用方注释补齐 PR #1627（2026-12-11）

### 25.1 发现的存量注释缺口

按新增规则检查权限服务接口与实现，发现以下方法原先缺少明确调用位置/调用方：

- `AdminService.assignRolePermissions`：实际入口为 `AdminController.assignRolePermissions`，路由 `PUT /role/{id}/permissions`。
- `AdminService.saveUserDataPermissions`：实际入口为 `UserController.saveDataPermissions`，路由 `PUT /{id}/data-permissions`。
- `RoleService.assignPermissions`：由 `AdminServiceImpl.assignRolePermissions` 调用，属于服务内部调用链。

Controller 实际调用语句已核对；没有根据方法名猜测调用方。

### 25.2 文档注释 PR #1627

- PR：`https://github.com/jake1012wj/onevue-webflux/pull/1627`。
- Base：`24425be246e707882ec26f4c661980a960864aaf`。
- Head：`397541d83f6232890624730360a32235acd66d76`。
- Compare：ahead=4 / behind=0。
- 仅修改四个 Java 文件的 Javadoc：AdminService、AdminServiceImpl、RoleService、RoleServiceImpl；无业务逻辑、SQL、权限策略、事务或接口行为改动。
- PR Open / Draft / mergeable=true；当前没有 review、inline thread 或 PR 评论。
- Run `48701147579`（backend-ci #9805）已创建，三个 Job（Alert adapter security smoke、PostgreSQL integration tests、Unit tests）均 queued。
- main Run `48700202601`（backend-ci #9804）三个 Job 也仍 queued；两者都等待 `self-hosted / macOS / ARM64 / onevue-mac` Runner。
- Local Runner NOT_RUN；CI NOT_VERIFIED（queued，不是失败，也不是通过）。

### 25.3 后续规则

新增/修改接口方法时，Javadoc 或 Swagger 注解上方必须标明真实调用方、路由或上游服务调用链。后续存量接口按权限、认证、用户管理等高风险链路优先逐步补齐；文档注释改动与业务事务改造分开提交，避免混合验收。


## 26. 权限服务调用链第二批补齐（2026-12-11）

### 26.1 扩展范围

在 PR #1627 原四处注释基础上，继续从真实 Controller 调用语句核对角色授权链路，扩展到以下服务方法：

- AdminService / AdminServiceImpl：角色菜单读取与分配、角色权限码读取、角色机构范围读取与分配、角色用户读取与分配、用户角色读取与分配、用户级数据权限读取。
- RoleService / RoleServiceImpl：当前用户角色编码查询、角色菜单快照、菜单读取与分配、角色权限码读取、角色机构范围读取与分配、角色用户读取与分配。
- 所有调用链使用已核对的 Controller 路由或上游服务方法；没有从方法名臆造调用方。

### 26.2 顺手修正的注释错误

在 `RoleServiceImpl.findPermissionCodes` 上发现复制粘贴遗留的 Javadoc 描述为“删除角色”，与实际方法不符。本次更正为“查询角色权限码”，并补齐调用链。只改注释，不改变方法行为。

### 26.3 PR #1627 最新状态

- PR：`https://github.com/jake1012wj/onevue-webflux/pull/1627`。
- Base：`24425be246e707882ec26f4c661980a960864aaf`。
- Latest Head：`5a343f4d5d6cbc91e5651c2c88e60e12ee8da7c9`。
- Compare：ahead=8 / behind=0。
- Changed files：4 个 Java 文件，全部是 Javadoc；本轮没有业务代码、SQL、事务或权限策略变更。
- PR Open / Draft / mergeable=true；截至检查时没有 PR 评论和 review thread。
- 最新 workflow Run：`48701978130`（backend-ci #9808），status=pending，Jobs API 暂无 Job 条目。
- main Run #9804 的三个 Job 仍 queued。
- Local Runner NOT_RUN；当前 Head 的 CI NOT_VERIFIED。

### 26.4 继续分批策略

PR #1627 当前覆盖角色/用户授权主链路。后续按权限影响面继续检查 AdminService 其余接口（权限目录、用户生命周期、会话管理、租户/机构管理），每批从最新 main 建立分支，先核实真实 Controller/上游调用方，再只补注释并单独验收；不把全接口一次性机械替换，避免错误调用链污染文档。


## 27. PR #1627 验收描述与精确 Head 对齐（2026-12-11）

复查发现 PR #1627 的 GitHub PR 描述仍停留在第一批提交 Head `397541d83f6232890624730360a32235acd66d76`，但实际分支 Head 已推进到 `5a343f4d5d6cbc91e5651c2c88e60e12ee8da7c9`。旧描述仅列出四处初始缺口，未覆盖第二批扩展范围，存在验收对象与变更清单不一致风险。

本轮已将 PR 描述修正为当前精确版本：
- Base：`24425be246e707882ec26f4c661980a960864aaf`。
- Head：`5a343f4d5d6cbc91e5651c2c88e60e12ee8da7c9`。
- Compare：ahead=8 / behind=0。
- 四个 Java 文件的 Javadoc-only 修改；列出角色菜单/权限码/机构/成员、用户角色及数据权限链路。
- 明确记录 `RoleServiceImpl.findPermissionCodes` 的错误 Javadoc 修正。
- CI #9808 pending 且 Jobs API 暂无条目；main #9804 三个 Job queued；Local Runner NOT_RUN；所有当前 Head 测试 NOT_VERIFIED。

未修改代码，不改变 PR Draft 状态，不合并。


## 28. 公司与机构管理服务调用方注释第三批（2026-12-11）

### 28.1 核对范围

以 main `24425be246e707882ec26f4c661980a960864aaf` 为基线，读取 OfficeController、CompanyController 的真实方法路由和 Service 调用语句，补齐 AdminService 与 AdminServiceImpl 的调用链：

- 机构：`GET /system/office/list`、`POST /system/office/save`、`PUT /system/office/{code}/status`、`GET /system/office/export`、`POST /system/office/import`、`DELETE /system/office/{code}`。
- 公司：`GET /system/company/list`、`POST /system/company/save`、`PUT /system/company/{code}/status`、`DELETE /system/company/{code}`。

本批只修改 Javadoc，不改机构/公司业务逻辑、租户边界、SQL、事务或 API。

### 28.2 精确 Head 与验收状态

- PR #1627：`https://github.com/jake1012wj/onevue-webflux/pull/1627`。
- Base：`24425be246e707882ec26f4c661980a960864aaf`。
- Current Head：`8c224e4733bfa0f7daec24062b89fbe7ce71f3eb`。
- Compare：ahead=10 / behind=0；4 个 Java 文件，Javadoc-only。
- 最新 PR workflow Run：`48702574807`（backend-ci #9810），status=pending。
- 旧 Head Run #9808 `48701978130` 不可代替当前 Head 验收；main Run #9804 `48700202601` 三个 Job 仍 queued。
- Local Runner NOT_RUN；当前 Head 测试 NOT_VERIFIED；PR 保持 Open / Draft，不合并。

### 28.3 PR 描述同步

已将 PR 描述同步为三批完整范围与精确 Head，防止旧描述只列初始四处注释造成审查对象不一致。


## 29. 授权资源目录与数据策略调用链第四批（2026-12-11）

### 29.1 真实调用链核对与注释范围

从后端 main `24425be246e707882ec26f4c661980a960864aaf` 核对 Controller 类级路径、方法路由和调用语句，补齐：

- `AuthorizationResourceTreeService.loadCatalog/load`：由 `AuthorizationResourceCatalogController` 的资源目录和角色资源树查询接口调用。
- `DataPolicyService.get/save`：由 `DataPolicyController` 的 GET/PUT `/system/data-policy` 调用。
- `MenuDataPolicyService.get/save`：由 `MenuDataPolicyController` 的菜单数据策略 GET/PUT 接口调用。
- `MenuDataPolicyService.summaries`：由 `AuthorizationResourceTreeService.loadCatalog` 内部调用。
- `MetadataQueryService.query`：由 `MetadataQueryController.query`（GET `/system/metadata/query`）调用。

本批仅修改 4 个服务类的 Javadoc，共 8 处调用位置注释。没有修改业务逻辑、SQL、权限策略、事务或 API 行为。

### 29.2 语义边界

菜单数据策略仍是配置管理，不得将本次文档工作描述为策略已接入业务查询或已生效。资源目录与数据策略的既有租户边界不变。

### 29.3 精确版本与验收

- PR #1627 Base：`24425be246e707882ec26f4c661980a960864aaf`。
- Current Head：`78a56166e8826c07b38ee565351ce7451d71a8c4`。
- Compare：ahead=14 / behind=0；总计 8 个 Java 文件，Javadoc-only。
- 最新 PR workflow Run：`48702884567`（backend-ci #9811），status=pending；当前 PR Head jobs 暂无条目。
- Main Run #9804 `48700202601` 对应 main SHA `24425be...`：Unit tests Job `149697933222` completed/success，Maven log contains BUILD SUCCESS and module summaries `748 tests / 0 failures` and `746 tests / 0 failures / 5 skipped`; security smoke Job `149697933716` in_progress；PostgreSQL Job `149697933733` queued。
- Unit Job 的 Artifact 上传步骤因 GitHub storage quota 报错，但 Job conclusion 为 success；上传步骤未成功。
- Local Runner NOT_RUN；main 的 Unit PASS 不替代当前 PR Head 验收；PR 保持 Open / Draft。

## 30. Code History PR #43 关闭状态与后续记录分支（2026-12-11）

- Code History main 当前 SHA：`61654c128999af36eaadf3d40a9e048869241c4d`，其文件内容已包含此前章节至第 28 节。
- PR #43 当前为 Closed，`merged=false`，`merged_at=null`；不把它描述为 GitHub merged PR，也不重新打开。
- 章节 29 及本轮验收增量从当前 Code History main 创建新分支 `docs/auth-acceptance-followup-20261211`，避免在已关闭 PR #43 上继续追加提交。
- 新分支只新增本节验收事实与第 29 节调用链记录；后续单独 PR，保持审计边界。


## 31. Main Run #9804 单元与安全冒烟完成，PostgreSQL 集成继续执行（2026-12-11）

精确 main SHA：`24425be246e707882ec26f4c661980a960864aaf`；Run：`48700202601`。

### 31.1 Unit tests
- Job `149697933222` completed / success。
- 日志有 Maven `BUILD SUCCESS`；模块级汇总包含 `748 tests / 0 failures / 0 errors`、`746 tests / 0 failures / 0 errors / 5 skipped` 等。
- Artifact upload 步骤报 GitHub storage quota exceeded；Job conclusion 仍为 success。测试执行结果与 Artifact 上传结果分开记录。

### 31.2 Alert adapter security smoke
- Job `149697933716` completed / success。
- 日志共出现 20 条 `[PASS]` 记录（其中最后两个断言在诊断归档阶段重复输出），未发现 `[FAIL]`。
- 覆盖无令牌/错误令牌拒绝、钉钉/飞书/Jira 转发、非法 JSON、超大请求体、未知路径、限流、日志不泄露令牌、非 HTTPS 目标拒绝、缺少令牌拒绝启动、渲染文件/目录权限及邮件/TLS 配置约束。
- Artifact upload 同样遇到 storage quota exceeded；Job conclusion 为 success。

### 31.3 PostgreSQL integration tests
- Job `149697933733` 当前 in_progress。
- 依赖启动、数据库空库检查、Schema 初始化、Flyway empty/upgrade IT 已完成。
- Ollama model lifecycle、Auth persistence/MFA concurrency、Tenant role isolation、PostgreSQL routing、RBAC 用户/角色/机构授权、Outbox 同事务/状态机/仓储并发/Worker 故障恢复、权限仓储行锁等前序 suite 已 completed / success。
- `Auth Redis session multi-instance IT` 正在执行；后续 Gateway JWT/Redis、限流、Refresh Token、AI Studio、AI Dev、Provider migration 等多个 suite 仍 pending。
- 当前不能把 PostgreSQL 整体 Job 标记为 PASS；最终结果待 Job 完成与日志。

### 31.4 PR #1627 当前 Head 的隔离原则
- PR #1627 Head `78a56166e8826c07b38ee565351ce7451d71a8c4` 的 Run #9811 `48702884567` 仍 pending，Jobs API 暂无条目。
- 上述 Run #9804 的单元和 security smoke 成功仅对应 main SHA `24425be...`，不替代 PR #1627 当前 Head 的测试。
- Local Runner NOT_RUN；PR #1627 保持 Open / Draft。

## 32. Ops 旧失败 Run 日志再次核验（2026-12-11）

Ops Run `48595849642` 四个 Job 仍为 completed / failure：Python sources compile、Bash deployment script regression、JSON schema validation、Python unit tests。再次尝试下载四份 Job 日志，全部返回 Azure Blob `BlobNotFound`（HTTP 404）。因此失败根因仍 NOT_VERIFIED；不盲目重跑，不将其改记为修复完成。Ops main 最新已知 SHA 仍为 `3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb`，当前无 open Ops PR。


## 33. 用户生命周期与账号安全服务调用链第五批（2026-12-11）

### 33.1 变更范围

后端 main 已推进到 `8988923aed5a69e54e44543ad2790a611415742a`。从该 SHA 新建后端分支 `docs/user-service-callers-latest-main-20261211`，并创建 PR #1628：

- PR：`https://github.com/jake1012wj/onevue-webflux/pull/1628`。
- Base：`8988923aed5a69e54e44543ad2790a611415742a`。
- Head：`66049d2d3b496ebc9573e6a5ffe5f259a896a601`。
- Compare：ahead=8 / behind=0。
- 4 个 Java 文件：AdminService、AdminServiceImpl、RoleService、RoleServiceImpl。
- 补齐用户创建、列表/分页、导入/导出、状态更新、密码重置、初始密码状态、本人资料和密保更新等真实 Controller 调用链。
- 不修改用户更新/删除/密码业务逻辑、事务、SQL、权限策略或 API 行为。

### 33.2 Controller 路由前缀纠正

复查发现旧 Javadoc 只写了方法级路径（如 `/{id}`、`/role/{id}/menus`），未包含 Controller 类级 `@RequestMapping`。已依据真实类级映射纠正：

- UserController：`/system/user`。
- AdminController：`/system`。
- RoleService 当前用户角色入口：`GET /system/user/info`。

避免将不完整路径留给后续开发和验收人员。

### 33.3 验收状态

- PR #1628 Run：`48704322519`（backend-ci #9812），queued；当前 PR Head 尚无测试结果。
- Local Runner NOT_RUN；当前 PR Head NOT_VERIFIED。
- main Run #9804 `48700202601` 对应 main SHA `24425be246e707882ec26f4c661980a960864aaf`，三个 Job 均 completed / success；不能替代 PR #1628 精确 Head 的验收。
- PR #1628 Open / Draft，不合并。

## 34. Main Run #9804 三类验收全部完成（2026-12-11）

精确 main SHA：`24425be246e707882ec26f4c661980a960864aaf`；workflow Run：`48700202601`（backend-ci #9804）。

| Job | Job ID | 结果 | 证据 |
|---|---:|---|---|
| Unit tests | 149697933222 | completed / success | Maven 日志出现 BUILD SUCCESS；模块汇总包含 748 tests / 0 failures 及 746 tests / 0 failures / 5 skipped |
| Alert adapter security smoke | 149697933716 | completed / success | 20 条 PASS 日志、0 条 FAIL；末尾两个断言在诊断归档阶段重复输出 |
| PostgreSQL integration tests | 149697933733 | completed / success | 30 个 Maven 模块汇总合计 578 tests / 0 failures / 0 errors / 1 skipped；RBAC、Outbox、Redis session、Gateway JWT、Refresh Token、AI Studio、AI Dev、Provider migration、File storage 等 suite 均完成 |

PostgreSQL 日志中的 macOS Netty DNS native provider 加载告警回退到系统 DNS；测试未失败。File consistency worker 的 checksum mismatch ERROR 是测试用例触发的预期日志，所在 suite 仍以 0 failures 成功结束。

Unit、security smoke、PostgreSQL 三个 Job 的 Artifact 上传均因 GitHub storage quota exceeded 报错；Job 结论仍为 success。Artifact 上传未成功，不能描述为产物归档成功。

以上三项 PASS 只适用于 main SHA `24425be...`，不能代替后续 PR #1628 Head `66049d2...` 的独立验收。


## 35. PR #1628 当前 Head 验收 Job 已排队（2026-12-11）

- PR #1628 精确 Head：`66049d2d3b496ebc9573e6a5ffe5f259a896a601`，Base：`8988923aed5a69e54e44543ad2790a611415742a`，ahead=8 / behind=0。
- Run `48704322519`（backend-ci #9812）已返回三个 Job，均 queued：
  - Alert adapter security smoke：`149711519221`。
  - Unit tests：`149711519659`。
  - PostgreSQL integration tests：`149711519747`。
- 当前 PR Head NOT_VERIFIED，Local Runner NOT_RUN；没有 PR 评论或 Review thread。
- PR 描述已补充三个精确 Job ID。
- main Run #9804 的三个 Job completed/success，但仅对应 SHA `24425be...`，不替代 PR #1628 的新 Head 验收。


## 36. PR #1628 第二批 AdminService 调用位置补齐（2026-12-11）

本轮基于 PR #1628 原分支继续审查 AdminService 接口，不新建与当前工作重复的分支。

- 在 `AdminService.java` 为 36 个原先缺少“调用位置”的方法补充 Controller 方法、完整 HTTP 路径和对应 Service 方法。
- 覆盖角色列表/分页/统计/保存/删除、权限目录、租户、员工、系统参数、在线会话、操作审计、安全审计、仪表盘等管理接口。
- 路径依据 `AdminController` 的类级 `@RequestMapping("/system")`、方法级 Mapping 和实际 `adminService.*` 调用核对。
- 只增加 Javadoc，不改变任何业务逻辑、SQL、事务、权限判断或 API 行为。
- 后端 PR #1628 新 Head：`a3187a8a06549c485826fe361d14c5e85bef01fb`；Base：`8988923aed5a69e54e44543ad2790a611415742a`；compare ahead=10 / behind=0。
- 变更仍为 4 个 Java 文件；PR #1628 Open / Draft，不合并。

## 37. PR #1628 最新 Head 的验收隔离（2026-12-11）

- 最新 Head `a3187a8a06549c485826fe361d14c5e85bef01fb` 对应 backend-ci Run `48705390569`（#9817），当前状态 Pending；Jobs API 当前返回空数组。
- 旧 Head `66049d2d3b496ebc9573e6a5ffe5f259a896a601` 对应 Run `48704322519`（#9815），旧三个 Job 仍 queued；不得将旧 Head 运行状态当作最新 Head 验收。
- PR #1628 描述已更新为最新 Head、ahead/behind、变更范围及 Run ID。
- 最新 PR Head：NOT_VERIFIED；Local Runner：NOT_RUN；未收到 PR 评论、Review 或 Review Thread。
- 任何其他 SHA 的 main/PR 测试结果均不替代本 Head 的验收。


## 38. PR #1628 岗位管理服务调用链第六批（2026-12-11）

基于后端 main `8988923aed5a69e54e44543ad2790a611415742a`，继续在 PR #1628 原分支完成岗位管理服务调用链审查：

- `PostController` 类级路由前缀为 `/system/post`。
- `listPosts`：GET `/system/post/list`。
- `listPostsPage` 与 `countPosts`：GET `/system/post/page`。
- `savePost`：POST `/system/post/save`。
- `updatePostStatus`：PUT `/system/post/{code}/status`。
- `deletePost`：DELETE `/system/post/{code}`。
- 在 `AdminService` 与 `AdminServiceImpl` 为上述 6 个方法补充调用位置和实现链路说明；实际 Controller 调用逐一核对。
- 只修改 Javadoc，不改变岗位授权策略、业务逻辑、SQL、事务或 API 行为。

最新后端 PR #1628：
- Base：`8988923aed5a69e54e44543ad2790a611415742a`。
- Head：`059c3549c0ab91fb05f839b71069f0e7b5e20284`。
- Compare：ahead=12 / behind=0。
- 修改仍限于 4 个 Java 文件。

验收：
- 旧 Head `a3187a8a06549c485826fe361d14c5e85bef01fb` 的 Run #9817 `48705390569` 仍 pending，Jobs API 返回空数组。
- 新 Head `059c3549c0ab91fb05f839b71069f0e7b5e20284` 尚未返回新的 workflow run 记录。
- 最新 PR Head NOT_VERIFIED；Local Runner NOT_RUN；不复用旧 SHA 的测试结果。


## 39. PR #1628 菜单服务接口与实现调用链第七批（2026-12-11）

从后端 main `8988923aed5a69e54e44543ad2790a611415742a` 核对 `MenuController` 的类级 `@RequestMapping("/system/menu")`、方法级映射及真实 Service 调用，补齐 `OnevueMenuService` 接口和 `OnevueMenuServiceImpl` 实现的调用位置：

- `getAllList`：GET `/system/menu/list`。
- `findAllList`：GET `/system/menu/findAllList`；分页端点复用同一 Service 方法：GET `/system/menu/findAllList/page`。
- `findListByParentId`：GET `/system/menu/findListByParentId`。
- `findListByUserId`：GET `/system/menu/findListByUserId`；分页端点复用同一 Service 方法：GET `/system/menu/findListByUserId/page`。
- `save`：POST `/system/menu/save`。
- `delete`：DELETE `/system/menu/{id}`。

接口 Javadoc 记录 Controller → Service interface；实现 Javadoc 记录 Controller → Service interface → implementation。确认菜单删除路径为 DELETE `/system/menu/{id}`。

本批仅修改两个 Java 文件的 Javadoc，不改变菜单租户可见性、GLOBAL/TENANT 作用域、权限校验、事务、SQL 或 API 行为。

后端 PR #1628：
- Base：`8988923aed5a69e54e44543ad2790a611415742a`。
- Head：`479b3462c99e2e46fdf0e2798110d2cab8835427`。
- Compare：ahead=14 / behind=0；6 个 Java 文件。
- Run #9820：`48706172214`，status=pending，Jobs API 返回空数组。
- 最新 PR Head NOT_VERIFIED；Local Runner NOT_RUN；PR 评论/Review/Review Thread 当前为空。

Code History PR #44 在本轮复查时为 Closed，head `93d855647128812d79b970adc374260d4875d3ba`，base `61654c128999af36eaadf3d40a9e048869241c4d`。不在已关闭 PR 上继续追加；本次记录从最新 Code History main `579e74d88ed16e67ac79c29f2cf4ca615d604266` 建立独立分支 `docs/menu-callsite-acceptance-20261211`。


## 40. 菜单 GLOBAL 按钮删除的权限目录清理缺陷（2026-12-11，待修复）

### 发现依据（后端 main：`8988923aed5a69e54e44543ad2790a611415742a`）

在 `onevue-system/.../MenuController.java` 核对以下实际代码路径：

1. `save(...)` 在菜单保存后调用 `syncPermission(saved, tenantId)`。该方法将按钮权限目录写入当前租户的 `onevue_permission`，即使菜单自身的 `scopeType=GLOBAL`、`onevue_menu.tenant_id IS NULL`，权限目录仍以当前租户 ID 保存。
2. `delete(...)` 删除前读取菜单摘要的 SQL 使用 `WHERE id = :id AND tenant_id = :tenantId AND is_deleted = 0`。
3. 因此，GLOBAL 菜单（租户列为 NULL）无法被这条摘要查询命中，`defaultIfEmpty(new MenuBrief(null, null))` 产生空摘要。
4. 后续 `removeOrphanPermission` 因摘要 type/permission 为空直接返回，不清理该租户下不再被引用的按钮权限目录记录。

### 影响与边界

- 平台管理员删除 GLOBAL 类型按钮菜单时，菜单服务本身允许删除，但控制器侧的孤立权限目录清理可能被跳过，留下当前租户 `onevue_permission` 残留记录。
- 这是资源清理一致性缺陷；本轮未证明它可绕过授权检查，也未观察到登录认证链被影响。
- 不能直接把 GLOBAL 菜单关联的权限目录改为全局删除：权限目录当前按 tenant_id 存储，同一权限码可能被多个菜单/租户引用。必须先确认跨租户引用模型和业务约束。

### 建议修复方案（待评审，不在本轮直接修改生产逻辑）

- 删除前通过可信租户上下文与菜单 ID 读取摘要，允许 `scope_type='GLOBAL' AND tenant_id IS NULL` 或当前租户 TENANT 菜单两种合法归属；不要仅用 `tenant_id=:tenantId` 限定菜单本身。
- 摘要读取必须与 Service 删除的作用域校验保持一致，避免对无权删除的记录执行清理。
- 仅在菜单删除成功后，按当前租户 permission 记录检查同租户是否仍存在引用；保留其他菜单仍引用的权限码。
- 对 GLOBAL 按钮需明确其权限目录的租户复制/创建策略；本次只清理当前租户下本次保存流程实际创建/维护的记录，不跨租户批量删除。
- 事务一致性需确认：菜单删除、孤儿权限清理、审计写入当前是否处于同一数据库事务；失败时应保持可恢复且不产生半完成状态。

### 必须补充的验收用例

1. 平台管理员删除 GLOBAL 按钮菜单：菜单删除成功，当前租户下无其他引用时清理对应权限目录。
2. 当前租户仍有另一个按钮引用相同权限码：删除目标菜单后权限目录必须保留。
3. 删除 TENANT 按钮菜单：保持现有行为。
4. 非平台管理员删除 GLOBAL 菜单：拒绝，且不删除权限目录。
5. 其他租户同权限码记录不受影响。
6. 摘要读取失败、菜单删除失败或权限目录清理失败时，验证事务边界与审计行为。

### 状态

- 发现级别：待修复 / 需代码评审。
- 生产代码本轮未改；未执行测试；不得标记 PASS。
- 需要先确认 GLOBAL 菜单按钮的跨租户权限目录生命周期，再按完整方案实施。


## 41. AdminService 调用位置复核与 PR #1628 关闭状态（2026-12-11）

### 本轮开发复核
- 发现 `AdminService.countRoles` Javadoc 存在重复 `@return` 标签，已删除重复项。
- 补充动态排序重载 `listPostsPage(int page, int size, String sortField, String sortOrder)` 的调用位置：`PostController.page`，GET `/system/post/page`。
- 补充动态排序重载 `listRolesPage(int page, int size, String sortField, String sortOrder)` 的调用位置：`AdminController.rolePage`，GET `/system/role/page`。
- 补充 `deletePermissions(List<Long> ids)` 的调用位置：`AdminController.deletePermissions`，POST `/system/permission/batch-delete`。
- 上述 3 个方法均在 `AdminService` 接口和 `AdminServiceImpl` 实现中补充调用链注释；仅 Javadoc 变更。

### 精确 Git 状态
- 后端 main：`8988923aed5a69e54e44543ad2790a611415742a`。
- 后端工作分支：`docs/user-service-callers-latest-main-20261211`。
- 最新分支 Head：`6ce4b9c4fc406bb18bc5bedaa2ae72fcb36648cd`。
- Compare：ahead=17 / behind=0；6 个 Java 文件。
- PR #1628 当前为 Closed、merged=false，关闭时间 `2026-12-11T03:38:27Z`。不擅自重新打开，也不另建重复 PR；分支上的新增提交保留，等待明确后续处置。
- 最新 Head 的 Run #9822：`48707265837`，pending；Jobs API 为空数组；最新 Head NOT_VERIFIED；Local Runner NOT_RUN。
- PR #1628 当前无 comments/reviews/review threads。

### 验收边界
- 本轮只做远程源码/Javadoc 检查和提交；未在本地执行 Maven、编译或单元测试。
- Run #9822 没有可检查 Job，不可标记 PASS。


## 42. GLOBAL 菜单删除缺陷的事务边界复核与基线刷新（2026-12-11）

### 最新后端基线
- 后端 main 已更新为 `50cd2abaaefb02cdedcd54cd042fb6b104fce0ba`。
- 旧调用链文档分支 Head `6ce4b9c4fc406bb18bc5bedaa2ae72fcb36648cd` 相对新 main：ahead=3 / behind=1。不得将旧 PR #1628 的旧基线当作最新验收基线。
- PR #1628 仍为 Closed / merged=false；不擅自重开或重复建 PR。
- 最新 main push Run #9823：`48707302009`，pending；未获得 Jobs 结果，不作为 PASS 证据。

### 进一步确认的真实事务顺序
基于最新 main 的 `onevue-system/src/main/java/com/onevue/system/controller/MenuController.java` 与 `OnevueMenuServiceImpl.java`：
1. `MenuController.delete` 先读取菜单摘要。
2. 调用 `onevueMenuService.delete(...)`。
3. `OnevueMenuServiceImpl.delete` 标注 `@Transactional(transactionManager = "transactionManager")`，在该服务方法的 reactive publisher 内获取菜单树写锁、校验 GLOBAL/TENANT 权限并删除菜单。
4. 服务删除 publisher 完成后，Controller 才继续 `removeOrphanPermission(...)`。
5. 最后再执行 `auditLogger.log("MENU_DELETE", ...)`。

因此，菜单删除事务与 Controller 后续的孤儿权限目录清理/审计不是天然同一个事务边界。即使把 GLOBAL 摘要查询修正确，清理或审计后续失败仍可能造成菜单已删除、权限目录未清理或审计未写入的部分完成状态。修复方案必须明确跨服务事务边界，不能只改查询条件。

### 方案评审约束（不等于批准实施）
- 先确认 `auditLogger` 与主 PostgreSQL 的写入机制，以及是否支持事务内写入/可靠 Outbox。
- 将菜单删除、权限目录引用检查与清理收敛到同一明确的事务服务边界；如果审计不能参与同一事务，采用事务 Outbox 或明确的补偿/重试机制。
- GLOBAL 菜单行通过 `scope_type='GLOBAL' AND tenant_id IS NULL` 定位；TENANT 菜单必须精确匹配可信 tenantId。
- 删除前快照、权限校验和真正删除必须针对同一菜单记录；禁止先对未授权目标执行副作用。
- 权限目录仅限当前租户；删除前检查同租户其他有效按钮引用。跨租户记录不得误删。
- 对并发菜单编辑/删除，复用菜单树写锁或提供等价锁策略，避免引用检查与删除之间竞态。
- 不触碰登录认证流程；不改用户生命周期或其他核心授权写入路径。

### 追加验收要求
在第 40 节 6 项用例之外增加：
7. 菜单删除成功后模拟权限目录清理失败，验证事务回滚或可靠补偿，不能静默遗留半完成状态。
8. 菜单删除成功后模拟审计失败，验证审计事务/outbox 语义和重试恢复。
9. 并发删除/新增同权限码按钮时，引用检查不会误删仍被引用的权限目录。

### 当前状态
- 发现已由最新 main 源码再次确认；影响定性仍是资源一致性/事务完整性，不是已证实的认证绕过。
- 生产代码未修改；测试未执行；状态 NOT_VERIFIED。
- 需先完成事务与审计方案评审，再按完整计划实现。


## 43. 后端新基线调用链 PR #1629 与 Ops 验收证据刷新（2026-12-11）

### 后端调用链文档 PR
旧 PR #1628 已 Closed / merged=false，旧分支相对新 main behind=1。为避免旧基线直接进入验收，本轮从最新 main `50cd2abaaefb02cdedcd54cd042fb6b104fce0ba` 新建独立分支 `docs/admin-callers-fresh-main-20261211` 和 Draft PR #1629：
- PR：`https://github.com/jake1012wj/onevue-webflux/pull/1629`
- Base SHA：`50cd2abaaefb02cdedcd54cd042fb6b104fce0ba`
- Head SHA：`2b0f67c1a3da3fe33ae9c9e15817c79f2d6e318d`
- ahead=2 / behind=0；2 个 Java 文件，12 行 Javadoc additions。
- 补齐接口和实现的动态排序 `listPostsPage`、动态排序 `listRolesPage`、`deletePermissions` 调用位置。
- Run #9824：`48708045539`，queued；PR Head NOT_VERIFIED，Local Runner NOT_RUN。
- PR comments/reviews/review threads 均为 0。Draft 保持，不合并。

### Ops CI #1551 的证据状态
- Ops main：`3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb`。
- Run #1551：`48595849642`，completed / failure。
- 四个失败 Job：Compile Python sources `149390934106`；Bash deployment script regression `149390934805`；Validate JSON schemas `149390934816`；Python unit tests `149390934950`。
- Jobs API 没有 logs_url；逐项下载日志返回 BlobNotFound；Run artifacts 为空。
- 工作流定义和 23 个相关脚本/测试/文档路径存在，不能据此推断语法或单元测试通过。
- 根因 NOT_VERIFIED；不盲目 rerun，不声称已修复。
- DSH 本机扫描、Local Runner 均 NOT_RUN；需从 Mac 本地补取 exact SHA 的执行日志和 queue/profile 证据。

### 本轮验收边界
- 后端 PR #1629 仅 Javadoc；没有本地 Maven/编译/测试执行。
- GLOBAL 菜单事务缺陷仅完成源码审查和方案补充，生产代码未改。
- 所有未执行或缺日志项维持 NOT_RUN / NOT_VERIFIED，不标 PASS。


## 44. 菜单按钮权限码变更/类型变更的旧权限目录残留（2026-12-11）

### 最新 main 源码证据
基于后端 main `50cd2abaaefb02cdedcd54cd042fb6b104fce0ba`：
- `MenuController.save` 调用 `onevueMenuService.save(...)`，随后只执行 `syncPermission(saved, tenantId)`。
- `syncPermission` 仅在保存后的菜单仍为 `type == 3` 且 permission 非空时，对新 permission code 执行当前租户目录 UPDATE/INSERT。
- `OnevueMenuServiceImpl.update` 会复制请求中的新 permission 字段，也会在输入 type 非空时更新 type；它没有返回旧菜单的 type/permission 变更快照给 Controller。
- 因此，原按钮节点从权限码 A 改为 B，或按钮节点 type=3 改为非按钮类型时，Controller 只同步 B（或直接跳过），不会清理 A。旧权限目录记录可能成为孤儿。
- 该缺陷与第 40/42 节的 GLOBAL 删除摘要查询和事务边界问题相关，但属于独立触发路径：菜单更新，而非删除。

### 影响与边界
- 当前证据支持“权限目录资源残留/授权配置噪声”，不支持直接认定为权限提升或认证绕过。
- 若旧权限码仍被角色授予，残留目录是否继续可被授权、是否影响有效权限计算，需沿权限查询和数据模型进一步确认；在确认前不夸大影响。
- GLOBAL 菜单同步到 tenant-scoped `onevue_permission` 的复制/归属语义仍需单独明确，不能通过简单 DELETE 清理全局权限码。

### 评审方案（未批准实施）
1. 在菜单更新的同一事务边界内保留 old/new `type`、`permission`、`scopeType`、`tenantId` 快照。
2. 新权限目录同步与旧权限码孤儿检查/清理应作为同一一致性单元；或写入事务 Outbox 并定义可靠重试。
3. 旧权限码仅在当前租户没有其他有效按钮引用时清理；GLOBAL/TENANT 作用域及平台管理员上下文必须明确。
4. 并发菜单更新/新增引用必须受同一菜单树锁或等价数据库锁保护，避免 TOCTOU。
5. 若旧权限码仍关联角色授权，先定义授权关联的删除/保留规则，不得静默级联删除角色授权。

### 新增验收用例
10. 按钮权限码 A 改为 B：B 目录正确同步；A 有其他菜单引用则保留，无引用才按规则清理。
11. 按钮 type=3 改为目录/菜单类型：旧权限码无引用时清理，有引用时保留。
12. 非按钮节点更新普通字段：不误删任何权限目录。
13. GLOBAL 按钮更新权限码：不跨租户误删或创建错误租户归属的权限目录。
14. 并发新增另一个引用 A 的按钮与当前菜单 A→B 更新：不得误删 A。
15. 旧权限码仍有关联角色授权时，验证既定授权清理/保留策略。

### 当前状态
- 通过源码静态审查确认存在潜在孤儿目录路径；影响等级和关联授权语义待进一步验证。
- 生产代码未修改；未执行测试；状态 NOT_VERIFIED。

## 45. 角色服务保存/删除调用链文档补齐（2026-12-11）

基于后端 main `50cd2abaaefb02cdedcd54cd042fb6b104fce0ba`，核对 `AdminController`、`AdminService`、`AdminServiceImpl`、`RoleService`、`RoleServiceImpl` 的实际调用路径。本轮在后端 PR #1629 同一 fresh-main 分支补充 Javadoc：
- `AdminController.saveRole`（POST `/system/role/save`）→ `AdminService.saveRole` → `AdminServiceImpl.saveRole` → `RoleService.save` → `RoleServiceImpl.save`。
- `AdminController.deleteRole`（DELETE `/system/role/{id}`）→ `AdminService.deleteRole` → `AdminServiceImpl.deleteRole` → `RoleService.delete` → `RoleServiceImpl.delete`。
- 接口声明和实现类均明确标记各自上游调用位置；仅增加 Javadoc，不改角色保存、删除、租户作用域、事务和授权行为。
- 后端 PR #1629 最新 Head：`b80bc6423f49b784113258669cb8b44fbf4a0004`；Base `50cd2abaaefb02cdedcd54cd042fb6b104fce0ba`；ahead=6 / behind=0；4 个 Java 文件。
- 最新 Head 对应 PR Run `48709203500`，status=pending；Local Runner `NOT_RUN`。未执行编译或测试，不标 PASS。


## 46. 角色保存/删除底层接口调用注释复核（2026-12-11）

对后端 main `50cd2abaaefb02cdedcd54cd042fb6b104fce0ba` 再次逐方法核对后，发现上一轮只在 `AdminService` / `AdminServiceImpl` 增加调用说明还不够：`RoleService.save/delete` 接口和 `RoleServiceImpl.save/delete` 实现仍缺少各自的上游调用位置。本轮已在后端 PR #1629 同一分支补齐：
- `RoleService.save`：`AdminServiceImpl.saveRole -> RoleService.save`。
- `RoleService.delete`：`AdminServiceImpl.deleteRole -> RoleService.delete`。
- `RoleServiceImpl.save`：完整标记 `AdminServiceImpl.saveRole -> RoleService.save -> RoleServiceImpl.save`。
- `RoleServiceImpl.delete`：完整标记 `AdminServiceImpl.deleteRole -> RoleService.delete -> RoleServiceImpl.delete`。
- 最新后端 PR #1629 Head：`e06fe1723d3b5f9020a73c00a7d604fd54c5cca6`，Base 仍为 `50cd2abaaefb02cdedcd54cd042fb6b104fce0ba`，ahead=8 / behind=0，涉及 4 个 Java 文件。
- 对应 Run `48709745983` 为 pending，Jobs API 暂无结果；Local Runner NOT_RUN。未执行编译/测试，不标 PASS。


## 47. 后端 PR #1629 第二轮角色持久化接口调用注释补齐（2026-12-11）

本轮对后端 main 再做逐方法 Javadoc 扫描，发现 `RoleService.save/delete` 与 `RoleServiceImpl.save/delete` 在上一批提交后仍未包含调用位置；已在同一个 fresh-main PR #1629 中补齐接口和实现类的四处注释。此项仅补充文档，不触碰角色事务、GLOBAL/TENANT 判定、授权差异写入或 Outbox。
- 最新后端 Head：`e06fe1723d3b5f9020a73c00a7d604fd54c5cca6`；Base：`50cd2abaaefb02cdedcd54cd042fb6b104fce0ba`；ahead=8 / behind=0。
- PR Run：`48709745983` pending；Jobs API 暂无任务记录；Local Runner NOT_RUN。
- PR #1629 当前仍为 Open / Draft；无评论、无 review、无 inline thread。
- Code History PR #46 本轮同步追加本节；该 PR 从最新 main 建立，当前 ahead=2 / behind=0。


## 48. 后端角色调用链文档 PR 关闭隔离与最新基线重建（2026-12-11）

本轮重新检查发现旧后端 PR #1629 已关闭且未合并，后端 main 已推进到 `71db10845ae50e96338ef5b3fc3d52051927a254`。未重开旧 PR，也未将旧 PR 的 pending CI 结果继承为新 PR 结论。
- 从上述最新 main 新建分支 `docs/role-callers-fresh-main-20261211`，重新应用角色保存/删除调用位置 Javadoc。
- 新建后端 PR #1630：`https://github.com/jake1012wj/onevue-webflux/pull/1630`。
- Base：`71db10845ae50e96338ef5b3fc3d52051927a254`；Head：`8567b0e40a9de4d8d828a349944158d2a1c3a3d5`；创建时基于最新 main。
- 涉及 `AdminServiceImpl.java`、`RoleService.java`、`RoleServiceImpl.java` 三个文件，均为 Javadoc；无业务逻辑改动。
- 新 PR 的 CI 尚待首次读取；Local Runner NOT_RUN。必须以 PR #1630 自身 SHA 和实际任务结果验收。

## 49. 后端 PR #1630 编译失败根因、源码恢复与干净 PR #1631（2026-12-11）

对 PR #1630 的真实 PostgreSQL Integration job 日志 `149731790423` 做了逐段检查，发现前一轮文档编辑的插入位置计算错误，把 Javadoc 片段写进三个 Java 文件的 package 声明中，导致源文件首行被截断，中文文档落在注释外。这是本轮编辑造成的真实回归，必须明确记录，不能归因于 CI 环境：
- 编译器明确报错：`RoleService.java:[1,25] ';' expected`，随后报中文冒号/句号非法字符；`RoleServiceImpl.java:[1,25] ';' expected`。Maven 在 `onevue-common-database` 的 compile 阶段失败，`onevue-framework` 和 `onevue-system` 被跳过。
- 同一 job 的 PostgreSQL suite 汇总为 `tests=0 failures=0 errors=0 skipped=0`，因此集成测试并未实际执行，不能计为 PASS。
- 日志另显示报告 Artifact 上传因 GitHub Actions storage quota hit 失败；这是证据留存问题，不是 Maven 编译失败根因。
- 已在旧分支恢复三个文件为最新 main 源码并修复，但旧 PR #1630 已关闭且未合并。为避免把错误提交历史带入当前验收，未重开旧 PR。
- 从后端 main `71db10845ae50e96338ef5b3fc3d52051927a254` 新建干净分支 `docs/role-callers-clean-20261211`，仅以精确字符串替换方式补充 Javadoc，验证三份文件首行均为正确 package 声明。
- 新建 PR #1631：`https://github.com/jake1012wj/onevue-webflux/pull/1631`。Base `71db10845ae50e96338ef5b3fc3d52051927a254`，Head `9fa03f2cf8a065eb3e001a233b93c1e391d5b4c2`，ahead=3 / behind=0，变更 3 个 Java 文件；仅 Javadoc。
- 新 PR Run `48711029901` queued。必须以此 PR 的 run/job 实际结果验收；旧 #1630 的失败不会转移为新 PR 的验收结论，也不能被忽略。
- 本地 Runner 未执行；本轮没有本地 Maven 编译/测试。PR #1631 当前 Open / Draft，尚无评论、review 或 inline thread。

## 50. 菜单权限目录清理/审计链路第二次源码核验（后端 main 71db108，2026-12-11）

直接核对 `onevue-system/.../controller/MenuController.java`、`onevue-common/.../OnevueMenuServiceImpl.java` 和 `OperationAuditLogger.java` 后，确认以下风险点仍需作为权限模块计划项，不应通过单点查询修复后直接宣称完成：
1. 删除 GLOBAL 菜单时，Controller 的摘要查询仍使用 `WHERE id=:id AND tenant_id=:tenantId AND is_deleted=0`。GLOBAL 行的 `tenant_id IS NULL`，因此摘要为空并落入 `MenuBrief(null,null)`；后续孤儿权限清理直接跳过。Service 层却是按 `findById` + `canAccess` + 平台管理员检查处理 GLOBAL/TENANT，Controller 与 Service 的作用域选择不一致。
2. `OnevueMenuServiceImpl.delete` 的事务只包裹菜单删除服务 publisher；Controller 在 `onevueMenuService.delete(...).then(removeOrphanPermission(...))` 后执行权限目录清理，清理并不天然处于该服务事务内。
3. `OperationAuditLogger.log` 对审计写入异常使用 `onErrorResume(error -> Mono.empty())`，其契约是失败不阻断业务。因此审计不是强一致事务的一部分，也不能作为删除成功的可靠审计保证；若要强一致，应评估事务内 Outbox / 可重试审计，而不是简单把 logger 放进事务链。
4. `MenuController.save` 保存菜单后只调用 `syncPermission(saved, tenantId)`。更新路径没有向 Controller 提供旧 type/permission 快照，旧按钮权限码 A 改成 B 或按钮转为非按钮时，旧目录记录可能残留；GLOBAL 菜单同步也以当前 tenantId 写入租户权限目录，必须先明确 GLOBAL/TENANT 兼容权限目录归属，不能直接删 GLOBAL code。
5. 当前菜单分页测试只覆盖 pageBounds 的边界/正常区间；没有看到覆盖上述 Controller 权限目录清理、GLOBAL/TENANT、审计失败与并发引用竞争的对应测试。

风险定位不等于已证明认证绕过或权限提升；目前是权限配置目录一致性、审计可靠性和跨作用域清理缺陷。生产逻辑未修改，未执行测试，状态 NOT_VERIFIED。

下一步完整方案应先明确目录归属/引用语义，再将菜单树锁、旧新权限快照、引用检查和目录变更放进同一个一致性边界；审计若需可靠留存则用事务 Outbox。验收覆盖 GLOBAL/TENANT 删除、共享引用保留、A→B、按钮→非按钮、跨租户同码、非平台管理员拒绝、并发新增引用、清理失败回滚/重试和审计失败。未经完整影响分析与用户确认，不改核心菜单/授权业务。


## 51. 角色授权快照调用位置补齐与权限接口存量扫描（2026-12-11）

对后端 main `71db10845ae50e96338ef5b3fc3d52051927a254` 的 `AdminService` 接口做了方法级调用位置扫描。扫描出 17 个缺少 `调用位置` 的方法，其中多数为用户分页、行政区划、国际化等非本轮权限主线；没有一次性批量猜测 Controller 路由。
- 权限主线中确认 `AdminService.getRoleMenuSnapshot` 缺少调用位置。经源码追踪，其真实链路为 `AuthorizationResourceCatalogController.roleResourceTree`（GET `/system/authorization/resource-tree/{roleId}`） -> `AuthorizationResourceTreeService.load` -> `AdminService.getRoleMenuSnapshot` -> `AdminServiceImpl.getRoleMenuSnapshot` -> `RoleService.findRoleMenuSnapshot`。
- 新建后端 PR #1632：`https://github.com/jake1012wj/onevue-webflux/pull/1632`，分支 `docs/authz-snapshot-callers-20261211`；Base `71db10845ae50e96338ef5b3fc3d52051927a254`，Head `fe8db0cf990692a9bab1a655b0178495cf91a112`，ahead=2 / behind=0，变更 `AdminService.java` 和 `AdminServiceImpl.java` 两个文件，仅 Javadoc。
- PR #1632 自身 Run `48711666016` queued；Local Runner NOT_RUN；未执行 Maven。与 PR #1631 独立并行，未修改 #1631 的 head。
- 扫描中还发现 17 个缺失方法，下一批按权限/认证影响优先级逐一核实真实调用方；用户分页、行政区划和国际化接口分批补齐，不能臆造调用位置或一次性大范围修改。

## 52. Ops 历史失败任务的证据恢复重跑（2026-12-11）

Ops main 仍为 `3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb`。历史 Run `48595849642` 的四个失败任务仍为 Python 编译、Bash 部署脚本回归、JSON Schema 和 Python 单元测试；原始 Job log endpoint 持续返回 BlobNotFound，Artifacts 没有可用报告。为取得新鲜、可诊断的失败/成功证据，本轮仅请求 GitHub 对该 Run 的 failed jobs 做重跑（API 返回 success=true），没有修改 Ops 源码，也没有把历史失败标记为已修复。
- 必须继续读取新 attempt 的 job 状态、日志与 artifact；若仍无日志，记录为 evidence retrieval failure，不推断源码根因。
- 该重跑是远端 CI 辅助证据，不替代用户 Mac 工作区的本地 DSH/Local Runner。Local Runner 仍 NOT_RUN。


## 53. 国际化 AdminService 调用位置补齐与 Ops 重跑结果（2026-12-11）

- 基于后端 main `71db10845ae50e96338ef5b3fc3d52051927a254`，继续清理 AdminService 存量接口调用位置。通过 `I18nController` 实际注解确认了 `/system/i18n/list`、`/list/page`、`/save`、`/{id}`、`/export`、`/import` 路由，并核对分页接口同时调用 count 与 page 方法。
- 新建后端 PR #1633：`https://github.com/jake1012wj/onevue-webflux/pull/1633`，Head `a2f0c22f0f89808d8575fe3fae8f62049d162bcd`，Base `71db10845ae50e96338ef5b3fc3d52051927a254`，ahead=2 / behind=0。仅 `AdminService.java` 和 `AdminServiceImpl.java` 的 Javadoc，覆盖 list/listPage/count/save/delete/export/import，未改国际化业务逻辑。
- PR #1633 创建后需独立检查自身 CI；本地编译/测试 NOT_RUN。
- Ops 历史 Run `48595849642` 的 failed jobs 重跑 API 返回 success=true，但最新 attempt=3 仍 completed/failure，四个 job 再次失败。新 Job IDs：`149736452679` Python compile、`149736452214` Bash regression、`149736452653` JSON Schema、`149736452578` Python unit tests。四个日志下载仍返回 BlobNotFound，job steps API 返回空数组。当前只能确认四个任务失败且日志证据无法获取，不能断言源码根因；Ops main 未修改。
- 本地 Runner 仍 NOT_RUN。下一步需要在可访问 Ops 工作区的本地 runner 直接运行 workflow 对应命令，生成完整日志；不能仅凭重复的无日志失败继续盲改。


## 54. 权限服务调用链补齐与四个后端 PR 并行验收状态（2026-12-11）

### PermissionService 调用链文档开发

基于后端 main `71db10845ae50e96338ef5b3fc3d52051927a254` 静态核对 `PermissionService`、`PermissionServiceImpl` 和 `AdminServiceImpl`：
- 确认 `list/listPage/count/save/delete/deleteBatch` 六个方法均由 `AdminServiceImpl` 调用，并对应 `AdminController.permissions`、`permissionPage`、`savePermission`、`deletePermission`、`deletePermissions` 路由。
- 新建后端 PR #1634：`https://github.com/jake1012wj/onevue-webflux/pull/1634`；分支 `docs/permission-service-callers-20261211`；Base `71db10845ae50e96338ef5b3fc3d52051927a254`；Head `004d4ed81b5c883a055a79c0aa6ed55bab83270d`；ahead=1 / behind=0。
- 仅修改 `PermissionService.java` 的 Javadoc，补充上述六个方法的 Controller → AdminService → AdminServiceImpl → PermissionService 调用位置；无业务逻辑修改。
- 文件复核：package 声明完整；6 个方法存在对应调用位置注释；PR comments/reviews/threads 均为空。
- `getPermissionsByUserId` 的生产调用方本轮尚未从可访问源码中完整追溯，明确保留为待核验项，没有猜测调用路径，也没有将该方法标记完成。
- PR #1634 Run `48712959444` 当前 queued；Local Runner NOT_RUN；尚未执行 Maven 编译/测试。

### 后端四个文档 PR 的 CI 状态快照

- PR #1631 Head `9fa03f2cf8a065eb3e001a233b93c1e391d5b4c2`，Run `48711029901`；Job API 当前三个任务仍 queued。
- PR #1632 Head `fe8db0cf990692a9bab1a655b0178495cf91a112`，Run `48711666016`；Run 元数据仍返回 queued，但 PostgreSQL Integration job 已实际执行到第 40 步，前 39 个步骤均 success，第 40 步 AI Dev task/workspace lifecycle PostgreSQL IT in_progress。步骤 38 acceptance receipt、步骤 39 MCP/Plugin/Vector registry 均 success。Run 与 Job 状态接口存在时间/状态不同步，按 Job steps 记录实际阶段；整个任务仍未完成，不能记 PASS。
- PR #1633 Head `a2f0c22f0f89808d8575fe3fae8f62049d162bcd`，Run `48712163409`；三个任务仍 queued。
- PR #1634 Head `004d4ed81b5c883a055a79c0aa6ed55bab83270d`，Run `48712959444`；三个任务仍 queued。
- 四个 PR 均 Open / Draft；截至本次检查，PR #1631–#1634 均无新增评论、Review 或 inline review thread。所有 PR 的 Local Runner 均 NOT_RUN。

### Ops 验收证据状态

- Ops main 仍为 `3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb`。
- Run `48595849642` attempt 3 的四个 Job 仍 completed/failure：Python compile `149736452679`、Bash regression `149736452214`、JSON Schema `149736452653`、Python unit tests `149736452578`。
- Job steps/logs 不可用，日志下载返回 BlobNotFound，Artifacts 列表为空。根因 NOT_VERIFIED；未修改 Ops 源码，不盲目重复重跑。
- Local Runner/DSH 本机扫描 NOT_RUN。

### 下一步

1. 继续监控 PR #1632 PostgreSQL 任务后续步骤，尤其 AI Dev task/workspace、patch approval/grant、Provider migration、Redis、file staging、Worker Outbox 和 XML gate；若失败，按精确步骤和日志定位，不把前置步骤 success 扩大成全套 PASS。
2. 检查 PR #1631/#1633/#1634 自身编译、单测、PostgreSQL 和安全 smoke 结果，任何新 Head 均需重新验收。
3. 继续追溯 `PermissionService.getPermissionsByUserId` 以及 `UserService` 的实际调用方；逐方法核验 Controller/API 路由和服务调用，避免仅按命名推断。
4. Ops 必须先恢复原始日志或由本地 Runner 复现，才进入针对性修复。
5. GLOBAL/TENANT 菜单权限目录和审计事务仍处于方案评审阶段；未经完整影响分析与用户确认，不修改核心授权业务。


## 55. PR #1632 PostgreSQL 集成套件完整结果与证据留存问题（2026-12-11）

重新下载并解析 PR #1632 的 PostgreSQL job 原始日志，补齐此前只看 steps 无法确认的测试总数：
- PR #1632 head SHA：fe8db0cf990692a9bab1a655b0178495cf91a112；Run 48711666016，event pull_request。
- Job 149736213816（PostgreSQL integration tests）最终 completed/success。
- Job 日志检出的 PR merge commit：945fcc6674d794ff17bb65b72eafeba86c6365b5，即 PR head 合入后针对 base 71db10845ae50e96338ef5b3fc3d52051927a254 的测试合并引用。
- 日志确认 suite coverage：Java 测试类 519、PostgreSQL 测试类 33、CI 显式声明 60、SUITE_COVERAGE=COMPLETE。
- PostgreSQL Maven 测试汇总：TOTAL: tests=578 failures=0 errors=0 skipped=1。AI Dev 专项汇总：AI_DEV_TOTAL: tests=123 failures=0 errors=0 skipped=1。Flyway empty/upgrade IT 成功；RBAC、权限仓储锁、Outbox、Redis、AI Dev、Provider migration、File staging 等列出的集成套件均无 failures/errors。
- 因此只将 PostgreSQL Integration job 标记为 PASS；保留 1 个 skipped。日志显示诊断 Artifact 上传因 GitHub Actions storage quota hit 失败，但该上传步骤不改变 PostgreSQL Job 的 completed/success 结论；Artifacts API 当前为空，证据留存仍有缺口。
- 同一 Run 的 Unit tests job 149736214206 仍 in_progress，Run unit tests 步骤正在执行；Alert adapter security smoke job 149736214300 仍 queued。Run 元数据接口仍回 queued，按更细粒度的 Job 状态记录实际进展。PR #1632 整体仍不能标记 PASS。
- Local Runner 仍 NOT_RUN；该结果来自 GitHub Actions Mac runner，不应误写成本地 DSH 独立验收。


## 56. PR #1632 单元测试完成结果（2026-12-11）

继续读取 PR #1632 Run 48711666016 的 Unit tests Job 原始日志：
- Job 149736214206 最终 completed/success。
- 日志测试汇总：TOTAL tests=2546 failures=0 errors=0 skipped=5。
- 包含认证过滤器、会话撤销、权限菜单资源、授权资源目录 Controller、用户分页快照、AdminService 权限撤权、密码重置/本人改密事务测试、菜单分页、数据策略和迁移回归等测试组，日志列出的失败数/错误数均为 0。
- 因此 PR #1632 当前已完成的两个主要 Job 可分别记录为 PostgreSQL Integration PASS（578 tests，0 failures，0 errors，1 skipped）和 Unit tests PASS（2546 tests，0 failures，0 errors，5 skipped）。
- Alert adapter security smoke Job 149736214300 在最新复核时仍 queued。PR #1632 整体状态仍 PENDING，不得将两个已完成 Job 扩大成整个 workflow PASS。
- PostgreSQL Job 的 Artifact 上传因 GitHub Actions storage quota hit 失败；Unit tests 日志可通过 Job log endpoint 读取。Artifacts API 对该 Run 返回空列表。
- Local Runner/DSH 本机验收仍 NOT_RUN。


## 57. 后续轮次 CI 与 Ops 状态复核（2026-12-11）

本轮再次对后端 main、四个 PR 的 Jobs、评论/Review/inline threads、Ops Run 和 Code History PR 进行复核：
- 后端 main 仍为 71db10845ae50e96338ef5b3fc3d52051927a254。
- PR #1631：Run 48711029901，Alert adapter security smoke、PostgreSQL integration、Unit tests 三项均 queued。
- PR #1632：PostgreSQL integration Job 149736213816 completed/success；Unit tests Job 149736214206 completed/success；Alert adapter security smoke Job 149736214300 仍 queued。三个 Job 状态按独立 Job 记录，PR 整体仍 pending。
- PR #1633：Run 48712163409，三个 Job 均 queued。
- PR #1634：Run 48712959444，三个 Job 均 queued。
- PR #1631–#1634 的 issue comments、reviews、inline review threads 均为 0；未发现新验收评论或 Review 阻塞。
- 尝试获取 PR #1632 Alert adapter security smoke Job 日志返回 BlobNotFound；该 Job 仍 queued，未执行结果不可推断为失败或通过。
- PermissionService.getPermissionsByUserId 生产调用方：本轮对接口、实现及 GitHub 搜索再次核验，仍未找到可验证调用位置。保留 NOT_VERIFIED，不补猜测注释。
- Ops main 仍为 3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb。Run 48595849642 四个 Job 继续 completed/failure：149736452214 Bash deployment script regression、149736452578 Python unit tests、149736452653 JSON Schema、149736452679 Python compile。Jobs API 的 logs_url 与 steps 均为空，前次下载返回 BlobNotFound；根因 NOT_VERIFIED。未改 Ops 源码，未盲目重跑。
- Code History PR #47 仍 Open/Draft；本节在其既有分支继续追加。PR #47 尚未合并。
- Local Runner/DSH 与本地 Maven 执行仍 NOT_RUN。


## 58. UserService Javadoc 错位修复与调用链补齐（2026-12-11）

基于后端 main 71db10845ae50e96338ef5b3fc3d52051927a254 复核 UserService/UserServiceImpl：
- 发现 UserServiceImpl 中“按租户和邮箱查询用户”Javadoc 紧邻 getByPhone 方法声明，导致注释挂错方法；getByEmail(String, Long) 实际没有对应 Javadoc。
- 新建后端 PR #1635：https://github.com/jake1012wj/onevue-webflux/pull/1635；分支 docs/user-service-callers-and-javadocs-20261211；Base 71db10845ae50e96338ef5b3fc3d52051927a254；Head 8c834ce298204ff4213d80978f68f1794a45be2c；ahead=2 / behind=0；修改 UserService.java 与 UserServiceImpl.java 两个文件，仅 Javadoc。
- 修正 getByPhone 的手机号参数、租户参数和多结果错误语义；为 getByEmail(String, Long) 补回邮箱查询 Javadoc。
- UserService.createUser 与 UserServiceImpl.createUser 均补充已核实调用链：UserController.createUser（POST /system/user/save） -> AdminService.createUser -> AdminServiceImpl.createUser -> UserService.createUser。
- 文件复核：两个 package 声明完整；错误的邮箱 Javadoc 不再位于 getByPhone 前；邮箱/手机号注释各自匹配方法；两处 createUser 均有调用位置。Compare main ahead=2 / behind=0。
- PR #1635 Run 48713745614 queued；comments/reviews/inline threads 均为 0；Local Runner NOT_RUN，CI 尚未开始执行。
- 其他 UserService 方法的调用方尚未完整追溯，不能把 createUser 的调用链补齐扩大为整个 UserService 完成。
- PR #1632 复核：PostgreSQL Job 149736213816 与 Unit Job 149736214206 均 completed/success；Alert adapter security smoke Job 149736214300 仍 queued。PR 整体仍 pending。


## 59. PR #1631–#1635 验收复核、Ops 日志不可恢复与 UserService 后续文档债务（2026-12-11）

### 后端验收复核

- 后端 main 当前仍为 `71db10845ae50e96338ef5b3fc3d52051927a254`。
- PR #1631 Run `48711029901`：PostgreSQL integration、Unit tests、Alert adapter security smoke 三项仍 queued。
- PR #1632 Run `48711666016`：PostgreSQL Job `149736213816` completed/success（578 tests，0 failures，0 errors，1 skipped）；Unit Job `149736214206` completed/success（2546 tests，0 failures，0 errors，5 skipped）；Alert adapter security smoke `149736214300` 仍 queued。PR 整体仍 PENDING。
- PR #1633 Run `48712163409`：三项验收 Job 均 queued。
- PR #1634 Run `48712959444`：三项验收 Job 均 queued。
- PR #1635 Run `48713745614`：PostgreSQL integration `149743108007`、Unit tests `149743108344`、Alert adapter security smoke `149743108359` 均 queued。
- PR #1631–#1635 当前均无 issue comments、reviews 或 inline review threads。PR #1635 diff 已复核：仅 UserService 与 UserServiceImpl Javadoc，package 声明完整，邮箱/手机号 Javadoc 已对齐，createUser 调用链文档已补。
- Local Runner / DSH / 本地 Maven 对这些 PR 均 NOT_RUN；queued 不能标 PASS。

### 新发现的 UserService 文档债务

对后端 main 的 UserService.java 与 UserServiceImpl.java 完整源码进行静态检查，发现除 #1635 已处理的 createUser、getByPhone、getByEmail(String, Long) 外，仍有多处存量方法的调用位置未明确：`getAllUsers`、无租户条件的弃用 `getByEmail(String)`、`findByUsername`、`checkPassword`、`findById`、`touchLastLogin`、`bumpAuthVersion`、`findAuthVersion`。部分实现类 Javadoc 也存在作者标签缩进/方法文档缺失问题。
- 已尝试通过当前 GitHub 代码搜索检索调用方，但对 `userService.<method>` 及方法名查询均未返回可用结果。
- 不按命名推断调用链，不伪造 Controller 路由。下一批需要从认证过滤器、登录/注册、用户管理、MFA/认证版本 Outbox 的实际调用源逐一跟踪；确认后再补接口与实现注释。
- 此轮未修改上述未核实方法，保留为 NOT_VERIFIED。

### Ops 失败日志取证复核

- Ops main 仍为 `3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb`。
- Run `48595849642` 的 Bash deployment script regression `149736452214`、Python unit tests `149736452578`、JSON Schema `149736452653`、Python compile `149736452679` 均 completed/failure。
- 本轮再次直接下载四个 Job logs，四项均返回 Azure `BlobNotFound`；Job steps 与 logs_url 仍不可用，Artifacts 无可用证据。只能确认失败状态，根因继续 NOT_VERIFIED。
- 未盲目修改 Ops 源码或再次重复重跑；必须在本地工作区 runner 可执行环境中复现并保留完整日志。Local Runner NOT_RUN。

### Code History 状态变化

- 前一轮记录用 PR #47 已于本轮期间合并；merge commit `0b6c12148d32dc70b7845a3cb6b16e5cadac3e10`，Code History main 已推进到该 SHA。
- 本节从该最新 main 新建独立分支 `docs/acceptance-status-pr1635-20261211`，不得向已合并分支追加提交。


## 60. UserService 调用链全量复核、PR #1635 扩展与 PR #1633 安全 Smoke 结果（2026-12-11）

### UserService 调用位置追踪

本轮使用后端 main 的递归 Git tree 获取完整 Java 源文件路径，并沿真实 Controller/Service 源码逐一跟踪，不再仅依赖此前无结果的代码搜索：
- `createUser`：`UserController.createUser`（POST `/system/user/save`） -> `AdminService.createUser` -> `AdminServiceImpl.createUser` -> `UserService.createUser`。
- `getByEmail(String, Long))：`UserController.getByEmail`（GET `/system/user/email/{email}`） -> `UserService.getByEmail`。
- `getByPhone(String, Long))：`SmsLoginController.login`（POST `/auth/sms/login`） -> `UserService.getByPhone` -> `AuthService.authenticateExternal`。
- `findByUsername`：`AuthController.login`（POST `/auth/login`）与 `MobileLoginController.login`（POST `/auth/mobile/login`）经 `AuthService.authenticate` -> `AuthServiceImpl.authenticate`；兼容入口 `LoginController.login`（POST `/system/login`）及 `PasswordlessLoginController.login`（POST `/internal/auth/passwordless`）也直接调用。
- `checkPassword`：标准 Auth/Mobile 登录经 `AuthServiceImpl.authenticate`；兼容 `LoginController.login` 直接调用。
- `touchLastLogin`：标准 Auth/Mobile 登录经 `AuthServiceImpl.authenticate`。
- `findById`：`UserController.detail`（GET `/system/user/info`）；以及由 SMS 登录、移动端 refresh（POST `/auth/mobile/refresh`）和无密码登录触发的 `AuthServiceImpl.authenticateExternal`。
- `findAuthVersion`：`AuthServiceImpl.authenticateExternal`，入口为 SMS 登录、移动端 refresh 和无密码登录。
- `getAllUsers`、弃用的无租户 `getByEmail(String)`、`bumpAuthVersion`：当前 main 基线的静态调用点检索未发现直接生产调用方。文档明确标注“未发现直接调用点/待确认”，不虚构调用路由；特别是 `bumpAuthVersion` 不应凭命名假设它已被 MFA reset 流程调用。

### PR #1635 文档扩展

- 更新 PR #1635：https://github.com/jake1012wj/onevue-webflux/pull/1635，仍为 Draft/Open，Base `71db10845ae50e96338ef5b3fc3d52051927a254`，最新 Head `8461f9dfeb0172eab8490680ceffd0200f1559ff`，Ahead 5 / Behind 0。
- 仍仅修改 `UserService.java` 与 `UserServiceImpl.java` 的 Javadoc；没有业务代码、SQL、认证版本或密码逻辑改动。
- 两文件 package 声明均完整；接口与实现分别包含 11 处调用位置说明；方法参数/返回说明已补齐，修复了实现类密码校验 Javadoc 的作者标签错位。
- 真实调用链已标注到用户、认证、移动端、短信及无密码登录 Controller；对未发现调用方的三个方法保留明确待确认标记。
- 更新后最新 CI Run `48714893177` 当前 pending，Job 尚未出现；前一版 Head 的 Run `48714728281` 不作为最新 Head 的验收证据。Local Runner/Maven NOT_RUN。

### PR #1633 安全 Smoke 实际结果

- PR #1633 Head `a2f0c22f0f89808d8575fe3fae8f62049d162bcd`，Run `48712163409`。
- Alert adapter security smoke Job `149737884126` completed/success；日志解析出 20 个 `[PASS]`、0 个 `[FAIL]`。覆盖无令牌/错误令牌拒绝、钉钉/飞书/Jira 转发、非法 JSON、请求体上限、未知路径、速率限制、日志脱敏、非 HTTPS 目标拒绝、缺少令牌启动失败、渲染文件/目录权限及 SMTP TLS 防护等检查。
- Job 最终为 success；诊断 Artifact 上传在结束阶段因 GitHub Actions storage quota hit 失败。这是证据 Artifact 留存问题，不改变 Job 的 completed/success 结论；日志本身可读。
- PR #1633 的 Unit tests Job `149737884478` 与 PostgreSQL Integration Job `149737884532` 仍 queued，故 PR 整体仍 PENDING。

### 当前验收状态补充

- PR #1631：三个 Job queued。
- PR #1632：PostgreSQL 与 Unit tests 两项 completed/success；Alert adapter security smoke queued。
- PR #1633：Security Smoke completed/success（20 PASS / 0 FAIL）；Unit 与 PostgreSQL queued。
- PR #1634：三个 Job queued。
- PR #1635：最新 Head `8461f9dfeb0172eab8490680ceffd0200f1559ff` 的 Run `48714893177` pending，Jobs 尚未生成。
- 本轮没有执行本地 Maven、DSH 或 Local Runner；远端 Job 不等于本地验收。


## 61. UserService 联邦认证调用方补充核验（2026-12-11）

继续按完整 Java tree 检查认证 Controller，发现此前调用链还遗漏联邦登录入口，已在后端 PR #1635 补齐：
- `findByUsername` 除 Auth/Mobile 登录、兼容 LoginController、Passwordless 外，还由 `CasLoginController.callback`（GET `/auth/cas/callback`）和 `SsoLoginController.login`（POST `/auth/sso/login`）直接调用。
- `AuthServiceImpl.authenticateExternal` 除 SMS、Mobile refresh、Passwordless 外，还由 CAS callback、SSO login、`AlipayOAuthController.callback`（GET `/auth/oauth2/alipay/callback`）和 `QqOAuthController.callback`（GET `/auth/oauth2/qq/callback`）触发。
- `UserService.findById` 还被 `OAuth2Controller.token`（POST `/auth/oauth2/token`）直接调用。
- 对应 `findAuthVersion` 通过 `AuthServiceImpl.authenticateExternal` 同样覆盖 CAS、SSO、支付宝和 QQ 回调入口。
- 上述 Controller 路由和方法调用均由后端 main 源码直接核对。未发现的 `getAllUsers`、弃用无租户 `getByEmail(String)`、`bumpAuthVersion` 仍仅标记静态检索未发现直接生产调用点，不伪造调用路径。
- PR #1635 最新 Head 更新为 `f78ad654d2881c0d95caeacd72a68dd266d31dd4`，Base 仍为 `71db10845ae50e96338ef5b3fc3d52051927a254`，Ahead 7 / Behind 0；仅两个 UserService Java 文件的 Javadoc。接口和实现各 11 个调用位置说明，package 声明完整，联邦认证调用链已补充。
- 最新 Head 对应 Run `48715167551` 当前 pending，尚无 Job 结果；前序 Head 的 CI 不作为最新 SHA 验收证据。PR 仍 Draft/Open，无 comments/reviews/inline threads。Local Runner/Maven NOT_RUN。


## 62. 后端主线推进到 beaf7、旧 PR 关闭/合并状态校准与新基线 PR（2026-12-11）

### Main 基线变化与 PR 状态校准

- 后端 main 当前为 `beaf7c0d4b742d56525e41f37392d1c8244910c0`，相较旧基线 `71db10845ae50e96338ef5b3fc3d52051927a254` 前进 22 个提交。
- PR #1631、#1632、#1634 的 GitHub 元数据均显示 merged=true；已进入 main。
- PR #1633 与 #1635 的元数据均为 Closed / Unmerged。不能将它们说成 PR 合并。main 当前实际文件中已存在这两个 PR 所涉及的 I18n AdminService 调用位置文档，以及 UserService 的基础 Javadoc 修复；以 main 文件内容为准记录，不推断它们通过 PR 合并。
- PR #1635 分支后续追加的 CAS、SSO、Alipay、QQ 联邦调用链未进入 main，故在最新 main 上新建 PR #1638 继续补齐。
- 曾基于旧 main 建立 PR #1636；发现其 head 落后当前 main 22 个提交后，已关闭并标注由最新基线 PR #1637 替代。关闭不代表验收通过或合并。

### 新基线文档开发

- PR #1637：https://github.com/jake1012wj/onevue-webflux/pull/1637；Base `beaf7c0d4b742d56525e41f37392d1c8244910c0`；Head `1a1e4bbb799fb7bf31a74bf3b000632660c671cd`；Ahead 2 / Behind 0。仅修改 `AuthService.java` 与 `AuthServiceImpl.java` 的 Javadoc，补齐 authenticate / authenticateExternal 真实调用入口，旧 login 标记未发现直接生产调用点。Run `48715792369` queued。
- PR #1638：https://github.com/jake1012wj/onevue-webflux/pull/1638；Base `beaf7c0d4b742d56525e41f37392d1c8244910c0`；Head `96d0b91d8a5dd3718377c5e1f0af8257260f47f7`；Ahead 2 / Behind 0。仅修改 `UserService.java` 与 `UserServiceImpl.java` 的 Javadoc，补齐 CAS、SSO、Alipay、QQ 以及 OAuth2 token 的调用链；修正实现类私有密码编码方法的 Javadoc 参数注释。Run `48715911766` queued。
- 两个新 PR 均从当前 main 建立，package 声明完整，尚未有 CI job 结果；Local Runner/Maven NOT_RUN。

### 本轮可确认的验收结果

- PR #1631 Run `48711029901`：PostgreSQL Integration Job `149734083251` completed/success，`TOTAL: tests=578 failures=0 errors=0 skipped=1`，`AI_DEV_TOTAL: tests=123 failures=0 errors=0 skipped=1`。Unit tests 与 Alert smoke 仍 queued。PostgreSQL diagnostics Artifact 上传遇 storage quota，日志仍可读。
- PR #1632 Run `48711666016`：PostgreSQL `149736213816` completed/success（578 tests，0 failures，0 errors，1 skipped）；Unit `149736214206` completed/success（2546 tests，0 failures，0 errors，5 skipped）；Alert smoke `149736214300` queued。
- PR #1633 Run `48712163409`：Alert adapter security smoke Job `149737884126` completed/success，日志检出 20 PASS / 0 FAIL。覆盖 token 拒绝、DingTalk/Feishu/Jira 转发、JSON/请求体/路径/速率限制、日志脱敏、非 HTTPS 拒绝、启动令牌校验、文件权限与 SMTP TLS 防护。诊断 Artifact 上传因 storage quota 失败；Unit 与 PostgreSQL 仍 queued，PR 本身 Closed / Unmerged。
- PR #1634 Run `48712959444`：Unit Job `149740520268` completed/success，`TOTAL: tests=2546 failures=0 errors=0 skipped=5`；Alert smoke 与 PostgreSQL 仍 queued。
- PR #1635：PR Closed / Unmerged；main 已包含其基础 UserService Javadoc 修复，但其后续联邦调用位置补齐未合入 main，转由 PR #1638 承接。
- PR #1636：旧基线分支已关闭，替代 PR #1637。
- 上述 Job PASS 仅代表各自独立 Job；未完成 Job 不得推定通过，PR 整体不得据此笼统标记 PASS。

### Ops 与本地验收

- Ops main 仍为 `3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb`；历史 Run `48595849642` 四个失败 Job 的日志下载仍返回 BlobNotFound，根因 NOT_VERIFIED。
- 本轮没有本地 Maven、DSH 或 Local Runner 执行记录；均为 NOT_RUN。


## 63. PermissionService 调用链补齐、UserService 注释修正与验收增量（2026-12-11）

### 最新主线与开发 PR

- 后端 main 复查仍为 `beaf7c0d4b742d56525e41f37392d1c8244910c0`，Ops main 仍为 `3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb`。
- PR #1637：Head `1a1e4bbb799fb7bf31a74bf3b000632660c671cd`，Base `beaf7c0d4b742d56525e41f37392d1c8244910c0`，Ahead 2 / Behind 0；仍 open/draft/mergeable，三个 CI Job 均 queued。
- PR #1638：最新 Head `74c28c55ec75932025c85c4c31e49909377f9835`，Base `beaf7c0d4b742d56525e41f37392d1c8244910c0`，Ahead 3 / Behind 0；仍 open/draft/mergeable。补齐 UserService CAS/SSO/Alipay/QQ 调用位置，并修正 `UserServiceImpl.findByUsername` Javadoc 的 `@param usernamer` 拼写为 `@param username`。最新 Run `48716602940` 为 pending；此前 head 的 CI 结果不替代最新 SHA 验收。
- PR #1639：https://github.com/jake1012wj/onevue-webflux/pull/1639；Head `58fd6731a3c26fa1caf2736ff25507dc84b75134`，Base `beaf7c0d4b742d56525e41f37392d1c8244910c0`，Ahead 3 / Behind 0；open/draft/mergeable，评论/Review/Inline threads 均 0。只改三个文件的 Javadoc：
  - `PermissionService.getPermissionsByUserId` 补齐调用位置与参数返回说明。
  - `PermissionServiceImpl.getPermissionsByUserId` 补齐服务实现调用位置。
  - `PermissionRepositoty.getPermissionsByUserId` 补齐仓储调用位置。
- #1639 调用链已从 main 源码核对：`UserController.detail`（GET `/system/user/info`）直接调用；`AuthServiceImpl.authenticate` 被 AuthController（POST `/auth/login`）和 MobileLoginController（POST `/auth/mobile/login`）调用；`AuthServiceImpl.authenticateExternal` 覆盖 SMS、Mobile refresh、Passwordless、CAS、SSO、Alipay、QQ 入口；Repository 方法由 PermissionServiceImpl 调用。无 SQL、业务逻辑或权限判断变更。
- 三个 PR 的 package 声明完整，均无用户 Review/行内意见。Local Runner/Maven NOT_RUN。

### CI 验收增量

- PR #1637 Run `48715792369`：Unit、PostgreSQL、Alert Security 三个 Job 均 queued。
- PR #1638 最新 Run `48716602940`：workflow pending，尚未生成可读取 Job 结果。
- PR #1639 Run `48716694014`：PostgreSQL、Unit、Alert Security 三个 Job 均 queued。
- PR #1633 Run `48712163409`：
  - Alert adapter security smoke `149737884126` completed/success，20 PASS / 0 FAIL。
  - Unit `149737884478` completed/success，`TOTAL: tests=2546 failures=0 errors=0 skipped=5`。
  - PostgreSQL integration `149737884532` 已进入 in_progress；当前 Flyway、Ollama lifecycle 与数据库启动步骤已成功，Auth persistence/MFA concurrency IT 正在运行，其余 suites pending。不可提前记为完整通过。
- PR #1631、#1632、#1634 的已通过 Job 状态仍按第 62 节分别记录；未运行 Job 不得推定通过。
- Ops Run `48595849642` 的四个 Job 仍 completed/failure，logs_url 为空，下载继续 BlobNotFound，Artifacts 为空；失败根因 NOT_VERIFIED。未盲目重跑。

### 后续

- 追踪 #1633 PostgreSQL 剩余 RBAC、AuthVersion Outbox、Redis、AI Dev、AI Studio 等测试套件最终结果。
- 跟进 #1637/#1638/#1639 最新 SHA 对应的三项验收；避免把旧 SHA 结果复用。
- 继续扫描 PermissionService 其余未补调用说明的方法，并以源码追踪为准。


## 64. 认证调用链漏项复核：补齐 WeChat 与角色编码服务（2026-12-11）

### 新发现与修正

- 本轮把 onevue-auth 下全部 20 个 Controller 路径纳入静态审查，发现此前 AuthService / UserService / PermissionService 调用说明遗漏 WeChatOAuthController.callback（GET /auth/wechat/callback）。
- 已直接核对 WeChatOAuthController 类级 @RequestMapping("/auth/wechat")、@GetMapping("/callback") 和 authService.authenticateExternal(...) 调用；并非根据相邻接口推测。
- 已将 WeChat callback 同步补入 PR #1637（AuthService.java / AuthServiceImpl.java）、PR #1638（UserService.java / UserServiceImpl.java 中 findById / findAuthVersion 的外部认证入口）、PR #1639（PermissionService.java / PermissionServiceImpl.java 的权限加载调用说明）。
- PR #1638 另修正 UserServiceImpl.findByUsername 的 Javadoc 参数名拼写：@param usernamer → @param username。
- 复核发现 RoleService.findRoleCodesByUserId 原调用说明仅列出 UserController.detail，遗漏 AuthServiceImpl 的密码登录和外部认证调用；已新增 PR #1640，并同步给 RoleServiceImpl 与 RoleRepositoty.findRoleCodesByUserId 添加调用位置。
- #1640 调用链：UserController.detail（GET /system/user/info）；AuthServiceImpl.authenticate（AuthController /auth/login、MobileLoginController /auth/mobile/login）；AuthServiceImpl.authenticateExternal（SMS、Mobile refresh、Passwordless、WeChat、CAS、SSO、Alipay、QQ）。
- 本次仅修改 Javadoc，未修改认证、权限、SQL 或事务行为。

### 当前 PR 基线与验收

- 后端 main 仍为 beaf7c0d4b742d56525e41f37392d1c8244910c0。
- PR #1637：Head 61cbdcf5529a975c387e835e7ce9e81d34091c22，Ahead 4 / Behind 0；Run 48717184088 pending，Jobs 尚未生成。
- PR #1638：Head 344605c74701c99e23b47bee132211a399ace700，Ahead 5 / Behind 0；Run 48717195689 pending，Jobs 尚未生成。
- PR #1639：Head 1380e25e29548de71cea0cda0d4f1b72fd8fb570，Ahead 5 / Behind 0；Run 48717202457 pending，Jobs 尚未生成。
- PR #1640：https://github.com/jake1012wj/onevue-webflux/pull/1640；Head e616a4fb8965717dc717a346173f3a9055bb14bf，Ahead 3 / Behind 0；Run 48717294946，Unit / PostgreSQL / Alert Security 三项 queued。
- 四个 PR 均 open/draft/mergeable，评论、Reviews、Inline threads 均 0。均基于最新 main；Local Runner/Maven NOT_RUN。
- PR #1633 Run 48712163409：Unit Job 149737884478 已 completed/success，TOTAL: tests=2546 failures=0 errors=0 skipped=5；Alert Security Job 149737884126 为 20 PASS / 0 FAIL；PostgreSQL Job 149737884532 仍 in_progress，当前已通过 Flyway、Ollama lifecycle，Auth persistence/MFA suite 正在运行，剩余 suite 未完成。
- PR #1631/#1632/#1634 已完成 Job 证据按第 62 节保留；未完成 Job 仍不可推定 PASS。

### Ops Run #1551 四次前置失败证据

- Ops Run 48595849642 为 main push，Head 3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb，attempt 1–3 的四个 Job 都在约 2 秒内结束 failure，GitHub Jobs API 每个 Job 的 steps=[]，日志 BlobNotFound。
- 基于“所有 Job 在第一步之前同时失败”的证据，本轮只对该 Run 的失败 Job 执行一次 targeted rerun（attempt 4），不是盲目重复全量运行。
- Attempt 4 的四个 Job（Schema、Compile、Unit、Bash）仍在约 2–3 秒内结束 failure，steps=[]；日志/Artifact 仍无法取得。故可判定失败发生在 Job steps 启动前，但具体是 Runner 分配、GitHub Actions 服务或其他基础设施原因仍 NOT_VERIFIED；不能归咎于 Python/Bash/schema 源码，也不能把 Ops 代码改动作为未经复现的修复。
- 不再连续重跑。下一步优先恢复 Actions 日志/Runner 证据，或在用户本地按 Ops acceptance profile 执行对应命令；本会话未执行本地 Runner。


## 65. PR #1633 旧基线验收三项全部结束（2026-12-11）

- PR #1633 Run 48712163409 的三个独立 Job 现均 completed/success：
  - Alert adapter security smoke Job 149737884126：20 PASS / 0 FAIL。
  - Unit tests Job 149737884478：TOTAL tests=2546 failures=0 errors=0 skipped=5。
  - PostgreSQL integration Job 149737884532：TOTAL tests=578 failures=0 errors=0 skipped=1；AI_DEV_TOTAL tests=123 failures=0 errors=0 skipped=1。
- PostgreSQL Job 全部 52 个步骤成功，无失败步骤；日志未检出测试错误。Artifact 列表为空，但 Job 日志可读取，测试结果有直接日志证据。
- 限定：PR #1633 本身仍为 Closed / Unmerged，基线是旧 main 71db108...，所以这些结果只证明该旧 PR Head SHA 的三个独立 Job，不代表当前 main 或新 PR #1637–#1640 已验收通过。
- Ops Run #1551 attempt 4 仍失败，四个 Job steps=[]，不能从源代码层面定位失败；保持基础设施前置失败、根因 NOT_VERIFIED，不继续自动重跑。


## 66. PR #1637–#1641 主线变化、CI 排队与 Repository 注释清理（2026-12-11）

### 后端主线与 PR 状态

- 后端 main 当前 SHA：8056b0115a87d9b618ef50ff02bde83f237d2a0d；本轮检查时 Ops main 仍为 3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb。
- PR #1637 已由仓库所有者合并，merge commit f116532750cf6845e346e26de02aca5c8f57d06d；PR #1638 已合并，merge commit c9db9f4ec906435539299d881dda842585572c44；PR #1639 已合并，merge commit e246fe589afa83564d303a515bade8c24b627e77。
- PR #1640 已关闭但未合并（closed_at 2026-12-11T05:11:11Z）；不得把它计为主线已合入的 PR，也不自动重开。
- PR #1637/#1638/#1639 对应的 Actions runs 48717184088、48717195689、48718025553 在本轮仍为 pending；主线 push run 48718752048 也 pending。没有 Job 结果，不能据 PR 合并状态推断测试 PASS。
- PR #1640 的 run 48718632484 仍 pending，且 PR 已关闭未合并；不将该 run 视为验收证据。
- 后端 main 的上述 pending workflow 均未能提供可读取 Job 记录；Local Runner/Maven 未在本会话执行。

### 新发现的 Repository Javadoc 清理

- 审查 main 上 PermissionRepositoty.getPermissionsByUserId，发现旧的“查询用户权限码”Javadoc 与新增详细调用位置 Javadoc 连续重复；详细文档已在 @Query 注解前，但旧注释成为孤立重复块。
- 已新增 PR #1641：https://github.com/jake1012wj/onevue-webflux/pull/1641；Head 8582a50d61264beafcc33f8c1aaa6e1885657956，Base 8056b0115a87d9b618ef50ff02bde83f237d2a0d，Ahead 1 / Behind 0，单文件、仅删除 4 行重复 Javadoc。
- #1641 当前 Open/Draft/Mergeable，评论/Review/Inline threads 为 0；Run 48719049515 queued。方法签名、SQL、权限逻辑均未改变。
- RoleRepositoty.findRoleCodesByUserId 在当前 main 已有唯一详细 Javadoc，位于 @Query 前；#1640 虽关闭未合并，但不能仅据此认定其变更入主线，后续以 main 源码为准。

### Ops 验收故障

- Ops Run #1551（48595849642）attempt 4 仍为 failure；四个 Job 在步骤启动前结束，Jobs API steps=[]，日志 BlobNotFound，Artifacts 为空。根因仍 NOT_VERIFIED，不做连续重跑或未经复现的源码修复。

## 67. GLOBAL/TENANT 菜单权限目录一致性修复方案（待业务确认，不改核心代码）

### 已核实的当前风险

- `MenuController.save` 在保存后调用 `syncPermission(saved, tenantId)`；现有写入路径可能把 GLOBAL 菜单按钮权限同步进当前租户 `onevue_permission`，需要先定义 GLOBAL 权限目录归属规则。
- 更新菜单时未可靠保留旧的 `type/permission/scopeType/tenantId` 快照；A→B 或 BUTTON→非 BUTTON 可能留下旧权限目录记录。
- 删除 GLOBAL 菜单时，Controller 预查询使用 `tenant_id=:tenantId`，而 GLOBAL 菜单 `tenant_id IS NULL`，导致摘要为空，后续孤儿权限清理可能被跳过。
- `OnevueMenuServiceImpl.delete` 有事务边界，但 Controller 在其 Publisher 完成后再做 orphan cleanup；不能据此认定菜单删除和权限目录清理处于同一事务。
- `OperationAuditLogger.log` 会吞掉审计写入异常（onErrorResume → Mono.empty）；当前审计不是可靠持久化承诺。以上均为一致性/审计可靠性风险，尚不能据此认定为认证绕过或越权漏洞。

### 实施前必须明确的语义

1. GLOBAL 权限目录由平台统一维护，还是允许租户覆盖？同名 permission code 是否跨 GLOBAL/TENANT 共享？
2. 删除菜单时，角色已有的 permission grant 应保留、自动清理还是进入待处理状态？必须明确 grant 与目录记录的生命周期关系。
3. 平台管理员与租户管理员对 GLOBAL/TENANT 菜单的更新、删除边界是否一致？

### 推荐实施顺序

1. 保存前后在同一事务中捕获 old/new 的 `type`、`permission`、`scopeType`、`tenantId`，不要只用保存后的对象推断旧值。
2. GLOBAL 查询使用 `scope_type='GLOBAL' AND tenant_id IS NULL`；TENANT 查询必须使用服务端可信 tenantId 精确限定，禁止跨租户清理。
3. 新建/更新时按作用域写入对应权限目录；A→B、BUTTON→非 BUTTON 时，只有在同一作用域内确认没有其他有效按钮引用后，才删除旧目录记录。
4. 菜单变更、权限目录引用检查与写入/清理应处于一个可证明的一致性边界：优先服务层事务内完成；若需要跨服务/异步副作用，采用 transactional Outbox + 幂等重试，不能把 Controller 的 then(cleanup) 当作原事务的一部分。
5. 使用菜单树写锁与数据库行锁/唯一约束共同避免 TOCTOU：检查“无引用”与新引用写入不能并发穿透。
6. 若审计要求强一致，审计事件与业务变更同事务写 Outbox，由 Worker 投递；不要依赖吞异常的 best-effort logger 作为审计成功证据。

### 必须覆盖的验收矩阵

- 平台管理员删除 GLOBAL BUTTON：GLOBAL 目录与其他引用关系保持正确。
- 租户管理员删除 TENANT BUTTON：只影响当前 tenantId，不影响 GLOBAL 或其他租户。
- 非平台管理员尝试修改/删除 GLOBAL：业务拒绝，且不触发任何清理副作用。
- 同一 permission code 被同作用域多个按钮引用：删除其中一个不得误删共享目录记录。
- A→B、BUTTON→非 BUTTON、GLOBAL 更新、TENANT 更新均验证旧值清理和新值登记。
- 并发“新按钮引用 A”与“A→B”更新：最终目录不能缺失有效引用，也不能遗留无引用垃圾。
- 角色仍持有该 permission code 时，验证约定的 grant 生命周期；不得静默造成权限语义漂移。
- 目录写失败、事务回滚、Outbox 重试/重复投递、审计投递失败均验证幂等与可恢复性。

### 当前处理决定

- 本轮仅把风险、语义决策、事务方案与验收矩阵写入 Code History；未修改 MenuController、OnevueMenuServiceImpl、PermissionService 或数据库迁移。
- 该改动涉及核心菜单/权限授权行为，必须先由用户确认 GLOBAL/TENANT 所有权及角色 grant 生命周期，再进入实现；不以文档 PR 或普通注释 PR 替代业务变更审批。

## 68. 用户服务参数命名修复与最新验收复核（2026-12-11）

### 后端 main 与 PR 状态

- 后端 main 复核仍为 `8056b0115a87d9b618ef50ff02bde83f237d2a0d`；Admin main `b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`；Ops main `3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb`；Code History main `b2fe43a89043d8882f8eb8e967ffaf4bbb47bd57`。
- #1641 仍 Open/Draft/Mergeable，Head `8582a50d61264beafcc33f8c1aaa6e1885657956`，Ahead 1 / Behind 0；Run `48719049515` 的 Unit、PostgreSQL、Alert Security 三个 Job 仍 queued，未执行。
- 新 PR #1642：https://github.com/jake1012wj/onevue-webflux/pull/1642；Head `8235c4f41886ed2ddc87204f95e5115ac515d27e`，Base `8056b0115a87d9b618ef50ff02bde83f237d2a0d`，Ahead 1 / Behind 0，单文件 `UserServiceImpl.java`。Run `48720357103` queued。
- #1642 修正 `UserServiceImpl.findByUsername(String usernamer)` 与接口/Javadoc 参数命名不一致的问题，统一为 `username`，并同步方法体唯一引用。该改动仅改变实现方法参数局部变量名，不改变 JVM 方法签名、SQL 或认证逻辑。静态检查确认无残留 `usernamer`。
- #1642 当前 Open/Draft/Mergeable，评论、Review、Inline threads 均为 0。不得在 CI 尚未执行时标记 PASS。
- PR #1640 仍关闭未合并；RoleService / RoleRepositoty 当前 main 已独立复核到调用位置 Javadoc，不应把 #1640 计入主线合并记录。

### 当前服务调用位置审查

- AuthService 接口与实现的三个方法（login、authenticate、authenticateExternal）均已具有调用位置说明；UserService 接口和实现方法均已具备调用位置说明；PermissionService 与 RoleService 接口方法也已具备调用位置说明。
- 发现 UserServiceImpl.findByUsername 实现参数名残留为 `usernamer`，已由 #1642 单独修复，避免接口/Javadoc 与实现参数名不一致。
- 当前静态审查未执行编译或单元测试；Javadoc/代码规范检查仍需由 PR 当前 Head 的 CI 或 Local Runner 提供真实证据。

### 验收现状与处理原则

- #1641 Run `48719049515` 三个 Job 均 queued；#1642 Run `48720357103` queued；后端 main push Run `48718752048` 仍 pending 且 Jobs API 未返回可执行步骤。所有这些都保持 PENDING/NOT_VERIFIED，不得用旧 PR #1633 测试结果替代。
- Ops Run #1551 Attempt 4 四个 Job 均 failure，Job steps 为空；本轮没有可验证的执行日志或 artifacts。根因仍 NOT_VERIFIED，不做无证据的源代码归因，也不继续盲目 rerun。
- 当前会话无法执行用户 Mac 上的 DSH/Local Runner。需要本地执行：`python3 onevue-ops/scripts/acceptance_branch_scan.py --workspace /Users/davey/backserver --once`，并保存 queue 与 scan JSON；本会话未声称执行该命令。

## 69. 2026-12-11 最新主线 P0 撤权源码复核与验收状态

### 精确基线

- Backend main：`8056b0115a87d9b618ef50ff02bde83f237d2a0d`；Admin main：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`；Ops main：`3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb`；本次 Code History main：`deb4d6ef734c35702f526107e58904b825704c80`。
- 本节只记录本轮精确读取的 main 源码与 Actions 证据；Issue 中更早 SHA 只作为历史线索。

### #1559 当前代码纠偏

- `AdminServiceImpl.saveUserDataPermissions`（blob `92200a29f87f0eb677bd4229a857afce9839545f`）当前有 `@Transactional(transactionManager="transactionManager")`；用户数据范围变更与 `authVersionOutboxProducer.recordUserChanges(..., "USER_DATA_SCOPE", ...)` 在同一服务事务 Publisher 内执行。
- `AdminServiceImpl.assignRoles` 通过 `replaceRolesAndRecord`：用户行 `FOR UPDATE`、比较旧/新角色列表，只有变化时执行关系替换并写 `USER_ROLE_ASSIGNMENT` Outbox。需以实际代理事务和集成测试验证，不把静态链路等同运行 PASS。
- `RoleServiceImpl.assignPermissions`（blob `c974291fc029f0f57fdfaa404856a96b2a587fb9`）有事务，角色权限变更后调用 `recordRoleAuthorizationMemberChanges(..., "ROLE_PERMISSION")`。`AdminServiceImpl.assignRolePermissions` 仍在 RoleService 完成后逐用户执行同步 `sessionRevoker.revokeAll`；该同步副作用与 RoleService 事务分离，后续需结合 Outbox Worker 的 BFF revoke 覆盖与重复撤销成本评估，不得贸然移除。
- `AuthVersionStore`（blob `f509fc5efd25c61bbfb0914bc24f88be583548c0`）的登录版本写入已使用 `AuthVersionProjectionStore.advance` 单调投影；`AuthVersionFilter`（blob `f87061b4f0855650e3e42a9ed6105c17d353f9f8`）要求普通 API JWT 同时具有 userId/authVersion，Redis miss 拒绝、Redis 异常 503。仍需真实 Gateway/Redis 运行验收。
- `AuthVersionOutboxWorker`（blob `ada80364437b9b8d1498bc44701b4839e344bc93`）的 `recordFailure` 之前丢弃 `markRetry/markDead` 返回的 Boolean；租约/token fencing 拒绝更新时 Worker 静默完成，无法区分 RETRY/DEAD 已写入还是 lease 已失效。

### 新增修复 PR #1643

- PR：https://github.com/jake1012wj/onevue-webflux/pull/1643；branch `fix/auth-version-outbox-fencing-observability-20261211`。
- Base `8056b0115a87d9b618ef50ff02bde83f237d2a0d`；Head `f75ec8c67178ece1ce571e31d29a615c25e35106`；Ahead 2 / Behind 0；两个文件：Worker 与 WorkerTest。
- `markRetry` 或 `markDead` 返回 false 时增加 WARN，记录 eventId、workerId、errorCode、attemptCount；不记录 claimToken，不改变 SQL fencing 条件或授权语义。
- 新增两条 Worker 单测覆盖 RETRY/DEAD 状态迁移被拒绝的情况；本地 Maven/Local Runner NOT_RUN，CI Run `48721312485` queued。PR Open/Draft/Mergeable，尚无评论/Review/Inline threads。

### PR #1641 / #1642 最新验收

- #1641 Run `48719049515` 的 Unit tests Job `149760653357` 已完成 SUCCESS，16 steps 全部成功；日志汇总 `TOTAL: tests=2546 failures=0 errors=0 skipped=5`。这是精确 PR Head `8582a50d61264beafcc33f8c1aaa6e1885657956` 的 Unit Job 证据，不代表整个 PR PASS。
- #1641 的 Alert adapter security smoke 与 PostgreSQL integration tests 仍 queued；Run 整体仍 queued。
- #1642 Run `48720357103` 的 Unit、PostgreSQL、Alert Security 三个 Job 仍 queued。
- Backend main push Run `48718752048` 状态 pending，Jobs API 未返回 Job；不得将 PR #1641 Unit 成功外推到 main。

### Ops

- Ops Run #1551（`48595849642`）Attempt 4 仍整体 failure，四个 Job 均 completed/failure；之前取证的 Job steps 为空、日志 BlobNotFound，根因仍 NOT_VERIFIED。
- 本轮没有执行本地 DSH/Local Runner；不得声称本地验收已执行。

### 仍待真实跨组件验收

- Issue #1586 仍需真实 PostgreSQL + Redis + Worker 测试：投影成功、ACK 故障、重试、重复投影不回退、崩溃恢复及 ACK 不确定提交。现有 Worker Mockito 单测与 Repository PostgreSQL IT 不等同于跨组件恢复 PASS。
- #1559 仍 OPEN；P0 退出条件包括完整授权写入→DB auth_version/Outbox→Redis 投影→Gateway 旧 JWT 拒绝、BFF Session generation fencing、租户语义、故障恢复和独立安全审查。

## 70. BFF Session 全量撤销与并发创建竞态（2026-12-11 精确源码复核）

### 当前实现证据

- `AuthSessionStore` blob `8ab6b5c91eb809c83315dc9604c13634ccaa0e6d` 暴露 `save/find/delete/deleteAllByUserId/findAll`，没有 user-level generation/fencing API。
- `RedisAuthSessionStore` blob `9004e30efbe4b8a19a6dfc7fc9915fc1a62a472f`：`save` 依次执行 session key SET、user session index SADD、index EXPIRE；三个 Redis 操作不是一个原子操作。
- 同一实现的 `deleteAllByUserId` 先读取 user index members，再逐个删除 session key 并发布 WebSocket revoke，最后删除 user index；该过程与并发 save/refresh 没有共同 generation CAS 或原子屏障。
- 可复现的竞态序列：新 session 先 SET session key；全量撤销读取旧 index members（尚无新 session）；撤销删除旧会话并删除 user index；新 session 随后 SADD 到 user index 并完成 TTL。新 session key 未被撤销且重新进入索引。另一个顺序中，新 session 可能在 members 快照后被创建、随后 index 被删除，留下无法通过 user index 定位的 session key。
- `AuthSession.version` blob `07eec90e9db6f078fa7f77c41a738de0fb0b73e5` 是单个 Session 记录字段，`touch/withInternalJwt/withSessionId` 均沿用原 version；当前没有用户级 generation 对它进行读取校验，不能把它当作全用户撤权 epoch。
- Outbox Worker 的 `deleteAllByUserId` 成功后 ACK，只能证明当时执行的 Redis 删除 Publisher 成功；没有 generation fence 时，不能证明与并发创建/刷新之间建立了严格顺序屏障。

### 修复前必须完成的设计

1. 明确 user-level generation 的权威来源（优先持久化可恢复事实），并定义与 DB `auth_version`、每个 `AuthSession.version` 的不同职责；不得复用不同版本域。
2. 定义 create/save、refresh/rotation、find/read 与 revoke-all 的 CAS/原子协议：新会话必须绑定当前 generation；撤权推进 generation 后，旧 generation 会话必须在读取/下游代理前 fail-closed。
3. 明确 Redis Cluster hash-slot 约束。当前 session key 与 user index key 不保证同 slot；不可未经设计直接使用跨 slot Lua 脚本。考虑按用户 hash tag 的新键布局、迁移/双读窗口及 Redis 重建。
4. 定义索引丢失、Redis 重启、部分写成功、发布 WebSocket tombstone 失败、generation projection 延迟/乱序、重试与重复事件的恢复语义。
5. 保留 BFF Cookie Session generation 与 Bearer JWT `auth_version` 两个独立版本域；一个成功不能替代另一个成功。

### 必须覆盖的验收矩阵

- 并发 login/save 与 revoke-all：撤权确认后，任何旧 generation session 均不可 find/代理；不得出现未被索引的有效 session。
- 并发 refresh/rotation 与 revoke-all：旧 refresh family 和新 session 均按协议失效；不得刷新复活。
- 多实例同时 save、refresh、revoke：CAS/fencing 保证单调 generation，旧 worker 不得覆盖新状态。
- Redis 部分失败（SET 成功但 index 写失败、generation 推进成功但 tombstone 发布失败）后，重试能修复且不会放行旧 session。
- Redis key 丢失/重建与 Outbox 重放：generation 不回退；缺失权威值时 fail-closed 或按明确恢复流程处理。
- Outbox ACK 失败/不确定提交/租约失效：重复执行幂等，已 DELIVERED 事件不能降级。

### 当前状态

- 本轮只做精确 SHA 静态审查并记录竞态序列与修复/验收方案；没有修改 `AuthSessionStore`、`RedisAuthSessionStore`、Cookie 登录/刷新链或数据库结构。
- BFF generation fencing 仍为 P0 未完成项（STATICALLY_CONFIRMED_RACE / IMPLEMENTATION_NOT_STARTED / RUNTIME_NOT_RUN）；在完整方案、跨 Redis 拓扑设计及用户授权前，不直接修改核心会话语义。

## 71. PR #1643 已合并及后续验收排队状态（2026-12-11）

- Backend main 最新 SHA：`789661b9739ec98835ada416f5e26d4675fea2ef`。main commit message：`fix(auth): expose rejected outbox retry transitions (#1643)`；merge commit `e847e1959e6f78e02126657e267c51de0740c2c6`，parents 为原 main `861f475515bb290f872c245507532444bdf118bc` 和 PR head `f75ec8c67178ece1ce571e31d29a615c25e35106`。
- PR #1643 已于 `2026-12-11T05:39:36Z` 合并。再次从最新 main 读取 `AuthVersionOutboxWorker.java` 与 `AuthVersionOutboxWorkerTest.java`，确认 WARN 诊断和 RETRY/DEAD 两条测试均已包含。
- 合并前曾在 main 快速推进期间创建替代 PR #1644；确认 #1643 已合并后，#1644 作为重复副本关闭（未合并）。不要将 #1644 计为交付。
- PR #1643 的原 PR workflow Run `48721312485` 仍 queued；main push Run `48722323762` 也 queued。PR 合并不等于 CI PASS，两个 Run 当前均无 Job 执行结果。
- 旧 PR #1641 / #1642 已合并；其历史 Unit Run `48719049515` 曾有 2546 tests、0 failures、0 errors、5 skipped 的 Unit Job 成功，但对应 PostgreSQL 与 Alert Security Job 长期 queued。该 Unit 结果不能替代最新 main 的完整验收。
- Ops Run #1551 Attempt 4 仍 failure，四个 Job 均失败；现有 Job steps 无执行步骤、日志不可取，原因 NOT_VERIFIED。Ops `.github/workflows/ci.yml` 当前仅声明 GitHub-hosted ubuntu-latest 作业，未发现可据此证明源码步骤执行的日志。不要把基础设施失败归咎于源代码，也不要继续盲目重跑。
- 本轮未执行 Local Runner、DSH 或 Maven；状态 NOT_RUN。验收应继续并行：跟踪 PR/main queued jobs；Ops runner 故障独立诊断；功能开发不等待这些队列。


## 72. 2026-12-11 后端 PR 合并后的最新 Actions 证据复核

### 精确主线与合并状态

- Backend main 当前已确认提交：`789661b9739ec98835ada416f5e26d4675fea2ef`，提交说明 `fix(auth): expose rejected outbox retry transitions (#1643)`；PR #1643 merge commit `e847e1959e6f78e02126657e267c51de0740c2c6`。
- PR #1641 已合并，merge commit `c4f6b45a14de881ed7d8fc086e809dfa775b813e`；PR #1642 已合并，merge commit `7f3c0150a3813c144da66a3ba939dff7c2f38e67`；PR #1643 已合并。三项均可计入源码主线，不代表其完整验收通过。
- PR #1643 的 PR workflow Run `48721312485` 仍 queued；三个 Job（Unit、PostgreSQL integration、Alert adapter security）均 queued，尚无执行步骤/日志。
- Backend main push Run `48722323762` 仍 queued；Unit、PostgreSQL integration、Alert adapter security 三个 Job 均 queued，尚无执行步骤/日志。

### 逐 PR Job 证据（按精确 Head）

- PR #1641 Head `8582a50d61264beafcc33f8c1aaa6e1885657956`：Run `48719049515` 的 Unit Job `149760653357` 已 completed/success，27 个步骤中实际执行步骤均成功；历史日志汇总为 tests=2546、failures=0、errors=0、skipped=5。PostgreSQL Job `149760653847` 与 Security Job `149760653749` 仍 queued。因此仅 Unit Job = PASS，PR 全量验收仍 INCOMPLETE。
- PR #1642 Head `8235c4f41886ed2ddc87204f95e5115ac515d27e`：Run `48720357103` 的 Unit、PostgreSQL、Security 三个 Job 均 queued。
- PR #1643 Head `f75ec8c67178ece1ce571e31d29a615c25e35106`：Run `48721312485` 的 Unit、PostgreSQL、Security 三个 Job 均 queued。
- 上述 PR 已合并，故旧 PR Head 的测试证据只用于说明各自提交的历史执行情况；必须继续以当前 main SHA 的 Run `48722323762` 完成主线验收，不得将旧 Head 的 Unit PASS 转记为当前 main 全量 PASS。

### 本轮结论与剩余工作

- 当前主线已包含 Repository Javadoc 清理、UserService 参数名修正、Outbox RETRY/DEAD fencing 拒绝诊断及两条单测。
- 本轮只确认 GitHub PR/Commit/Actions 元数据与 Job 明细；没有在本会话执行 Local Runner、DSH、Maven 或真实 PostgreSQL/Redis 环境，均为 NOT_RUN。
- 下一步并行推进：等待并追踪 main Run `48722323762` 三个 Job；对 #1586 单独补齐 PostgreSQL + Redis + Worker ACK 失败恢复测试；BFF Session generation fencing 仍需完整设计评审后再实施，不把旧 Mockito 单测当作跨组件验收。
- Code History PR #50 当前仍 Open/Draft/Mergeable；本节更新仅记录证据，不代表 PR #50 已合并。


## 73. 最新轮次重新验收：主线队列仍未执行（2026-12-11）

### 本轮重新读取的仓库基线

- Backend main：`789661b9739ec98835ada416f5e26d4675fea2ef`。
- Admin main：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`。
- Ops main：`3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb`。
- Code History main：`deb4d6ef734c35702f526107e58904b825704c80`。

### Backend 最新 main Actions 取证

- main push Run `48722323762`（workflow `backend-ci`，run number 9865）仍为 `queued`。
- Jobs API 已返回三个具体 Job ID：Unit tests `149771894821`、PostgreSQL integration tests `149771894975`、Alert adapter security smoke `149771895047`；三者全部 `queued`，`steps=null`、`logs_url=null`。因此当前 main 验收为 PENDING/NOT_RUN，而不是 PASS 或 FAIL。
- PR #1643 原 PR Run `48721312485` 仍 queued。PR #1641/#1642/#1643 均已合并；重新读取其 PR 元数据确认 merge 状态，但不将合并等同测试通过。
- #1641 的历史 Unit Job 成功证据仍只适用于原 PR Head，不代表当前 main。

### 开放变更审查

- Backend 当前未检索到开放 PR；#1641、#1642、#1643 均 closed/merged。
- Code History PR #50 仍 Open/Draft/Mergeable，Head `5427ad11de4b672806df70601dd011c47376693d`，Base `deb4d6ef734c35702f526107e58904b825704c80`，尚未合并；其当前 Head 未发现 PR workflow run。
- 本轮没有执行 Local Runner、DSH、Maven、真实 PostgreSQL 或 Redis 测试，均为 NOT_RUN。

### 并行工作决策

- 验收线：继续监控三个明确 Job ID；在其仍 queued 且无 steps/logs 时，不做无依据的代码回滚或反复 rerun。
- 开发线：#1586 的下一项有效交付必须是同一测试用例内真实连接 PostgreSQL repository、Redis projection store 与 Worker 的故障恢复测试；Mockito worker test 和 PostgreSQL-only repository IT 不得拼接成跨组件 PASS。
- BFF Session generation fencing 仍为独立 P0 设计/实现项。先完成权威 generation、Redis Cluster hash-slot、部分写失败与迁移策略，不与 Outbox 测试混为一个验收结论。
- 本轮只更新验收证据与下一步验收契约；没有变更核心登录、权限、Session 业务代码，没有合并或部署。


## 74. Admin 主线真实 E2E 失败集合复核（2026-12-11）

### 精确验收身份

- Admin main SHA：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`。
- Workflow Run `48383335470`（frontend-ci，run number 2982）completed/failure。
- Typecheck and build Job `148587020298`：completed/success，包含 TypeScript project references、full repository lint、Vite build 等步骤。
- Changed admin page standard Job `148587020771`：completed/success。
- Admin page standard unit tests Job `148587021020`：completed/success。
- Authenticated AI Development Workbench isolation E2E Job `148618779991`：completed/failure；Authenticated AI Studio and video E2E Job `148618780109`：completed/failure。
- 本节证据来自精确 workflow job logs；不是当前未确认 SHA 的推断。

### AI Dev E2E 失败集合

- Job `148618779991` 的导航/配置/MCP 授权 E2E 发生多项 locator click 120 秒超时（至少 17 failed）；不能只修最后一个断言。
- Requirement analysis review E2E 等待 `initial requirement analysis` 365 秒仍未观察到请求：`dispatched=[]`、`requestFailed=[]`。日志明确建议先检查 AI Dev 容器到 Provider 的 HTTP 路径；当前只能确认浏览器没有观察到请求，不能据此断言 Provider 服务端故障。
- Proposal/request race E2E 至少 15 项失败，多个用例在导航至 `aiDevPlans` 后找不到 fixture task（如 `Proposal detail race fixture`、`Old project planning task`、`Parallel pause task one`）。多个用例在相同 fixture 预置/列表加载断点失败，应先核查 E2E seed/API 结果、项目/会话上下文和页面列表过滤，再检查各竞态断言；不可把 15 个重复 fixture 缺失误判成 15 个独立竞态产品缺陷。
- 日志还包含独立用例中 locator click timeout，需按导航/菜单、配置、MCP grant 和 fixture 类别分别归因；修复时保留完整失败集合。

### AI Studio / AI Chat E2E 失败

- Job `148618780109` 的 AI Chat per-conversation model picker 用例在 120 秒超时；等待选项 `Local Ollama · qwen3.5:latest` 未出现。
- 同一 Job 的 video segment retry 用例独立通过（1 passed）；不能把整个 Job 标记 PASS，也不能因前一个用例失败而丢弃该成功证据。
- 应先核查 E2E 环境中 provider/model seed、模型可见性 API、用户授权和 selector 数据契约，再判断是环境缺少配置还是前端选项渲染/筛选缺陷。不能仅扩大 timeout 作为修复。

### 并行修复顺序与验收要求

1. AI Dev：先对 E2E fixture setup、seed API 响应、项目/会话 scope 和任务列表过滤做逐段证据核对；修复共同前置原因后重跑整个 proposal/request race spec，而不是逐个跳过失败用例。
2. AI Dev requirement analysis：抓取请求 dispatch 点、容器到 Provider 的连通性与服务端日志，定位请求未发出的前端拦截/条件分支或网络层原因；`requestFailed=[]` 表示当前浏览器侧未观测到失败事件，不等于请求成功。
3. AI Studio/AI Chat：核对 provider/model seed 和 API response，再修复模型选择器；保留 per-conversation persistence/restore 全流程断言。
4. 对修复 PR 当前 head SHA 并行执行 Typecheck/Build、完整相关 E2E 和独立审查；未跑的 Local Runner 标 NOT_RUN，CI 的旧 SHA 结果不得继承。
5. 该 Run 是 Admin main SHA 的历史验收证据。新 PR 必须从届时最新 Admin main 创建并绑定新 head SHA；不基于旧 main 直接建修复 PR。

### 本轮执行边界

- 已读取两个失败 Job 的原始 Actions 日志并提取完整失败类别；本轮没有在本地执行 Playwright/Local Runner，也没有修改前端产品代码。
- 结论：Typecheck/Build/页面规范单测为 PASS（各自 Job）；AI Dev E2E 与 AI Studio/AI Chat E2E 为 FAIL；Video segment retry 子用例为 PASS。整体 frontend-ci 为 FAIL。
- 该失败集合成为下一轮 Admin 开发线的优先修复对象；与 Backend Outbox 队列故障分轨并行，不互相阻塞。


## 75. Admin E2E 独立套件继续执行修复 PR #438（2026-12-11）

### 变更身份与基线

- Admin main：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`（已通过 repository 最近提交列表重新确认）。
- PR #438：https://github.com/jake1012wj/onevue-admin/pull/438。
- Branch：`fix/ci-run-independent-e2e-after-failure-20261211`。
- Head：`840db4a738867d00371d40e8177a9e732a788931`；Base：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`；Compare Ahead 1 / Behind 0。
- 仅修改 `.github/workflows/frontend-ci.yml`；PR Open/Draft/Mergeable，未合并。

### 已定位的验收编排缺陷

- Admin main Run `48383335470` 的 AI Studio/video Job 中，首个 AI Chat per-conversation model picker E2E 失败后，后续 last-frame、AI Studio 菜单/视频、AI Configuration、workflow restore、T2I/I2I、image editor、Wan scheduler、video live refresh 等步骤因 Actions 默认隐式 `success()` 条件而被跳过。
- AI Dev Job 的后续 requirement analysis 与 proposal race 步骤原先使用 `always()`，虽然可在前序测试失败后继续，但没有显式要求前端服务启动和登录预检成功；服务启动/登录预检失败时可能仍继续执行无意义测试。
- 该问题会减少同一次 Run 的诊断覆盖率，不能通过单独修复首个模型选择器来解决。

### PR #438 实施内容

- 为两个 E2E Job 的前端启动和登录预检步骤分别增加 step id。
- 后续独立 E2E 步骤显式使用 `!cancelled()`，同时要求相应 frontend start 与 login preflight 的 outcome 均为 success。
- AI Studio/video Job 的各独立套件不会因前一 Playwright 命令失败而被默认跳过；AI Dev navigation、requirement analysis、proposal race 同理。
- 保留每个 Playwright 命令原始非零退出码，因此任何 suite 失败仍使 Job 失败；不吞错、不把失败改成通过。
- 不更改产品业务逻辑、认证行为或测试断言。

### PR 当前验收状态

- PR workflow Run `48724524971` 已创建并开始排队；当前已返回的 Job：Changed admin page standard `149778708906` in_progress；Admin page standard unit tests `149778709288` queued；Typecheck and build `149778709373` queued。
- 该次查询时尚未返回两个 authenticated E2E Job；不能提前声称 E2E workflow 已验证修复。
- Backend main Run `48722323762` 的 Unit `149771894821`、PostgreSQL integration `149771894975`、Alert security `149771895047` 仍 queued，未开始执行。
- PR #438 comments/reviews/inline threads 当前均为 0。
- 本轮没有执行本地 YAML lint、Playwright、Local Runner；CI 当前 Job 的实际结果以其各自后续完成状态为准。

### 后续验收要求

1. 确认 PR #438 所有 E2E Job 都创建并运行；即使 AI Chat 首套件失败，也必须看到后续独立 suite steps 被执行，而不是 skipped。
2. 验证 frontend start 或 login preflight 失败时，所有 gated E2E suite 均 skipped，避免服务未就绪时产生噪声。
3. 任一独立 suite 失败必须保留非零 Job conclusion；其它独立 suite 继续提供 PASS/FAIL 证据。
4. 修复 PR #438 只解决验收编排缺陷；AI Chat 模型选择器、AI Dev fixture 与 Provider 请求问题仍是独立产品缺陷调查项，不得视为已修复。


## 76. 真实跨组件 Outbox 测试覆盖纠偏与 ACK 不确定提交补强（2026-12-11）

### 现有主线测试覆盖纠偏

- Backend main：`789661b9739ec98835ada416f5e26d4675fea2ef`。
- 主线已经存在 `onevue-auth/src/test/java/com/onevue/auth/outbox/AuthVersionOutboxWorkerRedisPostgresIT.java`，并非尚未建立跨组件测试。
- 该测试真实连接 PostgreSQL/R2DBC、Redis Lua ProjectionStore、RedisAuthSessionStore 与 AuthVersionOutboxWorker；不是 Mockito 拼接。
- 现有场景注入第一次 ACK 提交前故障，验证事件进入 RETRY、错误码为 `OUTBOX_ACK_FAILED`，Redis auth-version 投影已推进、BFF Session key 已删除、user index 已清理、WebSocket tombstone 已写入；第二轮重领后幂等收敛为 DELIVERED。
- `.github/workflows/backend-ci.yml` 已包含独立步骤“授权版本 Outbox Worker PostgreSQL + Redis 故障恢复集成测试”，执行 `AuthVersionOutboxWorkerRedisPostgresIT`。该步骤位于 integration Job 中。
- 因此 #1586 的“跨组件测试不存在”判断应纠正为：基础 ACK 前失败/重试/幂等收敛测试已经存在；尚需真实 CI 执行证据以及更完整故障矩阵，不得重复建设同一场景。

### 新增 ACK 已提交但响应丢失场景 PR #1645

- PR：https://github.com/jake1012wj/onevue-webflux/pull/1645。
- Branch：`test/outbox-ack-uncertain-commit-20261211`。
- Base：`789661b9739ec98835ada416f5e26d4675fea2ef`；Head：`a9b39180e58f4717e4a50aaa79d6eb0a888536c2`；Ahead 1 / Behind 0。
- 仅修改 `AuthVersionOutboxWorkerRedisPostgresIT.java`，新增真实 Repository ACK 已提交但客户端响应丢失的故障注入场景。
- 测试验证 Worker 后续尝试 markRetry 时不能越过状态/token fencing；DELIVERED 不降级为 RETRY；Redis 投影、BFF Session 删除、索引和 WebSocket tombstone 保持收敛；再次 poll 不增加 attempt_count。
- PR Open/Draft/Mergeable，未合并。PR Run `48725838171` 的 Unit、PostgreSQL integration、Alert Security Jobs 当前均 queued；该集成测试尚未运行。本地 Maven/DSH NOT_RUN。

### Admin PR #438 验收编排修复实证

- PR：https://github.com/jake1012wj/onevue-admin/pull/438；Head `840db4a738867d00371d40e8177a9e732a788931`；Base `b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`。
- Run `48724524971`：Changed admin page standard Job `149778708906` PASS；Admin page standard unit tests Job `149778709288` PASS；Typecheck and build Job `149778709373` PASS（TypeScript project references、full repository lint、ESLint、admin guard tests、BFF session expiry contract、Vite build 均完成成功）。
- Unit Job 的 Admin 全页面 inventory 是 `continue-on-error: true` 的非阻塞迁移报告；日志中发现 61 个列表页仅 5 个标准入口、1 个特殊例外，其余待迁移是技术债报告，不是该 Job 的失败。
- 诊断 artifact 上传遭遇 GitHub Actions storage quota exceeded，但上传步骤配置 `continue-on-error: true`，未覆盖上述实际测试结论。
- Authenticated AI Studio/video Job `149780663698` 已实际执行：AI Chat model picker step 失败、video last-frame continuation step 失败；在这两步失败后，“Run authenticated AI Studio and video E2E” 仍已启动执行。AI Configuration、workflow restore、T2I/I2I、image editor、Wan scheduler、video live refresh、独立 video retry 等后续步骤当时仍 pending。
- AI Dev isolation E2E Job `149780663687` 当时 queued。
- 这已实证 PR #438 的核心目标：独立 suite 失败后后续套件继续执行。它不代表任何 E2E 套件通过；当前 Admin Run 仍 in_progress，最终结论未产生。
- 历史 main 上模型选择器测试失败的明确断言是找不到 `Local Ollama · qwen3.5:latest`，定位在测试选择器 option 的步骤；仅此日志不足以断言前端 Provider API 或组件哪一侧有缺陷。需要在后续 Run 完成后取得完整日志/trace 再修产品。
- 本轮查询时两个失败 E2E step 的 job log endpoint 返回 BlobNotFound；不以此猜测具体根因。

### Backend main 与 Ops 验收状态

- Backend main Run `48722323762`：Unit `149771894821`、PostgreSQL integration `149771894975`、Alert security `149771895047` 仍 queued，steps=null；没有 main 全量 PASS。
- Ops Run `48595849642` 仍 completed/failure，四 Job 无 steps/可用日志；根因 NOT_VERIFIED，不归因源码。
- 本节为源码与 workflow 静态复核及 Actions 元数据证据；未声称本地 Maven、Playwright、DSH 已执行。


## 77. PR #438 合入、AI Chat Provider 目录诊断 PR #439 与并行验收状态（2026-12-11）

### Admin E2E 编排修复已合入

- PR #438 已合入 Admin main，merge commit：`ca291947a147a01e90df10a52daf3c0cec810148`。
- 原 PR head：`840db4a738867d00371d40e8177a9e732a788931`，base：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`。
- PR #438 Run `48724524971` 的基础三个 Job 均 PASS：页面规范、页面规范单测、TypeScript/lint/ESLint/Vite build。
- 认证 AI Studio/video E2E 中，AI Chat picker、video last-frame、AI Studio 综合、AI Configuration、workflow restore、quick T2I/I2I 等套件失败后，后续套件仍继续执行；在查询时 image editor round-trip 仍运行，Wan/video recovery 后续步骤待执行。
- Job log endpoint 返回 BlobNotFound，不能由此推断每个失败用例的底层根因。PR #438 只证明编排继续执行，不证明 E2E 全部通过。

### Admin PR #439：AI Chat Provider catalog 诊断补强

- PR：https://github.com/jake1012wj/onevue-admin/pull/439。
- Base：`ca291947a147a01e90df10a52daf3c0cec810148`（PR #438 最新合并后的 main）；Head：`b1aa31aa88110f78b3603da91615e91c4985b69c`；Ahead 2 / Behind 0。
- 只修改 `e2e/ai-chat-per-conversation-model-picker.spec.ts`。
- 新增 Provider registry 请求计数、Provider model catalog 请求 URL 观测；将单一 Qwen option timeout 拆成 registry 请求、catalog 请求、UI option 三个独立断言，便于在 CI 可读日志中精确区分故障层。
- 不修改产品页面/API/Provider 配置，不宣称模型目录根因已修复。
- PR Open/Draft；frontend-ci Run `48727117578` 当前 queued。评论、review、inline threads 均为空；本地 Playwright NOT_RUN。

### Backend PR #1645 ACK 不确定提交测试

- PR：https://github.com/jake1012wj/onevue-webflux/pull/1645。
- Base：`789661b9739ec98835ada416f5e26d4675fea2ef`；Head：`a9b39180e58f4717e4a50aaa79d6eb0a888536c2`；Ahead 1 / Behind 0。
- 新增真实 PostgreSQL + Redis Outbox Worker 集成测试：真实 `markDelivered` 提交成功后模拟客户端响应丢失，验证 Worker 随后尝试 `markRetry` 不能把已提交 DELIVERED 降级为 RETRY；同时验证 auth-version projection、BFF session/index 删除、WebSocket tombstone 保持收敛。
- PR Open/Draft；backend-ci Run `48725838171` 的 Unit、PostgreSQL integration、Alert security jobs 当前 queued；测试尚未执行。本地 Maven/DSH NOT_RUN。

### 主线和 Ops 当前验收

- Admin main `ca291947a147a01e90df10a52daf3c0cec810148` 的 push Run `48726542622` 当前 queued。
- Backend main `789661b9739ec98835ada416f5e26d4675fea2ef` 的 push Run `48722323762` 当前 queued。
- Ops main `3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb` 的 Run `48595849642` completed/failure；四个 Job 均无 steps，日志不可用，根因 NOT_VERIFIED，不盲目 rerun。
- 本轮没有本地 Maven、Playwright、DSH 或用户 Mac Local Runner 执行证据。


## 78. Outbox ACK 不确定提交测试合入、AI Chat Provider 诊断等待执行与接口调用方注释补齐（2026-12-11）

### Backend PR #1645 已合入，但验收尚未结束

- PR #1645 已于 2026-12-11 合入 Backend main，merge commit / 最新 main SHA：`70fbfc1ba6473de564c630c06402e0d3606ac8c8`。
- 新增集成场景 `committedAckWithLostResponseMustRemainDeliveredAndMustNotBeDowngradedToRetry`：真实 PostgreSQL Repository 的 `markDelivered` 完成事务提交后，再模拟响应丢失；Worker 进入失败处理时，状态/claim-token fencing 阻止 `markRetry` 修改已完成事件；Redis auth-version 投影、BFF Session、用户索引、WebSocket tombstone 继续保持撤销收敛。
- 代码路径静态复核：`markDelivered` 与 `markRetry` 均只允许当前 CLAIMED 状态、workerId、claimToken 和有效 lease 更新；已提交的 DELIVERED 不满足 markRetry 的 WHERE 条件。
- PR 旧 Run `48725838171` 的 Unit、PostgreSQL integration、Alert security jobs 一直 queued，未见实际测试执行。
- 合并触发 main Run `48727538318`（Backend CI #9868，HEAD `70fbfc1...`），Run 状态 pending；Job API 暂时返回空 jobs。故此场景已合入，但测试执行状态仍 NOT_VERIFIED，不能标记 PASS。
- 本地 Maven/DSH NOT_RUN。

### Admin PR #439 Provider 目录诊断仍排队

- PR：https://github.com/jake1012wj/onevue-admin/pull/439。
- Head：`b1aa31aa88110f78b3603da91615e91c4985b69c`；Base：`ca291947a147a01e90df10a52daf3c0cec810148`；Ahead 2 / Behind 0。
- 只修改 `e2e/ai-chat-per-conversation-model-picker.spec.ts`，增加 Provider registry 请求计数、模型目录请求 URL 观测、Qwen 选项断言，区分 registry 请求、catalog 请求和 UI 渲染。
- PR Run `48727117578`（Frontend CI #2989）三个 Job 均 queued：Admin page standard unit tests、Changed admin page standard、Typecheck and build。评论/reviews/inline threads 均为空；本地 Playwright NOT_RUN。
- Admin main `ca291947a147a01e90df10a52daf3c0cec810148` push Run `48726542622` 三个 Job 也 queued，未获得新的 main E2E 结论。
- Admin 页面源码复核：AI Chat 先调用 `fetchAiChatProviders()`，并行请求各 Provider 的 `fetchAiChatProviderModels(providerKey)`；catalog 失败时仅回退到 Provider.defaultModel。新诊断测试正是区分这两个请求和最终 option 是否渲染，不能先认定后端 Provider 故障。

### 新增接口调用方注释渐进补齐 PR #1646

- PR：https://github.com/jake1012wj/onevue-webflux/pull/1646。
- Base：`70fbfc1ba6473de564c630c06402e0d3606ac8c8`；Head：`2b7e962191de0e594945daa606b7f91b382e2a7c`；Ahead 2 / Behind 0。
- 仅修改 `AuthorizationResourceCatalogController.java` 的两个 API 方法 Javadoc 与 OpenAPI description，明确 MenuPage → `fetchAuthorizationResourceCatalog()`、RolePage → `fetchRoleAuthorizationTree(roleId)` 的实际调用链。
- 不改权限决策、租户隔离、SQL、事务和运行时行为。Backend compile/test 与 OpenAPI 检查待执行；本地 Maven/DSH NOT_RUN。
- 这是存量接口调用方说明的第一批增量补齐，后续应按真实前端 API 和页面调用链继续补齐，不能猜测调用方。

### Ops 与本地验收

- Ops Run `48595849642` attempt 4 completed/failure；四 Job 无可用 steps/logs，日志下载仍 BlobNotFound。根因 NOT_VERIFIED，不归因源码、不盲目 rerun。
- 当前没有本地 Local Runner、DSH、Maven、Playwright 执行证据。


## 79. 新增 PR 的 CI 排队复核（2026-12-11）

- Backend PR #1646（调用方注释补齐）Head `2b7e962191de0e594945daa606b7f91b382e2a7c`，Run `48729179952`（Backend CI #9870）pending，Job 尚未创建/可读取。
- Admin PR #439（Provider catalog 分层诊断）Head `b1aa31aa88110f78b3603da91615e91c4985b69c`，Run `48727117578`（Frontend CI #2989）queued。
- Backend main 合入 PR #1645 后的 Run `48727538318`（Backend CI #9868）为 pending；Job API 仍未返回可执行 Job 列表，ACK 不确定提交集成测试尚未得到执行证据。
- Admin main Run `48726542622` 的三个 Job 仍 queued。
- 以上 CI 队列状态不等于测试失败，也不等于通过；保持 QUEUED/PENDING，等待实际步骤和日志。Local Runner/Maven/Playwright 本轮仍 NOT_RUN。


## 81. API 调用方注释修订复核与 CI 最新排队状态（2026-12-11）

- Backend PR #1646 的二次源码复核发现第二个 Controller 方法仍残留自定义 Javadoc `@api` 标签；已在 PR 分支修正为普通描述文本“调用方：”，并通过分支文件复读确认两个 API 方法均有调用方说明，且文件中不再包含 `@api`。
- PR #1646 最新 HEAD：`d94de7bf9e3cc7fd1ba7401f68b772fc382b030f`；Base main：`70fbfc1ba6473de564c630c06402e0d3606ac8c8`；Ahead 3 / Behind 0；Backend CI Run `48729514515` pending，Job 尚无执行记录。
- Admin PR #439 的 Run `48727117578` 仍有 3 个 Job queued（Admin page standard unit tests、Changed admin page standard、Typecheck and build）；未产生可读步骤和测试结果。
- Backend main Run `48727538318` 仍 pending，Job API 无可读执行记录。
- 当前不能把 PR 合并状态、CI pending 或 queued 视为 PASS；本地 Maven、Playwright、DSH 仍 NOT_RUN。


## 82. 角色管理 API 调用方批量补齐 PR #1647（2026-12-11）

- Backend main 最新 SHA 已推进至 `c0de713b551666df88fdf15af0cf85edc1ab2e7e`，包含 PR #1646 的两个授权资源目录 API 调用方注释；PR #1646 在 main 提交历史中已确认合入。
- 新建 Backend PR #1647：https://github.com/jake1012wj/onevue-webflux/pull/1647。
- Base：`c0de713b551666df88fdf15af0cf85edc1ab2e7e`；Head：`64a358bc845cae41fac0fab0b02664263391a8fb`；Ahead 1 / Behind 0。
- 在 `AdminController.java` 为 8 个经前端实际调用链核对的角色 API 补充调用方：分页查询、角色保存、角色删除、菜单授权、权限授权、机构授权、角色成员查询和角色成员分配；Javadoc 与 OpenAPI 描述同步记录 RolePage.tsx 的处理函数和 admin.ts API 函数。
- 未为当前无法确认调用方的旧兼容 API 猜测调用位置；未修改权限校验、租户边界、事务、SQL 或运行时逻辑。
- PR #1647 为 Draft；Backend CI / Javadoc doclint / OpenAPI 检查待执行，本地 Maven/DSH NOT_RUN。


## 83. Admin AI Chat 诊断 PR 关闭复核与 Backend 角色 API 文档 CI（2026-12-11）

- Admin PR #439 已关闭且未合并（closed_at 2026-12-11T06:37:51Z），关闭说明为“Diagnostic-only; E2E still fails because AI Chat never requests its Provider registry endpoint. Not a fix.”；评论、reviews、inline threads 为空。
- 静态复核 AiAssistantPage.tsx 主线源码时，发现组件中确实存在 useEffect 调用 fetchAiChatProviders()，随后按 Provider 调用 fetchAiChatProviderModels(providerKey)。这与 PR 关闭说明中“E2E 未观察到 registry 请求”的运行时现象不一致。不得仅凭静态源码认定请求已经发出；应进一步核查运行时页面实例、网络拦截、登录/路由状态和实际请求 URL，取得 Playwright trace/HAR/console 证据后再决定产品修复。
- Admin PR #439 对应 Run 48727117578 的三个 Job 仍 queued；Admin main Run 48726542622 三个 Job 仍 queued。未得到实际测试步骤和 trace。
- Backend PR #1646 已通过 main 提交历史确认合入，最新 Backend main SHA：c0de713b551666df88fdf15af0cf85edc1ab2e7e。
- Backend PR #1647：https://github.com/jake1012wj/onevue-webflux/pull/1647；Base c0de713b551666df88fdf15af0cf85edc1ab2e7e；Head 64a358bc845cae41fac0fab0b02664263391a8fb；Ahead 1 / Behind 0；为 8 个经 RolePage 实际调用链核对的角色 API 方法补充 Javadoc + OpenAPI 调用方说明。Backend CI Run 48730009206 三个 Job queued，尚无测试结果。
- Backend main Run 48729699804 pending，Job API 暂无可读执行记录；Ops Run 48595849642 四个 Job 已完成但均失败，步骤和日志仍不可用，根因 NOT_VERIFIED。
- 所有 queued/pending 保持非通过状态；本地 Playwright、Maven、DSH 仍 NOT_RUN。


## 84. Backend Javadoc 自定义标签纠正、角色 API 文档 PR 与 AI Chat 请求链路复核（2026-12-11）

- 重新读取 Backend main `c0de713b551666df88fdf15af0cf85edc1ab2e7e` 后发现 `AuthorizationResourceCatalogController.resourceCatalog(roleId)` 的 Javadoc 仍残留未注册的 `@api` block tag；此前“已清除”的历史记录不准确，已以主线源码为准纠正。
- 新建 Backend PR #1648：https://github.com/jake1012wj/onevue-webflux/pull/1648；Base `c0de713b551666df88fdf15af0cf85edc1ab2e7e`；Head `b44c54dcbae928912939ada10f3538768044692b`；Ahead 1 / Behind 0；仅将自定义 `@api` 改为普通“调用方：”描述，不改运行时行为。Backend CI Run `48730549638` 三个 Job 均 queued，未执行。
- Backend PR #1647：https://github.com/jake1012wj/onevue-webflux/pull/1647；Base `c0de713b551666df88fdf15af0cf85edc1ab2e7e`；Head `64a358bc845cae41fac0fab0b02664263391a8fb`；Ahead 1 / Behind 0。已复核 diff：8 个角色 API 方法分别有 Javadoc 调用方行，OpenAPI Operation description 同步对应前端调用处理函数；改动仅文档。CI Run `48730009206` 的 Unit、PostgreSQL integration、Alert security smoke 均 queued，尚无测试证据。
- Admin PR #439 已关闭未合并；关闭原因称 E2E 未观察到 Provider registry 请求。重新核对 Admin main：`AiAssistantPage.tsx` 的 `useEffect` 明确调用 `fetchAiChatProviders()`，API 实际请求 `/api/ai/v1/chat/providers`，随后逐个调用 Provider models endpoint；`AdminLayout.tsx` 将 `aiAssistant` 映射到该页面，路由监听 `popstate`，E2E helper 的 pushState + 手动 PopStateEvent 与路由订阅相符。静态链路完整，但不证明浏览器运行时实际发出了请求；下一步需 Playwright trace/HAR/console 和请求 URL 证据，不能猜测产品根因。
- Admin main Run `48726542622` 三个 Job仍 queued；Backend main Run `48729699804` pending；Ops Run `48595849642` 四个 Job失败但 steps/logs 缺失，根因 NOT_VERIFIED。
- 本地 Maven、Playwright、DSH 仍 NOT_RUN；不得把 queued/pending 或静态代码检查当作 PASS。


## 85. Backend 角色与菜单 API 调用方文档最新合入状态（2026-12-11）

- 更正第 84 节记录时点：Backend PR #1647 已合入，merge commit `665b7b03096ce1c24e5cd99d9f442f288d02f9aa`；8 个角色管理 API 的 Javadoc 与 OpenAPI 调用方说明进入 main。
- Backend PR #1648 已合入，merge commit `ac96ee5e4ac3b22d5946ca7157cc985c1dad0464`；`AuthorizationResourceCatalogController` 第二个 API 的未注册 `@api` block tag 已由普通“调用方：”文本替代。
- PR #1649、#1650 因基线落后/重复改动已关闭未合并；以最新 main 为基线重新创建 PR #1651：https://github.com/jake1012wj/onevue-webflux/pull/1651。Base `ac96ee5e4ac3b22d5946ca7157cc985c1dad0464`；Head `c436f568f7bcc51260710d082168e65c7c5bcc4a`；Ahead 1 / Behind 0；为 MenuController 的当前用户菜单查询、菜单保存、菜单删除 3 个实际使用 API 补充调用方说明，仅文档，不改 GLOBAL/TENANT 逻辑。
- PR #1651 Backend CI Run `48731237900` queued；Backend main Run `48731141577` pending。PR #1648 的 CI Run `48730549638` 三个 Job queued，尚无执行步骤；PR #1647 对应 Run `48730009206` 三个 Job此前也处于 queued。代码已合入不代表验收通过。
- Admin main Run `48726542622` 仍 queued；Ops Run `48595849642` 的四个 Job 均 failure，但 steps/logs 缺失，根因 NOT_VERIFIED。
- 本地 Maven、Playwright、DSH 仍 NOT_RUN；不得把 queued/pending 或静态复核标为 PASS。
