# AI Configuration：Provider Registry 迁移与断点恢复

- feature_key: `ai-configuration.provider-registry-migration`
- module: `onevue-ai-config`
- source module: `onevue-system` shared Provider Registry
- status: BLOCKED — V5 ledger schema exists, but the migration executor has not integrated keyset paging, source snapshot isolation, lease fencing, page-level checkpoint transactions or resume.
- source baseline: Backend main `67d9ff13a21b2f479b564eceeb057eddcec2a1f2` (2026-12-04)
- merged documentation/acceptance PR: Backend #1332
- follow-up schema-contract audit: Backend Draft PR #1333

## 功能边界

AI Configuration 负责独立 Provider 配置域和 Provider Registry 迁移。AI Chat、AI Studio、AI Dev 不得直接跨域读取对方旧 Provider 表，也不得通过共享数据库 JOIN/外键耦合。跨模块运行时调用应通过稳定的 Provider API/函数契约或版本化 ID，不把媒体生成 Provider 混入 LLM Provider Registry。

迁移源为 OneVue 主库共享 Registry，目标为 AI Configuration 独立 PostgreSQL。两端连接、Flyway history、运行账号和数据库权限必须独立；不使用跨库 JOIN、外键或分布式事务。

## 已有实现（静态源码核验）

- Backend `onevue-ai-config` 已包含独立的 AI Configuration R2DBC ConnectionFactory 和独立 JDBC Flyway 配置。
- V1-V5 目标库迁移脚本已包含 Provider 表、迁移批次、ID Mapping、Conflict 记录及 V5 checkpoint/lease/attempt audit 结构。
- `ProviderMigrationFingerprint` 提供规范化 JSON 和可增量更新的 SHA-256 指纹计算器。
- `ProviderMigrationExecutor` 当前从主库读取 Provider，按租户、Provider Key、ID 排序，并逐记录执行目标库写入。
- 目标 Provider 与 ID Mapping 在单条目标记录事务内写入；映射冲突不允许静默覆盖；已解决冲突不能被普通迁移覆盖。
- 执行器仍使用 `all().collectList()`，V5 checkpoint、lease、attempt audit 未接入；没有源端 REPEATABLE_READ 快照、keyset 分页、页级原子 checkpoint 或恢复入口。

## Schema 契约风险

- 主库 V1 基线显式使用 `public.*` 对象名，并将 session `search_path` 置空。
- V267 Provider Registry DDL、V271 runtime pin 函数和迁移执行器的源 SQL 使用未限定表名。
- 执行器账本标识却写成 `system.ai_model_provider_config`；该字符串不会影响 SQL 的 schema 解析。
- 静态仓库证据指向 `public` 是预期 schema，但实际部署数据库尚未运行 `to_regclass`、`current_schema()` 和角色 `search_path` 检查。
- V267/V271 是版本化历史迁移。未盘点部署版本与 Flyway checksum 前，不得直接改写历史迁移；追加迁移也不能被假定可修复前置迁移失败。

## API / 数据结构

当前迁移执行器是内部受控迁移组件，不是面向业务用户的 CRUD API。关键目标账本结构：

- `ai_model_provider_migration_batch`：批次状态、checksum、扫描/导入/冲突计数、checkpoint 游标、页数、尝试次数、算法版本、租约和最近失败类型。
- `ai_model_provider_migration_id_mapping`：源 Registry + 源 Provider ID 到目标 Provider ID 的映射及版本/checksum 对账。
- `ai_model_provider_migration_conflict`：源/目标快照、checksum、冲突原因和人工决议状态。
- `ai_model_provider_migration_attempt_audit`：STARTED/RESUMED/LEASE_ACQUIRED/HEARTBEAT/FAILED/COMPLETED 等追加式尝试审计。

V5 DDL 已存在不代表运行时已使用这些字段。

## 必须完成的实现

1. 固定主库 Registry 物理 schema；Flyway 与运行账号即使有不同 `search_path` 也必须访问同一对象。
2. 源端单独配置只读 REPEATABLE_READ 快照事务。
3. 使用严格字典序 `(tenant_id, provider_key, id)` keyset 游标，禁止 OFFSET 和全量 collectList。
4. 对快照按确定性算法流式计算 checksum，并记录算法版本、扫描数和游标。
5. 以批次租约 owner + fencing 条件保护执行器；过期持有者不得提交。
6. 每页目标事务内原子提交 Provider、Mapping、Conflict、checkpoint、计数和 attempt audit。
7. 恢复前重新校验源快照 checksum、scanned_count、算法版本；不一致必须失败关闭。
8. 终态批次不可重新打开；重跑创建新批次。

## 验收矩阵

