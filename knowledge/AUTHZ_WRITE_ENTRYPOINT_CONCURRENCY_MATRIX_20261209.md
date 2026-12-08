# 授权撤权写入入口并发矩阵与回归验收计划（2026-12-09）

## 1. 文档状态

- 状态：源码审计与测试计划；**不是运行时变更批准**。
- Backend main：`a434debf855c0fbf4e0924eb4d78a563adf7502f`。
- 本次 main 相对旧基线 `e009ba431a508b39a399234dbe6087285f2babc7` 仅前进授权 PostgreSQL CI 清单提交；以下业务源码 blob 与此前审计一致。
- 目标仍是 PBAC 双重含义（Permission-Based + Policy-Based）与 RBAC 兼容、ABAC 属性约束统一；本文只讨论撤权版本写入正确性，不改变模型语义。
- V290 第一阶段仍为 user-global auth_version；tenant_id 是审计上下文，不是 tenant-scoped 版本隔离。

## 2. 本次源码基线

| 文件 | Blob |
|---|---|
| `AdminServiceImpl.java` | `83ceb3835b87ab023fe4b0fc9cc1d5fea7fef0d1` |
| `RoleServiceImpl.java` | `c5834465b981d94148bfddeb8fe50ab00a3a6aa4` |
| `RoleRepositoty.java` | `e6e8a2e77661fa4f487ab6984e40d969ad1971ee` |
| `UserRepository.java` | `aa7247f48f9b9a04990569100fcbb8ebcd207c8e` |
| `AuthVersionStore.java` | `fadc9e8f83d36b7b870e56533dc07dc4b4d3103e` |

## 3. 写入入口矩阵

| 入口 | 当前事务/锁证据 | 当前撤权证据 | 主要缺口 |
|---|---|---|---|
| `AdminServiceImpl.assignRoles` | `@Transactional`；读取目标角色后调用 `replaceRoles` | 未见 DB auth_version + V290 Outbox | 未锁用户/当前角色集合/目标角色集合；删除旧关联并重建，空集合也会删除全部旧角色；需在锁后读取完整旧+新集合 |
| `AdminServiceImpl.assignRolePermissions` | 先 `findUserIds` 快照，再调用角色权限写入 | 写完后逐用户调用远程 `sessionRevoker.revokeAll` | 快照先于角色锁，成员可并发变化；远程 Session revoke 不是 JWT auth_version/Outbox 原子撤权 |
| `RoleServiceImpl.assignPermissions` | `@Transactional(transactionManager="transactionManager")`；`requireManagedRoleForUpdate` 锁角色 | 未见 DB auth_version + Outbox | 角色行锁不能自动保护此前读取的用户快照；也未覆盖完整成员集合与版本更新 |
| `RoleServiceImpl.assignUsers` | 事务；先锁角色；非空时 `findExistingUserIdsInTenant` 按 user_id 排序锁新用户成员和用户行；再删除重建 | 未见 DB auth_version + Outbox | 旧成员集合未被显式锁定；空集合分支直接删除全部角色成员；仅新集合锁不足以证明旧+新完整影响集合 |
| `RoleServiceImpl.assignDataDepts` | 事务；锁角色后替换数据机构范围 | 未见 DB auth_version + Outbox | 未锁定并处理受该角色影响的完整用户集合；范围变更未与版本/Outbox 同事务 |
| `AdminServiceImpl.saveUserDataPermissions` | 显式事务；删除并重建用户数据范围 | 未见 DB auth_version + Outbox | 数据范围变更事务原子性不等于撤权版本闭环 |
| `AdminServiceImpl.updateUserStatus` | 转发至 `updateUser`，需继续追踪状态字段落库与事务边界 | 目前未确认 DB auth_version + Outbox | 停用/启用都要定义 token 语义；不能仅凭远程会话撤销 |
| `AdminServiceImpl.deleteUser` | 先 `sessionRevoker.revokeAll`，后删除员工/租户关系 | 未见同事务 DB 版本/Outbox；删除后需 tombstone 语义 | 远程撤会话与 DB 删除不原子；Redis key 删除可能让旧 JWT miss，Gateway 当前 miss fail-closed，但重建流程必须保留 tombstone |
| `AdminServiceImpl.resetPassword` | 校验密码后远程撤销会话，再执行密码更新；事务边界需进一步核对 | 未见 DB auth_version + Outbox | 密码修改必须同事务递增版本并插 Outbox；远程 revoke 不能替代 JWT 撤权 |
| `AdminServiceImpl.changeOwnPassword` | 校验旧密码/策略后修改密码并撤会话；事务边界需进一步核对 | 未见 DB auth_version + Outbox | 同上，需覆盖自助改密和失败回滚 |
| `UserRepository.bumpAuthVersion` | 单条 DB UPDATE，返回 `Mono<Integer>` | 只递增用户表字段，不返回新版本且不插 Outbox | 应改为受统一服务封装的原子 `UPDATE ... RETURNING auth_version`，与 Outbox INSERT 在同一事务 |
| `AuthVersionStore.set/bump` | Redis 操作 | 只写 Redis SET/INCR | 不是数据库权威版本写入口；需审计所有调用方并设计迁移/兼容期，禁止直接删除 |

