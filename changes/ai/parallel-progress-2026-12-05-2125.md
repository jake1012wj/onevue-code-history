# OneVue AI Studio / AI Dev 并行推进补充（2026-12-05 21:25 +0800）

## AI Dev：Backend #1400 stale migration branch safely replaced

### Latest-main review
- Fresh compare showed current Backend main `61e0058ce60da23decd0d45970edfb304f629b00`.
- Main already contains V278 and migration boundary baseline 180.
- Old PR #1400 was based on `15de93e206a05bc5b43c984d1ba2e5488029b6f9`, 9 commits ahead / 8 behind, and attempted to add V278 again.
- This would collide with an already-present Flyway migration version. Commented and closed #1400 as superseded, without merge.

### New PR #1401
- URL: https://github.com/jake1012wj/onevue-webflux/pull/1401
- Branch: `fix/ai-dev-target-ref-v279-unicode-parity-20261205`
- Base: `61e0058ce60da23decd0d45970edfb304f629b00`
- HEAD: `c150ebdf3febccdc6b95cfe401f364a1e568e06c`
- Compare: 5 commits ahead / 0 behind.
- OPEN / Draft.

### Code changes
- New migration V279 adds a full replacement of the provenance CHECK and closes the V278 gap: V278 rejected exact `.` / `..` path segments but did not reject all dot-prefixed segments such as `.hidden`; V279 adds `target_ref !~ '(^|/)[.]'`.
- AI-domain migration baseline advances 180 -> 181.
- Java `CanonicalGitTargetRef` now uses `codePointCount(0, ref.length())` for the 512 limit, matching PostgreSQL `length()` for Unicode code points rather than Java UTF-16 code units.
- Java rejects unpaired high/low surrogates before persistence.
- Tests cover the exact 512/513 code-point boundary with supplementary-plane characters and malformed surrogate inputs.
- Migration contract test covers V279's dot-prefix predicate and length bound.
- Static re-read verified the final Java backslash literal is syntactically escaped correctly; this is source review, not compilation.

### Exact-head acceptance
- Run #8561 / ID `47522174412`: QUEUED.
- Jobs materialized: PostgreSQL integration tests, Unit tests, Alert adapter security smoke; all queued with steps=null.
- Artifacts=0.
- Local Maven/JUnit, Flyway full replay, PostgreSQL positive/negative constraints, migration boundary guard: NOT_RUN.
- PR #1401 remains Draft; no merge; TEST_EXECUTION remains disabled.

## AI Studio：legacy Ollama menu deduplication

### Static finding
- `AI_MENU_COMPONENT_ROUTES` and `AI_MENU_PATH_ROUTES` already map both the legacy Ollama page/path and the canonical model center to `aiStudioModels`.
- The fallback navigation builder deduplicates by canonical route key, but the primary backend menu-tree `buildGroups()` path did not.
- If backend returns both legacy Ollama and canonical model-center nodes, primary navigation could render duplicate entries with the same route key.
- `navI18n.ts` still mapped `/ai/studio/ollama` and `Ollama 模型管理` to a separate `nav.aiStudioOllama` translation key.

### New PR #380
- URL: https://github.com/jake1012wj/onevue-admin/pull/380
- Branch: `fix/ai-studio-model-center-menu-dedup-20261205`
- Base: Admin main `d0e05fb6d0861d2199e4f38143ce57238eef49bd`
- HEAD: `f5b550de38adefb895e686c544c6de773735947a`
- Compare: 2 commits ahead / 0 behind.
- OPEN / Draft.
- Primary menu-tree path now deduplicates by canonical AdminRoute key.
- Legacy Ollama path/name now maps to the same `nav.aiStudioModels` i18n key.
- Existing legacy route aliases remain, so bookmarks/backend menu records still route to the canonical Model Center.
- AI Dev menu routing and grouping were not changed.

