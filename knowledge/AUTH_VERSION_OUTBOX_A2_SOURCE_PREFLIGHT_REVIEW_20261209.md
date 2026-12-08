# V290 撤权 Outbox A2 Worker 源码准入复核与第一切片评审（2026-12-09）

> 文档性质：评审 Draft / 只读源码审计与实施准入清单。本文件不授权修改生产运行时授权行为，不授权启用 Worker，不改变 Gateway、授权写入口或撤权 SLA。

## 1. 本轮基线与验收前提

- Backend 仓库：`jake1012wj/onevue-webflux`
- A1 租约边界测试合并提交：`5df7b836c9793bc510819073324b4388827a7a10`
- PR：#1572，已合并。
- Workflow：`48139257186`，整体 `completed / success`。
- Unit：2466 tests / 0 failures / 0 errors / 5 skipped。
- PostgreSQL：551 tests / 0 failures / 0 errors / 1 skipped。
- `AuthVersionOutboxRepositoryPostgresIT`：6 tests / 0 failures / 0 errors / 0 skipped。
- Alert Security Smoke：SUCCESS。
- Artifact 上传因 GitHub storage quota 失败；与测试结论分开记录。
- 本地 Maven / PostgreSQL / Redis：NOT_RUN。

以上只证明 A1 Repository 和租约边界测试通过，不证明 A2 Worker、A3 Redis CAS、生产授权写入口或 Gateway 撤权 SLA 已完成。

## 2. Backend 精确源码基线

源码按 Backend 合并提交 `5df7b836c9793bc510819073324b4388827a7a10` 读取。以下为文件 Blob SHA（不是 checkout SHA）：

| 文件 | Blob SHA | 复核结论 |
|---|---|---|
| `onevue-auth/src/main/java/com/onevue/auth/AuthApplication.java` | `8f4af3af2f3c21716d7acdb653eb3773cd6e076d` | 扫描根为 `com.onevue` |
| `onevue-system/src/main/java/com/onevue/system/SystemApplication.java` | `9e2fd1547cba0de594aab31cdafe5b061af0fdc4` | 同样扫描根为 `com.onevue` |
| `onevue-auth/src/main/resources/application.yml` | `0c99e014bc50b362674852271da5df29a530b846` | `spring.application.name=onevue-auth`；Nacos config refresh enabled |
| `onevue-auth/pom.xml` | `149b17cd5c6bfbe5ce1a8d63082bbd9366dfbd0e` | 已有 WebFlux/R2DBC 依赖链，测试依赖含 starter-test/reactor-test |
| `onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionOutboxRepository.java` | `25d7722f1787069f4300bb6a8f726ed7ea209f4b` | A1 Repository 提供 claim/release/renew/delivered/retry/dead |
| `onevue-auth/src/main/java/com/onevue/auth/outbox/ClaimedAuthVersionEvent.java` | `6a074be48a2e088f9f4fcfb3f3ccf624d86e91ac` | 事件含 user-global authVersion、tenant 上下文、worker/token/lease |

**实施前必须重新读取 Backend 最新 main 的完整 40 位 checkout SHA 与上述文件 Blob SHA。** 不得把本节提交 SHA 或 Blob SHA 当作未来实施时的最新 main。

## 3. 启动隔离的阻断性事实

AuthApplication 和 SystemApplication 都扫描 `com.onevue`。因此将 Worker 类放入 `com.onevue.auth.outbox` 包，不能证明 Worker 只会在 onevue-auth 创建。

A2 配置必须具备两道同时成立的门禁：

1. `spring.application.name` 精确等于 `onevue-auth`；
2. `onevue.auth-version.outbox-worker.enabled` 显式为 `true`，缺省值为 `false`。

必须有真实 Spring Context 测试证明：
- `onevue-system + enabled=true`：Worker Bean 不存在、无调度任务、无 Repository claim 调用；
- `onevue-auth + enabled=false/缺省`：Worker Bean 不存在、无调度、无 claim；
- `onevue-auth + enabled=true`：只有配置及依赖齐备后才装配 Worker；
- common Nacos 配置刷新不能意外开启 system Worker，也不能在单事件执行中途改变租约语义。