## 4. 关键竞态证明

### 4.1 角色权限变化与成员集合竞态

当前调用顺序：
1. `AdminServiceImpl.assignRolePermissions` 调用 `roleService.findUserIds` 读取成员快照；
2. `RoleServiceImpl.assignPermissions` 才获取角色行锁并替换权限；
3. 完成后根据旧快照远程撤销会话。

并发交错：
- T1 读取旧成员集合 U；
- T2 对同一角色新增用户 V 并提交；
- T1 锁角色并替换权限；
- T1 只对 U 做后续撤销，V 没有纳入受影响用户集合。

即使角色权限更新持有角色锁，锁前读取的快照也不会自动刷新。修复必须让“锁角色 → 锁定/稳定完整成员集合 → 锁用户/成员行 → 锁后重读 → 更新授权 → bump auth_version + Outbox”处于同一个数据库事务，或采用经过证明的授权代际方案。

### 4.2 assignUsers 旧成员与新成员集合不对称

当前 `findExistingUserIdsInTenant` 对传入的新用户集合执行 `ORDER BY ut.user_id FOR UPDATE OF ut,u`。它不自动包含被删除的旧成员。空集合分支更是直接删除角色全部成员。

必须先在角色保护锁下读取旧成员集合，再合并新成员集合，按 user_id 排序锁完整影响用户及成员行，锁后重新读取并验证集合稳定。若集合漂移，整个事务回滚并在新事务重试；不得在同一已失效快照上继续执行。

### 4.3 assignRoles 与 assignUsers 跨入口竞态

`assignRoles` 是用户侧修改用户角色关联，`assignUsers` 是角色侧替换成员集合。两条入口必须共享同一角色保护行协议，否则只在其中一条路径加锁无法建立全局串行化保证。

对 `assignRoles`，必须先稳定读取当前角色和目标角色 ID 集合，按 role_id 升序锁定所有角色保护行，再锁 user 行与 tenant membership 行，锁后重读旧集合；若集合变化则回滚重试。角色集合为空、清空全部角色、角色被删除/停用等路径必须纳入。

### 4.4 user-global 版本的跨租户影响

任一租户内授权变化递增 user-global auth_version，会使该用户其他租户签发的旧 Token 同样失效。这是当前 V290 第一阶段明确语义，不可误称 tenant-scoped。写入 Outbox 时 tenant_id 仅用于记录触发上下文；同一事务每个受影响用户只递增一次，并按唯一键 `(user_id, auth_version)` 写一条事件。

## 5. 建议统一写入协议（待评审）

建议候选锁序：
1. 先读取候选角色集合，仅作为锁目标候选，不作为授权最终快照；
2. 按 role_id 升序锁全部角色保护行；
3. 锁后重读当前/目标角色集合；集合漂移则回滚并在新事务重试；
4. 按 user_id 升序锁完整受影响用户行；
5. 再按 (user_id, tenant_id) 锁租户成员行；
6. 锁后重读完整旧授权关系/成员关系；
7. 在同一事务中执行授权关系变更；
8. 对每个受影响用户在同一事务原子递增 user-global auth_version，取得递增后的值；
9. 对每个用户版本插入唯一 V290 Outbox 事件；
10. 提交后由独立 Worker 投影 Redis；事务内禁止远程 Redis、Session revoke、手工 subscribe/block。