### Exact-head acceptance
- Run #2721 / ID `47522462080`: COMPLETED / FAILURE.
- Typecheck and build: FAILURE, but steps=null and logs_url=null.
- Authenticated AI Studio/video E2E and AI Dev isolation E2E: SKIPPED.
- Artifacts=0.
- No source-level failure diagnosis is possible from this job record; it does not prove the PR code failed or passed.
- Local TypeScript, ESLint, Vite build and authenticated browser E2E: NOT_RUN.
- PR #380 remains Draft.

## Shared acceptance / release boundary
- Old Backend #1400 closed as superseded, not merged.
- Backend #1401 and Admin #380 are independent Draft PRs.
- AI Studio and AI Dev remain separate route/menu domains.
- No local runtime/build/test execution was available in this turn.
- Do not merge either PR until exact-head CI provides populated steps/logs and required local acceptance is completed.
- TEST_EXECUTION remains disabled.


## Follow-up: Ops Runner Unicode parity (2026-12-05 21:35 +0800)

- Static cross-repository review found Python Runner's target-ref validator already uses Python len(str), which counts Unicode code points and therefore matches PostgreSQL length() and Backend's updated Java codePointCount().
- However, Python's validator still accepted lone surrogate code points U+D800–U+DFFF, while Backend now rejects unpaired UTF-16 surrogates. Runner validator now rejects this range.
- Added Ops tests for the exact 512/513 supplementary-plane code-point boundary and isolated high/low surrogate cases.
- Ops PR #107 latest HEAD: 47a685189b29c4ccb31a4e5f05c6b8ce193aa649, 11 ahead / 0 behind current main.
- Exact-head Run #1224 / ID 47522732601: all four jobs completed FAILURE; Jobs API returned steps=null, explicit steps API returned empty arrays, logs unavailable, artifacts=0. This is not diagnosable as a source failure or pass.
- Local Python compile/unit, Bash/schema and temporary-Git acceptance remain NOT_RUN. PR #107 remains Draft. TEST_EXECUTION remains disabled.
- Latest recheck: Backend #1401 Run #8561 still has three queued jobs and no steps/artifacts; Admin #380 Run #2721 has build failure with no steps/logs, authenticated E2Es skipped and no artifacts. Local acceptance for both remains NOT_RUN.


## Follow-up: AI Studio regression and Actions runner diagnosis (2026-12-05 21:45 +0800)

- Admin PR #380 now adds `e2e/ai-studio-model-center-menu-dedup.spec.ts`. The authenticated fixture replaces existing canonical/legacy model menu nodes with both `ai/AiStudioModelCenterPage` and legacy `ai/AiStudioOllamaPage` entries under `/ai/studio`, then asserts only one visible `统一模型中心` entry and verifies the route opens the unified model center.
- The new spec is included in the frontend-ci ESLint target list and authenticated AI Studio/video Playwright command. Admin #380 now compares 5 commits ahead / 0 behind; latest HEAD `5b4522dceea6dc7b02452f8f0c94747d5355f6d1`.
- Exact-head Admin Run #2724 (`47523104325`) completed failure, but raw Actions Jobs API shows the build job ran from 13:05:33Z to 13:05:35Z with `runner_id=0`, empty runner_name and `steps=[]`; both self-hosted E2E jobs were skipped; artifacts total_count=0.
- Raw Actions Jobs API for Ops Run #1224 (`47522732601`) shows all four Ubuntu jobs failed in ~2 seconds with `runner_id=0`, empty runner_name and empty steps. Backend Run #8561 (`47522174412`) shows all three jobs queued with `runner_id=0`, empty runner_name and empty steps.
- This cross-repository pattern identifies a GitHub Actions runner-assignment / infrastructure failure before job steps begin. It does not diagnose TypeScript/Python/Java source failures and must not be counted as executed tests or acceptance.
- Admin #380, Ops #107 and Backend #1401 remain Draft. Local TS/ESLint/Vite/Playwright, Python/Bash/schema, Maven/JUnit/Flyway/PostgreSQL acceptance remain NOT_RUN. TEST_EXECUTION remains disabled.

- Follow-up test hardening: the new Playwright spec explicitly expands the AI Studio navigation group before asserting the single model-center entry. Latest Admin #380 HEAD is now `c26882d8767791ffebf16e92d5adbbe4b509311d`, 6 commits ahead / 0 behind. No workflow run is yet associated with this final HEAD at the time of this update.

