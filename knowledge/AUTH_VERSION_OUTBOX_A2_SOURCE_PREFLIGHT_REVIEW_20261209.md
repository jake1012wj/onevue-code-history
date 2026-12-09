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


## 11. PostgreSQL READ COMMITTED 锁序与集合稳定性证明补充（2026-12-09）

### 11.1 范围与结论

- Backend 审计 checkout：5df7b836c9793bc510819073324b4388827a7a10。
- 关联真实入口与 15 项场景：本文件第 9、10 节。
- 本节是锁序候选的正确性论证，不是独立批准，不改变运行时实现。
- 按 PostgreSQL READ COMMITTED 分析；锁定已查询行不等于锁住整个关系集合。

### 11.2 父角色行锁如何串行化成员集合

若且唯若所有改变角色成员关系的写入口，都在读取成员集合之前先取得同一角色保护行的排他锁，并持有至事务提交，则同一角色的成员变更可按父行锁串行化：

1. T1 先锁角色 R，随后读取成员集合 M。
2. T2 任何加入/移除 R 成员的入口必须先锁同一角色 R，因此在 T1 提交前阻塞，不能先写成员关系。
3. T1 在锁保护下读取 M、锁定受影响用户并完成写入/提交。
4. T2 获得角色锁后，后续独立 SQL statement 在 READ COMMITTED 下取得新 statement snapshot，可以观察 T1 已提交的成员集合。

这不是 PostgreSQL 对集合/幻行的直接锁定，而是通过所有写者共同遵守的父行互斥协议避免成员集合并发写入。任何旁路 SQL、批量导入、后台任务或 Service 未先锁角色，都会使证明失效。

### 11.3 全局锁序状态机

| 阶段 | 动作 | 不变量 |
|---|---|---|
| P0 候选发现 | 读取候选 role_id/user_id/tenant_id，仅用于确定待锁集合 | 候选快照不是最终授权事实 |
| P1 角色保护锁 | 角色 ID 去重、升序，逐个取得排他行锁 | 所有角色/成员/权限/数据范围写入口统一先锁角色 |
| P2 用户保护锁 | 持有角色锁后重读旧/新受影响用户集合；按 user_id 升序逐个锁 onevue_user | 覆盖变更前后受影响主体 |
| P3 租户成员锁 | 按 (user_id, tenant_id) 升序逐个锁租户成员行并重验归属/状态 | 禁止先持有租户成员锁再请求角色或用户锁 |
| P4 锁后复核 | 重读关键关系与业务条件，比较候选锁集合和真实集合 | 出现候选集合之外的新 role/user 或成员状态漂移，整事务回滚 |
| P5 原子写入 | 写授权关系；对去重用户执行 auth_version + 1 RETURNING；插入 Outbox | 同一 R2DBC PostgreSQL 事务，任一失败整体回滚 |
| P6 提交后副作用 | 提交后触发远程 Session revoke/通知 | 不得在事务内调用 Redis/HTTP，不得把副作用成功当成 DB 原子性 |

锁顺序必须可观测且串行获取。不得使用无序集合迭代或并发 flatMap 同时争抢多个行锁。实现应先稳定排序，再按顺序逐条锁定并串行等待。仅使用 ORDER BY ... FOR UPDATE 不足以构成代码级锁顺序证明，除非另有具体执行计划和 PostgreSQL 语义验证。

### 11.4 READ COMMITTED 下的成员幻行

- SELECT ... FOR UPDATE 只锁返回的现有行，不会自动锁住未来可能插入的成员关系行。
- 所有角色成员写者必须先锁父角色行；父行锁是协议锁，不是成员表 gap lock。
- 成员集合读取必须发生在取得父角色锁之后；锁前查询不能复用为最终业务快照。
- 父锁取得后，成员集合查询应使用新的 SQL statement，避免沿用锁前缓存或同一语句内旧子查询快照。
- 任一入口未锁父角色行，或通过批量 SQL 直接写成员关系，必须列为未覆盖阻断项。

### 11.5 用户角色分配的候选集合漂移

assignRoles(user, requestedRoles) 同时改变用户角色集合，而锁序要求先角色、后用户。建议协议：

1. 锁外读取当前角色集合 R0，仅用于候选发现。
2. 候选角色集合为 sort(unique(R0 ∪ requestedRoles))，升序逐个锁角色保护行。
3. 锁用户行，再锁涉及的租户成员行。
4. 使用新的 SQL statement 重读当前角色集合 R1。
5. 若 R1 含有候选集合之外的角色，当前事务必须回滚；由事务外有限重试重新发现候选集合。
6. 若 R1 在候选集合内发生变化，仍须按业务规则重新计算差异与受影响用户。
7. 版本与 Outbox 写入必须在同一事务；user-global 版本行是最终串行化点。

不得在已持有用户锁后发现新角色，再在同一事务追加角色锁；这会违反全局锁序并重新引入死锁环。

### 11.6 多角色/多用户排序与死锁论证

若所有事务都按 role → user → tenant membership 的资源类型顺序，且每一类内部按稳定升序逐个获取锁，则锁等待边只能从较小阶段指向较大阶段，或在同一阶段由较小 ID 指向较大 ID，不存在沿严格全序递减的等待环。

该论证前提：
- 所有授权写入口、删除/停用入口和后台维护任务遵守同一顺序；
- 不存在触发器、级联或外部代码在后序阶段隐式反向请求前序锁；
- 集合漂移时回滚后重试，不得持有后序锁继续补前序锁；
- 唯一键冲突等仍可能导致事务失败；无协议死锁环不等于承诺永不出现 PostgreSQL deadlock。

### 11.7 事务外重试边界

- 重试必须位于事务边界外，确保旧事务已 rollback 并释放全部锁，再开启新事务。
- 仅对明确可重试 SQLSTATE（例如 deadlock_detected、serialization_failure）及内部集合漂移冲突做有限重试；不得无限重试或重试业务校验失败。
- Reactor 重试必须重新订阅一个全新的事务 Publisher；禁止在已开启的事务上下文中捕获异常后继续执行剩余写操作。
- 每次重试重新读取候选集合、排序并获取全部锁。
- 达到上限后返回明确并发冲突/暂时不可用结果，不能静默成功。
- 必须测试事务边界、重试次数、最终关系、auth_version 与 Outbox，而不只测试重试操作符被调用。

### 11.8 当前不能由证据证明的事项

| 证明义务 | 当前结论 |
|---|---|
| 所有角色成员/权限/数据范围写入口均先锁同一角色保护行 | NOT_VERIFIED：当前审计只覆盖主要 Service 入口，需全仓库 SQL 写点扫描 |
| assignRoles 对旧/新角色集合均先取得角色保护锁 | 未满足：当前源码未证明完整旧/新角色锁集合 |
| 所有入口锁用户前都已锁完角色 | NOT_VERIFIED |
| 租户成员变更与角色授权遵守相同 user→tenant 顺序 | NOT_VERIFIED |
| 触发器/级联/批量任务没有反向锁 | NOT_VERIFIED |
| 锁后集合漂移会整事务回滚并在新事务重试 | 未发现完整实现证据 |
| user-global auth_version bump + Outbox 覆盖全部入口 | 未实现闭环 |
| PostgreSQL 真实并发 IT 已证明无漏撤权/无部分提交 | NOT_RUN |

### 11.9 必须新增的 PostgreSQL 验收

1. 父角色锁阻断幻行：T1 锁角色 R 并读取成员；T2 新增/移除成员必须阻塞；T1 提交后 T2 获锁并读取新集合。
2. 测试专用旁路 SQL 反例：证明绕过父锁确实无法防止集合漂移；仅用于验证门禁，不允许生产旁路。
3. 权限变更快照：assignRolePermissions 不得在父角色锁前读取最终成员快照；覆盖并发加入和移除。
4. assignRoles 候选漂移：锁外发现 R0 后，另一事务加入候选外角色；当前事务回滚，事务外重新发现并重试。
5. 逆序批量输入：两个事务传入相反 role/user 顺序，验证应用层锁序一致。
6. 用户与租户成员反向路径：并发停用/移除成员与角色授权，证明均遵守 user→tenant 锁序。
7. Outbox 故障回滚：关系写、版本 bump、Outbox insert 各阶段注入异常，独立连接确认整体回滚。
8. 重试事务隔离：记录每次尝试事务标识，证明失败尝试释放锁，重试使用新事务和新集合快照。

以上用例全部 NOT_RUN。

### 11.10 评审问题与实施门禁

进入 Backend 产品代码前，独立评审必须明确：
- 是否批准 role parent lock → user row lock → tenant membership row lock 全局协议；
- 是否批准锁外候选发现、锁后重读、漂移时事务外有限重试；
- 是否为无法完整枚举用户的策略对象引入专用授权代际/保护行；
- 大规模角色成员变更是否允许单事务覆盖全部用户，还是先定义代际切换；
- 哪些授权集合无变化时不 bump，哪些仍需审计事件；
- 全仓库直接 SQL、触发器、批处理、删除/停用路径的覆盖证据。

**结论：** 在所有写者遵守父角色保护锁、用户锁和租户成员锁统一协议的前提下，该候选锁序可在 PostgreSQL READ COMMITTED 下提供集合写入串行化思路；它不是当前源码已正确的证明。主要未闭合点是全仓库写入口覆盖、assignRoles 旧/新角色候选稳定性、租户成员锁序、事务外重试实现和真实 PostgreSQL 并发验收。产品实现与测试仍待批准/执行。

 
## 12. 授权写入口覆盖范围扩展：管理门面与直接 SQL（2026-12-09 增量）

### 12.1 本轮复核基线与证据

本轮重新从 Backend `main` 读取 `AdminServiceImpl.java`，确认：
- Backend checkout SHA：`5df7b836c9793bc510819073324b4388827a7a10`（本轮 main 最新提交查询仍为该 SHA）。
- 文件路径：`onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`。
- 文件 Blob SHA：`83ceb3835b87ab023fe4b0fc9cc1d5fea7fef0d1`。
- 文件共 4283 行；以下行号以该 Blob 为准。
- 本节是静态入口盘点；委托到 RoleService/PermissionService 的底层 SQL、Repository、触发器和级联尚未全部展开，相关结论必须保留 NOT_VERIFIED。

### 12.2 新发现的授权相关入口

| 入口 | 源码位置 | 本轮可直接确认的行为 | 当前覆盖结论 |
|---|---|---|---|
| `assignRoleMenus` | AdminServiceImpl.java:2015-2020 | 将角色菜单替换委托给 `roleService.assignMenus` | 菜单变化会改变角色可访问资源；底层成员集合、锁、版本/Outbox 未从本轮已读取文件证明，NOT_VERIFIED |
| `deleteRole` | AdminServiceImpl.java:1994-2000 | 删除角色委托给 `roleService.delete` | 必须盘点角色成员、菜单、权限、数据范围的清理/级联及受影响用户；NOT_VERIFIED |
| `saveRole` | AdminServiceImpl.java:1984-1991 | 角色保存委托给 `roleService.save` | 需区分名称/排序等非授权字段与 role/status/scope/dataScope/bizScope/fieldPermissions 等授权字段；当前无字段级撤权证明，NOT_VERIFIED |
| `savePermission` | AdminServiceImpl.java:3708-3714 | 权限目录保存委托给 `permissionService.save` | 若更新权限编码、状态或语义，关联角色用户可能受影响；底层传播未证明，NOT_VERIFIED |
| `deletePermission` | AdminServiceImpl.java:3716-3722 | 删除权限委托给 `permissionService.delete` | 需核实角色权限关联删除、用户影响集合和版本/Outbox；NOT_VERIFIED |
| `deletePermissions` | AdminServiceImpl.java:3724-3731 | 批量删除权限委托给 `permissionService.deleteBatch` | 批量删除需对所有关联角色及用户集合去重并统一排序；NOT_VERIFIED |
| `updateUser` 的成员角色分支 | AdminServiceImpl.java:1340-1375 | 同一方法更新 `onevue_user` 状态，并可更新 `onevue_user_tenant.member_role` | 停用/启用与成员角色变更必须区分租户上下文和 user-global 版本；当前未见版本/Outbox 原子写入 |
| `deleteUser` / `deleteUsers` | AdminServiceImpl.java:1390-1458 | 删除租户员工、成员关系；若最后一个租户成员则删除密码历史和用户；批量入口逐个调用 `deleteUser` | 方法体未见 `@Transactional`；多条 SQL 的整体原子性不能从当前代码证明。最后成员删除、物理删除、关联清理和 tombstone 语义均待确认 |
| `saveUserDataPermissions` / `insertDataScope` | AdminServiceImpl.java:1478-1548 | 显式事务内删除旧范围并逐项插入新范围；空列表使插入流为空，删除仍执行 | 已覆盖第9/10节；仍缺同事务 auth_version + Outbox |

### 12.3 直接 SQL 写入点的额外结论

在 AdminServiceImpl 的可见源码中，本轮直接确认以下表写入：
- `onevue_user_data_scope`：先 DELETE，再按 OFFICE/COMPANY/USER/ROLE 逐项 INSERT。
- `onevue_user_role`：`replaceRoles` 先按 user_id + tenant_id DELETE，再按请求列表 INSERT；空角色列表仍会执行 DELETE。
- `onevue_user_tenant`：`addMembership` INSERT；`updateUser` 可 UPDATE member_role；`deleteUser` DELETE 当前租户成员。
- `onevue_employee`：创建/更新或删除员工档案，需与成员生命周期审查关联，但不能单独等同授权变化。

重要边界：
1. `assignRoles` 在当前方法内读取并验证请求中的新角色集合，但未先锁定、读取完整旧角色集合；`replaceRoles` 的直接 DELETE/INSERT 也未展示父角色保护锁或受影响用户版本事件。
2. `saveUserDataPermissions` 的空范围请求仍删除所有旧范围；这属于有效授权变更，不能按“没有 INSERT”当成无变更。
3. `deleteUser` 先远程撤销会话，再连续执行多条数据库语句；本轮未在该方法上看到事务注解。必须进一步确认类/调用链是否存在外层事务，不得仅凭 Mono 链式调用推断多条 SQL 原子提交。
4. `updateUser` 在 status=0 时先调用远程 Session revoke，再执行用户状态与成员角色更新；远程调用发生在数据库写入之前，数据库后续失败时会出现会话已撤销但业务状态未提交的补偿问题。它仍不能代替数据库版本/Outbox。
5. 角色菜单、角色删除、角色字段保存、权限目录删除是此前 15 项成员/权限/数据范围矩阵之外的入口面，需扩展矩阵，而不是默认由 assignRolePermissions 覆盖。

### 12.4 覆盖矩阵扩展与阻断项

新增入口组建议编号为：
- AUTHZ-WRITE-016：角色菜单替换与角色成员/权限并发。
- AUTHZ-WRITE-017：角色删除与成员/权限/数据范围清理并发。
- AUTHZ-WRITE-018：角色授权字段更新（status/scope/dataScope/bizScope/fieldPermissions）与既有会话并发。
- AUTHZ-WRITE-019：权限目录单项/批量删除与关联角色授权并发。
- AUTHZ-WRITE-020：租户成员 member_role 更新、停用与角色分配并发。
- AUTHZ-WRITE-021：deleteUser 多语句删除、最后租户成员物理删除与其他租户授权并发。

每个新增入口至少需要证明：
1. 是否改变 JWT 中的 roles/permissions、PEP 判定、数据范围或字段可见性；
2. 关联角色与完整受影响 user_id 集合如何确定；
3. 删除/级联/空集合是否仍产生授权代际变化；
4. 采用何种全局锁序，是否与 P0-P6 协议一致；
5. 同一事务是否写入 user-global auth_version + Outbox；
6. 物理删除时如何保留 Outbox 外键可用性及事件投递所需主体身份（例如先写事件再删用户、或采用无外键事件主体快照/墓碑；必须由 schema 与约束决定，不能臆定）；
7. PostgreSQL 并发与故障回滚测试是否从独立连接验证。

### 12.5 当前覆盖状态（本轮后）

| 覆盖面 | 状态 |
|---|---|
| AdminServiceImpl 中已明确的直接 SQL 写入点 | 已盘点主要路径；不是全仓库完整扫描 |
| 角色菜单/角色删除/角色保存/权限目录删除委托入口 | 已发现，底层实现 NOT_VERIFIED |
| 角色/用户/成员 Repository 及其他 Service 直接写入 | NOT_VERIFIED |
| Flyway 触发器、外键级联、数据库函数、批量导入/后台任务 | NOT_VERIFIED |
| 新增 AUTHZ-WRITE-016..021 的影响集合和锁序 | 待映射 |
| 统一 auth_version + Outbox 原子写入 | 未实现闭环 |
| 新增并发测试 | NOT_RUN |

**本轮结论：** 原有 15 项矩阵覆盖了核心角色成员、权限、数据范围和用户生命周期交错，但不能宣称已覆盖所有授权写入口。本轮确认至少还要审查角色菜单、角色删除、角色授权字段更新、权限目录删除、租户成员角色更新，以及 deleteUser 多语句原子性。必须先完成委托 Service/Repository、迁移 SQL、级联和批处理扫描，再评审是否锁序协议覆盖全仓库。没有修改 Backend 产品代码，也没有批准运行时授权行为变更。

 
## 13. RoleService / PermissionService / Repository 实现级复核（2026-12-09）

### 13.1 精确源码基线

Backend main checkout SHA：`5df7b836c9793bc510819073324b4388827a7a10`。
- `RoleServiceImpl.java`：`onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/impl/RoleServiceImpl.java`，Blob `c5834465b981d94148bfddeb8fe50ab00a3a6aa4`。
- `PermissionServiceImpl.java`：`onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/impl/PermissionServiceImpl.java`，Blob `e15a159a6090e242b16574bfb3beeae02223a7ba`。
- `RoleRepositoty.java`：`onevue-common/onevue-common-database/src/main/java/com/onevue/database/repository/RoleRepositoty.java`。
- `PermissionRepositoty.java`：`onevue-common/onevue-common-database/src/main/java/com/onevue/database/repository/PermissionRepositoty.java`。
- V290：`onevue-system/src/main/resources/db/migration/V290__auth_version_transactional_outbox.sql`，Blob `3722b4514304f70b00c0789058163e8193268d5f`。

### 13.2 已证实的父角色锁协议覆盖面

RoleServiceImpl 的 `save`、`assignMenus`、`assignPermissions`、`assignDataDepts`、`assignUsers`、`delete` 均声明 `@Transactional(transactionManager = "transactionManager")`。菜单/权限/数据范围/成员替换均调用 `requireManagedRoleForUpdate`，它使用 RoleRepository 的 `SELECT * FROM onevue_role WHERE id = :roleId FOR UPDATE` 锁定角色行。

子表写入涉及：
- `onevue_role_menu`：按 role_id 删除后插入 menu_id；
- `onevue_role_permission`：按 role_id 删除后插入 permission_code；
- `onevue_role_dept`：按 role_id + tenant_id 删除后插入 office_code；
- `onevue_user_role`：按 role_id + tenant_id 删除后插入 user_id。

因此，同一角色的这些 RoleService 写路径有共同父角色行锁，可作为服务内同角色集合变更的候选串行化点。但它不证明直接 SQL、后台任务或其他写入方遵守协议，也不证明受影响用户的 auth_version 已更新。

### 13.3 角色锁没有延伸为用户版本事件

本轮已读取的上述方法体中，没有看到对受影响用户集合的完整锁定，也没有看到调用 `UserRepository.bumpAuthVersion` 或写入 `onevue_auth_version_outbox`。

1. `assignPermissions`：先锁角色，再通过 PermissionRepository 按 permission id 排序并 `FOR UPDATE` 锁定请求权限，随后读取旧 permission codes 并替换关联行；未为该角色现有用户生成 user-global auth_version/Outbox 事件。
2. `assignMenus`：角色锁后校验菜单并替换菜单关联；未见关联用户版本事件。
3. `assignDataDepts`：角色锁后替换数据范围；未见关联用户版本事件。
4. `assignUsers`：角色锁后验证请求用户属于租户，再替换角色成员；未见完整旧+新用户集合先锁定、锁后重读、auth_version/Outbox。
5. `save`：更新角色主体字段时锁角色行；若修改 status/scope 等影响授权的字段，未见枚举关联用户并写版本事件。
6. `delete`：锁角色并拒绝仍被 `onevue_user_role` 引用的角色（count > 0 返回 ROLE-IN-USE）；无成员角色删除时，菜单/权限/数据范围关联由外键、级联还是显式清理仍待确认。

### 13.4 PermissionService 的引用保护与锁序观察

PermissionServiceImpl 的 `save`、`delete`、`deleteBatch` 均声明事务：
- 更新权限先锁 permission 行；若变更 code，统计 `onevue_role_permission` 引用，存在引用则拒绝（PERMISSION-IN-USE）。
- 删除单项先锁 permission 行，再统计角色引用；存在引用则拒绝删除。
- 批量删除先按 permission id 升序逐个锁权限并验证引用，再统一 deleteAll。
- RoleService.assignPermissions 则先锁 role 行，再通过 `findVisibleForUpdateByCodes` 按 permission id 升序锁权限行。

因此存在 Role → Permission 锁路径，以及 Permission → 引用计数查询路径。PermissionService 通过“引用存在则拒绝改码/删除”保护已分配权限，而非自动传播到所有角色用户。

本轮没有证据证明 PermissionService 会锁定引用角色行，因此不能将其宣称为全局 Role → Permission 协议的一部分。需要 PostgreSQL 双连接测试验证 `countRoleReferencesByCode` 与并发角色授权在 READ COMMITTED 下的等待后可见性、外键/唯一约束和最终状态。锁串行化是代码意图推断，尚非已验收事实。

### 13.5 锁序覆盖表

| 并发路径 | 已确认保护 | 尚缺证据 |
|---|---|---|
| 同角色 assignMenus vs assignPermissions | 共同先锁 role 行 | 用户集合锁、auth_version/Outbox |
| 同角色 assignUsers vs assignDataDepts | 共同先锁 role 行 | 旧+新成员锁及 user-global 版本事件 |
| assignPermissions vs PermissionService.delete | Role→Permission 与 Permission→引用计数 | 双连接等待、删除拒绝/分配失败最终状态 |
| PermissionService.deleteBatch | permission id 升序逐个锁 | 与多角色授权交错是否形成死锁环 |
| RoleService.delete vs assignUsers | 共同先锁 role 行 | 级联清理和删除成功后的关联残留 |
| RoleService.save vs 同角色变更 | save 锁 role 行 | 授权字段识别及成员版本事件 |

### 13.6 V290 对物理用户删除的影响

V290 中 `onevue_auth_version_outbox.user_id` 为 NOT NULL，但未声明指向 `onevue_user(id)` 的外键。这避免了 Outbox 必须随用户物理删除被外键级联删除的强制要求；但不自动解决事件主体身份、用户删除后的 Redis 投影和历史保留策略。实施契约仍需明确事件保留期、用户墓碑/删除事件、投影清理顺序及消费者对不存在用户的处理。

V290 只创建表、索引和状态约束触发器；迁移注释明确不创建消费者，也不改变授权写入行为。Schema 存在不等于生产撤权闭环。

### 13.7 下一批 PostgreSQL 验收

- PG-016：同角色 assignMenus 与 assignPermissions 双连接竞争，验证父行锁串行化和最终集合。
- PG-017：assignUsers 与 assignDataDepts 并发，验证同角色锁顺序及成员最终态。
- PG-018：assignPermissions 与 PermissionService.delete 并发，验证 permission 行锁、引用检查和唯一合法最终状态。
- PG-019：deleteBatch 多权限锁与多角色 assignPermissions 并发，验证无死锁环。
- PG-020：RoleService.delete 与 assignUsers 并发，验证 ROLE-IN-USE 与关联表残留。
- PG-021：角色 status/scope 更新后的用户版本传播；当前源码审查预计暴露版本/Outbox 缺口。
- PG-022：角色菜单/权限/数据范围/成员替换故障注入，验证关联表回滚；不得把当前缺失的 auth_version/Outbox 误报为通过。

以上测试均为 `NOT_RUN`。本节只记录静态源码证据和待验证假设；没有修改 Backend 产品代码，也没有批准运行时授权行为变更。


## 14. Repository 锁查询、数据库级联与运维 SQL 旁路复核（2026-12-09）

### 14.1 本轮证据基线

Backend main checkout SHA：`5df7b836c9793bc510819073324b4388827a7a10`。本轮通过 Git tree 和原始文件再次读取以下文件：

| 文件 | Blob SHA | 直接复核范围 |
|---|---|---|
| `RoleRepositoty.java` | `e6e8a2e77661fa4f487ab6984e40d969ad1971ee` | 421 行，角色/菜单/权限/成员/机构关系 SQL |
| `PermissionRepositoty.java` | `c33e1cac6b3147f492ffc7ee527878b6a33f7d6f` | 155 行，权限锁、引用统计、权限查询 |
| `doc/script/db/onevue.sql` | `a046e5d82e9092f6228742677f9f78cad9c6c32c` | 初始表结构与旧 FK 形态 |
| `doc/sql/onevue-permissions-catalog.sql` | `d067edca5db52e78f1fad24cd9865257ab47f092` | 权限目录和角色权限种子 SQL |
| `doc/sql/onevue-permissions-system.sql` | `4cf86c0e2c0e2c2d583c1522feaa38c0dbb33605` | 系统权限及 ADMIN 角色授权种子 SQL |
| `doc/sql/onevue-user-role-tenant-upgrade.sql` | `93656818dd597b158b9de20a12feb436854ca17a` | 租户成员迁移、外键和级联 |
| `doc/sql/onevue-role-dept.sql` | `393d07efd07be1a094c6bebccf9bfce5972d3b04` | 角色机构范围 FK |

### 14.2 Repository 层直接写 SQL 与锁查询的实际边界

RoleRepositoty 中直接提供：
- 角色父行锁：`findByIdForUpdate`，SQL 为 `SELECT * FROM onevue_role WHERE id = :roleId FOR UPDATE`。
- 角色菜单关系：`deleteRoleMenus` / `insertRoleMenu`，按 role_id 删除并逐条插入。
- 角色权限关系：`deleteRolePermissions` / `insertRolePermission`，按 role_id 删除并逐条插入。
- 角色机构范围：`deleteRoleDepts` / `insertRoleDept`，按 role_id + tenant_id 删除并逐条插入。
- 角色成员关系：`deleteRoleUsers` / `insertRoleUser`，按 role_id + tenant_id 删除并逐条插入。
- 角色成员读取：`findUserIdsByRoleId`，普通 SELECT，不带 FOR UPDATE。
- 目标成员验证：`findExistingUserIdsInTenant`，按 user_id 排序并 `FOR UPDATE OF ut, u`，锁定 `onevue_user_tenant` 与 `onevue_user` 行。

这进一步确认：当前服务可以先锁 role，再锁请求目标用户的 membership/user 行；但 `findExistingUserIdsInTenant` 只接收请求中的 userIds，不能代替读取并锁定旧成员集合。旧成员被删除或从角色中移除时，必须另外显式锁定完整旧+新集合，且锁后重读关系。普通 `findUserIdsByRoleId` 不具备行锁保护。

PermissionRepositoty 中：
- `findByIdForUpdate` 对单权限行加锁；
- `findVisibleForUpdateByCodes` 按权限 id 排序并 `FOR UPDATE`；
- `countRoleReferencesByCode` 对 `onevue_role_permission` 做普通 COUNT，不锁引用关系行，也不锁引用角色行。

因此 PermissionService 的“先锁 permission、再 COUNT 引用”仍须在 PostgreSQL 双连接环境验证竞态。COUNT 本身不是对未来新增引用的谓词锁；不能只依据方法注释宣称引用检查与新授权关系完全串行化。唯一约束、外键和锁等待后的语句快照共同决定最终结果，必须用可重复屏障测试证明。

### 14.3 数据库级联带来的授权事件缺口

本轮核对到租户升级 SQL：
- `onevue_user_role` 增加 `tenant_id NOT NULL`；
- 新增复合外键 `(user_id, tenant_id) REFERENCES onevue_user_tenant(user_id, tenant_id) ON DELETE CASCADE`；
- `onevue_user_role` 增加 `UNIQUE(user_id, role_id, tenant_id)`；
- 因而删除 `onevue_user_tenant` 成员关系时，数据库会自动删除该成员在该租户下的角色分配。

这意味着 `deleteUser` 或任何直接删除 `onevue_user_tenant` 的路径，即使没有显式调用 `deleteRoleUsers`，也可能通过 FK 级联移除角色授权。级联 SQL 不会自动调用 Java Service，也不会自动写 auth_version/Outbox。必须把“租户成员删除 → user_role 级联删除 → user-global 版本事件”作为一个原子业务边界评审。

`onevue_role_dept` DDL 声明 role_id 与 tenant_id 外键均为 ON DELETE CASCADE；角色删除或租户删除会清理该表关系，但数据库级联本身同样不会生成每个受影响用户的版本事件。角色删除当前 Service 对仍有成员的角色返回 ROLE-IN-USE，仍需覆盖并发成员变更及绕过 Service 的直接 SQL。

初始 `doc/script/db/onevue.sql` 中旧版 `onevue_user_role` 仅有 user_id + role_id 唯一约束，并对 user/role 使用 ON DELETE CASCADE；该文件是历史初始结构。当前租户升级脚本把成员外键改为复合 membership 外键。部署现状必须以目标数据库实际 Flyway/运维迁移历史和 `pg_constraint` 为准，不能把旧 bootstrap DDL 当成当前线上约束。

### 14.4 运维/种子 SQL 是 Service 之外的授权写入方

本轮确认仓库至少有两份可执行 SQL 脚本直接向 `onevue_role_permission` 插入权限关系：
- `doc/sql/onevue-permissions-catalog.sql`：在事务中补充权限目录，并向 GLOBAL ADMIN 与 TENANT tenantAdmin 角色插入角色权限关系。
- `doc/sql/onevue-permissions-system.sql`：在事务中补充系统权限目录，并向 GLOBAL ADMIN 角色插入角色权限关系。

这些脚本的 DML 不经过 RoleService 的父角色锁，也不经过任何业务 Service 的 auth_version bump + Outbox 契约。虽然它们属于人工/运维种子 SQL，而非在线 API，但只要允许在运行环境执行，就属于授权状态写入通道。必须明确分类：
1. 仅全新环境初始化、尚未有活跃用户/会话时执行；或
2. 作为受控在线变更流程执行，必须锁定受影响角色/用户并同事务写 user-global auth_version + Outbox；或
3. 明确禁止在已运行环境直接执行，改由受控 Service/迁移工具处理。

不能以“SQL 文件只是 seed”默认为生产环境没有风险；执行权限、发布手册和数据库审计需要形成可验证约束。

### 14.5 新增阻断项 AUTHZ-WRITE-022..025

- AUTHZ-WRITE-022：租户成员删除触发 `onevue_user_role` FK CASCADE，级联前后 user-global auth_version + Outbox 的同事务语义。
- AUTHZ-WRITE-023：`onevue_role_dept` 角色/租户删除级联与受影响用户集合版本传播。
- AUTHZ-WRITE-024：`onevue-permissions-catalog.sql` / `onevue-permissions-system.sql` 等人工种子 SQL 直接授予角色权限的发布治理。
- AUTHZ-WRITE-025：PermissionRepository 普通 COUNT 引用检查与并发新授权插入的 PostgreSQL 可见性/唯一约束/死锁证明。

### 14.6 新增 PostgreSQL 验收项

- PG-023：删除 user_tenant 成员并验证 user_role FK CASCADE；在当前实现中确认不会误报 Outbox 已写入，待未来集成后断言成员删除、级联和 Outbox 同事务提交/回滚。
- PG-024：RoleService.delete 与 role_dept FK CASCADE 并发，独立连接核对菜单/权限/机构关联残留和用户版本事件。
- PG-025：权限 seed SQL 重复执行与 Service 并发变更，验证唯一约束、事务原子性及运维执行策略；生产执行必须纳入受控授权变更。
- PG-026：PermissionService.delete 与 RoleService.assignPermissions 交错，设置双连接屏障，确认权限锁等待后引用 COUNT 的快照行为、失败码和最终关联；覆盖权限编码租户唯一键 `(tenant_id, code)`，不能假定 code 在所有租户全局唯一。
- PG-027：旧 bootstrap schema 与 tenant upgrade 后 schema 的约束差异验证，使用 `pg_constraint` / `pg_indexes` 读取真实数据库定义，不以 SQL 文件静态内容替代部署事实。

上述新增测试全部 `NOT_RUN`。本轮尚未连接真实 PostgreSQL 实例，也没有读取生产数据库的 `pg_constraint`；级联结论仅针对已审查 SQL 文件中明确声明的 FK，部署是否已执行该升级脚本仍 NOT_VERIFIED。

### 14.7 本轮结论

审计范围已从 Service 直接写入扩展至 Repository SQL、FK 级联和运维 seed DML。当前最大的覆盖缺口是：**数据库级联和人工 SQL 可改变授权状态，却不会自动产生 user-global auth_version + Outbox 事件。** 这是运行时撤权设计必须覆盖的写入边界。没有修改 Backend 产品代码，没有执行新测试，没有批准授权运行时行为变更。


## 15. 全仓库授权 SQL 通道扩展与既有 PostgreSQL 测试覆盖校准（2026-12-09）

### 15.1 审计范围

Backend 基线仍为 `5df7b836c9793bc510819073324b4388827a7a10`。本轮读取完整 Git tree（3052 个文件，tree API `truncated=false`），筛选 SQL、Java Repository/Service、Flyway 迁移及 PostgreSQL IT，逐文件检查授权表 INSERT/UPDATE/DELETE。当前仓库没有传统 MyBatis Mapper XML；关键写入主要位于 R2DBC Repository 注解、Service/DatabaseClient 和 SQL 文件。本结论是当前仓库静态审计，不代表目标部署数据库状态，也不宣称已穷尽所有动态 SQL。

### 15.2 新发现的人工/运维 SQL 授权入口

| 文件 | Blob SHA | DML |
|---|---|---|
| `doc/sql/onevue-permissions-tenant-admin.sql` | `854b1c9ad203afb4d74d45c292051e0c077424d9` | INSERT role、user_role、role_permission、role_menu |
| `doc/sql/seed_member_role_baseline_menus.sql` | `f4e6c7d0a629a331bef734b23b2f54eb1e8314d5` | DELETE + INSERT role_menu |
| `doc/sql/seed_menu_list_permission_all_roles.sql` | `78308ba3908e36d3f6b123a3ec6d65638598865f` | 向非 member 角色 INSERT role_permission（文件注明仅开发/测试库） |
| `doc/sql/ai_studio_template_permissions_grant.sql` | `9baf0f92669cf1b74ae645fd4ce54d5e1923f156` | 按 tenant_id + role_name 批量 INSERT role_permission，明确提供 psql 人工授予方式 |
| `doc/sql/onevue-bpm-definition-permissions.sql` | `e45fa23954d1c1cdc90a52eb0ce71d5c4249d125` | INSERT permission + role_permission |
| `doc/sql/onevue-bpm-form-permissions.sql` | `c8e63f6e8a299528ec3dd83e23a7977588dd7811` | INSERT permission + role_permission |
| `doc/sql/onevue-bpm-permissions.sql` | `3886782f4faf6ef4506be7183c799221ec086e16` | INSERT permission |
| `doc/sql/onevue-bpm-script-permissions.sql` | `c3f892b1c38c2ad9e096a892797f78223c99ac49` | INSERT permission + role_permission |
| `doc/sql/onevue-employee-crud-permissions.sql` | `2ac3912ecda54983f5d06d92f62c8689a91ce85f` | INSERT permission + role_permission |
| `doc/sql/onevue-file-authz.sql` | `0ea51a37c21a5168617c71d36490a6536c2f8add` | INSERT permission + role_permission |
| `doc/sql/onevue-file-tenant-authz.sql` | `026fc74a6125b83f8c892ab301ebcce8456283de` | INSERT role_permission |
| `doc/sql/onevue-menu-user-audit.sql` | `dbfc18e9a3d228b3c88a4f29c20b1fd83463d16d` | INSERT role_menu |
| `doc/sql/onevue-admin-seed.sql` | `1453d248c172f487cf3b42f6a97ff74a05db56b8` | INSERT demo roles/users/user_role；文件声明仅本地/演示环境，user_role 示例为旧二列形态 |

上一节已记录的 `onevue-permissions-catalog.sql`、`onevue-permissions-system.sql` 继续纳入同一治理清单。

