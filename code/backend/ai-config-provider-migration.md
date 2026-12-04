# AI Configuration Provider 独立存储与迁移执行器

日期：2026-12-04
Backend main：ccef2184ab86982d6abf764ab731fa2955f28133

## 当前目标

将 LLM Provider 配置从历史共享注册表逐步迁入 AI Configuration 独立数据库；保留旧系统兼容，避免 AI Studio/AI Dev 历史数据同 key 冲突时自动覆盖。

## 已存在的结构

- onevue-ai-config 模块包含专属 R2DBC ConnectionFactory、DatabaseClient 和 Flyway 配置。
- R2DBC 连接要求独立 URL/用户名/密码；Flyway 要求独立 JDBC URL/用户名/密码；六项配置完整时才启用。
- Flyway location：classpath:db/ai-config-migration；schema：ai_config；history：flyway_schema_history_ai_config。
- V1 Provider 主表唯一键 (tenant_id, provider_key)，含 Secret ref/version、runtime_options 和版本字段；未决冲突通过触发器保护。
- V2 批次账本与源 ID → 目标 ID mapping。
- V3/V4 冲突审计字段与迁移审计写入边界。
- V5 checkpoint/lease/attempt audit schema：增加游标三元组、processed/page/attempt counters、algorithm version、lease owner/expiry、失败时间/类型，以及 append-only attempt audit；当前 main V5 文件 blob a3c86597495d66ecfec73608141cda1dbe69fa05，引入提交 d7ffb2bcb105bec10f940871892e8c2a43b0f6aa。

## 当前执行器实际能力

- ProviderMigrationExecutor 默认关闭，需显式配置开关。
- 源库使用 master，目标库使用 aiConfigConnectionFactory；跨库不做 JOIN/FK/分布式事务。
- 读取旧 Provider 源数据，目标侧逐条事务处理；相同内容补齐映射，不同内容写冲突审计，不自动覆盖。
- Secret 只迁移引用/版本，不迁移明文。
- 当前源查询仍为单次 SELECT ... ORDER BY tenant_id, provider_key, id 后 .all().collectList()，随后在内存排序/计算 checksum。分页、断点续跑、租约抢占、页级事务和恢复状态机尚未接入执行器。

## 当前 V5 与 PR 状态

- V5 schema 已进入 Backend main；PR #1330 元数据为 CLOSED / NOT MERGED，但对应 schema commit 已单独进入 main。不得把 PR #1330 写成 merged。
- PR #1331（增量 SHA-256 Accumulator）仍为 Draft/open；其实现尚未进入 Backend main。当前 main ProviderMigrationFingerprint.sha256(String...) 仍是一次性 varargs 算法。
- PR #1328 的 Keyset/恢复设计文档已合并；设计文档不是执行器实现。
- PR #1326 已关闭未合并；main 当前源码需要按实际 SHA 重新验证批次状态更新行为，不能依赖旧 PR 状态推断。

## 必须完成的下一阶段

1. 源端独立 REPEATABLE READ 只读事务：checksum 扫描与分页读取共享同一一致性快照。
2. Keyset cursor 固定为 (tenant_id, provider_key, id)，禁止 OFFSET。
3. 增量 checksum 与旧算法兼容；算法版本写入 batch。
4. 每页目标事务原子提交 Provider、mapping、conflict、checkpoint 和累计计数。
5. lease 获取/续期/过期抢占，所有更新用 owner + checkpoint + 状态条件防止双执行者。
6. FAILED 恢复必须重算源快照 checksum，核对算法版本、游标和累计计数；未知 commit 结果通过持久化 checkpoint 判定。
7. 双 PostgreSQL IT 覆盖并发、重复执行、中断、commit unknown、源数据变化、冲突人工解决和大数据内存边界。

## 验收状态

- 静态源码核对：已完成（仅源存在性）。
- 本地 Maven/JUnit：NOT_RUN。
- PostgreSQL Flyway V1–V5：NOT_RUN。
- 双 PostgreSQL 迁移/恢复 IT：NOT_RUN。
- 生产独立数据库部署/权限：NOT_VERIFIED。


## 2026-12-04 增量指纹主线刷新

- Backend main 最新 SHA：964229da7c01119952fe0f4b7b44790997cbb01d。
- PR #1331 已合并，merge commit：520d835e1a28b2d2534647dfed84f554bf36992a；Accumulator 已进入 main。
- 当前 ProviderMigrationExecutor 源码仍为 all().collectList()，并调用 sha256(varargs)；没有使用 accumulator()。因此仅完成可复用的增量摘要 API，尚未完成分页扫描改造。
- 合并后 push workflow run 47326372710：PENDING，Jobs API 返回空数组；本地 Maven/JUnit NOT_RUN。
- PR #1330 仍是 CLOSED / NOT MERGED；V5 schema 的独立提交 d7ffb2bcb105bec10f940871892e8c2a43b0f6aa 已进入 main。不得把 #1330 标记为 merged。
