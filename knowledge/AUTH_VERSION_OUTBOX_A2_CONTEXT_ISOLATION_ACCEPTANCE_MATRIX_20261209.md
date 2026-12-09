# V290 A2-G Spring Context 启动隔离与无副作用验收矩阵（2026-12-09）

> 文档性质：实现前评审补充稿。只定义上下文测试边界、可观察断言和安全测试夹具；不修改 Backend 产品代码，不授权启动 Worker、认领 Outbox、写 Redis、修改授权写入口或 Gateway。

## 1. 基线与范围

- Backend 当前已知 main 基线：`5df7b836c9793bc510819073324b4388827a7a10`（A1 PR #1572 合并提交）。
- A1 已提供 R2DBC Outbox Repository 和 PostgreSQL 租约/并发测试；A1 不含 Worker 调度、Redis 投影或生产授权写入口闭环。
- PR #28（Code History）当前为 Draft；正式 Review COMMENT ID：`6248054567`。本文件补充 A2-G 测试设计，不构成批准。
- 本地 Maven、Spring Context、PostgreSQL、Redis：NOT_RUN。

本稿只覆盖 A2-G（启动隔离、生命周期与无副作用）。不把 A2-G 结果等同 A2-PG 或 A3。

## 2. 先澄清的安全语义

### 2.1 “启用 Worker Bean”不等于“允许认领事件”

A2-G 可以验证条件装配和生命周期状态机，但测试上下文不得因启动 Scheduler 而自动调用生产 Repository。第一切片的调度入口必须经过明确的执行许可门禁；当前切片默认禁止 claim。若实现选择在 enabled=true 时启动轮询，则该实现超出本稿 A2-G 范围，必须另行评审。

### 2.2 投影端口缺失必须失败关闭

当应用身份为 `onevue-auth` 且显式开关为 true 时，必须要求真实的投影端口契约存在；缺失时 ApplicationContext 启动失败。禁止生产 Noop、恒成功 Stub 或“先 ack 后补投影”。

A2-G 测试可以使用仅位于 test source set 的显式测试适配器验证装配，但适配器必须：
- 具备明显的测试类型/包名，不进入生产组件扫描；
- 对任何投影调用立即失败，而不是返回成功；
- 配合 claim 执行许可默认关闭，确保测试上下文不会调用 Repository；
- 在测试断言中验证投影调用数和 claim 调用数均为零。

如果测试无法同时满足这些条件，应只测试“缺依赖启动失败”，不得为了让上下文启动而引入生产 Noop。

### 2.3 Nacos refresh 的边界

Worker 启用条件是启动期条件，不接受运行时 refresh 动态启停。测试应通过实际 Environment/Context refresh 事件证明：
- refresh 修改开关属性不会创建或销毁条件 Bean；
- 不会新建 Scheduler、不改变当前执行许可；
- 生效配置变更必须滚动重启 auth 实例。
不得仅以 `@RefreshScope` 或属性对象值未变化作为完整证据；需观察 Bean、Scheduler 和调用计数。

## 3. 测试层次与工具选择

| 层次 | 推荐机制 | 能证明什么 | 不能证明什么 |
|---|---|---|---|
| 条件单元测试 | `ApplicationContextRunner` | 属性组合与条件装配 | 完整 Boot 自动配置、Nacos refresh、真实关闭行为 |
| Spring Boot Context | `SpringApplication` / `@SpringBootTest` 的隔离配置 | 组件扫描、配置绑定、Bean 图、启动失败 | PostgreSQL 多实例竞争 |
| 生命周期并发测试 | 受控 Scheduler、可控 Publisher、Latch/StepVerifier | 重入、停止新任务、有界等待 | 真实数据库租约 fencing |
| PostgreSQL IT | 两个独立 Repository/Worker 实例与真实 PG | SKIP LOCKED、lease、claim_token fencing | Redis CAS 与 Gateway SLA |
| A3 Redis IT | 真实 Redis + 故障注入 | 单调 CAS、崩溃恢复 | DB 写入口原子提交 |

禁止用单纯的条件表达式单测替代真实 Spring Context 启动矩阵。

## 4. 启动矩阵（必须逐项执行）

| ID | application.name | enabled | 投影端口 | 预期结果 | 强制断言 |
|---|---|---:|---|---|---|
| CTX-01 | onevue-system | false/缺省 | 无 | 正常启动，无 Worker | Worker Bean=0；Scheduler task=0；claim=0 |
| CTX-02 | onevue-system | true | 有/无 | 正常启动但拒绝装配 | Worker Bean=0；Scheduler task=0；claim=0 |
| CTX-03 | onevue-auth | 缺省 | 无 | 正常启动，保持关闭 | Worker Bean=0；Scheduler task=0；claim=0 |
| CTX-04 | onevue-auth | false | 无 | 正常启动，保持关闭 | Worker Bean=0；Scheduler task=0；claim=0 |
| CTX-05 | onevue-auth | true | 无 | 启动失败 | 根因明确为必需投影端口缺失；claim=0 |
| CTX-06 | onevue-auth | true | 测试专用失败适配器 | 仅允许测试验证装配边界 | 无自动 claim；投影调用=0 |
| CTX-07 | 缺失/空/其他值 | true | 任意 | 拒绝 Worker 装配 | Worker Bean=0；Scheduler task=0；claim=0 |
| CTX-08 | onevue-auth | true | 多个候选端口 | 启动失败或按唯一 Bean 规则确定 | 不允许含糊选择/静默回退 |