- Final Admin #380 HEAD `c26882d8767791ffebf16e92d5adbbe4b509311d` exact-head Run #2725 (`47523243228`) reproduced the same runner outage: build failed in ~2 seconds with `runner_id=0`, empty runner_name and zero steps; both authenticated E2E jobs skipped. New regression remains NOT_RUN.


## AI Dev provider authorization boundary review (2026-12-05 21:50 +0800)

- Re-read current Backend main project boundary. `ProjectService.gitConnection()` reads only the tenant-scoped `ai_dev_project` row and explicitly does not resolve credentials or call a remote provider; `providerAuthorized=false` is truthful. Branch/commit/PR query endpoints validate pagination and project tenant scope, then return stable 409 `GIT_CONNECTION_NOT_ENABLED` until a provider adapter is enabled.
- `PlatformAiDevSecretResolver` validates opaque secret references and positive immutable versions, derives tenant from `TenantContext`, blocks platform-admin resolution, and fixes the purpose server-side. It currently tries `AI_MODEL_PROVIDER` then falls back to `AI_DEV_MODEL_PROVIDER` on any error.
- The product-neutral `PlatformSecretResolver` SPI currently exposes only `Mono<String>` and has no typed missing-secret/not-found signal. Therefore the fallback can mask permission, revocation, timeout, or backend outage errors. Do not implement the provider auth adapter by interpreting all errors as missing secrets. Required prerequisite: introduce a typed not-found exception/result at the platform secret SPI and fallback only on that exact missing-purpose/reference condition; preserve all other failures.
- This is static source review only; no code change or runtime acceptance claimed. Next AI Dev slice remains tenant/project-scoped provider authorization reference + read-only provider port, with secret refs only (no plaintext), explicit 401/403/409/502 mapping, and tests for missing vs denied vs unavailable secret backend.


## Post-merge alert: Backend #1401 merged before acceptance evidence

- Recheck observed Backend PR #1401 is now MERGED at `2026-12-05T13:07:13Z`; merge commit `698b6f32151260f051dc5b13f244e4cf2b87c243`; main HEAD `b5771e927bd865b850a5a2034fef3a9f3b65da0e`. This merge was not initiated by the assistant in this turn.
- Confirmed main contains V279 migration and AI migration baseline 181.
- At merge time, exact-head Run #8561 still had three jobs queued with `runner_id=0`, empty runner_name and no steps; local Maven/JUnit/Flyway/PostgreSQL acceptance was NOT_RUN. Therefore classify this as code merged but acceptance incomplete, not verified/pass.
- Required post-merge acceptance: full Flyway replay on clean and upgrade DBs, PostgreSQL positive/negative target_ref constraint cases, Java unit tests including supplementary code-point boundaries and malformed surrogates. Keep TEST_EXECUTION disabled until these checks pass.

- Post-merge main push workflow Run #8563 (`47523259313`) has been created with status PENDING; no jobs or artifacts are materialized yet. This is not acceptance evidence.


## AI Dev typed missing-secret fallback hardening (2026-12-05 22:00 +0800)

- Opened Backend PR #1402, Draft: `fix/ai-dev-secret-not-found-fallback-20261205`, HEAD `f9715b310d0f27440c37cb27bb715f21a7d51745`, 8 commits ahead / 0 behind main `b5771e927bd865b850a5a2034fef3a9f3b65da0e`.
- Added `PlatformSecretNotFoundException` as a typed failure. Vault HTTP 404 maps to this type and the resolver preserves it through sanitized error handling. Other HTTP failures, token/provider errors, timeouts, malformed responses, version mismatch, destroyed versions and deleted versions remain generic fail-closed failures.
- AI Dev compatibility fallback from `AI_MODEL_PROVIDER` to `AI_DEV_MODEL_PROVIDER` now occurs only for `PlatformSecretNotFoundException`, never for generic authorization/backend failures.
- Added tests: Vault 404 typed mapping; mismatch/destroyed version remains generic; AI Dev fallback only on typed not-found; generic failure must not call the legacy purpose.
- Static reread confirmed test fixture JSON escaping and narrowed not-found semantics. No Maven/JUnit execution available; local tests NOT_RUN. Exact-head workflow runs not yet materialized. PR #1402 remains Draft and must not merge until local tests and real exact-head CI steps/logs pass.
- Backend main Run #8563 (`47523259313`) remains pending with zero jobs and zero artifacts. Ops #107 and Admin #380 latest runs still show runner_id=0/steps=[]; E2E jobs skipped. TEST_EXECUTION remains disabled.


