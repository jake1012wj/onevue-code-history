# Provider 迁移 Lease Fencing 与页级检查点历史

日期：2026-12-04

## 所属变更

- 仓库：`jake1012wj/onevue-webflux`
- PR：#1337（OPEN / DRAFT / 未合并）
- 分支：`feat/provider-migration-lease-fencing-20261204`
- 当前 HEAD：`86caa356a7cad3e9719c2677f136769451ccca63`
- 基线 main：`d1d23cdae1646ec793a1c191831e8303ba35fe5a`
- 差异：14 commits ahead / 0 behind（以 2026-12-04 最新 compare 回读为准）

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
