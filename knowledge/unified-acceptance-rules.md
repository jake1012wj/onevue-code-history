# OneVue 统一验收规则与公共验收套件目录

- 生效日期：2026-12-24（按全新开发环境与全项目并行推进规则更新）
- 状态：REQUIRED
- 适用仓库：OneVue 项目组合全部关联仓库，包括 `onevue-webflux`、`onevue-admin`、`onevue-ops`、`onevue-code-history`、`uniapp-master`；`onevue-admin-vben` 保持暂停，未经明确恢复不安排开发/验收。
- 历史索引：`knowledge/repeated-issues.md`、`knowledge/ai-dev-acceptance-lifecycle.md`、`knowledge/ai-dev-ui-acceptance.md`
- 原则：按功能契约和验收套件复用，不按 PR、分支、模型会话重复验收。

## 0. 项目环境与全项目调度前提（2026-12-24）

- OneVue 当前是全新开发环境项目，不考虑任何生产环境，也不为旧生产/测试/开发环境保留兼容约束。项目自有数据、Schema、API、配置、模块和开发运行环境均可按目标架构修改、迁移、清空或重建。
- 数据可修改不取消数据正确性、权限最小化、租户隔离、事务一致性、密钥保护和证据记录要求；项目外部真实数据、第三方账户和共享凭证不属于可随意清理的项目自有数据。
- 每轮“继续推进”必须盘点整个 OneVue 项目组合，而非只看当前 PR/仓库/功能。凡无真实代码、契约、数据迁移、共享文件、资源互斥或安全前置依赖的任务，必须并行分析、设计、实现和验收。
- 依赖只允许阻塞最小必要切片。可用版本化契约、Stub、Mock、Contract Test 让其他独立部分继续推进；权限主线优先处理安全风险，但不得冻结无依赖的前端、移动端、Ops、AI、Resource、File、Common 和其他项目。
- 本文的验收状态区分本地与在线 CI：两者分别执行、分别记录、相互补充，不得互相冒充。远程 CI 不阻塞本地执行，本地环境不可用也不阻塞无依赖的在线 CI 或其他开发流。

## 1. 验收身份与证据模型

每个验收项必须有稳定的 `feature_key` 和 `suite_key`。一个 suite 表示一个可独立复用的验证边界（例如 Java 单元、PostgreSQL 事务、React 路由 E2E、Ops Runner 协议），不能把所有测试笼统合成一个“全量通过”。

每次实际运行仍建立独立证据记录，至少包含：

- repository、branch、完整 40 位 HEAD、base SHA、PR（如有）；
- feature_key、suite_key、suite 版本/依赖摘要、执行命令；
- runner 类型与版本、环境/数据库/服务依赖、开始结束时间；
- exit code、测试总数/通过/失败/跳过数、失败用例；
- 原始日志、结构化 result、报告和证据目录；
- 运行类型：LOCAL_ACCEPTANCE / CI_SUPPLEMENTAL / MANUAL_REVIEW；
- 结论：PASS / FAIL / NOT_RUN / NOT_VERIFIED / STALE_FOR_CURRENT_HEAD。

本地 Runner 与 GitHub Actions/远程 Runner 是两条独立验收轨道，按各自 exact SHA、环境和 suite 分别记录。CI PASS 不等于本地 PASS；本地 PASS 也不等于在线 CI PASS。项目要求的两条轨道均须完成时，缺一项不得标记整体 ACCEPTED。任一轨道排队/失败/环境不可用，只阻塞真实依赖的切片，不冻结其他无依赖工作。

## 2. 公共验收套件目录

以下套件按实际影响面组合执行。相同 suite 在多个 PR 中只运行一次；结果挂到所有受影响 feature 的历史索引，不复制运行。

| suite_key | 公共验收内容 | 适用范围/触发条件 |
|---|---|---|
| `common.repo-baseline` | 工作区干净度、分支名、HEAD/base 完整 SHA、base 是否为祖先、ahead/behind、变更文件清单 | 每个候选分支首次验收；rebase/merge 后必须重做 |
| `common.static-contract` | 格式/静态检查、禁止项扫描、配置/路由/菜单/权限引用一致性 | 共享配置、路由、菜单、依赖、公共组件变化 |
| `backend.compile-unit` | Java 编译 + 受影响模块单测；公共工具/基础模块变更扩展到依赖模块 | Java 代码、DTO、序列化、公共组件变化 |
| `backend.api-security` | API 契约、认证授权、租户隔离、输入校验、错误映射 | Controller、Security、tenant context、权限策略或 API schema 变化 |
| `backend.postgres-migration` | Flyway 空库初始化、迁移前置 Schema fixture 到目标 Schema 的数据转换、约束/索引/迁移正确性检查（fixture 只验证迁移逻辑，不构成旧环境兼容要求） | migration、实体映射、SQL、事务或持久化行为变化 |
| `backend.postgres-transaction` | PostgreSQL 真实事务、唯一约束、FK、锁、幂等、并发与隔离 | 事务/并发/幂等/唯一约束/租户绑定变化 |
| `backend.reactive-runtime` | WebFlux/R2DBC reactive 链、线程/订阅/取消/超时、错误传播 | reactive service、filter、provider、调度器变化 |
| `frontend.type-build-lint` | TypeScript、Vite build、ESLint | 前端源码/类型/依赖/构建配置变化 |
| `frontend.component-contract` | 页面组件、表格分页、滚动、表单校验、状态/空态/错误态 | 公共组件或页面交互变化 |
| `frontend.route-menu-authz` | canonical route、legacy alias、动态菜单、静态 fallback、权限可见性 | 路由/菜单/权限/导航变更 |
| `frontend.e2e-feature` | 受影响功能 Playwright E2E、关键用户路径 | 业务交互或页面状态变化 |
| `ops.python-unit-schema` | Python compile、unit tests、JSON schema/manifest validation | Runner、脚本、协议/schema 变化 |
| `ops.runner-sandbox` | Linux sandbox/bwrap、只读挂载、输出文件、退出码、超时/取消 | Runner 执行、安全边界或容器配置变化 |
| `cross.runner-signature` | Ops 签名与 Backend HMAC/协议解析的成对验证 | 签名协议、test outcome、runner identity 变化 |
| `cross.local-stack-smoke` | 本地容器网络、Gateway/API、数据库/Redis/模型服务连通性 | compose、网络、代理、部署配置变化 |
| `docs.contract-sync` | 功能契约、菜单目录、Agent 规则、验收知识库与实现同步 | 每个功能变更收尾必须检查；只对变更文档执行差异检查 |

### 2.1 AI Dev 公共验收套件映射