分类要求：
- 明确标注仅开发/测试/演示的脚本属于发布误用防护，不直接等同于线上正在执行。
- `onevue-permissions-tenant-admin.sql` 与 `ai_studio_template_permissions_grant.sql` 面向指定租户/角色执行真实授权动作，必须登记执行审批、操作者、目标租户/角色、前后差异和回滚记录。
- 若允许在已有活跃会话的环境执行人工 SQL，必须提供与 Service 等价的受影响用户计算和版本事件机制；否则必须限定初始化/停机维护窗口并留存验证证据。

### 15.3 Flyway 迁移也是授权写入者

本轮检查权限/角色/授权命名的 Flyway 迁移，确认以下代表性迁移存在直接授权 DML：

| 迁移 | Blob SHA | DML |
|---|---|---|
| V109 `ai_studio_provider_execution_cancel_permission` | `a6756c08b50074c6e601f21302266d58a54b0105` | INSERT permission |
| V120 `ai_studio_execution_read_role` | `16eea89e10451034c39eabc18833a38404dcdaf0` | INSERT role_permission |
| V124 `ai_studio_model_inventory_permissions` | `bbc4a07518d72f01ea9cd8e7c5e533e15916f072` | INSERT role_permission |
| V144 `ai_studio_workflow_template_permissions` | `634a260485263cc00b1ed82582c04ce9f4cb8f6a` | INSERT permission + role_permission |
| V145 `ai_studio_workflow_template_permissions_existing_roles` | `ca34c3105e64d7792d84044d9e3ce9e430b46cdb` | INSERT role_permission |
| V146 `ai_studio_admin_all_permissions` | `1657b170767c6cec753afaeeb43460dba05e22ff` | INSERT role_permission |
| V186 `ai_studio_execution_read_permission` | `d03acfca5464395a15eb2300383c9de0f3d0a823` | INSERT permission + role_permission |
| V187 `file_read_permission_for_admin` | `2aa0016a91ef5f84748962a9f72dcc1ab6b0ea37` | INSERT permission + role_permission |
| V207 `ai_dev_workspace_provision_permission` | `0a54b10a69090c84744df86b99dc1e88ab9a5661` | INSERT/UPDATE permission、DELETE + INSERT role_permission |
| V230 `ai_dev_test_execution_grant_permissions` | `6f6511885cdc674f6865c1b8fd432dcce711cb23` | INSERT/UPDATE permission、DELETE + INSERT role_permission |
| V233 `ai_dev_mcp_tool_grants_and_audit` | `d44cf5236122220eecf72dae40c94a1b8f081bf4` | INSERT/UPDATE permission、DELETE + INSERT role_permission |
| V238 `normalize_dynamic_model_provider_permissions` | `5cc8d7e16a28035a668b021f3cae7254588bd16a` | UPDATE permission、DELETE + INSERT role_permission |
| V239 `ai_dev_patch_approval_grant_lifecycle` | `c7b8b32524160aa72e9cafd102b18f190c6e2dfb` | INSERT/UPDATE permission、DELETE + INSERT role_permission |
| V259 `ai_dev_worker_reconciliation_permissions` | `c69b3b219c651f6affb063d5bc2a254b008ee8b3` | INSERT/UPDATE permission、DELETE + INSERT role_permission |
| V260 `ai_dev_worker_stage_dispatch_permission` | `37662c34349ddfd26655288522209abc1de678af` | INSERT/UPDATE permission、DELETE + INSERT role_permission |
| V262 `ai_studio_execution_version_marker_permissions` | `5b4ba4978a9f8e32974486449c2e775dfa8fe5` | INSERT/UPDATE permission、INSERT role_permission |
| V272 `ai_local_environment_scan_permissions` | `4e76c6369f31b6a7ab07ffe5760c8009de49a03a` | INSERT/UPDATE permission、DELETE + INSERT role_permission |

Flyway 与人工在线 SQL 不应混为一谈：迁移通常在应用部署/升级阶段执行，但可能运行在已有用户、角色和活跃会话的数据库上。每个迁移必须声明它是纯权限目录新增，还是改变现有角色有效权限；是否删除/替换授权；影响哪些 GLOBAL/TENANT 角色；如何计算角色成员；是否需要对每个受影响用户按 user-global 语义递增 auth_version 并写同事务 Outbox。若无法安全计算影响用户，必须明确维护窗口、强制会话失效/缓存清理策略和验证证据。不能简单给所有迁移一律 bump，也不能假设 Flyway 变更不影响线上会话。

### 15.4 既有 PostgreSQL IT 覆盖校准，避免重复测试

Backend main 已包含：
- `PermissionRepositoryLockingPostgresIT`（282 行、2 个测试）：GLOBAL/TENANT 权限行锁查询范围与状态过滤；两个独立连接对同一 permission 行 FOR UPDATE 等待。
- `RoleRepositoryUserScopePostgresIT`（455 行、4 个测试）：用户集合租户/状态过滤、角色用户关联替换失败回滚、同一 role 父行锁下并发 assignUsers 等待。
- `RoleRepositoryOfficeScopePostgresIT`（100 行、1 个测试）：机构编码集合参数和租户/状态过滤。

因此，不重复创建同一 permission 行锁或同一 role 父行锁的基础用例。既有测试尚未覆盖：
1. PermissionService.delete/deleteBatch 权限行锁 + 普通引用 COUNT，与 RoleService.assignPermissions（先锁角色、再锁权限、后插入 role_permission）的跨 Service 双连接交错。
2. AdminService.assignRoles/replaceRoles 的 user_role 直接 DELETE + INSERT 与 RoleService.assignUsers、deleteUser/租户成员 FK CASCADE 的交错。
3. AdminService 旧成员集合锁定与成员快照漂移。
4. Flyway/人工 SQL 绕过 Service 锁和事件协议。
5. 授权写入与 user-global auth_version + Outbox 同事务断言。

源码中存在测试不代表本轮执行；某个历史 CI Job 是否运行这些类必须由其命令和报告证明。本轮未重新执行 PostgreSQL。

### 15.5 认证版本递增入口与授权写入连接缺口

`UserRepository.bumpAuthVersion` 只执行 `UPDATE onevue_user SET auth_version = auth_version + 1 WHERE id = :id`；`UserServiceImpl.bumpAuthVersion` 仅转调 Repository，不包含 Outbox insert。

本轮读取的 `AdminServiceImpl`、`RoleServiceImpl`、`PermissionServiceImpl` 中，未发现重点授权写入路径调用该 bump 方法或将写入与 `AuthVersionOutboxRepository` 绑定在同一事务。限定为已审查的关键实现，不扩大为全仓库无调用结论。

- `AdminServiceImpl.assignRoles` 普通 SELECT 角色范围，`replaceRoles` 直接 DELETE 当前 user_id + tenant_id 的 user_role 后逐条 INSERT；无显式用户/成员/旧新角色锁，无版本递增。
- `AdminServiceImpl.deleteUser` 先 sessionRevoker，再删 employee、user_tenant；sessionRevoker 成功不等于 PostgreSQL auth_version + Outbox 已同事务提交。
- `AdminServiceImpl.saveUserDataPermissions` 有事务保证数据范围替换原子性，但未写 auth_version + Outbox。
- `RoleServiceImpl` 的角色父行锁只保护其自身关联写入，不自动传播受影响用户版本。
- `PermissionServiceImpl` 引用检查为普通 COUNT，未写 Outbox。

### 15.6 新增写入口分类 AUTHZ-WRITE-026..030

- AUTHZ-WRITE-026：人工 SQL 批量授权（tenant-admin、AI Studio 模板、BPM、Employee、File）的执行者/目标角色/租户审计与版本事件或维护窗口策略。
- AUTHZ-WRITE-027：菜单授权脚本直接 DELETE/INSERT role_menu，必须纳入授权差异和用户影响集。
- AUTHZ-WRITE-028：Flyway 迁移直接变更 permission / role_permission 的升级契约，区分目录新增与有效授权改变。
- AUTHZ-WRITE-029：AdminService.assignRoles/replaceRoles 直接替换 user_role 的锁序、成员快照与 user-global 版本事件。
- AUTHZ-WRITE-030：UserRepository/UserService 的 auth_version bump 不等于 Outbox 原子写入，需统一事务契约。

### 15.7 新增 PostgreSQL 验收项与去重规则

- PG-028：PermissionService.delete 与 RoleService.assignPermissions 跨 Service 两连接交错；验证锁等待、引用 COUNT 的 READ COMMITTED 快照、最终关系、回滚与错误码。
- PG-029：AdminService.assignRoles 与 RoleService.assignUsers 并发，覆盖同用户多角色、空集合替换、角色删除和锁序。
- PG-030：AdminService.deleteUser 与并发 assignRoles/assignUsers，验证 user_tenant 删除、user_role CASCADE、物理删除和 Outbox 同事务行为。
- PG-031：Flyway V207/V230/V233/V238/V239/V259/V260/V262/V272 迁移前后有效角色权限差异与受影响用户版本事件。
- PG-032：tenant-admin、AI Studio grant、menu baseline 等人工 SQL 执行前后角色/权限/菜单快照、执行审计与回滚。
- PG-033：GLOBAL role 权限变化跨租户影响用户集，按 user_id 去重、固定顺序锁定并逐个递增 user-global auth_version，验证 Outbox 唯一约束无丢失。

PG-016/018/019/020 已覆盖的同一父行锁、同一权限行锁和基础等待场景不重复执行；PG-028..030 聚焦跨 Service、真实 AdminService 和数据库级联缺口。PG-028..033 全部 `NOT_RUN`。

### 15.8 本轮结论与限制

授权写入通道进一步划分为在线 Service、数据库 FK 级联、人工/运维 SQL、Flyway 部署迁移、测试 Fixture。新发现的核心遗漏是部署迁移和人工批量授权也会改变有效权限，必须声明执行阶段、影响用户集合与版本失效策略。

本轮只更新 Code History 审计 Draft；未修改 Backend 产品代码、Flyway 文件、运维脚本或运行时授权行为。未连接 PostgreSQL，未验证目标部署 migration history/pg_constraint，未执行新增 PG-028..033。新增测试为 `NOT_RUN`，生产迁移执行状态为 `NOT_VERIFIED`。


## 16. user-global 撤权影响用户集算法与锁序准入门禁（2026-12-09）

### 16.1 真实 schema / Repository 依据

审计基线仍为 Backend main `5df7b836c9793bc510819073324b4388827a7a10`。本节依据以下文件的精确 Git blob：

| 文件 | Blob SHA | 关键事实 |
|---|---|---|
| `V290__auth_version_transactional_outbox.sql` | `3722b4514304f70b00c0789058163e8193268d5f` | Outbox user_id NOT NULL；无 user 外键；唯一约束 `(user_id, auth_version)`；tenant_id 只是触发租户审计信息；支持 USER_DELETION 等事件 |
| `UserRepository.java` | `aa7247f48f9b9a04990569100fcbb8ebcd207c8e` | `bumpAuthVersion` 只执行 user.auth_version + 1 |
| `RoleRepositoty.java` | `e6e8a2e77661fa4f487ab6984e40d969ad1971ee` | role_permission、role_menu、role_dept、user_role 写入口；按 role_id/tenant_id 查询成员 |
| `PermissionRepositoty.java` | `c33e1cac6b3147f492ffc7ee527878b6a33f7d6f` | permission 行 FOR UPDATE；role_permission 引用计数为普通 COUNT |
| `RoleServiceImpl.java` | `c5834465b981d94148bfddeb8fe50ab00a3a6aa4` | 角色父行锁后替换菜单、权限、机构、成员关系 |
| `PermissionServiceImpl.java` | `e15a159a6090e242b16574bfb3beeae02223a7ba` | 权限行锁、引用检查、删除/批量删除 |
| `UserServiceImpl.java` | `0f5bc9abc845b5cbfc0d322a8b71d01c311dbe15` | bumpAuthVersion 仅转调 Repository |
| `AdminServiceImpl.java` | `83ceb3835b87ab023fe4b0fc9cc1d5fea7fef0d1` | assignRoles/replaceRoles 直接替换 user_role；deleteUser 删除 user_tenant 并可能继续物理删除用户 |

V290 未建立 outbox.user_id 到 onevue_user.id 的外键。因此用户删除后仍可保留撤权事件，但也意味着消费者不能假设事件关联用户行一定存在。该行为需要被明确设计为删除墓碑投影，而不是由外键级联清理事件。

### 16.2 影响用户集的来源定义

user-global auth_version 的受影响集合必须按 `user_id` 去重，而不能按 `(tenant_id, user_id)` 去重。tenant_id 不改变版本作用域。

| 变更种类 | 候选受影响用户集 | 必须纳入的边界 |
|---|---|---|
| ROLE_PERMISSION | 变更前后该 role 的全部 user_role 成员 | GLOBAL role 可在多个 tenant_id 下拥有成员；同一用户可能经多个租户/角色重复出现 |
| ROLE_DATA_SCOPE / ROLE_FIELD_SCOPE | 变更前后该 role 的全部成员 | 角色范围、字段权限改变会改变已有用户的数据可见性 |
| ROLE_MEMBERSHIP / assignUsers | 变更前后该 role 的成员并集 | 旧成员被移除、新成员被加入，二者都要失效 |
| USER_ROLE_ASSIGNMENT | 目标用户自身 | 必须对比旧角色集合与新角色集合；空集合代表清空，不是 no-op |
| USER_DATA_SCOPE | 目标用户自身 | 旧/新范围集合变化都应纳入；仅顺序变化或规范化后无语义差异不应误判 |
| TENANT_MEMBERSHIP | 目标 user_id | 停用/移除成员关系会影响租户上下文；user-global 版本仍只递增该用户一次 |
| USER_STATUS / USER_DELETION | 目标 user_id | 删除前必须形成持久撤权墓碑事件；不能依赖被删除的 user 行供消费者查询 |
| Permission catalog | 通过变更前后 role_permission 关系反查角色，再反查成员 | 仅描述/展示元数据变化不必然是授权变化；code、status、deleted、scope 等影响有效授权时才进入差异集 |
| Menu assignment | 暂不自动等同于 API 授权撤权 | 若菜单只是导航数据，应使用菜单缓存失效；若菜单参与服务端授权判定，必须证明该关系到 PDP/PEP 的执行链后再纳入 auth_version |

查询候选集时，不能只筛 `onevue_user_tenant.status=1` 或 `onevue_user.status=1`。停用用户虽当前不能登录，但可能重新启用；若其授权关系已改变，未来重新启用前必须持有新版本。因此建议默认按所有仍存在的 user_id 计算（是否排除软删除用户须与 USER_DELETION 生命周期统一定义），再按 user_id 去重。

### 16.3 变更前后集合并集，而非仅查询变更后成员

对 role 级别变更，影响集定义为：

`AffectedUsers = DISTINCT(UsersBefore ∪ UsersAfter)`

只读取变更后的 user_role 会漏掉刚被移除的成员；只读取变更前集合会漏掉新成员。对角色删除、批量权限关系替换、Flyway DELETE+INSERT、人工 SQL 同样适用。

对用户角色替换：

`AffectedUsers = {userId} if Normalize(oldRoleIds) != Normalize(newRoleIds), otherwise ∅`

对用户数据范围：

`AffectedUsers = {userId} if Canonicalize(oldScopes) != Canonicalize(newScopes), otherwise ∅`

Canonicalize 必须定义去重、排序、空值/空集合语义；不能把空集合当作“未提供”而跳过清理。实际数据修改、版本递增和 Outbox insert 必须处于同一 PostgreSQL 事务；任一环节失败全部回滚。

### 16.4 GLOBAL role 与多租户用户的去重规则

`onevue_user_role` 带有 tenant_id，即使角色本身为 GLOBAL，成员关系仍按租户上下文存储。GLOBAL role 权限发生一次变更时：
1. 先确定该 role 在所有租户的 user_role 成员关系；
2. 将所有租户的 user_id 合并并 DISTINCT；
3. 同一用户即使在多个租户/多个受影响角色中出现，本次事务按 user_id 只形成一次撤权版本更新；
4. 对每个 user_id 递增一次 user-global auth_version；
5. Outbox 的 tenant_id 只表达触发租户审计上下文。若本次变更是平台级/跨多个租户的统一变更，不能随意选取其中一个租户伪装成唯一触发租户；建议明确 null 代表平台级/跨租户变更，或在后续事件模型中另设触发范围字段。该语义需评审确认，不改变现有 V290 字段含义。

### 16.5 V290 单版本唯一约束带来的事件聚合决策

V290 约束 `UNIQUE(user_id, auth_version)`，意味着同一用户同一版本不能插入多条不同 event_type 的事件。一次业务事务中，一个用户可能同时受到多个角色/权限变更影响，因此实现前必须明确聚合策略：

- 推荐评审方向：同一用户、同一事务只递增一次版本，写一条 Outbox；event_type 选择统一的授权变更类型（当前枚举没有通用 AUTHORIZATION_CHANGED），aggregate_key 使用稳定、可审计的规范化变更集合标识。
- 备选方向：一次事务按原因多次递增版本、每个版本写一条事件；必须论证版本跳跃对 Gateway/Redis CAS、审计和重试没有负面影响。
- 不允许：相同 user_id/auth_version 插入多条事件后依赖唯一约束碰撞；也不允许吞掉冲突后仍宣称投影成功。

建议新增通用事件类型前先检查所有消费者/Schema 枚举兼容性；A2 Worker 不应擅自扩展枚举，A3 投影也不能从事件顺序推断缺失的授权原因。

### 16.6 并发锁序目前不能直接冻结

当前代码存在一个必须先解决的锁序冲突：
- RoleService.assignUsers 路径先锁 role 父行，再通过 `findExistingUserIdsInTenant` 锁定 user_tenant 与 user 行（按 user_id 排序）。
- AdminService.assignRoles 路径先校验/读取目标 user，再读取角色集合，随后 `replaceRoles` 替换 user_role；当前实现尚未证明其与 RoleService 成员变更遵守同一父行锁协议。
- 若简单规定 AdminService 先锁 user、RoleService 先锁 role，就可能形成 role→user 与 user→role 的环路。
- 若只锁当前已知成员，成员集合在等待期间可能变化；PostgreSQL READ COMMITTED 的 SELECT FOR UPDATE 不会锁住尚不存在的未来关联行。

因此不能在此阶段声称“统一按 user_id 排序即可避免死锁”。实施前必须选定一个全局、可被所有写入者遵守的锁层级，并证明：
1. 旧/新角色候选集合在锁定后重新读取且稳定；
2. 多角色、多用户集合按同一确定顺序锁定；
3. 角色成员写入、用户角色替换、用户删除/租户移除、权限关系替换不会形成循环等待；
4. 旁路 SQL、Flyway、批量导入有同等维护窗口或互斥机制；
5. 发生死锁/序列化失败时，重试的是完整事务及其快照计算，不是只重试最后一条 INSERT。

候选方案包括：统一的授权变更协调器按聚合根收集锁集合后统一锁定；或采用明确的 per-user 授权变更串行化机制并改造所有角色成员写者。两者都需要以真实 PostgreSQL 双连接测试证明，当前仅作为 Draft 方案，不选定、不实施。

### 16.7 新增验收矩阵 PG-034..039

- PG-034：GLOBAL role 跨多个租户的权限变更，同一 user_id 多租户重复成员时只递增一次 auth_version，Outbox 恰好一条。
- PG-035：ROLE_MEMBERSHIP 替换前后成员并集；覆盖被移除用户、新增用户、停用用户、空集合及中途失败回滚。
- PG-036：AdminService.assignRoles 与 RoleService.assignUsers 同用户/不同角色交错；证明最终成员集合和用户角色集合无丢失更新、无死锁。
- PG-037：deleteUser / tenant membership delete 与 RoleService.assignUsers、AdminService.assignRoles 并发；验证 FK CASCADE、用户物理删除和 USER_DELETION 墓碑 Outbox。
- PG-038：同一事务多个角色/权限变更影响同一 user_id；验证选定的“一用户一版本一事件”聚合策略和唯一约束。
- PG-039：Flyway/人工 SQL 对 GLOBAL role 的授权变更，变更前后用户集并集、平台级 tenant_id 审计语义和回滚完整性。

以上 PG-034..039 全部 `NOT_RUN`。既有 PG-016..033 的测试定义不因此变为已执行。

### 16.8 评审结论与实施边界

本节形成 user-global 撤权影响集与事件聚合 Draft。当前可冻结的是数据语义：受影响集合按 user_id 去重；角色级变更取变更前后成员并集；GLOBAL role 必须跨租户计算；版本递增与 Outbox insert 必须与授权关系变更处于同一事务；用户删除事件必须支持 user 行已不存在的墓碑语义。

当前不可冻结的是具体锁层级、事件聚合类型和跨租户 tenant_id 的最终表达。这三项需并发矩阵评审后再决定。没有得到用户明确批准前，不修改 Backend 授权写入路径、锁序、事件枚举、V290 schema 或 Gateway 撤权行为。

本轮只增加 Code History Draft；未运行 PostgreSQL、未执行 PG-034..039，全部 `NOT_RUN`；未做本地 Maven/Redis 验证。


## 17. PG-034..039 可执行测试协议与确定性并发编排（2026-12-09）

### 17.1 现有测试设施可复用项

Backend main 中已读取的 `PermissionRepositoryLockingPostgresIT` 使用真实 R2DBC PostgreSQL、独立连接池、`TransactionalOperator`、两个 Executor 任务、CountDownLatch，并通过 `pg_stat_activity.wait_event_type='Lock'` 证明第二连接确实阻塞，而不是仅凭线程启动顺序推断竞争。它的并发用例连接池 maxSize=3，临时 schema 使用随机 UUID 隔离，finally 释放 latch、关闭 executor、DROP schema、dispose pool。

`RoleRepositoryUserScopePostgresIT` 已覆盖角色用户集合过滤、替换失败回滚及同一 role 父行锁竞争。新测试应复用其 IntegrationTestEnvironment 连接配置和事务边界，但每个竞争参与者必须使用独立 PostgreSQL connection/transaction；不可在一个连接上串行执行两段 SQL 伪装并发。

测试执行约束：
- 所有对象放在随机 schema；每个事务执行 `SET LOCAL search_path`，禁止共享公共表/固定测试用户。
- 竞争池至少有 3 个连接（两个业务事务 + 一个观测连接），不可沿用简单 Repository 测试 maxSize=1。
- 用 CountDownLatch/CyclicBarrier 控制先后阶段；通过 `pg_stat_activity` 的 application_name、wait_event_type、wait_event 证明数据库真实等待。
- 每个事务设置 statement_timeout / lock_timeout 的测试级保护；超时需作为失败证据，不能被吞掉后继续。
- finally 必须释放全部等待信号、等待任务终止、回滚/清理 schema、关闭连接池；失败场景也要断言没有遗留连接/锁。
- 不允许只用 Thread.sleep 推断竞态成立；短轮询 pg_stat_activity 只用于观察已经提交到数据库的等待状态。
- 所有测试使用真实 PostgreSQL，不使用 H2 代替锁、FK CASCADE 或 READ COMMITTED 行为。

### 17.2 PG-034：GLOBAL role 跨租户用户集去重

**Fixture：** 建立一个 GLOBAL role，租户 7 和 8 的 user_role 各有成员；同一个 user_id 同时出现在两个租户，另有仅租户 7、仅租户 8 的用户。创建两条可区分的 role_permission 前后状态。

**事务序列：**
1. T1 开始，读取变更前成员快照，不能过滤 status=0 用户。
2. T1 锁定目标授权聚合及受影响用户，按最终批准锁序执行。
3. T1 修改 role_permission。
4. T1 对 DISTINCT user_id 各递增一次 auth_version，并为每人写一条唯一 Outbox。
5. T1 提交。
6. T2 查询用户版本和事件，核对跨租户重复成员只有一个版本增量。

**断言：**
- 受影响集合严格等于变更前后成员 user_id 并集；
- 同一 user_id 即使跨租户重复关联也只 bump 一次；
- 每个受影响 user_id 的版本增量与 Outbox 一一对应；
- 非成员用户无版本变化；
- 任意事件 insert 失败则 role_permission、所有用户版本和 Outbox 全部回滚。

**隔离重点：** GLOBAL role 的 tenant_id 语义必须是 NULL/平台级触发信息，不得把其中一个成员租户冒充为全局变更唯一租户。当前 schema 对 tenant_id nullable；测试先验证拟定值与审计消费者兼容，不能自行改变字段含义。

### 17.3 PG-035：角色成员替换的前后集合并集

**Fixture：** role R 初始成员 A、B、停用用户 C；请求新成员 B、D。覆盖空集合请求和中途插入失败两个独立子场景。

**断言：**
- 有效变更时影响集合 A、B、C、D（按 user_id 去重），而不是仅新成员 B、D；
- 停用成员 C 不能因当前 status=0 被漏掉；
- 空集合语义为删除全部旧成员，旧成员都要递增版本并写事件；
- 规范化后新旧集合相同则不产生无意义版本递增；
- 第 N 个成员 insert 或 Outbox insert 故障时，全部成员关系、auth_version 和 Outbox 回滚到原状态。

### 17.4 PG-036：AdminService.assignRoles 与 RoleService.assignUsers 交错

该测试必须调用真实 Service bean/事务代理，不能只复制 SQL。通过两个线程分别执行：
- T1：用户 U 替换角色集合（旧角色 R1 → 新角色 R2）；
- T2：角色 R1 或 R2 替换成员集合（包含 U 与另一用户 V）。

使用可控数据库锁点形成两种相反的竞争次序，并在每种次序下验证：
- PostgreSQL 未发生 deadlock（SQLSTATE 40P01）；
- 若设计允许某事务因明确的锁超时/序列化冲突失败，必须完整重试整个业务事务，而不是只重试最后一条 INSERT；
- 最终 user_role 与 user_role membership 的双向关系满足业务操作的线性化顺序，不出现只在一个方向存在的幽灵关系；
- 所有旧/新受影响用户恰好 bump 一次，Outbox 无缺失、无重复；
- 不允许测试仅断言两个 CompletableFuture 都完成；必须核验数据库最终状态及版本事件。

若当前实现无法建立统一锁序，PG-036 应作为证明现状缺陷的红测留在 Draft，不得为了通过测试而放宽断言。

### 17.5 PG-037：用户/租户删除与授权写入及 FK CASCADE

**Fixture：** 创建用户 U、tenant membership、多个 user_role 关系、对应 outbox 空状态；另有并发角色成员替换请求。

**竞争序列：**
- T1 执行真实 deleteUser（包括 session revoke 调用边界的测试替身，但必须验证数据库事务范围）。
- T2 执行真实 assignRoles 或 assignUsers。
- 在 FK delete/insert 关键语句前后使用显式屏障，分别覆盖删除先取得锁、授权写入先取得锁两种次序。

**断言：**
- user_tenant 删除触发的 user_role FK CASCADE 与显式删除语义一致；
- 不允许授权关系在用户/租户成员删除提交后复活；
- USER_DELETION Outbox 必须能在 user 行已不存在时保留并由 Worker 读取；
- 删除和 Outbox 在同事务时，失败回滚后用户、成员关系和事件一致；
- sessionRevoker 外部副作用不能被误认为 PostgreSQL 事务已提交；失败补偿/重试语义单独记录。

### 17.6 PG-038：一个事务多种授权变化与一用户一版本一事件

V290 允许的 event_type 是固定 CHECK 集合，且 `UNIQUE(user_id, auth_version)` 禁止同一版本多事件。测试先覆盖两种候选策略，不提前假设已批准：
- 策略 A：同一业务事务对同一 user_id 只 bump 一次，聚合为一条现有类型事件；需要定义混合变更类型的确定性优先级和 aggregate_key 编码。
- 策略 B：同一事务对同一 user_id 多次 bump，每个版本一条事件；验证 Gateway/Redis CAS 能接受版本连续递增、事件中间失败回滚、投影不会错误跳过撤权。

**验收门禁：** 在策略未获批准前，测试只验证当前 schema 的唯一约束确实拒绝同 user/version 第二条事件，并证明事务失败时无部分授权变更；不把 A/B 任一策略标为通过。最终策略须由架构评审批准后，新增正向验收。

### 17.7 PG-039：Flyway / 人工 SQL 授权差异与执行门禁

本测试不直接在共享生产库运行 migration 或人工 SQL。使用临时 PostgreSQL schema/database clone：
1. 建立变更前权限目录、GLOBAL/TENANT 角色、跨租户成员、用户版本和 Outbox 基线。
2. 运行指定迁移/脚本，捕获角色权限和菜单关系差异。
3. 对差异做规范化并计算旧/新影响用户并集。
4. 验证发布执行器是否要求审批记录、维护窗口/授权协调锁和明确的 user-global 版本事件策略。
5. 发生中途 SQL 错误时验证 migration transaction/脚本事务的回滚边界；Flyway 不可事务化操作需独立标记和补偿步骤。
6. 迁移重复执行/repair 不得无意中重复 bump 用户版本或重复授权事件。

**禁止**在没有真实部署 migration history、执行权限和快照证据时宣称生产数据库已执行或已安全升级。

### 17.8 统一验收证据格式

每个 PG 用例至少输出：
- 完整 40 位 Backend SHA、branch、PR、workflow/run ID；
- 测试类/方法、数据库产品版本、隔离 schema 标识；
- 事务 T1/T2 每一步的开始/提交/回滚顺序；
- pg_stat_activity 等待证据、SQLSTATE、lock_timeout/statement_timeout；
- 变更前后 role/user/permission 关系快照；
- 每个 user_id 的 old_auth_version/new_auth_version 和 Outbox event_id/event_type/aggregate_key；
- 测试数、失败数、错误数、跳过数、exit code、原始日志路径；
- 清理结果（连接池、事务、schema）；
- 若未执行，明确 `NOT_RUN`，不得以设计评审或测试源码存在代替 PASS。

### 17.9 当前可执行性结论

本轮已将 PG-034..039 从抽象测试标题细化为 fixture、事务时序、故障注入点和数据库断言。仍需先确定 PG-036 的统一锁序和 PG-038 的事件聚合策略，才能将其转为正向通过测试；在此之前允许形成证明当前缺陷的红测，不得降低断言以获得绿色结果。

本轮仅更新 Code History Draft；未修改 Backend 测试源码或产品源码，未连接 PostgreSQL，PG-034..039 全部 `NOT_RUN`，本地 Maven/Redis `NOT_RUN`。


## 18. PG-036 实现级锁环复核：AdminService.assignRoles × RoleService.assignUsers（2026-12-09）

### 18.1 本轮源码证据

审计基线 Backend main：`5df7b836c9793bc510819073324b4388827a7a10`。

| 文件 | Blob SHA | 实际实现 |
|---|---|---|
| `RoleServiceImpl.java` | `c5834465b981d94148bfddeb8fe50ab00a3a6aa4` | `assignUsers` 调用 `requireManagedRoleForUpdate`，先 `findByIdForUpdate(roleId)`，再校验并锁定请求中的 user_tenant/user 行，最后删除并重建该角色的 user_role |
| `RoleRepositoty.java` | `e6e8a2e77661fa4f487ab6984e40d969ad1971ee` | `findExistingUserIdsInTenant` 为 `FOR UPDATE OF ut, u`；`deleteRoleUsers` 按 role_id + tenant_id 删除 user_role |
| `AdminServiceImpl.java` | `83ceb3835b87ab023fe4b0fc9cc1d5fea7fef0d1` | `assignRoles` 有事务，但先校验 membership/target，再读取角色元数据（无 FOR UPDATE），随后 `replaceRoles` 先 DELETE 当前用户角色关系，再按输入顺序 INSERT 新关系；没有先锁 role 父行 |
| `V1__baseline_schema.sql` | `d23482e56f53baab91e8c609e517ad7124746d2e` | `onevue_user_role.role_id` 外键指向 onevue_role(id) ON DELETE CASCADE；user_id、(user_id, tenant_id) 也有级联外键 |

### 18.2 可形成的具体死锁环

本轮将之前“锁序未证明”升级为一个可直接用 PostgreSQL 双连接证伪/复现的具体锁环。前提：用户 U 当前拥有角色 R1，AdminService.assignRoles 请求的新角色集合仍包含 R1；RoleService.assignUsers 正在替换 R1 的成员集合。

- T1：RoleService.assignUsers(R1, ...) 首先对 `onevue_role(R1)` 执行 `SELECT ... FOR UPDATE`，持有 R1 父行排他锁。
- T2：AdminService.assignRoles(U, [..., R1, ...]) 执行 `replaceRoles`，先 DELETE U 当前的 `onevue_user_role(U,R1)`，持有该关联行的删除锁。
- T1：继续执行 `DELETE FROM onevue_user_role WHERE role_id=R1 AND tenant_id=...`，需要等待 T2 持有的同一关联行。
- T2：继续 INSERT `onevue_user_role(U,R1)`。PostgreSQL 外键检查需要确认引用的 `onevue_role(R1)` 存在，通常需要对被引用键取得 KEY SHARE 锁；该锁与 T1 持有的 FOR UPDATE 冲突，因此 T2 等待 T1。
- 结果：T1 等待 T2 的关联行锁，T2 等待 T1 的角色父行锁，形成环。PostgreSQL 可检测并中止其中一个事务，SQLSTATE 为 `40P01`。

锁图：

`T1: role(R1) FOR UPDATE → waits user_role(U,R1)`

`T2: user_role(U,R1) DELETE → waits role(R1) FK KEY SHARE`

该锁环不是所有请求都会触发；它依赖于 T2 新集合再次插入被 T1 锁定的 R1。测试必须准确构造此条件，不可将一般竞争超时误报为死锁。

### 18.3 PG-040：确定性复现与事务原子性

新增 PG-040，使用真实 PostgreSQL、两个独立连接和实际 Service 事务代理。建议测试步骤：

1. 创建角色 R1/R2、用户 U/V、有效租户成员关系；预置 `user_role(U,R1)`。
2. T1 进入 RoleService.assignUsers(R1, [U,V])，在拿到 R1 FOR UPDATE 后使用测试屏障暂停。若不希望修改生产代码，可在测试专用 Repository/SQL 执行器装饰器上对锁查询完成信号设置屏障；不能把测试钩子加入生产运行路径。
3. T2 进入 AdminService.assignRoles(U, [R1,R2])，等待确认 `DELETE user_role(U,R1)` 已在当前事务内执行但尚未提交。用 PostgreSQL 锁观察/测试专用 SQL 屏障证明，不靠固定 sleep。
4. 释放 T1 继续执行 `deleteRoleUsers(R1)`，同时让 T2 执行 INSERT R1，观测 PostgreSQL deadlock detector。
5. 必须断言至少一个事务以 SQLSTATE `40P01` 失败（若调度导致未形成环，该轮测试判为未复现，不得误报 PASS）；被中止事务的所有关系变更回滚。
6. 若实现后采用全局锁序协调，保留同一 fixture 验证两种调度顺序均不产生死锁，最终关系符合串行化结果，且版本与 Outbox 一致。

本测试要区分：
- 真实 deadlock：SQLSTATE 40P01；
- lock timeout：SQLSTATE 55P03 / 57014（按 PostgreSQL 实际返回分类）；
- 线程未调度：没有对应 pg_stat_activity 等待证据；
- 普通等待：等待对象和 blocker 不构成循环。

所有分类必须记录 PostgreSQL 版本、T1/T2 application_name、pg_stat_activity/pg_locks 证据和原始 SQLSTATE。

### 18.4 新增 AUTHZ-WRITE-031 的影响与修复准入

AUTHZ-WRITE-031：`AdminService.assignRoles` 通过 `replaceRoles` 直接删除再插入 user_role，但不锁定旧/新 role 父行；其外键检查可能与 RoleService 的 role 父行 FOR UPDATE 形成上述锁环。当前未证明统一锁序。

本轮不指定一个未经证明的“简单修复”：
- 仅把 roleIds 排序不足以覆盖 T1 role→association、T2 association→role 的反向锁依赖；
- 仅在 AdminService 里增加 role FOR UPDATE 也不够，必须证明旧角色集合在锁定前后稳定，且所有路径按同一全局顺序获取 role/user/tenant/association 锁；
- 统一协调器、advisory lock 或更粗粒度租户授权互斥均是候选方向，须先比较吞吐、跨租户 GLOBAL role 和死锁恢复语义，再通过 PG-040 验证。

### 18.5 AUTHZ-WRITE-032：deleteUser 非单事务风险

