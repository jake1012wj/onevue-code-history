# 共享 PostgreSQL 测试基础设施 Phase 1（2026-12-04）

## 仓库基线与分支

- Backend main 基线：a08c1ed1087b2a1d34a95d417755c7a065b17be9
- Backend 分支：feat/shared-postgres-test-support-20261204
- Code-history 分支：feat/shared-postgres-test-support-phase1-20261204

## 本轮实际源码变更

1. 根 pom.xml 注册 onevue-test-support Maven 模块，并加入 dependencyManagement。
2. 新增 onevue-test-support/pom.xml，依赖 R2DBC SPI / PostgreSQL driver；该模块的调用方必须使用 test scope。
3. 新增 PostgresIntegrationTestEnvironment：
   - 必填环境变量读取；
   - JDBC PostgreSQL URL 解析；
   - URL 内嵌凭据拒绝；
   - 数据库名称限定 onevue_it / onevue_it_*；
   - 统一 R2DBC ConnectionFactory；
   - disposable database 需要显式 opt-in、唯一 Compose project 和 onevue_it_ci。
4. 新增 PostgresIntegrationTestEnvironmentTest，覆盖合法测试库、生产库拒绝、内嵌凭据、缺失端口、非 PostgreSQL URL、disposable opt-in 等边界。
5. onevue-ai-dev/pom.xml 增加 onevue-test-support 的 test scope 依赖。
6. AcceptanceAnalysisReceiptServicePostgresIT 改用公共 R2DBC 工厂，删除本地 JDBC URL 解析、连接工厂装配与 required 环境变量工具。
7. 新增模块 README 与中文验收记录。

## Backend 提交 SHA

- 根 POM 注册模块：e8043ee35306bd3bcbc9450ecb056e0066d2b183
- 新模块 POM：3907d4febf49b42585a300adefccab20b2dbb246
- 公共 PostgreSQL 环境入口：8d3af391903fda7d46c40ac6db01b80c09459363
- 公共安全边界单测：8c4294095c7aa26c3cfee4d1f77422c2d84b8bcb
- AI Dev test scope 接入：c3bbf7138e2e9bcffaf034f0aeb120ca1248c957
- AI Dev PostgreSQL IT 迁移：5659034f05a7f9d613068356735239ffcd1d6857
- 中文验收文档：67fd3bcb1bcff87dc805c3718644f35769620373
- 模块 README：9852df611ef9783b89cf7f99bdc4145205c93ff5

## 验收状态

| 项目 | 状态 |
|---|---|
| 模块与依赖接入静态检查 | PASS（静态） |
| 公共 URL / DB allowlist / R2DBC API | 已编写，NOT_RUN |
| 公共工具边界单测 | 已编写，NOT_RUN |
| AI Dev IT 接入静态检查 | PASS（静态） |
| Maven compile / test | NOT_RUN |
| PostgreSQL Service IT | NOT_RUN |
| 生产依赖树确认 | NOT_RUN |
| CI workflow 自动发现 | NOT_STARTED |
| System / AI Test Support 重复类收敛 | NOT_STARTED |

## 风险与后续工作

- 需要通过 CI 实际编译验证 R2DBC URI 解析、依赖管理和 Maven reactor 模块顺序。
- 需要验证 test-support 不会进入 AI Dev 的生产依赖树。
- 需要将 onevue-system 与 onevue-ai-test-support 的重复实现逐步委托到公共模块，并统一两者现有额外安全校验，禁止直接删除。
- 需要迁移更多模块后，才能建立 suite manifest 和 Failsafe 自动发现；不得提前移除现有 CI 白名单。
- 需要后续增加 tenant / actor fixture builder、namespace 数据清理、migration support 和统一 CI 报告。