- `ai-dev.acceptance.requirement-catalog` → `backend.compile-unit` + `backend.postgres-migration`（仅目录持久化/JSON digest 变化时）+ 对应 API 合约。
- `ai-dev.test-design.review-lifecycle` → `backend.api-security` + `backend.postgres-transaction` + `backend.postgres-migration`（仅 migration 变化时）。
- `ai-dev.acceptance.requirement-testcase-mapping` → `backend.compile-unit` + 映射/解析 focused tests；不重复运行无关 Runner sandbox。
- `ai-dev.test-execution.signed-testcase-results-v2` → `ops.python-unit-schema` + `backend.compile-unit`（verifier）+ `cross.runner-signature`；只有协议/沙箱变化才执行 `ops.runner-sandbox`。
- `ai-dev.acceptance.analysis-orchestration` / receipt → `backend.compile-unit` + `backend.postgres-transaction` + `backend.api-security`；migration 变更增加 `backend.postgres-migration`。
- AI Dev 页面分页/滚动 → `frontend.type-build-lint` + `frontend.component-contract` + `frontend.e2e-feature`；路由/菜单变化才增加 `frontend.route-menu-authz`。

AI Studio 使用独立 feature_key；只有真正共享的基础组件/路由/部署依赖才复用公共 suite，不得把 AI Studio 媒体功能与 AI Dev 工作台合并验收。

## 3. 复验决策：REUSE / TARGETED / FULL

每次提交候选验收计划前，先对比上一次同 feature + suite 的 PASS/FAIL 与本次变更：

1. **REUSE**：suite 的实现依赖、接口契约、数据库/配置、fixture、runner 和环境均未变化，且无未解决 FAIL。引用历史证据并标记历史 SHA；不执行重复命令，不得宣称当前 SHA 已 PASS。
2. **TARGETED**：仅部分依赖变化。运行最小复现 + 受影响 suite 的回归子集；说明未运行的 suite 及理由。
3. **FULL**：API/权限/租户、数据模型/migration、事务/并发、签名/安全边界、共享运行时、跨层链路变化；或存在未解决 FAIL、基线变化影响未知。运行该 feature 必需的全部 suite。
4. 分支 rebase/merge 后必须重新执行 `common.repo-baseline`。产品代码未变化的 suite 可按依赖图 REUSE；不能因 SHA 变化就盲目全量重跑，也不能把旧 SHA PASS 当新 SHA PASS。
5. 旧 CI 只属于其精确 head。新提交产生后旧 CI 自动标记为 STALE_FOR_CURRENT_HEAD。
6. 同一失败只先运行失败用例/最小复现；修复后运行目标 suite。相同根因第二次出现必须升级根因分析，不能原样重跑。
7. 多个 PR 改动同一公共文件/测试套件时，先按依赖图合并验收计划：公共 suite 只跑一次，结果关联所有相关 PR；按“superset 先验收，再验收 residual delta”处理重叠测试文件。

## 4. 失败与未运行的处理

- FAIL 必须保留原始证据、失败用例、根因状态（CONFIRMED / SUSPECTED / UNKNOWN）、修复 SHA 和复验 SHA；后续 PASS 不得删除失败记录。
- NOT_RUN 表示命令未执行；NOT_VERIFIED 表示缺少必要证据或无法确认；不得写成 PASS。
- 环境缺失、数据库不可用、Runner 不可见等属于验收阻塞项，记录阻塞原因和责任环境，不得伪装成产品通过。
- CI PASS、源码静态审查、人工 review、真实本地验收分别记录，不得互相替代。
- 本地验收失败时优先修复；不相关的开发流并行继续，不得等待验收修复全部结束。
- 未完成必要 suite 时，PR 保持 Draft/不合并。合并门禁由精确 HEAD 的必需 suite 证据决定。

## 5. 单次变更的执行顺序

1. 查阅 feature contract、repeated issues、同 feature/suite 历史和最新验收结果。
2. 获取当前 main/base 和候选分支精确 SHA；检查基线是否落后。
3. 生成验收影响清单：变更文件 → feature_key → suite_key → REUSE/TARGETED/FULL → 原因。
4. 将所有并行 PR 的相同 suite 去重，形成一次公共验收批次。
5. 执行本地验收；保留命令、日志、结构化报告。CI 单独标记。
6. 失败按根因分组修复；对修复后精确 SHA 运行窄复现和受影响回归。
7. 更新 feature history、repeated issues、每日 history 和 PR 描述；同步 Agent 执行规则。
8. 只有必需 suite 全部满足且基线有效，才可标记可合并。

## 6. 本轮登记的当前证据状态（2026-12-02）

- Backend PR #1119：`backend.postgres-transaction` 覆盖 receipt 唯一性、租户/任务复合 FK、append-only、幂等重放、计划冲突、跨租户拒绝和并发收敛。当前 HEAD `d87c7e3f4ea3776c3466715d8415e569674bbb2f`，base `dfd7080842b6926f0599fe4404913d88863ce77d`，8 ahead / 0 behind；PR diff 仍仅两份 PostgreSQL IT 文件（479 additions）。服务级 HMAC-valid PASS/FAIL 两例已补充，并修正测试 fixture 的 `Map` import 和 HMAC domain separator 必须使用真实换行的缺陷。精确 HEAD backend-ci #7068 / run `46813065376` 为 pending，jobs 尚未生成；此前 #7067 对旧 HEAD `0473d83...` 已 STALE。本地 Maven/JUnit/PostgreSQL 为 NOT_RUN，PR 保持 Draft。
- Backend PR #1118：已合并，merge commit `172c8be249ae4a6a53d9e31c98a95f1c596930d3`。其 selector 边界测试进入 main；backend acceptance 汇总记录 exact HEAD `1c4c0374` unit 1741/0、IT PASS，归档为 `backend.compile-unit` + `backend.postgres-transaction` 已验收，不再重复运行。
- Frontend PR #311：已合并，merge commit `d689ffa9e9715030f80ac878710caa039997a121`。工作台最后一个未分页表格已补齐，并增加 8 个 canonical AI Dev 页面滚动断言；主线验收汇总记录 exact HEAD `fea338fc` build/tsc + workbench E2E PASS，`e2e-react` PASS；`frontend.component-contract` 与 `frontend.e2e-feature` 已 PASS；`frontend.type-build-lint` 中 build/tsc 已 PASS，但 ESLint 未在该摘要中列出，整个 suite 保持 PARTIAL/NOT_VERIFIED。后续只补 ESLint，不重复运行已通过的 build/tsc 与 E2E。
- Ops PR #76 workflow-consumption smoke：精确 head `5933884b67dc2a65deb05e8aa877123c6f5d05d1` 的 CI run `46798258591` 为 215/215 Python tests + compile + JSON Schema PASS；三个变更文件 blob 已核对与 Ops main 相同。PR 元数据为 closed 且 merged_at=null，不能表述为正式 merge；本地 Ops acceptance 和 live ComfyUI workflow execution 均 NOT_RUN。后续不重复运行稳定 215-test mock suite，只补真实 provider/workflow lane。
- 以上状态是登记快照，不是永久状态；每次续作必须刷新精确 SHA 和运行结果。