## AI Studio regression selector hardening and latest exact-head CI (2026-12-05 22:05 +0800)

- Admin PR #380 regression selector now matches the localized navigation label by `/模型中心/` rather than assuming the raw backend label survives i18n translation. The page assertion still targets the unified page's actual title `统一模型中心`.
- Admin #380 latest HEAD `99a74816c461d0aeb46a4c573cebb2082236e14e`, 7 ahead / 0 behind. Exact-head Run #2726 (`47523968071`) again fails Typecheck/build before runner assignment: raw Jobs API `runner_id=0`, empty runner name, zero steps; both authenticated E2Es skipped; artifacts=0. New test remains NOT_RUN.
- Backend PR #1402 exact-head Run #8564 (`47523852754`) exists and is queued. All three jobs (unit, PostgreSQL integration, security smoke) show `runner_id=0`, empty runner name and zero steps; artifacts=0. Not yet executed.
- PR #1402 remains Draft, 8 ahead / 0 behind; local Maven/JUnit NOT_RUN. Backend main post-merge Run #8563 remains pending with no jobs. No merges performed this turn.

- Retried failed jobs only for Admin Run #2726 and Ops Run #1224 after the runner-allocation failures. Attempt 2 reproduced the exact same result: all failed jobs still `runner_id=0`, empty runner name and zero steps; Admin authenticated E2Es remain skipped. This confirms retry did not restore runner allocation; no source tests executed.


## Backend Secret fallback negative-case coverage (2026-12-05 22:12 +0800)

- Further reviewed Backend PR #1402 and added `keepsVaultAuthorizationAndServerFailuresOutOfNotFoundFallback`: Vault HTTP 403 and 500 both must surface only the sanitized generic `Platform secret resolution failed` error, not `PlatformSecretNotFoundException`. Existing 404 test remains the sole typed missing-secret mapping case.
- Added `serialVersionUID` to the new RuntimeException subtype to avoid serialization lint/compiler warnings.
- Backend branch `fix/ai-dev-secret-not-found-fallback-20261205` now 9 commits ahead / 0 behind main `b5771e927bd865b850a5a2034fef3a9f3b65da0e`. Latest source commits include `cedc8f8f668782321b7e1324a41699d920929d84` (403/500 tests) and `fccf8d0e6a411a45e8e4ce5043cddf8b66a4b1c7` (serial UID).
- Exact-head Run #8565 (`47524213608`) is pending but currently exposes zero jobs and zero artifacts. No test steps/logs exist. Local Maven/JUnit NOT_RUN; PR #1402 remains Draft. The previous Run #8564 was tied to the prior head and had all jobs queued with `runner_id=0`, `steps=0`.


## Ops repository locator credential rejection (2026-12-05 22:20 +0800)

- Static security review of Ops PR #107 found that `validate_repository_provenance()` accepted URL userinfo usernames. HTTPS URLs with an embedded token as username (for example `https://token@host/org/repo.git`) could therefore be treated as canonical repository identity; SSH allowed arbitrary usernames.
- Tightened canonical locator validation: HTTPS requires no username or password; SSH allows only absent username or standard `git` username and always rejects passwords. Query strings/fragments remain rejected.
- Added four negative cases (HTTPS token username, HTTPS user/password, arbitrary SSH username, SSH password) plus a positive standard `ssh://git@host/org/repo.git` case.
- Ops PR #107 latest HEAD `77afb176d2ade3a4ba672497b21c60a5998a1244`, 13 commits ahead / 0 behind. Exact-head Run #1226 (`47524484918`) completed as failure but raw Jobs API confirms all four jobs had `runner_id=0`, empty runner_name and zero steps; artifacts=0. No Python tests/compile/schema/Bash steps executed. Local Python acceptance NOT_RUN. PR remains Draft.


