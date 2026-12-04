# AI Studio：图片与视频创作

- feature_key: `ai-studio.media-generation`
- module: `ai-studio`（现有 `onevue-ai`）
- status: IMPLEMENTED_WITH_PROVIDER_GATES (workflow execution and provider-specific behavior require per-provider evidence)
- menu_key / route / component: UNKNOWN
- source: `onevue-webflux/README.md` module boundary; exact source SHA NOT_VERIFIED

## 目标
承载现有 AI 图片、视频、ComfyUI 创作和工作流执行，不将媒体创作迁入 AI Dev。

## 功能边界
- 图片/视频创作任务、工作流、执行状态、输入/输出资产和 Provider 状态属于 AI Studio。
- Provider 不可用、Ollama/ComfyUI 未安装或未配置时，显示可操作提示，不将依赖缺失伪装成成功或仅抛技术错误。
- 上传输入资产成功不等于工作流真正消费输入；必须区分 upload/readback 与 workflow-consumption 验收。
- ComfyUI workflow 需使用当前安装环境适配的 API workflow，不猜测模型名或自定义节点图。

## 当前验收证据边界
- Ops PR #75 的本地验收证明上传 + 输入 readback；live provider NOT_RUN。
- Ops PR #76 exact CI 215/215 PASS，覆盖 mock workflow input binding / prompt submit / history poll / output readback；本地验收和 live ComfyUI workflow consumption NOT_RUN。
- Backend issue #982 的 I2I/Inpaint 等真实 workflow consumption 仍是单独门禁。

## 验收
任务创建、输入校验、上传、workflow 消费、执行/取消/超时、输出回读、资产入库、权限/租户隔离、Provider 缺失提示、失败重试和资源预算。

## 待核实
具体图片/视频菜单层级、路由组件、每个 Provider/工作流支持矩阵、API/数据表及当前本地验收证据。


## 2026-12-02 PR #76 baseline refresh
- Ops PR #76 branch refreshed to exact HEAD `7d96e7aae229bd07cc9e89f5664d30482009fef8`, true two-parent merge with latest Ops main `22ef1ae9843f19af14c5b8d196a37b346f963e54`; 8 ahead / 0 behind.
- Previous 215/215 workflow PASS was for superseded SHA `5933884b...`; fresh exact-head run not yet observed.
- Local Ops acceptance and live ComfyUI workflow execution remain NOT_RUN; no live provider PASS is claimed.


### Refreshed Ops PR #76 exact-head workflow
- New branch HEAD `7d96e7aae229bd07cc9e89f5664d30482009fef8`; 8 ahead / 0 behind current Ops main.
- Exact-head workflow `46800567341` SUCCESS: Python compile PASS, 215/215 unit tests PASS, JSON Schema PASS.
- Local Ops acceptance and live ComfyUI workflow consumption remain NOT_RUN. The workflow validates mocked contract behavior only; it does not establish a live Provider PASS.


## 2026-12-02 — Ops workflow smoke exact-tree reconciliation

- Ops PR #76 was closed by the repository workflow (GitHub reports `closed`, `merged_at=null`); do not describe the PR metadata as a formal merge.
- The three PR #76 changed files are present on Ops `main` with the exact same blob SHAs as PR head `5933884b67dc2a65deb05e8aa877123c6f5d05d1`: smoke script `180cc823fff92c85c026317d56f655342e28e4a5`, tests `af03cfc29ee3eec98d1dad7a572344c85f47ddbe`, documentation `3a250c216118eaf89fc3fdbbdf989f880f7449b2`.
- Exact-head CI run `46798258591` / #980: Python compile PASS, JSON Schema PASS, 215/215 tests PASS. Classify as CI_SUPPLEMENTAL PASS only. Local Ops acceptance on this exact SHA remains NOT_RUN.
- The workflow lane accepts an operator-supplied ComfyUI API-format graph, binds the exact uploaded filename into `LoadImage.inputs.image`, submits `POST /prompt`, polls `GET /history/{prompt_id}`, and validates output-image readback. Without a supplied graph, the result must remain `workflow_consumption=NOT_RUN`.
- Live ComfyUI execution remains NOT_RUN. Tenant-authenticated OneVue staging, real I2I/Inpaint/IP-Adapter production graph round-trip, and provider-side cleanup remain separate gates. Cleanup remains BLOCKED pending an explicit provider input-directory ownership and supported janitor/delete contract.
- Do not rerun the stable 215-test mock suite unless its script/tests/schema dependencies change; next targeted acceptance is live-provider execution with a supplied URL, fixture, API workflow and recorded ComfyUI build/custom nodes.


## 2026-12-02 — ComfyUI single input binding hardening

- Ops PR #78: https://github.com/jake1012wj/onevue-ops/pull/78
- Exact HEAD `859b853304415776b26c901dae1ace1d2c73567f`; four commits ahead / zero behind current Ops main at PR creation.
- Smoke now rejects any workflow unless exactly one filename placeholder exists and exactly one LoadImage.inputs.image node binds it. Two regression tests cover duplicated LoadImage placeholders and an unrelated SaveImage placeholder.
- Exact-head CI run `46813672511`: Python unit tests + compile IN_PROGRESS; JSON Schema QUEUED at last check. Local tests, live ComfyUI workflow, and tenant-authenticated OneVue I2I/Inpaint/IP-Adapter remain NOT_RUN.
- The live provider lane remains separate from the existing 215-test mock suite.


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


