# AI Dev：ACCEPTANCE_ANALYSIS 验收分析

- feature_key: `ai-dev.acceptance.analysis-orchestration`
- module: `ai-dev`
- status: PARTIAL (V248 evaluator/immutable receipt implemented; signed service-level PASS/FAIL and live trusted Runner dispatch remain)
- menu_key / route / component: UNKNOWN; verify actual menu vs task workflow step
- canonical history: `knowledge/ai-dev-acceptance-lifecycle.md`

## 目标
根据不可变需求计划、人工接受的 TEST_DESIGN 和可信 Runner 逐用例结果，生成可追溯的逐验收标准 PASS/FAIL/NOT_RUN 结果。

## 输入与约束
- 读取 READY task plan 和 requirement catalog digest。
- 必须存在 ACCEPTED TEST_DESIGN，且其 plan digest 与当前计划完全一致。
- 每个 TEST_DESIGN testCase 的 executionSelectors 必须映射到 Runner 的可信 test IDs。
- 只读取与 tenant/task/runtime snapshot/grant/target SHA 完全绑定且 HMAC 校验通过的持久化 Runner evidence。
- CODE_REVIEW 仅为 advisory evidence，不能替代 Runner 测试证据。
- 缺失、过期或不匹配的证据为 NOT_RUN；确认失败为 FAIL；不能推断 PASS。

## 输出与持久化
- 每个 requirement 独立输出 PASS/FAIL/NOT_RUN，并生成 overall verdict。
- 生成不可变、幂等 receipt，绑定 tenant/task/plan digest/design ID/patch attempt/target SHA/evidence IDs/evaluator version。
- 复用现有 V248 receipt service，不重复创建 evidence ledger、HMAC verifier 或 grant lifecycle。

## 当前实现与验收
- Backend PR #1111 已合并并有本地证据记录：unit 1735/0，full IT exit 0。
- Backend PR #1113 已合并 V248 evaluator/immutable receipt；主线验收摘要记录 exact HEAD `93fd6202` full unit 1736/0、full IT exit 0 PASS。
- Backend PR #1116 持久化人工 `executionSelectors`；PR #1118 补充跨用例重复 selector、重复 case ID、超长 selector 边界测试，exact HEAD `1c4c0374` unit 1741/0、IT PASS，merge `172c8be2`。
- Backend PR #1119 增加 receipt PostgreSQL 约束与 service lifecycle IT，当前 refreshed HEAD `19aadff3a6fb864dfbc4fdbfb4de1cd4a44488be`；backend-ci #7065 QUEUED，本地 Maven/JUnit/PostgreSQL NOT_RUN。其服务级 fixture 当前只覆盖无效签名的 fail-closed NOT_RUN，不覆盖 HMAC-valid PASS/FAIL。
- Frontend PR #311 的 TEST_DESIGN 用例详情分页和 8 个 canonical AI Dev route scroll 断言已合并；exact HEAD `fea338fc` build/tsc + workbench E2E PASS，`e2e-react` PASS。ESLint 单独证据未在主线摘要列出，保持 NOT_VERIFIED。
- 真实 Linux bubblewrap Runner 注册、workspace dispatch 和完整 signed evidence ingestion 仍是独立未完成门禁。

## 验收
plan/design digest mismatch、未审核设计、selector 缺失/重复/跨 case、签名失效、grant/runtime/target SHA 不匹配、部分/全部 SKIPPED、测试失败、幂等重复、并发 receipt、租户隔离、不可变性和 PostgreSQL 迁移。


## TEST_EXECUTION Runner integration status (2026-12-02)

- Backend source already includes the privileged dispatch controller/service, grant issuer/lifecycle, Linux process transport and HMAC result verifier. Endpoint: `POST /ai-dev/v1/test-execution/grants/{grantId}/dispatch`; it is fail-closed behind dispatch + grants + trust deployment flags and a dedicated permission.
- Ops source already includes the isolated bubblewrap Runner with a fixed Python unittest profile and signed result protocol. The Ops runner acceptance index still says live bubblewrap execution is NOT_RUN.
- Status is therefore **IMPLEMENTED IN SOURCE / DEPLOYMENT DISABLED / LIVE CROSS-REPO ACCEPTANCE NOT_VERIFIED**, not "dispatch not implemented". Existing transport unit tests are not a substitute for live registered disposable workspace execution.
- Remaining acceptance: provision three independent key domains and runner registration; register a disposable workspace at exact approved HEAD; enable the three deployment gates in an isolated test environment; execute exit-0 and exit-nonzero workloads; verify signed evidence is consumed/persisted and grant replay is rejected; record exact local Ops + Backend evidence.


## 2026-12-02 verification correction — signed PASS/FAIL PostgreSQL service coverage

This section supersedes the older paragraph above that described PR #1119 as the current receipt lifecycle gate.

- Backend PR #1120 added two service-level cases in `AcceptanceAnalysisReceiptServicePostgresIT`: cryptographically valid TEST_EXECUTION V2 PASS and FAIL reports pass through the real `AiDevTestExecutionResultVerifier` and `AcceptanceAnalysisReceiptService`, with tenant/task/project/workspace/target SHA/profile/runner/grant/request binding and canonical report digest.
- PR #1120 merged as `184082a12ed48e1d3e64693a320b101ace0b4494`; final PR head `4c3b2c008af42b051ef58284187a4ce58f5de417`.
- Backend CI run `46814564857` completed SUCCESS across unit tests, alert security smoke, and PostgreSQL integration tests. Its tested SHA was `f3b1255d8d2d14cb84ddda084b7824eff5df8a21`, and source inspection confirms that SHA includes both signed PASS/FAIL tests. The tested SHA is not the final PR head; keep this distinction explicit.
- Merge push workflow `46816321792` was CANCELLED; main workflow `46817263044` for subsequent main SHA `108db8e67b4ea2f56de7d39668f0dc7ba0e6c43b` was PENDING with no jobs at last check. Final merge/main exact-head CI remains PENDING.
- Local Maven/JUnit/PostgreSQL and live trusted Linux Runner dispatch from Ops remain NOT_RUN. This is deterministic signed-fixture service acceptance, not live cross-repository Runner acceptance.