CTX-02 是关键负向用例：即使 system 的共享配置意外设置 enabled=true，也不能加载 Auth Worker。

## 5. Nacos refresh 与属性变更矩阵

每项均在同一个已启动 ApplicationContext 内执行，不得通过重建上下文伪造“动态不生效”：

1. auth 启动时 enabled=false，发布 refresh 将值改为 true：Bean 仍不存在，Scheduler task=0，claim=0。
2. auth 启动时 enabled=true（仅测试隔离上下文），refresh 改为 false：当前条件 Bean 不因 refresh 自动销毁；执行许可不得因此变为可变/不确定状态。
3. system 启动时 enabled=false，refresh 改为 true：Worker Bean 仍不存在，Scheduler task=0，claim=0。
4. refresh 连续重复触发：不得重复注册 Scheduler、不得重复启动生命周期。
5. 验证开关配置来源不在共享 Nacos common namespace/group；测试配置必须显式区分 auth 专属配置和 common 配置。

对第2项，若启动期启用的上下文因投影端口或执行许可限制无法安全启动，则应以隔离的测试端口启动，并断言刷新前后 Bean/调度状态不变；绝不允许调用真实 Repository 或 Redis。

## 6. 生命周期与调度确定性测试

### 6.1 状态机

只允许单向状态转换：

`STOPPED → RUNNING → STOPPING → TERMINATED`

禁止 STOPPING 回到 RUNNING；重复 close 幂等；启动失败不能留下已注册的 Scheduler。

### 6.2 调度重入

- 使用可控 Publisher 阻塞第一轮完成信号；
- 人工触发第二轮；
- 断言第二轮不进入 claim/业务处理；
- 第一轮结束后才能接受下一轮触发；
- 并发触发不少于 20 次，断言同实例最大 in-flight=1。
- 本地互斥仅保护单实例，不得声称替代 PostgreSQL 跨实例 SKIP LOCKED。

### 6.3 关闭竞态

- 关闭先取消未来调度，再禁止新 claim；
- 关闭开始后注入新的调度 tick，claim 调用数不得增加；
- in-flight 在 shutdownTimeout 内结束时正常收敛；
- in-flight 超时则 close 有界返回，不得 markDelivered，不得释放其他 Worker 的租约；
- 重复 close 不重复执行终止副作用；
- 关闭过程不得在 Reactor event loop 上执行阻塞等待。

### 6.4 取消与错误传播

- claim Publisher 被取消时不得伪造成功结果；
- Repository 错误只记录脱敏错误类别，不吞异常后继续 ack；
- 投影错误不能走 DELIVERED 路径；
- 未实现 A3 投影时，任何事件处理入口必须保持不可达。

## 7. 参数关系校验（不预设 SLA）

启动参数至少包含 pollInterval、leaseDuration、renewInterval、shutdownTimeout、batchSize、maxAttempts。校验规则：

- 所有 Duration 必须为正值，拒绝零、负值、溢出及无法安全转换的精度；
- batchSize 必须在 Repository 上限内（1..500）；
- renewInterval 必须严格小于 leaseDuration；
- pollInterval 不得为零；禁止高频忙轮询；
- shutdownTimeout 必须有界；
- 最大批次处理时长、续租频率、租约时长之间必须形成可解释预算；
- 未经压测和故障注入，不给出吞吐承诺或撤权 SLA 数字。

配置验证只证明输入约束，不证明运行时 SLA。

## 8. 日志与指标断言

允许字段：worker_instance_id（随机/非敏感）、状态、批次数量、耗时、错误类别、租约操作结果计数。

禁止字段：claim_token、JWT、访问令牌、密码、数据库连接串、完整用户属性、原始 SQL bind 参数。

测试要求：
- 捕获启动、调度、失败、关闭全路径日志；
- 使用敏感值哨兵字符串进行泄漏扫描；
- 指标标签不得使用 user_id、event_id、claim_token 等高基数或敏感标识；
- 错误日志不得序列化整个事件对象。

## 9. 验收证据模板

