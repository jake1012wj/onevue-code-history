# Provider 迁移 Lease Fencing 与页级检查点历史

日期：2026-12-04

## 所属变更

- 仓库：`jake1012wj/onevue-webflux`
- PR：#1337（OPEN / DRAFT / 未合并）
- 分支：`feat/provider-migration-lease-fencing-20261204`
- 当前 HEAD：`86caa356a7cad3e9719c2677f136769451ccca63`
- 基线 main：`d1d23cdae1646ec793a1c191831e8303ba35fe5a`
- 差异：16 commits ahead / 0 behind（以 2026-12-04 最新 compare 回读为准）

## 功能契约

### 租约获取
- 只允许 status=STARTED 且没有租约或租约已过期的批次获取。
- 获取租约时在单条 UPDATE 中递增 lease_epoch 与 attempt_count。
- 同一有效租约只能由当前 owner 持有。

### 租约续期
- 必须同时匹配 batch_id、lease_owner、lease_epoch。
- 已过期租约不得续期。
- 续期与 HEARTBEAT 追加审计在同一目标事务。

### 页级提交
- 调用方传入当前页所有业务写入 Mono。
- 页写入、检查点 CAS 和 PAGE_COMMITTED 审计在同一目标事务。
- CAS 检查 owner、epoch、租约有效期和上一检查点三元组。
- 旧 epoch、重复页或乱序页更新 0 行时抛出 StaleLeaseException，事务回滚。
- 只允许 1 到 1000 条记录的有界页。

#### 批次终态
- `complete` 要求结果分类计数之和与 `scanned_count`、`processed_count` 同时一致，并通过 owner + epoch + 未过期租约条件 CAS 更新终态。
- `fail` 同样执行 owner + epoch + 未过期租约 Fencing，记录异常类型和时间；批次级失败不增加源记录 `failed_count`，避免将执行器故障误算成失败数据行。
- 完成或失败状态更新、租约释放、终态审计追加处于同一目标事务。

## 数据库结构
- Flyway V6 为批次和尝试审计增加非负 lease_epoch。
- 尝试审计允许 PAGE_COMMITTED 事件，并保留追加式不可变触发器。

## 文件清单

- `onevue-ai-config/src/main/resources/db/ai-config-migration/V6__add_provider_migration_lease_fencing.sql`
- `onevue-ai-config/src/main/java/com/onevue/ai/config/migration/ProviderMigrationLeaseStore.java`
- `onevue-ai-config/src/test/java/com/onevue/ai/config/migration/ProviderMigrationLeaseStoreBoundaryTest.java`
- `onevue-ai-config/src/test/java/com/onevue/ai/config/migration/ProviderMigrationPostgresIT.java`
- `doc/acceptance/AI_CONFIG_PROVIDER_MIGRATION_LEASE_FENCING_20261204.md`

## 验收证据

- 静态源码回读：PASS。
- Git compare：变更仅限 AI Configuration migration 仓储、V6、测试和验收文档。
- Maven 编译 / 单元测试：NOT_RUN。
- PostgreSQL Flyway V1–V6 / 租约竞争 / 旧 epoch 回滚：NOT_RUN。
- exact-head Workflow：最新文档提交 `cb6c6a56e556a1979cebb8aaf5b9af2d49978c0a` 暂无 Run。
- 迁移开关保持关闭。

## 未完成项

- LeaseStore 尚未接入 ProviderMigrationExecutor.migrate()。
- 生产入口仍使用全量 collectList()。
- 尚未编排真实 Provider、ID Mapping、Conflict 分页写入。
- 尚未实现恢复调度、完整快照 checksum 校验和批次终态事务。


## 2026-12-04 最新复核与后续实现边界