配置源需限制在 auth 服务专属配置或明确受控环境变量；不能把 enable 开关放进所有服务共享的 Nacos common 配置。必须检查配置刷新对条件 Bean 的实际影响，不能假设刷新会自动重建/销毁条件 Bean。

## 4. A1 Repository 与事务上下文复核

A1 Repository 的 `claimBatch` 将 SQL 查询通过同一 `TransactionalOperator` 包装后，收集为 List，事务提交后才发出认领结果。其余状态更新同样使用该 Operator。

PR #1572 的事务回滚测试使用相同的 `TransactionalOperator` 包装外层事务，并在内部调用 `claimBatch`，之后故意抛出异常，再从独立 admin 连接检查：
- 状态仍为 `PENDING`；
- `claim_token` 仍为 NULL。

该用例随 PostgreSQL 专项 6/0/0/0 和 PG Job 551/0/0/1 通过。A2 后续不得移除该断言，也不得在 Worker 中引入第二个 ConnectionFactory、JDBC 事务或 `.block()`。

## 5. 第一切片建议范围（仍待评审批准）

建议第一切片只做以下工作：
- Worker Properties：默认关闭、参数边界校验、明确配置来源；
- 条件装配：应用名 + 显式开关双门禁；
- 生命周期骨架：启动/关闭状态、停止新认领、有限等待退出；
- 单实例防止调度重叠的机制；
- 结构化日志与最小指标接口，不输出 claim token、JWT、连接串或密钥；
- ContextRunner / Spring Context 测试覆盖上述启动矩阵；
- 无副作用验证：禁用时不调用 Repository，不访问 Redis，不创建轮询任务。

第一切片不得：
- 递增 auth_version 或写入 Outbox；
- 执行 Redis 投影或伪造投影成功；
- 将事件内 auth_version 直接覆盖 Redis；
- 修改 Gateway、AuthVersionFilter 或缓存读取策略；
- 改变 user-global auth_version 语义或将 tenant_id 变为版本作用域；
- 修改任何授权写入口；
- 部署启用 Worker。

A3 投影接口未完成前，任何可能处理事件的路径必须失败关闭；不能以空实现、Noop 实现或恒返回成功的 Stub 让事件进入 DELIVERED。

## 6. 第一切片测试矩阵

| 编号 | 场景 | 必须观察到的结果 |
|---|---|---|
| A2-G01 | system + enabled=true | 无 Worker Bean、无 Scheduler、无 claim |
| A2-G02 | auth + enabled 缺省 | 无 Worker Bean、无 Scheduler、无 claim |
| A2-G03 | auth + enabled=false | 无 Worker Bean、无 Scheduler、无 claim |
| A2-G04 | auth + enabled=true，但投影依赖缺失 | 启动失败或 Worker 不可运行；不得认领 |
| A2-G05 | 禁用状态运行上下文 | Redis 调用数为 0、Repository claim 调用数为 0 |
| A2-G06 | 关闭期间有 in-flight | 停止新认领，等待时间有上限，未完成事件由租约回收 |
| A2-G07 | 调度轮次重叠 | 同一实例内不重叠认领 |
| A2-G08 | common 配置刷新 | 不会使 system 意外创建 Worker |
| A2-G09 | 日志与指标 | 不包含 claim_token、JWT、凭据或连接串 |
| A2-G10 | 无效参数 | 启动校验失败或保持关闭，不以不安全默认值运行 |

上述第一切片测试不能替代第二切片的真实 PostgreSQL 双实例认领测试，也不能替代 A3 Redis 故障注入。

## 7. 分阶段依赖与验收门禁

1. **A1：已完成**。PR #1571 Repository 实现已合并；PR #1572 租约边界补测已合并并通过完整 Workflow。
2. **A2-G：待评审**。先实现双启动门禁、默认关闭、生命周期与无副作用测试；保持 Draft，不部署开启。
3. **A2-PG：未开始**。双 auth 实例 PostgreSQL 真实认领、续租、过期回收、重试、关闭及故障恢复。
4. **A3：未开始**。Redis CAS 必须从 PostgreSQL 主库读取当前 user-global auth_version，保证只单调提升；事件中的历史版本不能覆盖更高值。
5. **D：授权写入口**。完整受影响用户集合、锁序、同事务 auth_version bump + Outbox 写入；须单独评审批准后实施。
6. **E：Gateway 撤权 SLA**。Redis 旧值命中窗口、DB 主库回源、故障模式与撤权 SLA 单独设计和验收。

