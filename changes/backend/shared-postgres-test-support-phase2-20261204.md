# 后端：共享 PostgreSQL 集成测试支持 Phase 2

日期：2026-12-04

## 目标

将 System 与 AI Test Support 中重复的 PostgreSQL 环境读取、JDBC URL 校验、测试数据库白名单及 R2DBC 工厂初始化委托给全仓共享模块，避免每次新增业务功能都复制数据库初始化逻辑。

## 变更范围

- Backend PR：[#1346](https://github.com/jake1012wj/onevue-webflux/pull/1346)
- Phase 1 依赖 PR：[#1345](https://github.com/jake1012wj/onevue-webflux/pull/1345)
- 分支：`refactor/shared-test-support-compat-phase2-20261204`
- Phase 2 相关主线提交：`86997f57e67d67b7c638bf5004035a22fd4deb33`（该提交已进入 backend main；历史分支 HEAD 与当前 PR diff 不再等同）
- Phase 1 基线：`67fd3bcb1bcff87dc805c3718644f35769620373`

## 功能记录

1. 扩展 `PostgresIntegrationTestEnvironment` 统一 API：环境变量读取、JDBC URL 解析、专用测试库校验、R2DBC 工厂创建。
2. System 测试适配器将 PostgreSQL 操作委托给共享模块，保留 Redis 与隔离文件存储路径校验、删除前复核。
3. AI Test Support 测试适配器将 PostgreSQL 与 disposable 数据库校验委托给共享模块，保留 Redis 与文件存储安全边界。
4. System 通过 test scope 引入共享模块；AI Test Support 的适配器位于 main source，需 compile scope 引入共享模块。
5. 新增非法端口、重复数据库路径、query 参数等边界测试。
6. 新增 `IntegrationTestNamespace`，按 suite / runId / workerId 生成稳定隔离标识，限制长度不超过 PostgreSQL 63 字符并提供格式校验；不执行 SQL 或清理。
7. 新增 namespace 单测，覆盖稳定性、批次隔离、worker 隔离、slug 冲突和非法输入。
8. 更新共享模块 README 与中文验收记录：`doc/acceptance/SHARED_POSTGRES_TEST_SUPPORT_PHASE2_20261204.md`。

## 验收与风险

- 静态检查：PASS（仅代表代码结构与委托关系已提交）。
- Maven reactor 编译：NOT_RUN。
- 公共工具单测：NOT_RUN（包含新增 namespace 单测）。
- System / AI Test Support 集成测试：NOT_RUN。
- 生产依赖树与打包检查：NOT_RUN。
- Phase 1 PR #1345 已 merged；Phase 2 适配/namespace 代码随后通过提交 `86997f57e67d67b7c638bf5004035a22fd4deb33` 进入 main。代码进入 main 不等于验收通过：Maven、公共单测、System/AI Test Support IT、生产依赖树均 NOT_RUN。
- 尚未完成 fixture builder、tenant namespace 生命周期、CI suite manifest/Failsafe 自动发现及其他数据库类型统一。
- 未删除 Redis、文件存储适配器，也未开放整库清理能力。

## 下一阶段

Phase 3 应先设计 tenant / actor / project / task / evidence 的可复用 fixture builder 与唯一 namespace 清理契约；CI suite manifest 独立推进，自动核对发现数、执行数、跳过数和失败数。任何 suite 缺失或未执行均不得标记 PASS。


## 最新复核补充（2026-12-04）

- Phase 1 #1345：已 merged；运行验收仍 NOT_RUN。
- Phase 2 相关适配/namespace 代码：已在 backend main 提交 `86997f57e67d67b7c638bf5004035a22fd4deb33` 中，不能把 PR 状态与代码是否进入主线混为一谈。
- Suite 覆盖审计器曾将 Python regex 的 `\\s` / `Dit\\.test` 写成过度转义，导致 Failsafe 参数解析不正确。本轮修正为真正的空白和点号转义，并新增 `-Dit.test 类名` 回归用例。
- 当前审计器 8 项 unittest、真实仓库扫描、Maven 编译、PostgreSQL IT、生产依赖树均 NOT_RUN；修复后必须在 exact HEAD 重跑。
- PR #1346 当前只审查 Suite 覆盖审计器三文件，保持 Draft；CI 阻断门禁尚未启用。


## 隔离回归复现补充

- 对修复后的 selector 解析逻辑与 8 个测试场景，在临时目录执行隔离重放：8/8 PASS。
- 覆盖 Surefire/Failsafe 的等号和空格参数、全限定类名、通配符、缺失/陈旧清单、自动发现新模块目录。
- 该结果只证明本轮隔离重放逻辑通过，不等于从真实仓库 checkout 对 exact HEAD 执行 unittest；后者仍 NOT_RUN。
- 全仓扫描、Maven 编译、PostgreSQL IT、生产依赖树仍 NOT_RUN。


## PR #1346 合并后的验收状态更正（2026-12-04）

- PR #1346 已合并，merge commit：`903ed4746d52442869f2968b57367b1d3b1ad7b8`。
- 主线提交 `6a8a317751f25c6729e39bdb2cd14a98e42c27e5` 包含 selector 正则修复、8 项测试和审计文档。
- 隔离 selector 回归重放 8/8 PASS；真实仓库 exact-HEAD unittest、全仓扫描、Maven 编译、PostgreSQL IT、生产依赖树仍 NOT_RUN。
- 审计 Markdown 中 PASS/NOT_RUN 表格行的字面量换行问题已单独修复，Draft PR #1347，head `87ea9b73ee7743b8f3e5f061b000606088ece854`。
- PR 合并不代表验收通过；不能关闭共享 PostgreSQL 测试基础设施的验收工作。