每个用例必须保存：
- 完整 40 位 commit SHA、branch、PR、base SHA；
- 测试类/方法、执行命令、exit code；
- JUnit XML 的 tests/failures/errors/skipped；
- Context 启动报告、Bean 列表摘要、Scheduler task 计数；
- Repository claim、Redis、投影端口调用计数；
- refresh 前后同一 Context 的状态快照；
- 关闭并发测试的最大 in-flight、超时与 ack 计数；
- 日志脱敏扫描结果；
- Workflow run/job ID 与结论；
- Artifact 上传状态单独记录；
- 未执行项标记 NOT_RUN，不以 queued/in_progress 记 PASS。

## 10. A2-G 出口条件

只有以下全部满足才可将 A2-G 标记完成：
1. CTX-01 至 CTX-08 全部执行且有 XML 证据；
2. 同一 Context 的 Nacos refresh 矩阵通过；
3. 生命周期状态机、重入、关闭竞态测试通过；
4. claim/Redis/投影调用计数满足矩阵要求；
5. 日志与指标脱敏测试通过；
6. Backend Draft PR 的代码差异仅在批准范围内，未改授权写入口/Gateway/V290 Schema；
7. CI 完整 Workflow 成功；本地未执行的 PG/Redis仍明确 NOT_RUN。

A2-G 完成不代表 A2-PG、A3、D、E 完成。

## 11. 当前状态

- 本文为补充评审稿，尚未获得独立评审批准。
- Backend Worker 生命周期骨架：未开始。
- A2-G 实际测试：NOT_RUN。
- A2-PG：未开始。
- A3 Redis CAS：未开始。
- 授权写入口同事务 auth_version + Outbox：未闭环。
- Gateway Redis 旧版本命中窗口与撤权 SLA：未闭环。
- 本地 Maven / Spring Context / PostgreSQL / Redis：NOT_RUN。

## 12. 第二轮 Review #6248119260 的逐项落实补充

本节将 Review 中的六项意见转成可执行验收约束，避免“文档提到”但实现时遗漏。

### 12.1 Bean 装配、Scheduler 注册、执行许可三者分离

必须区分三个状态，不能用单一 enabled 属性代表全部语义：

- **Bean 装配许可**：仅由启动期应用身份与 Worker enabled 双门禁决定。
- **Scheduler 注册许可**：A2-G 第一切片默认关闭；若尚无独立 Scheduler 需求，优先不注册轮询任务。不得在 Scheduler 构造/启动时触发首次 claim。
- **事件执行许可**：A2-G 默认关闭且独立于 Bean 是否存在。即使 Bean 已装配，claim 入口仍须在任何 Repository 调用前拒绝执行。

A2-G 测试必须分别观察三项：Worker Bean 数量、Scheduler task 数量、Repository claim 调用数。只断言其中一项不构成隔离证明。A2-G 第一切片建议采用“允许验证 Bean 装配，但不接入轮询 Scheduler、不开放事件执行许可”的最小设计。

### 12.2 CTX-06 测试适配器的严格限制

- 适配器只能放在 test source set，使用显式测试配置导入；生产扫描路径不得发现该 Bean。
- 任何投影方法调用必须立即抛出测试专用异常，绝不能返回成功或模拟 Redis 已写入。
- 独立 claim 执行许可必须关闭；Repository claim、Redis、投影调用计数均必须为 0。
- 必须增加生产 classpath/组件扫描检查，证明测试适配器不进入生产制品。
- 若不能可靠隔离，则删除 CTX-06 的“启动成功”路径，只保留 CTX-05 缺依赖启动失败测试。

### 12.3 Nacos refresh 的配置快照与执行语义

对“启动时 enabled=true，refresh 后 enabled=false”的同一 Context 测试，必须同时断言：

1. 启动期条件 Bean 不会被 refresh 自动销毁；
2. refresh 不得改变已冻结的启动期身份判定；
3. 事件执行许可保持独立关闭，不因 refresh 的 true/false 值而打开；
4. Scheduler 不得因 refresh 新建、重复注册或意外销毁；
5. claim、Redis、投影调用计数始终为 0。

因此，“Bean 仍存在”仅证明条件装配未动态重算，不证明 Worker 仍可执行。实际启停变更必须滚动重启实例，并由部署配置审查保证。

### 12.4 shutdown、取消与迟到完成竞态

必须用受控 Publisher/Repository 夹具覆盖以下交错顺序：

- **S1**：shutdown 先发生，随后到达 scheduler tick：不得开始 claim。
- **S2**：claim 已发起但事务尚未提交，shutdown 发生：不得假定取消等于数据库回滚；测试必须观察事务最终提交/回滚结果。
- **S3**：claim 已提交并返回租约，业务处理尚未结束，shutdown 超时：不得 ack/markDelivered；只能让租约自然过期或按仍有效的 claim_token 执行明确安全的释放策略。
- **S4**：shutdown 超时返回后 Publisher 迟到成功：不得继续投影或 ack；必须再次检查生命周期状态和 claim_token 所有权。
- **S5**：ack 请求已发出时 shutdown 开始：以 PostgreSQL fencing 的实际结果为准，不得把未知结果记录为成功。
- **S6**：重复 shutdown 与并发 scheduler tick：终止副作用只能发生一次，claim 计数不再增长。