Outbox Worker 异步投影不等于事务提交时即时撤权。Redis miss fail-closed 不等于 Redis 中旧版本仍命中时安全。A2/A3 通过不能代替 Gateway SLA。

## 8. 审查批准点

本 Draft 需要明确审查以下问题后，才可创建 A2 产品代码 PR：
- 双启动门禁的配置来源和 Nacos refresh 行为是否可证明安全；
- enabled=true 时 A3 投影依赖缺失应采用启动失败还是 Worker 不装配；
- 生命周期关闭等待时限、调度周期、批次大小、租约时长如何建立预算关系；
- 单实例防重入机制与多实例 SKIP LOCKED 的责任边界；
- 指标标签基数与 user_id/event_id 脱敏规则；
- 第一切片是否允许进入 Backend 产品分支（即使默认关闭）。

**当前状态：** 仅完成源码复核和实施准入 Draft；没有 Backend 产品代码变更，没有 Worker Bean，没有定时任务，没有 Redis 投影，没有生产启用。所有本地测试仍 NOT_RUN。

## 9. A1 合并后 Backend 主线授权写入口复核（2026-12-09 增量）

本节直接读取 A1 合并后的 Backend main 完整提交，而非沿用旧版历史结论：

- Backend main checkout SHA：`5df7b836c9793bc510819073324b4388827a7a10`
- `AdminServiceImpl.java` Blob SHA：`83ceb3835b87ab023fe4b0fc9cc1d5fea7fef0d1`
- `RoleServiceImpl.java` Blob SHA：`c5834465b981d94148bfddeb8fe50ab00a3a6aa4`
- `UserRepository.java` Blob SHA：`aa7247f48f9b9a04990569100fcbb8ebcd207c8e`
- A1 merge 后 main 仍包含 `UserRepository.bumpAuthVersion(Long)`，但其契约只是 `Mono<Integer>` 影响行数；SQL 只递增 auth_version，不返回权威新版本、不写 Outbox。

### 9.1 已确认的写入口现状

| 写入口 | 当前实现观察 | 撤权闭环缺口 |
|---|---|---|
| `AdminServiceImpl.saveUserDataPermissions` | `@Transactional`；按 tenant/user 删除旧数据范围并重建 | 同事务 auth_version bump + Outbox 尚未接入 |
| `AdminServiceImpl.assignRoles` | `@Transactional`；校验目标用户和角色后调用 `replaceRoles` | 替换前未锁定完整旧/新角色集合；无 auth_version + Outbox |
| `AdminServiceImpl.assignRolePermissions` | 先读取 `roleService.findUserIds`，再调用 `assignPermissions`，之后逐用户远程 `sessionRevoker.revokeAll` | 用户成员快照与角色权限更新分离；远程撤销不等于同事务版本/Outbox；存在并发成员变化窗口 |
| `RoleServiceImpl.assignPermissions` | 锁角色行、校验权限、删除并重建角色权限；空集合也删除 | 未在事务内锁完整受影响用户集合、未递增这些用户版本、未写 Outbox |
| `RoleServiceImpl.assignUsers` | 锁角色行、校验新用户租户关系、删除并重建角色成员；空集合删除 | 未锁定完整旧成员+新成员用户集合；无受影响用户版本/Outbox |
| `RoleServiceImpl.assignDataDepts` | 锁角色行、校验机构并替换自定义机构集合；空集合删除 | 未锁定该角色受影响用户集合；无版本/Outbox |
| `AdminServiceImpl.updateUser` / `updateUserStatus` | 更新用户资料与状态；状态入口委托 `updateUser` | 停用状态变更尚未与 auth_version + Outbox 原子提交；需复核事务边界及实际受影响成员 |
| `AdminServiceImpl.deleteUser` | 先远程撤销会话，再删除员工/租户成员；最后一个租户成员时清理密码历史并删除用户 | 当前实现未体现同事务 auth_version + Outbox；必须定义 user-global 版本与最后成员删除的先后/保留语义 |
| `AdminServiceImpl.resetPassword` | 先校验密码、远程撤销会话，再保存新密码及历史 | 远程会话撤销不等于 DB 版本递增 + Outbox 原子提交 |
| `AdminServiceImpl.changeOwnPassword` | 校验旧密码/策略、远程撤销会话，再保存密码及历史 | 同上；需覆盖并发密码变更及失败回滚 |