## 7. Agent 必须遵守的执行规则

Agent 开始任务必须先读取本文件、目标 feature contract、`knowledge/repeated-issues.md` 和最近一条验收记录。Agent 不得自行发明新 suite_key；新增套件先更新本目录并说明不可与现有 suite 合并的边界。

Agent 输出验收计划时必须逐条列出：
`feature_key | suite_key | REUSE/TARGETED/FULL | 依据 | 命令 | 预期证据`。

Agent 不得：
- 按 PR/会话重复执行相同稳定 suite；
- 将旧 SHA 或 CI PASS 标记为当前本地 PASS；
- 将缺失证据、跳过用例或未运行项标记为 PASS；
- 为追求“全绿”删除失败历史或忽略失败用例；
- 等待某一验收流而停止无关功能开发；
- 未检查主线基线就继续堆叠落后分支；
- 把 AI Studio 与 AI Dev 功能契约或菜单混为一体。

## 8. 维护

当新增公共 suite、改变复验边界或发现重复验收根因时，更新本文件和 `knowledge/repeated-issues.md`。每次验收只在本文件登记目录/规则变化；具体运行证据仍放在对应仓库的 `docs/acceptance/evidence/<date>-<suite>-<sha>/`，功能汇总更新在对应 feature history，避免重复复制日志。


### 2026-12-02 后续批次补充
- `frontend.type-build-lint`：Frontend main exact SHA `d689ffa9e9715030f80ac878710caa039997a121` 的 check run `46811756506` 中 Typecheck and build PASS；Authenticated AI Development Workbench isolation E2E PASS；AI Studio/video E2E 当时 IN_PROGRESS。该 workflow 未提供 ESLint check，故只需补 `npm run lint`，不得把 build PASS 当作 lint PASS，也不得重复 build/tsc。
- #1119 最新提交 `d87c7e3f4ea3776c3466715d8415e569674bbb2f` 的 backend-ci #7068 pending。源码审查发现并修复两项测试 fixture 问题：缺少 `java.util.Map` import，以及 HMAC domain separator 使用了字面 `\\n` 而非 verifier 规定的换行字节。修复提交已推送，仍等待精确 HEAD CI 和本地 focused PostgreSQL IT。


## 2026-12-02 并行推进批次

- Ops PR #77（AI Dev Runner Grant boundaries）：exact HEAD `e8f6640fbebabf8a78a326b3db149b00a56e7916`，CI run `46813583556`：Python unit tests PASS、Python compile PASS、JSON Schema PASS。新增四项签名 Grant scope/expiry/future-issued 拒绝测试；本地 Linux acceptance 仍 NOT_RUN，PR 保持 Draft。
- Ops PR #78（AI Studio ComfyUI input binding）：exact HEAD `859b853304415776b26c901dae1ace1d2c73567f`，CI run `46813672511` 的 Python unit tests 与 compile IN_PROGRESS，JSON Schema QUEUED。新增唯一 placeholder / 唯一 LoadImage 输入约束；本地及真实 ComfyUI workflow 仍 NOT_RUN。
- Backend PR #1119：exact HEAD `d87c7e3f4ea3776c3466715d8415e569674bbb2f`，backend-ci #7068 / run `46813065376` 仍 pending，无 jobs；本地 PostgreSQL IT NOT_RUN。
- 三条 lane 并行推进，不能用 Ops CI PASS 替代本地 Linux bubblewrap，也不能用 Mock suite 替代 live ComfyUI。


### 精确 HEAD 再刷新（2026-12-02 13:00 +0800）

- Ops PR #77 最新 HEAD `d83295376a140bb45a03c48e694cc1472c41b787`。先前代码 HEAD `e8f6640...` CI `46813583556` 全部 PASS；随后仅更新验收文档，触发最新 HEAD run `46813830991`，当前 pending。不得把前一个 SHA 的 CI 写成最新 HEAD PASS。
- Ops PR #78 最新 HEAD `29449706aa2c353ac4a2418821fd55300b4437f9`。先前代码 HEAD `859b853...` CI `46813672511` 三项 PASS；随后仅更新验收文档，最新 HEAD run `46813838060` 三项检查 in_progress。
- Backend #1119 仍为 HEAD `d87c7e3...`，run `46813065376` pending，无 jobs。
- 本地 Ops/Linux bubblewrap、Backend/PostgreSQL 均 NOT_RUN。文档更新导致新 SHA 时，必须重新登记新 SHA CI；后续尽量先完成代码/文档改动，再统一检查，减少无意义 CI 重跑。


### Frontend AI Studio E2E failure record — 2026-12-02

- Frontend main exact SHA `d689ffa9e9715030f80ac878710caa039997a121`, workflow run `46811756506`.
- Typecheck/build PASS; AI Dev Workbench isolation E2E PASS; AI Studio/video E2E FAIL (16 passed, 5 skipped, 1 failed in the Wan precision/scheduler batch).
- The failing test was `e2e/ai-studio-quick-video-base-precision.spec.ts:126` and failed in shared `beforeEach` at `page.waitForResponse('/auth/session/login')` after 120 seconds; no assertion in the precision behavior was reached. The test's login button click occurred, but the expected login response was not observed.
- Other AI Studio suites in the same job passed, including quick T2I/I2I sampler, image-editor round-trip and the video retry recovery case. The AI Dev E2E job passed.
- Classification: E2E login/session transport timeout, suspected transient integration/backend availability; not yet proven to be product regression. Failed job `143224079770` was re-run alone to distinguish transient from reproducible failure. Await retry evidence; do not mark AI Studio suite PASS.
- ESLint evidence is partial: only changed quick-sampler files were linted in the workflow. Broad `npm run lint` remains NOT_RUN.


### 2026-12-02 latest status refresh

