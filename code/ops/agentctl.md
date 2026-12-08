# onevue-ops：本地验收、受控交付与证据中心

- 仓库：jake1012wj/onevue-ops
- main SHA：036a99e2d81d7934b0d396855d65e529f571fb2a
- 主入口：agentctl
- 状态：SOURCE_RECONCILED（README、命令入口、验收 Runner、DSH 派发和证据政策已核对；本轮未运行 Python 测试）

## 产品定位

onevue-ops 是跨仓库的本地开发/验收控制工具和验收证据权威仓库。它不替代产品代码实现，不允许远端 CI 状态自动决定本地验收 PASS/FAIL。

## 命令能力

1. status：聚合 Backend、Frontend、Ops 分支状态、ahead/behind、改动文件、diffstat 和 worktree tree hash。
2. verify：按变更路径选择 T0/T1/T2 检查，支持 auto tier、缓存和 no-cache；检查命令必须来自仓库固定配置，不接受任意 shell 注入。
3. deliver：必须先通过 verify，显式指定 files 或 all，校验 worktree tree hash、Git 中间态、index、敏感信息、Conventional Commit、upstream；支持 dry-run、push、docs-sync、health-check。
4. docs-sync：以 onevue-doc/status.json 为基线，只更新受控 AUTO 标记块，并提供 --check 漂移检测。
5. receipt：按时间读取提交/推送/验收回执，不以 git log/status 拼凑交付状态。
6. workflow：列出并运行固定 health、backend-test、db-drill、api-smoke、release-check、release-mfa、deploy-ai-stack、restart-system、restart-auth、security-smoke、e2e-react、e2e-vben 等流程。
7. evidence：为固定 workflow 生成可审计报告；release 可要求 verify tier、E2E 和证据门槛。
8. acceptance-run：按 manifest 固定仓库 origin、branch、HEAD、base、checkout 和 argv 检查项，执行本地验收并写入证据目录。
9. DSH local dispatch：校验 scanner queue、仓库扫描完整性、refs allowlist、origin/branch/HEAD 和固定本地 profile 后派发独立验收任务；不同任务可并行，单任务失败不阻断其他仓库。

## 验收分级

| 层级 | 作用 |
|---|---|
| T0 | 单仓局部编译/构建 |
| T1 | 目标模块测试、前端构建和变更相关 E2E 解析/运行 |
| T2 | 后端全量、双端构建和环境变量可用时的完整 E2E |

缺少 E2E 凭据时必须返回 skipped/NOT_RUN，不得把跳过当作 PASS。缓存键必须绑定 worktree tree hash、tier 和检查配置。

## 证据目录与结果语义

验收证据保存在 docs/acceptance/evidence/<date>-<repo>-<branch>-<sha12>/，至少包括 report.md、commands.log、result.json 和原始日志。验收结果：

- PASS：所有声明的本地命令通过，仓库身份在执行前后未变化。
- FAIL：命令失败或执行期间 HEAD/worktree 身份漂移。
- NOT_RUN：缺少 Runner、命令、凭据或身份校验无法满足。
- SKIPPED：明确记录未运行的可选项，不得汇总为 PASS。

## 安全边界

- Runner 使用 argv，不通过 shell 拼接命令；checkout 路径必须在允许工作区内。
- 必须校验 origin、branch、HEAD 和 base SHA；执行后再次检查身份不变。
- deliver 必须显式选择提交文件，拒绝未选择文件混入 index、merge/rebase/cherry-pick 中间态和高置信度密钥。
- 不提交日志；日志可能包含本机路径或输出。
- DSH 队列只提供任务身份，不提供命令；命令、路径和仓库 refs allowlist 来自本机受信 profile。

## 当前限制

- docs-sync 只处理 README、02-feature-inventory 和 ModelSwitching 等指定 AUTO 标记块，其他段落仍需手工维护。
- docs-sync --check 依赖本地多个 checkout，不作为远端 CI 检查。
- E2E 凭据缺失时明确 NOT_RUN；不能因为 release workflow 其他任务成功而掩盖跳过项。
- 本地验收 Runner 是执行和证据写入器，不是测试目标；产品模块的 PASS 必须由精确 HEAD 的命令结果支持。

## 源码与测试

- README.md：命令、工作流和证据策略总览。
- scripts/local_acceptance_runner.py：本地 manifest 验收 Runner。
- scripts/local_acceptance_dispatch.py：DSH 队列本地派发。
- scripts/acceptance_branch_scan.py：分支扫描和身份发现。
- tests/test_agentctl.py、tests/test_local_acceptance_runner.py、tests/test_local_acceptance_dispatch.py、tests/test_acceptance_branch_scan.py 等。
- 证据政策：docs/acceptance/ACCEPTANCE_EVIDENCE_POLICY.md。

## 验收

Python unittest、py_compile、Runner 身份保护、路径逃逸、argv 安全、缺少凭据 NOT_RUN、HEAD 漂移 FAIL、并行任务隔离、证据目录完整性、receipt 和 docs-sync --check。当前本轮未运行 Python 测试，NOT_RUN。