需要评审：
- 角色保护行是否足以阻止所有成员集合变化；所有写入口是否真正遵守；
- 多角色变更时锁集合的获取与漂移重试边界；
- PostgreSQL READ COMMITTED 下的幻行/谓词竞争；是否需要可序列化事务或显式代际行；
- 一个操作影响同一用户多个角色/数据范围时，版本是否只递增一次；
- 跨租户 user-global 撤权对产品的预期影响；
- 删除用户的 tombstone、Redis key 生命周期和旧 Token 拒绝语义。

本文不批准直接实施此锁序；应先通过架构/数据库评审及并发测试。

## 6. 必需 PostgreSQL 并发回归矩阵

| ID | 并发场景 | 预期不变量 |
|---|---|---|
| AUTHZ-RACE-001 | 角色权限变更与同角色新增成员并发 | 新成员不能漏掉撤权版本；两个事务按同一保护协议串行化或重试 |
| AUTHZ-RACE-002 | 角色权限变更与移除成员并发 | 旧成员/新成员影响集合完整，无漏撤权 |
| AUTHZ-RACE-003 | assignUsers 非空集合替换与另一个 assignUsers 并发 | 旧/新集合完整锁定，最终关系符合串行执行顺序 |
| AUTHZ-RACE-004 | assignUsers 清空集合与新增成员并发 | 不产生“清空后并发插入但无版本事件”的窗口 |
| AUTHZ-RACE-005 | assignRoles 与 assignUsers 同时变更交叉角色 | 两种写入路径共享锁序，不死锁、不丢授权关系、不漏版本 |
| AUTHZ-RACE-006 | assignRoles 清空角色与角色权限变更并发 | 受影响用户集合可证明，事务顺序明确 |
| AUTHZ-RACE-007 | assignDataDepts 与角色成员增删并发 | 新旧成员影响集合都被纳入或通过代际机制保证 |
| AUTHZ-RACE-008 | saveUserDataPermissions 与另一个用户授权写入并发 | 同用户版本行锁串行化，最终 auth_version 单调 |
| AUTHZ-RACE-009 | 同一用户同一事务涉及多个授权变更 | 一次业务操作按约定只递增一次或明确事件粒度，绝不重复/漏插 |
| AUTHZ-RACE-010 | 两个不同租户同时变更同一用户 | user-global 版本严格递增，Outbox 唯一键不冲突，tenant_id 仅审计 |
| AUTHZ-RACE-011 | 版本 UPDATE 后 Outbox INSERT 故障注入 | 整个授权关系变更和版本递增回滚 |
| AUTHZ-RACE-012 | 授权关系写入后事务提交前故障 | 授权关系、auth_version、Outbox 原子提交/回滚 |
| AUTHZ-RACE-013 | 多角色集合按不同输入顺序提交 | 统一排序锁，不出现反向锁序死锁 |
| AUTHZ-RACE-014 | 旧集合在锁前后漂移 | 必须回滚并新事务重试，禁止沿用旧快照 |
| AUTHZ-RACE-015 | 删除用户与密码/状态/角色写入并发 | 删除与撤权状态按统一用户锁和 tombstone 协议收敛 |

每个测试必须使用真实 PostgreSQL、多连接、屏障控制交错、明确断言最终关联行、auth_version、Outbox 行数/版本和事务回滚；不能用 Mockito 单测代替数据库锁语义。

## 7. 运行时验收门禁

单个入口完成后必须同时满足：
- [ ] 授权关系修改、auth_version 原子递增、Outbox INSERT 同事务。
- [ ] Outbox auth_version 与用户表提交后的权威值一致。
- [ ] 一个用户在一次业务操作中版本递增粒度明确。
- [ ] 失败注入证明三类数据一起回滚。
- [ ] 并发测试证明旧/新影响用户集合无遗漏。
- [ ] 无事务内 Redis/远程 Session 调用、无手工订阅/阻塞。
- [ ] Redis 投影失败时 Outbox 可重试，不丢事件。
- [ ] Gateway 对旧 JWT 的最大可见撤权窗口符合已批准 SLA。
- [ ] 删除用户保留正确的旧 Token 拒绝语义。
- [ ] 中文测试名称、注释、验收报告和 GitHub 说明。

## 8. 当前执行状态

| 项目 | 状态 |
|---|---|
| Backend main 精确 SHA / 文件 blob 静态审计 | 已完成 |
| 写入入口矩阵 | 已整理 |
| 并发交错与不变量 | 已整理 |
| 运行时授权写入代码修改 | 未执行（等待锁序/代际评审批准） |
| 新增 PostgreSQL 并发测试 | NOT_RUN |
| Maven / 本地 PostgreSQL | NOT_RUN |
| 可信 Runner 验收 | NOT_VERIFIED |

