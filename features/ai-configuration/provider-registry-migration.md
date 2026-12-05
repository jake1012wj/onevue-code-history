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
