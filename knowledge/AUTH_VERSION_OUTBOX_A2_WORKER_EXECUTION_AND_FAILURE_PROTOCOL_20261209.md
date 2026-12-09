# V290 A2 Worker 第一切片执行与故障验收协议（2026-12-09）

> 本文为 PR #28 的补充评审材料。只定义实现顺序和验收证据，不构成生产启用授权。

## 1. 源码复核补充证据

Backend 基线：`5df7b836c9793bc510819073324b4388827a7a10`。

| 路径 | Blob SHA | 观察 |
|---|---|---|
| `onevue-auth/src/main/java/com/onevue/auth/AuthApplication.java` | `8f4af3af2f3c21716d7acdb653eb3773cd6e076d` | `@SpringBootApplication(scanBasePackages={"com.onevue"})` |
| `onevue-system/src/main/java/com/onevue/system/SystemApplication.java` | `9e2fd1547cba0de594aab31cdafe5b061af0fdc4` | 同样扫描 `com.onevue` |
| `onevue-auth/src/main/resources/application.yml` | `0c99e014bc50b362674852271da5df29a530b846` | application name 为 onevue-auth，Nacos refresh-enabled=true |
| `onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionOutboxRepository.java` | `25d7722f1787069f4300bb6a8f726ed7ea209f4b` | Repository 通过 `@Repository` 被组件扫描；事务操作使用 R2DBC TransactionalOperator |
| `onevue-auth/src/main/java/com/onevue/auth/outbox/ClaimedAuthVersionEvent.java` | `6a074be48a2e088f9f4fcfb3f3ccf624d86e91ac` | 事件携带 auth_version 快照、tenant 上下文和 claim_token |
| `onevue-auth/src/test/java/com/onevue/auth/outbox/AuthVersionOutboxRepositoryPostgresIT.java` | `0b2e24f8700c4aa93d4b7f39230c508ca67625fa` | 已有两个 Repository 实例的并发认领、token fencing、租约过期回收和事务回滚测试 |

以上 SHA 是文件 Blob SHA，不是提交 SHA。任何 A2 实施前必须重新读取 main 和目标文件，不能沿用旧 Blob SHA 假定源码未变化。

## 2. 第一切片建议依赖关系

按以下顺序实现，避免先创建 Scheduler 再补隔离：

1. 配置模型与校验：默认 disabled；仅启动期绑定；所有 Duration/批次边界拒绝零值、负值和溢出。
2. 应用身份判定：只允许 application name 精确匹配 onevue-auth。
3. 条件配置装配：应用身份和显式开关同时满足；system 即使显式 enabled=true 仍不得装配。
4. 必需端口检查：enabled=true 时无投影端口应启动失败；禁止生产 Noop。
5. 生命周期状态机：STOPPED → RUNNING → STOPPING → TERMINATED；状态转换单向且可观测。
6. 单实例防重入：上一轮处理未结束时下一轮不得启动；不得把本地锁误作跨实例互斥。
7. Scheduler 接线：只有以上门禁通过才注册轮询任务。
8. 关闭协议：先取消未来轮询，再阻止新 claim，等待 in-flight 有界完成；超时不 ack、不标记 DELIVERED。
9. 结构化观测：只记录 worker 实例标识、批次数量、耗时、状态计数和错误类别；不记录 token、JWT、用户敏感属性。

## 3. 处理单个事件的安全协议（未来 A2/A3 联调）

在 A3 投影尚未实现时，Worker 不得处理事件。A3 实现后单事件协议必须满足：