## Ops repository locator canonicalization hardening (2026-12-05 22:35 +0800)

- Continued static review of Ops PR #107 after credential rejection exposed additional ambiguous URL forms: invalid/out-of-range ports and percent-encoded path traversal/separators could be interpreted inconsistently by URL consumers.
- `validate_repository_provenance()` now validates numeric ports (1–65535), rejects malformed percent escapes, decodes path segments before checking traversal, and rejects encoded path separators/backslashes and control/surrogate characters. HTTPS still forbids all userinfo; SSH allows only absent user or standard `git` user and forbids passwords.
- Added six negative cases: out-of-range port, nonnumeric port, encoded `..`, encoded slash traversal, encoded slash in a segment, malformed percent escape. Existing credential cases and standard SSH positive case remain.
- Latest Ops PR #107 HEAD `190928e0832f2f39419e7acbc449f026aa024376`, 16 commits ahead / 0 behind, remains OPEN/Draft. Exact-head Run #1229 (`47524747363`) failed before runner assignment: all four jobs `runner_id=0`, empty runner_name, zero steps, artifacts=0. Local Python compile/unit, Bash/schema acceptance NOT_RUN. No merge.


## Ops repository locator strict UTF-8 decoding (2026-12-05 22:45 +0800)

- Tightened percent-decoded repository path validation to strict UTF-8 (`unquote(..., errors="strict")`) so invalid byte sequences cannot silently normalize to replacement characters and produce identity ambiguity.
- Added negative fixtures for percent-encoded backslash, NUL control character, and invalid UTF-8 surrogate encoding.
- Latest Ops PR #107 HEAD `ba087371fc4d1e44fcb5682d2a0d44a899b27f4e`, 18 commits ahead / 0 behind, OPEN/Draft. No workflow run is yet associated with this exact HEAD at the time of recording. Previous Run #1229 (`47524747363`) had four jobs fail before runner assignment (`runner_id=0`, no steps, no artifacts). Local Python compile/unit acceptance remains NOT_RUN.


## Ops repository locator nested-encoding rejection (2026-12-05 23:00 +0800)

- Follow-up static threat review identified double-encoded path segments (for example `%252e%252e` or `%252f`) that could become traversal/separators if a downstream provider decodes the path again.
- Canonical repository locator validation now rejects any percent sign remaining after one strict UTF-8 decoding pass, preventing nested percent-encoding from being reinterpreted by later URL consumers.
- Added negative cases for double-encoded `..`, slash traversal, backslash and encoded literal percent. This intentionally rejects percent-encoded percent signs to preserve a single canonical interpretation across providers.
- Latest Ops PR #107 HEAD `72b01d59fddfe0a370d7b54a6f3d7786e2a3412f`, 20 commits ahead / 0 behind, OPEN/Draft. No workflow run associated with this exact HEAD at recording time. Local Python compile/unit, Bash and schema acceptance NOT_RUN.


## Ops repository locator host/port ambiguity rejection (2026-12-05 23:10 +0800)

- Extended canonical locator validation to reject percent-encoded hostnames and explicit empty port delimiters (for example `https://host:/org/repo.git`), avoiding host/authority ambiguity between URL consumers.
- Added negative cases for empty port and percent-encoded hostname. Existing checks cover credentials, invalid port range/format, encoded and double-encoded path traversal/separators, malformed escapes, control bytes and invalid UTF-8.
- Latest Ops PR #107 HEAD `141a40d7d60ca7a56c919bbaa23f4c2ef0e9c4c3`, 22 commits ahead / 0 behind, OPEN/Draft. No exact-head workflow run has been created at recording time. Local Python compile/unit, Bash/schema acceptance NOT_RUN.


## Backend project repository URL canonicalization (2026-12-05 22:30 +0800)

