# OneVue AI Studio / AI Dev 并行推进记录（2026-12-05 18:45 +0800）

## 本轮开始时的精确验收复查

- Admin PR #377：HEAD `256965b54e3b8e8bd475b56031c4f64a08fc5c0b`，Run #2718（ID `47499769697`）COMPLETED / FAILURE；Build job FAILURE，AI Dev isolation E2E 与 AI Studio/video E2E 均 SKIPPED；Artifacts=0。当前不能区分源码错误与 runner 初始化故障，之前观察到该 job `runner_id=0`、`steps=[]`。
- Ops PR #104：HEAD `5c2aebadf51b66d82e5c4f79904156404b8b810f`，Run #1214（ID `47498283140`）COMPLETED / FAILURE；4 个 jobs FAILURE，Artifacts=0。历史记录显示 jobs 未获得 runner/steps。
- Backend PR #1382：HEAD `c9d2c766fc9a1731415261af54cf76be2c6ca5d2`，Run #8491（ID `47500018828`）PENDING，Jobs=0、Artifacts=0。
- Code History PR #11 保持 OPEN / Draft。

## Ops / AI Dev：签名边界已修复到 PR 分支

### 静态发现

`promotion_apply_receipt_from_cas()` 原先校验 CAS readback commit/tree 与 candidate commit/tree 一致，但最终 signer `sign_promotion_apply_response()` 仅校验 readbackVerified、OID 格式和 targetRef 安全。直接调用 signer 仍可对语义不一致的 APPLIED receipt 签名。

### 本轮代码变更

PR #104 分支 `feat/ai-dev-promotion-attempt-journal-20261205`：

- Worker commit：`eb855b58ed55610e7dad9b3ef2d436e73a921808`
  - signer 独立强制 `targetCommit == candidateCommit`。
  - signer 独立强制 `targetTree == candidateTree`。
  - 任一不一致均抛出 `INVALID_PROMOTION_RECEIPT`，不签发 HMAC。
- Tests commit：`eb0a18ff83ec1ce14a14fea3e4ca119e5d832661`
  - 新增 candidate commit mismatch 负向测试。
  - 新增 candidate tree mismatch 负向测试。
  - 修正合法签名正向 fixture，使 target commit/tree 与 candidate commit/tree 一致。
- 最新文件回读确认 worker blob `5413f213672d20ff49ac803bdd734bf258e404f2`，测试 blob `98eb228dfab870a06a706fb6a45c31c463a035cc`。

已在 PR #104 留下变更说明。Ops issue #105 的核心 Worker signer 缺口已落实到 PR 分支；Backend verifier 对应拒绝测试仍未完成，需确认 Backend 当前 receipt verifier 的职责与实现后再补，不以 Ops 自测替代。

### 新 HEAD 的 CI 结果

精确 HEAD `eb0a18ff83ec1ce14a14fea3e4ca119e5d832661` 触发 Run #1216（ID `47501199262`），COMPLETED / FAILURE：

- Bash deployment script regression：FAILURE
- Compile Python sources：FAILURE
- Python unit tests：FAILURE
- Validate JSON schemas：FAILURE
- Artifacts=0；Jobs 返回无可用 steps/logs。

因此本轮代码修复已提交并回读，但**运行验收仍失败/不可诊断**。本地 Python compile、unit tests、JSON Schema、Bash regression、temporary-Git CAS acceptance 均为 NOT_RUN。PR #104 保持 Draft，不合并。

## AI Studio / Admin

PR #377 当前仍 OPEN / Draft。Run #2718 失败且 E2E 跳过，无 artifacts；本地 TypeScript、ESLint、Vite build、Playwright 均 NOT_RUN。Admin issue #378 跟踪 runner assignment/job initialization 故障。本轮没有将 AI Studio 标记为完成，也没有与 AI Dev 混合菜单或代码范围。

## AI Dev / Backend

PR #1382 当前仍 OPEN / Draft；Run #8491 仍 PENDING、Jobs=0、Artifacts=0。改动仅涉及 V274 trigger-only migration 与 migration source test。Maven/JUnit、Flyway、PostgreSQL migration chain 和负向约束验收均 NOT_RUN。迁移真实验收前不扩展 Apply Dispatcher/APPLIED 状态写入，不合并。

## 当前结论与后续门槛

1. Ops signer 结构性缺口已修复并补两项负向测试，但 exact-head Actions FAILURE 且无 steps/artifacts，本地权威验收 NOT_RUN。
2. Admin 构建 Job 初始化/runner 分配问题仍未解决，E2E SKIPPED。
3. Backend migration CI 仍无 Job，数据库验收 NOT_RUN。
4. 三个产品 PR 均保持 OPEN / Draft，均未合并。
5. 后续优先恢复可诊断的 CI runner/job 执行环境；Ops 继续补 Backend verifier 对应测试并执行本地 compile/unit/schema/temp-Git 验收；Backend 完成 PostgreSQL/Flyway 迁移链验收；Admin 恢复 build 后再跑认证 E2E。


---

# OneVue AI Studio / AI Dev 并行推进补充（2026-12-05 19:10 +0800）

## Backend verifier 语义拒绝路径补测（独立于 V274）

静态检查 Backend main 中的 `AiDevWorkerPromotionApplyResponseVerifier.verifyStrict()` 已经强制：
- 回执 candidateCommit/candidateTree 与服务端 ExpectedBinding 一致；
- targetCommit == candidateCommit；
- targetTree == candidateTree；
- targetRef、expectedHead 与授权绑定一致。

因此没有重复修改生产 verifier。现有测试主要覆盖签名篡改、候选绑定错误和 targetTree 未重新签名篡改，缺少“签名本身有效但 readback commit/tree 语义矛盾”的直接用例。

为避免把 verifier 测试混进 V274 数据库迁移 PR，已从 Backend main `0ec3960de88df2740b2eca05925169b7afc6cccd` 创建独立分支：
`test/ai-dev-worker-apply-readback-equality-20261205`