- PR #1337 当前精确 HEAD：`a439718d06ddb9ef9e27e7b21445392ef84869a9`；OPEN / DRAFT / 未合并。
- Workflow Run `47343026033` 的 Jobs API 返回空数组，仍为 PENDING；Maven、单元测试、PostgreSQL V1–V6、Flyway 实际执行均 NOT_RUN。
- 静态回读 `main` 的 `ProviderMigrationExecutor.migrate()`，确认生产入口仍对源记录全量 `.collectList()`，然后调用 `migrateSnapshot()`；现有 `readSourcePage()` 仅是有界读取方法，尚未进入生产迁移链路。
- PR 新增的 `ProviderMigrationLeaseStore` 未被生产执行器调用。当前代码不能被描述为生产已具备 Lease Fencing、页级原子迁移或断点恢复。
- 下一阶段实现应以生产调用链为主线，将固定源快照、Keyset 分页、目标 Provider/Mapping/Conflict 同事务写入、Lease Epoch/Checkpoint CAS、计数闭合及批次终态连接起来；补充进程中断后恢复和重复执行验证。
- 迁移开关继续关闭；所有运行时验收保持 NOT_RUN，直到本地 PostgreSQL 与 Maven 验收提供可追溯结果。


## 记录校准（提交验收文档后）

- 本次验收文档更新形成的新分支 HEAD：`3f098ad8ab28d302380e5d4948f7bdae72f37885`。
- 该精确 HEAD 的 backend-ci Run：`47344248338`（run #8263），当前 status=PENDING，conclusion=null。
- 因此上文提及的 Run `47343026033` 是前一代码 HEAD 的运行记录，不再作为最新 HEAD 的 CI 依据。
- 最新 HEAD 对应 Jobs 尚未确认通过；Maven / PostgreSQL / Flyway 仍 NOT_RUN。


## 生产执行器接入前置审查（2026-12-04）

### 已确认的代码边界

- `ProviderMigrationExecutor.migrate()` 仍执行全量源表查询、`.collectList()` 和 `migrateSnapshot()`。
- `readSourcePage()` 仅提供 Keyset SQL 与单页读取，不管理源端事务快照生命周期。
- `ProviderMigrationLeaseStore` 的 `commitPage()` 接受调用方提供的 `Mono<Void> pageWrites`，并在本类目标事务内执行 pageWrites、检查点 CAS 与审计；调用方仍必须确保 pageWrites 使用同一目标 ConnectionFactory。
- `commitPage()` 尚未由生产执行器调用；`complete()` / `fail()` 同样未接入生产迁移生命周期。

### 接入方案的强制不变量

1. 一个批次绑定唯一的源 Schema、源快照边界和快照摘要；恢复时不得悄悄切换到新的源快照。
2. 源端 Keyset 页读取必须在同一 REPEATABLE_READ 事务快照中完成；不得在每页新事务中读取后声称快照一致。
3. 每页只允许有界数量记录，排序键固定为 `(tenant_id, provider_key, id)`；下一检查点必须来自该页最后一条实际读取记录。
4. Provider、Mapping、Conflict 的写入与 Lease Epoch / 旧检查点 CAS / PAGE_COMMITTED 审计必须在同一目标库事务中。
5. 每页结果计数只能在页事务成功提交后累计；不能先推进内存计数再依赖最终批次更新补偿。
6. 只有所有页提交且分类计数闭合后才能调用 `complete()`；异常路径只允许当前有效 Epoch 调用 `fail()`。
7. 恢复时必须从数据库已提交检查点继续；旧 Epoch 任何写入都必须随 CAS 失败整体回滚。
8. 源快照固定、目标端页提交、恢复重放和中断测试完成前，迁移开关保持关闭。

### 当前状态

- 生产执行器改造：NOT_IMPLEMENTED。
- 源端固定快照分页端到端集成：NOT_IMPLEMENTED。
- 目标端 Provider / Mapping / Conflict 页事务编排：NOT_IMPLEMENTED。
- 恢复调度与中断恢复验收：NOT_IMPLEMENTED。
- Maven / PostgreSQL / Flyway 实际执行：NOT_RUN。


## 2026-12-04 生产执行器接入前复核（追加校准）

### 最新仓库证据

- Backend PR：https://github.com/jake1012wj/onevue-webflux/pull/1337
- PR 状态：OPEN / DRAFT / 未合并。
- 本轮复核 PR HEAD：`8d2bd3e6f54a8e5afdaf3187cf3053ac70fad0ba`。
- 基线 main：`d1d23cdae1646ec793a1c191831e8303ba35fe5a`。
- Compare：19 commits ahead / 0 behind，变更 5 个文件。
- 本轮验收文档提交后，Backend 分支 HEAD 更新为：`417f539dbf19b7fcd38c4a83cc96cf0abc7a687e`。
- Run `47343026033` 的 Jobs API 返回空数组；它不是成功验收证据。新 HEAD 尚无可验证的成功 Workflow。
- Maven / 单元测试 / PostgreSQL V1–V6 / Flyway：NOT_RUN。