- Created Backend PR #1403 (`fix/ai-dev-repository-url-canonicalization-20261205`) to align persisted AI Dev project repository URLs with the strict locator contract used by Ops Runner #107.
- Static review found `ProjectRepositoryUrl.normalize()` previously called `URI.normalize()`, silently removing literal dot segments before validation, and did not reject encoded/double-encoded traversal/separators, percent-encoded hostnames or explicit empty ports.
- Reworked validation to inspect raw path segments before persistence, reject ambiguous authority/path forms, reject malformed UTF-8 replacement and control characters, and retain valid safe encoded spaces and supplementary Unicode. Added regression tests.
- Backend PR #1403 HEAD `14c7b32d74107f9809159caad593afe12c082966`, 4 commits ahead / 0 behind, OPEN/Draft. Exact-head backend-ci Run #8568 (`47525334547`) is QUEUED with PostgreSQL integration, security smoke and unit-test jobs; all jobs currently queued with `steps=null`, so no test execution result yet. Local Maven/JUnit and PostgreSQL/Flyway acceptance NOT_RUN.
- Keep Draft; no merge until local acceptance is performed and passes. TEST_EXECUTION remains disabled.
## Cross-language repository locator parity — encoded DEL and explicit port zero (2026-12-05)

- Continued comparing Backend Java `ProjectRepositoryUrl` and Ops Python `validate_repository_provenance` after strict UTF-8 behavior was synchronized.
- Found a concrete remaining mismatch: Java rejects decoded DEL (`0x7F`) in path segments, while Ops previously rejected only C0 controls (`< 0x20`). Updated Ops validation to reject DEL as well.
- Added Ops negative fixtures for `%7F` and explicit port `0`; retained malformed UTF-8 `%C3%28` rejection and valid encoded U+FFFD `%EF%BF%BD` acceptance. Added Java `%7F` regression fixture; Java already rejects explicit port `0`.
- Ops PR #107 exact HEAD `549089ea22dd04774a8f148118d2b8c0b695b0b9`, 25 commits ahead / 0 behind, OPEN/Draft. Exact-head Run #1237 failed before steps; all four jobs have `steps=null` and no logs. Python compile/unit, schema and Bash local acceptance NOT_RUN.
- Backend PR #1405 was closed without merge. The Java regression update was retained on its branch at `0bfaa14a10982d51034da84451a3765332d3b158`; opened replacement Draft PR #1406 from that branch. PR #1406 is 5 commits ahead / 0 behind, 2 files changed, mergeable. No workflow run yet at the time of recording. Maven/JUnit and PostgreSQL/Flyway local acceptance NOT_RUN.
- AI Dev TEST_EXECUTION remains disabled. Neither PR is merged; no acceptance pass is claimed.
## AI Studio creation-version page status correction (2026-12-05)

- Re-inspected Admin `AiStudioVersionsPage.tsx` on `main`: the page is implemented, not a missing placeholder. It uses server-side version-marker pagination (`page`, `pageSize`, `kind`), a bounded scrollable table, favorite/final markers, execution lineage inspection, model-dependency comparison, and integrity-checked workflow restore using canonical snapshot SHA-256 validation.
- Existing E2E coverage includes `ai-studio-version-list-load-race.spec.ts`, which verifies page-size propagation and prevents stale ALL responses overwriting newer FAVORITES results. Also found dedicated version restore and lineage inspector specs.
- Therefore no duplicate version-management page or redundant API should be added. Keep Admin PR #380 scoped to the separate model-center menu deduplication change.



## 最新复核：Backend 已关闭分支与 main 实际代码对账（2026-12-05 22:20 +0800）

