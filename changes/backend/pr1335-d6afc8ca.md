# Backend / Provider 双 PostgreSQL 迁移集成基线 / d6afc8ca

- 日期：2026-12-04
- 仓库：`jake1012wj/onevue-webflux`
- 分支：`fix/provider-migration-source-schema-guard-20261204`
- PR：[#1335](https://github.com/jake1012wj/onevue-webflux/pull/1335)（OPEN / DRAFT / 未合并）
- Base：`aaa7d84c8f45dd7cc3ff453f4b60d131ee97f57e`
- 双库 IT 代码提交：`d6afc8ca92ba571729639b1c4d8c53f154c176a2`
- 验收报告更新提交：`617f4278e20527c86a924a3f65d111527876fa1a`（当前 PR HEAD）
- Compare：12 commits ahead / 0 behind；6 files changed
- 最近已观察到的 Workflow Run：`47338234421`（backend-ci，PENDING；对应前一文档 HEAD `b1254ea439b58bc2f0e9b9daf040939dc781f710`，Jobs API 暂无 Job 记录）
- 当前 HEAD `617f4278e20527c86a924a3f65d111527876fa1a` 尚未返回新的 Workflow Run；不得沿用前一 SHA 的 pending 作为当前 HEAD 验收结果

## 本轮新增实现

### 双 PostgreSQL 集成基线
- 新增 `ProviderMigrationPostgresIT`，使用 Backend CI 已有的 master/slave 两个独立 PostgreSQL 数据库。
- 源端在随机 `ai_provider_it_<uuid>` Schema 建立隔离 Registry 表并插入两条 Provider。
- 目标端初始化 `ai_config` Schema，通过 Flyway 执行 AI Configuration V1-V5。
- Flyway history 表名与生产配置保持一致：`flyway_schema_history_ai_config`。
- 显式把随机源 Schema 传给 ProviderMigrationExecutor，验证目标 Provider、ID Mapping、批次扫描数、导入数和 COMPLETED 状态。
- 使用随机租户与 source_registry 清理目标数据和源 Schema；租户 ID 约束为非负值。
- 该测试验证的是当前迁移执行器的双库与 Schema 基线，不代表 Keyset 分页、REPEATABLE_READ、V5 checkpoint/lease/audit、页级事务或断点恢复已经实现。

### CI 接入
- 在 `.github/workflows/backend-ci.yml` 的 PostgreSQL integration job 增加 Provider 双库迁移 IT 独立步骤。
- 复用 CI 已有 `ONEVUE_IT_DB_MASTER_URL` 和 `ONEVUE_IT_DB_SLAVE_URL`，不增加生产数据库连接。
- 已静态回读确认 workflow 中包含对应 Maven 测试步骤。

### 验收文档
- 新增 `doc/acceptance/AI_CONFIG_PROVIDER_MIGRATION_DUAL_POSTGRESQL_BASELINE_20261204.md`。
- 更新文档记录最新 HEAD、Workflow Run 和当前未执行状态。

## 提交轨迹

- IT 初始实现：`2d2999ccbedc424c957155f895243fe93aa0057e`
- 失败清理与租户边界修订：`71a5b303ebefaa5d59477e309ddf0c8dc0aa255f`
- CI 接入：`847704cab6735d861238da2284f49416eb6cec77`
- Flyway history / 双库断言修订：`275284ba7c30a899a9895a8357889982d622d9c0`
- 参数绑定修订：`d6afc8ca92ba571729639b1c4d8c53f154c176a2`
- 验收文档状态更新：`b1254ea439b58bc2f0e9b9daf040939dc781f710`
- 验收报告精确状态修订：`617f4278e20527c86a924a3f65d111527876fa1a`

## 验收状态

| 项目 | 状态 |
|---|---|
| 测试源码静态回读 | PASS（静态，不等于编译） |
| CI workflow 步骤静态回读 | PASS（静态） |
| exact-head backend-ci | 当前 HEAD 暂无运行记录；前一 HEAD Run 47338234421 为 PENDING |
| Maven compile / test | NOT_RUN |
| ProviderMigrationPostgresIT | NOT_RUN |
| 双 PostgreSQL 实际执行 | NOT_RUN |
| Flyway V1-V5 实际执行 | NOT_RUN |
| Keyset 分页接入迁移入口 | NOT_IMPLEMENTED |
| 源端 REPEATABLE_READ | NOT_IMPLEMENTED |
| V5 lease / fencing / checkpoint / attempt audit | NOT_IMPLEMENTED |
| 页级事务 / 断点恢复 | NOT_IMPLEMENTED |
| 运行时迁移开关 | BLOCKED，保持关闭 |
| PR 合并 | 未合并，保持 Draft |

## 下一批任务

1. 取得 exact-head 双库测试报告，修复实际暴露的编译、SQL、Flyway 或环境问题。
2. 增加 search_path 变化和同名诱饵表用例，证明不会误读默认 Schema。
3. 在源端 REPEATABLE_READ 事务中实现一致性 checksum 与 Keyset 分页。
4. 在目标端按页原子提交 Provider、Mapping、Conflict、Checkpoint、计数和 lease fencing。
5. 覆盖并发租约、页事务回滚、中断恢复、checksum 变化拒绝。
6. 在所有 exact-head 验收通过前保持迁移关闭和 PR Draft。


## 2026-12-04 后续推进：真实 PostgreSQL Keyset 续页用例

- Executor 的 `ProviderSnapshot` 由 private nested record 调整为 package-private nested record，供同包集成测试读取 cursor 字段；没有新增 public API。
- `ProviderMigrationPostgresIT` 新增真实 R2DBC/PostgreSQL 测试 `readsSourceRowsAcrossBoundedKeysetPagesWithoutDuplicates`：
  - pageSize=1 首屏返回 `provider-a`；
  - 使用首条记录的租户、Provider Key、ID 生成 SourceCursor；
  - 第二页返回 `provider-b`；
  - 第三次查询返回空页。
- 该测试覆盖实际 PostgreSQL 行值比较、排序、LIMIT 和游标推进，不只是检查 SQL 字符串。
- 代码提交：`9ac8c4acfa2d592d96d1ca7e8530a227d06583e4`（Executor 包内可见性）；`7d82764e6b531782777ead15afe24ad4165bf768`（PostgreSQL IT）。
- 验收报告更新：`40c344caf8969c411a4a57a4055f69c8ddf436b1`。
- 当前 PR HEAD：`40c344caf8969c411a4a57a4055f69c8ddf436b1`，17 commits ahead / 0 behind，OPEN / DRAFT / 未合并。
- exact-head Workflow Run `47338709879` 为 PENDING，Jobs API 返回空数组；Maven、R2DBC PostgreSQL IT、Flyway 实际结果均 NOT_RUN。
- 生产 `migrate()` 仍使用全量 `.collectList()`；Keyset 目前仅在真实数据库测试中被执行，尚未替换生产迁移路径。REPEATABLE_READ、V5 租约/Fencing/Checkpoint/Attempt Audit、页级原子提交和断点恢复仍未实现。


## 2026-12-04 后续推进：只读 REPEATABLE_READ 分页快照摘要

- `ProviderMigrationExecutor` 增加独立源端 `R2dbcTransactionManager`，创建 `ISOLATION_REPEATABLE_READ`、只读事务。
- 新增 `inspectSourceSnapshot(pageSize)`：在同一源事务中递归读取 Keyset 分页，按页消费记录并通过 `ProviderMigrationFingerprint.Accumulator` 增量计算摘要，不将全部 Provider 记录收集到内存。
- 摘要协议复用原有每字段长度前缀 SHA-256 算法，返回记录数与 64 位十六进制 checksum。
- 新增 PostgreSQL IT：分别以 pageSize=1 和 pageSize=2 读取相同数据，断言记录数相同且 checksum 与分页大小无关。
- 功能提交：`30a19518df876f8b36eb8dfc343a279cebc74172`；PostgreSQL IT：`954313682fc71248a258320d95854656faeb6a35`；验收文档：`eb807b1fda6855ca5a1a102877f872abbe432320`。
- 当前 PR #1335 HEAD：`eb807b1fda6855ca5a1a102877f872abbe432320`，OPEN / DRAFT / 未合并。该 SHA 暂无 Workflow Run。
- Maven、PostgreSQL IT 和 Flyway 实际执行仍为 NOT_RUN。
- 重要边界：此提交只增加只读快照核验能力，生产 `migrate()` 仍保留全量 `.collectList()`；尚未实现分页迁移、V5 lease/fencing/checkpoint/attempt audit、页级目标事务、断点恢复。不得标记生产迁移完成。


## 2026-12-04 主线同步与替代验收 PR

- 原 PR #1335 在本轮 PR 描述更新过程中意外关闭（未合并）。按“不重开已关闭 PR”的项目约束，未重开该 PR。
- 重新核对当前 main：`d1d23cdae1646ec793a1c191831e8303ba35fe5a`。将只读快照核验变更重新基于当前 main 建立分支，避免旧分支 15 commits behind / diverged 的历史基线。
- 新 Draft PR #1336：`https://github.com/jake1012wj/onevue-webflux/pull/1336`。
- 新 PR HEAD：`6504d532e87df87b6962662b42099959ee17e390`，基于当前 main，1 commit ahead / 0 behind。
- PR 只包含三个文件：Executor 增量、PostgreSQL IT、中文验收报告；保留了当前 main 上已有的 CI 和其他测试更新。
- exact-head 尚无 Workflow Run；Maven、PostgreSQL、Flyway 均 NOT_RUN。PR 保持 Draft，未合并。
- 之前误写入 main 的测试文件已通过后续提交删除，当前 main 的文件树不保留该临时新增内容；该误操作的提交历史仍可见。后续对只存在于 PR 分支的文件，改用基于精确 base commit 的 Git Tree/Commit/Ref 流程，避免 Contents API 回退到默认分支。


## PR #1336 编译边界复核补充

- 基于最新 main 重建的 PR #1336 中，额外将 `ProviderSnapshot` 从 private nested record 调整为 package-private nested record，使同包 PostgreSQL IT 能访问快照游标字段；不对外暴露公共 API。
- 修正后 HEAD：`d642958ebec3577c26b90a236fb1253ffaa63e71`。
- exact-head Workflow Run：`47340187288`，backend-ci PENDING，Jobs API 当前为空。
- 静态回读确认：快照方法、REPEATABLE_READ、package-private record、两项 PostgreSQL 测试均存在。编译和实际 PostgreSQL 执行仍 NOT_RUN。
