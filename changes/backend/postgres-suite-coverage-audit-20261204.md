# PostgreSQL 测试统一平台 Phase 3：Suite 覆盖审计

- 日期：2026-12-04
- 后端 PR：#1346（依赖 Phase 1 PR #1345）
- 分支：`refactor/shared-test-support-compat-phase2-20261204`
- 本阶段新增：
  - `scripts/acceptance/check-postgres-suite-coverage.py`：自动发现仓库所有 `src/test/java`，识别 PostgreSQL 测试类，解析 backend-ci `-Dtest`，输出 MISSING / STALE。
  - `scripts/acceptance/tests/test_check_postgres_suite_coverage.py`：覆盖漏登记、陈旧引用、多命令、通配符和新增模块自动发现。
  - `doc/acceptance/POSTGRES_SUITE_COVERAGE_AUDIT_20261204.md`：中文验收说明与扫描边界。
- 本轮修正：初版扫描目录硬编码 5 个模块，存在漏扫风险；改为自动发现仓库全部 Java 测试目录。
- 安全边界：脚本只读源文件和 workflow，不连接数据库、不执行 SQL、不修改 workflow。
- 验收：本轮在隔离临时目录对当前脚本逻辑执行 Python unittest，5/5 PASS；这不是仓库 checkout 验收。真实仓库扫描 NOT_RUN，CI 执行仍 PENDING，不能标记整体 PASS。
- 本轮验证：5 项单测覆盖漏登记、陈旧引用、多命令解析、通配符和新模块自动发现，均通过。
- 最新后端 HEAD：`eda7fcb57a8a1b57bf89807294b8c1d51ed66610`。
- 下一步：在实际 checkout 执行审计，分类漏登记测试并核对 XML 执行报告。

- 新增生命周期审计发现：根 POM 定义 integration Profile + Failsafe（integration-test/verify），但 backend-ci PostgreSQL 命令显式使用 `-Dtest=...` 并执行 `test`，没有显式启用 Profile 或 `verify`。这是执行路径差异，不直接等于测试漏执行；需要 XML 报告确认实际执行引擎。
- 生命周期迁移尚未开始，禁止在对照验收前改动现有 CI 执行方式。