### PR 状态更正
- Backend PR #1402（typed missing-secret fallback）、#1403（repository URL canonicalization）、#1406（Java/Ops URL parity）当前均为 CLOSED、NOT MERGED。关闭不代表验收通过；没有证据表明是代码测试失败导致关闭。
- 逐文件读取当前 Backend main 后确认：这些分支对应的关键修复已经存在于 main，因此不应重新打开或再复制一套变更：
  - `PlatformAiDevSecretResolver` 只在 `PlatformSecretNotFoundException` 时从 `AI_MODEL_PROVIDER` 兼容回退到 `AI_DEV_MODEL_PROVIDER`。
  - `VaultKvV2PlatformSecretResolver` 仅将 HTTP 404 映射为 typed not-found；其他 HTTP 错误统一失败关闭；版本 mismatch、destroyed/deleted version 仍失败关闭。
  - `ProjectRepositoryUrl.normalize()` 已拒绝显式端口 0、超范围端口、空端口、百分号编码 hostname、路径点段、编码/双重编码分隔符与 traversal、malformed UTF-8、C0/DEL 控制字符；使用严格 UTF-8 decoder；合法编码 U+FFFD 与安全补充平面 Unicode 可保留。
  - main 的 `ProjectRepositoryUrlTest` 已覆盖端口、malformed UTF-8、U+FFFD、DEL、双重编码与安全 Unicode。
- 当前 main 对应文件 blob：`PlatformAiDevSecretResolver.java` = `aaa196327c8b99ecc86bf08dd2f8d533b12ca657`；`ProjectRepositoryUrl.java` = `ad6f7f0452bff6130d924648089f248d988a585b`；`ProjectRepositoryUrlTest.java` = `4e4653d6d9f856ea1ea50e5eb3edfdcce5e616fd`。
- 结论：上述三项不再作为待开发代码重复提交；main 中有静态实现，但 Maven/JUnit、Vault 和 PostgreSQL/Flyway 验收仍需真实执行，当前不能记为 PASS。

### SecretRef / Vault 正式化阻塞（当前仍未解决）
- 当前平台 SPI `PlatformSecretResolver` 接受 tenant、opaque secretRef、immutable version、server-owned purpose；AI Dev adapter 从 `TenantContext` 取 tenant，并固定 `AI_DEV_MODEL_PROVIDER` purpose。
- `VaultKvV2PlatformSecretResolver` 需要 `VaultTokenProvider`，校验 token envelope 的 tenant/purpose/expiry；但 envelope 校验不是密码学身份凭证，也不能证明 Vault policy 实际被限制到对应 tenant/purpose。
- `doc/security/VAULT_TOKEN_BROKER_CONTRACT.md` 已明确：生产 broker、可信 workload identity exchange、token renewal/revocation、audit sink、真实 Vault policy isolation tests 尚未实现。Vault 必须保持 disabled；不能把当前 SPI 或 scope envelope 描述为生产就绪。
- 下一阶段应优先实现或接入可信 broker/workload identity，并验证 tenant A/B、AI Studio/AI Dev purpose 双向隔离、只读 least privilege、过期/撤销、伪造 tenant header 无效和 audit redaction；provider-neutral Git adapter 不得绕过该凭据授权链。

### 其他仍开放分支
- Ops PR #107：OPEN / Draft，HEAD `549089ea22dd04774a8f148118d2b8c0b695b0b9`；Run #1237 failed before steps（runner_id=0、无 steps/logs/artifacts），本地 Python/schema/Bash acceptance NOT_RUN。
- Admin PR #380：OPEN / Draft，HEAD `99a74816c461d0aeb46a4c573cebb2082236e14e`；Run #2726 failed before runner assignment（runner_id=0、无 steps/logs，E2E skipped），本地 TypeScript/ESLint/Vite/Playwright NOT_RUN。AI Studio Versions 页面已存在，不重复开发。
- Code History PR #11：OPEN / Draft，HEAD `3e42de4aed3d7572d7fa8565cfa920e3933e97dd`。
- 所有上述分支继续保持 Draft；未取得本地验收通过证据，不合并。TEST_EXECUTION 保持 disabled。


## 最新推进：Admin 分支重建与 Ops Git ref 校验补齐（2026-12-05 22:35 +0800）

