# OneVue AI Studio / AI Dev 并行推进记录（2026-12-05 16:38 +0800）

## 本轮复核基线

本轮通过 GitHub 实际读取 PR 元数据、精确 HEAD、patch、Workflow Runs、Jobs 与 Artifacts。以下状态以 2026-12-05 16:38 +0800 可见结果为准；未执行本地命令，不把静态阅读当作运行验收。

## AI Studio / Admin 本地环境地址扫描

- PR #376 已 CLOSED / merged=false；不重开旧 PR。
- 新 PR #377：https://github.com/jake1012wj/onevue-admin/pull/377
- 分支：`fix/ai-local-scan-stale-result-guard-20261205`
- Base SHA：`bdb0af858a40d6c31109721f29f8584f7174e342`
- 当前 HEAD：`256965b54e3b8e8bd475b56031c4f64a08fc5c0b`
- 当前改动集中于 `src/pages/admin/AiLocalEnvironmentPanel.tsx`：通过 `targetsRef` 与 `updateTargets` 同步最新状态；扫描完成时比较目标 URL/version 与服务端 `targetVersion`；旧扫描不得覆盖较新的保存目标，且 stale 情况显示 warning 而非 ONLINE success。
- 复用 main 已有的竞态 Playwright 回归，不重复增加同类测试。
- exact-HEAD Run #2718（ID `47499769697`）COMPLETED / FAILURE：Typecheck and build FAILURE；AI Studio/video E2E 与 AI Dev isolation E2E SKIPPED；Job steps/logs 均不可见，Artifacts 0。
- 本地 TypeScript、ESLint、Vite build、Playwright：NOT_RUN；真实 Ollama/ComfyUI 扫描与认证 E2E：NOT_RUN。
- PR 保持 OPEN / Draft，不合并。

## AI Dev Backend Apply Intent / V274

- PR #1381 已 CLOSED / merged=false；后续改动从当前 main 重建。
- PR #1382：https://github.com/jake1012wj/onevue-webflux/pull/1382
- 分支：`fix/ai-dev-apply-intent-v274-incremental-20261205`
- Base SHA：`54433cd5ece97ae9d7d3a4ddc14c5d63a35c3b42`
- 当前 HEAD：`c9d2c766fc9a1731415261af54cf76be2c6ca5d2`
- V273 已经拥有 Stage receipt digest、Apply Intent/Outbox 表、状态/Git object format/conflict evidence 约束。V274 当前只用 `CREATE OR REPLACE FUNCTION` 加强三个既有 trigger function，不重复建表、加列或约束。
- Stage guard 绑定候选 ref/commit/tree 与 verified receipt digest；Apply Intent insert guard 校验 promotion、stage、parent 的授权快照；update guard 保护不可变字段及状态迁移。
- exact-HEAD Run #8491（ID `47500018828`）查询时 status=PENDING，Jobs API 返回空数组，Artifacts 尚无证据。不能标记 PASS。
- Maven/JUnit、Flyway 全迁移链、真实 PostgreSQL 约束/负向测试：NOT_RUN；PR 保持 OPEN / Draft。

## AI Dev Ops Worker Apply

- PR #104：https://github.com/jake1012wj/onevue-ops/pull/104
- 当前 HEAD：`5c2aebadf51b66d82e5c4f79904156404b8b810f`，Draft/open。
- Run #1214（ID `47498283140`）四项均 FAILURE：JSON schema、Python compile、Python unit tests、Bash deployment regression。Jobs API 的 steps/logs 均为空，Artifacts 0；main 基线存在同样失败模式，当前不能归因于源码，也不能当作通过。
- 新增过期相同身份/相同 digest 终态回执只读重放；过期新请求不得创建 reservation。handler-level regression 已在 patch 中。
- 本地 Python compile、unittest、JSON Schema、Bash、temporary-Git CAS acceptance：NOT_RUN。

## 共同验收与后续

- 三条产品改动 PR 均保持 Draft；未执行合并。
- CI 的失败状态、SKIPPED、PENDING、空 Jobs、无 Artifacts 均不是 PASS。
- 当前工作环境没有仓库 checkout；本地 Maven/JUnit/PostgreSQL、Python、TypeScript/ESLint/Vite/Playwright 均 NOT_RUN。
- 下一步优先恢复/定位 GitHub Actions Job steps 与日志可观测性；对 #1382 继续等 exact-HEAD Run #8491 的 Job 结果；对 #377 修复/解释 Typecheck-build failure 后再跑认证 E2E；对 #104 恢复可执行 Python/temporary-Git acceptance。
- AI Studio 媒体工作流与 AI Dev 开发工作台继续分离并行，不以一条线的 CI 故障阻断另一条线。