取消信号只表示上游取消请求，不等同于底层数据库操作已停止。若无法证明事务取消传播，则必须通过租约和 claim_token fencing 确保迟到操作不会错误确认或覆盖新 Worker 的所有权。

### 12.5 启动失败用例的副作用证据

CTX-05、CTX-08 等预期启动失败用例也必须记录：
- Context 启动异常类型及最深层根因；
- Bean 创建到失败点的顺序摘要；
- Repository claim、Redis、投影端口调用计数；
- Scheduler 注册计数；
- 失败后是否残留线程、定时任务或未关闭资源。

预期启动失败不能豁免副作用审计。任何副作用计数非零都判定该用例失败，即使 Context 最终按预期启动失败。

### 12.6 测试与制品边界

A2-G 证据按单项用例分别记录，启动失败测试也必须生成可审查报告。CI Workflow 通过、Artifact 上传成功、测试全部通过是三个独立事实；Artifact 上传失败不得篡改测试结论，Artifact 缺失也不得声称证据已归档。未执行一律 NOT_RUN。

### 12.7 A2-G 第一切片实现建议（仍待批准）

优先选择最小风险切片：
- 增加启动期 Properties 与校验；
- 增加应用身份 + enabled 双门禁的条件配置；
- 不创建轮询 Scheduler，不调用 Repository claim；
- 事件执行许可常量/配置默认关闭，并且不提供运行时打开入口；
- 增加 Context 启动矩阵和生产扫描隔离测试；
- 仅验证生命周期骨架，不接入投影、不处理事件、不 ack。

若评审要求保留 Scheduler Bean，则必须证明它仅注册惰性触发器且无首轮执行，并由独立关闭的执行许可在 Repository 调用前拦截。两种方案不得混合或含糊描述。

**状态更新：** 本节是评审意见落实到文档的增量，不是代码实现或验收结果。PR #29 仍 Draft；A2-G 测试 NOT_RUN；Backend 产品代码无变更；A2-PG、A3、授权写入口事务闭环与 Gateway SLA 均未完成。


## 13. A2-G 第一切片规范性裁决：启动门禁、依赖门禁与零执行边界

本节用于消除第2、5、12节在“enabled=true、投影依赖、无 Scheduler”之间可能产生的实现歧义；若与前文存在解释冲突，以本节为准。

### 13.1 三个独立门禁，不得合并

1. **装配门禁**：仅当 `spring.application.name=onevue-auth` 且启动期 `onevue.auth-version.outbox-worker.enabled=true` 时，才允许装配 A2 Worker 配置/骨架。
2. **依赖门禁**：装配门禁成立时，必须验证必需投影端口契约存在且唯一。缺失或多候选必须启动失败；不能因为当前不执行投影就以生产 Noop 代替。
3. **执行门禁**：A2-G 第一切片固定关闭，不提供 Nacos refresh、Actuator、管理 API 或运行时属性打开路径。Worker Bean 即使存在，也不能调用 claim、投影、ack、retry、dead 或 Redis。

这三者分别回答“是否允许创建 Bean”“依赖是否完整”“是否允许处理事件”，任何一个门禁都不能替代另外两个。

### 13.2 A2-G 第一切片的唯一推荐实现

- 不注册轮询 Scheduler，不创建自动触发器。
- 不启动后台线程，不进行首次 claim。
- 不连接 Redis；不执行任何 Outbox 状态更新。
- enabled 缺省/false：Worker Bean 不存在，且不要求装配 Worker 专属投影端口。
- auth + enabled=true：必须有且只有一个真实生产投影端口契约；无端口/多端口时启动失败。即使依赖齐备，执行门禁仍关闭。
- system + enabled=true：不装配 Worker，且不因共享配置而要求 Worker 专属投影端口。
- CTX-06 只能用 test source set 的失败适配器满足依赖门禁；其任何调用必须抛出异常，并断言 claim/投影/Redis/ack 全部调用为零。测试适配器不得进入生产制品。
- 若当前 Backend 无真实生产投影端口，auth + enabled=true 的生产配置应保持未启用；不允许先加 Noop 使其启动。

### 13.3 修订 Nacos refresh 的精确预期

在同一 Context 内：
- 启动 false 后 refresh true：Bean 不创建、依赖门禁不重新评估、Scheduler=0、claim=0、执行许可仍关闭。
- 启动 true（仅隔离测试 Context 且使用测试失败适配器）后 refresh false：Bean 不销毁；执行许可始终关闭；Scheduler=0；claim/投影/Redis/ack 均为0。
- 连续 refresh 不改变上述不变量；任何需要改变装配或依赖状态的配置变更必须滚动重启。
- refresh 后 Bean 仍存在只表示启动期条件未重算，不能解释为可执行。