### 9.2 重要并发问题仍然存在

1. **角色权限与成员集合竞态**：`assignRolePermissions` 先读取成员，再修改权限。另一个事务可在读取之后加入/移除成员，导致本次撤权受影响用户集合不完整。
2. **角色成员替换的旧集合遗漏风险**：`assignUsers` 只验证请求的新用户集合；旧成员删除所导致的撤权用户必须一并纳入锁序、版本递增和 Outbox。
3. **空集合是有效撤权操作**：`assignPermissions`、`assignUsers`、`assignDataDepts` 的空集合分支同样删除现有授权，不能被当作无变更路径。
4. **user-global 版本语义**：跨租户角色/成员变化可能影响同一个用户的全局授权版本。tenant_id 只作为事件触发上下文，不能按租户拆分 auth_version。
5. **远程 Session revoke 的边界**：它是额外会话处置动作，不是数据库授权变更的原子组成部分；不能用它代替 auth_version + Outbox，也不能在数据库事务失败后声称撤权已完成。

### 9.3 下一轮源代码实施前必须完成的准备

- 将上述真实入口映射到 PR #26 的 15 项 PostgreSQL 并发矩阵，逐项标明当前代码命中点、待补锁、旧/新用户集合来源和空集合分支。
- 为角色权限/成员/数据范围变更定义统一的受影响用户集合锁序，所有跨入口必须遵守同一顺序；锁序评审与证明通过前不改写运行时行为。
- 将 user-global 版本 bump 与 Outbox insert 设计成同一 PostgreSQL 事务中的单一写入契约；不能调用 Redis INCR 代替数据库版本。
- 对最后一个租户成员删除、用户物理删除、密码变更、停用等路径分别定义版本递增与 Outbox 事件语义。
- 为每个入口补充并发交错测试，至少覆盖旧非空→空集合、空集合→新集合、成员快照漂移、多个角色重叠用户、密码/状态/删除与授权并发。
- 在明确评审批准前，以上均为审计发现和实施前置条件，不授权修改 Backend 产品代码。

**复核结论：** A1 Repository 合并没有自动闭合任何业务写入口。当前 main 上可确认仍缺少授权变更与 user-global auth_version + Outbox 的原子集成；本节不表示 A2/D/E 已实现或测试通过。

## 10. 授权写入口到 15 项 PostgreSQL 并发矩阵的逐项映射（2026-12-09 增量）

### 10.1 基线与判定口径

- Backend checkout SHA：5df7b836c9793bc510819073324b4388827a7a10。
- 真实入口审计及文件 Blob SHA 见第 9 节；Blob SHA 不是完整提交 SHA。
- 下表“当前缺口”来自静态源码审查；“待实现/待测”不是已执行测试结果。
- 锁序候选沿用 PR #26 的角色保护行 → 完整用户集合 → 租户成员行顺序，仅供评审，不构成批准。
- 评审批准前不得修改 Backend 运行时授权行为。

### 10.2 15 项场景逐项追踪