## 9. 与其他实施批次的关系

- Outbox Worker / Redis CAS（Code History PR #25）可以独立评审与实施，不依赖本矩阵全部完成。
- 当前 CI 覆盖清单修复已进入 Backend main commit `a434debf855c0fbf4e0924eb4d78a563adf7502f`；但其 Actions run 仍 pending，不能视为验收通过。
- 授权写入口改造必须等待本文件第 5 节评审；不能因“加速”跳过并发证明。
- 本文后续需由架构/数据库负责人确认锁序或替代授权代际方案，再拆分为每个入口的可审查小 PR。


## 10. 已执行 CI 测试的证据边界与下一步可执行拆分（2026-12-09）

### 10.1 当前 CI 已真实执行的测试

Backend PR #1570 对应 Workflow run `48125626930` 的 PostgreSQL Job `147690272779` 已实际启动 PostgreSQL 容器、初始化空库并应用迁移。当前可见步骤状态：

- `Verify PostgreSQL suite coverage`：SUCCESS。
- Runner/Docker、依赖启动、动态端口导出、空库检查、schema 初始化和 Flyway migrations：SUCCESS。
- `AuthVersionOutboxPostgresIT`：对应步骤“授权版本 Outbox PostgreSQL 状态机集成测试”SUCCESS。
- `PermissionRepositoryLockingPostgresIT`：对应步骤“权限仓储行锁 PostgreSQL 并发集成测试”SUCCESS。
- 后续 AI Studio 套件继续执行中；本节记录时 Job 仍 IN_PROGRESS，不能写成 PostgreSQL Job 全部通过。

本次运行的 checkout 是 PR merge SHA `477f52e0c010cb7c73eec3d2620e15ed7972ee6f`，合并基线 `e009ba431a508b39a399234dbe6087285f2babc7`。这不是 Backend main 最新 SHA `a434debf855c0fbf4e0924eb4d78a563adf7502f` 的同 SHA 全量验收；验收记录必须保留该区别。

### 10.2 两个现有 IT 的真实覆盖边界

**AuthVersionOutboxPostgresIT**

当前测试直接使用 JDBC 手写 UPDATE 来验证 V290 schema 状态约束和状态迁移，包括初始状态、claim、retry、reclaim、delivered 和终态不可变性。它没有调用 Worker 生产 Repository 的领取 SQL，也没有证明：

- CTE + `FOR UPDATE SKIP LOCKED` + `UPDATE RETURNING` 在生产实现中可运行；
- 两个独立 Worker 对同一批事件并发领取时不会重复有效 claim；
- 租约过期后先转 RETRY、再以新 token 领取的真实生产流程；
- 旧 Worker 使用过期 token 更新 DELIVERED/RETRY 时影响行数为 0；
- RETRY -> CLAIMED 路径与 V290 failure CHECK 约束的生产 SQL组合通过。

**PermissionRepositoryLockingPostgresIT**

当前测试使用独立 PostgreSQL 连接验证同一 `onevue_permission` 权限行的 `FOR UPDATE` 等待行为。它没有验证角色成员集合保护，也没有覆盖：

- 角色保护行锁与角色成员新增/删除入口共享；
- 旧成员集合 + 新成员集合完整锁定；
- 空集合清空成员与并发新增成员；
- assignRoles 与 assignUsers 交叉角色变更；
- 锁后重读和集合漂移回滚/新事务重试；
- 角色权限变更期间成员集合变化不漏掉受影响用户；
- 授权关系、user-global auth_version、Outbox 三者故障原子回滚。

因此，两个步骤 SUCCESS 只能证明当前测试源码成功执行，不能将其扩大为授权撤权并发闭环 PASS。

### 10.3 下一步应落地的真实 PostgreSQL 测试批次

按先基础设施、后状态机、再业务入口拆分，避免在尚无生产实现时复制 SQL 伪装测试：