1. 通过 Repository claim 获得已提交的租约和 claim_token。
2. 在任何投影之前校验事件结构、user_id、auth_version 和必要字段；异常进入可重试失败路径，不得成功 ack。
3. 从 PostgreSQL 主库读取该用户当前权威 auth_version，不能只信任事件快照。
4. Redis 仅执行单调 CAS：候选版本小于 Redis 当前版本时保持 Redis 当前值；候选版本大于当前值时原子提升；不得使用无条件 SET 覆盖较新版本。
5. Redis 成功后，再用原 event_id、worker_id、claim_token 调用 markDelivered。
6. ack 返回 false 表示租约已失效或被重新认领；不得重试 ack 伪造成功。
7. Redis 超时/不可用时按失败策略 markRetry；若 markRetry 因租约失效返回 false，交由租约回收。
8. Worker 崩溃在 Redis CAS 后、DB ack 前，重复投影必须幂等；CAS 的单调性保证旧事件不会降低版本。
9. Redis 已提升但 PostgreSQL 主库暂时不可读时，不得退回事件旧版本写 Redis。
10. 任何路径都不得把 tenant_id 用作 auth_version 的分片/作用域；版本仍为 user-global。

## 4. 故障注入与证据要求

| 编号 | 故障点 | 预期行为 | 证据 |
|---|---|---|---|
| A2-F01 | Worker 启动身份错误 | 不装配、不调度 | Spring Context bean 与 Scheduler 断言 |
| A2-F02 | 开关缺省/false | 无 claim/无 Redis | Mock 调用计数为零 |
| A2-F03 | 投影端口缺失 | enabled=true 启动失败 | 启动异常根因与上下文报告 |
| A2-F04 | Nacos refresh 改开关 | 当前进程不动态启停 | refresh 前后 Bean/调度状态相同 |
| A2-F05 | claim 查询失败 | 本轮失败并记录脱敏错误 | Reactor StepVerifier / 日志断言 |
| A2-F06 | 处理超出租约 | 旧 token renew/ack 失败 | PostgreSQL 两实例 IT |
| A2-F07 | Worker 关闭时 in-flight | 停止新 claim；有界等待；不错误 ack | 生命周期并发测试 |
| A2-F08 | 调度触发重叠 | 同实例不重叠 | 并发触发器测试 |
| A2-F09 | Redis CAS 失败 | 不 DELIVERED，按租约有效性重试 | A3 Redis 故障注入 |
| A2-F10 | Redis CAS 后进程崩溃 | 重投影幂等且版本不回退 | Redis + PostgreSQL 故障恢复测试 |
| A2-F11 | Redis 当前值高于事件快照 | Redis 不降级 | CAS 单调性测试 |
| A2-F12 | PostgreSQL 主库不可读 | 不使用事件快照覆盖 Redis | 故障注入和审计日志 |
| A2-F13 | 旧 token ack | 影响行数为 0/返回 false | A1 fencing 测试复用 |
| A2-F14 | 敏感字段输出 | 日志中无 token/JWT/凭据 | 日志捕获断言 |

A2-G 只执行启动隔离和生命周期相关用例；A2-PG 执行真实双实例数据库用例；A3 才执行 Redis CAS 故障矩阵。不得把不同阶段测试报告合并成一个虚假的总通过率。

## 5. 证据报告格式

每次 PR 验收报告必须逐项记录：
- 完整 40 位 head SHA、base SHA、branch、PR；
- Workflow run ID、job ID、job conclusion；
- 实际执行命令、exit code；
- 每个测试 XML 的 tests/failures/errors/skipped；
- 失败用例、异常首因和日志定位；
- Artifact 上传状态与测试结果分开记录；
- 本地 runner / PostgreSQL / Redis 未执行时明确 NOT_RUN；
- 仅单步骤成功不得写成 Job 或 Workflow PASS。

## 6. 当前结论

- A1 已完成；A1 测试报告见主文档。
- A2 第一切片尚未开始生产代码实现。
- A3 Redis CAS 尚未实现。
- 授权写入口 auth_version + Outbox 原子提交尚未实现。
- Gateway Redis 旧版本命中窗口和撤权 SLA 尚未闭环。
- 本补充材料不改变任何运行时行为，也不构成启用 Worker 的授权。