| 矩阵编号 | 对应真实入口/交错点 | 旧/新受影响用户集合 | 当前源码锁与版本/Outbox情况 | 空集合/边界 | 必须新增的确定性断言 |
|---|---|---|---|---|---|
| AUTHZ-RACE-001 | assignRolePermissions 与 assignUsers 同角色并发新增成员 | 旧成员 U；并发新增 V；权限变更应以锁后成员快照为准 | 权限入口先读成员快照再改权限；成员入口锁角色但未证明权限入口共享完整集合锁；均无同事务版本/Outbox | V 不得因快照过期漏掉；空旧集合也要覆盖 | 屏障控制 V 在旧快照后加入；断言事务串行化/重试，U∪V 最终授权、版本与 Outbox 一致 |
| AUTHZ-RACE-002 | assignRolePermissions 与 assignUsers 移除旧成员并发 | 被移除成员 U_old 与保留/新增 U_new；影响集合按最终串行顺序确定 | 旧快照可能包含已移除用户或漏掉新成员；远程 Session revoke 不提供数据库原子证明 | 失去最后一条相关授权的旧成员必须有版本事件 | 两事务交错，断言无漏撤权；多撤权语义如允许也须明确记录 |
| AUTHZ-RACE-003 | 两个 assignUsers 并发替换同一角色成员 | 旧集合 O、目标集合 N1/N2；影响集合 O∪N1∪N2 中实际变更者 | 当前锁角色行；新用户集合按 user_id 锁，但旧成员集合未显式纳入统一锁定/锁后重读；无版本/Outbox | 非空→非空、交集、完全不相交 | 两连接屏障并发；断言无死锁、最终关系等价于某一串行顺序，用户版本/事件数符合冻结粒度 |
| AUTHZ-RACE-004 | assignUsers 清空与另一个成员新增/替换并发 | 清空前 O、并发新成员 N；完整集合至少考虑 O∪N | 角色行锁是否被所有成员写入口遵守仍需证明；空集合路径直接删除，缺完整用户锁和事件 | 非空→空、空→新、清空与新增交错 | 断言不存在清空后并发插入但没有版本/Outbox 的窗口；空集合不能短路为无变更 |
| AUTHZ-RACE-005 | AdminServiceImpl.assignRoles 与 RoleServiceImpl.assignUsers 交叉角色变更 | 用户旧角色 R_old、目标 R_new；角色侧旧/新成员集合 | assignRoles 未证明锁完整旧/新角色保护行；assignUsers 只锁目标角色和新用户集合；无统一锁序、无版本/Outbox | 清空用户角色、移除最后成员均覆盖 | 两路径反向输入顺序并发；断言统一 role_id/user_id 排序、无死锁、集合漂移回滚并新事务重试 |
| AUTHZ-RACE-006 | assignRoles 清空用户角色与角色权限变更并发 | 被清空用户 U、目标角色 R 的旧/新成员 | assignRoles 缺旧/新角色集合锁；assignRolePermissions 先读成员快照；无共同锁序、无版本/Outbox | 空角色集合是有效撤权 | 屏障控制两事务；断言最终关联与 user-global 版本/Outbox 不漏、不重复 |
| AUTHZ-RACE-007 | assignDataDepts 与角色成员新增/移除并发 | 角色旧/新成员 U_old∪U_new | assignDataDepts 锁角色后替换范围，但未锁完整成员集合；assignUsers 未证明共享用户集合锁；无版本/Outbox | 自定义范围清空及恢复默认范围须定义语义 | 两连接交错，断言范围变更覆盖锁后成员，成员增删按串行顺序生效 |
| AUTHZ-RACE-008 | saveUserDataPermissions 与同用户其他授权写入并发 | 单用户 U；多个入口影响同一用户时按事务去重 | 该入口有显式事务，但无用户版本行锁+bump+Outbox；业务事务不等于撤权闭环 | 空权限集合/清空范围是有效变更 | 两入口并发；断言最终范围、auth_version 单调、每个提交版本唯一 Outbox，插入失败时授权回滚 |
| AUTHZ-RACE-009 | 同一业务请求内多项授权关系变更 | 去重用户集合 U；同一用户涉及多个角色/数据范围 | 各入口独立执行，尚无统一版本服务契约；bumpAuthVersion 仅返回影响行数，不返回新值、不写 Outbox | 幂等重复请求与空集合清理必须区分 | 单事务多次修改同一用户，断言版本递增粒度、唯一键(user_id,auth_version)和事件数一致 |
| AUTHZ-RACE-010 | 两租户同时变更同一用户 | 同一 user_id 跨租户影响集合；tenant_id 仅作触发上下文 | user-global 版本模型；入口无同事务 bump/Outbox；不可按 tenant 分片 | 无关联变化的租户不得伪造事件 | 两租户连接并发；断言全局版本严格单调、每版本一条事件、tenant_id 不改变版本作用域 |
| AUTHZ-RACE-011 | 任一入口在版本 bump 后 Outbox INSERT 故障 | 本次事务全部受影响用户 U | 当前业务入口未接入统一事务契约；bump 与 Outbox 未封装 | 空集合清理同样遵守原子性 | Outbox INSERT 前注入异常；授权关系、auth_version、Outbox 全部回滚 |
| AUTHZ-RACE-012 | 授权关系写后、事务提交前故障 | 本次入口完整集合 U | 各入口事务边界不同；须证明关系写、版本写、Outbox 写共享同一 R2DBC 事务上下文 | 包括清空关系后故障 | 在关系写后、版本写后注入异常；独立连接读取，三类数据恢复原状 |
| AUTHZ-RACE-013 | 多角色/多用户集合按相反输入顺序并发 | 所有角色集合并集及用户集合并集 | assignRoles、assignUsers、assignPermissions 锁路径不同，尚无跨入口统一排序证据 | 空集合不能绕过角色保护锁 | 两连接分别传入正序/逆序集合；断言统一排序、无死锁、版本无丢失 |
| AUTHZ-RACE-014 | 锁前候选集合与锁后真实集合漂移 | 锁前 O0/N0、锁后 O1/N1；以锁后重读为准 | assignRolePermissions 快照先于角色锁；assignUsers 旧成员集合未锁；未发现统一漂移检测/新事务重试契约 | 空集合与最后成员移除也要检测漂移 | 强制锁前后插入成员变化；原事务完整回滚，新事务重读重试；禁止同一事务动态追加锁后继续 |
| AUTHZ-RACE-015 | deleteUser、updateUserStatus、resetPassword、changeOwnPassword 与角色授权并发 | user-global 单用户 U；角色侧可能同时改变成员/权限 | 当前路径含远程 Session revoke，但未证明与用户/授权行锁、版本 bump、Outbox 同事务 | 停用/启用、最后租户成员删除、物理删除、密码修改分别定义事件与 tombstone | 多连接并发并覆盖失败回滚；断言用户/关联、auth_version、Outbox/tombstone 一致；远程 revoke 仅为附加动作 |