1. **Outbox Repository 同源测试**：先实现/提取生产 claim SQL 与条件状态更新 Repository；IT 注入相同 Repository，禁止在测试中另写一份近似 SQL。
2. **双 Worker 领取测试**：两个独立 R2DBC 连接、屏障控制、同一批候选事件；断言无重复有效 claim，且 SKIP LOCKED 能领取其他行。
3. **租约 fencing 测试**：Worker A 领取后过期，按状态机释放/重试并由 Worker B 获得新 token；A 的旧 token 对 RETRY/DELIVERED 更新均影响 0 行。
4. **角色成员集合测试夹具**：真实 `onevue_role`、`onevue_user_role`、`onevue_user_tenant` 与用户行，至少两个连接和可观测屏障；不得用 permission 表行锁测试替代。
5. **角色并发最小集**：先实现 AUTHZ-RACE-001、002、003、004、005、006、014，验证旧/新成员集合、空集合、跨入口统一锁序和集合漂移回滚。
6. **事务原子性**：在授权关系更新后、版本递增后、Outbox INSERT 前分别注入失败，断言授权关系/用户版本/Outbox 全部回滚。
7. **user-global 跨租户语义**：同一 user 在不同 tenant 并发授权变更，断言 auth_version 单调递增、每版本唯一 Outbox、tenant_id 仅记录触发上下文。

每个测试需输出测试类名、测试方法、实际执行命令、Surefire XML、测试数/失败数/跳过数、PostgreSQL 版本和精确 checkout SHA。未实施/未执行必须标记 NOT_RUN。

### 10.4 当前结论

- 已真实执行的现有 Outbox schema/state-machine IT：步骤 SUCCESS，但不覆盖生产 Worker claim SQL。
- 已真实执行的现有 permission row-lock IT：步骤 SUCCESS，但不覆盖角色成员集合并发。
- 角色写入口并发 IT：NOT_RUN。
- Worker 生产 SQL 同源 IT：NOT_RUN。
- Redis CAS 集成 IT：NOT_RUN。
- 授权关系 + DB auth_version + Outbox 同事务故障注入：NOT_RUN。

本节是测试设计和证据边界更新，不是运行时授权锁序批准，也不授权修改产品运行行为。


### 10.5 PostgreSQL Job 最终完成证据（2026-12-09）

随后重新刷新 Workflow `48125626930` 的 PostgreSQL Job `147690272779`，其最终状态为 **completed / SUCCESS**。步骤 39–46 全部 SUCCESS：

- File object staging and cleanup IT；
- run-scoped disposable database 检查；
- AI Dev Worker Stage Outbox dispatcher PostgreSQL IT；
- 依赖清理；
- per-suite test summaries；
- AI Dev PostgreSQL XML gate regression tests；
- scheduled AI Dev PostgreSQL suite XML 验证；
- PostgreSQL diagnostics 保存步骤。

从 Job 完整日志取得的测试汇总：

- PostgreSQL integration 总计：`tests=545 failures=0 errors=0 skipped=1`；
- AI Dev PostgreSQL XML 专项汇总：`tests=123 failures=0 errors=0 skipped=1`；
- `AiDevWorkerStageOutboxDispatcherPostgresIT`：`tests=9 failures=0 errors=0 skipped=0`；
- XML gate 回归命令：`python3 -m unittest discover -s scripts/acceptance/tests -p 'test_verify_ai_dev_postgres_suite_xml.py' -v`，实际执行 10 tests，全部 OK；
- XML 验证命令：`python3 scripts/acceptance/verify_ai_dev_postgres_suite_xml.py --reports-dir "$RUNNER_TEMP/onevue-ci-reports/integration/$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT" --github-summary "$GITHUB_STEP_SUMMARY"`，步骤 SUCCESS；
- 报告复制：110 个报告文件，`copied=110 failed=0`，本地 Runner 临时目录为 `/Users/davey/actions-runner-webflux/_work/_temp/onevue-ci-reports/integration/48125626930-1`。

本次 Job checkout SHA 为 `477f52e0c010cb7c73eec3d2620e15ed7972ee6f`（PR merge commit），合并基线为 `e009ba431a508b39a399234dbe6087285f2babc7`。这不是 Backend main 当前 SHA `a434debf855c0fbf4e0924eb4d78a563adf7502f` 的同 SHA 全量验收。

**Artifact 归档例外：** 最后上传 `postgres-integration-diagnostics` 时 GitHub 明确返回 `Failed to CreateArtifact: Artifact storage quota has been hit`。该上传步骤未能远程归档，Workflow 的测试 Job 仍为 SUCCESS；本地 runner 临时报告目录复制成功，但它不是可从 GitHub 下载的 Artifact。

