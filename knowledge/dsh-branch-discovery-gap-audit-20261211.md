# DSH 验收分支发现与漏扫专项审计（2026-12-11）

## 结论摘要

本轮发现至少两类需要修正的扫描完整性风险：

1. `scripts/acceptance_branch_scan.py` 已有 `record_branch_scan_failure` 失败关闭函数及对应单元测试，但 `discover()` 的 ahead/behind 计算异常和变更分类异常路径没有调用它。异常分支只写 warning/skipped，仓库可能仍保持 `scan_complete=true`，从而把不完整发现结果暴露给 DSH。
2. `classify_changes()` 把所有 `.github/**` 路径归入 docs；这会把 workflow 与 composite action 变更误判为 docs-only，导致没有验收任务。已在 PR #133 调整为仅将非 workflow/action 的 GitHub 元数据视为文档。

此外，扫描器仅扫描 `project-registry.yaml` 注册且本机存在的 checkout。远端存在分支但 registry 未登记、checkout 不存在或 fetch 失败时，不会成为可派发任务。必须核对操作者本机 registry、queue 和 DSH Profile，GitHub 远端分支列表不能代替本地运行态证据。

## 代码事实

- `fetch_all()` 使用 `refs/heads/*:refs/remotes/origin/*` 获取普通分支，并用 `refs/pull/*/head:refs/onevue/pull-requests/*` 获取 PR head。
- `list_remote_branches()` 统一普通分支与开放 PR head；同一 branch+SHA 会折叠，关闭 PR 不入队。
- 开放 PR 元数据会分页读取，每页 100 条；PR 元数据缺失/引用 SHA 不匹配时标记扫描不完整。
- 分支以 `main` 为基准计算 ahead/behind；ahead=0 跳过（已进入目标 main），behind>0 状态为 `WAITING_REBASE`。
- docs-only 分支跳过；test-only 分支会形成 acceptance task；生产代码分支形成 product task。
- 只有精确仓库、分支身份、完整 SHA 匹配的本地 Runner 结果可建立 PASS。
- `finalize_scan_report()` 会阻止扫描不完整仓库的所有任务派发；其他健康仓库可独立派发。
- Dispatcher 要求队列新鲜、仓库 scan_complete=true、behind=0、任务状态可执行、可信 Profile/branch map/origin/本地 branch/HEAD 全部匹配。

## 已修复并开放 PR 的扫描器缺口

- PR: https://github.com/jake1012wj/onevue-ops/pull/133
- Head branch: `fix/acceptance-scanner-partial-failure-20261211`
- Exact head SHA: `9ef95b1caca70601896493f03ba455287a5818e1`
- Base: `main` @ `bb0e113fa7ed452e093ad1d77c35fe7f40628503`
- Ahead/behind: 2 / 0
- Files: `scripts/acceptance_branch_scan.py`, `tests/test_acceptance_branch_scan.py`
- Change: ahead/behind 或 change classification 失败时调用 `record_branch_scan_failure`；workflow/action 变更归入可执行验收范围；新增 workflow 分类回归测试。
- Local Runner: `NOT_RUN`。
- Online CI: 当前查询该精确 SHA 的 push 与 pull_request workflow runs 均为空（查询时间点）；不代表通过或失败。
- Independent Review: `PENDING`。
- DSH live queue / live profile dispatch: `NOT_RUN`。
- 不得合并或部署，直到双轨及 DSH 真实运行态证据齐备。

## 远端分支抽样盘点

GitHub branch search 对 Backend/Admin 已返回至少前三页（每页最多 100）；Ops 已返回 152 个左右分支的前两页。此为远端分支名称发现，不是完整 SHA/运行态验收报告；尚未完成所有页的全量 SHA 级 compare。当前仅对高风险/代表性分支做 compare：