| suite_key | 覆盖范围 | 状态 |
|---|---|---|
| `ai-config.provider-migration.unit` | 指纹、映射冲突、边界及账本静态测试 | 测试源码存在；未取得 exact-head 执行证据 |
| `ai-config.provider-migration.postgres` | 双库隔离、Flyway V1-V5、页事务回滚、冲突和恢复 | NOT_IMPLEMENTED / NOT_RUN |
| `ai-config.provider-migration.schema` | 空库迁移、不同 search_path、同名诱饵表、to_regclass | NOT_RUN；Backend #1333 记录验收要求 |
| `ai-config.provider-migration.lease` | 双执行器竞争、租约续期、fencing、checkpoint 单调 | NOT_IMPLEMENTED / NOT_RUN |
| `ai-config.provider-migration.reconcile` | 源/目标数量、mapping、checksum、冲突对账 | NOT_RUN |
| `ai-config.provider-migration.runtime-cutover` | Chat/Studio/Dev 运行时读路径切换 | BLOCKED |

## 运行与安全门禁

- 迁移执行开关默认关闭；必须显式维护窗口触发。
- Secret 明文不得进入快照、日志、账本或审计；只保留经批准的 Secret 引用和版本元数据。
- 源库与目标库必须使用独立连接和权限；AI Configuration 不可回写主库旧域表。
- MCP 工具执行与 Provider 迁移无关，不得借迁移开关启用。
- 在双 PostgreSQL exact-head 验收、Flyway 升级/重复启动、断点恢复和完整对账通过前，禁止切换 Chat、Studio、Dev Provider 运行时读路径。

## 当前 CI 证据

- 旧 Backend main run `47326372710` 最终 `cancelled`，不算 PASS。
- PR #1332 已合并到 Backend main，合并 SHA `67d9ff13a21b2f479b564eceeb057eddcec2a1f2`。
- 合并后 Backend CI run `47335259371` 当前 pending，Jobs API 暂无可核验 Job。
- Backend Draft PR #1333 仅更新 Schema 契约设计/验收文档。
- 当前会话没有本地 Maven/PostgreSQL 执行环境；所有真实数据库验收标记 NOT_RUN。

## 下一步顺序

先解决物理 Schema 契约并建立 PostgreSQL 集成测试，再实现 V5 执行器分页/快照/租约/恢复，最后才进行运行时切换。不得把静态源码存在或 CI pending 标记为通过。


## 2026-12-12 主干增量复核：分页/租约构件已出现，但生产入口仍未接通

最新静态基线：Backend `main` SHA `cc8cfa7fcbc46610bd57bce72bc29e483cc974`。

### 已新增的实现构件（修正旧文档过时描述）

- `ProviderMigrationExecutor.inspectSourceSnapshot(int)` 已在只读 `REPEATABLE_READ` 源事务中调用 keyset 分页并增量计算快照摘要；分页大小限定 1..1000。
- `sourcePageSql` 使用 `(tenant_id, provider_key, id)` 字典序游标和 `LIMIT`，不使用 OFFSET。
- `ProviderMigrationLeaseStore` 已有 lease owner、epoch fencing、heartbeat、页提交 CAS、attempt audit 和终态检查点 SQL。
- `writePage`、`migrateOneWithinTargetTransaction`、`ProviderMigrationPageCommit` 已提供页内业务写入和统一事务组合构件。
- 对应单测源码已存在：`ProviderMigrationExecutorBoundaryTest`、`ProviderMigrationPageCommitTest`、`ProviderMigrationLeaseStoreBoundaryTest`、`ProviderMigrationFingerprintTest`。

### 仍未闭环的生产路径（关键）

- `ProviderMigrationExecutor.migrate()` 仍执行源表 `SELECT ... ORDER BY ...` → `.all()` → `.collectList()` → `migrateSnapshot(List)`。
- `migrateSnapshot` 仍将全量快照排序、计算整体checksum并逐条调用 `migrateOne`；每条记录独立目标事务。
- `inspectSourceSnapshot` 的源码注释明确说明它只用于迁移前快照核验，生产迁移入口尚未切换。
- 主迁移入口尚未调用 `ProviderMigrationLeaseStore`、`writePage` 或 `ProviderMigrationPageCommit`。因此不能把“分页、租约和页提交类已存在”描述成“生产迁移已分页且可断点恢复”。

### 新增源码证据

| 文件 | blob SHA | 证据 |
|---|---|---|
| `onevue-ai-config/src/main/java/com/onevue/ai/config/migration/ProviderMigrationExecutor.java` | `9299de56749a98f70c90f3786c5acd2f8f026995` | `migrate()` 全量 collectList；分页摘要辅助方法；页写入辅助方法 |
| `onevue-ai-config/src/main/java/com/onevue/ai/config/migration/ProviderMigrationLeaseStore.java` | 需按当前 main 再核对 | lease/fencing/checkpoint/audit SQL |
| `onevue-ai-config/src/main/java/com/onevue/ai/config/migration/ProviderMigrationPageCommit.java` | 需按当前 main 再核对 | 页提交事务组合 |
| `onevue-ai-config/src/test/java/com/onevue/ai/config/migration/ProviderMigrationExecutorBoundaryTest.java` | `4189176813e154c0a93126aaf39c045ae0d789b3` | keyset SQL、schema约束、默认关闭等边界 |
| `onevue-ai-config/src/test/java/com/onevue/ai/config/migration/ProviderMigrationPageCommitTest.java` | `6d20aca568ada1b3287e67084343ebaba7d79a9c` | commit成功后才输出页结果、失败不输出 |
| `onevue-ai-config/src/test/java/com/onevue/ai/config/migration/ProviderMigrationLeaseStoreBoundaryTest.java` | `52992309839b5ce5a047dcef66aabf99593600aa` | lease epoch、owner、checkpoint CAS、终态约束 |