**授权撤权范围仍需严格区分：** 本 Job 通过的是当前 CI 声明的集成套件。V290 Outbox 现有 IT 仍为 schema/state-machine 覆盖；AI Dev Worker Stage Outbox 的 9 个测试属于 AI Dev 自身的 Stage Outbox Dispatcher，不是 `onevue_auth_version_outbox` 的撤权 Worker。V290 R2DBC Worker、Redis CAS、Gateway 撤权 SLA、角色成员集合并发、授权关系+auth_version+Outbox 同事务仍为 NOT_RUN / 未实现或待评审。

本节只记录已完成 Job 的验收事实和证据边界，不改变运行时授权模型或批准锁序方案。


### 10.6 第二组 PostgreSQL 验收持续进展（2026-12-09）

再次刷新 Workflow `48124043421` / PostgreSQL Job `147682106284`：

- Unit Job `147682105881`：SUCCESS；
- Alert adapter security smoke Job `147682106377`：SUCCESS；
- PostgreSQL Job：仍为 IN_PROGRESS；
- 第31步 AI Studio convergence and probe fencing：SUCCESS；
- 第32步 AI Dev snapshot lease and parent admission：SUCCESS；
- 第33步 AI Dev acceptance receipt：SUCCESS；
- 第34步 AI Dev MCP, Plugin and Vector registry：SUCCESS；
- 第35步 AI Dev task and workspace lifecycle：IN_PROGRESS；
- 第36–46步尚未执行。

本轮新增确认第32–34步连续成功，AI Dev 已从快照租约/父级准入推进到验收回执、MCP/Plugin/Vector 注册中心；任务与工作区生命周期测试正在运行。当前 Job 仍未完成，未取得该 run 的最终测试总数、失败数、错误数、跳过数和XML门禁结论。日志接口在该Job运行期间未返回可用内容，故不补写未经日志证实的汇总数字。

本组不能沿用前一组 Workflow `48125626930` 的545项汇总。必须分别按本组 checkout SHA、Job最终日志和XML报告形成独立验收结论。

授权范围继续严格区分：本组第24步 Outbox 状态机、第25步 Permission 行锁，以及 AI Dev Stage Outbox 测试都不能替代 V290 `onevue_auth_version_outbox` 生产Worker、Redis CAS、角色成员完整集合并发及授权关系+auth_version+Outbox同事务测试。运行时授权改造仍待Draft评审，不因CI进度自动批准。


### 10.7 第二组 PostgreSQL 验收推进至 File staging（2026-12-09）

继续刷新同一 Workflow `48124043421` / PostgreSQL Job `147682106284`，步骤状态再次推进：

- 第32步 AI Dev snapshot lease and parent admission：SUCCESS；
- 第33步 AI Dev acceptance receipt：SUCCESS；
- 第34步 AI Dev MCP/Plugin/Vector registry：SUCCESS；
- 第35步 AI Dev task and workspace lifecycle：SUCCESS；
- 第36步 AI Dev patch approval and grant lifecycle：SUCCESS；
- 第37步 AI Configuration Provider dual-PostgreSQL migration：SUCCESS；
- 第38步 AI Redis shared-state：SUCCESS；
- 第39步 File object staging and cleanup：IN_PROGRESS；
- 第40–46步待执行。

因此第32–38步现已全部SUCCESS，连续完成7个AI Dev/配置/Redis相关集成步骤。PostgreSQL Job仍IN_PROGRESS，最终汇总和XML gate尚未完成；运行中日志接口未提供可用完整日志，不记录未经确认的测试总数。第41步AI Dev Stage Outbox仍是AI Dev独立业务Outbox测试，不等于V290认证撤权Worker。


### 10.8 第二组 PostgreSQL Workflow 最终验收（2026-12-09）

已重新读取 Workflow `48124043421` 的 Jobs、PostgreSQL Job 全部步骤与完整日志；本组此前第39步仍在执行的记录已由最终结果取代：