- Ops PR #77 latest HEAD `d83295376a140bb45a03c48e694cc1472c41b787`, exact-head run `46813830991`: Python unit tests / compile / JSON Schema PASS. Local Linux and live Backend dispatch NOT_RUN.
- Ops PR #78 latest HEAD `29449706aa2c353ac4a2418821fd55300b4437f9`, exact-head run `46813838060`: Python unit tests / compile / JSON Schema PASS. Local and live ComfyUI NOT_RUN.
- Frontend main `d689ffa9e9715030f80ac878710caa039997a121`: the AI Studio E2E failed once at shared login-response wait in `beforeEach`; failed job was rerun as workflow attempt 2 and is IN_PROGRESS. AI Dev E2E and typecheck/build remain PASS.
- Backend #1119 exact HEAD `d87c7e3...`, backend-ci #7068 still pending without jobs. Do not mark it PASS.


## 2026-12-02 状态纠正与下一批并发任务

- Ops PR #77 已 MERGED。Ops PR #78 状态为 CLOSED / NOT MERGED，但其 PR head `c6423fe4765c8d89874fbb9b068143ac3c09cf20` 与 Ops main HEAD 相同；严格单输入绑定测试和 smoke 代码已在 main。代码进入主干可确认，但 PR 本身不能标记为 merged。
- Backend PR #1119 已 CLOSED / NOT MERGED。主干已有 V248 基础 PostgreSQL 存储测试及服务生命周期测试，但当前 `AcceptanceAnalysisReceiptServicePostgresIT` 不包含有效签名 PASS/FAIL 服务级用例。旧 PR 描述的签名覆盖不成立，已另开 PR #1120 补齐。
- Backend PR #1120: `test/ai-dev-receipt-signed-runner-postgres-20261202`, exact HEAD `f3b1255d8d2d14cb84ddda084b7824eff5df8a21`, current base `c7abd68cdcabe495dd83fca99e21b4ff2fd298b2`, 3 ahead / 1 behind, mergeable=true. CI run `46814564857` queued. Local Maven/PostgreSQL NOT_RUN.
- Frontend main run `46811756506` attempt 2 completed: Typecheck/build PASS, AI Dev E2E PASS; AI Studio E2E FAIL with 9 passed / 1 skipped / 1 failed. Failure is actual HTTP 400 `AI_STUDIO_INPUT_ASSET_UNAVAILABLE` vs stale expected `AI_STUDIO_MODEL_DEPENDENCY_NOT_READY`.
- Frontend PR #312 corrects only that error-code assertion, preserving HTTP 400, toast and no-execution assertions. Exact HEAD `00937e7164b7fba4351555230e833460f3b95ab8`; CI run `46814690570` was in progress at last check; local Playwright NOT_RUN.


### Ops PR #79 — ComfyUI placeholder location bypass closed at source

- PR: https://github.com/jake1012wj/onevue-ops/pull/79
- Exact HEAD `6458331b6db86c46f837821be4b887416bed622a`; current Ops main `c5c00009c04432026ac43e8bbfa67729bec48051`, 3 ahead / 0 behind.
- Found a bypass in the prior single-placeholder guard: a LoadImage node already containing the literal generated filename plus a placeholder in SaveImage.filename_prefix could pass the post-substitution test.
- New code validates the original workflow graph before substitution: exactly one placeholder globally, exactly at one LoadImage.inputs.image.
- Two new regression tests cover the SaveImage field and LoadImage.mask field cases.
- Exact-head CI `46814973342`: Python unit tests PASS, Python compile PASS, JSON Schema PASS. Local Python and real ComfyUI acceptance NOT_RUN.


## 2026-12-02 correction — AI Studio missing-asset fixture exercises model preflight first

- Frontend PR #312 exact HEAD `00937e7164b7fba4351555230e833460f3b95ab8` failed the attempted assertion expecting `AI_STUDIO_INPUT_ASSET_UNAVAILABLE`. Exact CI job `143233785437` observed HTTP 400 with `AI_STUDIO_MODEL_DEPENDENCY_NOT_READY`.
- This is consistent with the existing main-branch assertion and shows the shared E2E environment's model/provider dependency preflight runs before the missing-asset-specific validation for this fixture. The earlier change to assert the dedicated asset code was incorrect and has been reverted.
- Frontend PR #312 now asserts the exact observed `body.msgCode ?? body.message` value `AI_STUDIO_MODEL_DEPENDENCY_NOT_READY`, preserving HTTP 400, visible toast, and no-execution assertions.
- Latest code HEAD `81f0899ffdf853729a3ab89fff76cac6bf7c2c50`; exact CI run `46815623373` in progress. Local Playwright NOT_RUN.
- Do not count this test as proof of the dedicated `AI_STUDIO_INPUT_ASSET_UNAVAILABLE` branch. Add a separate test only when provider/model dependency is ready, so the asset check can be reached deterministically.


## 2026-12-02 — Ops PR #79 local acceptance evidence reconciled

- User/OneVue Agent added evidence commit `15819b9db5cf743f3a119c6322d8fe721b984270` to Ops main, containing `docs/acceptance/evidence/20261202-ops-pr79-6458331b/`.
- Recorded command: `cd ops && bash scripts/local-acceptance.sh`, exit 0; report: **223/223 tests**; evidence explicitly binds code HEAD `6458331b6db86c46f837821be4b887416bed622a`.
- Ops PR #79 is CLOSED / NOT MERGED. Do not describe it as merged.
- Both code files from #79 (`scripts/acceptance/comfyui_input_image_provider_smoke.py`, `tests/test_comfyui_input_image_provider_smoke.py`) have identical Git blob SHAs on Ops main and the PR branch. Thus code is present in main independently of PR merge status.
- Exact CI for code HEAD `6458331b6db86c46f837821be4b887416bed622a`, run `46814973342`: Python unit tests PASS, Python compile PASS, JSON Schema PASS. Local acceptance 223/223 PASS. Real ComfyUI provider workflow consumption remains NOT_RUN.


## 2026-12-02 — 并行验收状态续记（PR #312 / #1120）

- Frontend PR #312 exact HEAD `81f0899ffdf853729a3ab89fff76cac6bf7c2c50`, run `46815623373`: Typecheck/build PASS；AI Dev Workbench isolation E2E PASS；video last-frame continuation E2E PASS；quick T2I/I2I sampler E2E PASS；authenticated AI Studio/video main suite PASS。Image-editor upload round-trip 当前 IN_PROGRESS；Wan scheduler/precision、video live-refresh recovery、RUNNING 状态失败重试尚未开始/未完成，故整个 AI Studio/video job 仍 IN_PROGRESS。
- Frontend PR #312 local Playwright NOT_RUN；专用 `AI_STUDIO_INPUT_ASSET_UNAVAILABLE` 仍 NOT_VERIFIED，因为当前共享 fixture 先触发模型依赖 preflight。
- Backend PR #1120 exact HEAD `f3b1255d8d2d14cb84ddda084b7824eff5df8a21`, run `46814564857`: Unit tests IN_PROGRESS；Alert adapter security smoke QUEUED；PostgreSQL integration tests QUEUED。Local Maven/JUnit/PostgreSQL 与真实 Linux Runner 联调 NOT_RUN。
- 不重跑已通过的 AI Dev isolation、Typecheck/build、Ops PR #79 223/223 本地 suite；仅在当前精确 HEAD 上继续未完成/失败的 suite。
- 两个 PR 保持 Draft，不满足合并门槛；不得将部分 E2E PASS 扩大表述为完整模块 PASS。