### 13.4 对现有测试矩阵的精确补充

- CTX-01..04：保持既有预期；额外断言执行门禁关闭。
- CTX-05：auth + enabled=true + 无投影端口，启动失败；同时断言 Scheduler/claim/Redis/ack 为0、无残留线程/任务。
- CTX-06：auth + enabled=true + test-only failing adapter，Context 可启动；Scheduler=0、执行门禁关闭、claim/投影/Redis/ack=0；主动调用测试适配器须立即失败。
- CTX-08：多候选端口必须失败；同样采集完整启动失败副作用证据。
- 新增 CTX-09：auth + enabled=true + 唯一真实投影端口，Context 可启动但不注册 Scheduler、不调用端口、不 claim、不 ack；此用例只在端口已存在且可安全注入隔离上下文时执行，否则 NOT_APPLICABLE 并记录原因，不可用 Noop 替代。

### 13.5 本节状态

这是对既有 Draft 的规范澄清，不是实现授权。A2-G 代码和测试仍未开始；所有 CTX 用例 NOT_RUN。Backend 产品代码、测试代码、V290、Gateway、Redis 配置均未修改；未连接数据库、Redis 或部署环境。


## 14. Backend main 源码级 A2-G 实现映射与依赖门禁核对（2026-12-09 增量）

### 14.1 当前 Backend 主线与真实代码边界

- Backend main：`5df7b836c9793bc510819073324b4388827a7a10`。
- `AuthApplication.java` Blob：`8f4af3af2f3c21716d7acdb653eb3773cd6e076d`。
  - `@SpringBootApplication(scanBasePackages = {"com.onevue"})`，Auth 应用会扫描整个 `com.onevue`。
  - `application.yml` 中 `spring.application.name=onevue-auth`，但 A2-G 不能仅依赖 YAML 中的默认值；必须使用启动时最终 Environment 值作精确门禁，并验证 system 应用不装配。
- `application.yml` Blob：`0c99e014bc50b362674852271da5df29a530b846`。
  - Nacos config `refresh-enabled: true`；因此执行许可不得由可刷新的配置值控制。A2-G 执行许可固定关闭，且不能有 refresh/Actuator/API 打开路径。
- `AuthConfigGuard.java` Blob：`f378c43fce31c368205fc3adfe664e84e631beef`，现有配置守卫使用启动期校验模式；A2-G 仍需独立配置属性与条件装配，不要把 Worker 逻辑塞入登录配置守卫。
- `AuthVersionOutboxRepository.java` Blob：`25d7722f1787069f4300bb6a8f726ed7ea209f4b`。
  - 当前已有 `claimBatch`、`releaseExpiredLeases`、`renewLease`、`markDelivered`、`markRetry` 等数据库租约 API。
  - Repository 明确不执行 Redis 投影，也不生产 auth_version 事件。
  - 因此 A2-G 第一切片不能注入 Repository 后就调用 claim；它必须保持“无调度器、无 claim、无 Redis、无 ack”的零执行边界。
- `ClaimedAuthVersionEvent.java` Blob：`6a074be48a2e088f9f4fcfb3f3ccf624d86e91ac`，携带 user_id、auth_version、tenant_id、event_type、aggregate_key、worker_id、claim_token、claimed_until；这些字段不构成 Redis 投影成功证据。
- `onevue-auth/pom.xml` Blob：`149b17cd5c6bfbe5ce1a8d63082bbd9366dfbd0e`，当前已有 Spring Boot starter test、Reactor Test、R2DBC相关模块传递能力；不应新增第二套 JDBC连接池。
- 当前 Auth 测试树只检索到 `MfaPolicyEngineContextTest` 与 A1 `AuthVersionOutboxRepositoryPostgresIT` 等相关文件；没有发现 A2 Worker Context 专项测试类。此结论限定于本轮 main Git Tree，不代表运行测试已执行。

### 14.2 建议的最小实现文件清单（仅提案，未修改 Backend）

生产源码（待批准后新增）：
1. `onevue-auth/src/main/java/com/onevue/auth/outbox/config/AuthVersionOutboxWorkerProperties.java`
   - 只绑定启动期 `onevue.auth-version.outbox-worker.enabled` 与非敏感参数。
   - 不提供动态刷新执行许可；不得包含运行时enable setter/管理端操作。
2. `onevue-auth/src/main/java/com/onevue/auth/outbox/config/AuthVersionOutboxWorkerConfiguration.java`
   - 用启动期 Environment / 条件属性精确限定 `spring.application.name=onevue-auth` 且 enabled=true。
   - 依赖唯一真实投影端口；0 个或多个候选均启动失败。
   - 不提供 Noop/空实现，不创建 Scheduler/线程，不执行任何副作用。
3. `onevue-auth/src/main/java/com/onevue/auth/outbox/projection/AuthVersionProjectionPort.java`
   - 只定义未来 A3 Redis 投影边界；A2-G 不调用它。
   - 该端口不能被误用为“已投影”或“可 ack”的标记。

