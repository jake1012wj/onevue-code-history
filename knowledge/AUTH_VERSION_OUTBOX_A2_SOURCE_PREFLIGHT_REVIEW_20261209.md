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
