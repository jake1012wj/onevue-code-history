# 双轨验收与 PR 开放分支验收决策（2026-12-11）

## 决策

OneVue 验收采用 Local Acceptance 与 Online CI Acceptance 双轨并行机制。两者各自独立执行、独立记录、互不阻塞、不可互相替代。在线 CI 未运行/不可用不阻断本地 Runner；本地 Runner 未运行不阻断在线 CI。是否要求双轨都 PASS，由具体项目/发布门禁明确声明。

## PR 分支门禁

每个 PR 必须以实际 head branch + 完整 40 位 head SHA 作为验收 identity，并绑定 base SHA、feature_key、suite_key。创建 PR 前/同时建立本地 Runner manifest；PR 打开后核对在线 CI run 的 head_sha 与 PR 当前 head SHA。分支落后则 WAITING_REBASE；PR 新提交产生新 SHA 后重新执行受影响的两轨任务。旧 SHA PASS 不得继承。PR 描述展示 Local、Online CI、Independent Review、Environment/Integration 四组状态。

## 结果语义

- Local PASS 只证明本地可信 Runner 在指定 SHA 上实际执行通过。
- Online CI PASS 只证明对应 workflow/job 在指定 SHA 上实际执行通过。
- 两者不能互相代替；未执行写 NOT_RUN，无法核验写 NOT_VERIFIED，排队/运行中写 PENDING。
- 双轨可并行；单轨失败/不可用不取消另一轨，也不阻断无依赖开发。明确要求双轨的发布门禁仍需两者各自满足。
- 高风险权限变更仍需独立安全/架构审查和真实 PostgreSQL、Redis、Gateway 等环境证据。

## 本轮基线观察（2026-12-11）

- Backend 当前开放 PR：查询结果为空。
- Backend main 最近可见 GitHub Actions push run：head SHA `6603c346ba8dd3b1f282d8a2dcff3d309d06327f`，run `48576470743`，结论 success；这是 main 的在线 CI 结果，不是任何 feature branch 或本地 Runner 证据。
- BFF generation 分支：`feat/bff-session-generation-fencing-20261210`，HEAD `eb997d2405ab288e0e15b4fcb2b20025876cf94e`；该 SHA 的 check-runs 查询为 0。0 check-runs 仅表示没有关联 check run，不能推断测试失败或通过。
- 该分支未受保护（GitHub branch API 返回 protected=false）；本规则提交不代表已配置 branch protection。
- 本轮没有执行 Local Runner、Maven/JUnit、PostgreSQL、Redis、Gateway 或部署验收。

## 适用原则

PR 开放分支验收要求针对候选 head SHA。不得为了获得 PR 编号而创建空 PR；只有存在可审查的、范围清晰且基于最新 main 的变更时才创建 PR。未经明确授权不合并、不部署。