同一 Backend main 中，`AdminServiceImpl.deleteUser` 方法没有 `@Transactional`，但依次执行会话撤销、employee 删除、user_tenant 删除、成员数查询、可能的 password_history 删除和 user 删除。不能把这些数据库操作描述为一个原子事务。中途失败可能留下部分数据库变更；sessionRevoker 还属于数据库事务外部副作用。

新增 PG-041：分别在 employee 删除、user_tenant 删除、password_history 删除、user 删除步骤注入故障，验证实际提交边界；核验失败后成员、员工档案、用户记录和级联关系的状态。单独记录 sessionRevoker 已发生但数据库失败的补偿/重试风险。该发现只标记风险，不在本轮加事务注解或改调用顺序，因为外部会话撤销与数据库事务的正确协调需要单独设计。

### 18.6 更新后的测试范围与状态

新增：
- AUTHZ-WRITE-031：AdminService.assignRoles 与 RoleService.assignUsers 潜在 FK/父行锁环。
- AUTHZ-WRITE-032：deleteUser 多语句缺少单事务边界。
- PG-040：精确复现/修复后回归上述死锁环。
- PG-041：deleteUser 每个数据库步骤故障注入和外部会话撤销补偿边界。

PG-040、PG-041 均 `NOT_RUN`。这是基于真实源码与外键定义形成的可验证风险，不是已观测到的生产死锁或已发生的数据损坏。本轮未修改 Backend 产品代码、测试代码或运行时授权行为；未连接 PostgreSQL；锁环尚未通过实际数据库复现确认。


## 19. V290 事件类型与 AdminService.deleteUser 的撤权事件缺口（2026-12-09）

### 19.1 V290 的事件白名单是封闭集合

Backend main `5df7b836c9793bc510819073324b4388827a7a10` 的 V290 Blob `3722b4514304f70b00c0789058163e8193268d5f` 明确限制 `event_type` 为以下九种：

| V290 event_type | 语义范围（按名称和既有模型作待确认映射） |
|---|---|
| `USER_ROLE_ASSIGNMENT` | 用户角色分配变化 |
| `USER_DATA_SCOPE` | 用户级数据范围变化 |
| `ROLE_PERMISSION` | 角色权限关系变化 |
| `ROLE_MEMBERSHIP` | 角色成员集合变化 |
| `ROLE_DATA_SCOPE` | 角色数据范围变化 |
| `USER_STATUS` | 用户状态变化 |
| `TENANT_MEMBERSHIP` | 用户租户成员关系变化 |
| `PASSWORD_CHANGE` | 密码变更 |
| `USER_DELETION` | 用户删除墓碑 |

V290 还定义 `UNIQUE(user_id, auth_version)`，故同一用户同一版本只能写入一条事件；事件聚合/合并规则不能由 Worker 擅自决定。Outbox `user_id` 是 NOT NULL，但没有指向 `onevue_user` 的外键，允许用户行删除后保留 `USER_DELETION` 墓碑。

### 19.2 deleteUser 实际删除租户成员关系，但没有认证版本与 Outbox 写入

Backend `AdminServiceImpl.java` Blob `83ceb3835b87ab023fe4b0fc9cc1d5fea7fef0d1`，`deleteUser(Long id)` 当前顺序：
1. 校验当前租户成员关系与目标权限；
2. 读取用户；
3. 调用 `sessionRevoker.revokeAll(id)`；
4. 删除当前租户 `onevue_employee`；
5. 删除当前租户 `onevue_user_tenant`；
6. 查询该用户剩余租户成员数；
7. 若为零，删除 password_history 并调用 `userRepository.deleteById(id)`。

方法本身没有 `@Transactional`；`deleteUsers` 使用 `concatMap(this::deleteUser)` 逐个调用，批量入口也没有把多个用户删除包成一个整体事务。

在同一个审计基线中：
- `UserRepository.bumpAuthVersion(id)` 只执行 `UPDATE onevue_user SET auth_version = auth_version + 1 WHERE id = :id`（Blob `aa7247f48f9b9a04990569100fcbb8ebcd207c8e`）。
- `UserServiceImpl.bumpAuthVersion(id)` 只委托该 SQL（Blob `0f5bc9abc845b5cbfc0d322a8b71d01c311dbe15`），没有 Outbox insert。
- V290 迁移只创建表/约束/索引/触发器；没有消费者，也没有自动把旧的 bump SQL 转换成 Outbox 事件。
- `deleteUser` 当前路径没有调用 bumpAuthVersion，也没有写 `TENANT_MEMBERSHIP` 或 `USER_DELETION`。

因此，当前方法至少存在两类待验证的授权新鲜度缺口：
A. 用户仍属于其他租户时，当前租户成员关系被删除，但 user-global auth_version 没有在同一事务递增，也没有 `TENANT_MEMBERSHIP` 事件。
B. 用户最后一个租户成员关系被删除并进一步删除 user 行时，没有先在同一数据库事务中产生 user-global 新版本和 `USER_DELETION` 墓碑。现有 sessionRevoker 外部副作用不能替代 DB 权威版本与 Outbox 记录。

此处结论限定于审计基线源码；不能据此推断当前生产数据库已发生 JWT 放行或 Redis 陈旧问题。Gateway 读取路径和会话撤销语义仍需分别验收。

### 19.3 PG-042：两条删除分支的版本/事件/墓碑验收

新增 PG-042，真实 PostgreSQL 测试必须覆盖：

**分支 A：保留其他租户**
- 用户 U 属于 T1、T2；在 T1 上调用真实 `AdminService.deleteUser(U)`。
- 断言 T1 的 employee 与 user_tenant 关系删除，T2 的成员关系与 user 行保留。
- 断言 user-global auth_version 恰好递增一次，且同一事务存在一条 `TENANT_MEMBERSHIP` Outbox 事件，tenant_id 记录触发租户 T1。
- 若任一步失败，关系、版本与 Outbox 均回滚；会话撤销副作用单独核对，不得伪装成事务回滚。

**分支 B：最后一个租户**
- 用户 U 仅属于 T1；调用真实删除路径。
- 断言在 user 行最终删除之前，DB 事务内写入递增后的版本及 `USER_DELETION` 事件；事务提交后 user 行不存在而 Outbox 墓碑仍存在。
- 在 user 删除或 Outbox 写入任一步故障时，必须验证整个 DB 事务回滚；不得留下已删除 user 但无墓碑的状态，也不得留下墓碑但 user 仍被部分删除的状态。

**事件唯一性和多操作聚合**
- 同一用户、同一事务内若需要同时记录 `TENANT_MEMBERSHIP` 与 `USER_DELETION`，受 `UNIQUE(user_id, auth_version)` 限制，不能对同一版本插两条。
- PG-042 不决定采用单一 `USER_DELETION` 覆盖成员删除、还是以单一聚合事件表达两者；需由事件语义评审确定唯一事件类型及 aggregate_key，测试再按批准方案固定断言。
- 若事件类型/聚合策略未批准，PG-042 的版本递增、事务原子性、墓碑留存结构测试可运行，但事件类型选择验收标记 `NOT_VERIFIED`，不可判完整 PASS。

### 19.4 实施准入

不在本轮给 `deleteUser` 直接添加 `@Transactional`：先撤销会话再开始数据库事务可能造成会话已撤销而 DB 回滚；先提交 DB 再撤销会话则可能形成撤权延迟。应比较事务内 Outbox 事件、事务后异步撤销、幂等会话撤销和失败补偿，明确安全窗口与重试语义。

也不在本轮修改 `UserRepository.bumpAuthVersion`：它是当前旧入口，若只给该方法补 Outbox 而未把关系写入与版本/事件置于同一事务，仍不满足原子撤权契约。

### 19.5 本轮状态

新增：
- AUTHZ-WRITE-033：`AdminService.deleteUser` 删除租户成员关系及最后用户删除时缺少 user-global auth_version + Outbox 事务。
- PG-042：多租户保留分支、最后租户删除墓碑分支、故障回滚与事件唯一性。

PG-042 为 `NOT_RUN`；事件类型/聚合策略为 `NOT_APPROVED`。本轮未修改 Backend 产品代码、测试代码、V290 Schema 或 Gateway；未连接 PostgreSQL。该发现是源码层缺口，不代表已确认生产事故。


## 20. GLOBAL 角色传播范围、角色有效属性与权限状态更新审计（2026-12-09 增量）

### 20.1 GLOBAL 角色的成员查询实际被 tenant_id 限定

本节重新读取 Backend main `5df7b836c9793bc510819073324b4388827a7a10` 的以下真实源码 Blob：