- Commit：`52985775b2cbde7ded21770652951bd260eee5b7`
- 文件：`AiDevWorkerPromotionApplyResponseVerifierTest.java`
- 新增两项测试数据：先修改 targetCommit 或 targetTree，再用正确测试密钥重新签名，最后断言 verifier 拒绝。
- PR [#1383](https://github.com/jake1012wj/onevue-webflux/pull/1383) OPEN / Draft，单文件、测试专用；不与 PR #1382 的 V274 migration 混合。

精确 HEAD CI Run #8493（ID `47501586435`）目前 QUEUED：
- Unit tests：QUEUED
- PostgreSQL integration tests：QUEUED
- Alert adapter security smoke：QUEUED
- Artifacts：0（运行尚未完成）
- Maven/JUnit 本地验收：NOT_RUN

## 本轮重新核对的精确 HEAD / Actions

- Ops #104：HEAD `eb0a18ff83ec1ce14a14fea3e4ca119e5d832661`，Run #1216 仍 COMPLETED / FAILURE；四个 Job 均 FAILURE，steps/logs 不可用，Artifacts=0。
- Backend #1383：HEAD `52985775b2cbde7ded21770652951bd260eee5b7`，Run #8493 QUEUED；三个 jobs 已创建但尚未执行完成。
- Backend #1382：HEAD `c9d2c766fc9a1731415261af54cf76be2c6ca5d2`，Run #8491 仍 PENDING，Jobs=0。
- Admin #377：HEAD `256965b54e3b8e8bd475b56031c4f64a08fc5c0b`，Run #2718 FAILURE，E2E SKIPPED。

## 状态与边界

- Ops signer equality：代码和两项负向测试已提交；执行验收未通过/不可诊断，本地仍 NOT_RUN。
- Backend verifier equality：生产逻辑已有约束；新增两项有效 HMAC 语义不一致测试，CI 尚在排队，本地 NOT_RUN。
- Backend V274：数据库迁移验收仍 NOT_RUN。
- AI Studio/Admin：前端构建及 E2E 仍 NOT_RUN。
- PR #104、#1382、#1383、#377 均 OPEN / Draft，均未合并。


---

# OneVue AI Studio / AI Dev 并行推进补充（2026-12-05 19:30 +0800）

## Admin #377 已合并，但验收仍缺失

最新 GitHub PR 状态显示 Admin PR #377 已于 2026-12-05 08:56Z 合并，merge commit：
`d0e05fb6d0861d2199e4f38143ce57238eef49bd`

已重新读取 Admin main 的 `src/pages/admin/AiLocalEnvironmentPanel.tsx`，确认 stale-scan guard 已进入 main（`targetsRef` 与 STALE 处理均存在）。

但这不代表验收通过：
- 原 Run #2718 仍为 FAILURE；Build job 没有有效 runner/steps，AI Studio 与 AI Dev E2E 被 SKIPPED。
- merge commit 的 commit-runs 查询目前返回空数组，没有可见 post-merge CI。
- TypeScript、ESLint、Vite build、authenticated Playwright E2E 仍未在本地执行（NOT_RUN）。
- Admin Issue #378 已更新正文，纠正旧描述“PR #377 remains unmerged”，并要求为 main merge commit 提供新诊断 run、有效 runner/steps、build 结果、artifact 和 authenticated E2E。Issue 保持 OPEN。
- 已在 PR #377 留下 post-merge acceptance follow-up comment。

## AI Dev UI 分页/滚动静态审计

重新读取 Admin main 中 AI Dev 页面源文件：

- `AiDevWorkbenchPage.tsx`：发现 16 个 Ant Design Table；16/16 都配置了 pagination。长表格均设置 x/y scroll；各 section 的页面容器设置 `height: 100%; overflowY: auto; overflowX: hidden`。包括 proposal、审批历史/审计、runtime snapshot、验收追踪、Agent、Workflow、执行审计、Project、Session、Task 等表格。
- `AiDevDeliveryPage.tsx`：项目表配置分页与横向滚动；页面外层 `height: 100%; overflow: auto`。
- `AiDevOverviewPage.tsx`：无表格，外层页面支持纵向滚动。
- MCP、Plugin、Vector Store 配置页本次读取均未发现 Ant Design Table，不存在遗漏分页表格证据。
- 以上属于静态源码审计，不等于浏览器 UI 验收；桌面/窄屏滚动、分页交互仍 NOT_RUN。

## AI Studio 版本与资产分页静态核对

- `AiStudioVersionsPage.tsx` 使用服务端分页参数 `page/pageSize`，主表通过 `AdminTableFooter` 控制分页；主表的 Ant Design 内置 pagination 关闭是因为分页由 footer 控制，不是缺失分页。
- `AiStudioAssetsPage.tsx` 使用服务端分页状态和 gallery API 的 page/total；图像/视频分页独立。
- 这两项不应误报为“没有分页”。实际浏览器交互验收仍 NOT_RUN。

## Backend / Ops 当前精确状态

- Backend PR #1383 HEAD `52985775b2cbde7ded21770652951bd260eee5b7`，Run #8493（ID `47501586435`）仍 QUEUED；三个 jobs 已创建（Unit tests、PostgreSQL integration tests、Alert adapter security smoke），仍没有执行 steps/logs/artifacts。
- Backend PR #1382 HEAD `c9d2c766fc9a1731415261af54cf76be2c6ca5d2`，Run #8491 仍 PENDING，Jobs=0。
- Ops PR #104 HEAD `eb0a18ff83ec1ce14a14fea3e4ca119e5d832661`，Run #1216 FAILURE；四个 jobs 已结束 FAILURE，steps/logs 不可用，Artifacts=0。
- 本地 Admin/Backend/Ops 验收继续全部标为 NOT_RUN，未将静态检查冒充运行结果。

## PR / merge 状态

- Admin #377：MERGED（代码合入，不代表 acceptance passed）。
- Ops #104：OPEN / Draft / 未合并。
- Backend #1382：OPEN / Draft / 未合并。
- Backend #1383：OPEN / Draft / 未合并。
- Code History #11：OPEN / Draft。


---

# OneVue AI Studio / AI Dev 并行推进补充（2026-12-05 19:45 +0800）

## 最新验收状态复查

- Admin #377：确认 CLOSED / MERGED，merge commit `d0e05fb6d0861d2199e4f38143ce57238eef49bd`。PR 元数据仍保留 draft=true（已关闭合并），不可据此误判为未合并。main merge commit workflow 查询仍返回空数组；Issue #378 继续 OPEN 跟踪 post-merge build/E2E。
- Backend #1383：Run #8493（ID `47501586435`）仍 QUEUED；Unit tests、PostgreSQL integration tests、Alert adapter security smoke 三个 jobs 仍 queued，steps=null，没有日志或 artifacts。
- Backend #1382：Run #8491 仍 PENDING（此前 Jobs=0）；Maven/Flyway/PostgreSQL 全链路验收 NOT_RUN。
- Ops #104：Run #1216 FAILURE；Bash regression、Python compile、Python unit tests、JSON schema validation 四个 jobs 均 FAILURE，steps=null，Artifacts=0。无法从这些 job 记录推断具体源码失败原因，因为没有实际 steps/logs。

## Ops signer 边界测试继续加强

在 Ops PR #104 的同一分支追加测试提交：
- Commit `6d3015dd78602a80183bbd2da78e7674880358c0`
- 文件：`tests/test_ai_dev_worker.py`
- 新增 `test_applied_receipt_signer_rejects_invalid_object_ids_and_false_readback`
- 对 expectedHead、candidateCommit、candidateTree、targetCommit、targetTree 五个字段逐一注入非法 Git OID，要求 signer 返回 `INVALID_PROMOTION_RECEIPT`。
- 另验证 `readbackVerified=false` 必须被 signer 拒绝。
- 已重新读取 signer 生产代码，确认其对 APPLIED receipt 独立检查必需字段、OID 格式、safe targetRef、targetCommit=candidateCommit、targetTree=candidateTree 和 readbackVerified=true。
- 已复核既有测试：unsafe branch ref、缺少 readback、commit mismatch、tree mismatch 均有负向覆盖。
- PR #104 和 Issue #105 已追加评论，说明新增测试与验收缺口。
- exact commit 的 push workflow 查询返回空数组；本地 Python compile/unittest/JSON Schema/temp-Git CAS 仍 NOT_RUN。

## 合并门槛

- Admin #377：已合并，post-merge acceptance 未证实。
- Ops #104：OPEN / Draft / 未合并。
- Backend #1382：OPEN / Draft / 未合并。
- Backend #1383：OPEN / Draft / 未合并。
- Code History #11：OPEN / Draft。
- 本轮没有把静态测试代码新增当成测试通过，也没有合并任何仍缺少验收证据的 PR。


## Ops exact-head CI #1217 follow-up（19:47 +0800）

Ops PR #104 新 HEAD `6d3015dd78602a80183bbd2da78e7674880358c0` 已触发 Run #1217（ID `47502015117`），结果仍为 COMPLETED / FAILURE。四个 jobs（Bash deployment script regression、Compile Python sources、Validate JSON schemas、Python unit tests）全部 FAILURE；每个 job 的 `steps=null`、`logs_url=null`，Artifacts=0。故这次仍然没有实际步骤级验收证据，不能将其解释为新增测试代码本身失败，也不能解释为通过。PR #104 继续 OPEN / Draft。


---

# OneVue AI Dev / AI Studio 并行推进补充（2026-12-05 20:00 +0800）

## Ops CI workflow 静态审计与 Runner 问题跟踪

复核 PR #104 精确分支 `feat/ai-dev-promotion-attempt-journal-20261205` 的 `.github/workflows/ci.yml`：
- PR 分支 schema job 已显式加入 Worker v2 promotion apply request schema 校验。
- PR 分支 schema job 已显式加入 Worker v2 promotion apply response schema 校验。
- 生产 Worker signer 和负向测试均在该分支。
- Ops main 的 CI workflow 仍没有 apply-v2 response schema 校验；该差异属于 PR #104 的预期变更，不能误判为 PR 分支遗漏。

针对 runner 初始化失败新建 Ops Issue #106：
`https://github.com/jake1012wj/onevue-ops/issues/106`
- Run #1216、#1217 四 jobs 全 FAILURE，但都没有 steps/logs/artifacts。
- Run #1217 job log API 返回 BlobNotFound。
- 要求诊断 hosted runner 分配、提供非零 runner 和真实步骤日志，再对 exact HEAD 重跑。
- PR #104 已留言关联 Issue #106，继续 OPEN / Draft。

## Backend 当前队列状态

- PR #1383 Run #8493：Unit tests、PostgreSQL integration、Alert adapter security smoke 三 jobs 仍 QUEUED，steps=null。
- PR #1382 Run #8491：PENDING，Jobs=0。
- Backend/Maven/JUnit/Flyway/PostgreSQL 本地验收仍 NOT_RUN。
- 不通过重复 rerun 伪造验收进度；需要有效 runner 执行或本地权威验收环境。

## 重要验收边界

- Ops PR #104：HEAD `6d3015dd78602a80183bbd2da78e7674880358c0`，Run #1217 FAILURE，但无执行步骤；不能归因源码或判定通过。
- Admin PR #377：已合并；post-merge workflow evidence 仍缺。
- 本轮没有合并任何新的 PR。
- 本地 Ops Python compile/unittest/JSON Schema/temp-Git CAS、Backend Maven/JUnit/PostgreSQL、Admin typecheck/build/E2E 全部 NOT_RUN。


---

# Worker Apply receipt contract hardening（2026-12-05 20:15 +0800）

## 本轮代码变更

Ops PR #104 分支 `feat/ai-dev-promotion-attempt-journal-20261205`：
- Worker signer 改为对 APPLIED / CONFLICT / UNKNOWN 三种回执执行精确字段集合校验，与 Backend `AiDevWorkerPromotionApplyResponseVerifier` 的严格字段契约对齐。
- CONFLICT 要求有效 full Git OID expectedHead、安全 fully-qualified targetRef、非空且 bounded 的 reason。
- UNKNOWN 要求非空、去首尾空白、无控制字符且不超过 2048 字符的 reason。
- 三种 outcome 均拒绝未定义字段；协议版本必须是整数 2（拒绝 2.0）。
- 新增测试覆盖有效 CONFLICT/UNKNOWN、额外字段、非法 OID/ref、reason 空值/控制字符、浮点协议版本和 APPLIED 额外字段。

Commits:
- Worker signer: `616fb591ec5c8d4144c244b8043515fc6fa5b203`
- Tests: `ef9aaedb62dae4c984bfff14c83e41d9333eb8ac`

## Exact-head CI evidence

- Run #1218: `47502427968`, conclusion FAILURE.
- Four jobs all FAILURE, but each has `steps=null`, `logs_url=null`; no executable-step evidence.
- Same pre-step failure pattern as #1216/#1217; tracked in Ops Issue #106.
- Do not attribute this failure to code and do not mark acceptance PASS.

## Acceptance state

- Static source review completed for Worker signer and Backend verifier field contract.
- Local Python compile/unittest/temp-Git CAS acceptance: NOT_RUN.
- Hosted exact-head run #1218: FAILURE with no steps/logs; effective execution result unavailable.
- PR #104 remains OPEN / Draft, not merged.
- Backend PR #1383 still requires actual Unit/PostgreSQL/security jobs.


---

# OneVue AI Dev / AI Studio 并行推进补充（2026-12-05 17:06 +0800）

## Backend：V274 与 verifier 测试已进入 main，但验收仍未通过

重新查询 GitHub PR 元数据，发现此前记录已过期：

- Backend PR #1382 已 CLOSED / MERGED，merge commit：`0ec3960de88df2740b2eca05925169b7afc6cccd`。
- Backend PR #1383 已 CLOSED / MERGED，merge commit：`e13ef6e1a96b6734bfb574ad7394312a1ab69c71`。
- #1382 的变更是 V274 trigger-function-only migration；静态 patch 显示其仅替换三个既有 trigger function，并增加 V273/V274 migration source tests，未重复创建表/列/约束。
- #1383 是 verifier test-only 变更，新增两个“有效 HMAC 但 targetCommit/targetTree 与 candidate 不一致”的拒绝测试。

### 合并后验收证据

- #1382 原 PR run #8491（ID `47500018828`）仍 QUEUED；三个 jobs 均 QUEUED、steps=null、无 artifacts。
- #1383 原 PR run #8493（ID `47501586435`）仍 QUEUED；三个 jobs 均 QUEUED、steps=null、无 artifacts。
- #1382 merge commit push run #8492（ID `47501550424`）已 CANCELLED。
- #1383 merge commit push run #8494（ID `47502325307`）显示 PENDING，但 Jobs API 返回空数组、Artifacts=0，暂时没有可执行步骤证据。
- Maven/JUnit、Flyway migration chain、PostgreSQL integration 仍未在本地执行（NOT_RUN）。

因此：这两个 PR 已合并是事实；但 migration 与 verifier acceptance 不能标记 PASS。需要补跑有效的 main-commit CI 与本地 PostgreSQL/Flyway/Maven 验收。当前不得仅凭 merge 状态推进 Apply Dispatcher 或 APPLIED persistence。

## Admin / AI Studio：合并后 Build 失败且无可诊断步骤

- PR #377 仍为 MERGED，merge commit `d0e05fb6d0861d2199e4f38143ce57238eef49bd`。
- merge commit push run #2719（ID `47501675965`）COMPLETED / FAILURE。
- Typecheck and build job FAILURE，但 Steps API 返回空数组；无 artifacts。
- Authenticated AI Studio/video E2E 与 AI Dev isolation E2E 均 SKIPPED。
- Issue #378 继续 OPEN；TypeScript/ESLint/Vite build/Playwright 本地验收均 NOT_RUN。

AI Dev Workbench 表格分页/滚动此前静态审计结果继续有效，但浏览器交互验收仍 NOT_RUN。AI Studio 与 AI Dev 功能边界保持独立。

## Ops / Worker：PR #104 最新 HEAD 与 CI

重新读取 PR 元数据，当前 PR #104 仍 OPEN / Draft，未合并；当前 HEAD 已更新为：
`ef9aaedb62dae4c984bfff14c83e41d9333eb8ac`

- 最新 Run #1218（ID `47502427968`）COMPLETED / FAILURE。
- Compile Python、Bash regression、Python unit tests、JSON Schema 四 jobs 全部 FAILURE。
- 所有 jobs 的 steps=null、logs_url=null；Artifacts=0。
- Steps API 对至少一个 job 返回空数组；无法归因到代码或测试步骤。
- Issue #106 OPEN，继续跟踪 runner/job 初始化故障。
- PR #104 中已补充 signer 对 APPLIED/CONFLICT/UNKNOWN 的严格字段集合、OID/ref/reason/protocol version 校验及对应负向测试；CI 仍未提供实际执行证据。
- 本地 Python compile/unittest/JSON Schema/Bash/temp-Git CAS acceptance 均 NOT_RUN。

## 本轮状态纠正与执行门槛

1. Backend #1382/#1383 已合并，不再记录为 OPEN；但两者的验收仍未通过或不可诊断。
2. Admin #377 已合并；post-merge run #2719 FAILURE、Build steps 缺失、E2E SKIPPED。
3. Ops #104 保持 OPEN / Draft；最新 HEAD 是 `ef9aaedb62dae4c984bfff14c83e41d9333eb8ac`，Run #1218 仍无 steps/logs/artifacts。
4. 本轮没有执行本地 Maven、PostgreSQL、Python、JSON Schema、Bash、TypeScript、ESLint、Vite 或 Playwright；全部保持 NOT_RUN。
5. 下一步优先取得 Backend merge-commit 有效 CI 执行证据，恢复 Admin build/E2E 与 Ops runner 执行；同时静态审查 V274 与当前 V273/Stage migration 的触发器及状态机一致性。禁止将合并、静态检查或无 steps 的 workflow failure 等同于验收通过。


---

# 并行推进补充（2026-12-05 17:20 +0800）— 最新状态复核与 Worker 安全边界核对

## PR 状态复核（GitHub 元数据）

- Backend #1382：CLOSED / MERGED，merge commit `0ec3960de88df2740b2eca05925169b7afc6cccd`。
- Backend #1383：CLOSED / MERGED，merge commit `e13ef6e1a96b6734bfb574ad7394312a1ab69c71`。
- Admin #377：CLOSED / MERGED，merge commit `d0e05fb6d0861d2199e4f38143ce57238eef49bd`。
- Ops #104：OPEN / Draft / merged=false；head `ef9aaedb62dae4c984bfff14c83e41d9333eb8ac`。API 返回 merge_commit_sha 字段但 merged=false，不能据此宣称合并。

## 最新 workflow 证据复核

### Ops #104 exact head
Run #1218 / ID `47502427968` COMPLETED FAILURE：
- Compile Python sources：FAILURE
- Bash deployment script regression：FAILURE
- Python unit tests：FAILURE
- Validate JSON schemas：FAILURE
- 四个 Job 均 `steps=null`、`logs_url=null`；Artifacts=0。
- 没有步骤和日志，不把这些标成源码失败，也不标 PASS。

### Backend
- V274 merge commit push Run #8492（ID `47501550424`）CANCELLED。
- verifier test merge commit push Run #8494（ID `47502325307`）仍 PENDING；Jobs API=[]、Artifacts=0。
- Backend PR runs #8491/#8493 未提供可执行测试证据。Maven/Flyway/PostgreSQL local acceptance NOT_RUN。

### Admin
- PR #377 merge commit Run #2719（ID `47501675965`）COMPLETED FAILURE。
- Typecheck/build FAILURE，steps=null、logs_url=null；Studio E2E 与 AI Dev isolation E2E SKIPPED；Artifacts=0。
- 本地 TS/ESLint/Vite/Playwright NOT_RUN。

## Ops Worker signer 独立源码复核

读取 PR #104 分支 `ai_dev_worker.py` 与测试文件：
- `promotion_apply_receipt_from_cas()` 要求 CAS terminal state 为 `REF_PROMOTED_READBACK_VERIFIED`，并要求 observed commit/tree 等于 candidate commit/tree。
- `sign_promotion_apply_response()` 再次独立检查 APPLIED 精确字段集合、readbackVerified=true、五个完整 Git OID、安全 targetRef、targetCommit==candidateCommit、targetTree==candidateTree。
- 测试文件包含 commit mismatch、tree mismatch、五个 OID 格式错误、false readback 等拒绝用例。
- 这解决了 Issue #105 中原先指出的 signer 语义缺口（在 PR #104 分支源码层面）；Issue #105 不关闭，因为 PR 未合并且 Python/schema/temp-Git acceptance 未执行。

## AI Dev 产品能力缺口提醒

Ops main Worker 的当前 `SUPPORTED_OPERATIONS` 仍仅列出 workspace inspect/list/read/snapshot/applyPatch/git.diff；专用 TEST_EXECUTION Runner 不是已实现能力。既有 Issue #33 明确要求独立授权、固定命令 allowlist、HEAD/任务/配置快照绑定、资源限制和签名执行证据。不得将 promotion-apply 或 patch-apply 能力误当成测试执行 Runner。

## 当前执行门槛

- 本轮未运行本地 Python compile/unittest、JSON Schema、Bash/temp-Git、Maven/JUnit、Flyway/PostgreSQL、TS/ESLint/Vite/Playwright。
- 所有本地验收保持 NOT_RUN。
- PR #104 保持 Draft；不因签名器静态审计通过而合并。
- 后续独立推进 AI Dev Delivery UI（Issue #287）和 TEST_EXECUTION Runner（Issue #33），不等待 Hosted Actions，但仍需真实本地验收。


## AI Dev Delivery UI 静态复核（2026-12-05 17:24 +0800）

- Admin main AiDevDeliveryPage.tsx 当前 SHA 2a9b5744b21c264a6f2c343ea308e37a8c0db886。
- 页面已具备项目列表、服务端 Git connection status 查询、请求序号防止过期响应覆盖、错误/未配置/未启用状态、分页（10/20/50）、横向表格滚动及页面纵向滚动。
- aiDevWorkbench.ts SHA c2240ec96cf565b9ce3dd1828451656a945b70ea 对连接状态响应执行 projectId/state/providerAuthorized/repositoryConfigured 一致性校验；不符合契约则停止展示远端数据。
- 页面明确说明 repositoryUrl/defaultBranch 仅是项目元数据；Provider 授权未启用时分支、Commit、PR 查询保持禁用。当前无远端 Git 交付查询 UI/API，未展示虚构数据。
- 因此 Issue #287 仍是未完成能力，而不是当前页面存在已证明的安全漏洞。本轮没有凭空增加远端查询按钮或伪造分支数据。后续先检查 Backend 是否提供 tenant/project-scoped read-only provider API，再实现真实数据表与空/错误态；所有写操作仍需审批与审计。
- 这是静态源码审计；浏览器布局、分页交互、窄屏和后端权限隔离验收均 NOT_RUN。


# Cross-repository contract clarification (2026-12-05 17:34 +0800)

## Ops promotion apply is not TEST_EXECUTION

- Ops PR #104 changed files are limited to `.github/workflows/ci.yml`, `ai_dev_worker.py`, two promotion-apply v2 schemas, and `tests/test_ai_dev_worker.py`.
- PR #104 implements a signed Git promotion/CAS boundary on its feature branch. It is OPEN / Draft / merged=false at exact HEAD `ef9aaedb62dae4c984bfff14c83e41d9333eb8ac`.
- Ops main `ai_dev_worker.py` SHA `2609c15c36852972b85e806a7f73dc95a3339138` still declares `PROTOCOL_VERSION = 1` and `SUPPORTED_OPERATIONS` only for workspace inspect/list/read/snapshot/applyPatch and git.diff. Promotion apply from PR #104 is not on main.
- Issue #33 TEST_EXECUTION Runner is a separate capability, not implemented by promotion apply. It requires separate approval/grant, exact task+HEAD+profile+command digest binding, allowlisted executable/arguments, workspace/environment/resource confinement, cancellation, and signed process exit/log/report evidence. Comment added to Issue #33 to prevent scope conflation.
- Backend Issue #1377 was updated: PR #104 does not complete Backend durable apply intent/outbox, authenticated transport, independent trusted target HEAD/tree readback, or narrow APPLIED persistence. Keep V255 fail-closed and grant issuer success-path tests blocked until the end-to-end chain is accepted.

## Admin AI Dev Delivery status clarification

- Main `AiDevDeliveryPage.tsx` SHA `2a9b5744b21c264a6f2c343ea308e37a8c0db886` currently has project listing, metadata-only repository/default-branch display, per-project backend connection status, stale-request suppression, explicit unavailable/error states, pagination 10/20/50 and page scrolling.
- No branch/commit/PR query API or data source was established by this slice; remote delivery data remains disabled, which is safer than fabricating data. Issue #287 updated with this contract and outstanding backend dependency.
- Browser, narrow-screen, API authorization and local frontend acceptance remain NOT_RUN.

## Exact latest CI evidence retained

- Ops #104 exact HEAD Run #1218: four FAILURE jobs; no job steps/logs/artifacts. Not attributable to source; not PASS.
- Backend verifier merge push Run #8494: PENDING; Jobs API empty; artifacts empty.
- Admin #377 merge push Run #2719: Typecheck/build FAILURE, both authenticated E2E jobs SKIPPED, no job steps/artifacts.
- Local Ops Python/schema/temp-Git, Backend Maven/Flyway/PostgreSQL and Admin TS/ESLint/Vite/Playwright all NOT_RUN.


# TEST_EXECUTION source-of-truth correction and paired audit (2026-12-05 17:52 +0800)

## Correction: implementation exists, acceptance does not

The earlier statement that TEST_EXECUTION Runner was not implemented was too broad and is superseded by this exact source reconciliation.

- Backend PR #1022 is CLOSED / MERGED at `978ae79230fc09f9e0f116750f03b079020288c1`. It adds deployment-gated dispatch configuration/controller/service, a strict no-shell Backend→Ops process transport, request HMAC signing, registered Runner identity binding, atomic APPROVED→DISPATCHED claim, and V232 privileged dispatch permission. The PR body explicitly says NOT ACCEPTED / NOT ENABLED pending exact-head Maven/JUnit, V231/V232 PostgreSQL, Ops Python, real Linux bubblewrap and paired HMAC/evidence acceptance.
- Ops main has a separate `ai_dev_test_runner.py`, blob SHA `efc9d9ef10ceb6572a0a88bde5437fab50eb6b55`, and `tests/test_ai_dev_test_runner.py`, blob SHA `89c8a6f414240226fffc667dae7bae956a639776`. This separation is intentional: `test.execute` is not added to the generic workspace `ai_dev_worker.py` operation allowlist.
- Ops PR #71 is CLOSED / MERGED at `29c412846361c12e26e122e5cc5468dce4c7ef85`; it adds protocol-v2 signed per-test PASS/FAIL/SKIPPED outcomes, rejects missing/duplicate/mismatched test outcomes and rejects an all-skipped suite as overall PASS. Request and grant remain protocol v1; result is protocol v2 with a separate HMAC domain.
- Ops PR #104 remains OPEN / Draft / unmerged and is a distinct Git Promotion Apply CAS feature. Do not conflate it with TEST_EXECUTION.

## Static source audit (not execution acceptance)

- Ops Runner has one fixed `python-unittest` profile, fixed `/usr/bin/python3`, disposable registered workspace requirement, exact clean HEAD check, separate request/grant/result HMAC domains, one-use SQLite grant consumption, no unsandboxed fallback, bubblewrap `--unshare-net` and `--unshare-pid`, bounded output/runtime and OS resource limits.
- Per-test outcomes come from a trusted in-sandbox `unittest.TestResult` harness written to a structured result file; project stdout is not parsed as evidence. Output digest covers the full stream while only a bounded prefix is retained. All-skipped and zero-test outcomes cannot PASS.
- Backend verifier requires protocolVersion 2, exact registered Runner identity and task/project/workspace/HEAD/profile binding, validates signed per-test outcomes and rejects PASS for nonzero exit, zero tests, no PASS case, any FAIL case, or truncated output.
- Backend dispatch claims the persisted grant before launching the process, validates stored grant digest/provenance and Runner registration, verifies the signed result, then transactionally consumes the DISPATCHED grant and stores immutable evidence. Ambiguous failures remain DISPATCHED with an OUTCOME_UNKNOWN audit event; no automatic replay.
- These are static code observations only. They do not establish bubblewrap behavior, process isolation, DB transaction semantics under concurrency, or cross-language runtime interoperability.

## Exact acceptance evidence rechecked

- Backend #1022 merge commit push run #6378 (`46146352036`) is CANCELLED; Jobs API returned no jobs and artifacts are empty.
- Ops paired main commit `c785c3bf9b01ea67909fdf92d42509a371dbcc62` run #299 (`46144071193`) is FAILURE across three jobs; every job has `steps=null`, `logs_url=null`; artifacts=0. No test commands can be inferred to have run.
- Ops PR #71 exact merge-head push run #924 (`46780046224`) is CANCELLED.
- Local Python compile/unit, Linux bubblewrap exit-0/exit-nonzero/timeout/resource tests, Backend Maven/JUnit, Flyway V231/V232, PostgreSQL, cross-language HMAC and live paired evidence ingestion remain NOT_RUN.

## Remaining AI Dev execution/evidence work

1. Keep dispatch/trust/Runner gates disabled until exact paired acceptance is produced.
2. Implement ACCEPTANCE_ANALYSIS as a separate deterministic evidence consumer: bind evidence to exact repository/ref/SHA, consume trusted Runner report and review artifacts, preserve PASS/FAIL/NOT_RUN, and never mutate TaskStatus.
3. Add a reviewed server-side mapping from TEST_DESIGN acceptance criteria to signed Runner test IDs. A Runner PASS for arbitrary test identifiers must not automatically satisfy a plan criterion.
4. Define operator-approved recovery for grants stranded in DISPATCHED/OUTCOME_UNKNOWN after process loss; do not auto-replay or issue another grant while ambiguity remains.
5. Expand beyond the only supported `python-unittest` profile only through separate fixed reviewed profiles and matching sandbox acceptance; no model-provided shell or command.

Issue updates: Backend #975 and #1023, Ops #33 now record the corrected source truth and exact CI/NOT_RUN boundary. No PR was merged and no acceptance was marked PASS in this pass.


## Additional verifier semantic hardening finding — 2026-12-05

Static inspection of Backend `AiDevTestExecutionResultVerifier.verify()` (source SHA `84a5e83f43e332ed5fab52bb86e88b839e6de338`) found an asymmetry: overall PASS is tightly constrained (zero exit, positive tests, at least one PASS case, no FAIL case, non-truncated output), while overall FAIL currently requires only a nonzero exit code. The trusted Ops Runner emits FAIL for a failed test suite or all-skipped suite, but the verifier would also accept a signed FAIL report with PASS+SKIPPED cases and no FAIL case. This is a defense-in-depth semantic gap, not a demonstrated runtime exploit or test failure.

Recommended narrow fix: for overall FAIL, require nonzero exit and either at least one per-test FAIL or no PASS cases (the all-SKIPPED fail-closed case); add signed verifier regressions for all-SKIPPED/FAIL accepted, PASS+SKIPPED/FAIL rejected, PASS-only/FAIL rejected, and all-SKIPPED/PASS rejected. Tracked in Backend Issue #1023. No source change or test execution was performed in this pass; Maven/JUnit/PostgreSQL and paired Runner acceptance remain NOT_RUN.


# Verifier hardening implementation and fresh acceptance status (2026-12-05 18:06 +0800)

## Backend PR #1384

- Created Draft PR https://github.com/jake1012wj/onevue-webflux/pull/1384 from `fix/test-execution-result-fail-semantics-20261205`.
- Exact head `0278d97546d3fda12ad05dddc21438b072fa50e3`; two changed files: `AiDevTestExecutionResultVerifier.java` and `AiDevTestExecutionResultVerifierTest.java`.
- Verifier now rejects an overall signed FAIL report with nonzero exit when per-test outcomes contain PASS but no FAIL. It continues to accept all-SKIPPED/FAIL with nonzero exit as fail-closed and rejects all-SKIPPED/PASS. Added signed-report regression coverage for all four combinations.
- Patch was independently re-read and matches the intended one-condition change plus the four-case regression test. This is source/patch verification only; no Java test was run here.
- PR #1384 workflow Run #8495 ID `47503502804` is QUEUED. Three jobs (PostgreSQL integration, Unit tests, Alert adapter security smoke) are QUEUED, with `steps=null`, `logs_url=null`, artifacts=0. No PASS/FAIL conclusion yet; do not merge while checks are queued or acceptance missing.
- Local Maven/JUnit/PostgreSQL remains NOT_RUN. TEST_EXECUTION dispatch remains disabled.

## AI Studio post-merge acceptance refresh

- Admin PR #377 remains CLOSED/MERGED at `d0e05fb6d0861d2199e4f38143ce57238eef49bd`; no reversal of merge status.
- Issue #378 remains OPEN. Latest recorded post-merge run #2719 had Typecheck/build FAILURE, AI Studio and AI Dev isolation E2E SKIPPED, no steps/artifacts. Local TypeScript/ESLint/Vite/Playwright remain NOT_RUN.
- Added a fresh status comment to Issue #378; no new Admin code was merged in this pass.


## Follow-up verification — 2026-12-05 (PR #1384)

- Re-fetched PR #1384: still OPEN, Draft, unmerged, exact HEAD `0278d97546d3fda12ad05dddc21438b072fa50e3`; GitHub reports mergeable metadata true, which is not an acceptance result.
- Re-fetched backend-ci Run #8495 (`47503502804`): still QUEUED. PostgreSQL integration tests, Unit tests and Alert adapter security smoke are all QUEUED; each has `steps=null`, `logs_url=null`; artifacts=0.
- Re-read the complete test file and patch. The new regression uses valid re-signed reports and covers all-SKIPPED/FAIL accepted, PASS+SKIPPED/FAIL rejected, PASS-only/FAIL rejected, and all-SKIPPED/PASS rejected. This is static review only; Java/JUnit was not executed.
- Updated Backend Issue #1023 with this exact queue/no-evidence snapshot. Do not rerun the same queued workflow blindly, do not merge PR #1384, and keep TEST_EXECUTION dispatch disabled until paired acceptance is complete.
- Current acceptance remains: Maven/JUnit/PostgreSQL NOT_RUN locally; Ops Python and real Linux bubblewrap paired acceptance NOT_RUN; Backend↔Ops end-to-end HMAC/identity/grant/evidence persistence NOT_RUN.


## ACCEPTANCE_ANALYSIS source reconciliation — 2026-12-05 (main source audit)

- Corrected stale Issue #975 wording: ACCEPTANCE_ANALYSIS already has a gated first vertical slice on Backend main; do not report it as wholly unimplemented.
- Source files: `AcceptanceAnalysisReceiptController.java` (feature-property gate + task read/write authorities), `AcceptanceAnalysisReceiptService.java` (tenant/task-scoped persisted plan/design/Runner evidence load, signed report verification, immutable versioned receipt), `AcceptanceDesignCoverageResolver.java` (accepted current-plan criterion -> test-case -> execution-selector mapping), `AcceptanceEvidenceEvaluator.java` (deterministic PASS/FAIL/NOT_RUN, no TaskStatus mutation).
- Existing focused tests include evaluator/resolver unit tests and PostgreSQL receipt integration suites. Their presence does not prove execution; exact Maven/JUnit/PostgreSQL acceptance remains NOT_RUN in this session.
- Feature gate `onevue.ai-dev.acceptance-analysis.enabled=true` is required; source audit does not prove any deployment enables it or that authenticated API acceptance passed.
- Potential provenance gap to resolve before claiming the full repository/ref/SHA contract: current verified runner evidence binds tenant/task/project/workspace/profile/runner and exact commit SHA, but receipt source fields do not independently persist a canonical repository identity + ref pair. Confirm whether project/workspace identity is sufficient or add immutable repository/ref provenance.
- Backend Issue #975 updated with this corrected source status. TEST_EXECUTION dispatch remains disabled pending exact paired Backend/Ops/Linux bubblewrap acceptance.


## AI Dev Delivery backend route audit — 2026-12-05

- Backend `ProjectController` already defines tenant-protected read-only route shapes for `/git/connection`, `/git/branches`, `/git/commits`, and `/git/pull-requests`. Branch/commit/PR endpoints are intentionally disabled through `gitQueryDisabled`, returning 409 after validating bounded pagination and tenant-scoped project existence.
- `ProjectService` returns only local repository metadata and hardcodes providerAuthorized=false; no provider credentials, adapter or remote API call exists in the audited classes. `GitReadOnlyPageRequest` enforces limit 1..100 and cursor length <=1024 with a restricted alphabet.
- Admin `AiDevDeliveryPage` only calls projects + connection status and explicitly shows provider-not-enabled; `aiDevWorkbench.ts` rejects inconsistent or unexpectedly authorized responses. This is correct fail-closed behavior; no frontend mock data should be added.
- Backend Issue #287 updated with this source contract and next slice: tenant/project-scoped provider authorization reference + read-only provider port/adapter, preserving bounded pagination and explicit error states. Writes remain disabled. Maven/API authorization/real provider acceptance NOT_RUN.

## TEST_EXECUTION provenance follow-up — 2026-12-05

- Correction: the earlier suspicion that ACCEPTANCE_ANALYSIS failed to bind TEST_EXECUTION evidence to the exact runtime snapshot version is not a confirmed defect. V229 enforces composite `(tenant_id, task_id, snapshot_version)` foreign keys for both evidence and grants against the unique immutable snapshot triple. The service not repeating that comparison in Java is not a bypass by itself.
- Further source audit: V246 binds grant/evidence to exact proposal + patch-apply attempt + workspace + after_head; V251 requires the exact attempt to be APPLIED before new grant/evidence inserts. V255 blocks generic APPLIED transitions until trusted Worker receipt verification and independent repository HEAD/tree readback are implemented. Ops PR #104 does not close this Backend gate.
- Confirmed remaining provenance gap: canonical repository identity and target ref are not frozen and propagated through workspace binding -> patch attempt -> signed Runner request/result -> TEST_EXECUTION evidence -> acceptance receipt. Current records carry project/workspace and exact commit SHA; the promotion receipt service receives a server-selected targetRef, but that is not retained in TEST_EXECUTION evidence/receipt. Add immutable repo/ref provenance and use the frozen values for historical evidence, not mutable project metadata.
- Backend Issue #975 updated with this correction and the precise repo/ref propagation requirement. This is static source/migration audit only; Maven/JUnit/Flyway/PostgreSQL/Runner acceptance remains NOT_RUN.

## Immutable repository/ref provenance contract — 2026-12-05

- Backend Draft PR #1385: https://github.com/jake1012wj/onevue-webflux/pull/1385
- Branch `design/ai-dev-repository-ref-provenance-20261205`; exact HEAD `de642cdc5811d78d1988032605fb3ca079df74ef`.
- Added `doc/architecture/AI_DEV_TEST_EXECUTION_REPOSITORY_PROVENANCE_CONTRACT.md` (documentation-only, 116 lines). It defines credential-free canonical repository identity + versioned SHA-256, server-selected fully qualified target ref, immutable propagation through workspace binding / APPLIED attempt / signed Backend↔Ops request-result / TEST_EXECUTION evidence / ACCEPTANCE_ANALYSIS receipt, protocol compatibility, migration rollout, and negative tests.
- No runtime code or migration was changed; no dispatch, grant issuance or APPLIED transition was enabled. Maven/JUnit/Flyway/PostgreSQL/Ops Python/Linux bubblewrap/paired HMAC acceptance remains NOT_RUN. Keep PR #1385 Draft.
- Backend Issue #975 updated with PR link and implementation/acceptance boundaries.
## Canonical Git repository identity implementation slice — 2026-12-05

- Backend Draft PR #1386: https://github.com/jake1012wj/onevue-webflux/pull/1386
- Branch `feat/ai-dev-canonical-repository-identity-20261205`; exact latest HEAD `f70d8900240f539e86a27948dfe24fee9668c5d6`.
- Added `CanonicalGitRepositoryIdentity` v1 and `CanonicalGitRepositoryIdentityTest`. HTTPS/SSH same-host/path equivalence, default ports, `.git`, host case/trailing DNS dot normalization; rejects credential-bearing URLs except SSH transport user `git`, query/fragment, local paths, unsupported schemes, encoded/ambiguous paths, malformed host/port/path, control/whitespace and oversized input. Constructor recomputes digest and validates locator.
- Pure value-object slice only; not yet wired to workspace binding, patch attempts, signed Backend↔Ops protocol, evidence or receipts. No migration/gate/dispatch/APPLIED change.
- Exact latest-head run #8499 (`47505243223`) is pending and jobs API currently returns an empty list; no artifacts. Prior run #8497 is for older HEAD `e0d27d0a948655bf1c0b812187f6949b4a1ac47c`, not latest.
- Local Maven/JUnit NOT_RUN. Keep PR #1386 Draft; do not infer acceptance from source or queued/pending CI.


## Repository/ref provenance follow-up — 2026-12-05 17:53 +0800

### Mainline merge status correction

Fresh GitHub PR lookup supersedes the earlier pending status:
- Backend PR #1384 (signed TEST_EXECUTION FAIL semantics) is CLOSED / MERGED.
- Backend PR #1385 (immutable repository/ref provenance contract) is CLOSED / MERGED at main HEAD `9a3429060faa342ccc34899e107192891d5bbda7`.
- Their merge status does not establish runtime acceptance; Maven/JUnit/Flyway/PostgreSQL and paired Ops/Linux Runner acceptance remain NOT_RUN.

### Canonical identity PR #1386 refresh

- PR #1386 remains OPEN / Draft. Its latest confirmed implementation head is `f70d8900240f539e86a27948dfe24fee9668c5d6`.
- Current main is `9a3429060faa342ccc34899e107192891d5bbda7`.
- Compare result: branch is 8 commits ahead / 6 behind, status `diverged`, merge base `e13ef6e1a96b6734bfb574ad7394312a1ab69c71`.
- Exact-head workflow #8499 (`47505243223`) remains pending; Jobs API returned an empty list. No steps/logs/artifacts are available.
- Static review still shows a pure value-object + unit-test slice only. No workspace binding, patch attempt, signed grant/request/result, TEST_EXECUTION evidence or ACCEPTANCE_ANALYSIS receipt integration exists in this PR.
- Local Maven/JUnit remains NOT_RUN. Keep Draft; do not merge or force-update a diverged branch without verified tree/merge metadata.

### Next implementation boundary

After a safe branch refresh, inspect the actual workspace-binding entity, repository, provisioning/creation service and migration ownership on current main. Only then add the frozen repository identity tuple and fully qualified target ref to the server-owned binding. Do not backfill historical values from mutable project repository/default-branch metadata. Follow with transactional copy to patch attempts, then coordinate the Backend/Ops signed protocol version change. TEST_EXECUTION dispatch/grant/APPLIED gates remain disabled until paired acceptance.


## Canonical repository identity branch reconciliation — 2026-12-05 17:58 +0800

- Previous Backend PR #1386 was **closed unmerged** because its branch diverged from current main (8 ahead / 6 behind; merge base `e13ef6e1a96b6734bfb574ad7394312a1ab69c71`). No force update or merge was attempted.
- Created fresh branch `feat/ai-dev-canonical-repository-identity-mainline-20261205` from current main `9a3429060faa342ccc34899e107192891d5bbda7`.
- Opened Draft PR #1387: https://github.com/jake1012wj/onevue-webflux/pull/1387
- Commits: implementation `5f3c4ea5fe3674faa81ab0fdaec609f989a41ec2`; test `44793ac26112b27711471cdb8c3b94f402fc9778`.
- The test now rejects an actual newline in a URL (not just a literal backslash+n), and adds invalid leading-hyphen host / port 65536 cases.
- Changed files are limited to the canonical identity source and its JUnit test. No workspace binding, migration, patch attempt, signed protocol, evidence or receipt wiring yet.
- Exact-head PR workflow lookup returned no runs for `44793ac26112b27711471cdb8c3b94f402fc9778` at this check. Local Maven/JUnit NOT_RUN. PR #1387 remains Draft and must not merge.
- The old PR #1386 is closed without merge; PR #1387 is the sole active canonical-identity slice.
- TEST_EXECUTION dispatch, grant issuance and APPLIED persistence remain disabled pending full paired acceptance.


## Backend #1387 exact-head CI refresh — 2026-12-05 18:02 +0800

- Rechecked Draft PR #1387 at exact HEAD `44793ac26112b27711471cdb8c3b94f402fc9778`.
- New hosted workflow run #8502, run ID `47506956115`, was created for the exact PR head (previous lookup had returned no run).
- Jobs currently queued: PostgreSQL integration tests, Alert adapter security smoke, Unit tests. Each has no populated steps/log URL yet; artifacts list is empty.
- This is evidence of workflow creation only, not test execution or pass. Local Maven/JUnit remains NOT_RUN.
- PR #1387 remains Draft and unmerged. Do not enable TEST_EXECUTION dispatch/grants/APPLIED persistence from this signal.
- Static review of the added source/test diff found no reason to widen this pure value-object slice into runtime wiring before CI evidence; workspace binding discovery through the GitHub code-search endpoint returned no indexed matches, so no claim is made that the entity/repository is absent. Continue by locating source through repository tree/file retrieval rather than guessing schema or class names.
- Admin #378 remains open; PR #377 is merged but authenticated E2E/build acceptance remains outstanding, and no new post-merge run was returned for the merge commit.


## Canonical repository endpoint collision hardening — 2026-12-05 18:06 +0800

- Static review of the #1387 canonical identity implementation found a real collision: because transport scheme was omitted for all non-default ports, `https://host:22/org/repo` and `ssh://host:22/org/repo` could produce the same locator/hash despite representing different service endpoints.
- #1387 became 4 ahead / 10 behind after main advanced; it was closed unmerged rather than force-updated.
- New PR #1388: https://github.com/jake1012wj/onevue-webflux/pull/1388
- Branch `feat/ai-dev-canonical-repository-identity-mainline-refresh-20261205` is based on main `fc31368c21aec9f73c59c2875a09f46a75b6dbb9`; compare status ahead 2 / behind 0; PR reports mergeable=true.
- Fix: standard HTTPS 443 and SSH 22 still normalize cross-transport; non-default ports now retain `https://` or `ssh://` in canonical locator. Constructor validation requires a transport-qualified locator for non-default ports and rejects redundant transport prefixes for default ports.
- Regression test asserts HTTPS :22 and SSH :22 have distinct locators and digests.
- Exact-head workflow run #8504, ID `47507417160`, exists for HEAD `b83dede399cd4e68a917840bac8f31244844cdd8`. Unit tests, PostgreSQL integration tests, Alert adapter security smoke are queued; steps/logs/artifacts are not yet available.
- Local Maven/JUnit NOT_RUN. #1388 remains Draft and unmerged. The prior #1387 run is stale and not evidence for #1388.
- Workspace Binding / Patch Attempt / Runner / TEST_EXECUTION / ACCEPTANCE_ANALYSIS propagation remains unimplemented. No migration or execution gate changed.


## Workspace Binding repository provenance vertical slice — 2026-12-05 18:18 +0800

- Repository tree inspection located the real implementation: `AiDevProjectWorkspaceBindingStore`, `AiDevProjectWorkspaceBindingController`, `AiDevWorkspaceProvisioningService`; V206 creates the binding table and V207 adds `baseline_source`. Patch-attempt linkage is managed by `AiDevPatchApplyAttemptCreationService`; V242/V246/V251 bind TEST_EXECUTION to exact applied attempt/workspace/SHA. No guessed entity names or schema were introduced.
- Existing workspace binding held only tenant/project/workspace, baseline HEAD and version. It did not freeze canonical repository identity or target ref, while project `repository_url` and `default_branch` are mutable metadata.
- Added `CanonicalGitTargetRef` to validate/freeze a full `refs/heads/...` target. Added unit coverage for safe/unsafe refs.
- Added V275: nullable all-or-none identity version, canonical locator, SHA-256 and target_ref; historical rows remain NULL and are NOT backfilled from mutable project metadata. An immutable-update trigger prevents later identity/ref reinterpretation.
- Provisioning now locks the active project row, validates the saved HTTPS/SSH repository URL and default branch, derives the versioned identity/ref, then persists them atomically with the explicitly confirmed baseline and trusted workspace registration.
- Workspace Binding reads now expose and validate the frozen provenance. Legacy records remain explicitly unprovenanced; the 5-argument constructor remains for compatibility.
- Added unit tests for frozen identity/ref validation and provisioning metadata, and updated PostgreSQL integration fixtures to assert identity/version/hash/target_ref retrieval.
- New PR #1389: https://github.com/jake1012wj/onevue-webflux/pull/1389
- Fresh branch `feat/ai-dev-workspace-repository-provenance-mainline-20261205` based on main `bf791b1d5957ef89da78bac531ac3d4f8e86d56d`; current compare ahead 12 / behind 0; PR mergeable=true, Draft.
- Old #1388 closed unmerged after main advanced four commits; #1389 recreated on current main. No force-push or merge of stale branch.
- Exact-head workflow run #8519, ID `47508552610`, head `1cbd0ca6cb70a00fa02b88d5d473b7ed67e947b5`, currently queued. Unit tests, PostgreSQL integration tests, Alert adapter security smoke are queued with no steps/logs/artifacts yet. Local Maven/JUnit/PostgreSQL NOT_RUN.
- Explicit boundary: repo identity/ref are frozen at Workspace Binding and exposed by its read-only API, but are NOT yet propagated into signed TEST_EXECUTION grant, Ops Runner request/result, evidence ledger or ACCEPTANCE_ANALYSIS receipt. Do not enable execution or claim end-to-end provenance until that next slice is implemented and paired acceptance passes.
- Ops PR #104 remains Draft with four failed hosted jobs whose step/log output is unavailable; local Python/Bash/schema/temp-Git acceptance NOT_RUN. Admin #378 remains open; PR #377 is merged but post-merge typecheck/build/authenticated E2E acceptance remains outstanding.

## Workspace provenance acceptance hardening — 2026-12-05 18:24 +0800

- Added PostgreSQL integration coverage that a legacy binding remains explicitly unprovenanced (all four new fields NULL) and that the database immutable-update trigger rejects retargeting a provisioned binding.
- Repaired the V275 SQL after static source inspection caught a malformed digest regex/duplicate fragment in the draft migration. Current migration content has a complete `^[a-f0-9]{64}$` check, explicit NOT NULL guards for all-present provenance, and a clean single trigger/function definition.
- New branch current head: `bee3f4740bb160eb05690689e96cf91e7e737c6b`; compare against main ahead 13 / behind 0; PR #1389 remains Draft, mergeable=true.
- Exact-head run #8520, ID `47508723358`, was created for `bee3f4740bb160eb05690689e96cf91e7e737c6b`; run pending, jobs not yet populated, no artifacts. The previous #8519 is stale after this test commit and is not acceptance evidence.
- Local Maven/JUnit/PostgreSQL NOT_RUN. No merge or execution gate enablement.
## V275 target-ref constraint final tightening — 2026-12-05 18:27 +0800

- Tightened the database constraint from minimum target_ref length 11 to 12 so the bare prefix `refs/heads/` cannot pass without a branch name.
- Latest Backend PR #1389 HEAD: `78ada23a628ab1d8e4a66387d7b5238e5063dbcf`; PR remains Draft, mergeable=true; branch remains ahead of main with no behind commits.
- Exact-head run #8521, ID `47508875953`, is pending for this exact SHA. Run metadata is present, but jobs have not yet populated and no artifacts are available. #8520 and earlier runs are stale.
- Local Maven/JUnit/PostgreSQL remain NOT_RUN; no merge, deployment, or execution gate change.

## Database target-ref guard follow-up — 2026-12-05 18:48 +0800

### Backend stale-branch reconciliation

- Current Backend main is `5647b00ba9c3a4300e7d1bc8b126f2315c01b4cb`.
- Previous PR #1389 HEAD `78ada23a628ab1d8e4a66387d7b5238e5063dbcf` now compares `diverged`: 14 ahead / 18 behind, merge base `bf791b1d5957ef89da78bac531ac3d4f8e86d56d`; GitHub reports `mergeable=false`.
- Do not merge or force-push #1389. Several files had converged on main; the remaining work must be recreated as a fresh-mainline residual delta.

### New independent database hardening PR

- Created fresh branch `fix/ai-dev-workspace-target-ref-db-guard-20261205` from exact current main SHA above.
- Backend PR #1390: https://github.com/jake1012wj/onevue-webflux/pull/1390
- Exact HEAD: `3f90709e3a962b54d0d624bf5e8c3dc947afec52`; compare main ahead 2 / behind 0; PR remains OPEN / Draft, mergeable=true at creation.
- V275 is already part of mainline, so it was not edited (avoids Flyway checksum drift). New V276 migration adds a NOT VALID then VALIDATED CHECK requiring every non-NULL target_ref to be longer than the bare `refs/heads/` prefix. Historical NULL-provenance rows remain valid.
- Added PostgreSQL integration test that directly attempts to insert `refs/heads/` with otherwise valid frozen identity fields and asserts the named DB constraint rejects it.
- This is a narrow DB defense-in-depth fix; it does not claim the full repository identity/ref chain has reached Patch Attempt, signed Runner request/result, execution evidence, or acceptance receipt. TEST_EXECUTION remains disabled for unprovenanced bindings.

### Acceptance status

- Exact-head Run #8522, ID `47511250198`, is QUEUED. Jobs API has three jobs (alert adapter security smoke, unit tests, PostgreSQL integration tests), all QUEUED with `steps=null` and no logs; Artifacts=0. Workflow creation is not a pass.
- Local Maven/JUnit/PostgreSQL NOT_RUN; no local checkout/runtime was available.
- Ops PR #104 Run #1218 remains four job failures with no diagnostic steps/logs/artifacts; local Python/Bash/schema/temp-Git acceptance NOT_RUN.
- Admin PR #377 is merged, but post-merge TypeScript/build/authenticated E2E acceptance remains outstanding; Admin issue #378 stays open.
- No PR was merged as part of this follow-up; no execution gate or deployment was enabled.


## TEST_EXECUTION legacy provenance fail-closed — 2026-12-05 18:55 +0800

- Created Backend PR #1391: https://github.com/jake1012wj/onevue-webflux/pull/1391
- Fresh branch: `fix/ai-dev-grant-reject-legacy-workspace-provenance-20261205`
- Exact HEAD: `efd5f847da4784061533aea629390cf91cf282b4`; 2 files changed, 29 insertions.
- `AiDevTestExecutionGrantIssuerService.createGrant` now requires the active Workspace Binding to carry the complete frozen provenance tuple (identity version, canonical locator, SHA-256 digest, target ref) before runner selection and grant persistence. Historical five-field bindings are rejected with HTTP 409.
- Added focused unit test that a legacy five-field `WorkspaceBinding` is not eligible for grant issuance.
- Deliberate scope boundary: signed Grant payload and Ops Runner protocol are not changed partially. Identity/ref must be added as a paired protocol revision across signer, Ops verifier, result schema/verifier, evidence and acceptance receipt. TEST_EXECUTION remains disabled for unprovenanced bindings.
- Exact-head Run #8530, ID `47511500434`: QUEUED; three jobs (PostgreSQL integration, alert adapter security smoke, unit tests) QUEUED; no steps/logs; artifacts=0. Local Maven/JUnit/PostgreSQL NOT_RUN.
- Backend PR #1390 exact-head Run #8522, ID `47511250198`, remains QUEUED with three jobs queued and artifacts=0.
- Admin PR #377 is merged, but post-merge run #2719 remains FAILURE with missing diagnostics; Admin issue #378 remains open. No fresh successful push run observed.
- No merges, deployment, or execution gate changes in this follow-up.


## Fresh-mainline concurrency and legacy provenance follow-up — 2026-12-05 18:58 +0800

### Backend PR refresh
Main advanced from `5647b00ba9c3a4300e7d1bc8b126f2315c01b4cb` to `4221f08a4a64dc7638ccef0c4da2a034a69dc672`. Earlier PR branches #1390 and #1391 were behind/diverged and were closed as superseded; their changes were reapplied on fresh mainline branches rather than force-pushing stale history.

- PR #1393: https://github.com/jake1012wj/onevue-webflux/pull/1393
  - Exact HEAD `8c388c977aeebc2ed0e35968ae0b3d9e709d4e89`
  - Grant issuance now calls tenant/project-scoped `findActiveForUpdate` rather than unlocked `findActive`, holding the binding and project row locks inside the reactive transaction while trust is evaluated.
  - Added unit guard coverage for invalid tenant/project IDs on the locking lookup.
  - Run #8538 (`47511713645`) QUEUED; three jobs QUEUED; no steps/logs/artifacts. Local Maven/JUnit/PostgreSQL NOT_RUN.

- PR #1394: https://github.com/jake1012wj/onevue-webflux/pull/1394
  - Exact HEAD `4c1c78fb8f5d9be495546c60096488de511f3c66`
  - Reapplies fail-closed legacy provenance check: historical Workspace Binding without the complete frozen repository identity/ref tuple cannot receive a TEST_EXECUTION grant; includes a focused unit test.
  - Run #8549 (`47511850270`) QUEUED; three jobs QUEUED; no steps/logs/artifacts. Local Maven/JUnit/PostgreSQL NOT_RUN.

- PR #1395: https://github.com/jake1012wj/onevue-webflux/pull/1395
  - Exact HEAD `d412c140058d89c2f5f4f93d57b31cb4cc108936`
  - Reapplies V276 on current mainline without rewriting V275; adds a validated constraint rejecting bare `refs/heads/` and PostgreSQL negative test.
  - Run #8550 (`47511853992`) QUEUED; three jobs QUEUED; no steps/logs/artifacts. Local Maven/JUnit/PostgreSQL NOT_RUN.

- Superseded #1390/#1391 were closed after adding replacement links and exact acceptance states. Earlier #1392 concurrency branch was closed after detecting it had become 16 commits behind; #1393 is its fresh-mainline replacement.
- All active PRs remain Draft. No merge or TEST_EXECUTION gate enablement.
- Ops PR #104 remains open Draft with four failed hosted jobs lacking steps/logs/artifacts; local Ops compile/unit/schema/Bash/temp-Git acceptance NOT_RUN.
- Admin #377 remains merged; post-merge run #2719 failure and missing diagnostics remain tracked by open issue #378.

## TEST_EXECUTION wire-contract audit — 2026-12-05 19:00 +0800

### Concrete cross-repository protocol gap confirmed from current Backend main

Inspected Backend main 4221f08a4a64dc7638ccef0c4da2a034a69dc672 source for:

- AiDevTestExecutionGrantSigner
- AiDevTestExecutionGrantIssuerService
- AiDevTestExecutionResultVerifier
- AiDevProjectWorkspaceBindingStore

Findings:

1. Workspace Binding already models the frozen tuple: repositoryIdentityVersion, canonicalRepositoryLocator, repositoryIdentitySha256, targetRef. Its record constructor enforces all-null/all-present and delegates present tuples to CanonicalGitRepositoryIdentity and CanonicalGitTargetRef validation. The compatibility five-field constructor intentionally represents legacy NULL provenance.
2. Current Grant signer still signs only grant/task/project/workspace/proposal/patch-attempt/expectedHead/profile/timestamps/keyId. It does not sign repository identity version, locator, digest or targetRef.
3. Current result verifier exact RESULT_FIELDS, ExpectedBinding, and VerifiedResult bind workspaceId and expectedHead but omit repository identity/ref. Thus merely adding provenance to the issuer guard would not provide end-to-end binding.
4. The protocol change must be paired with Ops Runner request validation + signed result contract/schema, Backend signer/verifier, durable TEST_EXECUTION evidence fields and ACCEPTANCE_ANALYSIS receipt lineage. Existing strict exact-field contracts make a one-sided additive payload incompatible and unsafe.

### Implementation boundary / next concrete slice

- Keep #1393 concurrency lock, #1394 legacy fail-closed gate, and #1395 V276 DB guard isolated pending exact-head acceptance.
- Do not change only the Backend signer or relax exact-field validation to accept optional identity fields.
- First locate and freeze the deployed Ops TEST_EXECUTION request/result contract and its schema version; then implement a coordinated protocol revision with a single exact required field set and matching canonical HMAC payload on both sides.
- Add negative tests for altered locator, digest, identity version and targetRef, including a correctly signed but mismatched result; verify durable evidence and acceptance receipt retain the same tuple.
- Keep execution gate disabled until the paired contract and persistence lineage are complete.

### Exact-head acceptance refresh

- PR #1393 HEAD 8c388c977aeebc2ed0e35968ae0b3d9e709d4e89, Run #8527 / 47511713645: 3 jobs QUEUED, no steps/logs, artifacts=0.
- PR #1394 HEAD 4c1c78fb8f5d9be495546c60096488de511f3c66, Run #8528 / 47511850270: 3 jobs QUEUED, no steps/logs, artifacts=0.
- PR #1395 HEAD d412c140058d89c2f5f4f93d57b31cb4cc108936, Run #8529 / 47511853992: 3 jobs QUEUED, no steps/logs, artifacts=0.
- Local Maven/JUnit/PostgreSQL and Ops Python/schema/Bash acceptance remain NOT_RUN.
- No merge, deployment, or TEST_EXECUTION gate enablement.

## Ops TEST_EXECUTION frozen-provenance protocol slice — 2026-12-05 19:08 +0800

- Created Ops PR #107: https://github.com/jake1012wj/onevue-ops/pull/107
- Branch: feat/ai-dev-test-execution-provenance-v2-20261205
- Exact HEAD: c42a51f4af371dbc0ac432876f1994200e067d3e; PR remains OPEN / Draft.
- Runner request envelope now requires protocolVersion=2 and the complete frozen tuple: repositoryIdentityVersion, canonicalRepositoryLocator, repositoryIdentitySha256, targetRef.
- Runner validates identity version 1, bounded HTTPS/SSH locator syntax, lowercase 64-hex digest and safe fully-qualified refs/heads target; it compares all four signed Grant fields with the authenticated request before workspace resolution, replay consumption or sandbox execution.
- Runner emits result protocolVersion=3 and echoes the same tuple into the result HMAC payload.
- Added negative unit cases for absent targetRef, uppercase digest, bare refs/heads/, and a correctly signed Grant with a mismatched canonical locator.
- Exact-head Run #1219 / 47512685807 COMPLETED FAILURE: all four jobs failed (Bash deployment regression, JSON schema validation, Python compile, Python unit tests). Jobs API returned steps=null and logs_url=null for all jobs; Artifacts=0. Root cause is not diagnosable from current CI evidence.
- Local Python compile/unittest/schema acceptance NOT_RUN. No claim of passing tests.
- This is intentionally only the Ops protocol half. Current Backend main still emits legacy Grant fields and ResultVerifier still accepts the legacy exact result field set; Backend signer/request builder/result verifier/evidence/acceptance receipt must be upgraded as a paired change before deployment. Do not merge this PR alone; execution gate remains disabled.
- Ops PR #107 and Issue #106 comments record the exact head and failed/underdetermined acceptance status.


## Backend TEST_EXECUTION Grant 冻结仓库身份签名 — 2026-12-05 19:35 +0800

### 本轮实现

- 新建 Backend Draft PR #1396：https://github.com/jake1012wj/onevue-webflux/pull/1396
- 分支：`feat/ai-dev-grant-frozen-repository-provenance-20261205`
- 基线：当前 main `3cd6bf2f49eda19b9b74cad08fec42db52da12bb`
- 精确 HEAD：`7f1da88266fa652e89a831af59379f6ed47a498b`
- 修改范围仅 3 个文件：
  - `AiDevTestExecutionGrantSigner.java`
  - `AiDevTestExecutionGrantIssuerService.java`
  - `AiDevTestExecutionGrantSignerTest.java`

Grant signer 现在将以下四个字段纳入规范化 HMAC grant payload：
`repositoryIdentityVersion`、`canonicalRepositoryLocator`、`repositoryIdentitySha256`、`targetRef`。

字段只从 tenant/project 范围内读取的活动 Workspace Binding 派生，客户端不提供这些值。签名输入构造阶段复用 `CanonicalGitRepositoryIdentity` 与 `CanonicalGitTargetRef` 做完整校验；测试 fixture 使用实际可验证的 canonical locator/hash，并覆盖 SHA-1 与 SHA-256 Git object ID。

### 精确验收状态

- PR #1396 Run #8532 / ID `47515294812`：目前 QUEUED，尚无可执行步骤/日志/Artifacts；不是 PASS。
- 静态源码回读：已确认 signer、issuer 和测试文件的四字段接线。
- 本地 Maven/JUnit/PostgreSQL：NOT_RUN；当前无法访问用户本机 checkout/runtime。
- PR #1396 OPEN / Draft / mergeable=true / 未合并。

### 配套兼容边界

PR #1396 只完成 Backend Grant 签名这一段，与 Ops PR #107 的 Runner v2 frozen-provenance Grant 校验字段对齐。Backend request builder、ResultVerifier protocol v3、TEST_EXECUTION evidence persistence、ACCEPTANCE_ANALYSIS receipt lineage 尚未完成；因此 #1396 不得单独合并/部署，TEST_EXECUTION 仍保持 disabled。下一段必须继续升级请求生成和结果验签，并确保 evidence 与 receipt 保留同一身份元组。

### 本轮最新验收总览

- Ops #107 Run #1219：COMPLETED FAILURE，四个 jobs FAILURE，steps/logs=null，Artifacts=0；本地 Python/schema/Bash acceptance NOT_RUN。
- Backend #1393 Run #8527、#1394 Run #8528、#1395 Run #8529：仍 QUEUED，三个 jobs 均未运行，无步骤/日志/Artifacts；本地 Maven/JUnit/PostgreSQL NOT_RUN。
- Backend #1396 Run #8532：QUEUED，无步骤/日志/Artifacts；本地 Maven/JUnit/PostgreSQL NOT_RUN。
- Admin #377 已合并，但 Run #2719 的 build FAILURE/E2E SKIPPED 和诊断缺失仍由 Issue #378 跟踪。
- 本轮没有合并上述 Draft PR，没有启用 TEST_EXECUTION，也没有将 PR/CI 创建误报为验收通过。


## TEST_EXECUTION 配套协议扩展与架构守卫基线修复 — 2026-12-05 20:02 +0800

### Backend PR #1396 当前实现（已扩展，早先 19:35 记录被本节更新）

- PR：https://github.com/jake1012wj/onevue-webflux/pull/1396
- 分支：`feat/ai-dev-grant-frozen-repository-provenance-20261205`
- 最新精确 HEAD：`8e87920cd2306f7f6b54001e63fc504123881964`
- OPEN / Draft / 未合并。
- 除 Grant HMAC 四字段签名外，已继续实现：
  - Backend -> Runner request envelope protocol v2；四个冻结仓库身份字段同时进入顶层请求和 HMAC canonical body。
  - RequestBinding 对身份 tuple 使用 `CanonicalGitRepositoryIdentity`、`CanonicalGitTargetRef` fail-closed 校验；新增 locator 与 digest 不匹配的拒绝测试。
  - ResultVerifier protocol v3：exact field set 增加四个身份字段；ExpectedBinding 和 VerifiedResult 都保留该 tuple；验证报告字段必须与服务端 ExpectedBinding 完全相等。
  - Dispatch 从 digest-checked persisted Grant payload 派生 ExpectedBinding，并将其传入 ResultVerifier。
- 与 Ops PR #107 的 request v2 / result v3 字段名、协议版本做静态对照，当前四个字段一致。
- Evidence 的结构化持久化和 ACCEPTANCE_ANALYSIS receipt lineage 仍未完成，不得认为跨仓库端到端链路完成。

### #1393 架构守卫失败的真实原因与修复

- Run #8527 / ID `47511713645` 的 Unit tests job 日志已成功取回。
- 失败步骤：`Verify AI domain and database boundaries`。
- 具体输出：当前全局 system AI migration 计数 177，基线为 174；后续 Maven setup/unit-test 步骤均 skipped，报告目录没有测试报告，TOTAL tests=0。
- PR #1393 改动文件只有 GrantIssuerService 与 WorkspaceBindingStoreTest，没有修改 migration。PR merge-base tree 有 178 个 `V*__ai_*.sql`，其中 V272 被架构脚本独立 allowlist 排除，计数 177；V273/V274/V275 是早于本次 PR 的既有迁移。因此这是 2026-12-04 baseline 未跟进已合并迁移造成的 stale-baseline failure，不是 #1393 引入的新 migration。
- 曾在 #1393 分支提交基线校准 commit `49eaf840177724a2480393555fda7569ee70a701`，但 PR 状态刷新时显示 #1393 已合并且 head 仍停留在原 SHA；该修复未进入 main。
- 已创建独立 Draft PR #1397：https://github.com/jake1012wj/onevue-webflux/pull/1397，将基线 174 校准为 177，明确 V272 allowlist 不变且不放宽后续新增迁移约束。
- PR #1397 HEAD `2843df5fc072925f69f15648660a6d3ed4d46862`；Hosted CI 尚未返回 run，Local script NOT_RUN。

### 已合并但验收未完成的 PR 状态（风险登记）

GitHub 当前显示 Backend PR #1393、#1394、#1395 均已 merged：
- #1393 Run #8527：Unit tests job FAILURE（架构基线检查失败）；Maven/unit steps skipped；Alert smoke success；PostgreSQL job当时仍 queued。
- #1394 Run #8528：当时三个 jobs 均 queued，无步骤/日志/Artifacts。
- #1395 Run #8529：当时三个 jobs 均 queued，无步骤/日志/Artifacts。
- 因此三个 PR 的合并状态不等于验收通过；本地 Maven/JUnit/PostgreSQL NOT_RUN。该风险已记录并需在后续 exact-main acceptance 补跑，禁止将这些 PR 标记为 PASS。

### 新提交后的最新运行状态

- PR #1396 exact HEAD `8e87920cd2306f7f6b54001e63fc504123881964`：Run #8539 / ID `47517764455` 状态 pending；Jobs API 暂时返回空数组，Artifacts=0；Local Maven/JUnit/PostgreSQL NOT_RUN。
- PR #1397 exact HEAD `2843df5fc072925f69f15648660a6d3ed4d46862`：尚未检索到对应 PR workflow run；不得视为未失败或通过。
- Ops PR #107 Run #1219：仍 COMPLETED FAILURE，四个 jobs failure，日志/steps未返回，Artifacts=0；Local Python/schema/Bash NOT_RUN。
- TEST_EXECUTION 保持 disabled；没有合并 #1396/#1397，也没有宣称端到端验收通过。


### Backend PR #1396 后续完成：Evidence 与 Acceptance Receipt 身份链 — 2026-12-05 20:12 +0800

- PR #1396 当前扩展到 14 个文件，最新 PR metadata HEAD：`3456d14385c77c5b2e5542253cf19046edeffb46`；OPEN / Draft / 未合并。
- 新增 V277：`ai_dev_task_test_execution_evidence` 增加 repository_identity_version、canonical_repository_locator、repository_identity_sha256、target_ref 四列。历史 evidence 允许四列全 NULL；新 protocol-v3 evidence 必须四列完整、版本=1、digest lowercase 64-hex、target_ref 为有效 refs/heads 前缀。
- GrantLifecycleService 只从已经验签的 VerifiedEnvelope 写入四个身份字段；证据行仍由原有 append-only trigger 保护。
- AcceptanceAnalysisReceiptService 读取 evidence 的四字段，并用同一 tuple 构造 ResultVerifier ExpectedBinding；任何字段与 HMAC 报告不一致时不认定 RunnerEvidence。
- 不可变 ReceiptPayload 现在包括四字段，receipt SHA-256 覆盖身份 lineage。
- 更新 DispatchServiceTest、GrantLifecyclePostgresIT、AcceptanceAnalysisReceiptServicePostgresIT：protocol v3、正确 HMAC domain、有效身份 tuple；增加 evidence 持久化断言和 receipt payload tuple 断言。
- V277 的 DB check 特意显式校验四列 NOT NULL / all-NULL-or-all-present，避免 SQL CHECK 对 NULL 三值逻辑放行半套身份字段。
- 静态回读已核对关键 SQL、字段映射、ExpectedBinding 和 receipt payload；未运行本地 Maven/JUnit/PostgreSQL。
- 最新 exact HEAD 尚未检索到新的 workflow run；此前 Run #8539 pending 且 Jobs API 为空，不能作为验收结果。保持 Draft 与 TEST_EXECUTION disabled。


### PR #1396 最新精确头与 CI 阻塞状态 — 2026-12-05 20:14 +0800

- GitHub 刷新后的最新 PR #1396 HEAD：`c877f1f7d042dda498b8e3dfa9ea72264a5f974f`（之前记录的 3456... 已被后续分支提交取代，以本节为准）。
- 当前改动文件 14 个，包含 Grant/request/result/dispatch/evidence/receipt/V277 与相应单元及 PostgreSQL IT fixtures。
- 精确 HEAD 对应 Run #8550 / ID `47518378367`：状态 pending；Jobs API 返回空数组，Artifacts=0。不能判 PASS，也没有可用失败步骤。
- Local Maven/JUnit/PostgreSQL：NOT_RUN。
- PR #1396 仍 OPEN / Draft / 未合并。下一步先等待/恢复 exact-head CI 的 job materialization，拿到真正编译与 PostgreSQL 结果后再处理新失败。


## Backend TEST_EXECUTION 配套链路扩展与 V277 修复 — 2026-12-05 20:05 +0800

### 本轮代码推进

继续扩展 Backend Draft PR #1396：https://github.com/jake1012wj/onevue-webflux/pull/1396

当前 HEAD：`77f2238a6e8daed911066dbfd1126c83d543a190`（仍 OPEN / Draft / 未合并）。

在原 Grant HMAC 冻结仓库身份基础上，PR 当前已覆盖：
- Backend -> Runner 请求签名协议 v2，外层 envelope 与嵌套 Grant binding 都携带四字段；
- ResultVerifier 严格协议 v3，精确字段集、ExpectedBinding、VerifiedResult 均核对仓库身份；
- Dispatch 从已持久化且 digest 校验的 Grant 派生 verifier binding；
- TEST_EXECUTION evidence 写入四字段，并通过 V277 为历史记录保留 NULL/未证明状态；
- ACCEPTANCE_ANALYSIS 重新验签持久化 report，并把身份元组写入不可变 ReceiptPayload；
- signer/request/verifier/dispatch/PostgreSQL evidence/receipt 测试 fixture 已同步调整。

### 本轮发现并修复的 SQL 问题

静态回读 V277 时发现初版 migration 的 SHA-256 正则缺少结尾锚点/引号，且 SQL CHECK 的三值逻辑可能让部分 NULL 元组通过。已修复：
- SHA-256 格式为严格 `^[a-f0-9]{64}$`；
- 明确要求非空 identity version、locator、digest、targetRef；
- 仅允许四字段全部 NULL（历史行）或全部满足约束（新证据）；
- targetRef 要求 refs/heads 前缀、拒绝空白、连续点/斜杠、路径 dot segment、@{ 和尾部斜杠/点。

修复已提交在 PR #1396 最新 HEAD。仍需 PostgreSQL 实际执行验证，静态审阅不能替代 migration integration test。

### 验收状态

- 最新 HEAD Run #8551 / ID `47518428099`：PENDING；Jobs API 当前返回空列表，Artifacts=0；没有可确认的步骤执行结果。
- 本地 Maven/JUnit/PostgreSQL：NOT_RUN。
- PR #1396 OPEN / Draft / mergeable=true / merged=false。
- PR #1393/#1394/#1395 已由 GitHub 显示 merged=true；其中 #1393 曾出现 AI domain boundary guard 基线漂移失败（global system AI migrations 174 -> 177），该失败在合并后仍需单独审计/修复，不能把 merge 状态等同于验收 PASS。
- Ops PR #107 仍需与 Backend v2/v3 完成跨仓库联验；Run #1219 的 FAILURE 与无日志/无产物问题仍未得到可诊断证据。
- TEST_EXECUTION 保持 disabled；PR #1396 不应单独部署，直到 Ops 对端、PostgreSQL、Maven/JUnit 和跨仓库协议验收通过。

### 下一步

1. 追踪 Run #8551 从 pending 进入可见 jobs/steps/logs 的结果；若持续无 jobs，记录 runner/Actions 服务端诊断缺口。
2. 对 V277 做真实 PostgreSQL migration + 正负约束测试，特别是 partial-null、空 targetRef、dot segment、错误 SHA digest。
3. 补齐 Ops #107 与 Backend #1396 的 exact-head 交叉验收，并在必要时协调成同一发布批次。
4. 并行推进 AI Studio / AI Dev 页面功能与 acceptance，不因 Runner 协议 CI 阻塞无关模块。


### Ops #107 / Backend #1396 HMAC domain 对齐修复 — 2026-12-05

静态跨仓协议比对发现一个真实互验缺口：
- Ops Runner 已输出 result `protocolVersion=3`，并把 repository identity 四字段纳入结果 HMAC payload；
- 但 Ops `ai_dev_test_runner.py` 的 HMAC domain 常量仍为 `ONEVUE_AI_DEV_TEST_EXECUTION_RESULT_V2\\n`；
- Backend #1396 的 `AiDevTestExecutionResultVerifier` 已使用 `ONEVUE_AI_DEV_TEST_EXECUTION_RESULT_V3\\n`。
- 因此即使 payload 字段完全一致，Ops 生成的签名也无法通过 Backend verifier。

已修复 Ops PR #107：
- Commit: `7f12d1d56f670e90c8392dd041640be09487dadf`
- 将 Runner 结果 HMAC domain 改为 `ONEVUE_AI_DEV_TEST_EXECUTION_RESULT_V3\\n`，与 Backend verifier 对齐。
- 测试模块通过共享模块常量计算签名；静态引用核对未发现测试中硬编码旧 domain 字符串。
- PR #107 仍 OPEN / Draft；修复后 exact-head CI 尚待查询/执行。之前 Run #1219 FAILURE 的四个 jobs 没有 steps/logs/artifacts，不能归因于源码，也不能判定通过。
- Local Python compile/unittest/schema/Bash acceptance: NOT_RUN。
- Backend #1396 当前 HEAD `77f2238a6e8daed911066dbfd1126c83d543a190`，Run #8551 pending、Jobs=0、Artifacts=0；Backend Local Maven/JUnit/PostgreSQL NOT_RUN。
- TEST_EXECUTION 继续 disabled；Ops #107 与 Backend #1396 必须作为同一协议批次验收，不能单边合并/部署。


### Ops #107 修复后 exact-head CI 复核 — Run #1220

- 修复提交 `7f12d1d56f670e90c8392dd041640be09487dadf` 对应 Run #1220 / ID `47519033241`，状态 COMPLETED / FAILURE。
- Bash deployment script regression、Compile Python sources、Python unit tests、Validate JSON schemas 四个 jobs 全部 FAILURE。
- Jobs API 对四个 job 均返回 `steps=null`、`logs_url=null`；Artifacts=0。
- 因没有任何可执行步骤/日志，本次仍属于 CI job 初始化/runner 执行证据缺失，不能归因到 HMAC domain 修复，也不能据此声称 Python/schema/Bash 测试失败或通过。
- Ops Issue #106 继续作为 runner/job 初始化故障跟踪项；PR #107 保持 OPEN / Draft。
- 本地 Python compile/unittest/JSON Schema/Bash acceptance 仍 NOT_RUN。
- HMAC domain 的静态协议 mismatch 已修复；但跨仓真实签名互验尚未运行，仍需本地/有效 CI 测试证明。


### 最新验收复核（2026-12-05 后续轮次）

#### Backend
- PR #1396 HEAD `77f2238a6e8daed911066dbfd1126c83d543a190` 对应 Run #8551 / `47518428099` 仍为 PENDING；Jobs API 当前返回空数组，Artifacts=0。Backend Maven/JUnit/PostgreSQL 本地验收 NOT_RUN。
- PR #1397 HEAD `2843df5fc072925f69f15648660a6d3ed4d46862` 对应 Run #8540 / `47517855221` 为 QUEUED；安全 smoke、Unit、PostgreSQL IT 三个 Job 全部 queued，steps/logs 尚未产生。Migration baseline 修复未验收。

#### Ops
- PR #107 最新 HEAD `7f12d1d56f670e90c8392dd041640be09487dadf` 对应 Run #1220 / `47519033241` COMPLETED / FAILURE；四个 Job 全部 failure，但 steps=null、logs_url=null、Artifacts=0。不能将其解释为源码测试失败，也不能视为通过。
- HMAC domain 静态对齐已确认；跨仓真实签名互验和本地 Python/schema/Bash 验收仍 NOT_RUN。Ops Issue #106 已追加该轮诊断请求。

#### Admin / AI Studio + AI Dev
- Admin PR #377 已合并（merge commit `d0e05fb6d0861d2199e4f38143ce57238eef49bd`），但 post-merge Run #2719 / `47501675965` COMPLETED / FAILURE。
- Typecheck/build Job FAILURE 且 steps=null、logs_url=null；AI Studio/video E2E 和 AI Dev isolation E2E 均 SKIPPED；Artifacts=0。
- Admin Issue #378 已追加 post-merge 验收缺口。TypeScript、ESLint、Vite build、Playwright 本地验收 NOT_RUN。不得将 PR #377 描述为 acceptance-passed。

#### 当前发布门禁
- TEST_EXECUTION 保持 disabled。
- Backend #1396 + Ops #107 必须配对验收，不能单边合并/部署。
- #1397 仅为 migration baseline 计数修正，仍需 exact-head boundary guard、Unit、PostgreSQL IT 成功证据。
- AI Studio 和 AI Dev UI 的开发可继续并行，但 Admin 主线仍缺 typecheck/build 和两组 authenticated E2E 的有效执行证据。


### AI Dev Delivery 租户隔离验收增量 — Backend PR #1398

- PR: https://github.com/jake1012wj/onevue-webflux/pull/1398
- Branch: `test/ai-dev-git-query-tenant-isolation-20261205`
- Latest HEAD: `f87cf2ce59b47961eff83c10f6220274efe79eb5`
- 在 `GitConnectionStatusPostgresIT` 增加 `gitQueryUnavailable` 的 PostgreSQL 集成断言：
  - 项目所属租户得到 `GIT_CONNECTION_NOT_ENABLED`，且消息不包含仓库 URL/token/secret；
  - 跨租户项目 ID 返回 404；
  - 不存在的项目 ID（`Long.MAX_VALUE`）返回 404。
- 本次仅补充真实数据库边界验收，不启用 Git Provider，不执行远端 API 请求，不生成模拟分支/Commit/PR 数据。
- Local PostgreSQL IT: NOT_RUN；exact-head hosted workflow 尚未返回；PR 保持 Draft / 不合并。
- Admin Issue #287 已同步该增量。AI Dev Delivery 的 Provider 授权引用与只读适配器仍是后续功能切片，不能把本 PR 描述为已经实现真实 Provider 读取。


### AI Studio 版本管理窄屏与滚动验收补强 — Admin PR #379

- PR: https://github.com/jake1012wj/onevue-admin/pull/379
- Branch: `test/ai-studio-version-page-scroll-20261205`
- HEAD: `2a39396ebc8f34aec8a142e3a4c179fc480ed6e5`
- 新增认证 Playwright 场景：在 1024×640 窄屏加载 45 条版本历史，断言页面容器纵向滚动、表格内部横向滚动、文档不产生横向溢出，并从第二页请求服务端分页数据。
- 静态审查 PR patch；Playwright 本地 NOT_RUN。
- exact-head Run #2720 / `47519884067`：Typecheck/build FAILURE，但 Job steps=null、logs_url=null；AI Dev authenticated E2E 与 AI Studio/video authenticated E2E 均 SKIPPED；Artifacts=0。没有可用证据将 Typecheck/build failure 归因到本次改动。
- Admin Issue #378 已追加该次失败/缺日志状态。PR #379 保持 Draft，不合并。

### 本轮 Backend #1398 与验收复核

- Backend #1398 HEAD `f87cf2ce59b47961eff83c10f6220274efe79eb5` 的 Run #8553 / `47519530154` 仍 pending，Jobs API=[]，Artifacts=0；Local PostgreSQL IT NOT_RUN。
- Backend #1396 Run #8551 pending、Jobs=[]；#1397 Run #8540 queued，三个 Job 仍无 steps/logs；Ops #107 Run #1220 四个 Job failure 但无 steps/logs/artifacts。
- Admin Issue #287 已同步 #1398 租户隔离验收切片；Provider 授权与真实只读适配器尚未实现。

### AI Dev TEST_EXECUTION 仓库目标 Ref 数据库约束一致性 — Backend PR #1399

- PR: https://github.com/jake1012wj/onevue-webflux/pull/1399
- Branch: `fix/ai-dev-repository-ref-db-constraint-parity-20261205`
- HEAD: `7ea04930126aa2720c0ab7ffddea6900fb00cce3`
- 静态审查发现 V277 的 PostgreSQL CHECK 对 `target_ref` 少于 Java `CanonicalGitTargetRef` 的约束：未排除 Git 禁止字符、独立 `@` 路径段、中间段尾点及大小写不敏感的 `.lock` 段。
- V278 重建 provenance CHECK，新增 Java 非法 Ref 回归样例和迁移契约测试；历史四列全 NULL 的记录继续允许，完整 tuple 仍需满足 version=1。
- AI-domain migration baseline 调整为 178（既有 177 项含 V277 + V278）。此计数包含尚未合并的 #1397 对 174→177 修正，合并顺序需先协调 #1397，避免基线冲突。
- exact-head Run #8555 / `47520290736` queued；本地 Maven、PostgreSQL、Flyway migration replay 和 boundary guard NOT_RUN。PR Draft，不合并。
- 该补丁只强化已合并 V277 的数据库持久化边界，不启用 Runner、不执行命令，也不启用 TEST_EXECUTION。

### #1396 合并状态纠正与验收风险

- Backend PR #1396 当前 API 状态已变为 CLOSED / MERGED，merge commit `7d034b1dfd2c21eadcbf7e8ccc136573f9fcf508`。
- 对应 Run #8551 / `47518428099` 仍 pending，Jobs API=[]、Artifacts=0；本地 Maven/PostgreSQL NOT_RUN。
- 这属于代码已合并但验收证据未闭环，不得记为 acceptance-passed。需在 main merge commit 上补充可诊断的 Unit、PostgreSQL IT 和 migration replay 证据，并保持 Ops #107 配套协议修复未验收前不启用相关执行链路。
### V278 数据库约束修复按最新 main 重建 — Backend PR #1400

- PR: https://github.com/jake1012wj/onevue-webflux/pull/1400
- Branch: `fix/ai-dev-repository-ref-db-constraint-parity-main-20261205`
- Latest HEAD: `37d8ab3cefba13d87eabaa437bdac4da6f61d426`
- Base: main `15de93e206a05bc5b43c984d1ba2e5488029b6f9`，已包含 #1397 merge commit `c67e2ec2bdf564d7a3dc124d4117458260a3e7dc`。
- 当前 main 的 AI migration baseline 为 179；V278 增加后为 180。旧 #1399 的 178 基线相对当前 main 已过期，已关闭并标记由 #1400 替代。
- V278 新增 Git 禁止字符、点开头/点结尾路径段、独立 @、大小写不敏感 .lock 段校验；同步增加 Java 非法 Ref 回归样例与 migration contract test。
- 静态审查发现并修复一次 Java 测试源文件中的字面 `\\n` 转义问题；当前 HEAD 已使用真实换行，需以 CI 编译结果最终确认。
- exact-head Run #8558 / `47520730706` pending；Jobs/Artifacts 需继续复查。Maven、PostgreSQL IT、Flyway replay、boundary guard 本地均 NOT_RUN。PR Draft，不合并。

### Backend #1397 合并后验收状态

- #1397 已合并，merge commit `c67e2ec2bdf564d7a3dc124d4117458260a3e7dc`；其 Run #8540 仍 queued，3 个 Job 仍 queued 且 steps/logs/artifacts 为空。
- #1396 同样已合并，但 Run #8551 pending、Jobs=[]、Artifacts=0。二者均不得标记 acceptance-passed；main push Run #8556 也 pending，需补充可诊断主线验收。
### Ops Runner / Backend Git Ref 校验一致性修复 — Ops PR #107

- PR: https://github.com/jake1012wj/onevue-ops/pull/107
- Latest HEAD: `fc2eb122f1311b112026ee5496727f22f80df415`。
- 静态跨仓核对发现 Runner v2 对 `CanonicalGitTargetRef` 存在三处宽松：独立 `@` 路径段可通过、`.LOCK` 大小写处理不一致、未限制完整 Ref 最大 512 字符。
- Runner validator 已增加独立 `@` 拒绝、`.lock` 后缀大小写不敏感拒绝和完整 Ref 512 字符上限；增加执行前拒绝回归测试；删除重复定义的三组测试方法。
- Exact-head Run #1221 / `47521051727` completed failure，4 个 Job 全部 failure，但 Jobs API `steps=null`/`logs_url=null`，Artifacts=0，直接下载日志返回 BlobNotFound。无法据此归因源码；本地 Python compile/unit、Bash、schema acceptance NOT_RUN。
- PR 仍 Draft。需要 Runner 提供可诊断的真实执行记录；TEST_EXECUTION 不启用。

### Backend #1400 补充大小写 .LOCK 回归

- 增加 `feature/name.LOCK` 非法 Ref 用例，验证 Java `Locale.ROOT` 大小写不敏感规则与 V278 PostgreSQL `!~*` 约束一致。
- 最新 Backend #1400 HEAD `7baf5c1d728b1b4b3959c1fe2db49d4d7c47cfbd`；本次提交后暂未返回 exact-head workflow run。