# PostgreSQL 实际执行报告核验器 Phase 4（2026-12-04）

## 目标

Phase 3 的源码/CI selector 覆盖审计只能证明测试类被列入清单，不能证明 Surefire/Failsafe 实际执行。Phase 4 补充真实 XML 报告核验。

## 实现

后端 PR #1348： https://github.com/jake1012wj/onevue-webflux/pull/1348

- 新增 `check_postgres_execution_reports.py`，显式接收本次 Maven 运行的 Surefire/Failsafe 报告目录。
- 从 testcase classname 提取实际执行类，并与源码发现的 PostgreSQL IT 类集合对比。
- 统计 testcase、报告文件、失败、错误、跳过；缺报告、坏 XML、缺少 classname、空报告 fail-closed。
- `--strict` 在缺失类、失败、错误、跳过或空执行时返回非零。
- 不输出 XML 的失败正文、system-out/system-err 或测试数据。
- 不接入阻断 CI，待真实本地报告验证后再决定。

## 验收状态

| 项目 | 状态 |
|---|---|
| 独立临时目录 harness | PASS 9/9 |
| 仓库 exact-HEAD unittest | NOT_RUN |
| 真实 Surefire/Failsafe 报告对照 | NOT_RUN |
| 全量 PostgreSQL IT | NOT_RUN |
| Maven 编译、生产依赖树 | NOT_RUN |
| CI 阻断接入 | NOT_STARTED |

独立 harness 的 9/9 只验证本轮复现的解析逻辑和场景，不是仓库 exact-HEAD 验收。不得据此关闭 PostgreSQL 测试基础设施验收。

## 后续

1. 在本地 checkout 的 exact HEAD 运行两个 Python 测试模块。
2. 清理并隔离本次 Surefire/Failsafe 报告目录后执行全量 PostgreSQL IT。
3. 对照源码发现类、workflow selector、XML 实际执行类，输出缺失、跳过、失败、错误。
4. 验证报告目录与 SHA/命令/Runner 绑定后，再考虑接入本地统一验收脚本。