测试源码（待批准后新增）：
1. `onevue-auth/src/test/java/com/onevue/auth/outbox/config/AuthVersionOutboxWorkerConfigurationContextTest.java`
2. `onevue-auth/src/test/java/com/onevue/auth/outbox/config/AuthVersionOutboxWorkerDependencyGateContextTest.java`
3. `onevue-auth/src/test/java/com/onevue/auth/outbox/config/AuthVersionOutboxWorkerZeroExecutionContextTest.java`

测试必须证明：
- 非 Auth 应用 + enabled=true：Worker Bean 不装配，不要求 Worker 专属投影端口。
- Auth + enabled=false：Worker Bean 不装配，不要求 Worker 专属投影端口。
- Auth + enabled=true + 缺失/多投影端口：Context 启动失败，错误根因可定位。
- Auth + enabled=true + 唯一真实投影端口：Context 可启动，但 Scheduler/线程/claim/Redis/投影/ack调用数全部为0。
- Nacos refresh 不改变启动期门禁快照，不引入动态启动/停止或执行许可。
- 测试中不能把生产 Noop 当作“唯一真实投影端口”；如使用失败适配器，必须仅位于 test source set 且调用即失败。

### 14.3 A2-G 与 A2-PG/A3 的严格切分

- A2-G：仅配置属性、装配门禁、依赖唯一性门禁、Context 测试；保持零执行。
- A2-PG：真实 PostgreSQL 双连接、事务、租约、claim/ack/retry/dead-letter 的并发与故障验收；不属于 A2-G。
- A3：Redis 单调 CAS、DB权威版本与Redis投影恢复/并发排序；必须另行设计和验收。
- A2-G 的 Worker Bean 存在不表示 Worker 已运行；Repository 可注入不表示可以 claim；投影端口存在不表示 Redis 已投影；任何一项都不能授权 ack。

### 14.4 本轮证据状态

- 上述文件 SHA 均由 Backend main `5df7b836c9793bc510819073324b4388827a7a10` 读取。
- 本节为实现映射与测试提案，不是 Backend 代码变更。
- CTX 测试、A2-PG、A3 均 NOT_RUN / NOT_IMPLEMENTED。
- 未连接 PostgreSQL/Redis；未运行 Maven、本地 Runner 或 Browser E2E。
- 未修改 Backend 产品/测试代码、V290、Gateway、Nacos 配置；未部署、未合并。


## 15. A2-G Context 测试逐方法实施规格（2026-12-09 增量）

本节把第13/14节从测试类清单细化为可直接实施的测试方法、夹具和失败判据。仍为评审规格；没有新增 Backend 测试源码，也没有把 NOT_RUN 改为通过。

### 15.1 源码映射与测试入口

Backend 固定基线：`5df7b836c9793bc510819073324b4388827a7a10`。

| 源码 | Blob SHA | 本测试要保护的行为 |
|---|---|---|
| `AuthApplication.java` | `8f4af3af2f3c21716d7acdb653eb3773cd6e076d` | 全局扫描 `com.onevue`，不能让 system 应用误装配 Auth Worker |
| `AuthConfigGuard.java` | `f378c43fce31c368205fc3adfe664e84e631beef` | 现有启动期配置校验；Worker 门禁不能只依赖通用可刷新配置 |
| `application.yml` | `0c99e014bc50b362674852271da5df29a530b846` | Nacos refresh 开启；执行许可必须与刷新属性隔离 |
| `AuthVersionOutboxRepository.java` | `25d7722f1787069f4300bb6a8f726ed7ea209f4b` | 已存在 claim/lease/ack/retry API；Context启动本身不得触发它们 |
| `AuthVersionOutboxRepositoryPostgresIT.java` | `0b2e24f8700c4aa93d4b7f39230c508ca67625fa` | A1 PG IT 只作为Repository行为已有证据，不替代A2 Context测试 |

### 15.2 测试夹具的唯一设计

使用一个测试专用 `WorkerContextProbe`，由测试配置显式注册并提供 AtomicInteger 计数：
- `workerBeanCreated`
- `schedulerRegistered`
- `claimInvoked`
- `projectionInvoked`
- `redisCommandInvoked`
- `ackInvoked`
- `backgroundThreadStarted`

计数器只用于观察，不得实现生产端口的成功语义。测试投影端口若必须存在，只允许一个 `FailFastTestProjectionPort`，任何方法立即抛出 `AssertionError` 并递增 `projectionInvoked`；它不能返回 Mono.empty()/true 或“成功”对象。Repository 使用 Mockito/手写测试代理时，所有 claim/ack方法必须配置为递增后抛出断言异常，而非返回空集合以掩盖调用。