## 2026-12-02 — Backend PR #1120 合并状态纠正

- 在本轮状态刷新期间，GitHub 将 Backend PR #1120 自动/并发状态更新为 CLOSED / MERGED；PR URL https://github.com/jake1012wj/onevue-webflux/pull/1120。
- 合并提交 `184082a12ed48e1d3e64693a320b101ace0b4494` 已成为 Backend main 当前 HEAD；PR head 最终为 `4c3b2c008af42b051ef58284187a4ce58f5de417`。
- 原 exact-head backend-ci run `46814564857` 最后观测：Unit tests PASS；Alert adapter security smoke QUEUED；PostgreSQL integration tests QUEUED。合并提交尚未检索到对应 workflow run。
- Local Maven/JUnit/PostgreSQL NOT_RUN；真实 Linux Runner-to-Backend E2E NOT_RUN。故 PR 已合并是 GitHub 状态事实，但签名 PASS/FAIL 的 PostgreSQL 服务级验收仍未完成，不能记为功能验收 PASS。
- 后续动作：对 main 合并 SHA 运行/等待 backend-ci；补齐本地 PostgreSQL IT 与 Runner 联调证据。若主干验证失败，立即开修复分支，不因 PR 已合并而降低验收门槛。

## 2026-12-02 — Frontend PR #312 进度续记

- Exact HEAD `81f0899ffdf853729a3ab89fff76cac6bf7c2c50`, run `46815623373`：Typecheck/build、AI Dev isolation、video last-frame continuation、quick T2I/I2I sampler 均 PASS；AI Studio main suite PASS。
- Image editor round-trip 已通过，当前 Wan scheduler/precision E2E 正在执行；video live-refresh recovery 与 RUNNING-state failed retry 尚待完成。
- PR #312 保持 OPEN / Draft；Local Playwright NOT_RUN；专用 missing-asset error path NOT_VERIFIED。


## 2026-12-02 — Frontend #312 / Backend #1120 合并与验收状态

- Frontend PR #312 已 MERGED，merge commit `25f149102f499036f5c44096c3239f5298bfa1b3`；PR head `81f0899ffdf853729a3ab89fff76cac6bf7c2c50` 的完整 workflow run `46815623373` SUCCESS，三个 jobs 全部 PASS：Typecheck/build、Authenticated AI Studio/video E2E、AI Dev Workbench isolation E2E。
- AI Studio/video E2E job 日志确认 Wan scheduler suite 17 passed / 5 skipped；视频 last-segment transient-error recovery 1 passed；FAILED segment retry while execution RUNNING 1 passed。图片编辑器 round-trip 已通过。Skipped 项仍按跳过记录，不算通过。
- Backend PR #1120 已 MERGED，merge commit `184082a12ed48e1d3e64693a320b101ace0b4494`；原 PR workflow run `46814564857` 仍在运行/未全部结束，PR/merge push workflow `46816321792` 已 CANCELLED，不能计作通过。
- Backend main 当前新 workflow run `46816529810`（HEAD `9354594452a573792f81aa8e0fe6f2225ac30143`，由验收文档提交触发）状态 PENDING，尚无 jobs。必须等待该主干 run 完成；Local PostgreSQL IT 和真实 Runner E2E 仍 NOT_RUN。
- Frontend merge commit main push run `46816504830` QUEUED；PR exact-head run PASS 是代码验收证据，但主干 push run 仍需确认。
- PR 合并状态与功能验收状态分开记录；本地未执行的验证保持 NOT_RUN。


## 2026-12-02 — Backend PR #1120 PostgreSQL 集成测试最终结果

- 原 PR workflow run `46814564857` 已完成：Unit tests PASS、Alert adapter security smoke PASS、PostgreSQL integration tests PASS。
- PostgreSQL job 的 Flyway empty/upgrade、Ollama model lifecycle、Auth persistence/MFA concurrency、Tenant role isolation、PostgreSQL routing、Auth Redis session/limiter、AI Studio workflow persistence、model resource estimate、convergence/probe fencing、AI Dev snapshot lease/parent admission、AI Redis shared-state、File object staging/cleanup 等步骤均 SUCCESS。
- 重要 SHA 边界：该 PR workflow 的 run HEAD 是 `f3b1255d8d2d14cb84ddda084b7824eff5df8a21`；PR 最终 head 为 `4c3b2c008af42b051ef58284187a4ce58f5de417`，二者不同。因此这是旧 exact-head CI 成功证据，不得冒充最终 PR head / merge commit 验收。
- Backend merge commit `184082a12ed48e1d3e64693a320b101ace0b4494` 的 push workflow `46816321792` CANCELLED；当前 main SHA `9354594452a573792f81aa8e0fe6f2225ac30143` 的 workflow `46816529810` 仍 PENDING，无 jobs。主干验证仍待完成。
- Local Maven/PostgreSQL 和真实 Linux Runner dispatch 仍 NOT_RUN。不得将 CI PostgreSQL IT PASS 扩大为真实 Runner 联调 PASS。


## 2026-12-02 — Frontend main post-merge rerun: AI Dev race acceptance