### 状态修正与下一步

- 分页读取、快照摘要、租约存储、页事务：`IMPLEMENTATION_COMPONENTS_PRESENT`（仅静态源码核验）。
- 生产入口接通：`NOT_IMPLEMENTED / NOT_VERIFIED`。
- 大数据量内存有界性：当前生产入口仍全量载入，故不能认定满足。
- 可恢复性：尚未证明从中断批次恢复时重验源快照、续租、fencing 和 checkpoint 能在真实双 PostgreSQL 环境完整工作。
- 测试执行：本轮未运行 Maven、PostgreSQL 或 Redis；所有运行测试仍 `NOT_RUN`。
- 迁移开关仍默认关闭；不得启用生产切换。

下一代码切片应把 `migrate()` 主入口改为受控的批次协调器：创建/读取批次 → 固定源快照身份 → 获取租约 → 读取有界页 → 在同一目标事务内写 Provider/Mapping/Conflict + CAS checkpoint + audit → heartbeat/续租 → 完成批次；并在故障恢复时校验 checksum/算法版本。此切片需与真实 PostgreSQL 集成测试一起交付，不应再单独新增一套重复分页或租约工具类。


## 2026-12-12 续跑设计二次审查：源快照身份不能只靠游标与 checksum

复核基线：
- Backend main SHA：`6fd9dced6643b92676be54acf7453a25cacb7b71`。
- `ProviderMigrationExecutor.java` blob：`9299de56749a98f70c90f3786c5acd2f8f026995`。
- `ProviderMigrationExecutorBoundaryTest.java` blob：`4189176813e154c0a93126aaf39c045ae0d789b3`。

### 新识别的恢复一致性门槛

当前 `inspectSourceSnapshot(int)` 在单个只读 `REPEATABLE_READ` 事务中执行递归 keyset 分页并计算摘要。这个事务结束后，数据库的 MVCC snapshot 不会因为把 checksum 和最后游标写入目标库就自动保留，也不能假设进程重启后重新开启一个 REPEATABLE_READ 事务会看到同一份源数据。

因此，未来接通生产协调器时，不能只实现“批次 checksum + checkpoint + lease”，然后宣称可跨进程断点恢复。必须明确并实现以下两种一致性策略之一：

1. **可复现源快照策略**：源端存在可靠、持久、可验证的版本水位/变更序列，恢复时可重建完全相同的逻辑快照；需要证明该水位覆盖所有会影响 Provider 指纹的字段，并处理删除记录。
2. **物化迁移清单策略**：在源端将固定快照物化为持久、不可变的迁移清单/暂存表，记录迁移批次、顺序游标、源主键、版本及指纹；恢复只读取该清单。清单创建本身必须在一个固定快照事务中完成，并具备清理与保留策略。

若两种策略都不适用，则只能支持“单次长事务内续页”，不能承诺进程崩溃后跨进程恢复。长事务方案还必须评估源库 vacuum/bloat、连接占用、超时与运维窗口风险。

### 必须新增的真实 PostgreSQL 验收场景

- 固定快照后，在源表插入、更新、删除 Provider；分页继续时不得混入快照外记录或漏掉快照内记录。
- 在页 N 提交后杀进程；恢复后验证继续读取的是同一逻辑快照，而不是新快照。
- 修改影响 fingerprint 的每一个字段，确认快照摘要和恢复校验能检测变化。
- 源端删除记录必须被纳入快照语义与对账，不能因 keyset 只读取现存行而被静默遗漏。
- lease 过期并由新 owner 获取更高 epoch 后，旧执行者即使恢复也不得提交页数据、checkpoint 或审计。
- 页业务写入成功但 checkpoint CAS 失败时，Provider/Mapping/Conflict 写入必须一起回滚。
- 断点恢复后总 scanned/imported/conflict/skipped/failed 计数必须与固定迁移清单一致，且终态不能重复完成。

### 当前结论

- 生产入口仍全量 `collectList()`，没有接入页提交协调器。
- 分页辅助函数与 `REPEATABLE_READ` 摘要只证明单次事务内可顺序扫描，不证明跨进程快照可恢复。
- 现有 lease/checkpoint 构件不自动提供源快照持久性。
- 本次为文档与设计审查，没有运行 Maven/PostgreSQL；上述新增验收均为 `NOT_RUN`。
- 生产迁移开关继续保持默认关闭；在源快照恢复策略和上述 PostgreSQL 场景验收完成前，不允许切换 AI Chat/Studio/Dev 的 Provider 运行时读路径。