Context 关闭后额外检查线程与调度任务归零。若测试框架无法捕获某个计数，必须标记该断言 NOT_VERIFIED，不得以“未看到日志”代替零调用证据。

### 15.3 逐方法测试清单

| 测试类 | 测试方法建议 | 环境 | 关键断言 |
|---|---|---|---|
| `AuthVersionOutboxWorkerConfigurationContextTest` | `systemApplicationWithEnabledTrueDoesNotLoadWorker` | 真实 Spring Boot Context，application.name=onevue-system | Worker Bean=0；无端口也能启动；Scheduler/claim/线程=0 |
| 同上 | `authApplicationWithEnabledMissingDoesNotLoadWorker` | 同一 Context 类型 | Worker Bean=0；无端口能启动；无副作用 |
| 同上 | `authApplicationWithEnabledFalseDoesNotLoadWorker` | 同上 | Worker Bean=0；无端口能启动；无副作用 |
| 同上 | `unknownApplicationNameNeverLoadsWorker` | application.name缺失/未知 | Worker Bean=0；不允许宽泛匹配 |
| `AuthVersionOutboxWorkerDependencyGateContextTest` | `authEnabledWithoutProjectionPortFailsStartup` | Auth + enabled=true | 根因是唯一必需端口缺失；claim/Redis/ack=0 |
| 同上 | `authEnabledWithMultipleProjectionPortsFailsStartup` | 两个候选端口 | Context失败且明确报告歧义；不使用 `@Primary` 静默选一个 |
| 同上 | `authEnabledWithOneFailFastTestPortStartsWithoutCallingIt` | 仅test source set端口 | Context启动成功；投影/claim/Redis/ack=0；端口调用即失败 |
| `AuthVersionOutboxWorkerZeroExecutionContextTest` | `startupNeverSchedulesOrClaimsOutbox` | Auth + enabled=true + 唯一测试端口 | Scheduler=0；后台线程=0；claim=0；Redis=0；投影=0；ack=0 |
| 同上 | `refreshFalseToTrueDoesNotCreateWorkerInSameContext` | 启动false，发出真实EnvironmentChange/Refresh事件 | 同一Context Bean仍为0；无Scheduler/claim/副作用 |
| 同上 | `refreshTrueToFalseDoesNotEnableOrDisableExecutionGate` | 隔离Context启动true | Bean生命周期不被refresh重算；执行许可始终关闭；无副作用 |
| 同上 | `repeatedRefreshDoesNotRegisterLifecycleHooks` | 同一Context连续refresh至少20次 | 不创建任务/线程；无重复监听器；claim=0 |
| 同上 | `contextCloseIsIdempotentAndLeavesNoWorkerResources` | 同一Context重复close | 终止副作用最多一次；无存活Worker线程/调度任务 |

### 15.4 断言矩阵与失败条件