- Unit Job `147682105881`：completed / SUCCESS，`tests=2466 failures=0 errors=0 skipped=5`。
- PostgreSQL Job `147682106284`：completed / SUCCESS；46个主要步骤及收尾步骤均完成，最终汇总 `tests=545 failures=0 errors=0 skipped=1`。
- AI Dev PostgreSQL XML 专项：`tests=123 failures=0 errors=0 skipped=1`，属于 PostgreSQL 总数子集，不可相加。
- Alert adapter security smoke Job `147682106377`：completed / SUCCESS。
- `AiDevWorkerStageOutboxDispatcherPostgresIT`：`tests=9 failures=0 errors=0 skipped=0`，属于 AI Dev Stage Outbox，不是 V290 认证撤权 Worker。
- 报告复制：`copied=110 failed=0`，Runner 临时目录 `/Users/davey/actions-runner-webflux/_work/_temp/onevue-ci-reports/integration/48124043421-1`；日志显示目录内共111个文件。
- GitHub Artifact 上传明确失败：`Failed to CreateArtifact: Artifact storage quota has been hit`；Workflow Artifact 列表为空。测试 Job SUCCESS 不等于远程报告上传成功。

本次 PostgreSQL Job 日志 checkout 行显示 `HEAD is now at a434deb`，对应 Backend main 完整 SHA `a434debf855c0fbf4e0924eb4d78a563adf7502f`。不得与上一组 Workflow `48125626930` 的 PR merge checkout `477f52e0c010cb7c73eec3d2620e15ed7972ee6f` 混用。

**专项缺口保持不变：** V290 生产 R2DBC Worker claim SQL、双 Worker `FOR UPDATE SKIP LOCKED`、过期租约与旧 token fencing、Redis BIGINT 十进制字符串 CAS、授权关系 + user-global auth_version + Outbox 同事务、角色完整旧/新成员集合并发、Gateway 撤权 SLA 均未由本组测试证明，继续标记 NOT_RUN / 未实施或待评审。PR #25/#26 保持 Draft；本节不批准运行时授权锁序或行为变更。


## 11. Backend main 授权写入口源码复核增量（2026-12-09）

复核基线：Backend main `a434debf855c0fbf4e0924eb4d78a563adf7502f`。

源码 Blob：
- `AdminServiceImpl.java`: `83ceb3835b87ab023fe4b0fc9cc1d5fea7fef0d1`
- `RoleServiceImpl.java`: `c5834465b981d94148bfddeb8fe50ab00a3a6aa4`
- `UserRepository.java`: `aa7247f48f9b9a04990569100fcbb8ebcd207c8e`

本次逐段复核确认：

| 写入口 | 当前源码行为 | 并发/撤权缺口 |
|---|---|---|
| `AdminServiceImpl.assignRoles` | 有事务，校验后调用 `replaceRoles` | 未显式锁完整旧/新角色及用户集合；无版本/Outbox |
| `assignRolePermissions` | 先读成员快照，再替换角色权限，最后逐用户远程撤销 | 成员快照与角色更新竞态；远程撤销不等于 DB 原子事件 |
| `RoleServiceImpl.assignPermissions` | 事务内锁角色并替换权限 | 未锁完整受影响用户集合；无版本/Outbox |
| `RoleServiceImpl.assignUsers` | 事务内校验并替换角色成员 | 未锁完整旧成员+新成员集合；空集合必须处理旧成员撤权 |
| `RoleServiceImpl.assignDataDepts` | 事务内替换角色数据范围 | 未形成受影响用户版本/Outbox闭环 |
| `AdminServiceImpl.saveUserDataPermissions` | 显式事务内删除重建用户数据范围 | 缺同事务 auth_version/Outbox |
| `updateUserStatus/deleteUser/resetPassword/changeOwnPassword` | 通过 SessionRevoker 远程撤销，再修改用户状态/密码/关系 | 远程撤销不是 DB auth_version + Outbox 原子提交 |

### 11.1 矩阵新增强制场景

1. assignUsers：旧集合非空→空集合；空集合→新集合；旧/新有交集；完全不相交。
2. assignRolePermissions：先读成员快照后并发新增/移除成员，验证不会漏撤权或多撤权。
3. 两个角色的旧/新用户集合有交集，正序/逆序并发提交，验证 user_id 升序锁无死锁。
4. 角色权限、角色成员、角色数据范围、用户直接数据范围四类入口两两并发。
5. 用户密码/状态/删除与角色授权变更并发。
6. 锁后成员集合发生漂移时整事务回滚；新事务重读后再尝试，不允许原事务动态追加锁。
7. 同一 user-global auth_version 多入口并发递增不得丢失；每个提交版本恰有一条唯一 Outbox 事件。

本轮是源码审计与测试矩阵扩充，不代表锁序方案已获批准。运行时写入口仍禁止改动；以上测试均 NOT_RUN。