- Frontend PR #312 is merged at main SHA `25f149102f499036f5c44096c3239f5298bfa1b3`. Main push workflow run `46816504830` is attempt 2 after retrying only the failed AI Dev job.
- Main Typecheck/build PASS; main AI Studio/video E2E PASS. The AI Studio job completed image-editor round-trip, Wan scheduler/precision, video live-refresh recovery and RUNNING-state failed retry.
- First attempt of main AI Dev job: navigation/configuration/MCP grant suite **21 passed, 2 skipped**. Proposal/request race suite **14 passed, 1 skipped, 1 failed**. The failure was `closing the proposal dialog invalidates a pending revocation transition`; the test timed out waiting for POST `/auth/session/login` during its login setup (source line 1190), before the revocation race assertions ran. This is currently classified as an E2E login/session setup failure, not a confirmed product defect.
- Failed job `143239959774` was selectively rerun as job `143244143460`; attempt 2 is IN_PROGRESS. Do not mark main AI Dev E2E PASS until retry finishes. Do not skip or weaken the failing test.
- Backend PR #1120 original CI run `46814564857` completed SUCCESS across unit, alert security smoke and PostgreSQL integration jobs, but its checked SHA was `f3b1255d8d2d14cb84ddda084b7824eff5df8a21`, not final PR head or merge SHA. Backend main run `46817591431` on SHA `cdd70b76b479f7baaa9253fc6cd134cf62542264` remains PENDING with no jobs; main acceptance is NOT_VERIFIED.
- Ops main run `46817059144` PASS; existing 223/223 local evidence for Ops PR #79 remains reusable. Real ComfyUI consumption remains NOT_RUN.
- Local Playwright/Maven/PostgreSQL and real Linux Runner dispatch remain NOT_RUN unless a separately recorded local evidence bundle is supplied.


## 2026-12-02 — Frontend mainline selective rerun completed

- Main push workflow `46816504830`, HEAD `25f149102f499036f5c44096c3239f5298bfa1b3`, attempt 2 completed **SUCCESS**; all 3 jobs PASS: Typecheck/build, AI Studio/video E2E, AI Dev Workbench isolation E2E.
- Selective retry of the initially failed AI Dev job passed. Navigation/configuration/MCP grant suite: **21 passed, 2 skipped**. Proposal/request race suite: **15 passed, 1 skipped**. The prior single login-response timeout did not reproduce; classify as transient E2E login/session setup flake, retain its record, and do not alter product behavior or skip the test.
- AI Studio/video mainline suite passed, including image-editor round-trip, Wan scheduler/precision, video live-refresh recovery and RUNNING-state retry. Skipped cases remain skipped, not passed.
- Backend main run `46817591431`, SHA `cdd70b76b479f7baaa9253fc6cd134cf62542264`, moved from PENDING to QUEUED and still has no jobs at this observation. Main backend validation remains NOT_VERIFIED.


## 2026-12-02 — Backend CI acceptance receipt suite wiring gap

- Source audit found that Backend main `.github/workflows/backend-ci.yml` did not invoke either `AcceptanceAnalysisReceiptPostgresIT` or `AcceptanceAnalysisReceiptServicePostgresIT`. The latter contains signed Runner PASS/FAIL service-level coverage added in PR #1120. Existing broad PostgreSQL CI success therefore did not cover these two classes.
- Opened Draft PR #1121: https://github.com/jake1012wj/onevue-webflux/pull/1121
- Branch `test/ai-dev-acceptance-receipt-postgres-ci-20261202`, exact HEAD `7ad0bb2066a09d9c369ae648aecabbade9af86cd`, base `cdd70b76b479f7baaa9253fc6cd134cf62542264`.
- Adds a dedicated backend PostgreSQL CI step to execute both receipt integration-test classes using the existing disposable PostgreSQL fixture and integration tag override.
- Local Maven/PostgreSQL NOT_RUN. Exact-head PR CI not yet visible at this observation. Keep Draft; do not merge until the new step itself passes.
- Backend main run `46817591431` on SHA `cdd70b76b479f7baaa9253fc6cd134cf62542264`: PostgreSQL job's migrations, Flyway, auth/tenant, AI Studio, AI Dev snapshot lease/parent admission, AI Redis and file object staging steps completed successfully. It did not execute the receipt service tests because the workflow step was absent. Unit and alert jobs were still queued at the last observation.


### 2026-12-02 — Parallel Backend follow-up PRs

- PR #1121 exact HEAD `7ad0bb2066a09d9c369ae648aecabbade9af86cd`: Unit tests PASS; PostgreSQL job IN_PROGRESS; receipt-specific step pending.
- PR #1122 exact HEAD `5fad8697909cbac70f8e0657fd94ed4c67ce0618`: ready-provider missing input-asset service test; run `46819223197` QUEUED.
- Both remain Draft; local Maven/PostgreSQL NOT_RUN. No merge until exact-head CI and local acceptance gates pass.


## 2026-12-02 — PR #1121 receipt PostgreSQL CI exact-head PASS

- PR #1121 exact HEAD `7ad0bb2066a09d9c369ae648aecabbade9af86cd`, workflow run `46818618370`: SUCCESS across Unit tests, PostgreSQL integration and Alert adapter security smoke.
- The newly added receipt-specific PostgreSQL step executed both test classes:
  - `AcceptanceAnalysisReceiptPostgresIT`: 3 passed, 0 failures/errors/skips.
  - `AcceptanceAnalysisReceiptServicePostgresIT`: 6 passed, 0 failures/errors/skips.
- CI wiring gap is closed on this PR head. PR remains Draft because local Maven/PostgreSQL acceptance is NOT_RUN. Real Linux Runner-to-Backend dispatch E2E remains NOT_RUN; do not equate service-level PASS with dispatch E2E.
- PR #1122 exact-head run `46819223197` remains QUEUED at this observation.
- PR #1123 exact-head run `46819834709` remains QUEUED at this observation.


### 2026-12-02 — Current parallel exact-head gates

- PR #1122 ready-provider missing-input-asset test: exact-head run `46819223197`; Alert security smoke PASS; PostgreSQL job still running at file object staging/cleanup; Unit tests queued.
- PR #1123 Secret resolver traversal hardening: current HEAD `55f8fb93d018b44fc3cc4932d6d7a149eeb305cd`; run `46820307770` pending. Includes nested `vault://tenant/../other` rejection.
- No local Maven acceptance evidence available. Both remain Draft.


### 2026-12-02 — PR #1122 PostgreSQL job result

- Exact head remains `5fad8697909cbac70f8e0657fd94ed4c67ce0618`; run `46819223197`.
- PostgreSQL integration job completed SUCCESS: 384 tests, 0 failures, 0 errors, 0 skipped. The suite includes `AiStudioInputAssetAuthorityIT`: 3 passed.
- Unit job was still in progress at the time of this update; Alert adapter security smoke PASS. Do not mark the entire workflow PASS until Unit tests and run conclusion complete.
- The focused ComfyUI ready-provider/missing-input-asset case is a unit/service-level test in the pending Unit job; PostgreSQL authority IT passing does not replace that focused assertion.


### 2026-12-02 — AI Studio #1122 complete; Agent snapshot #1124 opened