| 仓库 | 分支 | 相对 main 的 compare | 初步处置 |
|---|---|---:|---|
| Backend | `feat/bff-session-generation-fencing-20261210` | ahead 50 / behind 0 | **需要继续验收**；权限高风险，当前 branch head 需绑定 Local + Online CI + Redis/PG/Gateway 证据 |
| Backend | `fix/user-status-auth-version-outbox-20261210` | ahead 31 / behind 1 | **需要先 rebase，再验收**；用户状态撤权事务链 |
| Backend | `fix/self-password-change-auth-version-outbox-20261210` | ahead 3 / behind 1 | **需要先 rebase，再验收**；本人改密撤权 |
| Backend | `fix/auth-version-fail-closed-mfa-order-main-20261209` | ahead 2 / behind 186 | stale；先核对有效差异/功能契约，不直接派发旧 SHA |
| Backend | `feat/rbac-role-authorization-resource-tree-latest-main-20261207` | ahead 2 / behind 925 | stale；提取有效缺陷/测试，不整支合并或按旧 SHA 验收 |
| Backend | `fix/rbac-atomic-role-grants-20261207-v3` | ahead 1 / behind 990 | stale；检查差异是否已被 main 吸收，避免旧基线重复验收 |
| Backend | `test/auth-version-outbox-worker-pg-redis-it` | ahead 0 / behind 20 | ahead=0，已无独立提交待交付；测试覆盖是否已在 main 由 suite 核对，不重跑旧分支 |
| Admin | `feat/admin-permission-page-framework-20261209` | ahead 0 / behind 111 | ahead=0，旧分支没有独立提交；检查当前 main 上对应功能与测试，不验旧 SHA |
| Admin | `feat/rbac-unified-resource-catalog-20261207` | ahead 2 / behind 282 | stale；从当前 main 按功能契约提取，不整支 merge/cherry-pick |
| Ops | `fix/acceptance-scanner-incomplete-dispatch-regression-20261130` | ahead 2 / behind 1421 | stale；虽有独立提交，但需检查有效修复是否已进入 main，不能将旧分支作为当前验收基线 |
| Ops | `fix/acceptance-scan-pr-metadata-fail-closed-20261201` | ahead 0 / behind 1341 | ahead=0，旧分支无独立提交待交付 |
| Ops | `fix/acceptance-run-independent-suites-mainline-20261201` | ahead 2 / behind 1220 | stale；只提取仍缺失的测试/修复 |

说明：`ahead=0` 表示该分支没有 main 未包含的独立提交，不代表当前 main 功能已经完整验收；应检查 main 的当前 SHA 与公共 suite 证据。behind>0 的旧分支不得直接派发；先判定是否已被 main 吸收，再按最新 main 创建新分支。

## 下一批应进入验收的对象

优先级 P0：
1. Backend generation fencing 当前功能分支（ahead 50 / behind 0），但须先按功能拆分混合提交范围，不能整体 PR。
2. Backend 用户状态 Outbox 分支（ahead 31 / behind 1），rebase 后验收真实 PG 事务回滚、Outbox、authVersion 和提交后 Session 补偿。
3. Backend 自助改密 Outbox 分支（ahead 3 / behind 1），rebase 后验收密码更新、authVersion/Outbox 同事务和 Session revoke 补偿。

优先级 P1：
4. Admin 当前 main 上权限页面/统一资源目录实现及对应 API 合同；旧分支若 ahead=0，只对 main 精确 SHA 执行增量验收。
5. Backend RBAC role/resource tree 当前 main 实现，核对资源树读取、GLOBAL/TENANT、授权快照、事务原子性及调用位置注释。
6. Ops PR #133 的扫描器单测、workflow/action 分类、partial failure fail-closed 与真实 DSH queue 派发。

## 必须在用户本机完成的 DSH 核对

以下内容不在 GitHub 远端分支信息中，当前无法代替本机读取：
- `agent-v2/project/project-registry.yaml` 中实际登记的仓库和 checkout 路径；
- `agent-v2/tasks/acceptance-branch-queue.json` 的生成时间、repositories[].scan_complete、tasks、skipped、errors、history；
- `ops/logs/acceptance-branch-scan-*.json` 最近扫描报告；
- `~/.config/onevue/acceptance-profiles.json` 的 allowed_source_refs、branch_map、repo_path、固定 argv；
- DSH Driver 安装版本、Profile 重启时间和 live queue 消费结果。

建议本机执行：
```bash
python3 onevue-ops/scripts/acceptance_branch_scan.py --workspace /Users/davey/backserver --once
python3 -m unittest onevue-ops.tests.test_acceptance_branch_scan
```
随后逐项对当前队列的精确 task_id 执行 Dispatcher `--dry-run`，再按可信 Profile 执行 Local Runner。不要从 PR/commit 文本生成命令。

## 当前结论

- 已证实存在扫描器部分失败未关闭和 workflow 误归档为 docs-only 两个代码层问题；修复已在 PR #133。
- 已证实扫描器的发现边界依赖本机 registry/checkout/profile；未读取用户本机 queue/registry，不能断言之前 DSH 漏扫的具体分支名单。
- 已发现至少三个当前权限 P0 分支需要验收或先 rebase；另有大量历史分支应 stale/superseded，而非一律重跑。
- 本轮没有执行 Local Runner、Python 单测、DSH live queue、Maven、PostgreSQL、Redis 或 Gateway 验收。所有这些状态均为 `NOT_RUN`。