所有启动成功和启动失败场景都必须在 finally 中采集同一份 Probe：
- `claimInvoked == 0`
- `projectionInvoked == 0`
- `redisCommandInvoked == 0`
- `ackInvoked == 0`
- `backgroundThreadStarted == 0)
- `schedulerRegistered == 0`

对未装配场景，额外要求 `workerBeanCreated == 0`。对 Auth+enabled=true+唯一测试端口场景，Worker配置Bean可按实现定义存在，但不得据此放宽其他任何零执行断言。

启动失败测试必须先断言失败原因，再断言所有副作用为零；不能仅断言 `assertThat(context).hasFailed()`。若失败发生在 Bean 创建后，还要检查已创建资源均被销毁。

任何计数器缺失、异步副作用尚未收敛、测试超时、refresh事件未真正触发，均不得判PASS。

### 15.5 Spring 测试框架分工

- `ApplicationContextRunner`：仅用于属性组合和条件装配快速矩阵，不单独作为 A2-G 验收证据。
- `SpringApplication` / 真实 Auth Boot Context：用于组件扫描、Nacos相关监听器、Bean依赖图、启动失败和关闭资源证明。
- Nacos refresh：优先用项目真实 refresh 事件链；若无法在本地可控启动Nacos，则先将“真实Nacos联调”标记 NOT_RUN，不能以手工修改Map或重建Context替代。
- A1 `AuthVersionOutboxRepositoryPostgresIT`：仅证明既有Repository/租约PG能力；A2-G不得把它计入Context用例数。
- A2-G不需要Redis/PostgreSQL连接。若Context启动时意外连接数据库/Redis，应视为配置隔离失败，而不是把外部服务补齐后继续。

### 15.6 推荐执行顺序

1. 先执行4个不装配场景，验证 Auth/System/unknown 三种身份边界。
2. 再执行缺失/多端口启动失败，验证依赖门禁和启动失败零副作用。
3. 再执行唯一失败适配器场景，证明可启动但不可调用。
4. 最后执行真实Boot Context、refresh、重复refresh和close资源清理。
5. 每个测试方法单独记录 XML、exit code、Bean摘要、Probe计数和日志路径。
6. 所有Context方法通过后，才允许独立评审是否开启A2-G产品代码实现；不自动授权A2-PG/A3或Worker执行。

**本节状态：** 测试方法规格新增；Backend测试源码未创建；Maven/Context/Nacos/PG/Redis/Browser均NOT_RUN；PR #29保持Draft，不构成实施批准。


## 16. A2-G 验收执行证据契约与准入判定（2026-12-09）

本节把第13至15节的装配/依赖/执行三重门禁转为逐测试方法的证据收集与准入规则。它只定义验收方法，不代表Backend测试源码已创建或测试已执行。固定Backend基线：`5df7b836c9793bc510819073324b4388827a7a10`。

### 16.1 每个测试方法必须形成独立证据记录

每个Context测试方法分别记录，不允许只提供整套Maven汇总：

| 字段 | 强制内容 |
|---|---|
| source | 测试类、方法全限定名、测试源码40位SHA |
| baseline | Backend branch + 完整40位HEAD SHA |
| environment | JDK/Maven版本、操作系统、应用名、profile |
| invocation | 完整可复制命令、执行目录、开始/结束时间 |
| result | 进程exit code、测试数、失败数、错误数、跳过数 |
| context | 启动成功/失败、根因异常链、Bean清单摘要 |
| isolation | datasource/Redis/Nacos客户端是否创建及连接次数 |
| probe | workerBean、scheduler、thread、claim、projection、Redis、ack计数 |
| artifacts | Surefire XML绝对路径、控制台日志路径、必要配置脱敏摘要 |
| classification | PASS / FAIL / NOT_RUN / NOT_VERIFIED / NOT_APPLICABLE |

缺少完整SHA、命令、exit code、测试数或日志路径时，不得判PASS。Maven启动失败但未执行测试时记NOT_RUN，并记录失败发生在依赖解析、编译、Context启动还是测试断言阶段。

### 16.2 测试分层与不得互相替代的证据

- 属性/条件快速测试：可用ApplicationContextRunner，但只证明局部条件逻辑。
- 完整Boot Context：证明组件扫描、自动配置、Bean依赖和关闭生命周期。
- Nacos refresh：必须走真实项目refresh事件链；手工改Environment、重建Context或仅发一个未经验证的自定义事件不能替代。
- 外部依赖零连接：除Probe外还要检查连接工厂/客户端构造和连接日志；若启动时意外创建或连接PG/Redis/Nacos，按隔离失败处理。
- A1 PostgreSQL IT：只证明A1 Repository行为，不能计入A2-G Context测试数或通过率。

### 16.3 A2-G Go / No-Go 门槛

**GO 必须同时满足：**

1. Auth/System/unknown 应用身份矩阵符合预期，错误应用名不装配Worker。
2. enabled缺省/false时Worker Bean为0，不要求Worker专属端口。
3. Auth + enabled=true时，缺失/多候选真实端口均启动失败，根因明确且无资源泄漏。
4. 唯一测试失败适配器可使Context启动，但任何主动调用都抛出明确异常。
5. 所有成功/失败场景的Scheduler、后台线程、claim、projection、Redis命令、ack均为0。
6. false→true、true→false refresh、重复refresh和重复close均满足第15节不变量。
7. 完整Boot Context与真实refresh证据独立提供；无法执行的Nacos联调保持NOT_RUN，不以快速测试替代。
8. 所有方法有独立XML、exit code、日志和完整SHA。

任一项失败即NO-GO；缺少证据为NOT_VERIFIED/NOT_RUN，不得以“未观察到问题”判通过。GO仅代表A2-G隔离验收达到评审条件，不自动批准A2-PG、A3 Redis CAS、Worker执行门禁开启、部署或生产启用。

### 16.4 失败归因分类

- **BUILD_BLOCKED**：依赖解析/编译失败，测试未执行。
- **CONTEXT_WIRING_FAILED**：应用身份、条件装配或唯一依赖门禁失败。
- **SIDE_EFFECT_LEAK**：意外Scheduler、线程、claim、Redis、projection、ack或外部连接。
- **REFRESH_INVARIANT_FAILED**：动态刷新改变装配/执行许可或重复注册生命周期钩子。
- **RESOURCE_LEAK**：启动失败/关闭后线程、连接或任务残留。
- **EVIDENCE_INCOMPLETE**：执行可能发生，但证据字段不完整。

每个失败必须归入上述类别之一，可附加多个标签；不得用一个笼统的Context FAILED掩盖失败层次。

### 16.5 当前执行状态

- A2-G证据契约与Go/No-Go门槛：文档规格已补充。
- Backend测试源码创建：NOT_CREATED。
- Maven/Boot Context/Nacos refresh：NOT_RUN。
- PG/Redis/Browser/本地Self-hosted Runner：NOT_RUN。
- 未修改Backend产品代码、测试代码或运行配置；PR #29继续Draft。
