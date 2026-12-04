# 后端统一数据库集成测试基础设施（2026-12-04）

## 本轮目标

解决新增数据库功能时反复复制 PostgreSQL URL 解析、R2DBC 连接创建、租户上下文、数据库初始化、测试数据清理及 CI 测试白名单的问题。统一数据库测试基础设施与运行入口，业务模块只维护业务断言。

## 仓库基线与验收前置检查

- Backend main 基线：a08c1ed1087b2a1d34a95d417755c7a065b17be9。
- AI Dev 验收回执 PR #1343 已被 GitHub 最新状态标记为 CLOSED / MERGED，合并提交 e169b05d5a565aa3b340c79b126eb3832d80c8d7，main 当前 HEAD 为 a08c1ed1087b2a1d34a95d417755c7a065b17be9。
- 对应 PR CI Run #8298（47359999097）复查时仍为 queued，PostgreSQL、Security Smoke、Unit 三个 Job 均 queued，步骤列表为空；不得将合并状态当成测试通过。
- main push CI Run #8300（47361747427）状态 pending，尚无可核验的测试结果。

## 现状发现

1. onevue-ai-test-support 已有 IntegrationTestEnvironment，包含 PostgreSQL URL 白名单、R2DBC ConnectionFactory、Redis 与文件目录安全检查。
2. onevue-system/src/test/java/com/onevue/system/support 下存在近似重复的 IntegrationTestEnvironment，两个实现的安全能力并不完全一致。
3. AI Dev 的 AcceptanceAnalysisReceiptServicePostgresIT 仍自行解析 JDBC URL、读取环境变量并创建 R2DBC ConnectionFactory，没有复用 AI Test Support。
4. backend-ci.yml PostgreSQL job 包含 Compose 生命周期、动态端口、数据库空库保护、手工 schema/migration 初始化以及多条 Maven -Dtest 白名单命令。新增 IT 需要额外接入 workflow，存在“测试文件已添加但 CI 未执行”的风险。
5. 根 pom.xml 已有 integration profile 与 Failsafe *IT / *IntegrationTest 自动发现机制，但 CI 仍以显式 Surefire 白名单为主要执行方式。
6. 测试基础设施不止 PostgreSQL：还有 Redis、双 PostgreSQL、独立 Flyway 数据库、文件存储、MySQL / Dameng；必须按资源能力分套件，不能无条件全量执行。

## 本轮实际变更

- Backend 分支：feat/unified-database-integration-test-foundation-20261204
- 新增中文方案与盘点：doc/acceptance/UNIFIED_DATABASE_INTEGRATION_TEST_FOUNDATION_20261204.md
- Backend 文档提交：fab10f8d85535cd5e3b5f6f8f9af5e9e17c6550c
- 本轮仅提交架构盘点与实施方案，没有改动业务代码、Maven 模块或 CI 工作流。
- 本文档用于后续开发模型交接；功能实现尚未完成。

## 统一方案

- 新建通用 onevue-test-support 模块，采用 test scope，逐步统一 PostgreSQL 环境解析、数据库安全校验、R2DBC/JDBC 工厂、租户上下文、数据夹具、迁移辅助、清理与诊断。
- 旧 onevue-ai-test-support 暂作兼容层；确认 Chat、Studio、Dev、System 全部迁移后再收敛。
- 新建 scripts/acceptance/run-integration-tests.sh 与套件清单，按 postgres、postgres-dual、redis、flyway-isolated、file-storage、mysql、dameng 分组。
- 普通 PostgreSQL IT 使用 @Tag("integration") 与 Failsafe 自动发现，不再逐条维护 workflow 的测试类白名单。
- 资源特殊测试通过 suite manifest 声明前置服务、schema、隔离、清理与报告规则。
- 保留真实数据库提交事务，尤其并发、advisory lock、约束、租户隔离、Flyway 迁移不能被 mock 或事务回滚替代。

## 分阶段实施

- Phase 0：已完成静态盘点与规则文档。
- Phase 1：待新建通用测试模块，合并重复环境支持实现，并迁移 AI Dev 手工连接逻辑。
- Phase 2：待统一租户上下文和业务数据夹具。
- Phase 3：待统一 CI suite manifest、自动发现、执行数核对和报告。
- Phase 4：待全仓迁移并删除重复实现。

## 验收状态

| 项目 | 状态 |
|---|---|
| 仓库与测试设施静态盘点 | PASS（静态） |
| 重复 IntegrationTestEnvironment 确认 | PASS（静态） |
| CI 显式白名单与漏执行风险确认 | PASS（静态） |
| 统一方案与中文交接文档 | 已提交 |
| 公共测试模块实现 | NOT_STARTED |
| 业务测试迁移 | NOT_STARTED |
| CI 自动发现接入 | NOT_STARTED |
| Maven 编译 / PostgreSQL 实际执行 | NOT_RUN |

不得将静态盘点、文档提交或 PR 合并标记为数据库集成测试通过。后续每个阶段均须有源码提交、exact SHA、实际测试报告和中文 code-history 记录。