### 生产执行器真实状态

再次回读 main 的 `ProviderMigrationExecutor`，确认：

- `migrate()` 仍全量读取源表并调用 `collectList()`。
- `migrateSnapshot()` 接收全量 List，并通过 `concatMap(migrateOne)` 逐条执行，最后再次 `collectList()` 汇总结果。
- `readSourcePage()` 只是 Keyset 单页读取工具，尚无固定源端 REPEATABLE_READ 快照生命周期。
- `migrateOne()` 的 Provider / Mapping / Conflict 写入事务没有与 LeaseStore 的 Epoch、页检查点 CAS、PAGE_COMMITTED 审计合并。
- LeaseStore 的 `acquire`、`heartbeat`、`commitPage`、`complete`、`fail` 均未接入生产迁移生命周期。

因此当前功能交付范围仍然是“租约与页级检查点仓储基础”，不是“生产级断点续传迁移”。生产执行器改造、固定快照分页、页级业务事务编排、恢复调度均为 NOT_IMPLEMENTED。

### 本轮文档更新

- Backend 验收文档已重写校准，提交：`417f539dbf19b7fcd38c4a83cc96cf0abc7a687e`。
- 验收文档明确列出生产入口全量读取、两处 collectList、目标事务与 Lease Fencing 未连接等边界。
- 下一阶段顺序：源端固定快照 → 账本快照元数据 → 页级业务写入组合 → 执行器接入 Lease 生命周期 → checkpoint 恢复 → 本地 Maven/PostgreSQL 验收。
- 迁移开关继续关闭；任何 NOT_RUN / NOT_IMPLEMENTED 项不得标记完成。


## 2026-12-04 最新 HEAD 与验收状态复核（13:xx）

### 精确仓库状态
- Backend PR：#1337，OPEN / DRAFT / 未合并。
- 分支：`feat/provider-migration-lease-fencing-20261204`。
- 本轮从 PR 元数据重新读取的 HEAD：`417f539dbf19b7fcd38c4a83cc96cf0abc7a687e`。
- 基线 main：`d1d23cdae1646ec793a1c191831e8303ba35fe5a`。
- PR 仍为 20 commits、5 个文件；GitHub `mergeable=true` 不代表测试通过或允许合并。

### exact-head CI
- 对上述精确 HEAD 查询到 backend-ci Run：`47345134631`（run #8266）。
- Run 状态：PENDING，conclusion=null。
- Jobs API 返回空数组；没有可确认的成功 Job。
- 因此 CI：PENDING（不得标记 PASS）。
- Maven 编译、单元测试、PostgreSQL V1–V6、Flyway 实际迁移：NOT_RUN。

### 本轮生产代码回读结论
- `ProviderMigrationExecutor.java` 当前 Blob SHA：`a4c48a6ba9acde5df9d47f1f307cd741b36f91bd`。
- `ProviderMigrationLeaseStore.java` 当前 Blob SHA：`9a2bbf1cb321c6c3a2d5006fceb6a91ad97656f2`。
- `migrate()` 仍对源表执行全量读取并调用 `collectList()`。
- `migrateSnapshot()` 仍接收全量 List，逐条 `migrateOne()` 后再次 `collectList()`。
- `readSourcePage()` 仍只是单页 Keyset 查询，没有固定源端 REPEATABLE_READ 快照事务的生命周期管理。
- `migrateOne()` 仍按单条记录开启目标事务；Provider / Mapping / Conflict 写入尚未与 LeaseStore 的 Epoch Fencing、页检查点 CAS 和 PAGE_COMMITTED 审计合并。
- 生产执行器尚未调用 `acquire`、`heartbeat`、`commitPage`、`complete`、`fail`；旧 `completeBatch()` / `failBatch()` 仍在执行路径中。