- `AdminServiceImpl.java`：`83ceb3835b87ab023fe4b0fc9cc1d5fea7fef0d1`
- `RoleServiceImpl.java)：`c5834465b981d94148bfddeb8fe50ab00a3a6aa4`
- `RoleRepositoty.java`：`e6e8a2e77661fa4f487ab6984e40d969ad1971ee`
- `PermissionServiceImpl.java`：`e15a159a6090e242b16574bfb3beeae02223a7ba`
- `PermissionRepositoty.java`：`c33e1cac6b3147f492ffc7ee527878b6a33f7d6f`

RoleRepository 的 `findUserIdsByRoleId(roleId, tenantId)` SQL 明确为：

```sql
SELECT user_id FROM onevue_user_role
WHERE role_id = :roleId AND tenant_id = :tenantId
```

它不是 GLOBAL 角色的全租户成员查询，也没有按 user_id 跨租户去重。RoleService.findUserIds 将 tenantId 原样传入该方法。AdminService.getRoleUserIds 和 assignRolePermissions 又都使用当前 TenantContext 的 tenantId。

更关键的是，AdminService.assignRolePermissions 的实际顺序是：
1. 先调用 `roleService.findUserIds(id, currentTenantId, platformAdmin)` 读取当前租户成员快照；
2. 再调用 `roleService.assignPermissions(...)` 修改该 role_id 对应的角色权限关系；
3. 完成后只对前一步快照中的用户逐个调用 `sessionRevoker.revokeAll`。

因此，当目标角色为 GLOBAL 且其 `onevue_user_role` 关系分布在多个 tenant_id 时，这条入口的成员快照及会话撤销集合仅覆盖当前租户。角色权限关系按 role_id 修改，却没有证明其他租户的成员获得相应版本更新、Outbox 事件或会话处置。即使调用者是平台管理员，当前成员查询 SQL 仍有 tenant_id 条件。

该问题与第16节的“GLOBAL 角色影响集必须跨租户”规则形成明确实现差距；不能把“已识别 GLOBAL 语义”误认为当前 Repository 已支持全局影响集。

### 20.2 RoleService.save 可更新多个会影响授权决策的角色字段

RoleServiceImpl 的角色更新路径先通过 `findByIdForUpdate(roleId)` 读取角色，再在 update 方法中按请求更新：

- `status`
- `data_scope`
- `biz_scope`
- `field_permissions`

这些字段不只是展示名称或排序元数据；它们可能改变角色是否有效、数据范围、业务范围和字段可见性。现有更新路径未见根据角色旧/新成员集合生成 user-global auth_version + Outbox 事件，也未证明 GLOBAL 角色会遍历全部租户成员。

应区分：
- `name`、`sort` 等纯展示/排序字段：是否需要撤权版本变化，应按实际鉴权消费点确认，不能一概递增；
- `status`、`data_scope`、`biz_scope`、`field_permissions`：必须追踪其运行时鉴权消费点，并按实际有效语义纳入撤权影响集；若该字段变化会改变用户可访问范围，则必须纳入同事务版本/Outbox 契约。
- no-op 更新：必须基于规范化后的旧/新有效值比较，避免无实际授权变化却重复产生撤权事件。

### 20.3 PermissionService.save 的 status 更新与权限引用检查不对称

PermissionServiceImpl.save 更新已有权限时，先通过 `PermissionRepositoty.findByIdForUpdate(id)` 锁定权限行。若权限 code 变化，会调用 `countRoleReferencesByCode(existing.code)` 并在仍被角色引用时拒绝改码；但 code 不变时直接调用 `saveUpdatedPermission`。

`saveUpdatedPermission` 会更新 name，并在请求 status 非 null 时更新 status。也就是说，已有权限被角色引用时，status 仍可被更新；该路径没有计算引用该 permission_code 的角色及这些角色的成员，也没有写 user-global auth_version + Outbox。

PermissionRepositoty.findVisibleForUpdateByCodes 明确只返回 `status = 1` 且未删除的权限。这证明 status 至少影响权限目录可分配性；但本轮尚未完整追踪所有运行时鉴权消费者是否在每次请求时也过滤 permission.status。因此“status 变化对既有会话/在线鉴权的即时影响”仍标记 `NOT_VERIFIED`，不能未经追踪就宣称 status=0 已在所有鉴权路径即时拒绝。

需要进一步区分权限名称更新与状态更新：名称通常是元数据；状态可能改变权限可分配/有效性。不得将二者合并为同一撤权判定。

### 20.4 新增验收项

**AUTHZ-WRITE-034：GLOBAL 角色权限变更影响集被当前租户查询限制**

- 对同一个 GLOBAL role，在 T1、T2 分别配置成员，至少包含同一 user_id 在多租户重复出现的情况。
- 通过真实 AdminService.assignRolePermissions 修改权限。
- 断言变更影响集覆盖 `onevue_user_role WHERE role_id = :roleId` 的所有租户成员，按 user_id 去重；不得只覆盖当前 TenantContext。
- 同时加入成员快照读取后并发加入/移除成员的屏障，验证成员变化不会被遗漏。
- 检查当前源码路径只对快照用户调用 sessionRevoker；在统一撤权方案批准前，不规定运行时修复实现。
- 所有受影响用户的 auth_version 与 Outbox 应在授权关系事务内一致；事件聚合语义未批准时，相关事件类型验收保持 `NOT_VERIFIED`。

**PG-043：GLOBAL 角色跨租户影响集与成员快照竞态**

- T1/T2 独立事务与真实 PostgreSQL 双连接；
- 覆盖 GLOBAL role 多租户成员、重复 user_id、停用用户、并发成员加入/移除；
- 采集锁等待、最终 user_role 关系、逐用户 auth_version、Outbox 和 session revoke 调用集合；
- 当前预期基线是暴露遗漏而非预设通过；未完成实现和执行前均为 `NOT_RUN`。

**AUTHZ-WRITE-035 / PG-044：角色有效属性变化的撤权传播**

- 分别改变 TENANT 与 GLOBAL role 的 status、data_scope、biz_scope、field_permissions；
- 先由真实鉴权读取路径确认每个字段是否参与有效决策，再据此冻结需递增版本的字段集合；
- GLOBAL role 影响集跨所有 tenant_id；旧/新成员集合按 user_id 去重，包含停用用户；
- 断言版本/Outbox 与角色字段变更同事务提交，注入失败时全部回滚；
- 纯元数据字段与规范化 no-op 不应被误判为有效授权变化；
- 尚未追踪完鉴权消费点前，字段级“即时撤权”结论为 `NOT_VERIFIED`。

**AUTHZ-WRITE-036 / PG-045：被引用权限的 status 更新传播**

- 对仍被一个或多个 TENANT/GLOBAL role 引用的 permission_code，分别测试 status 1→0、0→1；
- 追踪并验证 permission.status 在运行时鉴权路径中的真实消费语义；若状态变化影响有效权限，则影响集为所有引用角色的全租户成员并集，按 user_id 去重；
- 并发覆盖 RoleService.assignPermissions 与 PermissionService.save 的权限行锁顺序，检查是否存在等待环或引用快照竞态；
- 验证版本/Outbox原子性、故障回滚和旧会话行为；
- 在鉴权消费点及事件聚合策略未完成评审前，完整撤权结论为 `NOT_VERIFIED`。

### 20.5 本轮结论与状态

本轮新增的是可定位到真实 SQL/服务调用顺序的实现差距：
1. GLOBAL role 的成员枚举 Repository 明确受当前 tenant_id 限定，而角色权限变更作用于 role_id；AdminService.assignRolePermissions 因而无法从当前实现证明全租户成员覆盖。
2. RoleService.save 可更新角色状态、数据范围、业务范围和字段权限，但尚无相应 user-global 版本/Outbox传播。
3. PermissionService.save 对被角色引用的权限仍允许 status 更新；状态对在线鉴权的完整影响路径尚未确认，必须保持 NOT_VERIFIED。

PG-043、PG-044、PG-045 均为 `NOT_RUN`。本轮只更新 Code History 评审文档；未修改 Backend 产品代码、测试代码、V290 Schema 或 Gateway；未连接 PostgreSQL；未批准事件聚合、锁序或任何运行时授权行为变更。


## 21. JWT 权限快照与 Gateway authVersion 门禁的端到端撤权断点（2026-12-09 增量）

### 21.1 登录认证上下文从数据库装载角色与权限快照

Backend main `5df7b836c9793bc510819073324b4388827a7a10` 的源码证据：

- `AuthServiceImpl.java` Blob `ab8edf551a4c163e5bf9ea540dc7f1de2c51571f`
- `PermissionRepositoty.java` Blob `c33e1cac6b3147f492ffc7ee527878b6a33f7d6f`
- `RoleRepositoty.java` Blob `e6e8a2e77661fa4f487ab6984e40d969ad1971ee`

AuthServiceImpl.login 与 authenticateExternal 均在建立 AuthContext 时调用：
- `permissionService.getPermissionsByUserId(userId, tenantId)`
- `roleService.findRoleCodesByUserId(userId, tenantId)`

PermissionRepository 的 getPermissionsByUserId SQL 实际过滤：
- 当前租户成员关系 `onevue_user_tenant.status = 1)；
- 用户 `onevue_user.status = 1) 且未删除；
- 角色 `onevue_role.status = 1) 且未删除；
- 角色 GLOBAL/TENANT 作用域；
- 权限 `onevue_permission.status = 1) 且未删除。

因此 permission.status、role.status 和成员/用户状态确实影响**新建认证上下文时**计算出的权限集合。角色仓储也分别查询 data_scope、field_permissions、biz_scope，并对用户、成员关系、角色状态及作用域进行过滤；但本轮尚未证明这些字段在所有 API 请求处理链中的实际强制执行点，不能把“仓储能读到字段”写成“每个接口都已执行字段/数据级授权”。

### 21.2 TokenService 将权限与角色快照直接签入 JWT

`TokenServiceImpl.java` Blob `889f9052cedd2bb9fde4a181d511935dfd200719` 的普通登录 JWT 构造逻辑明确写入：
- `roles` = `ctx.getRoles()`
- `permissions` = `ctx.getPermissions()`
- `authVersion` = `ctx.getUser().getAuthVersion()`（空值回退 1）

这不是仅在登录响应中返回权限快照，而是把角色/权限集合放入签名 JWT。后续请求若直接消费该 JWT claims，就不会因为数据库权限表更新而自动重算登录时的集合。

### 21.3 Gateway 当前版本过滤只比较 JWT claim 与 Redis 投影

Backend main 中 Gateway `AuthVersionFilter.java` Blob `f32f0fd3218a630613f47ad3a7faaf0a33034b7b`：

1. 从普通 API JWT 读取 `authVersion` 和 `userId`；缺任一 claim 时拒绝。
2. 查询 Redis key `onevue:auth:user:auth-version:{userId}`。
3. 将 Redis 值与 JWT 的 authVersion 字符串比较；Redis miss 返回 false，Redis 异常返回 503。
4. 匹配后执行下游链。

该过滤器没有在每个请求上回源 PostgreSQL 查询 `onevue_user.auth_version`，也没有直接查询 permission/role 表。它依赖 Redis 中的 user-global 版本投影与 JWT 版本比较。

由此得到端到端结论：

- 数据库 permission.status 或 role.status 变化后，新登录查询可以反映新状态；
- 但普通 API JWT 已携带旧 `permissions`/`roles` 快照；
- 如果对应授权变更没有在同一事务递增 user-global auth_version，并通过可靠机制把新版本投影到 Gateway Redis，则 Gateway 仍可能看到 JWT claim 与 Redis 旧值相等；
- 因此不能声称仅修改 permission.status 或 role.status 就已撤销所有存量普通 API JWT。

该结论是基于上述源码调用链的条件性安全缺口，不代表已通过线上请求复现，也不证明 Redis 中当前实际存在某个特定陈旧值。它进一步说明 A2 Outbox/Redis Worker 只是投影链路的一部分，前提仍是所有授权写入口先原子地产生正确的 user-global auth_version + Outbox。

### 21.4 需新增端到端验收，不把登录重算误当成存量令牌撤权

**AUTHZ-WRITE-037：角色/权限状态变更缺少存量 JWT 版本传播**

- 针对被引用 permission.status 1→0、role.status 1→0、角色权限关系删除、GLOBAL role 属性变化分别创建登录前后的 JWT。
- 登录前签发的 JWT 固定旧 `permissions`/`roles` 与旧 authVersion；登录后 JWT 作为新状态对照。
- 执行真实授权写入口后，验证 DB 关系/属性、user.auth_version、Outbox 与 Redis 投影顺序和原子性。
- 在 Redis 仍持有旧版本的阶段，明确记录 Gateway 对旧 JWT 的实际结果；不得只验证新登录权限集合。
- Redis 投影更新后，旧 JWT 应因版本不匹配被拒绝；新 JWT 应在版本匹配时继续通过。
- 对 Redis miss、Redis unavailable、Outbox lease/retry/DEAD 和 Worker 重启分别验证安全失败与恢复行为。
- 普通 API JWT 与 onevue-file delegated JWT 必须分开测试；本节只讨论普通 API JWT，不得将 file audience/purpose/scope 的授权语义混入普通 JWT 版本规则。

**PG-046：授权写入—auth_version—Outbox 同事务端到端数据库验收**

- 对每种被确认会影响权限集合的授权写入口，断言关系/状态变化、auth_version 恰好递增与单一 Outbox 事件同事务提交；
- 在关系更新、版本更新、Outbox insert 三个阶段分别故障注入，验证全部回滚；
- 多个权限变化作用于同一用户时，遵守 V290 `UNIQUE(user_id, auth_version)`，事件聚合规则未批准前不允许以多条同版本事件冒充完整记录。

**GW-046：普通 JWT 存量令牌与 Redis 版本投影联动验收**

- 使用真实 Gateway + Redis + 签发 JWT，覆盖版本匹配、版本不匹配、Redis miss、Redis 故障；
- 明确记录从 DB 事务提交到 Redis 新版本可见的最大窗口，并对撤权 SLA 给出量化证据；
- 验证 Worker 未运行、Outbox backlog、租约超时、重试和 DEAD 状态下的撤权窗口；不得将“最终一致”表述成“即时撤权”；
- 评估是否需要独立 DB 回源/强一致撤权通道。该决策不得仅靠 Gateway Redis miss fail-closed 推导，因为 Redis 中旧版本仍命中时不会触发 miss。

PG-046、GW-046 均为 `NOT_RUN`；尚未进行真实 Gateway/Redis/PG 联合运行。

### 21.5 本轮准入与状态

本轮只完成登录权限快照、JWT claims 与 Gateway authVersion Redis 比较链路的源码追踪，并新增 AUTHZ-WRITE-037、PG-046、GW-046。没有修改 Backend/Gateway 产品代码、测试代码、V290 Schema 或 Worker；没有连接 PostgreSQL/Redis/Gateway 测试环境；没有更改撤权 SLA 或投影策略。上述新增验收均 `NOT_RUN`，端到端线上影响仍未实测。


## 22. 登录认证快照跨语句读取竞态（2026-12-09 增量）

### 22.1 真实实现没有建立统一数据库快照

基于 Backend main `5df7b836c9793bc510819073324b4388827a7a10` 的 Blob 源码回读：

- `AuthServiceImpl.java`：`ab8edf551a4c163e5bf9ea540dc7f1de2c51571f`
- `PermissionRepositoty.java`：`c33e1cac6b3147f492ffc7ee527878b6a33f7d6f`
- `TokenServiceImpl.java`：`889f9052cedd2bb9fde4a181d511935dfd200719`
- Gateway `AuthVersionFilter.java`：`f32f0fd3218a630613f47ad3a7faaf0a33034b7b`

`AuthServiceImpl.authenticate` 的顺序是：

1. `userService.findByUsername(username)` 读取用户实体，其中包含 `auth_version`；
2. 校验密码并解析租户；
3. 使用 `Mono.zip` 并行执行 `permissionService.getPermissionsByUserId(...)` 与 `roleService.findRoleCodesByUserId(...)`；
4. 把第1步用户实体中的 `authVersion` 与第3步查询到的 roles/permissions 放进同一个 `AuthContext`；
5. `TokenServiceImpl.generateToken` 将该组合签入普通 JWT。

该认证方法没有声明事务，也没有把用户版本读取、权限查询、角色查询绑定到同一个 PostgreSQL MVCC 快照。多个 R2DBC 查询即使由同一 Reactor 链组合，也不自动成为同一事务/同一快照。

### 22.2 可证伪的跨提交竞态

在 PostgreSQL READ COMMITTED 下，语句级快照可能形成以下时序：

- L1：登录事务/链路读取用户 U，得到旧版本 V。
- W1：授权写事务提交权限关系变化、`auth_version=V+1` 与 Outbox（这里假设未来写入口已正确实现原子事务）。
- L2：登录链路随后执行权限/角色查询，读到 W1 提交后的新授权关系。
- L3：登录链路把新 permissions/roles 与旧版本 V 组合并签发 JWT。

如果 Redis 投影尚未从 V 更新到 V+1，Gateway AuthVersionFilter 会看到 JWT 的 V 与 Redis 的 V 相等，并允许该令牌通过；但 JWT 内权限快照已经来自 W1 后的新权限状态。对授权收紧而言，反向时序也可能产生旧权限集合与新版本的组合，导致登录失败或不一致；必须分别验证，不得假设只有一种方向。

因此，第21节的“授权写入口必须原子更新关系、版本与 Outbox”仍然必要，但还不足以单独证明认证快照一致：签发端也必须避免把不同提交时点的 user/authVersion 与 roles/permissions 拼接到同一个 JWT。

本节是源码结构与数据库隔离级别推导出的竞态窗口，不代表已经通过并发测试复现，也不证明线上已出现权限扩张。

### 22.3 新增验收项

**AUTHZ-WRITE-038：登录认证上下文版本与权限快照跨提交不一致**

**PG-047：认证快照与授权写事务并发一致性**

- 使用真实 PostgreSQL 与真实 `AuthServiceImpl.authenticate` 查询链路；不得用单元 Mock 或单连接顺序执行代替。
- 通过可控屏障分别暂停用户查询后、权限/角色查询前，以及两条权限查询之间；另一独立连接提交授权关系、auth_version 与 Outbox 事务。
- 断言最终签发 JWT 的 `authVersion`、`roles`、`permissions` 必须来自同一逻辑提交版本；若不能保证，则签发流程必须检测版本变化并重试/失败关闭。
- 覆盖授权授予、撤销、角色状态、权限状态、GLOBAL 角色跨租户成员变化；分别记录旧版本/新版本与权限集合，不仅检查 HTTP 登录成功。
- 注入事务提交失败、权限查询失败、角色查询失败和重试耗尽，确认不签发混合快照 JWT。
- 收集 PostgreSQL 隔离级别、事务 ID/快照证据、屏障时序、JWT claims 摘要（不记录可重放的完整 JWT）、Outbox 记录、测试数、exit code 与日志路径。

**GW-047：混合快照 JWT 在 Redis 投影窗口的实际 Gateway 判定**

- 使用 PG-047 生成的旧/新/混合快照令牌，接入真实 Redis 与 Gateway。
- 明确区分 Redis 仍为 V、已更新为 V+1、miss、不可用四种状态。
- 断言任何混合快照令牌不得在 Redis 仍为旧版本时获得新授权快照对应的放行结果；版本投影完成后旧版本令牌应拒绝。
- 该项与普通 JWT 测试隔离；file delegated JWT 继续按独立 audience/purpose/scope 契约测试，不得用普通 API JWT 断言代替。

PG-047、GW-047 均为 `NOT_RUN`。在确定性并发测试与实际运行前，不得声称该竞态已复现或已修复。

### 22.4 实施准入边界

本轮不直接给 `AuthServiceImpl.authenticate` 加 `@Transactional` 或提高全局隔离级别。应先比较并评审至少两种方案：

1. **单事务一致快照**：用户、角色、权限读取使用同一 R2DBC 事务与可证明的快照隔离；评估 READ COMMITTED 与 REPEATABLE READ 的语义、连接占用、重试和只读事务成本。
2. **版本围栏重读**：读取 auth_version 前后各一次；只有两次版本相同才签发，变化则有限重试/失败关闭。必须证明版本更新与所有授权变化原子提交，且权限/角色查询确实被版本前后读包围。

不能仅因添加 `@Transactional` 注解就宣称获得 REPEATABLE READ；必须核对 TransactionalOperator、连接绑定、隔离级别设置与实际 PostgreSQL 快照。也不能让版本前后读绕过尚未闭环的授权写入口。

本轮只增加源码审计和验收设计，不修改 Backend 产品代码、测试代码、V290、Gateway 或 Worker；不改变运行时授权行为，不构成实施批准。

## 23. 外部身份认证复用同一混合快照窗口（2026-12-09 增量）

### 23.1 真实源码确认：普通密码认证与外部身份认证都存在相同的读取分段

本轮重新读取 Backend main 基线 `5df7b836c9793bc510819073324b4388827a7a10` 的完整源码 Blob：
- `AuthServiceImpl.java`：`ab8edf551a4c163e5bf9ea540dc7f1de2c51571f`
- `TokenServiceImpl.java`：`889f9052cedd2bb9fde4a181d511935dfd200719`

源码确认：
1. Deprecated `AuthServiceImpl.login(username,password,tenantId)` 直接调用 `authenticate(...).flatMap(tokenService::generateToken)`，所以它继承普通认证的快照一致性问题；不能只修新登录 Controller 而遗漏该兼容入口。
2. `authenticate(username,password,tenantId)` 先 `userService.findByUsername` 取得 OnevueUser（其中包含 auth_version），校验状态/密码并解析租户，再通过 `Mono.zip` 并行读取权限和角色，最终组合成 AuthContext。
3. `authenticateExternal(userId,tenantId)` 也先 `userService.findById` 取得用户和 auth_version，随后解析租户，再通过 `Mono.zip` 并行读取权限与角色并构造 AuthContext。该方法没有密码校验，但其用户版本与授权关系读取同样未由源码证明处于同一事务快照。
4. `TokenServiceImpl.generateToken(AuthContext, Duration)` 从传入 AuthContext 直接签入 roles、permissions、userId、authVersion；签发阶段不重新核对用户当前版本，也不校验角色/权限快照的版本来源。

因此，第22节 PG-047 不应只覆盖密码登录；必须将 `authenticateExternal` 纳入同一并发屏障测试。任何 OAuth/微信/外部身份绑定回调若最终调用该方法并签发普通 API JWT，也继承同一风险。当前源码证据只证明该方法构造 AuthContext，尚未在本轮完整枚举所有外部回调调用点；具体调用点清单为 NOT_VERIFIED，不作臆测。

### 23.2 普通 API JWT 与委托 File JWT 必须分开

同一 `TokenServiceImpl` 中另有 AI Studio 资产委托令牌签发方法：
- `generateAiStudioAssetUploadToken`
- `generateAiStudioInputAssetReadToken`
- `generateAiStudioGeneratedAssetProbeReadToken`

这些方法签发约 60 秒短时 JWT，使用 audience `onevue-file`，并分别设置 purpose/scope、executionId、assetId/fileId 等受限 claims；不是普通 API JWT 的 roles/permissions/authVersion 快照签发路径。

本轮不将这些 File delegated JWT 混入 PG-047 的普通登录快照结论，也不建议给它们全局添加普通 API audience 或直接套用普通 Gateway AuthVersionFilter。它们仍需独立验证文件服务端的 audience、purpose、scope、资源归属与短时有效性；撤权语义需按各自受限委托场景单独评审。

### 23.3 新增验收扩展

将 PG-047 扩展为以下独立子场景：
- PG-047A：普通密码认证与授权写事务交错；验证 user.auth_version 与角色/权限快照同一逻辑版本。
- PG-047B：`authenticateExternal` 与授权写事务交错；使用真实外部身份绑定后的 userId/tenantId 输入，验证同一版本围栏。
- PG-047C：Deprecated `login` 兼容入口调用链覆盖，确保修复不只覆盖新 Controller 路径。
- PG-047D：TokenService.generateToken 只接受经过一致性验证的 AuthContext；测试上下文过期/版本前后不一致时拒绝签发或由上游有限重试。

外部认证回调调用点枚举、是否存在其他绕过 AuthService 的普通 JWT 签发入口，必须在后续完整调用图审计后定论。不得将本轮已读的三个签发方法等同于全仓库所有签发入口。

GW-047 继续只验证普通 API JWT 的 userId/authVersion 与 Redis 投影窗口；File delegated JWT 独立建立 FILE-047，覆盖 onevue-file audience、purpose/scope 与执行资源绑定。PG-047A/B/C/D、GW-047、FILE-047 全部 `NOT_RUN`。

本轮仍仅更新审计文档，不修改 Backend/Gateway/Worker 产品代码、测试代码或 V290，不连接 PostgreSQL/Redis，不启用 Worker，不构成运行时实施批准。

## 24. Legacy Bearer 登录会无条件覆盖 Redis 撤权版本（2026-12-09 增量）

### 24.1 真实源码发现：登录初始化写入不是单调更新

基于 Backend main `5df7b836c9793bc510819073324b4388827a7a10` 回读：
- `AuthController.java` Blob `c3a42ba94fba0e1d8fc70f2ac9edb20092b38fc3`
- `AuthVersionStore.java` Blob `fadc9e8f83d36b7b870e56533dc07dc4b4d3103e`
- `AuthServiceImpl.java` Blob `ab8edf551a4c163e5bf9ea540dc7f1de2c51571f`
- `TokenServiceImpl.java` Blob `889f9052cedd2bb9fde4a181d511935dfd200719`

`AuthController.login` 的实际响应链：
1. 调用 `authService.authenticate(...)` 生成 AuthContext；
2. 若 `authVersionStore` 存在，立即执行 `authVersionStore.set(userId, ctx.user.authVersion)`；
3. 然后执行 MFA 策略判断；
4. MFA 不要求时调用 `tokenService.generateToken(ctx)` 签发普通 Bearer JWT。

`AuthVersionStore.set` 实际实现为 Redis `opsForValue().set(key, version)`，是无条件覆盖；`bump` 实际实现为 Redis `increment(key)`。该 Store 本身没有读取 DB 权威版本、比较大小、CAS、防回退或 Outbox 消费 fencing。

因此，不能把 `set` 当作安全的“初始化”：它同时可以覆盖已有更高版本。源码可推导以下竞态：
- Redis 当前版本已是 V+1（例如撤权/Outbox 投影已推进）。
- 一个较早开始的登录认证链持有 AuthContext，其中 authVersion=V。
- 登录随后执行无条件 `set(userId,V)`，将 Redis 当前值从 V+1 回退到 V。
- 任何仍携带旧版本 V 的普通 JWT 可能重新满足 Gateway 的版本相等判断，直到 Redis 再次推进。

这与第22/23节的“混合快照签发”不同：即使 AuthContext 本身是完整旧快照，单纯的 Redis 版本回退也可能重新使旧 Token 通过。若并发授权事务已将 DB 版本推进为 V+1，登录链的旧实体快照也可能导致上述回退。当前源码足以证明 `set` 没有单调性保护；本轮未连接 Redis/Gateway，故该时序是否可在部署配置下触发仍需联合测试，不声称线上已发生。

### 24.2 入口覆盖现状与边界

- 本轮确认一个普通 API JWT 签发路径：`AuthController.login -> AuthService.authenticate -> AuthVersionStore.set -> TokenService.generateToken`。
- `AuthServiceImpl.login` 是 Deprecated 兼容服务入口，直接 authenticate 后 generateToken；它自身没有在方法体中写 AuthVersionStore。
- `TokenServiceImpl.generateToken(AuthContext, Duration)` 是当前已读到的普通 API JWT 签名方法，写入 `userId`、`tenantId`、`roles`、`permissions`、`authVersion` 和 `onevue-api` audience。
- 三个 AI Studio File delegated 签发方法使用 `onevue-file` audience，继续独立处理。
- 本轮尚未证明 BFF Session 登录、refresh/renew、所有外部身份回调、测试/内部服务签发入口是否调用同一签发方法或另有签名实现；这些入口清单保持 `NOT_VERIFIED`，不能宣称已完成全仓覆盖。

### 24.3 新增验收项

**AUTHZ-WRITE-039：Redis authVersion 写入单调性**

**PG-048 / REDIS-048：旧登录上下文不得回退撤权版本**

- 使用真实 PostgreSQL、Redis 与真实 AuthController/AuthService/TokenService 链路。
- Redis 初始值设置为 V+1；暂停登录认证，使其持有旧 AuthContext V；恢复登录并观察 AuthVersionStore 写入。
- 断言 Redis 不得从 V+1 回退至 V；旧 JWT 在 Gateway 上不得因登录初始化而重新匹配。
- 反向覆盖：Redis key 缺失、DB auth_version 高于 Redis、Redis 高于 DB、并发两次登录、Outbox 投影与登录初始化交错、Redis 重启/清空。
- 核验普通 JWT 的 authVersion claim、Redis 最终值、DB 最终值、Outbox 状态和 Gateway 放行/拒绝。
- 并发失败、MFA 拒绝、Token 签发失败均不得产生版本回退或不一致的缓存初始化副作用。
- 记录屏障时序、PG事务/版本、Redis GET/SET/INCR轨迹、Gateway结果、测试数、exit code、日志路径。

PG-048、REDIS-048 均为 `NOT_RUN`。尚未确认 Outbox A3 消费者与该 Redis key 的最终写入协议；必须核对其是否单调、是否使用 claim token fencing、是否会被登录 set 覆盖。

### 24.4 实施准入边界

不直接把 `set` 改成 `max` 或 Redis Lua，也不假定 Redis 单调递增就足以修复 DB/Redis 不一致。先确定 DB `auth_version` 的唯一权威源、key 初始化/缺失恢复协议、Outbox 投影协议、并发写入排序与 Gateway fail-closed SLA，再评审安全的初始化/投影原语。

本轮只新增源码审计与验收设计；未修改 Backend/Gateway/Worker 产品代码、测试代码、V290 或 Redis 配置；未连接 PostgreSQL、Redis 或 Gateway；不构成运行时实施批准。

## 25. BFF / Mobile / OAuth2 续期路径的授权版本传播断点（2026-12-09 增量）

### 25.1 BFF Session refresh 从会话重建 AuthContext 时丢失 auth_version

Backend main 基线仍为 `5df7b836c9793bc510819073324b4388827a7a10`。本轮真实读取：
- `BffSessionService.java` Blob `a669afecee2fc980ea529a6ca14ab2b331c4cc79`
- `AuthSession.java` Blob `07eec90e9db6f078fa7f77c41a738de0fb0b73e5`
- `BffSessionController.java` Blob `5de19d3f02a66e05cc0f2d216b87c11887c8fbc2`
- `TokenServiceImpl.java` Blob `889f9052cedd2bb9fde4a181d511935dfd200719`

确认：
1. BFF 首次密码登录 `doLogin` 调用 `authService.authenticate`，再执行 `authVersionStore.set(userId, ctx.authVersion)`，随后签发内部 JWT 并保存 AuthSession。
2. `AuthSession` record 保存 userId、租户、roles、permissions、内部 JWT、会话自身的 `version`，但没有独立的 `authVersion` 字段。其 `version` 是会话版本，不可当作用户授权版本。
3. BFF `refresh(sessionId)` 直接 `tokenService.generateToken(toAuthContext(session), internalJwtTtl())`，不会重新读取数据库用户版本/角色/权限。
4. `toAuthContext(session)` 重建 LoginUser 时仅设置 userId、username、tenantId、memberRole、platformAdmin、roles、permissions，没有设置 authVersion。
5. `TokenServiceImpl.generateToken` 在 authVersion 为 null 时写入默认值 1。

因此，BFF refresh、`me()` 在内部 JWT 过期时的自动续期，以及 MFA session upgrade/rotate 中复用 `toAuthContext(session)` 的签发路径，会把 AuthSession 中缺失的授权版本转换成 JWT `authVersion=1`。当用户真实 DB/Redis 授权版本已大于1且 Gateway 正确执行版本比较时，续期后的 JWT 会因版本不匹配而被拒绝；这是可由源码直接推导的会话续期功能缺陷。更重要的是，续期仍复用 AuthSession 旧 roles/permissions，不会自动刷新权限快照。不能将 `AuthSession.version`（会话乐观版本）误用作 auth_version。

### 25.2 Mobile Refresh 重新读取认证快照，但缺少可见的版本缓存初始化

真实读取：
- `MobileLoginController.java` Blob `2f088861fd3e7ec54159dcf3e19a4ac0b9a0d296`
- `AuthServiceImpl.java` Blob `ab8edf551a4c163e5bf9ea540dc7f1de2c51571f`
- `TokenServiceImpl.java` Blob `889f9052cedd2bb9fde4a181d511935dfd200719`

`/auth/mobile/refresh`：
1. 以 Refresh Token 哈希读取 Redis 记录，提取 userId/tenantId/deviceId；
2. 先 `redis.delete(oldRefreshKey)`；
3. 再 `authService.authenticateExternal(userId, tenantId)` 重新读取用户、角色和权限；
4. 调用 `issue` 生成新 Access/Refresh Token。

正面行为：它不是简单复制旧 Access JWT claims，而是重新加载当前认证上下文。

缺口：
- `MobileLoginController` 没有注入/调用 `AuthVersionStore.set`；该类 login/refresh 都通过 `issue -> TokenService.generateToken` 签发 JWT。故本控制器本身没有为 mobile 用户初始化/修复 Gateway 所需的 Redis authVersion key。若该 key 未由其他受控流程初始化，Gateway 的缺失 key fail-closed 会拒绝 mobile JWT；需通过实际部署/配置确认是否另有初始化者。
- Refresh Token 在重新认证、生成新令牌前已删除；后续 DB/权限查询、签发或 Redis 写入失败会使旧 Refresh Token 已消费但新 Token 未完整签发。该问题是刷新可靠性/恢复语义，不等同于授权绕过。
- Refresh Token 记录当前仅编码 userId/tenantId/deviceId/deviceName；本次读取未见 family/rotation lineage 或重放检测证据。不得直接断言没有其他设备级防重放机制，需补完整审计。

### 25.3 OAuth2 opaque token 属于独立授权域，未见 auth_version 联动

真实读取：
- `OAuth2Controller.java` Blob `054aefcbd2fa90f4f74dc0cdc9bfd3480580b335`
- `OAuth2Repository.java` Blob `8edefba080909e351d0c82e1eea5089c3d2bc8ae`

OAuth2 授权服务器签发的是数据库保存 SHA-256 的不透明随机 Access/Refresh Token，不是普通 `onevue-api` JWT。刷新时查找 active REFRESH token、撤销旧 refresh，再基于原 TokenRow 的 userId/tenantId/authorizationId/scopes 签发新 token pair；该路径不调用 AuthService、AuthVersionStore 或 TokenService。

`findActive(type, hash)` 的 SQL 条件只校验 token type/hash、`revoked=FALSE`、未过期；`introspect` 依赖该查询返回 active；`userinfo` 也只按 ACCESS token hash 查询有效 token 后读取用户资料。本次读取未见这些查询联查用户 `auth_version`、用户状态或 `oauth_authorization.status`。因此，不能把普通 JWT Gateway authVersion Filter 的撤权覆盖范围延伸到 OAuth2 opaque token。若这些 Token 被下游服务作为 API 凭证接受，角色/权限变更、用户停用或授权记录撤销是否即时失效，必须由资源服务器 introspection/撤销策略明确保证。

此结论仅限定于当前读到的 OAuth2 Controller/Repository 路径；下游资源服务器是否每次 introspect、是否额外校验 scope/用户状态仍 `NOT_VERIFIED`。

### 25.4 新增验收项

- **AUTHZ-WRITE-040 / BFF-049**：创建 auth_version=V>1 用户，BFF 登录保存会话，触发内部 JWT refresh、me 自动 refresh、MFA upgrade/rotate；断言签发 JWT 的 authVersion 始终等于权威用户版本，且角色/权限快照满足已批准的一致性语义。覆盖 Redis V、V+1、miss、error。
- **AUTHZ-WRITE-041 / MOBILE-050**：mobile login/refresh 在 Redis key 缺失、存在 V、DB 为 V+1 时的行为；断言版本初始化/更新协议明确、不得回退；Refresh Token 在认证/签发失败时的消费/补偿符合原子轮换契约；重复使用旧 token 必须按批准策略拒绝并记录审计。
- **AUTHZ-WRITE-042 / OAUTH2-051**：OAuth2 opaque access/refresh token 在角色权限变更、auth_version bump、用户停用、授权记录撤销、refresh rotation 和 token replay 后，introspect/userinfo/资源服务器的最终行为符合统一撤权 SLA。至少检查实际资源服务器是否强制 introspection，而不是只检查授权服务器响应。
- **BFF-049、MOBILE-050、OAUTH2-051 均 NOT_RUN**；本轮没有运行 PostgreSQL/Redis/Gateway 或资源服务器测试。

### 25.5 边界与建议顺序

先修复 BFF AuthSession 对 authVersion 的显式持久化/恢复契约，并决定 refresh 是否重新读取权威用户和授权快照；不能把 session `version` 复用为 authVersion。随后统一 mobile Redis 版本初始化与 Refresh Token 原子轮换。OAuth2 opaque token 必须单独决定 introspection 强制策略、授权记录状态检查和撤权传播，不能仅依赖普通 JWT Filter。

本轮仅静态审计并更新 Code History Draft；未修改 Backend/Gateway/Worker 产品代码、测试代码、V290、Redis 配置或 OAuth2 schema；未部署、未启用 Worker、未合并 PR。

## 26. OAuth2 客户端绑定缺失与 BFF 续期测试漏检（2026-12-09 增量）

### 26.1 OAuth2 Refresh / Introspection / Revoke 未将令牌绑定到认证客户端

Backend main：`5df7b836c9793bc510819073324b4388827a7a10`。

源码：
- `OAuth2Controller.java` Blob `054aefcbd2fa90f4f74dc0cdc9bfd3480580b335`
- `OAuth2Repository.java` Blob `8edefba080909e351d0c82e1eea5089c3d2bc8ae`
- `V62__oauth2_full.sql` Blob `d9389877bdaa551c764c38333e92f66ee364768d`

已确认的执行链：
1. `/token` 先按请求 client_id 查出启用客户端，并验证该客户端 secret。
2. `grant_type=refresh_token` 后，`refresh(client, token)` 调用 `repository.findActive("REFRESH", hash)`。
3. `findActive(type, hash)` SQL 仅按 type/hash/revoked/expiry 查询，未附加 `client_id=:authenticatedClientId`。
4. 查出的 TokenRow 保留原始 clientId、authorizationId、scopes，但 `issuePair(client,row)` 使用当前认证的 Client.clientId 写入新 token，同时沿用原 TokenRow 的 tenantId/userId/authorizationId/scopes。

由此形成跨客户端绑定缺口：若 Client-B 的有效凭据持有人获得 Client-A 的 Refresh Token，当前代码会查到 A 的 Refresh Token，并在撤销旧 token 后，为 Client-B 签发新 token pair，却继承 A 的用户、租户、授权 ID 和 scopes。需要用双客户端隔离集成测试复现；这是源码级高置信风险，不代表已观察到真实攻击。

另外：
- `/introspect` 验证当前 client secret 后，同样按全局 type/hash 调用 `findActive`，没有比较返回 row.clientId 与认证 clientId。Client-B 可查询其持有的 Client-A Access Token 是否 active，并获得 client_id/sub/scope/exp 信息。
- `/revoke` 验证当前 client secret 后调用 `revoke(hash)`；Repository UPDATE 只按 token_hash，没有 client_id 约束。Client-B 若持有 Client-A token，可撤销 A 的 token。
- `consumeCode(clientId,hash)` 明确带 clientId 条件，说明授权码兑换路径有客户端绑定；不能将其正确性推及 Refresh/introspection/revoke。
- Client record 包含 `grantTypes`，但本次完整读取的 `/token` 分支只校验客户端启用状态与 secret，再 switch grantType；没有看到将请求 grantType 与 client.grantTypes() 对照。应独立验证未授权 grant 被接受的可能性。
- `oauth_authorization.status` 在 `hasActiveAuthorization` 中用于跳过 consent 判断，但 `findActive` / refresh / introspect / userinfo 本身未 join 授权记录状态。撤销授权后既有 token 的即时失效语义尚未闭合。

修复设计必须以“token行绑定的 client_id 与已认证 client_id 相等”为必要条件，并确保 Refresh 的查找/消费/新 token pair 签发在可证明的原子边界内；introspection 和 revoke 同样实施客户端所有权约束。不能仅在 Controller 里做一次非原子预检查而忽略 Repository SQL 的边界。Refresh token rotation 需要双请求竞争时只允许一次消费；事务边界和并发唯一性须独立验收。

### 26.2 BFF 现有测试覆盖续期行为，但没有覆盖授权版本 claims

测试源码：
- `BffSessionServiceTest.java` Blob `dc15d03f08d908b418db3d780d9fe2e82adaa69d`
- `AuthSessionCodec.java` Blob `2ca2cac12c2571448d343c5a59351bb7e33eb529`
- `AuthSession.java` Blob `07eec90e9db6f078fa7f77c41a738de0fb0b73e5`
- `TokenServiceImpl.java` Blob `889f9052cedd2bb9fde4a181d511935dfd200719`

BFF 测试已存在 `refreshRotatesInternalJwtWithoutExtendingSession`，也覆盖 MFA verify/confirm/recovery 等流程，但：
- 测试 `context()` fixture 没有设置 `LoginUser.authVersion`；
- AuthSession fixture 只设置会话 `version=1`，AuthSession 模型本身没有 authVersion 字段；
- refresh 测试 mock TokenService 返回字符串 `new-jwt`，只断言字符串被存回会话，没有解码/验证 JWT 的 `authVersion`、roles、permissions；
- MFA rotate/upgrade 测试同样 mock TokenService，没有检查 claims。
因此现有测试能证明“会话刷新并替换 JWT 字符串”，不能证明“刷新 JWT 携带正确用户授权版本和当前授权快照”。这解释了为何版本缺失可漏过已有测试。

`AuthSessionCodec` 直接 Jackson 序列化/反序列化 record。若未来为会话增加 authVersion，必须定义旧 Redis JSON 会话无该字段时的兼容处理：不能静默回退默认1；应按明确策略强制重新认证、重新加载权威上下文或撤销旧会话，并考虑滚动部署期间旧/新实例互读格式。

### 26.3 测试仓库覆盖盘点

基于 Backend main 完整 Git Tree（3810项，`truncated=false`）：
- 存在 `BffSessionServiceTest`、`BffSessionControllerTest`、`AuthSessionCodecTest`、`RedisAuthSessionStoreIT`、Gateway `BffSessionTokenResolverTest`。
- 未发现 `MobileLoginControllerTest`。
- 未发现 auth OAuth2 Controller/Repository 的 OAuth2 专项测试类。
- 未发现上述测试针对 BFF JWT claims 中 authVersion 的断言。
- 这只是当前 main 测试文件路径覆盖盘点；不能证明不存在其他通用集成测试或外部测试仓库，相关全局覆盖仍 `NOT_VERIFIED`。

### 26.4 新增验收项

- **AUTHZ-WRITE-043 / OAUTH2-052**：两个启用客户端 A/B，A 签发的 Refresh Token 交由 B 认证调用 refresh；必须拒绝且不得撤销 A token、不得签发 B token。正确客户端 A 刷新成功；同一 Refresh Token 两个并发请求只允许一个成功。
- **OAUTH2-053**：B 对 A Access Token 执行 introspect/revoke 必须按规范拒绝或不暴露状态，且不能撤销 A token；A 自己操作行为正确。
- **OAUTH2-054**：请求 grant_type 必须属于 client.grantTypes 白名单；客户端未配置 refresh_token 时拒绝刷新。
- **OAUTH2-055**：授权记录撤销后，既有 Access/Refresh Token 的 introspect、userinfo、refresh 和资源服务器行为符合撤权契约。
- **BFF-056**：真实 JWT 解码断言 BFF login/refresh/me 自动 refresh/MFA confirm/verify/recover/rotate 的 authVersion 与权威用户版本一致；测试版本至少覆盖 1、2、V+1；旧 Redis Session JSON 不得默认签出版本1。
- **BFF-057**：角色/权限更新与 BFF Session 旧快照交错，验证续期时按批准语义刷新或拒绝旧权限，不得静默续发旧授权快照。
- **OAUTH2-052..055、BFF-056..057 均 NOT_RUN**。

### 26.5 风险排序与实施边界

1. OAuth2 跨客户端 Refresh / introspect / revoke 所有权边界：优先级最高，先补双客户端隔离测试，再修 Repository 查询与原子轮换。
2. BFF authVersion 持久化和 claims 回归测试：紧随其后，兼顾 Redis 旧会话 JSON 的滚动兼容。
3. OAuth2 grantTypes 与 authorization.status 生效语义。
4. Mobile 版本初始化与 Refresh Token 原子消费恢复。

本轮只增加源码审计和测试覆盖矩阵；未修改 Backend/Gateway 产品代码、测试代码、V290、OAuth2 schema、Redis 配置；未运行本地测试、PostgreSQL、Redis 或 OAuth2 资源服务器；未部署或合并。


## 27. OAuth2 Scope 授权边界、Consent 重放与 Token 单次消费竞态（2026-12-09 增量）

Backend main：`5df7b836c9793bc510819073324b4388827a7a10`。

真实源码：
- `OAuth2Controller.java` Blob `054aefcbd2fa90f4f74dc0cdc9bfd3480580b335`
- `OAuth2Repository.java` Blob `8edefba080909e351d0c82e1eea5089c3d2bc8ae`
- `V62__oauth2_full.sql` Blob `d9389877bdaa551c764c38333e92f66ee364768d`

### 27.1 请求 Scope 没有在授权服务器端与 Client 许可范围求交集

`authorize(client_id, redirect_uri, scope)` 当前逻辑：
- redirect_uri 与 client.redirectUris() 做精确包含检查；
- scope 非空时直接使用请求值，否则使用 client.scopes()；
- 之后将 scopes 传给 consentPage 或 issueCode；
- `issueCode` 将 scopes 原样写入 `oauth_authorization` 与 CODE token。

`consentSubmit` 从 POST 表单读取隐藏字段 client_id、redirect_uri、scope、state：
- 重新查询 client，但没有再次检查 redirect_uri 是否属于 client.redirectUris()；
- scope 直接采用表单值，没有与 client.scopes() 求交集或拒绝超范围请求；
- 然后调用 issueCode。
因此 Consent POST 没有建立可信的服务端授权请求状态绑定。用户可篡改隐藏字段，尤其是 scope；redirect_uri 可利用性依赖完整浏览器流程，必须用真实 HTTP 集成测试确定，当前只标源码缺口。

还需检查 scope 语法、未知scope拒绝策略、scope与资源/权限映射、已存在 ACTIVE authorization 时是否限制新请求scope、全局CSRF配置、SameSite cookie与state校验。不能仅凭当前Controller断言完整CSRF漏洞。

### 27.2 授权码和 Refresh Token 消费不是原子单次消费

`OAuth2Repository.consumeCode(clientId, hash)`：
1. SELECT 未撤销、未过期且匹配 clientId 的 CODE；
2. 得到 TokenRow 后，另一个 SQL 按 id UPDATE revoked=TRUE；
3. 返回先前读取的 row。

`OAuth2Controller.refresh(client, refreshToken)`：
1. `findActive("REFRESH", hash)`；
2. 得到 TokenRow 后执行 `revoke(hash)`；
3. 再 `issuePair(client,row)`。

两条路径都没有在当前可见 SQL 中使用 `UPDATE ... WHERE revoked=FALSE RETURNING ...` 或行锁/事务条件消费。两个并发请求可在对方撤销前都读到有效行；随后各自尝试撤销并签发 Token Pair。Repository 方法没有显式事务契约；本次静态读取未证明 Controller 调用链被外层事务包裹。需双连接 PostgreSQL 竞争测试确认实际结果，不能直接宣称已复现。

`issuePair` 先插 ACCESS 再插 REFRESH，缺少当前方法级原子配对证据；第二次插入失败时可能留下仅 ACCESS 的部分签发，需验证事务回滚。

### 27.3 创建授权记录后按“最新 ID”回查存在并发错配

`createAuthorization` 先 INSERT `oauth_authorization`，再执行按 tenant_id/client_id/user_id 查询、`ORDER BY id DESC LIMIT 1` 的 SQL，取 id 后插入 CODE token。

同一用户对同一客户端并发创建授权时，后执行的 SELECT 可能读到另一个请求刚插入的更大 id，从而把 CODE token 关联到错误 authorization_id。当前查询缺少本次 INSERT 的唯一关联键，也没有使用 INSERT ... RETURNING id。需要确定性并发测试；不能以自增 id 的常见顺序保证归属正确。

### 27.4 授权撤销与资源服务器验证边界

本轮读取 Gateway、System、File、BPM SecurityConfig：
- Gateway、System、File 配置的是 JWT Resource Server decoder；未见 OAuth2 opaque token introspection client/filter 配置。
- BPM 是独立 Servlet JWT Resource Server，同样只见 JWT decoder。
- OAuth2 Controller 签发 opaque access/refresh token；/userinfo 直接按 token hash 查 active access token。

因此已读取的主要资源服务器安全配置没有显示会自动对 opaque token 调用 /introspect。实际下游是否通过其他业务调用接收 opaque token 尚未全仓追完，标记 `NOT_VERIFIED`。不能假设 opaque token 的授权撤销天然传播到普通 JWT Gateway 链。

源码：
- Gateway `SecurityConfig.java` Blob `a1b4955e339f6b66c04e7c1944621eca1e35207c`
- System `SecurityConfig.java` Blob `78020cb6a0efe7e5043655f2482757b6b2f93d9b`
- File `FileSecurityConfig.java` Blob `febd0f63fedb9864e0304506a6d3208e830ae9bb`
- BPM `BpmSecurityConfig.java` Blob `92da2204c9d457becaf354716a375a6281f21176`

### 27.5 新增验收项

- **OAUTH2-056 / AUTHZ-WRITE-045**：请求 scope 超出 client.scopes 时拒绝或按批准规则求交集；Consent POST 篡改 scope 不得扩大授权。
- **OAUTH2-057**：Consent POST 篡改 redirect_uri/client_id 必须拒绝；授权请求上下文绑定原始登录会话、客户端、redirect_uri、scope、state，且只能消费一次。
- **OAUTH2-058 / PG-056**：两个独立 PostgreSQL 连接并发兑换同一 authorization code，只允许一个成功、只签一组 Token。
- **OAUTH2-059 / PG-057**：两个独立 PostgreSQL 连接并发刷新同一 Refresh Token，只允许一次消费和一组新 Token Pair。
- **OAUTH2-060 / PG-058**：并发创建同一 user/client 的两条授权记录，分别生成 CODE，断言每个 token.authorization_id 精确指向本次创建的授权行。
- **OAUTH2-061 / PG-059**：ACCESS/REFRESH 成对签发的第二条 INSERT 故障时，第一条按原子契约回滚。
- **OAUTH2-062**：ACTIVE authorization 改为 REVOKED 后，Refresh、Introspect、UserInfo 和所有实际资源服务器对其 ACCESS/REFRESH token 一致拒绝。
- **OAUTH2-056..062 全部 NOT_RUN**；当前未运行真实 PostgreSQL 双连接竞争、HTTP Consent 篡改或资源服务器测试。

### 27.6 处理顺序与边界

1. Scope 超范围拒绝、Consent 服务端请求绑定和 redirect_uri 再校验；
2. 授权码/Refresh 原子单次消费；
3. createAuthorization INSERT RETURNING 与授权行、CODE token 同事务；
4. ACCESS/REFRESH 成对签发事务；
5. authorization.status 撤销传播与 opaque-token 资源服务器接入契约。

本轮仅静态源码审计并更新 Code History Draft；未修改 Backend/Gateway 产品代码、测试代码、数据库迁移或 OAuth2 schema；未运行本地 Runner、PostgreSQL、Redis、HTTP 集成或资源服务器测试；未部署、未启用 Worker、未合并。


## 28. OAuth2 Client ID 跨租户歧义、客户端删除残留令牌与授权管理非原子边界（2026-12-09 增量）

Backend main：`5df7b836c9793bc510819073324b4388827a7a10`。

真实源码：
- `OAuth2Repository.java` Blob `8edefba080909e351d0c82e1eea5089c3d2bc8ae`
- `OAuth2Controller.java` Blob `054aefcbd2fa90f4f74dc0cdc9bfd3480580b335`
- `V61__oauth2.sql` Blob `5514c0cbefd531414689be9a6704e94a0a6cc1fb`
- `V62__oauth2_full.sql` Blob `d9389877bdaa551c764c38333e92f66ee364768d`
- `OAuth2ClientService.java` Blob `067491452cc19cf27890a039e6ec54e2e43266e4`
- `OAuth2ClientController.java` Blob `4aeeef21b3d8e5220c68117ae6c90ac543f00446`

### 28.1 client_id 只在租户内唯一，但认证查询按全局 client_id 取 LIMIT 1

V61 建表约束：
`CONSTRAINT uk_oauth_client UNIQUE (tenant_id, client_id)`。
没有全局 `UNIQUE(client_id)`。

管理端 `OAuth2ClientService.create/update` 都按当前 TenantContext 写入租户内客户端，因此不同租户可以合法创建相同 client_id，但各自 secret、redirect_uris、grant_types、scopes、resources 均可能不同。

认证端 `OAuth2Repository.findClient(clientId)` SQL：
`FROM oauth_client WHERE client_id = :clientId AND status = 'ENABLED' LIMIT 1`
未传 tenant_id，也没有排序或全局唯一约束。

影响路径：
- `/authorize` 先读取当前 BFF 会话 view.tenantId，再调用全局 findClient(clientId)；后续 createAuthorization 使用 view.tenantId，却使用 findClient返回的 Client 配置。
- `/token` 根据 client_id/secret 调用同一全局 findClient，多个租户存在同名 client_id 时，可能命中另一个租户的记录，选择结果不确定。
- client_id 相同的多个租户中，若一个被禁用、另一个启用，查询只会选中某个启用记录；无法表达调用方所属租户的唯一身份。
- client_id + secret 并不是跨租户唯一身份，因为 secret 仅随某条被任意选中的记录校验。

这不是“已复现跨租户越权”的结论，而是数据模型和查询条件不一致：租户内唯一的标识被当作全局唯一标识使用。必须先决定OAuth Client的身份域：
A. 全局客户端：改为全局唯一client_id，并进行历史冲突清理；
B. 租户客户端：所有认证/授权入口必须从可信租户上下文或明确注册域解析 tenant_id，并以 (tenant_id, client_id) 查找。
不能在未确定客户端身份域前仅加全局唯一约束或随意取第一条。

### 28.2 删除/停用客户端没有同步撤销其已有授权和 Token

`OAuth2ClientService.delete(id)` 只执行：
`DELETE FROM oauth_client WHERE id=:id AND tenant_id=:tenantId`。

V61 中 oauth_authorization、oauth_token 都没有声明指向 oauth_client 的外键；它们保存 tenant_id/client_id 字符串。删除客户端不会由数据库级联清理或撤销相关授权/Token。

`OAuth2ClientService.update` 可将 client.status 改为非 ENABLED；但：
- `/introspect` 认证当前调用方 client 后，按全局 type/hash 查询 Access Token，不检查被 introspect 的 Token 所属客户端是否仍存在/启用；
- `/userinfo` 按 token hash 查 active Access Token，不检查对应 oauth_client 是否存在/启用；
- 已签发 Access Token 的资源服务器是否在每次请求时检查客户端状态尚未证明。
因此删除/停用客户端后的既有 Token 生命周期未定义，存在残留授权继续可用的风险。必须制定删除/停用语义：即时撤销所有关联 Token、撤销授权记录、保留审计墓碑，还是允许已签发Token自然到期；不可默默依赖客户端行删除。

密钥轮换 `rotate(id)` 仅更新 client_secret_cipher，没有撤销既有 Token。是否要求密钥轮换同时撤销会话/Token需明确安全契约。

### 28.3 管理端删除授权是两个独立 SQL，缺少原子事务证据

`OAuth2ClientService.deleteAuthorization(id)`：
1. DELETE oauth_token WHERE authorization_id=:id AND tenant_id=:tenantId；
2. 然后 DELETE oauth_authorization WHERE id=:id AND tenant_id=:tenantId。

当前方法未见显式 TransactionalOperator/事务契约。若第二步失败，授权行可能保留但 Token 已被删除；若未来调整顺序，失败窗口也会不同。管理端更新授权状态也只更新 oauth_authorization，不同步标记其 Access/Refresh/Code Token revoked；而运行时 findActive/introspect/userinfo查询均未关联 authorization.status。

这使授权记录状态和令牌状态可能分离。需要将管理端授权撤销、token撤销和审计写入放入明确事务/Outbox契约，并在运行时查询侧定义权威状态。

### 28.4 新增验收项

- **OAUTH2-063 / TENANT-063**：两个租户创建同名 client_id、不同 secret/redirect/scopes；authorize/token 必须按明确客户端身份域确定唯一租户，不允许 LIMIT 1 随机命中。
- **OAUTH2-064 / TENANT-064**：同名 client_id 在租户 A/B 并存，A 的客户端凭据不得在 B 的 BFF 会话或授权请求中使用；反向同样测试。
- **OAUTH2-065**：删除客户端后，关联 authorization、CODE、ACCESS、REFRESH 按批准策略处理；不得残留意外可用 Token。
- **OAUTH2-066**：禁用客户端后，introspect、userinfo、refresh、token exchange与资源服务器按统一策略拒绝或允许已签发 Token。
- **OAUTH2-067**：密钥轮换后的旧 Access/Refresh Token 按明确契约处理，且不影响其他租户同名客户端。
- **OAUTH2-068 / PG-060**：管理端删除授权在删除 token 后、删除 authorization 前注入故障，验证事务原子回滚及审计一致。
- **OAUTH2-069 / PG-061**：授权状态改为 REVOKED 与并发 refresh/introspect/userinfo 竞争，证明线性化撤权语义。
- **OAUTH2-063..069 全部 NOT_RUN**。

### 28.5 实施准入与边界

1. 首先由架构决策明确 OAuth Client 是全局主体还是租户主体；当前V61约束明显是租户内唯一，代码却按全局查询，必须先统一身份域。
2. 明确客户端删除、禁用、密钥轮换的 Token/Authorization 失效契约。
3. 修复授权撤销事务和运行时状态联查，明确审计/Outbox。
4. 与第26节跨客户端Token ownership、第27节原子消费及Scope边界合并成一套双租户/双客户端集成测试矩阵。

本轮仅静态源码审计和 Code History Draft 更新；未修改 Backend/Gateway 产品代码、测试代码、V61/V62迁移或数据库结构；未运行本地 Runner、PostgreSQL、Redis、HTTP 集成或资源服务器测试；未部署、未启用Worker、未合并。


## 29. OAuth2 PKCE 缺失、授权请求状态未绑定、Consent 回调校验缺口与 GET 授权副作用（2026-12-09 增量）

Backend main：`5df7b836c9793bc510819073324b4388827a7a10`。

源码：
- `OAuth2Controller.java` Blob `054aefcbd2fa90f4f74dc0cdc9bfd3480580b335`
- `OAuth2Repository.java` Blob `8edefba080909e351d0c82e1eea5089c3d2bc8ae`
- Gateway `CsrfWebFilter.java` Blob `5ecaff6c00c66f4a681a34a4e9134f943c5bebd0`
- Gateway `SecurityConfig.java` Blob `a1b4955e339f6b66c04e7c1944621eca1e35207c`
- Auth `SecurityConfig.java` Blob `858af50431a1c177ad2b6660c5346d4f1a79a4ed`
- CSRF 测试 `CsrfWebFilterTest.java` Blob `43e0ea631b9dc2db93d80f4dcba56584767f96a9`
- OAuth2 Client 管理 Controller `OAuth2ClientController.java` Blob `4aeeef21b3d8e5220c68117ae6c90ac543f00446`

### 29.1 授权码流程未实现 PKCE

全仓库代码搜索 `code_challenge`、`code_verifier`、`code_challenge_method` 无结果；当前 OAuth2Controller:
- /authorize 不接收 code_challenge / code_challenge_method；
- createAuthorization 不存 challenge；
- /token authorization_code 分支只按 client_id + code hash 调用 consumeCode；
- Token 请求不要求 code_verifier；
- 授权码记录/查询字段没有 PKCE challenge。

结论：当前 authorization_code 流程没有可见的 PKCE 绑定。对无法安全保存 client_secret 的公共客户端，授权码被截获后缺少客户端持有者证明；必须将 PKCE S256 作为公共客户端强制机制，并定义机密客户端是否也强制。需要真实端到端截获/错误 verifier 拒绝测试，不能只用单元测试证明。

### 29.2 state 只回显，不与发起请求绑定

/authorize 接收 state，并在 issueCode 重定向时回显；consentPage 把 state 写入隐藏表单；consentSubmit 读取隐藏字段并直接回显。未看到服务端存储原始授权请求、会话绑定 state、nonce 或一次性消费记录。

state 是客户端生成值，授权服务器不应替客户端伪造其安全语义；但授权服务器必须保证在授权流程中没有把一个浏览器会话的 consent 结果串到另一客户端/另一 redirect URI。当前流程未建立服务端不可篡改的请求关联记录，且隐藏表单字段完全由客户端浏览器控制。需以授权请求句柄/服务端状态记录绑定 client、tenant、user/session、redirect_uri、scope、state及过期时间，并一次性消费；不能仅把 state 放在 HTML hidden input。

### 29.3 Consent POST 不重新验证 redirect_uri、scope、客户端授权请求

GET /consent 接收 client_id/redirect_uri/scope/state 后，仅查询客户端并渲染表单；没有验证 redirect_uri 是否属于该 Client，也没有确认此 GET 对应一个先前有效的 /authorize 请求。

POST /consent 读取 hidden client_id、redirect_uri、scope、state，重新 findClient(clientId)，然后直接 issueCode(view, client, redirectUri, scopes, state)。该分支没有再次检查 redirect URI allowlist，也没有把 scopes 与 client.scopes 求交集或拒绝越界值。

因此，Consent页面不是对前一授权请求的可信确认：可直接访问Consent URL构造一组表单参数，若用户在已登录会话中完成确认，授权码可能被发往未注册的redirect URI，scope也可能超出注册范围。CSRF控制不能替代授权请求完整性与字段重验证。

### 29.4 redirect URI 使用字符串 contains 而非精确注册项匹配

/authorize 当前检查 `client.redirectUris().contains(redirectUri)`。数据库字段是逗号分隔的 VARCHAR，并没有结构化 redirect URI 表。字符串子串匹配不是精确URI集合匹配，可能把注册值的一部分误当成合法redirect URI。必须按规范化、精确字符串相等的注册集合匹配，并明确禁止通配符/模糊前缀；对URI组件的规范化需避免改变安全语义。

### 29.5 GET /authorize 可能创建授权码；CSRF豁免和Consent表单存在组合风险/功能待验证

/authorize 是 GET，但在 consentRequired=false 或 hasActiveAuthorization=true 时直接调用 issueCode，创建授权记录和 CODE token，并重定向。GET请求因此有持久化副作用。浏览器对跨站顶层导航通常会附带 SameSite=Lax Cookie；当前 Gateway CsrfWebFilter 对 GET/HEAD/OPTIONS 全部视为 safe method，不执行 CSRF校验。需要验证 SameSite配置、BFF session cookie策略和真实浏览器行为，不能把GET默认安全等同于无副作用。

Consent POST 的 HTML form 是普通 form，没有设置 X-CSRF-Token header；CsrfWebFilter 对携带 session cookie 的非安全方法要求 CSRF Cookie/Header 双提交，并校验 Origin/Referer。若该过滤器在实际部署启用且覆盖此路由，原生 HTML form POST无法自行添加自定义 header，可能导致合法Consent无法提交。此项是代码组合推导，必须以实际Gateway filter chain + 浏览器测试确认；不能仅因存在CSRF过滤器就宣称Consent已安全，也不能未验证就断言生产一定无法使用。

### 29.6 新增验收项

- **OAUTH2-070 / PKCE-070**：S256 challenge绑定授权请求和授权码；缺失/错误/重用verifier拒绝；plain方法策略明确。
- **OAUTH2-071 / STATE-071**：跨会话、跨客户端、跨租户、过期、重放、表单篡改state均拒绝；服务端授权请求记录一次性消费。
- **OAUTH2-072 / REDIRECT-072**：直接调用Consent GET/POST伪造redirect_uri、篡改hidden字段、子串/前缀/编码/端口/路径差异均拒绝；精确匹配注册redirect URI。
- **OAUTH2-073 / SCOPE-073**：Consent GET/POST篡改scope、添加未知scope、删除scope、重复scope；服务端只按注册授权策略接受，授权码和Token scopes一致。
- **OAUTH2-074 / CSRF-074**：在真实Gateway配置启用下，验证GET /authorize跨站顶层导航副作用、Cookie SameSite、Origin；验证原生Consent form的CSRF token/header注入与拒绝行为。
- **OAUTH2-075 / BROWSER-075**：使用独立BrowserContext验证完整授权流程，不读取/操作用户现有浏览器会话；记录真实redirect和授权码交换行为。
- **OAUTH2-070..075 全部 NOT_RUN**。

### 29.7 实施边界

1. 先明确OAuth2服务器是否承诺RFC 6749/7636兼容及支持哪些客户端类型；若是，PKCE、精确redirect URI、state请求关联、scope边界需作为基线。
2. 将授权请求写为短生命周期服务端记录；Consent GET仅读取请求句柄，POST只接受句柄+决策，不接受浏览器重写授权关键字段。
3. 统一 authorize、consent、token 三阶段的 client/tenant/redirect/scope/PKCE 约束。
4. 将GET副作用和CSRF浏览器兼容性放在真实Gateway链路验证，不凭静态阅读宣布漏洞已利用或修复。

本轮只做源码静态审计与 Code History Draft 文档更新；没有修改 Backend/Gateway 产品代码、测试代码或数据库迁移；没有运行本地 Runner、PostgreSQL、Redis 或浏览器E2E；没有部署、合并或启用 Worker。


## 30. OAuth2 Token 端点客户端所有权校验缺失与跨客户端令牌操作（2026-12-09 增量）

Backend main：`5df7b836c9793bc510819073324b4388827a7a10`。

源码：
- `OAuth2Controller.java` Blob `054aefcbd2fa90f4f74dc0cdc9bfd3480580b335`
- `OAuth2Repository.java` Blob `8edefba080909e351d0c82e1eea5089c3d2bc8ae`
- `V61__oauth2.sql` Blob `5514c0cbefd531414689be9a6704e94a0a6cc1fb`

### 30.1 /revoke 认证调用客户端，但撤销SQL没有客户端所有权条件

`OAuth2Controller.revoke`：
1. 从Basic或form读取client_id/client_secret；
2. `repository.findClient(clientId)`并比较secret；
3. 对提交token计算SHA-256；
4. 调用`repository.revoke(hash)`。

`OAuth2Repository.revoke` SQL仅为：
`UPDATE oauth_token SET revoked = TRUE WHERE token_hash = :hash`。

没有`client_id`、`tenant_id`、token type或授权记录所有权条件，也没有先读取TokenRow并核对其clientId。V61的token_hash唯一性不能替代OAuth Client ownership。客户端A若持有/获知客户端B的Token值，可通过A自身有效凭据请求撤销B的Token；是否存在可利用的Token泄漏渠道另需评估。至少当前实现未执行规范所要求的客户端归属检查。

### 30.2 Refresh Token 读取与重签没有核对原Token的client_id

`refresh(client, refreshToken)`：
- `findActive("REFRESH", hash)`只按type/hash/revoked/expiry查询；
- 未要求`row.clientId() == client.clientId()`；
- 随后按hash撤销；
- `issuePair(client,row)`使用当前已认证客户端的clientId签发新ACCESS/REFRESH，但保留旧row的tenantId/userId/authorizationId/scopes。

因此，只要客户端A拿到客户端B的有效Refresh Token，代码没有在使用前拒绝客户端不匹配；反而可能把B的用户/租户/授权上下文重新签发为A名下Token。结合第28节跨租户同名client_id歧义和第26节客户端绑定问题，这是独立的所有权检查缺失。实际利用仍需掌握对方Refresh Token，不能表述为无需凭据即可接管。

### 30.3 Authorization Code 消费也只匹配 client_id 字符串，不匹配 tenant/client主键

`consumeCode(clientId, hash)`按client_id、type、token_hash查询；没有tenant_id或client数据库主键。token交换使用findClient选出的客户端，再以字符串clientId消费CODE。由于V61允许跨tenant同名client_id，代码不能单靠此条件区分租户客户端。即使令牌hash随机且难以猜测，拿到CODE的另一个同名客户端仍可能进入错误客户端上下文。需要把授权记录绑定不可变client主键/tenant_id，并在交换时同时校验。

### 30.4 /introspect 和 /userinfo 的调用客户端边界不同

/introspect先验证调用客户端secret，再返回按hash找到的ACCESS Token资料，但不验证token所属client与调用客户端是否一致；是否允许资源服务器由任意注册客户端自省任意Access Token，应由协议策略明确，不能默认为客户端私有资源。

/userinfo不验证调用客户端，而是Bearer Token持有者访问用户信息，这通常是预期的资源访问模式；但必须确保Token本身关联的authorization状态、client状态、用户状态和scope满足策略。当前findActive只查token表状态和有效期，不关联authorization/client/user状态。

### 30.5 新增验收项

- **OAUTH2-076 / REVOKE-076**：客户端A不能撤销客户端B的Token；Token不存在/归属不符时按RFC兼容策略响应，不能泄露Token存在性。
- **OAUTH2-077 / REFRESH-077**：A凭据提交B的Refresh Token必须拒绝，且不得撤销B的原Token或签发A的新Token。
- **OAUTH2-078 / CODE-078**：跨租户同名client_id、不同client主键的CODE不能被错误客户端消费；校验tenant/client主键绑定。
- **OAUTH2-079 / INTROSPECT-079**：明确自省权限模型；未授权客户端不能通过猜测/跨租户调用读取其他客户端Token元数据。
- **OAUTH2-080 / USERINFO-080**：authorization/client/user状态撤销后，userinfo与introspect按同一授权状态策略拒绝。
- **OAUTH2-076..080 全部 NOT_RUN**。

### 30.6 修复准入

1. 所有Token操作都必须先解析TokenRow，再对照调用方client主键/tenant域/授权关系作策略判断。
2. revoke SQL改为原子条件更新并返回受影响行，条件至少包含token_hash和经确认的owner策略。
3. refresh/code使用原子单次消费：数据库条件UPDATE ... WHERE revoked=FALSE AND expires_at>CURRENT_TIMESTAMP RETURNING，且绑定client主键/tenant_id；不能先SELECT后无条件UPDATE。
4. Token Pair签发与消费应在同一个明确的R2DBC事务中完成，失败时消费状态与ACCESS/REFRESH插入全部回滚。
5. introspection是资源服务器能力还是客户端私有能力需形成架构决策；不能为了修复越权而误拒绝合法跨客户端资源服务器自省。
6. 与第26-29节的client身份域、PKCE、Consent状态和授权撤销策略一起设计，不做局部补丁。

本轮只进行静态源码审计与 Code History Draft 更新；没有修改 Backend/Gateway 产品代码、测试代码或数据库迁移；没有运行本地 Runner、PostgreSQL、Redis 或浏览器E2E；没有部署、合并或启用 Worker。


## 31. OAuth2 客户端 grant_types / auth_methods 配置未执行，管理面配置与认证行为脱节（2026-12-09 增量）

Backend main：`5df7b836c9793bc510819073324b4388827a7a10`。

源码：
- `OAuth2Controller.java` Blob `054aefcbd2fa90f4f74dc0cdc9bfd3480580b335`
- `OAuth2Repository.java` Blob `8edefba080909e351d0c82e1eea5089c3d2bc8ae`
- `OAuth2ClientService.java` Blob `067491452cc19cf27890a039e6ec54e2e43266e4`
- `V61__oauth2.sql` Blob `5514c0cbefd531414689be9a6704e94a0a6cc1fb`
- `V62__oauth2_full.sql` Blob `d9389877bdaa551c764c38333e92f66ee364768d`

### 31.1 grant_types 存储并返回管理端，但 Token Endpoint 不执行白名单

管理端 create/update 将 `grant_types` 写入数据库，默认 `authorization_code,refresh_token`；Repository.Client record也加载grantTypes。但 OAuth2Controller.token只按请求的grant_type switch：
- `authorization_code` -> exchangeCode
- `refresh_token` -> refresh
没有检查 `client.grantTypes()` 是否包含请求grant_type。

因此管理端将某客户端配置为仅允许authorization_code，运行时仍可接受refresh_token；配置为仅refresh_token仍可走authorization_code。配置的安全策略没有成为服务端授权门禁。实际端点可达且客户端凭据正确即可触发，属于明确的配置执行缺口。

### 31.2 auth_methods 存储并返回管理端，但认证端完全忽略

V62增加`oauth_client.auth_methods`，管理端 create/update保存`client_secret_post,client_secret_basic`，列表返回配置值。但Repository.Client record没有authMethods字段，findClient SQL没有select该列；OAuth2Controller对token/introspect/revoke统一允许：
- Authorization: Basic 凭据；
- form body中的client_id/client_secret。

未按客户端配置限制认证方式。即使管理员只允许client_secret_basic，调用方仍可通过表单提交secret；即使只允许client_secret_post，也可通过Basic认证。配置展示与实际安全行为不一致，也削弱了对凭据传递通道的管理。

### 31.3 客户端注册参数缺少一致性校验

create只验证clientId格式和clientName非空；grant_types、auth_methods、redirect_uris、scopes、resources、TTL没有统一白名单/范围校验。update则允许缺失clientName写空字符串，状态/TTL/列表字段也直接写入。当前表结构没有对这些逗号分隔字段建立规范化约束。

需至少验证：
- grant_types只允许服务器实现并声明支持的值；
- auth_methods只允许实际实现的客户端认证方法；
- public/confidential客户端类型与secret要求一致；
- TTL正数、上下界、access/refresh关系；
- redirect URI按独立精确条目校验；
- scopes/resources必须来自服务端注册目录，拒绝空值/未知值/重复歧义；
- status只允许枚举值，update不允许静默将必填名称写空。

### 31.4 当前测试证据

Backend main tree中OAuth2模块有Controller与Repository源码，但没有找到OAuth2ControllerTest/OAuth2RepositoryTest路径；仅有其他SSO签名/第三方OAuth客户端测试。此结论限定为main tree路径审计，不等同于证明没有任何间接集成测试。

### 31.5 新增验收项

- **OAUTH2-081 / GRANT-081**：客户端只允许authorization_code时，refresh_token必须拒绝；只允许refresh_token时，authorization_code必须拒绝；无效/空grant_types注册拒绝。
- **OAUTH2-082 / AUTH-METHOD-082**：分别只允许client_secret_basic或client_secret_post时，仅允许对应方式；未配置/禁用方式对token/introspect/revoke统一拒绝。
- **OAUTH2-083 / CLIENT-VALIDATION-083**：创建/更新对未知grant/auth method、非法redirect/scopes/resources、非正TTL、未知status、空clientName执行拒绝与事务回滚。
- **OAUTH2-084 / CLIENT-TYPE-084**：机密客户端与公共客户端认证策略分离；公共客户端不得依赖静态client_secret作为唯一证明，并强制PKCE S256。
- **OAUTH2-081..084 全部 NOT_RUN**。

### 31.6 修复准入

1. Repository.Client应显式包含client主键、tenant域、grantTypes、authMethods及client type。
2. Token/Introspect/Revoke共用同一ClientAuthenticator，按注册的auth_methods进行认证，禁止各端点自行解析后绕过策略。
3. grant_type在任何Token读取/消费/副作用之前完成白名单校验。
4. 管理端注册与更新使用共享验证器，拒绝不支持配置，避免UI配置成功但运行时无效。
5. 本节与第28节客户端身份域、第30节所有权校验、第29节PKCE一起评审；不可分别局部修补。

本轮仅静态源码审计与 Code History Draft 更新；未修改Backend/Gateway产品代码、测试代码、迁移；未运行本地Runner、PostgreSQL、Redis或浏览器E2E；未部署、合并或启用Worker。


## 32. OAuth2 客户端查询未限定 tenant_id：数据库租户唯一约束未落实到运行时（2026-12-09 增量）

Backend main：`5df7b836c9793bc510819073324b4388827a7a10`。

源码：
- `OAuth2Repository.java` Blob `8edefba080909e351d0c82e1eea5089c3d2bc8ae`
- `OAuth2Controller.java` Blob `054aefcbd2fa90f4f74dc0cdc9bfd3480580b335`
- `V61__oauth2.sql` Blob `5514c0cbefd531414689be9a6704e94a0a6cc1fb`

### 32.1 Schema允许不同租户存在同名client_id

V61定义：
`CONSTRAINT uk_oauth_client UNIQUE (tenant_id, client_id)`。

这意味着数据库明确允许Tenant A和Tenant B分别注册同一个client_id；唯一性是二元组，不是全局client_id唯一。

### 32.2 Repository.findClient丢弃tenant边界

当前方法签名：
`findClient(String clientId)`。

SQL：
`SELECT ... FROM oauth_client WHERE client_id = :clientId AND status = 'ENABLED' LIMIT 1`。

没有tenant_id过滤，没有ORDER BY，也没有返回多条并让调用者选择。数据库可合法存在多个同名记录时，LIMIT 1可能返回任意一个租户的Client。Client record本身包含tenantId和主键id，但当前查询调用方没有用session tenant验证结果。

### 32.3 所有关键端点复用这个不带租户的查询

- GET /authorize：先取得BFF session view，再调用findClient(clientId)；只检查redirect URI，不检查client.tenantId是否等于view.tenantId。
- GET /consent：取得session view后调用findClient(clientId)，未校验租户相等。
- POST /consent：重新findClient(clientId)，仍未校验租户。
- POST /token：以提交client_id调用findClient(clientId)，再验证secret；未以token的tenant或明确客户端主键选择租户记录。
- /introspect、/revoke：同样以client_id调用findClient(clientId)。

因此这不是单一UI问题，而是共享Repository入口的租户身份解析缺口。授权码创建使用session的tenant_id与选中的client.clientId写入授权表；当选中客户端记录tenant与session不一致时，会产生跨租户混合上下文。token endpoint再按全局client_id消费CODE，使跨租户同名客户端无法被可靠区分。

真实影响取决于部署是否允许跨租户相同client_id（当前Schema明确允许）以及数据中是否存在重复值；必须用真实PostgreSQL测试构造同名client_id来确认实际选中与跨租户行为。源码缺口已确定，运行时利用未复现。

### 32.4 修复设计

1. 将查询改为`findClient(tenantId, clientId)`并强制租户条件；若有全局平台客户端，必须使用显式、不可混淆的独立命名空间与策略，不能依赖LIMIT 1。
2. authorize/consent从BFF session取得tenantId后，验证client.tenantId严格相等；所有错误统一返回invalid_client，避免租户枚举。
3. confidential token endpoint认证需要明确client身份来源：客户端主键/tenant绑定的凭据；如果协议请求不携带tenant，必须通过全局唯一client_id或受控client registry解析，不能从任意同名租户记录中选一条。
4. Authorization、CODE、ACCESS、REFRESH记录应绑定client主键（及tenant_id），所有消费、撤销、自省查询以主键/tenant域作条件。
5. 增加数据库现存重复client_id盘点与迁移冲突处理，但不得擅自把复合唯一约束改成全局唯一，先评估现有多租户语义。

### 32.5 新增验收项

- **OAUTH2-085 / TENANT-CLIENT-085**：Tenant A/B建立相同client_id但不同secret/redirect/scopes；A session只能authorize A，B session只能authorize B；交叉组合拒绝。
- **OAUTH2-086 / CLIENT-LOOKUP-086**：findClient(tenantId,clientId)精确返回单条；不存在、禁用、租户不匹配均拒绝；禁止无租户LIMIT 1。
- **OAUTH2-087 / TOKEN-TENANT-087**：A/B相同client_id下CODE/REFRESH/ACCESS不可交叉消费、刷新、撤销、自省；数据库记录的client主键、tenant、authorization关系一致。
- **OAUTH2-088 / DATA-MIGRATION-088**：盘点真实隔离测试库中跨租户同名client_id；迁移方案保留复合唯一约束语义并验证无数据串租户。
- **OAUTH2-085..088 全部 NOT_RUN**。

### 32.6 PostgreSQL 测试基建复核与安全约束

发现可复用的现有测试设施：
- `IntegrationTestEnvironment.java` Blob `2d1973923a94dd44dc0ebe38e9d82822cb289ec8`：仅允许`onevue_it`或`onevue_it_*`数据库名；分别读取DB URL与app/admin独立凭据；不打印连接串/密码。
- `AuthVersionOutboxRepositoryPostgresIT.java` Blob `0b2e24f8700c4aa93d4b7f39230c508ca67625fa`：真实R2DBC PostgreSQL、TransactionalOperator、两个Repository对象、事件UUID精确清理、并发claim及事务回滚示例。
- `PostgresAuthPersistenceIT.java` Blob `f1b409735c82e26304cf4d28f2cc4f03ceff08e9`：现有认证模块真实PostgreSQL集成测试，但部分fixture固定使用user id=1并确保基线用户存在；OAuth2新增测试不应照搬共享固定用户/宽泛清理模式。
- Root `pom.xml` Blob `3a3f68ffe9eeb73760bd156b756efe6d4bf03b17`：integration profile使用Maven Enforcer要求专用DB URL、app/admin/maintenance credentials、独立Redis与文件存储；Failsafe只选`*IT.java`并要求integration group。

### 32.7 建议新增隔离测试夹具（当前仅方案，未创建）

新测试应使用随机UUID派生的client_id/user_id或隔离schema；app连接只执行业务DML，admin连接只做受控DDL/精确清理；两个并发参与者必须使用独立ConnectionFactory/事务，而不是共享单个Connection。测试结束仅删除本测试拥有的client/token/authorization ID。先校验`ONEVUE_IT_DB_URL`数据库名符合onevue_it策略；任何环境缺失应在Maven Enforcer阶段失败关闭。

建议首批独立测试：
- `OAuth2TenantIsolationPostgresIT`：同名client跨tenant查找/授权拒绝。
- `OAuth2TokenConsumptionPostgresIT`：双连接同时消费同一CODE/REFRESH，恰好一个成功。
- `OAuth2TokenPairAtomicityPostgresIT`：第二条Token insert故障时，验证第一条和旧Refresh消费状态一并回滚。
- `OAuth2AuthorizationLinkagePostgresIT`：并发创建授权，验证INSERT RETURNING关联不串单。
- `OAuth2ClientPolicyPostgresIT`：grant_types/auth_methods/redirect/scope策略实际生效。

这些测试尚未创建或执行；本轮没有发现可直接复用的OAuth2专用PostgreSQL IT类。

本轮仅静态源码、Schema和测试基建审计与 Code History Draft 更新；未修改Backend/Gateway产品代码、测试代码或迁移；未运行本地Runner、PostgreSQL、Redis或浏览器E2E；未部署、合并或启用Worker。


## 33. OAuth2 PostgreSQL 验收执行顺序与夹具准入（2026-12-09 增量）

本节把第28至32节的静态发现收敛为可执行测试批次；只更新 Code History 评审文档，不授权修改 Backend 产品/测试代码，不连接或写入任何非专用测试数据库。

### 33.1 先决边界

1. 测试数据库必须由 `IntegrationTestEnvironment` 校验为 `onevue_it` 或 `onevue_it_*`；缺少 URL、app/admin 凭据或环境隔离条件时立即失败，不回退本地默认库。
2. 所有测试数据使用随机 UUID 派生的 tenant、client、user、authorization、token 标识；禁止固定 user id=1、宽泛清表或删除非本测试创建的记录。
3. app 凭据只执行被测业务 DML；admin 凭据只执行明确受控的 schema/fixture 准备和精确清理。不得将 admin 凭据交给业务 Repository。
4. 每个并发参与者使用独立 ConnectionFactory/连接和事务；观测连接独立。单连接串行执行不能证明竞争行为。
5. 测试执行前后记录数据库名（脱敏）、schema、迁移版本和测试拥有的主键集合；不输出凭据、连接串、Token 明文。
6. 先只创建隔离测试设计与代码评审 PR；本轮未获授权，不修改 Backend 测试源文件或 V290/既有迁移。

### 33.2 第一批：租户身份与客户端策略（先于并发）

| 顺序 | 测试类建议 | 必须证明 | 失败判据 |
|---|---|---|---|
| 1 | OAuth2TenantIsolationPostgresIT | Tenant A/B 可有相同 client_id；authorize/consent/token 必须选中 session/credential 对应的唯一 client 主键；交叉租户拒绝 | 任一端点依赖无 tenant 的 LIMIT 1 或产生混合 tenant/client 关联 |
| 2 | OAuth2ClientPolicyPostgresIT | grant_types、auth_methods、client type、redirect URI、scope、TTL/status 的配置在运行时实际执行 | 管理端配置与 Token/Introspect/Revoke行为不一致 |
| 3 | OAuth2AuthorizationLinkagePostgresIT | 并发创建授权时返回的 authorization 主键与 CODE token 关联同一请求 | 以 ORDER BY id DESC LIMIT 1 回查导致跨请求串联 |
| 4 | OAuth2ConsentIntegrityPostgresIT（需 HTTP 层配合） | state 服务端绑定/一次性消费；Consent POST 重新验证 client、redirect、scope；CSRF 与 SameSite链路可正常且安全 | 隐藏字段篡改后仍签发 code，或合法 Consent 被 CSRF 机制错误阻断 |

以上测试先做确定性单请求/双租户夹具，再进入竞争测试；不把静态 SQL 断言替代端到端服务行为。

### 33.3 第二批：单次消费与原子签发（双连接）

| 顺序 | 测试类建议 | 并发协议 | 唯一成功条件 |
|---|---|---|---|
| 5 | OAuth2TokenConsumptionPostgresIT | 两独立事务同时消费同一 CODE；另测两事务同时 Refresh 同一 REFRESH token | 每个 token 恰好一个请求成功，另一请求明确 invalid_grant；不得签发第二组 Token |
| 6 | OAuth2TokenPairAtomicityPostgresIT | 注入 ACCESS 成功、REFRESH insert 失败；另测旧 Refresh revoke 后新 pair 写入失败 | 事务回滚后无孤儿 ACCESS、旧 Refresh 状态符合原子协议、无半套 Token |
| 7 | OAuth2RevocationOwnershipPostgresIT | Client A/B 交叉 revoke/introspect，含相同 client_id 跨租户 | 非拥有者 revoke 被拒；introspect按明确协议授权，不泄露不应可见的 Token 元数据 |

并发测试必须使用屏障控制两边同时越过读取/消费边界，并保存 SQLSTATE、行锁等待证据、每个事务的最终状态。不得用 Thread.sleep 或“Future都完成”作为单次消费证明。

### 33.4 第三批：生命周期与撤权一致性

1. 客户端禁用/删除/密钥轮换后，authorize、token、refresh、introspect、userinfo、revoke 的期望行为必须先形成协议矩阵，再验证数据库状态传播。
2. authorization.status 改变、删除授权、撤销 Token 的事务边界必须分别验证；不得将“删除 Token 后删除授权”的顺序视为原子性证据。
3. 资源服务器对 opaque Token 的实际接入方式必须从运行时调用链确认；未找到 introspection 调用点时记录 NOT_VERIFIED，不推断资源服务器已支持 OAuth2 opaque Token。
4. File delegated JWT 的 `onevue-file` audience/purpose/scope 继续独立，不纳入普通 OAuth2 opaque Token 测试结论。

### 33.5 执行批次与门禁

- **OAUTH2-PG-A（单请求与租户）**：第1至4项；所有请求均在专用数据库与隔离 HTTP/Context 中执行。
- **OAUTH2-PG-B（竞争与原子性）**：第5至7项；每项至少双业务连接+独立观测连接。
- **OAUTH2-LIFECYCLE-C（生命周期）**：客户端、授权状态、资源服务器与委托 File Token 分开报告。
- 每个测试类分别报告完整 40 位 SHA、branch、PR、Workflow/run/job、实际命令、exit code、JUnit tests/failures/errors/skipped、SQLSTATE/关键日志路径。
- Hosted CI、Local Runner、PG、Redis、Browser E2E 分开记录；未执行写 NOT_RUN，查询为空不等于成功。
- 只有真实执行的测试结果可以将对应编号从 NOT_RUN 更新为 PASS/FAIL；静态审计、文档提交和单步骤成功不得升级为端到端通过。

### 33.6 本节状态

- 本节为测试实施准入与执行排序，不是测试实现或测试结果。
- OAuth2-PG-A/B、LIFECYCLE-C：NOT_RUN。
- 本轮未修改 Backend 产品代码、测试代码、Gateway、V290 或其他迁移；未运行本地 Runner、PostgreSQL、Redis、HTTP/Browser E2E；未部署、未合并、未启用 Worker。


## 34. Backend main 最新复核：OAuth2 源码与现有 PG 测试夹具的实际边界（2026-12-09 增量）

### 34.1 本轮重新确认的主线

- Backend 默认分支：`main`
- 当前 main SHA：`5df7b836c9793bc510819073324b4388827a7a10`
- PR #1572 已合并；main 的 push Workflow `48141941913` 为 `completed / success`（Hosted CI，不是本地 Runner）。
- 本轮重新从该 SHA 读取下列源码，确认 Blob：
  - `onevue-auth/src/main/java/com/onevue/auth/oauth2/OAuth2Repository.java`：`8edefba080909e351d0c82e1eea5089c3d2bc8ae`
  - `onevue-auth/src/main/java/com/onevue/auth/oauth2/OAuth2Controller.java`：`054aefcbd2fa90f4f74dc7f1de2c51571`
  - `onevue-system/src/main/resources/db/migration/V61__oauth2.sql`：`5514c0cbefd531414689be9a6704e94a0a6cc1fb`
  - `onevue-auth/src/test/java/com/onevue/auth/support/IntegrationTestEnvironment.java`：`2d1973923a94dd44dc0ebe38e9d82822cb289ec8`
  - `onevue-auth/src/test/java/com/onevue/auth/outbox/AuthVersionOutboxRepositoryPostgresIT.java`：`0b2e24f8700c4aa93d4b7f39230c508ca67625fa`

以上均为本轮从完整 main SHA 读取的 Blob SHA，不是 commit SHA。

### 34.2 OAuth2 客户端租户域不一致已由当前主线复核

V61 的 `oauth_client` 约束为 `UNIQUE(tenant_id, client_id)`；同一 `client_id` 可以合法存在于不同租户。当前 `OAuth2Repository.findClient(clientId)` 查询却只有 `WHERE client_id = :clientId AND status = 'ENABLED' LIMIT 1`，未传 tenant_id，也未按客户端主键选择。

因此当前实现的数据库身份域是“tenant + client_id”，运行时查询域却是“全局 client_id”。这是可直接由 Schema 与 Repository SQL 证明的租户解析不一致。是否可跨租户利用仍需通过认证会话、客户端密钥、HTTP 请求和数据行关系测试确认，不把静态缺口写成已复现跨租户访问。

### 34.3 单次消费与撤销 SQL 的当前实现证据

当前 Repository：
- `consumeCode` 先 SELECT 未撤销且未过期 CODE，再按 id 单独 UPDATE revoked；没有在同一条条件 UPDATE 中争抢单次消费。
- `findActive(type, hash)` 查询有效 Token；`revoke(hash)` 按 hash 更新 revoked，不附加 tenant/client 所有权条件。
- Controller 的 `refresh` 先 `findActive(REFRESH, hash)`，再 `revoke(hash)`，最后 `issuePair`；该顺序本身不能证明并发单次消费或 ACCESS/REFRESH 配对原子性。
- Controller `exchangeCode` 将 `client.clientId()` 传给 consumeCode；当前 SQL仍以 client_id 字符串定位，未以 oauth_client.id 或 tenant_id 绑定。

这些是 SQL/调用顺序审计结论。双连接并发复现、事务实际边界、失败注入与 HTTP 行为仍需独立验收。

### 34.4 现有 PG 测试基建可复用，但不能直接视为 OAuth2 已覆盖

`IntegrationTestEnvironment` 提供 fail-closed 环境校验，测试数据库命名模式为 `onevue_it` 或 `onevue_it_*`，并提供独立 app/admin 凭据的 R2DBC 连接创建入口。

`AuthVersionOutboxRepositoryPostgresIT` 已展示可复用模式：
- app 与 admin 使用独立连接；
- Repository A/B 两个实例；
- 独立 TransactionalOperator；
- UUID 精确跟踪本测试事件并清理；
- V290 隔离库前置条件。

但该类测试对象是 Auth Version Outbox Repository，不是 OAuth2Repository；不能把现有 6 项 A1 PG 测试计入 OAuth2 测试通过数。

### 34.5 OAuth2 最小测试实现切片（提案，非代码授权）

建议先独立创建 OAuth2 专项 Backend Draft PR，按下列最小范围评审：
1. `OAuth2TenantClientResolutionPostgresIT`：同一 client_id 在 tenant A/B 并存；验证解析必须受认证会话 tenant 约束，且客户端主键/密钥/授权/token tenant 一致。
2. `OAuth2CodeSingleUsePostgresIT`：两独立连接竞争同一 CODE，恰好一个成功；失败方不得签发 Token。
3. `OAuth2RefreshSingleUsePostgresIT`：两独立连接竞争同一 REFRESH，恰好一个成功；旧 token 只能被消费一次。
4. `OAuth2TokenPairAtomicityPostgresIT`：注入第二条 Token insert 失败，验证第一条 insert 和旧 token revoke 的事务回滚语义。
5. `OAuth2RevokeOwnershipPostgresIT`：跨 client/tenant revoke 不能修改非拥有者 Token。
6. 每项均使用专用 `onevue_it` 数据库、随机数据、两个业务连接及独立观测连接；不使用生产库、不宽泛清表。

**批准边界：** 上述是待评审测试切片建议，不授权修改 Backend 产品代码、测试代码或 V61/V290。实现前仍需用户批准；所有新测试均 NOT_RUN。

### 34.6 本轮执行状态

- 已刷新 Backend main SHA 和 A1 Workflow。
- 已重新读取 OAuth2 Repository、Controller、V61、IntegrationTestEnvironment、A1 PG IT 源码。
- 未执行本地 Runner、Maven、PostgreSQL、Redis、HTTP/Browser E2E。
- 未修改 Backend 产品代码、测试代码、Schema、V61/V290、Gateway。
- OAuth2 专项测试：NOT_RUN；A2-G CTX：NOT_RUN；A2-PG/A3：未实现。


## 35. OAuth2 Redirect URI 精确匹配缺口与 Consent POST 信任边界（2026-12-09 增量）

### 35.1 本轮源码证据

Backend main 固定基线：`5df7b836c9793bc510819073324b4388827a7a10`。

- `OAuth2Controller.java` Blob：`054aefcbd2fa90f4f74dc7f1de2c51571`
- `SecurityConfig.java` Blob：`858af50431a1c177ad2b6660c5346d4f1a79a4ed`
- `OAuth2Repository.java` Blob：`8edefba080909e351d0c82e1eea5089c3d2bc8ae`

### 35.2 OAUTH2-085：authorize 的 redirect URI 使用子串匹配而非 URI 精确匹配

`GET /auth/oauth2/authorize` 当前校验：

`client.redirectUris().contains(redirectUri)`

`redirect_uris` 是数据库中的字符串配置字段。当前比较不是按规范化 URI 集合逐项精确相等，也没有对 scheme、host、port、path、userinfo、fragment 等结构进行独立比较。

如果注册值是某个合法回调地址，子串比较可能接受包含该字符串但实际目标不同的 URI（例如合法地址后附加额外字符或路径）。后续 `issueCode` 直接将授权码拼接到传入 redirectUri 并重定向。

这是源码直接证明的校验算法缺口；具体浏览器可利用性、代理重写和回调环境需 HTTP/E2E 验收，不将静态代码直接写成已完成攻击复现。

### 35.3 OAUTH2-086：Consent POST 不重新校验 redirect URI 与客户端归属

当前流程：
1. `GET /authorize` 执行上述 `contains` 检查，随后可能显示 Consent 表单。
2. `GET /consent` 可直接根据 session 和 `findClient(clientId)` 生成表单，没有再次验证 redirect URI 是否属于该客户端。
3. Consent HTML 将 `client_id`、`redirect_uri`、`scope`、`state` 作为普通 hidden inputs 输出。
4. `POST /consent` 只检查 client_id/redirect_uri 非空，再按 client_id 查询客户端；approve 分支直接调用 `issueCode(view, client, redirectUri, scopes, state, exchange)`。
5. approve 与 deny 分支均未重新校验 redirect URI；deny 分支也直接向提交的 redirect URI 重定向。

因此 Consent POST 的关键安全参数完全来自客户端可修改的表单字段，不能把 GET /authorize 之前的校验视为 POST 时的授权凭证。需要在服务端保存/签名一次性授权事务，并在提交时重新校验 client、tenant、redirect URI、scope、state 与原始事务的一致性。

### 35.4 OAUTH2-087：Gateway CSRF 与原生 Consent 表单存在协议不兼容；Auth 直连边界需单独防护

本轮继续读取 Gateway `CsrfWebFilter`（Blob `5ecaff6c00c66f4a681a34a4e9134f943c5bebd0`）、Gateway `application.yml`（Blob `6391cf060e767c27ce9e994e7f29624069132690`）及 Auth `SessionCookie`（Blob `625aedda877b08ea873a9be62d00f427baab043f`），修正上一节对 CSRF 的风险表述：

- Gateway BFF 默认开启，CSRF 默认开启；有 session Cookie 的非安全方法需要同时提供双提交 CSRF Cookie、`X-CSRF-Token` 请求头及允许的 Origin/Referer。
- Session Cookie 的 SameSite 为 Lax；本轮未据此推断可跨站利用。
- OAuth2 Consent HTML 使用原生 `<form method="post">`，没有脚本把 CSRF Cookie 读取后写入 `X-CSRF-Token` 请求头。因此在正常经 Gateway 且携带 BFF session Cookie 的路径上，Consent POST 预期会被 Gateway CSRF Filter 拒绝，属于待集成验证的功能不兼容，而不是已确认 CSRF 绕过。
- Auth `SecurityConfig` 本身关闭 Spring Security CSRF，并将 `/auth/**` permitAll；Gateway CSRF Filter并不在 Auth 进程内。若 Auth 服务端口可被不受信任来源直接访问，必须确认网络隔离或增加服务侧等效保护。本轮没有网络部署证据，不断言服务端口公网可达。
- `state` 仍作为 hidden input 回传，未见服务端授权事务记录/签名/一次性消费；需要防止表单篡改、跨会话重放和错误授权响应关联。

### 35.5 最小 HTTP / Browser 验收切片（提案）

新增以下验收项：
- `OAUTH2-085A`：合法 redirect URI 精确匹配成功；prefix/suffix/路径追加/不同 host/用户信息段/编码绕过均拒绝。
- `OAUTH2-085B`：Consent GET 与 POST 对客户端、租户、redirect URI 绑定保持一致；直接 POST 伪造 URI 必须拒绝，deny 分支不得向未注册地址重定向。
- `OAUTH2-085C`：授权事务中的 state 必须不可由表单篡改；过期、重放、跨会话、跨客户端提交拒绝。
- `OAUTH2-085D`：真实浏览器验证 Cookie SameSite 与 CSRF 防护；不得只用 Mock ServerWebExchange 推断浏览器跨站行为。
- `OAUTH2-085E`：授权码只能发往注册的精确回调地址，验证 code/state 不被拼接到攻击者控制的 Location。

建议测试类：
1. `OAuth2RedirectUriExactMatchWebTest`
2. `OAuth2ConsentPostIntegrityWebTest`
3. `OAuth2ConsentCsrfBrowserE2E`

所有测试均需覆盖 tenant A/B 与相同 client_id 的边界；使用隔离测试用户、客户端和回调域名。当前均 NOT_RUN。

### 35.6 结论与边界

- OAUTH2-085：源码算法缺口已确认；HTTP/E2E利用结果 NOT_VERIFIED。
- OAUTH2-086：POST未重新校验与表单参数信任边界已由源码确认；攻击链是否可跨站触发 NOT_VERIFIED。
- OAUTH2-087：CSRF关闭、无表单CSRF token、state无可见服务端绑定已确认；真实浏览器Cookie行为 NOT_VERIFIED。
- 本轮没有修改 Backend 产品代码、测试代码、SecurityConfig、V61/V62/V290；没有执行 HTTP/Browser/PG 测试；没有部署、没有合并。


### 35.7 Gateway/Auth 双路径验收补充

新增验收项：
- `OAUTH2-087A`：BFF enabled + Gateway CSRF enabled + 原生 Consent POST + session Cookie，验证当前请求是否因缺少 `X-CSRF-Token` 被拒绝；精确记录响应码/过滤器日志。该项是当前源码推导的预期功能失败，仍需真实集成验证。
- `OAUTH2-087B`：若修复为脚本提交，验证 CSRF Cookie 与 Header 双提交值一致，并校验 Origin/Referer；不得关闭 Gateway CSRF 或增加宽泛 OAuth2 路径豁免。
- `OAUTH2-087C`：Auth 服务直连与 Gateway 入口分别测试；确认 Auth 端口只允许受信任网络访问，或具备等效 CSRF 防护。
- `OAUTH2-087D`：state 与一次性服务端授权事务绑定，篡改、过期、跨会话、跨 client、重放均拒绝。

新增建议测试：
1. `OAuth2ConsentGatewayCsrfIntegrationTest`
2. `OAuth2ConsentDirectAuthBoundaryTest`（仅隔离测试网络，不代表生产端口暴露）
3. `OAuth2AuthorizationStateBindingWebTest`

以上均 NOT_RUN。Auth/Gateway 代码未修改。


## 36. OAuth2 Consent CSRF 不兼容：现有测试夹具映射与最小复现规格（2026-12-09）

本节在第35.4/35.7节基础上补充 Backend main 的真实测试树映射，避免新增测试重复造轮子或错误地把 Filter 单测当成端到端证明。

### 36.1 已存在测试与源码证据

Backend main 固定 SHA：`5df7b836c9793bc510819073324b4388827a7a10`。

| 文件 | Blob SHA | 已有覆盖 | 本次结论 |
|---|---|---|---|
| `onevue-gateway/src/main/java/com/onevue/gateway/filter/CsrfWebFilter.java` | `5ecaff6c00c66f4a681a34a4e9134f943c5bebd0` | 带 session Cookie 的非安全请求需要 CSRF Cookie/Header 双提交及 Origin/Referer | 可用于解释拒绝条件 |
| `onevue-gateway/src/test/java/com/onevue/gateway/filter/CsrfWebFilterTest.java` | `43e0ea631b9dc2db93d80f4dcba56584767f96a9` | 覆盖缺失/不匹配 token、合法 token、Origin/Referer、Authorization 不绕过 | 现有单测没有 OAuth2 Consent 路由/HTML 表单场景 |
| `onevue-auth/src/main/java/com/onevue/auth/oauth2/OAuth2Controller.java` | `054aefcbd2fa90f4f74dc7f1de2c51571` | Consent HTML 是原生 form；POST 为 form-urlencoded | 表单本身不可能设置自定义 `X-CSRF-Token` 请求头 |
| `onevue-auth/src/main/java/com/onevue/auth/bff/SessionCookie.java` | `625aedda877b08ea873a9be62d00f427baab043f` | Session Cookie SameSite=Lax；支持 Secure/Host 形式 | 浏览器是否携带 Cookie 需按实际域名、协议和配置测试 |
| `onevue-auth/src/main/java/com/onevue/auth/config/SecurityConfig.java` | `858af50431a1c177ad2b6660c5346d4f1a79a4ed` | Auth 内部 SecurityWebFilterChain 关闭 Spring Security CSRF；/auth/** permitAll | Gateway Filter 不会自动保护直连 Auth 端口 |

本轮 Git Tree 未发现 OAuth2Controller/Consent 专项 WebTest 或 Gateway+Auth 联合测试。该结论仅指固定 main SHA 的测试树检索结果；不等于所有测试运行过。

### 36.2 现有过滤器为何不能由原生表单满足

Gateway `CsrfWebFilter.requiresCsrf` 对非安全方法检查配置的 session Cookie。若该 Cookie 存在，`hasValidCsrfToken` 要求：
1. 配置的 CSRF Cookie 有非空值；
2. 同值出现在配置的 `X-CSRF-Token` 请求头；
3. Origin 或 Referer 通过允许来源检查。

OAuth2 Consent 的 HTML 仅输出隐藏字段并使用浏览器原生 `form method=post`。普通 HTML 表单不能自行读取 CSRF Cookie 并添加自定义请求头。因此，在 Gateway 与 Auth 的 session Cookie 名称/域/路径配置一致、浏览器实际携带该 Cookie、CSRF 处于 enabled 的前提下，该 POST 将因缺少 Header 被拒绝。若 Cookie 名称配置不一致，则需要先修复/确认部署配置，不能将“不触发过滤器”误判为通过。

### 36.3 最小复现测试（新增规格）

新增 `OAuth2ConsentGatewayCsrfIntegrationTest`，必须使用实际 Gateway Filter Chain 与 Auth Consent 路由的集成上下文，不得只直接调用 Controller，也不得只复用 `CsrfWebFilterTest` 的 Mock Filter 单测。

**用例 A：原生表单失败基线**
- 配置 BFF=true、CSRF=true，统一 Gateway/Auth session Cookie 名称。
- 建立隔离的已登录 BFF session；请求 Consent GET，取得实际 HTML。
- 解析表单 action、method、hidden fields，确认没有 CSRF header 注入脚本。
- 按浏览器原生表单语义提交 POST：携带 session Cookie、CSRF Cookie、Origin/Referer，但不携带 `X-CSRF-Token`。
- 断言 Gateway 拒绝，Auth Consent Controller 未被调用，OAuth authorization/token 表无写入。
- 记录 HTTP 状态、过滤器拒绝路径、Controller 调用计数、DB 写入计数。该用例预期揭示当前兼容性缺陷，不是安全绕过成功。

**用例 B：双提交有效路径**
- 在隔离浏览器上下文中取得合法 CSRF Cookie。
- 使用同源脚本/Fetch 提交，显式添加与 Cookie 相同的 `X-CSRF-Token`，同时保留合法 Origin。
- 断言 Gateway 放行；随后必须由 Consent 服务端事务绑定校验决定是否能签发授权码。
- 不允许因 CSRF 通过而跳过 client/tenant/redirect_uri/scope/state 的服务器端重新校验。

**用例 C：拒绝与回归**
- 缺 Cookie、缺 Header、Cookie/Header 不一致、非法 Origin、跨源 Referer 均拒绝。
- 不得通过关闭 CSRF、增加 `/auth/oauth2/**` 豁免或允许任意 Origin 修复。
- 验证无副作用：拒绝路径不得创建授权记录、授权码或 Token。

### 36.4 修复方向与安全边界

首选保留 Gateway CSRF 策略，修改 Consent 提交交互，使浏览器能在同源上下文读取非 HttpOnly CSRF Cookie 并添加双提交 Header；若采用 Fetch，需处理响应状态、错误显示、重定向 Location 的安全导航及 CSP。也可由受控同源脚本拦截表单提交并注入 Header，但必须验证不依赖任意第三方脚本。

无论采用何种 UI 修复，都必须同步修复服务端授权事务：
- GET /authorize 创建不可由客户端篡改的一次性事务；
- Consent 页面只携带不透明事务标识，不把 client/redirect/scope/state 当作可信授权数据；
- POST 从服务端加载原始事务并校验 session、tenant、client、redirect URI 精确成员关系、scope 子集、state；
- deny 路径也只能使用服务端保存的已验证 redirect URI；
- 事务必须有过期和一次性消费语义，并覆盖并发双击/重放。

本节不建议在未验证之前直接修改 Backend 运行时代码。需先由授权方批准后创建隔离集成测试，再按测试结果修复。

### 36.5 当前执行状态

- 源码静态映射：已完成。
- 现有 Gateway CSRF 单测复用点：已确认。
- OAuth2 Consent 集成测试：NOT_CREATED / NOT_RUN。
- 浏览器真实 Cookie/CSRF 行为：NOT_VERIFIED。
- PostgreSQL 写入零副作用断言：NOT_RUN。
- Backend 产品代码、测试代码、Gateway 配置：未修改。
- 本节是测试设计与修复边界，不构成产品实现、Worker 启用或部署批准。


## 37. OAuth2 PostgreSQL 专项测试基建复用审计（2026-12-09）

本节继续把 OAuth2 风险从静态清单推进到可落地的真实 R2DBC/PostgreSQL 测试夹具方案。固定 Backend main：`5df7b836c9793bc510819073324b4388827a7a10`。

### 37.1 测试树核验结果

固定 main 的 `onevue-auth/src/test` 当前存在：
- `bff/BffSessionServiceTest`
- `controller/AuthControllerTest`
- `controller/BffSessionControllerTest`
- `controller/BffMfaControllerTest`
- `bff/CsrfCookieTest`、`bff/CsrfTokenGeneratorTest`
- `outbox/AuthVersionOutboxRepositoryPostgresIT`
- `persistence/PostgresAuthPersistenceIT)

未发现 `oauth2` 包下的 Repository、Controller、Token 竞争或 Consent 专项测试类。该结论仅是固定 SHA 的测试树盘点，未执行测试。

### 37.2 可复用的真实 PostgreSQL 测试基建

Auth 已有 `IntegrationTestEnvironment` Blob `2d1973923a94dd44dc0ebe38e9d82822cb289ec8`：
- 从 `ONEVUE_IT_DB_URL` 读取连接目标；
- `requireTestDatabase` 限定数据库名为 `onevue_it` 或 `onevue_it_<suffix>`；
- 应用连接与管理连接使用独立凭据；
- R2DBC URL 禁止内嵌凭据，并验证显式 host/port/database；
- Redis 另有显式启用门禁。

`AuthVersionOutboxRepositoryPostgresIT` Blob `0b2e24f8700c4aa93d4b7f39230c508ca67625fa` 是较好的双 Repository / TransactionalOperator / 精确清理模式参考：使用专用测试库、独立 app/admin 凭据、按本测试持有的 UUID 精确清理；同一集成库上构造两个 Repository 实例，覆盖租约竞争与 fencing。

但不能机械复制 `PostgresAuthPersistenceIT` Blob `f1b409735c82e26304cf4d28f2cc4f03ceff08e9`：该类使用固定 `USER_ID=1`，setup 会 `ON CONFLICT DO NOTHING` 写入基线用户并推进全局序列；且该类当前 setup 未调用 `requireTestDatabase`。OAuth2 专项测试必须采用专用测试数据库校验、随机/隔离测试实体、精确清理，不得复用固定业务用户 ID，也不得触碰共享开发库。

### 37.3 OAuth2 专项测试夹具规格

新增建议类：`onevue-auth/src/test/java/com/onevue/auth/oauth2/OAuth2RepositoryPostgresIT.java`，使用 `@Tag("integration")`，不纳入默认单元测试。

@BeforeEach 必须：
1. 首先执行 `IntegrationTestEnvironment.requireTestDatabase("ONEVUE_IT_DB_URL")`；
2. 用 app user 创建 R2DBC ConnectionFactory；用 admin user 只做本测试数据清理；
3. 创建 `DatabaseClient` 和 `TransactionalOperator`（由同一个 app ConnectionFactory 的 R2dbcTransactionManager 管理）；
4. 在隔离库确认 V61/V62 已应用；不在测试过程中对非专用库执行 Flyway；
5. 使用随机 client_id、随机 user_id（若需 FK 则在隔离库建立测试父行）、随机 token/code hash；记录本测试创建的主键/标识。

@AfterEach 只能按本测试持有的授权 ID、token ID、client ID 和随机用户 ID 清理，按 FK 依赖顺序删除；不得全表 DELETE，不得按共享业务 ID 清理。

### 37.4 最小 PostgreSQL 测试分层

**Repository 单事务基础**
- `createAuthorization` 在并发插入相同 tenant/client/user 时，验证返回 ID 确实属于本次 INSERT；当前源码是 INSERT 后按相同三元组 `ORDER BY id DESC LIMIT 1` 回查，需用双连接并发验证是否错配。
- 授权记录插入后授权码插入失败，验证是否留下孤立授权记录；不得从方法调用顺序推断原子性，必须检查实际事务边界。
- CODE 过期、已撤销、错误 client、错误 hash 均不可消费。

**双连接并发**
- 两个独立 ConnectionFactory 连接/事务并发消费同一 CODE；最多一个请求成功，数据库最终只有一个有效消费结果。
- 同一 REFRESH token 并发刷新，最多一个请求成功，不能签发两组 ACCESS/REFRESH。
- 旧 token 与新 token 的 client_id、tenant_id、authorization_id 必须一致；跨客户端不得继承别的客户端 TokenRow。
- 用 latch/barrier 控制两个事务在 SELECT 后、UPDATE 前的竞争窗口；记录 SQLSTATE、更新行数、Token 数量及完整事务结果。不得用单连接串行调用伪装并发。

**事务故障注入**
- ACCESS 插入成功、REFRESH 插入失败时，验证是否整体回滚；
- refresh 旧 token revoke 成功、新 token pair 插入失败时，验证不会出现“旧 token 已消费且新 token 不存在”的半完成状态；
- createAuthorization 主记录成功、CODE 插入失败时，验证授权主记录不会残留，或明确记录设计选择。

### 37.5 重要边界

- 当前 `onevue-auth/pom.xml` Blob `149b17cd5c6bfbe5ce1a8d63082bbd9366dfbd0e` 已有 Spring Boot Test、Reactor Test；无需在未验证前盲目新增依赖。
- 本节测试基建只覆盖 PostgreSQL Repository 语义，不覆盖 Gateway CSRF 浏览器行为；两者分别验收。
- V61 的客户端唯一约束是 `UNIQUE(tenant_id, client_id)`，因此专项夹具必须创建两个租户相同 `client_id`，以验证 Repository `findClient(clientId)` 不带 tenant 条件的查询边界；不得用单租户数据声称租户隔离通过。
- 不能把已有 Outbox PostgreSQL IT 的成功记录视为 OAuth2 通过；两者业务表、状态机与并发语义不同。

### 37.6 当前执行状态

- 固定 SHA 测试树盘点：已完成。
- Auth IntegrationTestEnvironment 复用点：已确认。
- OAuth2 Repository PostgreSQL IT：NOT_CREATED / NOT_RUN。
- 双连接 CODE/REFRESH 竞争：NOT_RUN。
- 事务故障注入：NOT_RUN。
- V61/V62 迁移在本地隔离库执行：NOT_RUN。
- 未连接任何数据库；未修改 Backend 产品/测试代码或迁移；未运行 Maven；未部署或合并。


## 38. OAuth2 Token 归属边界：跨客户端 Refresh、Introspection 与 Revoke（2026-12-09）

本节基于 Backend main 固定 SHA `5df7b836c9793bc510819073324b4388827a7a10` 对完整 OAuth2Repository / OAuth2Controller / V61 / V62 进行逐方法复核。源码证据是静态审计，不代表已在 HTTP/PG 环境复现。

### 38.1 证据文件

- `OAuth2Repository.java` Blob `8edefba080909e351d0c82e1eea5089c3d2bc8ae`
- `OAuth2Controller.java` Blob `054aefcbd2fa90f4f74dc0cdc9bfd3480580b335`
- `V61__oauth2.sql` Blob `5514c0cbefd531414689be9a6704e94a0a6cc1fb`
- `V62__oauth2_full.sql` Blob `d9389877bdaa551c764c38333e92f66ee364768d`

### 38.2 REFRESH 跨客户端归属混淆（源码缺口明确，利用结果未验证）

调用链：
1. `token()` 先用请求的 `client_id` / Basic client credentials 认证当前客户端 A。
2. `refresh(clientA, refreshToken)` 调用 `findActive("REFRESH", hash)`，Repository 只按 type/hash/revoked/expiry 查询，返回 TokenRow，其中包含原始 `row.clientId()`。
3. `refresh` 撤销旧 token 后调用 `issuePair(clientA, row)`。
4. `issuePair` 新 ACCESS/REFRESH 两次 INSERT 都使用 `client.clientId()`，而不是校验 `row.clientId()` 与当前 client 一致。

因此，若攻击/误用场景持有客户端 B 的有效凭据及客户端 A 的 Refresh Token，且 Token Endpoint 可达，当前代码没有在 Refresh 入口验证 TokenRow.clientId == authenticated client.clientId；新 Token Pair 将使用 B 的 client_id，同时继承 A TokenRow 的 user_id、tenant_id、authorization_id、scopes。该静态数据流成立；真实HTTP可达性、跨租户结果及DB记录需专项测试确认。此项升级为 OAuth2-CLIENT-OWNER-001（P0候选）。

### 38.3 Introspection 客户端归属未约束

`introspect` 认证请求客户端后，调用 `findActive("ACCESS", hash)`，查询仅按 type/hash/revoked/expiry；没有比较 TokenRow.clientId 与请求客户端 ID，也没有传 clientId 到 Repository 查询。

结果：只要客户端 B 能提交客户端 A 的有效 Access Token，当前可见逻辑可能向 B 返回 `active=true`、A token 的 client_id/sub/scope。Token 是否被允许由其他网络层限制、是否存在额外调用方约束，尚未验证。新增 OAuth2-CLIENT-OWNER-002；要求以双客户端隔离测试验证预期策略（通常只允许 token 所属客户端 introspect，若产品支持受信任资源服务器代查则必须显式建模授权关系）。

### 38.4 Revoke 客户端归属未约束

`revoke` 先验证请求客户端凭据，再调用 `repository.revoke(hash)`；SQL 是按 token_hash 更新，不含 client_id 条件。故客户端 B 可尝试撤销 A 的 Token（前提是获得 token 明文）。这可能构成跨客户端可用性攻击，而非直接读取数据。新增 OAuth2-CLIENT-OWNER-003；需确定 OAuth2 Token Revocation 语义及客户端认证/归属策略，再用双客户端测试验证，不能只将 Repository 改成简单 client_id 条件而忽略受信任资源服务器场景。

### 38.5 关联风险：客户端 ID 不是全局唯一键

V61 仅约束 `UNIQUE(tenant_id, client_id)`，允许不同租户拥有相同 client_id；`findClient(clientId)` 却只按 client_id 查询并 `LIMIT 1`，无 tenant 条件，也无确定性排序。token endpoint、authorize、consent、introspect、revoke 均通过此入口解析客户端。应把 client 的真实主键/tenant 作为可信上下文绑定，不能在跨租户同名时随机取一条。

新增 OAuth2-CLIENT-OWNER-004：双租户同 client_id、不同 secret/redirect/scopes/status 的冲突测试，覆盖 authorize、consent GET/POST、token、introspect、revoke。必须定义客户端身份解析输入，不能仅靠 client_id 字符串猜租户。

### 38.6 修复与测试要求

- Refresh：读取 token 后必须校验其 client 主体与当前认证客户端匹配；对可信委托刷新需使用显式授权关系，而非省略校验。
- Token Pair：ACCESS/REFRESH 写入必须绑定同一个已验证的 client、tenant、authorization；新旧 token 的归属一致性需数据库约束/事务验证。
- Introspection：明确请求方是否必须是 token 所属 client；若有资源服务器代查，使用单独的 introspection 授权机制和审计。
- Revoke：明确 RFC 语义及本系统策略；不允许无意的跨客户端撤销。
- Client lookup：以 client 主键/tenant 作为解析键，禁止依赖 `LIMIT 1` 消解跨租户重复 client_id。
- 上述检查须覆盖 HTTP Controller + Repository + PostgreSQL；并发与事务测试需双连接；负向请求需断言不签发、不撤销、不泄漏 Token 元数据。

### 38.7 新增验收项

| ID | 场景 | 当前静态判断 | 执行状态 |
|---|---|---|---|
| OAUTH2-CLIENT-OWNER-001 | B 凭据刷新 A Refresh Token | 未见 client owner 比较，issuePair 使用 B clientId 和 A row | NOT_RUN |
| OAUTH2-CLIENT-OWNER-002 | B introspect A Access Token | 查询无 client owner 条件 | NOT_RUN |
| OAUTH2-CLIENT-OWNER-003 | B revoke A Token | UPDATE 仅按 hash | NOT_RUN |
| OAUTH2-CLIENT-OWNER-004 | 两租户相同 client_id | findClient 无 tenant 条件且 LIMIT 1 | NOT_RUN |
| OAUTH2-CLIENT-OWNER-005 | refresh旧Token撤销后新Pair写入失败 | 撤销与两次 INSERT 无可见事务契约 | NOT_RUN |

### 38.8 当前状态与边界

- Repository/Controller/V61/V62 静态复核：已完成。
- 跨客户端 Refresh/Introspection/Revoke HTTP 复现：NOT_RUN。
- PostgreSQL 双租户/双客户端测试：NOT_CREATED / NOT_RUN。
- Token Pair 故障注入及事务回滚：NOT_RUN。
- 未修改 Backend 产品/测试代码、迁移或运行配置；未运行 Maven/PG/Redis/Browser；未部署、未合并。
- 以上是安全审计发现和测试要求，不宣称已证明线上可利用。


## 39. OAuth2 管理端生命周期变更与既有 Token 有效性脱节（2026-12-09）

本节基于 Backend main `5df7b836c9793bc510819073324b4388827a7a10`，对 OAuth2 管理端租户约束与 Auth 端消费路径进行交叉审计。以下均为静态代码路径结论，未宣称运行时复现。

### 39.1 证据文件

- `onevue-system/.../OAuth2ClientService.java` Blob `067491452cc19cf27890a039e6ec54e2e43266e4`
- `onevue-system/.../OAuth2ClientController.java` Blob `4aeeef21b3d8e5220c68117ae6c90ac543f00446`
- Auth `OAuth2Repository.java` Blob `8edefba080909e351d0c82e1eea5089c3d2bc8ae`
- Auth `OAuth2Controller.java` Blob `054aefcbd2fa90f4f74dc0cdc9bfd3480580b335`
- V61 Blob `5514c0cbefd531414689be9a6704e94a0a6cc1fb`

### 39.2 管理端 tenant scope 与 Auth 端 client lookup 不对称

管理端 `OAuth2ClientService` 的 list/create/update/rotate/delete 均使用 `TenantContext.requireTenantId()`，并在 SQL 中限定 `tenant_id`；管理端 CRUD 本身具备租户条件。

但 Auth `OAuth2Repository.findClient(clientId)` 只按 `client_id` 查询启用客户端，V61 的唯一键是 `UNIQUE(tenant_id, client_id)`。此外，`authorize` 已获得 BFF `view.tenantId()`，却未将该租户传入 `findClient`；随后 `issueCode` 又用 BFF tenantId 写授权记录，同时使用查询返回的 clientId/resources/redirect 配置。于是跨租户重复 client_id 时，可能将租户 B 的 Client 元数据与租户 A 的授权记录拼接。Consent GET/POST 也复用不带 tenant 的查询。新增 OAUTH2-TENANT-CLIENT-006，覆盖 authorize/consent/token 四条入口。

### 39.3 授权状态修改不影响已签发 Token 的消费

管理端 `updateAuthorization` 只更新 `oauth_authorization.scopes/resources/status`，未同时撤销关联 `oauth_token`。Auth 端：
- `findActive` 只查询 Token 自身的 type/hash/revoked/expiry；
- `userinfo` 直接 `findActive("ACCESS", hash)` 后加载用户；
- `introspect` 先验证请求客户端，再 `findActive("ACCESS", hash)`；
- Refresh 查找也没有 join `oauth_authorization.status`。

因此，管理端将授权记录设为 REVOKED 后，既有 Access/Refresh Token 是否仍被消费取决于 token 自身状态和过期时间，而不是授权状态。静态路径显示授权撤销状态没有贯穿所有消费端。新增 OAUTH2-LIFECYCLE-007：授权状态撤销后，userinfo/introspect/refresh 必须按明确的授权撤销语义拒绝或撤销所有后代 Token。

### 39.4 删除客户端与已有 Access Token 生命周期不一致

管理端 `delete(id)` 仅执行 `DELETE FROM oauth_client WHERE id=:id AND tenant_id=:tenantId`。V61 的 oauth_token / oauth_authorization 未声明到 oauth_client 的外键级联关系（关联字段是 client_id 字符串），也未见该方法先撤销 token。

客户端删除后：
- Token Endpoint / Introspection 需要 `findClient`，客户端记录消失后会无法通过客户端查找；
- UserInfo 不调用 `findClient`，只查有效 ACCESS Token，因此旧 Access Token 仍可能被接受；
- 现有 Refresh Token 因 token endpoint 先查 client 而可能无法刷新，但旧 ACCESS 的 UserInfo 通道仍可继续使用。

新增 OAUTH2-LIFECYCLE-008：删除/禁用客户端后，所有资源消费入口必须一致执行生命周期策略，不能只阻断 Token Endpoint 而保留 UserInfo 已签发 Token。

### 39.5 删除授权的多语句原子性

`deleteAuthorization` 先删除 `oauth_token`，再删除 `oauth_authorization`，两个 DatabaseClient 操作之间未见本方法声明的 `@Transactional` 或 `TransactionalOperator`。当前调用链也未见显式事务包装。若第一步成功、第二步失败，会留下授权记录但令牌已删除；反向失败注入必须确认是否部分提交。新增 OAUTH2-LIFECYCLE-009。

### 39.6 新增验收矩阵

| ID | 场景 | 静态发现 | 执行状态 |
|---|---|---|---|
| OAUTH2-TENANT-CLIENT-006 | BFF tenant A + 同名 client_id 跨租户 | Auth client lookup 不带 tenant，授权写入使用 BFF tenant | NOT_RUN |
| OAUTH2-LIFECYCLE-007 | 授权 status=REVOKED 后消费旧 Access/Refresh | Token 查询未 join authorization.status | NOT_RUN |
| OAUTH2-LIFECYCLE-008 | 删除/禁用 client 后调用 userinfo/introspect/refresh | userinfo 不查 client，消费路径不一致 | NOT_RUN |
| OAUTH2-LIFECYCLE-009 | deleteAuthorization 第二条 SQL 故障 | 多语句缺少可见事务契约 | NOT_RUN |

### 39.7 修复准入原则

- 先定义授权记录状态、客户端状态、Token 自身 revoked 三者的权威关系与传播 SLA。
- 所有 Access/Refresh/UserInfo/Introspection 消费路径采用一致的生命周期判断，或由明确的投影/缓存协议保证一致性。
- 客户端解析必须携带可信 tenant/client identity；不能用 `LIMIT 1` 处理跨租户重名。
- 删除客户端/授权的数据库操作需事务化；外部缓存/会话副作用另行定义 outbox 与补偿边界。
- 未评审前不直接改 Backend 生产代码，不将静态审计结论标成可利用性验证。

### 39.8 当前执行状态

- 管理端 CRUD、授权修改/删除、Auth Token 消费路径：静态源码审计完成。
- 多租户 HTTP 复现、授权撤销后 Access/Refresh 消费、删除客户端后 UserInfo、删除授权故障注入：NOT_RUN。
- 未创建/修改 Backend 测试代码；未运行 Maven/PostgreSQL/Redis/Browser；未部署或合并。


## 40. OAuth2 客户端/授权/Token 生命周期一致性状态机与竞态验收（2026-12-09）

本节将第38、39节的静态发现收敛为跨入口的状态机与并发验收契约。它不预设当前系统已实现任何修复，也不把协议语义尚未决策的部分伪装成确定缺陷。Backend 审计基线仍为 `5df7b836c9793bc510819073324b4388827a7a10`。

### 40.1 必须分离的四类状态

OAuth2 资源消费不能只用 Token 表的 `revoked/expiry` 两列代表完整授权状态。至少需要分别表达：

1. **Client 状态**：客户端是否存在、是否启用、密钥是否仍有效、允许的 grant/auth method 是否包含本次请求。
2. **Authorization 状态**：授权记录是否 ACTIVE/REVOKED/EXPIRED，授权 scopes/resources 是否仍覆盖本次访问。
3. **Token 状态**：Token 类型、hash、有效期、revoked 状态、client/tenant/authorization 归属及 refresh lineage。
4. **请求主体状态**：当前认证客户端、BFF 用户会话、tenant、资源服务器身份和调用目的。

这些状态不能相互替代：删除 BFF Session 不等于撤销 opaque Token；删除 Client 不自动证明 Token 已失效；Token 未过期也不代表 Authorization 仍有效；当前请求客户端认证成功也不代表它拥有传入 Token。

### 40.2 生命周期决策表（修复目标，不是现状声明）

| Client | Authorization | Token | 请求关系 | 期望结果 |
|---|---|---|---|---|
| ENABLED | ACTIVE | 未撤销且未过期 | client/tenant/授权匹配 | 继续执行 Scope/Resource 检查 |
| DISABLED | 任意 | 任意 | 任意 | 按冻结的禁用策略拒绝新签发；既有 Token 是否立即失效须明确决策并统一执行 |
| DELETED | 任意 | 任意 | 任意 | 不允许遗留消费入口绕过 Client 生命周期；删除应有可审计的 Token 后代处置 |
| ENABLED | REVOKED | 未撤销且未过期 | 任意 | 不得仅因 Token 自身有效而继续访问；授权撤销必须传播到所有消费入口 |
| ENABLED | ACTIVE | REVOKED/EXPIRED | 任意 | 拒绝 |
| ENABLED | ACTIVE | 有效 | 请求 Client 不具备 introspection 委托权限 | 拒绝 introspection；不得把资源服务器代查与普通客户端身份混为一谈 |
| ENABLED | ACTIVE | 有效 | UserInfo Bearer Token 有效且授权仍有效 | 按 UserInfo 资源策略判定；不应机械要求调用方 client_id 等于 token owner |

对 DISABLED 的既有 Token 处置、Introspection 受信资源服务器名单、UserInfo 的资源策略必须作为显式架构决策记录；在决策未批准前，相应验收标记 `NOT_VERIFIED`，不能擅自选择破坏兼容性的策略。

### 40.3 必须定义的线性化点

以下竞争不能只用单请求顺序测试：

- **Refresh vs Authorization revoke**：若撤销事务先提交，之后不能再基于旧 Refresh Token 签发有效后代；若 Refresh 先完成，撤销必须覆盖新签发后代。需要同一授权聚合上的数据库锁/条件更新/事务协议，并由双连接测试验证。
- **Refresh vs Client disable/delete**：客户端状态变更提交后，不得有旧客户端凭据继续签发；并发签发的线性化点必须可证明。
- **Authorization delete vs Token consume**：删除 Token 与 Authorization 必须原子提交；任一 SQL 故障都应完整回滚，不能留下半删除状态。
- **Refresh token consume vs consume**：两个并发请求只能有一个成功消费同一旧 Refresh Token；不能依赖先 SELECT 后无条件 UPDATE。
- **Client secret rotate vs token endpoint**：定义轮换前后 Secret 的有效窗口、旧密钥撤销时间和正在进行的请求如何线性化；不得在无审计的情况下无限期双密钥有效。

所有并发用例至少使用两个独立业务连接/事务和一个独立观测连接；需要记录 SQLSTATE、锁等待、提交顺序、最终数据库状态和返回的 Token Hash。单连接串行测试不能证明竞争安全。

### 40.4 跨入口一致性矩阵

新增以下独立验收项，所有状态均为 `NOT_CREATED / NOT_RUN`，除非后续提交提供真实测试证据：

| ID | 入口/竞争 | 必须证明 |
|---|---|---|
| OAUTH2-LIFECYCLE-010 | Client disable → token endpoint | 禁用后不能按不允许的策略继续签发 |
| OAUTH2-LIFECYCLE-011 | Client delete → UserInfo | 删除后的既有 Access Token 按统一生命周期策略处理，不存在 UserInfo 绕过 |
| OAUTH2-LIFECYCLE-012 | Authorization revoke → UserInfo | 授权撤销后旧 Access Token 不得仅凭 token row 有效而放行 |
| OAUTH2-LIFECYCLE-013 | Authorization revoke → Introspection | introspection 对撤销授权的 Token 返回 inactive/拒绝，且不泄漏额外元数据 |
| OAUTH2-LIFECYCLE-014 | Authorization revoke → Refresh | 撤销提交后旧 Refresh Token 不得生成有效后代 |
| OAUTH2-LIFECYCLE-015 | Authorization delete 第二条 SQL 故障 | Token 与 Authorization 删除同事务回滚 |
| OAUTH2-LIFECYCLE-016 | Refresh 与 Authorization revoke 双连接竞争 | 以数据库提交顺序证明无撤销后复活 |
| OAUTH2-LIFECYCLE-017 | Refresh 与 Client disable/delete 双连接竞争 | 无客户端停用/删除提交后的迟到签发 |
| OAUTH2-LIFECYCLE-018 | 同一 Refresh Token 双消费 | 仅一个条件消费成功，另一个无 Token Pair 副作用 |
| OAUTH2-LIFECYCLE-019 | Client secret rotate 与 token 请求竞争 | 旧/新 Secret 窗口符合批准策略且可审计 |
| OAUTH2-LIFECYCLE-020 | Resource Server introspection delegation | 仅显式受信资源服务器可查询，并按资源受众限制结果 |

### 40.5 实施前的数据库契约检查

实施者必须先核对 V61/V62 的完整 DDL 与现有数据约束，再决定是否新增约束/索引。重点检查：

- `oauth_token` 到 `oauth_authorization`、`oauth_client` 的关联键是否能唯一定位租户和客户端；不能仅凭非全局唯一的 client_id 关联。
- Refresh Token 是否有明确 family/parent/consumed_at/replaced_by 语义；若无，不能声称已支持 Token Family 撤销。
- 授权撤销是否可在一个数据库事务内定位并处理所有 Access/Refresh 后代；大集合处理若改异步，必须定义撤销 SLA、Outbox 重试和消费端 fail-closed 策略。
- 删除客户端若保留历史 Token，必须有 tombstone/状态字段或其他稳定身份引用；物理删除不得让资源消费入口失去生命周期判断依据。
- 所有 token hash 查询和状态更新必须有唯一索引/条件更新；用 EXPLAIN 与真实 PostgreSQL 验证性能，不在未评估数据规模时引入全表扫描。

### 40.6 当前状态与安全边界

- 第38、39节源码发现已收敛为状态机与竞态验收契约；本节为设计/测试规格，不代表代码修复。
- 新增 OAUTH2-LIFECYCLE-010..020：`NOT_CREATED / NOT_RUN`。
- Client 禁用既有 Token 策略、Introspection 委托、UserInfo 资源策略：`NOT_VERIFIED`，需独立决策。
- 本轮不修改 Backend 产品代码、测试代码、V290/Flyway 迁移、Gateway 行为或运行配置。
- 未执行 Maven、PostgreSQL、Redis、Browser E2E、本地 Self-hosted Runner；没有测试 PASS 结论。
- PR #28 继续 Open/Draft；本节不构成 APPROVE、合并、部署或 Worker 启用授权。


## 41. OAuth2 Opaque Token 与 user-global auth_version / Outbox 撤权边界（2026-12-09）

本节明确 OAuth2 opaque Token 生命周期与普通 OneVue JWT 的授权版本撤权链不能混为一谈。Backend 静态基线：`5df7b836c9793bc510819073324b4388827a7a10`。本节是跨模块契约审计，不代表 OAuth2 已接入 V290 Outbox。

### 41.1 两条不同的令牌验证路径

- 普通 API JWT：由 Gateway Resource Server 验签，并由 AuthVersionFilter 对 JWT 中的 userId/authVersion 与 Redis 投影版本执行门禁；Redis miss fail-closed。V290 Outbox A1/A2/A3设计面向该 user-global 授权版本投影。
- OAuth2 opaque Access/Refresh Token：由 Auth OAuth2 Repository 按 token hash 查询数据库记录，依据 token type、revoked、expiry 等字段执行消费；它不是普通JWT，不会因为 Gateway JWT Filter 存在就自动获得同样的 auth_version 检查。
- File delegated JWT：独立 audience `onevue-file`，并按 purpose/scope 与资源绑定校验；不能通过扩大普通JWT audience 或把 opaque token 当JWT来统一。

因此，**AuthVersion Outbox 已工作不等于 OAuth2 opaque Token 已撤销**；反过来，撤销 oauth_token 行也不等于普通 JWT / BFF Session / File delegated JWT 已全部失效。

### 41.2 必须决策的跨令牌撤权矩阵

| 触发事件 | 普通 API JWT | OAuth2 opaque Token | File delegated JWT | BFF Session |
|---|---|---|---|---|
| 用户角色/权限变化 | user-global auth_version + Outbox投影 | 需定义是否同步撤销/版本检查 | 需定义短TTL与资源操作复核 | 需定义是否重建权限快照/重签 |
| 用户跨租户成员关系变化 | user-global版本变化，tenant仅为事件上下文 | 按授权tenant/subject明确撤销范围 | 需检查绑定tenant和资源归属 | 必须防止旧tenant session继续重签 |
| 用户停用/删除 | 版本门禁与用户状态检查 | opaque Token消费必须检查用户状态或原子撤销 | File入口必须检查委托目的与资源状态 | Session与refresh路径必须同步失效 |
| 密码变更/全局登出 | auth_version按批准策略递增 | Refresh/Access后代处理需明确 | 短TTL不能替代资源级撤权 | refresh family/rotation需明确 |

表中未有实现证据的格子均为待决策项，不得宣称已由Outbox覆盖。

### 41.3 关键一致性缺口与验收项

新增以下跨令牌验收：

| ID | 场景 | 必须证明 | 状态 |
|---|---|---|---|
| CROSS-TOKEN-001 | user-global auth_version递增后旧OAuth2 opaque Access Token | UserInfo/Introspection/资源消费按批准策略拒绝或仍有效，所有入口一致 | NOT_CREATED / NOT_RUN |
| CROSS-TOKEN-002 | user-global auth_version递增后旧OAuth2 Refresh Token | 不得生成超越撤权线性化点的有效后代 | NOT_CREATED / NOT_RUN |
| CROSS-TOKEN-003 | 用户停用/删除与OAuth2 opaque Token消费竞争 | 用户状态提交后无迟到消费/签发 | NOT_CREATED / NOT_RUN |
| CROSS-TOKEN-004 | BFF旧Session refresh与auth_version变化竞争 | 旧权限快照不能重签为过期/默认版本JWT | NOT_CREATED / NOT_RUN |
| CROSS-TOKEN-005 | File delegated JWT与用户/授权撤销竞争 | audience/purpose/scope/resource绑定仍有效，短TTL不被误认为即时撤权 | NOT_CREATED / NOT_RUN |
| CROSS-TOKEN-006 | Outbox投影延迟期间OAuth2 opaque Token消费 | 明确其独立撤权SLA，不得以JWT Redis投影成功冒充opaque token已撤销 | NOT_CREATED / NOT_RUN |

### 41.4 设计边界

- 不把 OAuth2 opaque Token 强行转换为 JWT，也不把 V290 Outbox 事件直接解释为 OAuth2 Token Row 已更新。
- 若选择 opaque Token 消费时回源检查 user.auth_version/用户状态/授权状态，必须验证同一请求的事务快照、索引、故障时fail-closed语义及可接受延迟。
- 若选择 Outbox 异步批量撤销 OAuth2 Token，必须定义事件到 Token Row 的映射键、幂等性、批量边界、重试/死信、撤权SLA和投影延迟监控；不能在尚无聚合键设计时假设一个 user_id 事件即可安全撤销所有tenant/client授权。
- 若选择双路径并存，需明确数据库权威状态与缓存投影的优先级，不能让 Redis miss、stale hit 或 OAuth2 DB暂时不可用造成 fail-open。
- File delegated JWT 和 BFF Session各有独立的生命周期与撤销契约，不能把其验证责任转嫁给普通 Gateway JWT Filter。

### 41.5 当前状态

- 普通JWT / OAuth2 opaque Token / File delegated JWT / BFF Session路径差异：静态架构契约已记录。
- OAuth2 opaque Token消费接入auth_version或Outbox：未证明，NOT_VERIFIED。
- CROSS-TOKEN-001..006：NOT_CREATED / NOT_RUN。
- 本节未修改Backend产品代码、测试代码、V290/Flyway、Gateway或Redis实现；未运行Maven/PG/Redis/Browser/本地Runner；PR #28继续Draft。


## 42. Backend 主线前移后的授权审计基线漂移门禁（2026-12-09）

### 42.1 新观察到的主线提交

本轮重新查询 Backend `main` 提交记录，最新可见提交为：

- SHA：`223d83685c87a4d7229af99b02464002ce3bf1f2`
- Commit：`merge: update menu data policy API branch with latest main`
- 本轮获取的提交差异包含 DataBusEnvelope / DataBusCodec、请求关联ID和数据脱敏相关变更。
- 该提交的可见差异未提供足够证据证明 OAuth2 / AuthVersion / V290 授权路径已改变或保持不变；不得据此推断授权代码无变化。

之前审计使用的 Backend 基线 `5df7b836c9793bc510819073324b4388827a7a10` 因此只能作为历史基线，不应继续被写成当前main HEAD。

### 42.2 审计结论的基线分级

从本节起，所有既有源码发现分成三类：

1. **历史源码事实**：在旧基线有精确Blob/commit证据的发现，保留其历史准确性。
2. **当前主线待复核**：涉及OAuth2、AuthVersion、PBAC/ABAC、Gateway、V290、BFF、Mobile、File的结论，在新main上重新读取对应源码/DDL前均标记 `BASELINE_RECHECK_REQUIRED`。
3. **协议/测试设计**：不依赖某个实现细节的状态机、双连接并发、故障回滚和证据契约可继续作为设计规格，但实际测试仍须以待验收分支的完整SHA为准。

### 42.3 重新基线的强制步骤

在下一次任何Backend实现或测试获批后，必须先：

- 记录 main、目标分支、PR head 的完整40位SHA及父提交关系。
- 在同一个目标SHA读取 OAuth2 Controller/Repository/Service、V61/V62 DDL、BFF/Mobile refresh、TokenService、AuthVersionStore、Gateway Filter、V290 migration/repository。
- 逐项比对本文件第15至41节引用的源码Blob；不同则重新确认结论，不能只更新文档里的基线字符串。
- 检查主线新增迁移是否改变 oauth_client、oauth_authorization、oauth_token 的唯一约束、外键、索引或状态字段。
- 将每项结论标记为 CONFIRMED_ON_NEW_BASELINE、CHANGED、NO_LONGER_APPLIES 或 NOT_VERIFIED，并保留差异证据。
- 所有专项测试必须针对同一目标SHA运行；不能用旧基线源码结论搭配新基线测试结果。

### 42.4 当前状态与防误报

- 最新可见 Backend main 提交：`223d83685c87a4d7229af99b02464002ce3bf1f2`。
- OAuth2 / AuthVersion / V290 对应源码在该SHA上的逐文件复核：`NOT_RUN`。
- 旧基线第15至41节的实现性结论：保留为历史源码事实，当前主线适用性 `BASELINE_RECHECK_REQUIRED`。
- 未运行 Maven/PG/Redis/Browser/本地Runner；未修改Backend产品代码、测试代码或迁移。
- 本节不改变 PR #28 Draft 状态，不构成实施、合并或部署授权。


## 43. 第42节主线 HEAD 误判的纠正与证据优先级（2026-12-09）

### 43.1 纠正声明

第42节将提交 `223d83685c87a4d7229af99b02464002ce3bf1f2` 描述为 Backend main 最新可见提交，该判断证据不足，现明确撤回。该SHA来自此前提交检索结果及其提交详情；检索结果并未证明该提交属于 main 分支HEAD。不得继续引用第42节的“main已前移”结论。

### 43.2 本轮重新核对结果

通过 Backend 仓库限定的最近提交查询（repository_full_name=`jake1012wj/onevue-webflux`，按 committer-date 降序）返回的首位提交为：

- Backend main 当前可确认基线：`5df7b836c9793bc510819073324b4388827a7a10`
- 随后返回的历史提交包括：`0e68494c409757c8f392bff00285960edfc91bd0`、`34c3cb125a8f8e489d77d7a7e99088351d80cc88`、`d03e6f5036d9c86cba4cc4e388e97849d4dc7e6d`。
- 对比 `5df7b836...` 与 `223d836...` 返回 `status=behind`、`behind_by=210`、`ahead_by=0`、`total_commits=0`、文件列表为空；这不是main前移的证据，反而说明不能把223提交当作main当前HEAD。

### 43.3 当前有效基线及证据纪律

- 本文件第15至41节使用的 Backend 基线 `5df7b836c9793bc510819073324b4388827a7a10`，在本轮重新查询中仍是最近提交列表首位；恢复为当前可确认审计基线。
- 第42节保留为审计记录，但其“主线已前移”结论已撤回；DataBus差异不作为授权主线变化证据。
- 后续必须以仓库限定的main分支HEAD/PR base SHA/目标分支SHA三者交叉确认，不能只依赖全局提交搜索、提交消息或单个commit diff。
- 若查询接口无法返回明确分支指向，则标记 `NOT_VERIFIED`，不猜测分支归属。
- Code History PR 的 base SHA（Code History main）与 Backend main SHA 属于不同仓库，不得混用。

### 43.4 当前状态

- Backend main 可确认审计基线：`5df7b836c9793bc510819073324b4388827a7a10`。
- OAuth2/AuthVersion/V290逐文件重新读取：`NOT_RUN`；本轮仅纠正分支基线误判，没有声称完成源码复核。
- Maven/PG/Redis/Browser/本地Runner：`NOT_RUN`。
- 未修改Backend产品代码、测试代码、迁移或运行配置；PR #28继续Draft，不构成实施或合并授权。


## 44. OAuth2 当前主线源码复核：Client 绑定、单次消费与撤权传播（2026-12-09）

### 44.1 复核基线与证据

本节直接以 Backend `main` ref 指向的完整提交 `5df7b836c9793bc510819073324b4388827a7a10` 为基线。已通过 Git ref API核对 `refs/heads/main` 的 object SHA，与 PR #1572 merge SHA 一致。以下 Blob SHA 均来自该提交的递归 Git tree：

| 文件 | Blob SHA |
|---|---|
| `OAuth2Controller.java` | `054aefcbd2fa90f4f74dc0cdc9bfd3480580b335` |
| `OAuth2Repository.java` | `8edefba080909e351d0c82e1eea5089c3d2bc8ae` |
| `OAuth2ClientService.java` | `067491452cc19cf27890a039e6ec54e2e43266e4` |
| `BffSessionService.java` | `a669afecee2fc980ea529a6ca14ab2b331c4cc79` |
| `AuthVersionStore.java` | `fadc9e8f83d36b7b870e56533dc07dc4b4d3103e` |
| `AuthVersionFilter.java` | `f32f0fd3218a630613f47ad3a7faaf0a33034b7b` |
| `V61__oauth2.sql` | `5514c0cbefd531414689be9a6704e94a0a6cc1fb` |
| `V62__oauth2_full.sql` | `d9389877bdaa551c764c38333e92f66ee364768d` |
| `V290__auth_version_transactional_outbox.sql` | `3722b4514304f70b00c0789058163e8193268d5f` |

本节为源码静态复核，不是动态漏洞验证；以下风险需专项测试确认影响，不得描述为已复现。

### 44.2 高优先级发现：Refresh Token 未绑定认证客户端

源码路径：

- `OAuth2Controller.token` 先按请求认证得到 Client（约第212-239行）。
- `refresh`（约第323-328行）调用 `repository.findActive("REFRESH", hash)`，未把当前 Client ID 传入查询。
- `issuePair`（约第330-347行）使用当前认证 Client 的 clientId/TTL 签发新令牌，但 tenantId、userId、authorizationId、scopes取自原 TokenRow。
- `OAuth2Repository.findActive`（约第163-171行）仅按 type/hash/revoked/expiry 查询，不校验 client_id、tenant_id 或授权状态。

风险：Client A 的有效 Refresh Token 若被提交到 Client B 的 Token Endpoint，当前源码路径没有在消费前证明 token row 属于 Client B。签发结果会组合 Client B 的 clientId/TTL 与原 token row 的 tenant/user/authorization/scopes，可能形成跨 Client 令牌替换或授权上下文混淆。是否能在实际部署中利用，仍需双租户/双客户端 PostgreSQL IT 验证。

### 44.3 高优先级发现：Refresh Token / Authorization Code 单次消费存在竞争窗口

源码路径：

- `consumeCode` 先 SELECT 未撤销且未过期的 code，再单独 UPDATE `revoked = TRUE WHERE id = :id`；更新条件没有 `AND revoked = FALSE`，也没有通过 RETURNING/rowsUpdated 证明只有一个消费者成功。
- `refresh` 同样先 `findActive`，再单独 `revoke(hash)`，最后签发令牌。
- 当前这几步未显示被同一事务或原子条件更新包裹。

风险：两个并发请求可能都读到有效 code/refresh token，随后都执行撤销并签发令牌。需 PostgreSQL 双连接屏障测试；不能用单线程 Mock 测试代替。建议设计为单条条件 UPDATE ... WHERE revoked=false AND expires_at>now() RETURNING ...，并确保只返回一个消费结果；或采用等价的事务锁定方案。最终实现需保留统一锁序及事务边界评审。

### 44.4 高优先级发现：Introspection / Revocation 缺少 Token-Client 绑定

源码路径：

- `introspect` 先验证调用 Client secret，再通过 `findActive("ACCESS", hash)` 查询 token；该查询没有附加 `client_id = authenticatedClient.clientId`。
- `revoke` 先验证调用 Client secret，再调用 `revoke(hash)`；Repository 更新条件只有 token_hash。
- 因此源码没有证明 introspection/revocation 调用者必须是该 token 的所属 Client，亦未见 token owner/authorization owner policy 参数。

风险：任意已认证 Client 可能对另一 Client 的 Token 做 active 状态探测或撤销。需双 Client 隔离 IT 验证，并明确 OAuth2 RFC 对 confidential client 的 token introspection/revocation 授权策略；不能直接假定所有 token 都允许跨 client introspection。

### 44.5 高优先级发现：Authorization 状态与 Token 有效性未形成统一判定

源码路径：

- `findActive` 只检查 token type/hash/revoked/expiry。
- 未 JOIN `oauth_authorization` 检查 authorization.status / expires_at。
- `userinfo` 直接调用 `findActive("ACCESS", hash)`，未检查 client 当前状态、授权状态、user status 或 user-global auth_version。
- `OAuth2ClientService.updateAuthorization` 可修改授权状态；`deleteAuthorization` 删除授权及其 token（需继续核实完整方法及事务性）。

风险：授权记录状态被设为 REVOKED/非 ACTIVE 后，现有 token 查询可能仍只依赖 token 自身 revoked/expiry；授权撤销与 Access/Refresh Token 立即失效之间缺少源码级统一约束。需要授权状态变更与 Token 查询并发测试、客户端禁用/删除与 introspection/userinfo/refresh 并发测试。

### 44.6 高优先级发现：OAuth2 Client ID 在 DDL 中仅租户内唯一，但认证查找未带租户

源码路径：

- V61：`UNIQUE (tenant_id, client_id)`，不是全局 `UNIQUE(client_id)`。
- `OAuth2Repository.findClient(clientId)` 仅 `WHERE client_id = :clientId AND status='ENABLED' LIMIT 1`，无 tenant_id 条件。
- 这会导致同一 client_id 在多个租户下存在时，认证端查询可能命中不确定租户记录；LIMIT 1 不保证唯一且没有明确排序。

风险：Client 认证与租户归属不确定，可能跨租户混淆。应明确 client_id 是否全局唯一：若全局唯一则补全局唯一约束并做迁移冲突预检；若租户内唯一，则 Token Endpoint 必须有可靠租户来源并在 Client/Token/Authorization 查询全链路绑定 tenant_id，不能从用户提交字段信任 tenant_id。

### 44.7 BFF Session refresh 与 auth_version 撤权链路缺口待确认

源码路径：

- `BffSessionService.refresh` 仅 `sessionStore.find(sessionId, now)` 后重新签发内部 JWT 并保存 Session。
- 本方法未直接读取 PostgreSQL user.auth_version，也未调用 `AuthVersionStore` 校验当前值。
- `AuthVersionStore` 目前只有 Redis `set` / `bump` 两个方法；`AuthVersionFilter` 对普通 API JWT 读取 Redis 版本并拒绝不匹配，但 BFF refresh 是否先校验用户状态、auth_version及撤权 epoch，不能由该 Gateway Filter 自动保证。

风险：如果 Session 在撤权后仍存活，refresh 可能给旧 Session 重新签发内部 JWT。需追踪 requireSession/sessionStore 数据结构和所有撤权入口，并做 user-global auth_version 变化与 BFF refresh 的并发 IT。不能简单把 Redis Outbox 最终投影成功视为 refresh 入口即时撤权。

### 44.8 需新增的 PostgreSQL 专项测试矩阵

建议新增以下测试标识，全部尚未创建/执行：

| ID | 测试目标 | 关键断言 |
|---|---|---|
| OAUTH2-BIND-001 | Client A 的 Refresh Token 提交给 Client B | B 不得消费/签发；原 Token 状态不变 |
| OAUTH2-BIND-002 | Client A introspect Client B Token | 按明确策略拒绝或 inactive，不泄露 token 信息 |
| OAUTH2-BIND-003 | Client A revoke Client B Token | 不得跨 Client 撤销 |
| OAUTH2-TENANT-001 | 两租户相同 client_id | 认证结果必须唯一且租户绑定确定 |
| OAUTH2-ONCE-001 | 双连接同时兑换同一 Authorization Code | 恰好一个消费成功，最多一组令牌 |
| OAUTH2-ONCE-002 | 双连接同时刷新同一 Refresh Token | 恰好一个刷新成功，最多一组后继令牌 |
| OAUTH2-AUTH-001 | Authorization 改为 REVOKED 后调用 userinfo/introspect/refresh | 所有入口遵循同一撤权策略 |
| OAUTH2-CLIENT-001 | Client disable/delete/secret rotate 与 refresh 并发 | 结果遵循线性化策略，无旧密钥继续签发 |
| OAUTH2-BFF-001 | auth_version 递增后旧 BFF Session refresh | 不得重签旧授权快照 |
| OAUTH2-BFF-002 | user disabled/deleted 与 BFF refresh 并发 | 禁止重新签发有效内部 JWT |

### 44.9 当前结论与执行状态

- Backend main 精确基线：`5df7b836c9793bc510819073324b4388827a7a10`。
- 上述源码 Blob 与 main tree 一致，属于当前基线静态发现。
- 高优先级静态风险：Client 绑定、单次消费原子性、授权状态传播、租户内 client_id 唯一性、BFF refresh 撤权检查。
- 动态可利用性/并发复现：`NOT_VERIFIED`。
- OAuth2 PostgreSQL 专项测试：`NOT_CREATED` / `NOT_RUN`。
- Maven/PG/Redis/Browser/本地Runner：`NOT_RUN`。
- 本节不修改 Backend 产品代码、测试代码或迁移，不授予实现/部署/合并权限；PR #28 保持 Draft。


## 45. OAuth2 Consent 回跳约束与 BFF Refresh 测试覆盖复核（2026-12-09）

### 45.1 本节新增源码证据

仍以 Backend main `5df7b836c9793bc510819073324b4388827a7a10` 为准，重新读取以下文件：

| 文件 | Blob SHA |
|---|---|
| `OAuth2Controller.java` | `054aefcbd2fa90f4f74dc0cdc9bfd3480580b335` |
| `OAuth2ClientService.java` | `067491452cc19cf27890a039e6c54e2e43266e4` |
| `BffSessionService.java` | `a669afecee2fc980ea529a6ca14ab2b331c4cc79` |
| `BffSessionServiceTest.java` | `dc15d03f08d908b418db3d780d9fe2e82adaa69d` |
| `BffSessionTokenResolver.java` | `f83294996afdf7d61c8d0bd117ddaae896e6e0ec` |

### 45.2 新增高优先级发现：Consent GET/POST 未在自身入口校验 redirect_uri

源码路径：

- `authorize`（约第68-99行）会检查 `client.redirectUris().contains(redirectUri)`。
- `GET /consent`（约第107-121行）独立接收 `client_id`、`redirect_uri`，查询 Client 后直接生成 consent page，没有复用/执行 authorize 中的 redirect URI 白名单校验。
- `POST /consent`（约第129-156行）从表单读取 `client_id`、`redirect_uri`、`scope`、`state`、`decision`；approve 分支查询 Client 后直接调用 `issueCode`，没有再次校验 redirect URI 与 Client 注册值一致。
- 拒绝分支也直接将表单 `redirect_uri` 拼接 `error=access_denied` 和 state 后回跳。
- `issueCode`（约第158-172行）按传入 redirectUri 写授权属性并生成 Location，没有在该安全边界重新验证白名单。

风险：即使常规 `/authorize` 路径做了白名单检查，直接访问 Consent GET/POST 或篡改表单隐藏字段，仍可能绕过该入口校验，向未注册地址回跳并泄露授权码/错误响应。此为源码静态路径缺口，尚未动态复现。修复应将 client/redirect_uri/scope/state 绑定到服务端一次性 consent transaction（或签名/会话绑定上下文），GET 和 POST 均从服务端验证该上下文；所有批准/拒绝回跳均再次执行精确 URI allowlist 比较。不得只依赖浏览器隐藏字段。

建议专项测试：
- OAUTH2-CONSENT-001：GET consent 使用未登记 redirect_uri，不返回可提交授权表单。
- OAUTH2-CONSENT-002：篡改 POST 隐藏 redirect_uri 后 approve，不签发 code、不回跳到外站。
- OAUTH2-CONSENT-003：篡改 POST 隐藏 redirect_uri 后 deny，不回跳到外站。
- OAUTH2-CONSENT-004：合法 authorize → consent → POST 的 client_id/redirect_uri/state/scope 绑定，重复提交与会话切换不能串用。
- OAUTH2-CONSENT-005：redirect URI 精确匹配；禁止 contains/前缀/编码规范化差异造成绕过。

### 45.3 授权管理端状态变更和删除的原子性仍未建立

`OAuth2ClientService.updateAuthorization` 仅更新 `oauth_authorization.status/scopes/resources`，未同时撤销其 Access/Refresh Token，也未创建 auth_version/outbox 事件。`deleteAuthorization` 先删除对应 `oauth_token`，再删除 `oauth_authorization`；静态方法链未显示明确事务边界。需验证调用链是否有外层事务；在未证明前，不能假设两个 DELETE 原子提交。更重要的是，Token 访问查询当前未 JOIN authorization 状态，因此单独把 authorization 标为非 ACTIVE 不足以保证已有 token 失效。

建议新增：
- OAUTH2-AUTH-002：将授权状态改为 REVOKED 后，ACCESS/REFRESH/CODE 三类 Token 均按统一策略失效。
- OAUTH2-AUTH-003：授权状态更新与 Token 使用并发，结果线性化。
- OAUTH2-AUTH-004：删除授权与 Token 使用并发，不允许删除部分成功后仍签发。
- OAUTH2-AUTH-005：删除授权事务中途失败，验证授权与令牌记录保持一致。

### 45.4 BFF Refresh 已有单元测试，但测试未覆盖撤权版本变化

源码证据：

- `BffSessionService.refresh`（约第420-435行）从 Session Store 读取会话后直接以 `toAuthContext(session)` 生成新的内部 JWT，再保存 Session。
- 登录路径（约第153-181行）可见调用 `AuthVersionStore.set(userId, authVersion)`；refresh 方法本身没有读取 DB 当前 auth_version，也没有调用 AuthVersionStore 对照 Session 中版本。
- `BffSessionServiceTest.refreshRotatesInternalJwtWithoutExtendingSession`（约第277-315行）只断言 JWT 更新、Session ID 不变、绝对过期时间不延长；未模拟 auth_version 递增、用户禁用/删除、角色/数据范围变更。
- `BffSessionTokenResolver.resolve`（约第89-120行）从 Redis 读取 Session JSON，检查内部 JWT/过期/MFA，然后直接返回内部 JWT；该解析路径也没有直接查询用户当前 auth_version。

因此已存在 BFF refresh 单测，不应笼统标记为“没有 BFF 测试”；准确缺口是**没有覆盖撤权版本与用户状态变化的 BFF refresh / gateway resolve 集成场景**。

建议新增：
- OAUTH2-BFF-003：Session 快照 auth_version=V，DB 当前版本=V+1，refresh 必须拒绝并撤销/隔离旧 Session。
- OAUTH2-BFF-004：Redis auth-version 投影落后于 DB 时，refresh 不得仅凭旧 Session 快照签发。
- OAUTH2-BFF-005：用户 disabled/deleted 后 refresh 和 Gateway resolve 均拒绝。
- OAUTH2-BFF-006：refresh 与 auth_version bump 并发，确保旧版本 JWT 不会在撤权完成后继续被重签。
- OAUTH2-BFF-007：Redis Session 存在但 DB 用户不存在/状态禁用，Gateway resolve 的失效策略有明确证据。

### 45.5 执行状态与决策

- Consent redirect_uri 绕过：静态源码风险，动态验证 `NOT_VERIFIED`。
- Authorization 状态与 Token 原子撤销：`NOT_VERIFIED`。
- BFF refresh 撤权版本测试：既有基础单测存在；专项测试新增项 `NOT_CREATED` / `NOT_RUN`。
- OAuth2 Consent / Authorization / BFF PostgreSQL 专项 IT：`NOT_CREATED` / `NOT_RUN`。
- Maven、PostgreSQL、Redis、Browser、Self-hosted Runner：`NOT_RUN`。
- 未修改 Backend 产品代码、测试代码或迁移；PR #28 保持 Draft；本节仅作审计与准入规格，不代表批准实施。


## 46. PBAC/RBAC 授权写入口与撤权证据链复核（2026-12-09）

### 46.1 精确基线与源码 Blob

Backend `refs/heads/main` 当前指向 `5df7b836c9793bc510819073324b4388827a7a10`。递归 Git Tree 未截断。逐文件读取：

| 文件 | Blob SHA |
|---|---|
| `AdminServiceImpl.java` | `83ceb3835b87ab023fe4b0fc9cc1d5fea7fef0d1` |
| `AdminServicePermissionRevocationTest.java` | `7259b406b04fe68a0d803ea66eee4bd4abc4f468` |
| `RoleServiceImpl.java` | `c5834465b981d94148bfddeb8fe50ab00a3a6aa4` |
| `AuthSessionRevoker.java` | `8d52255a0a2a8484533998639e0f67183b5f238c` |
| `UserRepository.java` | `aa7247f48f9b9a04990569100fcbb8ebcd207c8e` |
| `AuthVersionStore.java` | `fadc9e8f83d36b7b870e56533dc07dc4b4d3103e` |
| `AuthVersionFilter.java` | `f32f0fd3218a630613f47ad3a7faaf0a33034b7b` |

### 46.2 确认：用户数据范围变更没有同步认证版本/会话撤销

`AdminServiceImpl.saveUserDataPermissions`（约1507-1521行）有 R2DBC `@Transactional`，在事务内删除并重建 `onevue_user_data_scope`，但方法链未调用 `UserRepository.bumpAuthVersion`、`AuthVersionStore.bump` 或 `SessionRevoker.revokeAll`。

这比“数据权限更新缺少事务”更精确：数据范围关系替换本身处于事务中，但**权限变更与已签发 JWT/BFF Session 的失效没有共同的持久化提交协议**。若旧 JWT/Session 快照继续用于鉴权，数据范围变更之后的访问是否读取实时范围，必须按各业务 PEP/PDP 查询路径分别证明；不能假设仅有 DB 更新就能使缓存/Token 快照立即失效。

### 46.3 确认：用户角色替换事务没有 auth_version bump / Session revoke

`AdminServiceImpl.assignRoles`（约3853行起）有 `@Transactional`，验证租户成员、目标用户和角色，再调用 `replaceRoles` 更新 `onevue_user_role`。当前方法链没有 `bumpAuthVersion` 或 `sessionRevoker.revokeAll`。

这意味着角色关联表的替换是事务性的，但与旧 JWT 的 roles/permissions 快照及 BFF Session 撤销没有同一事务性失效事件。需要在所有真实入口（Admin、用户自助、批量、导入、系统内部）完成写入口枚举，不能只修 Admin 单个方法。

### 46.4 角色权限码更新：已有测试覆盖会话撤销成功路径，但没有失败补偿/普通 JWT 版本测试

`AdminServiceImpl.assignRolePermissions`（约3815-3823行）：
1. 先查询角色当前用户集合；
2. 调用 `RoleServiceImpl.assignPermissions` 更新角色权限关系；
3. 在后续 Reactor 链中逐个 `concatMap(sessionRevoker::revokeAll)`。

`RoleServiceImpl.assignPermissions`（约355-399行）本身有事务，事务内删除旧权限关联并重建新关联；但 Admin 外层方法没有把授权关系变更与外部 auth 服务撤销调用放进同一个 PostgreSQL 事务（外部 HTTP 副作用也不应被误认为可纳入 PG 原子提交）。

现有 `AdminServicePermissionRevocationTest` 有两项测试：
- `assignRolePermissionsRevokesEveryAffectedSession`：模拟授权关系更新成功后，两个用户 revokeAll 均成功。
- `failedPermissionAssignmentDoesNotRevokeSessions`：模拟授权关系更新失败，断言不调用 revokeAll。

未覆盖：授权关系事务已提交后，第 N 个 revokeAll 超时/失败；此前部分用户已撤销、其余用户未撤销；重试幂等；普通 JWT auth_version 是否递增；撤权任务是否持久化/可恢复。因此不能把当前两项 Mock 测试解释为已解决“写权限成功但撤权失败”的窗口。

### 46.5 AuthVersion DB/Redis 双层当前仍未形成统一写入调用链

- `UserRepository.bumpAuthVersion(userId)` 是 DB 原子递增接口。
- `AuthVersionStore.bump(userId)` 是 Redis INCR；`set(userId, version)` 是 Redis SET。
- `AuthVersionFilter` 对带 `userId/authVersion` 的普通 JWT 查询 Redis key；key 缺失拒绝（401），Redis 故障映射 503。
- 本轮这三个文件的读取证明两种存储接口存在，但尚未证明角色/数据范围写入口把 DB bump、Outbox 持久化、Redis 投影串成一个事务与可重试链路。不能将直接调用 Redis INCR 作为 DB 权限事务的可靠替代。

### 46.6 本轮新增 PBAC / ABAC 测试准入矩阵

| ID | 场景 | 必须断言 |
|---|---|---|
| AUTHZ-WRITE-001 | saveUserDataPermissions 更新范围 | DB scope 变更与 user-global auth_version/outbox 事件同事务；旧授权快照失效 |
| AUTHZ-WRITE-002 | assignRoles 替换角色 | 角色关联与 auth_version/outbox 同事务；旧 JWT 不可继续使用旧权限 |
| AUTHZ-WRITE-003 | assignRolePermissions 后第 N 个 revokeAll 失败 | 已提交权限变更必有持久化待重试事件；无遗漏用户 |
| AUTHZ-WRITE-004 | GLOBAL 角色权限变化 | 变更前后成员并集去重，跨租户 user-global 版本策略明确 |
| AUTHZ-WRITE-005 | 用户数据范围收紧 | 列表/详情/导出/批量 PEP 均不能沿用旧数据范围 |
| AUTHZ-WRITE-006 | 同用户并发角色/数据范围更新 | 版本递增无丢失，锁序固定，Outbox唯一性符合聚合策略 |
| AUTHZ-WRITE-007 | Redis key 缺失/重启/版本落后 | fail-closed 与从 DB/Outbox 重建策略可证明 |
| AUTHZ-WRITE-008 | 撤权重试与重复投递 | 幂等、可观测、无跳版本及无旧值覆盖 |

### 46.7 必须纠正的边界

- `saveUserDataPermissions` 本身有事务；缺口是授权变更与撤权传播未在持久化事务中配对。
- `assignRoles` 本身有事务；缺口是角色关联与 auth_version/outbox 失效事件未配对。
- `assignRolePermissions` 已有成功路径和“授权写入失败时不撤销”的单测；缺口是授权写入成功后外部撤销失败、部分成功及恢复路径。
- BFF Session revoke 不等于普通 Bearer JWT 失效；必须单独断言 Gateway AuthVersionFilter 对旧 JWT 的结果。
- Redis AuthVersionStore INCR 不等于 DB auth_version/outbox 原子递增；不得用 Redis 先写/后写替代事务 Outbox。

### 46.8 执行状态

- 本节为 Backend main 精确 SHA/Blob 的静态源码复核。
- 新增测试矩阵：`NOT_CREATED` / `NOT_RUN`。
- Maven/PG/Redis/Browser/Self-hosted Runner：`NOT_RUN`。
- 未修改 Backend 产品代码、测试代码、V290 Schema、Gateway 行为或锁序。
- PR #28 保持 Draft；本节不构成实施批准。


## 47. ABAC 菜单数据策略：配置存储与业务 PEP 执行边界（2026-12-09）

### 47.1 精确源码基线

Backend main：`5df7b836c9793bc510819073324b4388827a7a10`，Git Tree 未截断。读取以下文件：

| 文件 | Blob SHA |
|---|---|
| `PermissionServiceImpl.java` | `e15a159a6090e242b16574bfb3beeae02223a7ba` |
| `UserServiceImpl.java` | `0f5bc9abc845b5cbfc0d322a8b71d01c311dbe15` |
| `MenuDataPolicyService.java` | `05f7df7c8b108351481f487c20a66692163dd3b4` |
| `MenuDataPolicyRepository.java` | `a1e93060f422ed4cde59940d5e659ba8ce3f7ebe` |
| `MenuDataPolicyExecutionPlanFactory.java` | `dc3fe2fa499504e7dbffbc20c26146a3c300b28a` |
| `MenuDataPolicySqlPredicateFactory.java` | `6ac44306b5dd49d6a2461e9b1b9c47c56cf2f867` |
| `MenuDataPolicyController.java` | `3ef310c68a11d98ab3dce2f21cd35fbdb1ca7207` |
| `MenuDataPolicyExecutionPlanFactoryTest.java` | `80f14fd3682c409be5d00e07b9eef03783a9d863` |
| `MenuDataPolicySqlPredicateFactoryTest.java` | `5d78c2adecf38323fc54ef7452216c4bee1e540e` |
| `MenuDataPolicyRepositoryPostgresIT.java` | `e960b93c227b2a234e4a5d9dfec3b28fa1b6a589` |

### 47.2 重要澄清：当前菜单数据策略是配置管理，不是已生效的 ABAC PEP

源码注释明确：
- `MenuDataPolicyService` 当前只管理策略配置，不将配置注入业务查询，也不开放启用开关。
- `MenuDataPolicyController` 明确说明只维护配置及 revision，不代表策略已经应用于业务数据查询；策略在查询执行层接入和专项验收完成前保持关闭。
- Controller PUT 仅保存配置，不启用策略，也不改变现有业务查询的数据过滤行为。

因此，当前不得将该菜单策略页面、Resolver 或 Predicate Factory 描述为“ABAC 已在业务查询中执行”。这是已知的功能边界，不应错误报告为运行时已生效的安全控制。

### 47.3 执行工厂本身的约束

`MenuDataPolicyExecutionPlanFactory` 对 `USER_DIRECTORY` 资源：
- resourceKey不匹配即拒绝；
- 启用策略只支持 `ORG_SCOPE`；
- 配置字段白名单仅 `officeCodes/companyCodes`；
- 编码列表最多500项，单项最多128字符，拒绝空白、重复及非字符串；
- 已配置维度为空列表时返回 deny-all；
- 未配置维度不附加限制；
- 机构与公司维度由 Predicate Factory 分别生成固定列名的 AND 条件，编码只进入绑定参数。

**关闭策略返回 unrestricted 是工厂当前明示语义**。在“配置仅存储、策略保持关闭”的当前阶段，这是显式的未启用语义；但在未来策略启用并承诺强制授权之后，任何策略状态丢失、解析失败或启用标志回退都不能静默降级为 unrestricted。启用路径必须有不可绕过的服务端状态、审计和失败关闭保证。

### 47.4 当前已有测试证明了什么、没有证明什么

- `MenuDataPolicyExecutionPlanFactoryTest` 覆盖关闭策略不附加限制、组织维度解析、空维度deny-all、非法配置失败关闭。
- `MenuDataPolicySqlPredicateFactoryTest` 覆盖AND拼接、绑定参数、deny-all谓词和SQL注入值不插入SQL文本。
- `MenuDataPolicyRepositoryPostgresIT` 覆盖租户隔离、revision乐观锁创建/更新、旧revision写入失败及数据库约束。

这些测试分别证明策略配置存储、纯函数执行计划和SQL片段构造的局部性质。它们**没有证明任何实际业务列表/详情/导出/批量查询调用了Resolver、ExecutionPlanFactory和PredicateFactory，也没有证明业务PEP将菜单策略与Tenant/RBAC/用户/角色数据范围做不可放宽的AND合并**。

当前三类证据必须分开：
1. 配置存储：已有PG IT；
2. 策略解析与谓词构造：已有单元测试；
3. 业务PEP端到端强制执行：本轮源码未证明，专项集成测试未证明。

### 47.5 下一阶段业务 PEP 接入验收矩阵

| ID | 场景 | 必须证明 |
|---|---|---|
| ABAC-PEP-001 | 用户目录列表 | 实际SQL包含租户、既有RBAC/用户范围和菜单策略AND谓词 |
| ABAC-PEP-002 | 用户目录详情 | 详情接口不绕过列表相同的数据范围约束 |
| ABAC-PEP-003 | 导出 | 导出SQL与列表采用同一服务端策略快照和约束 |
| ABAC-PEP-004 | 批量读取/批量操作 | 每个目标记录都受相同PEP约束，不能只校验首条 |
| ABAC-PEP-005 | 缺失/重复/未知资源策略 | 不得跨资源复用策略；启用态解析异常失败关闭 |
| ABAC-PEP-006 | 租户与GLOBAL菜单 | GLOBAL菜单定义不等于跨租户策略配置；策略数据仍严格tenant_id隔离 |
| ABAC-PEP-007 | 并发修改策略revision | 单次业务请求使用一个一致快照，不混用多个revision |
| ABAC-PEP-008 | 关闭/启用切换 | 明确“未配置”“管理员关闭”“系统未接入”三个不同状态，不把缺省配置等同授权放行 |
| ABAC-PEP-009 | 角色/用户范围与菜单策略 | 只做交集AND，不得由菜单策略扩大已有权限 |
| ABAC-PEP-010 | 失败与审计 | 策略拒绝、解析异常、PEP绕过尝试均可审计和观测 |

### 47.6 Permission Catalog 写入口的边界

`PermissionServiceImpl.save/delete/deleteBatch` 均有事务及按行锁/引用检查；本轮没有证据证明权限目录元数据维护会自动使关联角色成员的授权快照失效。权限目录变更与角色权限关系变更是两类写入口，需分别评估：
- 仅修改展示名称/描述等元数据，不一定需要撤权；
- 修改权限code、status或删除权限会改变授权语义，必须追踪关联角色、受影响用户和授权快照；
- code修改已有角色引用检查，但状态变更、批量删除与角色授权的并发窗口需由PG测试证明。

不能把 Permission Catalog CRUD 的事务性直接等同于所有角色用户的撤权完成。

### 47.7 执行状态与保护边界

- 本节为精确SHA/Blob静态源码与已有测试源码复核。
- ABAC-PEP-001..010：`NOT_CREATED` / `NOT_RUN`。
- 本轮未执行Maven/PG/Redis/Browser/Self-hosted Runner。
- 未修改Backend产品代码、测试代码、V290、Gateway、策略启用开关或业务PEP。
- PR #28继续Draft；本节不授权启用菜单策略。


## 48. 用户目录 PEP 实际接入复核与上一节结论修正（2026-12-09）

### 48.1 本节结论优先于第47节中的旧判断

第47节“业务查询完全未接入 Resolver / ExecutionPlanFactory / PredicateFactory”的结论不准确。本节基于 Backend main 精确 SHA `5df7b836c9793bc510819073324b4388827a7a10` 重新读取真实调用链，予以修正：

- 用户目录列表、分页查询和 CSV 导出**已经存在静态源码可证明的 PEP 接入**。
- 接入点位于 `AdminServiceImpl`，不是 `MenuDataPolicyService` 或配置 Controller；配置管理与运行时查询执行是分离的。
- 这只能证明源码调用链和 SQL 组合方式，不能代替真实 PostgreSQL 集成测试、API/E2E 验收或生产运行证据。
- 当前不能再笼统报告“ABAC 未接入业务查询”；准确表述是“USER_DIRECTORY 有首期 PEP 接入，其他资源与完整集成验收未证明”。

### 48.2 精确源码证据

基线 SHA：`5df7b836c9793bc510819073324b4388827a7a10`

| 文件 | Blob SHA | 关键位置/职责 |
|---|---|---|
| `onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java` | `83ceb3835b87ab023fe4b0fc9cc1d5fea7fef0d1` | 747-749 列表入口；795-845 分页及单份权限快照；848-1035 SQL 执行与绑定；1568-1589 CSV 导出 |
| `onevue-system/src/main/java/com/onevue/system/controller/UserController.java` | `6e75d6f09f0392988926776fb3ed722f17f147a5` | 205-220 列表；228-255 分页；269-290 导出 |
| `onevue-system/src/main/java/com/onevue/system/config/MenuDataPolicyResourceRegistry.java` | `c670925bf5c2d3789a1ffaef7e358a2935ad06bc` | 仅注册 USER_DIRECTORY，路径 `/system/user`、菜单类型2、权限码 `system:user:list`、Schema `ORG_SCOPE` |
| `onevue-system/src/main/java/com/onevue/system/service/MenuDataPolicyResourceResolver.java` | `b6bbc0c2a5b72527a892b8ef534e2d5a342d9995` | 39-49 从可信 TenantContext 解析资源；54-68 校验 GLOBAL/TENANT 菜单边界和资源特征；70-96 按 tenantId + menuId 读取策略 |
| `onevue-system/src/main/java/com/onevue/system/service/MenuDataPolicyExecutionSwitch.java` | `4a33bf42ddbdbe1d355add726d7880868412efe2` | 24 默认关闭；33-40 启用策略但总开关关闭时抛错 |
| `onevue-system/src/main/java/com/onevue/system/service/MenuDataPolicyExecutionPlanFactory.java` | `dc3fe2fa499504e7dbffbc20c26146a3c300b28a` | 31-60 只接受 USER_DIRECTORY/ORG_SCOPE；限制 officeCodes/companyCodes；空配置维度 deny-all |
| `onevue-system/src/main/java/com/onevue/system/service/MenuDataPolicySqlPredicateFactory.java` | `6ac44306b5dd49d6a2461e9b1b9c47c56cf2f867` | 固定列名生成 AND 谓词，值通过绑定参数传入 |

### 48.3 实际业务调用链与过滤交集

1. `UserController.list/page/export` 分别调用 AdminService 的列表、分页和导出服务。
2. `AdminServiceImpl.listUsers` 进入统一 `queryUsers`；`listUsersPageResult` 先解析一份 `UserQueryScopeSnapshot`，再用同一快照分别执行 count 与 page SQL。
3. `resolveUserQueryScopeSnapshot` 同时解析字段权限、角色业务范围、当前用户角色/数据范围、租户机构树，以及 `USER_DIRECTORY` 菜单策略快照；策略快照先经过执行总开关，再转换成组织约束。
4. SQL 基础条件固定约束当前 `tenant_id`、有效租户成员 `m.status=1` 和未删除用户 `u.is_deleted=0`。
5. 同一 SQL 继续追加调用者机构筛选、角色业务范围、用户级 OFFICE/COMPANY/USER/ROLE 范围、角色 dataScope（SELF/CUSTOM/DEPT/COMPANY），最后追加菜单策略谓词。各约束以 AND 组合，菜单策略不能覆盖或扩大既有范围。
6. CSV 导出 `exportUsersCsv` 明确复用 `listUsers`，因此源码上复用同一用户目录查询过滤链，而不是单独构造无权限导出 SQL。
7. 菜单策略 Resolver 从可信 TenantContext 获取 tenantId；即使菜单元数据属于 GLOBAL，策略仍按当前 tenantId + menuId 读取，不把 GLOBAL 菜单定义当作跨租户共享策略数据。

### 48.4 开关、失败关闭与边界语义

- 系统执行开关默认 false；策略记录 enabled=true 而系统开关关闭时，`verify` 抛出 `MENU_DATA_POLICY_EXECUTION_DISABLED`，不会静默降级。
- 策略记录 enabled=false 时，ExecutionPlanFactory 返回 unrestricted。这是“策略未启用”的显式语义；不能将其误读为策略已经生效。
- 仅允许 `officeCodes` / `companyCodes`；最多500项、单项最多128字符；拒绝空白、重复、非字符串；已配置维度为空列表返回 deny-all。
- Predicate 使用固定服务端列名 `e.office_code` / `e.company_code` 和参数绑定，不接受客户端 SQL 片段。
- 上述是用户目录首期能力，不代表任意业务资源自动受到菜单策略约束。

### 48.5 已发现的覆盖边界与剩余缺口

- Registry 当前只有 `USER_DIRECTORY` 一个资源定义；尚无 `EMPLOYEE_DIRECTORY` 等其他资源定义。
- AdminController 的 `/employee/list`、`/employee/page` 具备 `system:employee:list` 接口权限，但 AdminServiceImpl 的 `listEmployees` / `listEmployeesPage` 当前 SQL 只显式约束 `tenant_id`，分页 count 也仅按 tenantId 统计；未调用 USER_DIRECTORY Resolver，也未证明接入角色/用户数据范围或菜单级 PEP。由于员工目录与用户目录是不同资源，不能把用户目录策略错误套用到员工目录；若产品要求员工目录具备 ABAC，须新增独立资源定义、策略绑定和相应查询执行计划。
- 本轮静态检查未发现用户目录详情/批量读取的独立业务查询入口可供证明；不得据此宣称详情/批量已覆盖。需结合当前路由/API清单继续核对。
- 现有 `UserControllerPageSnapshotTest` 只证明分页 Controller 一次调用 `listUsersPageResult` 并从同一服务结果取总数和行数据，不验证 SQL/PEP。
- `AdminServicePermissionRevocationTest` 仅 Mock 了 Resolver、ExecutionSwitch、ExecutionPlanFactory、PredicateFactory；未验证它们在真实用户查询 SQL 中被调用。
- Factory/Predicate/Resolver 的独立单元测试和策略 Repository PG IT，不等于 AdminService 业务查询端到端验收。

### 48.6 更新后的验收矩阵

| ID | 场景 | 当前状态 |
|---|---|---|
| ABAC-PEP-001 | 用户目录列表实际追加菜单策略 AND 谓词 | 源码调用链已确认；真实 PG/API 测试 NOT_RUN |
| ABAC-PEP-002 | 用户目录分页 count 与 rows 使用同一策略快照 | 源码已确认；并发 revision PG 测试 NOT_RUN |
| ABAC-PEP-003 | 用户目录 CSV 导出复用列表过滤链 | 源码已确认；导出越权回归 NOT_RUN |
| ABAC-PEP-004 | 用户目录详情/批量查询不绕过 PEP | NOT_VERIFIED |
| ABAC-PEP-005 | 缺失/重复/未知资源与启用态解析异常失败关闭 | Resolver 单测覆盖局部条件；业务链集成测试 NOT_RUN |
| ABAC-PEP-006 | GLOBAL 菜单元数据与 tenant-scoped 策略隔离 | Resolver 源码已确认；跨租户 PG 测试 NOT_RUN |
| ABAC-PEP-007 | 策略 revision 并发变化不混用快照 | 分页源码使用同一对象；真实并发 PG 测试 NOT_RUN |
| ABAC-PEP-008 | USER_DIRECTORY 关闭/启用及系统总开关语义 | 开关与工厂源码已确认；真实 Spring/业务测试 NOT_RUN |
| ABAC-PEP-009 | 租户、角色、用户和菜单策略范围只能 AND 收敛 | SQL源码已确认；组合矩阵 PG 测试 NOT_RUN |
| ABAC-PEP-010 | 员工目录独立 PEP 资源边界 | 当前仅 tenant_id 过滤；是否纳入 ABAC 需产品范围决策，NOT_VERIFIED |

### 48.7 执行状态与保护边界

- 本节仅为 Backend main 精确 SHA 的源码静态审计及测试源码审查。
- 本轮没有执行 Maven、PostgreSQL、Redis、Browser E2E 或 Self-hosted Runner；均为 `NOT_RUN`。
- 未修改 Backend 产品代码、测试代码、V290、Gateway、策略启用开关或业务运行配置。
- 本节修正第47节关于 USER_DIRECTORY 未接入业务查询的错误表述；第47节中“员工目录等其他资源未证明接入”的风险仍保留。
- PR #28 继续 Draft；本节不授权策略启用、Worker 启动、合并或部署。


## 49. 员工目录 PEP 与 Permission Catalog 状态撤权缺口（2026-12-09）

### 49.1 本节范围与基线

本节继续以 Backend main 精确 SHA `5df7b836c9793bc510819073324b4388827a7a10` 为唯一源码基线。只记录已读取源码可以支持的结论；不将未读取的运行时链路推断为已验证事实。

### 49.2 员工目录列表与分页的真实 SQL 边界

文件与 Blob：
- `onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`：`83ceb3835b87ab023fe4b0fc9cc1d5fea7fef0d1`
- `onevue-system/src/main/java/com/onevue/system/controller/admin/AdminController.java`：`2f6e20ce914b4ad518ea640631f813c0d007e128`
- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/repository/OnevueEmployeeRepository.java`：`e51826fb01c60c6a69e104623aaffa58c810a9cc`
- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/impl/EmployeeServiceImpl.java`：`e21886d320c0c509fbe2dd2547208bb9ec01e4b1`

已确认：
- `AdminController.employees()` 调用 `AdminService.listEmployees()`；分页接口先调用 `countEmployees()`，再调用 `listEmployeesPage()`。
- `listEmployees()` 通过可信 TenantContext 获取 tenantId，调用 `findAllByTenantIdOrderByEmpCodeAsc`。
- `listEmployeesPage()` 的实际 SQL WHERE 只有 `tenant_id = :tenantId`；动态排序列来自数据库列白名单，分页限制最大100。
- `countEmployees()` 调用 `countByTenantId`。
- 这条链没有调用 USER_DIRECTORY Resolver、ExecutionPlanFactory、ExecutionSwitch 或 PredicateFactory；也未看到角色业务范围、用户级 OFFICE/COMPANY/USER/ROLE 范围条件。
- `/employee/list` 和 `/employee/page` 的接口权限为 `system:employee:list`。接口级权限并不等于行级/组织级 PEP。
- 当前员工目录是 tenant-isolated，但没有源码证据证明同一租户内的角色/用户组织范围已应用。是否要求员工目录使用 ABAC 是产品授权范围决策；若要求，应注册独立的 EMPLOYEE_DIRECTORY 资源和专属 schema/PEP，不得把 USER_DIRECTORY 的 menu permission 直接复用。

### 49.3 员工目录写入口与数据边界

- `saveEmployee` / `deleteEmployee` 通过 TenantContext 获取 tenantId，再进入 EmployeeService。
- `EmployeeServiceImpl.save` 对员工编码、名称、office字段和状态做格式校验；按 empCode 查询现有记录，并校验现有记录 tenantId 后保存。
- `delete` 使用 `findByTenantIdAndEmpCode(tenantId, empCode)` 后删除。
- 本轮未证明员工档案的新增/更新/删除需要递增用户 auth_version；员工记录不是直接用户角色关系，不能不加区分地把员工资料变更当作用户授权变更。
- 员工组织字段变化是否影响员工目录可见性，取决于将来是否定义组织范围 PEP；如果定义，组织字段更新应纳入并发与审计测试。

### 49.4 Permission Catalog：status 更新与 code/delete 的路径不对称

文件与 Blob：
- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/impl/PermissionServiceImpl.java`：`e15a159a6090e242b16574bfb3beeae02223a7ba`
- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/repository/PermissionRepositoty.java`：`c33e1cac6b3147f492ffc7ee527878b6a33f7d6f`
- `onevue-common/onevue-common-database/src/test/java/com/onevue/database/service/impl/PermissionServiceImplTest.java`：`16202b7c76a1a27428f65ff08fa428ea109d7220`
- `onevue-common/onevue-common-database/src/test/java/com/onevue/database/service/impl/PermissionServiceImplTransactionalProxyTest.java`：`e06d5ca9b9deec1bf99e5c1dc8e7d7904da62f2d`

源码行为：
- `PermissionServiceImpl.save` 对更新路径先 `findByIdForUpdate` 并验证 tenantId。
- 修改 permission code 时会调用 `countRoleReferencesByCode(existing.code)`；存在角色引用时拒绝改码。
- 修改 permission status 时只更新现有实体的 status 并保存；该分支没有先检查角色引用，没有调用 AuthSessionRevoker，也没有在该方法内调用 auth_version bump / Outbox 写入。
- 单条/批量 delete 先锁权限行，再检查角色引用；存在引用时拒绝删除。
- 批量删除按 id 排序锁行，并在校验所有目标后统一删除，避免部分删除。
- `PermissionRepositoty.getPermissionsByUserId` 的权限计算 SQL 会过滤 `p.status = 1`、未删除权限、有效用户、有效租户成员和有效角色。因此后续重新从该 SQL 计算权限时，停用权限不会再返回。
- 以上仍不能证明已签发 JWT、Gateway 缓存或 BFF Session 内已有权限快照会在 status 更新时即时失效；当前源码证据不足，标记 `NOT_VERIFIED`，不得声称即时撤权。

### 49.5 当前测试覆盖与遗漏

`PermissionServiceImplTest` 已覆盖：
- 新建权限使用当前租户；
- 跨租户权限删除拒绝；
- 删除被角色引用的权限拒绝；
- 批量删除遇到引用时拒绝；
- 批量删除未引用权限；
- 更新锁定既有权限；
- 修改被角色引用的权限编码拒绝；
- 批量删除重复 id 拒绝。

本轮读取的测试没有覆盖：
- 已被角色引用的权限从 status=1 改为停用；
- 停用后再启用的授权版本/缓存语义；
- 权限 status 变化与 RoleService.assignPermissions 并发；
- status 变更是否使受影响用户的 auth_version / Outbox / BFF Session / Gateway 权限快照失效；
- GLOBAL permission 与 tenant permission 同 code 的引用计数边界；
- PostgreSQL 中 permission 行锁与 role_permission 插入/删除之间的并发证明。

### 49.6 重要并发问题：引用检查不能单独保证写入串行化

`PermissionServiceImpl.save` 锁定 permission 行后读取角色引用计数；`RoleServiceImpl.assignPermissions` 会锁定可见权限行，再更新角色权限关系。必须在 PostgreSQL 上证明两类事务的锁顺序、隔离级别和冲突结果，不能仅凭两个服务都使用 `FOR UPDATE` 就认为竞争安全。

特别是权限 code/status 更新、角色权限分配和删除应形成如下测试：
1. T1 锁定权限行并检查引用；T2 并发尝试分配该权限给角色；
2. T1 尝试停用/改码/删除；T2 已持有角色锁并等待权限行；
3. 同一 code 在 GLOBAL 与 TENANT 权限目录中的引用识别；
4. 批量删除多个权限与多角色并发分配；
5. 每个冲突场景检查最终 `onevue_role_permission`、`onevue_permission` 状态及事务回滚结果。

这些场景当前均 `NOT_RUN`，需纳入后续 PostgreSQL IT；不在本轮直接更改锁序。

### 49.7 下一阶段最小实施/验收切片（不代表已批准实施）

| 切片 | 工作内容 | 验收条件 |
|---|---|---|
| EMP-PEP-001 | 明确员工目录是否纳入 ABAC | 产品权限矩阵明确 tenant-only 或 tenant+组织范围 |
| EMP-PEP-002 | 若纳入，新增独立资源键与组织约束 | list/page/count/save/delete 的授权边界一致 |
| EMP-PEP-003 | 员工目录列表/分页 PG IT | 同租户不同 office/company 角色只能看到交集范围 |
| PERM-STATUS-001 | 权限 status 变更的撤权合同 | 明确即时生效 SLA、JWT/BFF/Gateway 各路径及失败补偿 |
| PERM-STATUS-002 | 引用权限停用/启用测试 | 停用拒绝新授权与后续权限计算；重新启用不复用过期授权快照 |
| PERM-STATUS-003 | status 与角色分配并发 PG IT | 证明不会出现停用权限仍被新分配或撤销被覆盖 |
| PERM-STATUS-004 | GLOBAL/TENANT code 冲突与引用范围 | 引用计数按实际权限实体/作用域判定，不能跨租户误判或漏判 |

### 49.8 执行状态与保护边界

- 本节是精确 SHA/Blob 静态源码审计和现有测试源码审查。
- 本轮未执行 Maven、PostgreSQL、Redis、Browser E2E 或 Self-hosted Runner，全部 `NOT_RUN`。
- 未修改 Backend 产品代码、测试代码、V290、Gateway、Outbox、授权缓存或权限状态处理。
- PR #28/#29 保持 Draft；未批准任何策略启用、Worker 启动、合并或部署。


### 49.9 上层调用链复核：Permission Catalog status 没有外层补偿撤权

进一步读取 `AdminServiceImpl` 后确认：
- `savePermission`（约3720-3722行）只从 TenantContext 取 tenantId 并调用 `permissionService.save`，没有在上层追加 sessionRevoker。
- `deletePermission` / `deletePermissions`（约3731-3744行）同样只是委托给 PermissionService；删除因引用检查而拒绝仍被引用的权限。
- 对照 `assignRolePermissions`（约3815-3823行），它会先读取受影响用户，再更新角色权限关系，随后逐用户调用 `sessionRevoker.revokeAll`。这证明角色权限关联变更有单独的会话撤销流程，而 Permission Catalog status 更新没有复用该流程。
- 不能把 `assignRolePermissions` 的撤销能力外推到 `savePermission(status)`。
- `PermissionRepositoty.countRoleReferencesByCode` 的 SQL 只按 `permission_code` 统计，没有 tenant_id 条件；当前是保守的全局 code 引用检查。若 GLOBAL/TENANT 允许相同 code，此行为可能造成跨作用域误拒绝；是否存在相同 code、DB唯一约束如何定义，需结合迁移和PG测试进一步确认，不能仅凭当前查询断言已发生实际冲突。

因此，PERM-STATUS-001 的问题不是“确认缺少某个 session revoke 调用后就简单补一行”，而是要先确定权限目录状态变化的受影响角色/用户集合、全局权限传播范围、撤权SLA、DB Outbox 原子性及外部 Session 副作用补偿；不能直接把逐用户 HTTP revoke 塞入 PermissionService 的数据库事务。


### 第50节：Permission Catalog 与角色授权的数据库锁图复核（静态源码，非并发结论）

Backend 审计基线仍为 `5df7b836c9793bc510819073324b4388827a7a10`。本节重新读取以下精确 Blob：
- `PermissionServiceImpl.java`：`e15a159a6090e242b16574bfb3beeae02223a7ba`
- `PermissionRepositoty.java`：`c33e1cac6b3147f492ffc7ee527878b6a33f7d6f`
- `RoleServiceImpl.java`：`c5834465b981d94148bfddeb8fe50ab00a3a6aa4`

#### 50.1 已证实的锁获取顺序

- `RoleServiceImpl.assignPermissions` 在事务内先调用 `requireManagedRoleForUpdate`，即先锁角色行；之后调用 `findVisibleForUpdateByCodes`，按权限主键排序锁定可见权限行；随后读取旧权限码、删除并重建角色权限关联。
- `PermissionServiceImpl.save` 更新路径先按权限 id 锁定权限行；改码分支随后执行 `countRoleReferencesByCode`，最后更新权限实体。
- 单条/批量删除同样先锁权限行，再执行角色引用计数；批量删除按 id 排序串行获取权限行锁。
- `findVisibleForUpdateByCodes` 的查询按 id 排序并使用 `FOR UPDATE`，角色权限写入端确实持有角色行锁后再取权限行锁。

#### 50.2 不能误报为已证明的死锁

两条路径存在不同的锁顺序（角色→权限、权限→引用计数），但当前读取的引用计数 SQL 是普通聚合查询，不锁角色行；因此仅凭顺序差异，尚不能构造并证明必然的角色行/权限行死锁环。必须通过 PostgreSQL 双连接屏障测试确认实际锁等待、谓词重检和提交结果。静态审计结论为：锁序不统一、并发结果尚未实证；不是“已经证实死锁”。

#### 50.3 状态更新与授权分配的竞争语义

- `saveUpdatedPermission` 无论 code 是否变化，都会写入传入的非空 status；相同 code 的 status 更新不执行引用计数。
- 角色分配端锁定权限行的查询条件包含 `status = 1`。因此状态更新与角色分配会在权限行锁处串行化；但数据库在等待锁后如何重检条件、最终角色关系是否符合预期，必须以真实 PostgreSQL 并发测试验证，不能用 Mock 测试代替。
- 停用权限后，`getPermissionsByUserId` 查询通过 `p.status = 1` 排除该权限；这只证明重新计算时的过滤条件，不证明既有 JWT、Gateway 或 BFF 权限快照立即失效。

#### 50.4 GLOBAL/TENANT 同编码边界仍需数据库约束证据

- 角色授权查询通过 `(p.tenant_id = 0 OR p.tenant_id = :tenantId)` 与 `p.code = rp.permission_code` 解析权限。
- 引用计数 `countRoleReferencesByCode` 仅按 `permission_code` 统计，不按 permission id 或 tenant scope 区分。
- 这是一种按编码全局保守计数的行为；是否允许 GLOBAL 与 TENANT 同编码、唯一约束是否覆盖作用域、关联表能否无歧义解析，必须继续核对迁移与 PostgreSQL 实际约束。当前不能声称已经发生跨租户越权，也不能声称引用边界正确。

#### 50.5 必须执行的 PostgreSQL 验收

1. 两连接屏障：T1 锁定权限行并改 status；T2 锁角色行并尝试分配该权限；验证等待后的谓词重检和最终关联。
2. 两连接屏障：T1 锁定权限行并改 code；T2 先锁角色行再锁权限；验证旧 code 不会在更新后被新分配。
3. 删除与分配竞争：验证删除引用检查、角色权限插入和事务提交顺序，不出现孤儿或已删除权限的新引用。
4. GLOBAL/TENANT 同 code：先核对迁移唯一约束，再验证授权解析只命中预期权限实体，引用计数不会漏判或误拒绝。
5. 批量多权限与多角色交叉竞争：记录 pg_locks/pg_stat_activity、SQLSTATE、事务最终状态和完整测试 XML。

以上场景均为 `NOT_RUN`。本轮仅精确读取 Backend 源码并补充评审文档；没有修改 Backend 产品代码、测试代码、数据库迁移、Gateway、V290 或运行开关；没有运行 Maven/PostgreSQL/Redis/Browser E2E/本地 Runner；PR #28/#29 继续 Draft，不授权合并、部署或启用 Worker。


### 第51节：统一授权改造的管理端页面同步审计与实施切片（Frontend 基线）

#### 51.1 前端仓库与基线

管理端仓库：`jake1012wj/onevue-admin`，默认分支 `main`。本轮最近提交列表首位为 `4052b32e6340adeeb0d0d176a78e3e758a13a340`（E2E 认证复用证据指标修正，2026-12-08）；此值是已读取的最近提交，不冒充本轮重新读取的 branch ref SHA。

当前管理端是 React + TypeScript + Ant Design。页面集中在 `src/pages/admin`，API 类型与调用集中在 `src/api/admin.ts`、`src/api/oauth2.ts`；页面路由由 `AdminLayout.tsx` 与 `routes.ts` 管理，权限按钮由 `permission.tsx` 的 `Can/usePermission` 控制。必须沿用现有组件、路由、i18n、表格分页和 E2E 模式，不另建平行管理端。

#### 51.2 已存在页面与已确认能力

| 页面 | 当前源码能力 | 对齐统一授权的差距 |
|---|---|---|
| `PermissionPage.tsx` | 权限码、名称、模块派生、状态、分页、编辑/删除 | 尚未展示 resource/action、permission scope、来源/引用关系、变更影响用户、授权版本和撤权状态 |
| `RolePage.tsx` | GLOBAL/TENANT、dataScope、bizScope、fieldPermissions；角色权限树、用户分配、机构分配 | 旧字段仍耦合在角色表单；缺少独立 Grant 管理、策略解释、策略版本和撤权证据呈现 |
| `UserPage.tsx` | 用户资料、角色关联等既有功能 | 缺少用户直接授权/临时授权/授权来源与有效期的统一视图 |
| `EmployeePage.tsx` | 分页、导入导出、CRUD，按钮权限使用 `system:employee:*` | 尚无独立 EMPLOYEE_DIRECTORY 策略/数据范围管理视图；不能在前端假定后端已实施 ABAC |
| `MenuPage.tsx` | 菜单与按钮权限管理 | 需区分菜单元数据、Permission Catalog 和数据策略配置，避免把菜单可见误当作 API 访问授权 |
| `SecurityAuditPage.tsx` | 安全审计、按权限/用户等视图 | 需增加授权决策、Grant/Policy 变更、版本传播、撤权延迟与失败事件的关联检索（以后端契约为准） |
| `OAuth2ClientsPage.tsx` | OAuth2 Client 与授权记录管理 | 需呈现 Client/Authorization/Token 生命周期、撤销状态、Client 绑定与操作审计；不能暴露 Token 明文 |

#### 51.3 重要源码发现

1. `RoleItem/RoleSaveRequest` 仍直接承载 `scopeType/dataScope/bizScope/fieldPermissions`；这属于旧 RBAC 兼容语义，迁移期间必须保留，不能前端先行删除。
2. `RolePage` 已提供 GLOBAL/TENANT、ALL/DEPT/COMPANY/SELF/CUSTOM、bizScope 与 fieldPermissions 编辑，也已有菜单权限树和未映射权限区；新 UI 应以这些现有语义为兼容入口，再逐步增加 Grant/Policy 专业视图。
3. `PermissionPage` 的 `PermissionItem` 目前只有 id/code/name/status；API 使用 `/system/permission/page` 与 `/system/permission/save`。前端不能自行猜测 resource/action/tenant scope/引用影响等字段或新增接口。
4. `admin.ts` 已定义 `MenuDataPolicySummary` 和 `fetchMenuDataPolicySummaries`，目前可读到的契约仅为菜单 ID、schemaKey、revision 等摘要；本轮未发现对应的完整策略编辑/保存 API。角色授权资源树也携带菜单策略摘要，但页面是否完整展示/使用必须单独验收。
5. `EmployeePage` 的前端导出使用当前页面已加载的 `items` 构造 CSV；后端审计显示员工列表/分页尚未证明组织级 PEP。后续必须先统一导出查询契约，避免把“当前页导出”误认为“服务端全量过滤导出”。
6. `AdminApp` 在 BFF 模式通过 `bffMe`、普通模式通过 `fetchUserInfo` 获取权限集合，再交给 `PermissionProvider`。`Can` 仅控制界面可见性，注释已明确服务端仍是最终鉴权点。前端缓存刷新/重新拉取不能替代 Gateway/服务端即时撤权。
7. `routes.ts` 已有 roles、permissions、employees、securityAudit、oauth2Clients 等路由，不应在未完成导航/i18n/权限门禁前新增隐藏路由。

#### 51.4 前端同步目标页面结构

保持现有系统管理入口和旧页面兼容，逐步演进为以下功能分区（菜单显示须由后端实际权限与菜单配置驱动，不得前端伪造权限）：

- **授权总览**：当前租户、授权模型能力、版本/投影健康、待处理撤权与最近失败；只读状态，字段以后端可观测契约为准。
- **权限目录（Permission Catalog）**：resource + action + code、GLOBAL/TENANT scope、状态、被角色/Grant 引用关系、影响范围预览、变更审计。
- **授权关系（Grants）**：Role/User/Group/Tenant/Temporary/Service principal 授权；主体、资源、动作、来源、有效期、优先级/条件、撤销和版本；不把临时/直接授权塞入角色编辑器。
- **策略管理（PAP）**：策略资源、动作、属性条件、版本、启停、模拟/Shadow Decision、审批与审计；区分策略配置与业务 PEP 实际接入状态。
- **数据范围与字段义务**：保留 `dataScope/bizScope/fieldPermissions` 旧值映射，新增策略化表达；展示 Tenant、RBAC、用户/角色范围与 ABAC 的交集，禁止前端提供“放宽租户边界”的覆盖选项。
- **决策与审计**：Allow/Deny、命中 Grant/Policy、原因、资源/动作、策略版本、auth_version、traceId；敏感主体/令牌信息脱敏。
- **会话与撤权**：普通 JWT、BFF Session、File delegated Token、OAuth2 opaque Token 分开展示状态与撤权语义；清楚区分即时失效、异步投影中、失败/重试、未知，不能把 Outbox 已入队显示为“已即时撤销”。

#### 51.5 前后端同步实施顺序与门禁

1. **F0 契约盘点**：从 Backend Controller/DTO/Repository 核实现有接口和响应；建立前后端字段矩阵。缺少后端契约时前端只做不带假数据的只读占位，不发明 API。
2. **F1 兼容增强**：增强 PermissionPage、RolePage、UserPage；保留旧 RBAC 字段和现有接口，补充授权来源/影响范围/操作确认（仅当后端提供真实数据）。
3. **F2 Grant/PAP**：后端接口评审通过后新增独立页面/API/类型/菜单/i18n；临时授权到期、撤销、冲突与审批状态可追踪。
4. **F3 ABAC**：新增 USER_DIRECTORY 与 EMPLOYEE_DIRECTORY 资源策略视图；策略启用状态、PEP 接入状态分开展示；列表/详情/导出/批量使用同一服务端授权结果。
5. **F4 撤权与会话**：接入 auth_version/Outbox/Redis 投影状态、普通 JWT/BFF/File/OAuth2 Token 分型状态；页面不得自行推断撤权成功。
6. **F5 E2E**：独立 BrowserContext；覆盖菜单隐藏仅为 UX、直接 URL/API 仍由服务端拒绝；角色/Grant/Policy/租户切换、失效刷新、分页/导出一致性、i18n、错误与无权限状态。
7. 所有授权管理表格必须分页；表单、列标题、状态、空态、错误、确认提示全部 i18n；中文代码注释与提交说明；无权限入口隐藏但 API 仍服务端鉴权。

#### 51.6 本轮执行边界与验收状态

本轮读取了管理端以下真实文件：`PermissionPage.tsx`、`RolePage.tsx`、`UserPage.tsx`、`EmployeePage.tsx`、`MenuPage.tsx`、`SecurityAuditPage.tsx`、`OAuth2ClientsPage.tsx`、`AdminApp.tsx`、`AdminLayout.tsx`、`routes.ts`、`permission.tsx`、`src/api/admin.ts`、`src/api/oauth2.ts`。

本节仅为前端现状审计与同步实施规格；未修改 `onevue-admin` 产品代码、测试代码、API、菜单或国际化文件；未新增前端接口；未运行 npm build/lint/unit/Playwright/E2E；未部署。前端这些测试状态均为 `NOT_RUN`。Backend Maven/PG/Redis/本地 Runner 仍为 `NOT_RUN`。PR #28/#29 继续 Draft，不合并、不部署、不启用 Worker。


## A2 Worker 本轮代码实现复核（2026-12-09）

Backend PR #1573 在 A1 Repository 基础上新增 Redis 单调投影和受控 Worker，本轮进一步加固租约：

- Worker 对每条已认领事件在 Redis 投影前调用 `renewLease`。
- Redis 投影完成后、`markDelivered` 前再次续租，确认当前 claim_token 仍有效。
- 任一续租失败均不执行后续投影/确认。
- 旧 Worker 检测到租约失效后不再写 RETRY/DEAD，避免旧持有者对新持有者的事件状态产生干扰。
- RETRY/DEAD 更新返回 false 时输出告警。
- 测试覆盖投影前租约失效不执行 Redis 投影、投影后租约失效不确认/不改写事件、投影失败重试、最大尝试死信和正常投影前后两次续租。
- Redis Lua 仍使用十进制字符串比较，不经 double 转换。

最新 Backend PR #1573 HEAD：`c0ebafcfd835810c4b9c4ae34115b8d74f0a98fa`。
旧 HEAD `4cc9e5b414835f980e42bb232c3d43a2dda78dc9` 的 Hosted workflow `48228806155` 仍 Pending 且 jobs 列表为空；最新 HEAD 尚无可确认 workflow run。Maven、真实 PostgreSQL/Redis、多实例、故障注入和本地 Self-hosted Runner 均 NOT_RUN。

### 本轮明确未解决

- 授权写入口尚未统一执行 PostgreSQL auth_version bump + Outbox insert 同事务。
- Worker 指标、死信告警、运维重放/暂停能力尚未实现。
- Redis 丢失后的权威版本全量重建流程尚未实现。
- 需要真实 PG/Redis 测试证明租约续期、claim_token fencing 和 Lua 单调投影。

因此本轮是 A2 Worker 可靠性加固，不是完整生产撤权闭环，也不是部署许可。
