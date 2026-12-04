# PostgreSQL 测试统一平台 Phase 3：Suite 覆盖审计

- 日期：2026-12-04
- 后端 PR：#1346（依赖 Phase 1 PR #1345）
- 分支：`refactor/shared-test-support-compat-phase2-20261204`
- 本阶段新增：
  - `scripts/acceptance/check-postgres-suite-coverage.py`：扫描 PostgreSQL 测试类并对比 backend-ci 显式 `-Dtest` 声明，输出 MISSING / STALE。
  - `scripts/acceptance/tests/test_check_postgres_suite_coverage.py`：标准库 unittest，覆盖漏登记、陈旧登记、多命令解析。
  - `doc/acceptance/POSTGRES_SUITE_COVERAGE_AUDIT_20261204.md`：中文验收说明与范围边界。
- 安全边界：脚本只读源文件和 workflow，不连接数据库、不执行 SQL、不修改 workflow。
- 后端本轮最新提交：`daadd7afbfee82266d85e9973fc36aecbab6b53f`。
- 验收：脚本与单测已提交；Python unittest、真实仓库扫描和 CI 执行均 NOT_RUN，不能标记 PASS。
- 下一步：在实际 checkout 执行审计，逐项分类漏登记测试，再补齐 CI suite 与 XML 报告核对。