- Backend PR #1122 exact HEAD `5fad8697909cbac70f8e0657fd94ed4c67ce0618`, run `46819223197`: all three jobs SUCCESS (Unit, PostgreSQL integration, Alert adapter security smoke). PostgreSQL suite: 384 passed, 0 failures, 0 errors, 0 skipped; `AiStudioInputAssetAuthorityIT`: 3 passed.
- Backend PR #1124 Agent Profile task snapshot: exact HEAD `bcdd8805f2e53195417054cb2c0ecab4fd1c30b3`, run `46820986035` queued/in progress at update time. Local Maven/PostgreSQL NOT_RUN; Draft retained.
- Backend PR #1123 Secret resolver nested traversal hardening: exact HEAD `55f8fb93d018b44fc3cc4932d6d7a149eeb305cd`, run `46820307770` remains pending without a completed job result. Do not treat pending as PASS.


### 2026-12-02 — AI Dev Planner snapshot consumption follow-up

- PR #1124 exact HEAD `c1b77529a84b11fac7a01a55b502ff45f094b1f5`: includes immutable task-time Agent Profile capture and production PLANNER prompt/model-route resolution from that snapshot. CI at exact HEAD: NOT_VERIFIED at documentation time; prior run `46821609999` was pending on prior commit `e49c1acd8b0f5bf88a7e42721873f927a4c96f12`. Local Maven/PostgreSQL NOT_RUN.
- PR #1123 exact HEAD `55f8fb93d018b44fc3cc4932d6d7a149eeb305cd`: workflow `46820307770` pending with no jobs exposed; NOT_VERIFIED, not PASS.
- PR #1122 exact HEAD `5fad8697909cbac70f8e0657fd94ed4c67ce0618`: workflow `46819223197` all 3 jobs SUCCESS; PostgreSQL 384/384 pass.


### 2026-12-02 — Agent Profile role execution coverage audit

- Backend PR #1124 exact HEAD `c1b77529a84b11fac7a01a55b502ff45f094b1f5`: PLANNER production execution consumes frozen prompt + modelRoute. Exact-head workflow run `46821634928` exists but currently exposes no jobs; CI status remains PENDING/NOT_VERIFIED, not PASS. Local Maven/PostgreSQL NOT_RUN.
- Source audit at that exact HEAD: DEVELOPER/CODE_IMPLEMENTATION, REVIEWER/CODE_REVIEW and TESTER/TEST_DESIGN still resolve stage routes without consuming their corresponding frozen Agent Profile. REQUIREMENT_ANALYSIS role ownership is not yet canonicalized. Record these as NOT_IMPLEMENTED, not accepted.
- Backend PR #1123 exact HEAD `55f8fb93d018b44fc3cc4932d6d7a149eeb305cd`, run `46820307770`: three jobs are now QUEUED (Unit, PostgreSQL integration, Alert adapter security smoke). This is not a completed acceptance result; keep Draft. Local Maven NOT_RUN.
- PR #1122 remains exact-head CI PASS from run `46819223197`; PostgreSQL 384 passed, 0 failures/errors/skips, all three jobs SUCCESS.


### 2026-12-02 — Frozen role execution follow-up PR #1125

- PR #1125 is Draft and stacked on PR #1124 branch. Current exact head `f153ddb055e110fb990205a754f0e679673f18ce`; base `c1b77529a84b11fac7a01a55b502ff45f094b1f5`.
- Source changes wire DEVELOPER/CODE_IMPLEMENTATION, REVIEWER/CODE_REVIEW and TESTER/TEST_DESIGN to task-snapshot Agent Profiles through shared `TaskAgentProfileBinding`; preserve stage generation parameters and stage version, only overriding modelRoute and appending bounded role guidance.
- Focused unit tests cover role route override, stage parameter preservation and legacy fallback. Exact current-head CI: NOT_VERIFIED (run `46823383551` belongs to earlier head `7fa558efa3faca18b6a09a94d3250b5e50acf359`; no completed run for current head surfaced at update time). Local Maven/PostgreSQL NOT_RUN.
- PR #1123 run `46820307770`: PostgreSQL integration IN_PROGRESS; Unit and Alert security jobs QUEUED. No completed overall conclusion.
- PR #1124 exact head `c1b77529a84b11fac7a01a55b502ff45f094b1f5`, run `46821634928`: all three jobs QUEUED at latest check; not PASS.
- PR #1122 remains PASS from exact-head run `46819223197`.


### 2026-12-02 — Exact-head workflow status refresh

- PR #1123 run `46820307770`, exact HEAD `55f8fb93d018b44fc3cc4932d6d7a149eeb305cd`: PostgreSQL integration job SUCCESS; Unit and Alert adapter security smoke remain QUEUED; overall run QUEUED, not PASS.
- PR #1124 run `46821634928`, exact HEAD `c1b77529a84b11fac7a01a55b502ff45f094b1f5`: all three jobs QUEUED; overall run QUEUED.
- PR #1125 current exact HEAD `f153ddb055e110fb990205a754f0e679673f18ce`, run `46823481998`: PENDING, no jobs exposed. Prior run `46823383551` is for superseded HEAD `7fa558efa3faca18b6a09a94d3250b5e50acf359` and is excluded.
- Local Maven/PostgreSQL acceptance remains NOT_RUN for all three PRs. All remain Draft.


### 2026-12-02 — PR #1123 branch refresh supersedes earlier acceptance SHA

- PR #1123 has since advanced/rebased; current exact HEAD is `939393ffe9ac0429c9ec4486e3175e9cd3184b91`, current base SHA `2b12d2e60d137c9142dbb4f069b68c85928a07b7`.
- Current exact-head run `46823184975` is PENDING with no jobs exposed. Earlier run `46820307770` and its PostgreSQL job SUCCESS belong to superseded HEAD `55f8fb93d018b44fc3cc4932d6d7a149eeb305cd`; do not carry that PASS evidence forward to the new head.
- PR #1123 remains Draft; local Maven NOT_RUN. Re-run acceptance on current HEAD.


### 2026-12-02 — Mainline merge and refreshed Agent Profile PR heads

- PR #1123 merged successfully; merge commit `de3b417f3c0dcc1f92b2ee755cb98b4a94264ad3`. This is the current main SHA at the time of refresh.
- PR #1124 rebased onto main: exact base `de3b417f3c0dcc1f92b2ee755cb98b4a94264ad3`, exact HEAD `8ff3d5869ddd7ebff8f2906a0d29bca5af533db3`, GitHub mergeable=true. Run `46824666327` PENDING.
- PR #1125 rebased onto refreshed #1124: exact base `8ff3d5869ddd7ebff8f2906a0d29bca5af533db3`, exact HEAD `8262eec676c7e559786cad067c3983e321b2295c`, GitHub mergeable=true. Run `46824708424` PENDING.
- PR #1125 adds `TaskAgentProfileSnapshotDriftPostgresIT` covering task creation with profile v4, live profile mutation to v5, and proving existing task snapshot remains v4 while later task captures v5. Source coverage exists; PostgreSQL acceptance remains PENDING until CI job completes. Local Maven/PostgreSQL NOT_RUN.
- All current PRs #1124/#1125 remain Draft. Do not use historical workflow results from superseded SHAs.