### 处理决定
- 本轮只完成精确 HEAD、CI 与生产调用链复核；没有修改生产 Java 代码，也没有运行 Maven / PostgreSQL。
- 不以删除单个 `collectList()` 作为分页改造完成，因为第二处全量结果聚合仍会造成内存随总记录数增长。
- 在没有验证跨 ConnectionFactory 的事务上下文传播、源快照会话生命周期和目标事务边界前，不提交猜测性的执行器重构。
- 下一项代码改造必须将页内 Provider / Mapping / Conflict 写入抽成同一目标事务可组合的写入操作，并在同一提交事务内完成 Lease Epoch 校验、checkpoint CAS 与审计；随后再以固定源快照和有界页流接入执行器。
- PR 继续保持 OPEN / DRAFT；迁移开关保持关闭。

## 2026-12-04 页级业务写入组合阶段（Backend PR #1339）

### 变更位置
- Backend PR：[#1339](https://github.com/jake1012wj/onevue-webflux/pull/1339)，OPEN / DRAFT / 未合并。
- 分支：`feat/provider-migration-page-write-composition-20261204`。
- PR 基线：`feat/provider-migration-lease-fencing-20261204`，基线 SHA：`417f539dbf19b7fcd38c4a83cc96cf0abc7a687e`。
- 本次提交 HEAD：`1b9e3fae28ec395518578a2d6fe2b292cae0bd29`。
- 相对基线：5 commits ahead / 0 behind；差异 3 个文件（执行器、边界测试、中文验收文档）。

### 本轮实现
- 将单条业务操作拆分为 `migrateOneWithinTargetTransaction()`，执行 Provider 查询/指纹比较，以及 ID Mapping 或 Conflict 写入；该方法本身不创建事务。
- 保留 `migrateOne()` 旧入口，由其包装目标事务，降低本轮对既有执行路径的行为影响。
- 新增 `writePage()`，限制 1–1000 条记录，使用 `concatMap` 顺序执行页内写入并通过 `PageOutcome` 汇总 imported / conflicts / skipped。
- `writePage()` 不创建事务，明确要求后续作为 `ProviderMigrationLeaseStore.commitPage()` 的 `pageWrites` 使用，从而使页业务写入与 Epoch Fencing、检查点 CAS、PAGE_COMMITTED 审计共享目标事务。
- `PageOutcome` 使用 `Math.addExact` 防止计数溢出；新增分类累计和溢出单测源码。

### 当前限制
- `writePage()` 尚未接入生产 `migrate()`，现有全量 `collectList()` 路径仍在。
- 固定源端 REPEATABLE_READ 快照、Lease acquire/heartbeat/complete/fail 生产生命周期、持久化 checkpoint 恢复尚未实现。
- 目前只验证了源码结构和纯计数边界；页级 PostgreSQL 事务回滚、旧 Epoch 真实业务写入回滚仍未在本 PR 验收。

### 验收状态
- exact-head backend-ci：Run `47346533843`（#8269），状态 QUEUED，conclusion=null。
- Jobs API / Workflow 仍未提供成功结果，CI 不得标记 PASS。
- Maven 编译：NOT_RUN。
- 单元测试：NOT_RUN（仅新增测试源码）。
- PostgreSQL / Flyway / 进程中断恢复：NOT_RUN。
- 生产分页与断点恢复：NOT_IMPLEMENTED。
- 迁移开关保持关闭；PR 保持 Draft，不合并。

### 相关验收文档
- `onevue-webflux/doc/acceptance/AI_CONFIG_PROVIDER_MIGRATION_PAGE_WRITE_COMPOSITION_20261204.md`


## 2026-12-04 合并状态纠正与页结果提交适配阶段

### PR 状态复核
- PR #1337 已于 2026-12-04 合并，合并提交：`da33c55c8b2dad3da22077b09afe6efd17860c63`。此前文档中“OPEN / DRAFT / 未合并”的状态为历史快照，以本节为准。
- PR #1339 仍为 OPEN / DRAFT / 未合并，HEAD：`1b9e3fae28ec395518578a2d6fe2b292cae0bd29`。
- PR #1339 exact-head backend-ci Run `47346533843`（#8269）仍为 QUEUED；PostgreSQL integration tests、Unit tests、Alert adapter security smoke 三个 Job 均 QUEUED，不得标记 PASS。
- PR #1339 本地 Maven / 单元测试 / PostgreSQL / Flyway：NOT_RUN。

### 新增页提交结果适配器（Backend PR #1340）
- PR：https://github.com/jake1012wj/onevue-webflux/pull/1340
- 分支：`feat/provider-migration-page-commit-outcome-20261204`
- 基线：`feat/provider-migration-page-write-composition-20261204`
- HEAD：`121c210f2a98204deb3db6fea3a14d2d36b5e7c9`
- PR：OPEN / DRAFT / 未合并；最新复核 GitHub mergeable=true（仅表示可合并性检查结果，不代表验收通过）。
- 新增 `ProviderMigrationPageCommit`：将 `Mono<T>` 页写入结果适配到 `ProviderMigrationLeaseStore.commitPage(..., Mono<Void>)。
- 使用 `Mono.cache()` 确保页业务写入只执行一次；先等待 `commitPage`（业务写入、Epoch Fencing、检查点 CAS、PAGE_COMMITTED 审计）完整成功，再向上游发出原始页结果。
- 提交失败时，结果不会被发布给批次累计逻辑。
- 新增 `ProviderMigrationPageCommitTest`，覆盖成功提交后返回结果及提交失败不返回结果的测试源码。
- 新增中文验收文档：`doc/acceptance/AI_CONFIG_PROVIDER_MIGRATION_PAGE_COMMIT_OUTCOME_20261204.md`。

### PR #1340 验收
- 静态源码回读：PASS（仅源码结构与调用顺序，不代表编译或运行）。
- exact-HEAD backend-ci：Run `47347416949`（#8271），status=QUEUED、conclusion=null；Unit tests、PostgreSQL integration tests、Alert adapter security smoke 三个 Job 均 QUEUED。
- Maven 编译 / 单元测试：NOT_RUN。
- PostgreSQL / Flyway：NOT_RUN。
- 生产执行器接入：NOT_IMPLEMENTED；`ProviderMigrationExecutor.migrate()` 仍然全量读取并 `collectList()`，`writePage()` 尚未进入生产生命周期。
- 源端固定 `REPEATABLE_READ` 快照、Keyset 页调度、Lease 生命周期接入、checkpoint 恢复：NOT_IMPLEMENTED。
- 迁移开关继续关闭；PR #1340 保持 Draft，不合并。

### 当前推进顺序
1. 完成源端固定快照会话与 Keyset 页读取的事务生命周期设计。
2. 将页结果适配器接入生产执行器，且确保页事务提交成功后才累计结果。
3. 在同一目标库事务中完成页业务写入、Epoch Fencing、checkpoint CAS 和审计。
4. 接入 acquire / heartbeat / complete / fail，并从数据库检查点恢复。
5. 去除全量读取和全量结果聚合，增加 PostgreSQL 中断、重放、旧 Epoch 回滚与计数闭合验收。


### PR #1340 CI 状态补充（13:49）
- 对 HEAD `121c210f2a98204deb3db6fea3a14d2d36b5e7c9` 查询到 backend-ci Run `47347416949`（#8271）。
- Run 与三个 Job 均为 QUEUED，conclusion=null；不构成 PASS 证据。
- 本地 Maven / 单元测试 / PostgreSQL / Flyway 仍为 NOT_RUN。
- PR #1340 最新元数据仍为 OPEN / DRAFT / 未合并，GitHub mergeable=true。


## 2026-12-04 页事务结果单次订阅修正（Backend PR #1340）

### 代码修正
- PR：https://github.com/jake1012wj/onevue-webflux/pull/1340
- 分支：`feat/provider-migration-page-commit-outcome-20261204)
- 最新 HEAD：`c62f69d1d0977148e27eff80f1c2ac510ca6c097)
- 保留 `ProviderMigrationLeaseStore.commitPage(..., Mono<Void>)` 原有签名，内部通过 `thenReturn(Boolean.TRUE)` 兼容包装新方法。
- 新增泛型 `commitPageWithOutcome(..., Mono<T>))：在同一个 TransactionalOperator 事务订阅中执行页业务写入、检查点 CAS、PAGE_COMMITTED 审计，并返回业务结果。
- `ProviderMigrationPageCommit` 直接返回 `commitPageWithOutcome`，移除上一版 `Mono.cache()` 和提交后第二次订阅，避免缓存订阅与事务取消/回滚时序脱离。
- 更新单元测试源码，验证适配器只订阅页写入一次，提交错误不会向上游发出结果。
- 中文验收文档已同步更新：`doc/acceptance/AI_CONFIG_PROVIDER_MIGRATION_PAGE_COMMIT_OUTCOME_20261204.md)。

### 验收状态
- 静态源码回读：PASS（只代表已回读三个目标文件的源码结构，不代表编译或事务集成运行通过）。
- exact-HEAD backend-ci：Run `47348008374`（#8275），status=PENDING、conclusion=null；Jobs API 当前返回空数组，不能标记 PASS。
- Maven 编译 / 单元测试 / PostgreSQL / Flyway：NOT_RUN。
- 生产执行器接入：NOT_IMPLEMENTED；`migrate()` 全量读取和两处 `collectList()` 仍未移除。
- 源端固定 REPEATABLE_READ 快照、Lease acquire/heartbeat/complete/fail 生产接入、checkpoint 恢复：NOT_IMPLEMENTED。
- PR #1340：OPEN / DRAFT / 未合并；GitHub 当前 mergeable=true（不代表验收通过）。
- PR #1339：OPEN / DRAFT / 未合并。
- 迁移开关继续关闭。


## 2026-12-04 PostgreSQL 集成测试切换到页结果接口（Backend PR #1340）

- Backend PR #1340 最新代码 HEAD：`e0e35d40493c311ac0bc5bfd677e92c78d0399f1`；随后验收文档更新后的 PR HEAD：`fb1168a65bde854a4293e7fc83ee0b4369302674`。
- 修改 `ProviderMigrationPostgresIT`：有效 Epoch 的正常页提交改为直接调用 `commitPageWithOutcome(secondLease, ..., pageWriteProbe(...).thenReturn(PageOutcome)))，并断言提交返回的分类结果。
- 原有旧 Epoch 失效路径继续使用兼容 `commitPage(..., Mono<Void>))，验证 stale worker 写入回滚。
- 集成测试还继续核对业务探针记录、processed_count、page_count、lease_epoch、checkpoint、COMPLETED 终态和审计记录。
- exact-HEAD backend-ci Run `47348365649`（#8277）status=PENDING、conclusion=null；Jobs API 尚未提供可确认的 Job 结果。
- Maven 编译、单元测试、PostgreSQL / Flyway 本地运行：NOT_RUN。不能把测试源码修改视为测试通过。
- PR #1340 保持 OPEN / DRAFT / 未合并；PR #1339 仍 OPEN / DRAFT / 未合并。迁移开关继续关闭。
- 当前生产执行器仍未使用页写入与页提交 API；全量读取、源端 REPEATABLE_READ 快照、Lease 生命周期和 checkpoint 恢复尚未完成。


## 2026-12-04 PR 状态突变复核（重要）

- 最新 GitHub 元数据复核：PR #1339 已 CLOSED，`merged=false`；PR #1340 已 CLOSED，`merged=false`。
- 这两个 PR 的关闭不是合并，不能把其中代码描述为已进入主分支。
- 本轮没有执行 reopen，也没有创建合并操作；遵循已关闭 PR 不重开的项目规则。
- PR #1340 对应分支最新提交 `fb1168a65bde854a4293e7fc83ee0b4369302674` 仍包含页结果事务实现和 PostgreSQL 集成测试源码更新；该代码尚未通过运行验收。
- exact-HEAD backend-ci Run `47348365649`（#8277）状态 PENDING、conclusion=null；Jobs API 返回空数组。
- Maven 编译、单元测试、PostgreSQL / Flyway 本地运行均 NOT_RUN。
- 后续继续开发应从已知 HEAD `fb1168a65bde854a4293e7fc83ee0b4369302674` 创建新的独立分支和 PR；不要依赖已关闭 PR 的可合并状态。
- 生产执行器仍有全量 `collectList()`，页级写入未接入；源端固定快照、Lease 生命周期和断点恢复仍未实现。迁移开关继续关闭。