### 10.3 15 项共同测试契约

1. 使用真实 PostgreSQL、多独立连接和屏障控制交错；Mockito/单线程顺序测试不能证明行锁、幻行或提交顺序。
2. 每项记录精确 checkout SHA、测试类/方法、实际命令、退出码、Surefire XML、PostgreSQL 版本及测试数/失败数/错误数/跳过数。
3. 每个事务结束后从独立连接读取授权关系、auth_version、Outbox 的 user_id/auth_version/tenant_id/status，不能只断言 Repository 返回值。
4. 失败注入覆盖授权关系写后、版本 bump 后、Outbox INSERT 前；三个持久化结果必须共同提交或共同回滚。
5. 受影响用户按 user_id 去重；同一业务事务对同一用户的版本递增粒度必须经评审冻结。
6. 远程 Session revoke、Redis SET/INCR、JWT 缓存失效均不能替代数据库同事务事件；事务中禁止阻塞式调用、手工订阅或第二连接池。
7. 旧/新成员集合不稳定时必须整事务回滚，并由新事务重读；禁止持有不完整快照继续写。
8. 本节全部场景目前是设计映射，尚无新产品实现或新测试执行；全部标记 NOT_RUN。

### 10.4 当前映射结果

- 已映射：15/15 个并发场景均对应真实入口、旧/新受影响用户集合和必须断言。
- 共性缺口：统一锁序、锁后重读/漂移重试、user-global 版本原子递增、Outbox 同事务插入、空集合撤权、删除 tombstone。
- 未完成：锁序/代际架构评审批准、Backend 产品实现、15 项 PostgreSQL IT、A2-G/A2-PG、A3 Redis CAS、Gateway 撤权 SLA。
- 本地 Maven/PostgreSQL/Redis：NOT_RUN；本轮未运行产品测试。