## 2026-12-02 — AI Studio missing input asset error contract repair

- Frontend workflow `46811756506` attempt 2 completed with Typecheck/build PASS and AI Dev E2E PASS. AI Studio image editor suite had 9 passed / 1 skipped / 1 failed.
- Single failure is an obsolete expected code: actual response HTTP 400 `AI_STUDIO_INPUT_ASSET_UNAVAILABLE`; test expected `AI_STUDIO_MODEL_DEPENDENCY_NOT_READY`. This attempt did not fail on login.
- Frontend PR #312: https://github.com/jake1012wj/onevue-admin/pull/312, exact HEAD `00937e7164b7fba4351555230e833460f3b95ab8`; CI `46814690570` was running. The fix changes only expected msgCode and preserves HTTP status, toast and no-execution checks. Local Playwright NOT_RUN.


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


### 2026-12-02 — PR #312 精确 HEAD 续验

- Frontend PR #312 HEAD `81f0899ffdf853729a3ab89fff76cac6bf7c2c50` / run `46815623373`：Typecheck/build、AI Dev isolation、video last-frame continuation、quick T2I/I2I sampler 均 PASS。
- AI Studio/video main E2E 已完成并 PASS；image-editor upload round-trip 正在执行；Wan scheduler/precision、video live-refresh recovery、RUNNING 状态失败重试仍待执行。整个 E2E job 尚未完成。
- 缺失资产专用错误 `AI_STUDIO_INPUT_ASSET_UNAVAILABLE` 不由当前 shared model-not-ready fixture 覆盖，状态仍 NOT_VERIFIED；不得把模型依赖 preflight 的断言当作专用资产分支验收。
- Local Playwright NOT_RUN；PR 保持 Draft。


### 2026-12-02 状态再次刷新

- 更正上一节：Image editor upload round-trip 已从 IN_PROGRESS 转为 PASS。
- Frontend PR #312 exact HEAD `81f0899ffdf853729a3ab89fff76cac6bf7c2c50` / run `46815623373` 当前仍在执行 Wan scheduler/precision E2E；Typecheck/build、AI Dev isolation、video last-frame continuation、quick T2I/I2I sampler、AI Studio main suite、image-editor round-trip 均 PASS。
- Video live-refresh recovery 与 RUNNING 状态失败重试尚未完成；完整 E2E job 仍 IN_PROGRESS。Local Playwright NOT_RUN。


### 2026-12-02 — PR #312 完整 E2E 通过并合并

- PR #312 已 MERGED，merge commit `25f149102f499036f5c44096c3239f5298bfa1b3`。
- 精确 PR HEAD `81f0899ffdf853729a3ab89fff76cac6bf7c2c50` 的 run `46815623373` 全部成功：Typecheck/build、AI Studio/video E2E、AI Dev isolation E2E 三个 job 均 PASS。
- AI Studio/video job：Wan scheduler 17 passed / 5 skipped；video live-refresh recovery 1 passed；FAILED segment retry while execution RUNNING 1 passed；image-editor round-trip PASS。Skipped 仍是 SKIPPED。
- Merge commit 的 main push run `46816504830` 当时 QUEUED，待主干 run 结束后再登记主干状态。
- Dedicated `AI_STUDIO_INPUT_ASSET_UNAVAILABLE` ready-provider fixture 仍 NOT_VERIFIED；本 PR 的 shared fixture 验证的是模型依赖 preflight。


## 2026-12-02 — Ready-provider missing input asset coverage

- Backend PR #1122: https://github.com/jake1012wj/onevue-webflux/pull/1122
- Exact HEAD `5fad8697909cbac70f8e0657fd94ed4c67ce0618`, base `cdd70b76b479f7baaa9253fc6cd134cf62542264`.
- Adds a focused ComfyUI dependency service test with provider enabled/reachable, checkpoint present in live object_info, and a tenant-scoped LoadImage asset that returns authoritative not-found. It asserts the final report contains a missing `INPUT_ASSET` dependency and blocks execution independently of model dependency failure.
- This does not introduce a new public error code: the existing execution submit path reports blocked dependencies as `AI_STUDIO_MODEL_DEPENDENCY_NOT_READY` with the detailed report.
- Exact-head workflow run `46819223197` is QUEUED. Local Maven NOT_RUN. Keep Draft until unit CI passes and local evidence is recorded.


## 2026-12-04 Studio / Configuration 运行时归属更新

- ComfyUI 配置入口当前位于 AI Configuration 的 /ai/configuration/comfyui，但 Provider 状态、节点信息、运行时版本和审计 API 仍由 onevue-ai-studio 提供。
- ComfyUI 运行时配置 Controller 当前只读；页面不得展示浏览器端编辑 endpoint/Secret 的能力。写入/发布/回滚需单独的版本化事务服务。
- Ollama 旧独立菜单 hash 已规范化到 AI Studio 统一模型中心；Ollama 不归 AI Configuration Provider 凭证管理。
- 当前 Frontend main 35ac8ff8c4dcee98c6dd2ebe46859e58fbf14312、Backend main ccef2184ab86982d6abf764ab731fa2955f28133。真实 ComfyUI 生成、运行时配置发布回滚和本地 E2E 均 NOT_RUN。