### Admin AI Studio 菜单去重重建
- 复核发现旧 PR #380 基于 d0e05fb6d0861d2199e4f38143ce57238eef49bd，相对最新 main ca6926457e3848c51b9b448e7c701cf0572172fa 为 7 ahead / 3 behind。
- 从最新 main 新建分支 fix/ai-studio-model-center-menu-dedup-rebase-20261205，迁移 primary buildGroups() canonical AdminRoute 去重、Ollama path/name 的统一 i18n 映射、Playwright 回归测试，并将测试加入最新 main 的 ESLint 与 authenticated AI Studio workflow。保留 main 新增的前端诊断日志和其他工作流改动。
- 新 PR #381：https://github.com/jake1012wj/onevue-admin/pull/381；HEAD 55503b889f458f44713daedb7a31bf178de904e7，4 ahead / 0 behind，OPEN / Draft / mergeable。旧 PR #380 已关闭且未合并，仅作为被替代分支。
- Exact-head Run #2729 / ID 47528919547：Typecheck/build failure，但 job steps=null、无 logs；两个 authenticated E2E jobs skipped。不能据此诊断源码失败，也不能算通过。Local TypeScript project-reference build、ESLint、Vite、authenticated Playwright：NOT_RUN。

### Ops TEST_EXECUTION target-ref parity hardening
- 对照 Backend main CanonicalGitTargetRef 后发现 Ops validate_repository_provenance() 尚有三处不一致：接受 ref 中间的 ..、空格/Unicode whitespace、C1/DEL ISO control 字符。
- Ops runner 现在拒绝 .. 子串、空白字符、C0/C1/DEL 控制字符及 surrogate；新增测试覆盖 main..next、ASCII 空格、DEL、U+0085、U+2003。规则与 Backend 的 contains("..")、Character.isWhitespace、Character.isISOControl 对齐。
- Ops PR #107 HEAD ff62b3944441d68d321a5cc385a9eaed38f7a61c，27 ahead / 0 behind，OPEN / Draft。最新提交后尚无 exact-head workflow run；Python compile/unit、JSON schema、Bash local acceptance：NOT_RUN。
- TEST_EXECUTION 仍 disabled；Ops PR 仍需与 Backend 配套协议一起验收，不可独立部署。

### 本轮 release gate
- Admin #381 和 Ops #107 均保持 Draft；不合并。
- 本轮没有本地 runner 执行权限，所有相关本地测试均明确记为 NOT_RUN。
- 不重复触发此前无 runner steps 的失败 Actions；等待新的 exact-head workflow 自然产生并检查实际 steps/logs。


## Follow-up：Ops 与 Backend Git target-ref Unicode 规则精确对齐（2026-12-05 22:45 +0800）

- 进一步避免 Python str.isspace() 比 Java Character.isWhitespace() 更宽导致的跨语言不一致：Ops 新增 _java_character_is_whitespace()，按 Unicode Zs/Zl/Zp 类别并排除 Java 特殊允许的 NBSP/U+2007/U+202F，同时覆盖 Java 认定的 ASCII whitespace。
- Ops 新增回归：U+2003/U+3000 拒绝；U+00A0/U+2007/U+202F 按 Backend 当前 Java 行为接受。C0/C1/DEL 仍独立按 ISO control 拒绝。
- Ops PR #107 最新 HEAD 78ac39b062774493a863b6a02c69c39551bd45fa，30 ahead / 0 behind，OPEN / Draft。Exact-head Run #1240 / ID 47529326333 四个 jobs 全部 runner_id=0、runner_name 为空、steps=0、无 logs/artifacts；不是源码测试失败或通过。Python compile/unit/schema/Bash local acceptance NOT_RUN。
- Backend PR #1396 已于 2026-12-05T12:27:37Z 合并，merge commit f14ef2ba423462c50bd2ef84cfe1d129c461b6f5；但该 merge commit 无 workflow run，本地 Maven/JUnit/PostgreSQL acceptance NOT_RUN。Ops #107 必须完成协议配套验收后才能考虑启用 TEST_EXECUTION；当前继续 disabled。
- Admin #381 仍 OPEN / Draft，4 ahead / 0 behind；Run #2729 同样在 runner assignment 前失败（runner_id=0、steps=0），两个 authenticated E2E skipped；本地 TypeScript/ESLint/Vite/Playwright NOT_RUN。