### 2026-12-02 — Requirements Analyst role and refreshed exact-head gates

- Backend PR #1125 current base main SHA `03d2e5376d7ef7549ea4993255a1ffc4e274858d`, exact HEAD `fa681914a372c439770875860c276b27778424c3`, run `46825918001` PENDING/no jobs exposed; GitHub mergeable=true; Draft.
- Backend PR #1126 stacked on #1125 exact HEAD `fa681914a372c439770875860c276b27778424c3`, exact HEAD `8f854987e88e137841d39f2a708c6d0a65638917`, run `46825959698` PENDING/no jobs exposed; GitHub mergeable=true; Draft.
- Frontend PR #313 base `25f149102f499036f5c44096c3239f5298bfa1b3`, exact HEAD `fdc1e0ebe4f6c04aaf751cef0782eed766921955`, run `46825441938`: Typecheck/build SUCCESS, AI Dev isolation E2E SUCCESS, AI Studio/video E2E IN_PROGRESS; GitHub mergeable=true; Draft.
- PR #1123 merged at `de3b417f3c0dcc1f92b2ee755cb98b4a94264ad3`.
- PR #1124 is CLOSED with API merged=false; however current mainline `03d2e5376d7ef7549ea4993255a1ffc4e274858d` contains the Planner task-snapshot implementation (verified from source). Do not report PR #1124 as merged; use the current main source baseline and keep this PR metadata discrepancy visible.
- Backend #1125/#1126 local Maven/PostgreSQL NOT_RUN; frontend local acceptance NOT_RUN. No PR merge is authorized by pending/in-progress CI alone.


## 2026-12-02 — Corrected role migration and current status

- Backend #1126 exact HEAD `16a6e8affcb355d91ff3d060c05115ed4e19a185`: V250 (not V249) adds REQUIREMENTS_ANALYST; FlywayMigrationIT asserts the database check constraint contains the new role. Exact-head CI run `46826763274` PENDING.
- Frontend #313 exact HEAD `fdc1e0ebe4f6c04aaf751cef0782eed766921955`: run `46825441938` all three jobs PASS (Typecheck/build, AI Dev isolation E2E, AI Studio/video E2E). Local acceptance NOT_RUN.
- Backend #1125 exact HEAD `fa681914a372c439770875860c276b27778424c3`, run `46825918001` PENDING. Both backend PRs remain Draft.
- Overall Agent Profile orchestration remains IN_PROGRESS, not PASS; local Maven/PostgreSQL NOT_RUN.


### 2026-12-02 — Mainline integration and follow-up acceptance

- Backend main now points to `0beaadb2e69e02d1be277a216aa12cfe23293157`. Commit `44cb295be918ad3c0bd184b7470ebaf651bd8ba8` adds the Agent Profile role orchestration and V250; `0beaadb2...` updates a PostgreSQL test constructor cast.
- PR #1125/#1126 metadata both CLOSED / merged=false, despite main merge commit `44cb295...` having #1126 head `30f0f4a6...` as its second parent. Record actual source presence separately from PR metadata.
- Mainline workflow run `46827243855` for exact HEAD `0beaadb2...` PENDING/no jobs exposed; local Maven/PostgreSQL NOT_RUN.
- PR #1127 test-only Flyway assertion: exact HEAD `1928d682dfe766bf568d8cb0543b5f15090b7416`, run `46827376026` QUEUED; mergeable=true, Draft.
- Frontend PR #313 exact HEAD `fdc1e0ebe4f6c04aaf751cef0782eed766921955`, run `46825441938` all three jobs SUCCESS; local frontend acceptance NOT_RUN, Draft.
- AI Studio V249 migration is already present on backend main; do not reuse V249. The analyst role uses V250.


## 9. 核心业务冻结与模块增量验收（2026-12-07）

所有新模块开发、模块拆分/迁移/整合，必须先读取 `knowledge/core-business-boundary.md`。每个 PR 增加 `core_impact` 声明：`NONE`、`METADATA_ONLY`、`SHARED_CONTRACT` 或 `CORE_SECURITY`，并列出触及的核心域、契约变化、required suites 和可复用证据。

- `MODULE_ONLY`：只运行模块编译/单测/API/状态/权限/模块 E2E；核心登录/MFA E2E 标记 REUSE，不重跑。
- `METADATA_ONLY`：追加菜单、权限资源或 Gateway route 声明时，运行注册一致性、租户/角色映射、模块 API smoke 和前端 route-menu-authz；核心登录 E2E 不重跑，只做模块登录后导航 smoke。
- `SHARED_CONTRACT`：运行受影响消费者 contract tests 和依赖模块 focused tests；仅当认证、会话、租户或授权契约被触及时增加核心安全验收。
- `CORE_SECURITY`：登录、JWT、BFF session、Cookie/CSRF、MFA、Gateway security chain、TenantContext、RBAC evaluator、全局认证客户端或权限守卫变化，必须运行核心单测、API security、租户隔离、核心登录/MFA E2E 和受影响模块 smoke。
- 模块接入默认优先使用既有扩展点，不得为单个模块无方案地改变核心登录/认证/会话/授权实现。若确需修改核心业务（例如安全缺陷修复、平台级需求、公共契约演进或兼容性修复），必须先提交并评审完整方案，明确目标行为、精确文件/API/数据/调用链、兼容性与安全影响、替代方案、迁移/回滚/故障处理、分层测试矩阵和证据/退出标准；评审通过后实施。实施超出已评审范围时先更新方案。
- 不允许把模块 fixture、导航映射或模块 API 的问题通过改变全局登录逻辑解决；必须先区分核心回归、模块集成缺陷和环境故障。
- 变更分类基于实际 diff 和调用依赖，不仅基于 PR 自述。核心路径命中但未声明影响时，验收计划必须阻断并要求人工架构审查。
- 证据复用仍遵守第 3 节：历史 suite 证据只能作为 REUSE 基线，不代表当前 HEAD 新 PASS。精确 SHA、本地 Runner 证据和 NOT_RUN/NOT_VERIFIED 规则不变。

核心业务不是永久冻结；路径命中用于确定影响和回归，不代表禁止修改。自动 diff gate 尚未落地前，以上为强制人工门禁；不得声称系统已经自动阻止核心路径改动。
