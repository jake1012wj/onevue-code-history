# AI Dev：模型供应商与运行时适配配置

- feature_key: `ai-dev.model-provider-configuration`
- module: `onevue-ai-dev`
- API: `/ai-dev/v1/model-providers`
- permissions: `ai:dev:model-provider:read` / `ai:dev:model-provider:write`
- related API: `/ai-dev/v1/stage-model-routes`
- status: PARTIAL — tenant-scoped Provider CRUD and four runtime adapter families exist; production Secret lifecycle and end-to-end runtime acceptance remain incomplete.
- source baseline: Backend main `cdd70b76b479f7baaa9253fc6cd134cf62542264` (2026-12-02)

## Product contract

AI Dev owns its provider records and calls provider endpoints directly. It must not proxy inference through AI Studio or the legacy `onevue-ai` service. AI Studio and AI Dev maintain separate provider configuration records even when they use the same vendor.

Provider records include provider key, adapter type, base URL, API path, default model, versioned Secret reference, runtime options, enabled state and optimistic-lock version. API responses expose Secret reference/version metadata only, never secret material.

## Verified source implementation

- Tenant-scoped Provider CRUD exists under `/ai-dev/v1/model-providers`, with independent read/write authorities.
- Updates use optimistic version checks; the runtime lookup only resolves enabled records for the current tenant.
- `PlatformAiRuntime` directly calls provider endpoints and contains completion + streaming paths for:
  - `OPENAI_COMPATIBLE`
  - `OLLAMA` (native Chat API / NDJSON)
  - `GEMINI` (generateContent / SSE)
  - `ANTHROPIC` (Messages API / SSE)
- Provider runtime options supply request timeout; provider error payloads are sanitized. Unsupported message/tool-role forms fail explicitly rather than being silently converted to text.
- `StageModelRouteService` owns seven versioned stage routes: REQUIREMENT_ANALYSIS, PLAN_DESIGN, CODE_IMPLEMENTATION, CODE_REVIEW, TEST_DESIGN, TEST_EXECUTION and ACCEPTANCE_ANALYSIS.
- Task execution resolves stage routes from the immutable task runtime snapshot; missing routes fail closed. Changes to current stage-route configuration are intended for newly created tasks, not silent mutation of an existing task snapshot.
- `AgentService` stores tenant-scoped Agent profiles by role and version. Existing source does not by itself prove that every profile role is orchestrated end-to-end in a production task graph.

## Secret boundary and incomplete work

- AI Dev has an `AiDevSecretResolver` abstraction and platform SPI adapter.
- Optional Vault KV v2 adapter exists, but its current shared service-token approach does not establish Vault ACL-level tenant-bound identity. Do not enable it in production until tenant-bound Vault auth/token brokering, ACL policy, audit, provisioning, rotation and revocation are complete and independently accepted.
- A configured `secret_ref` must fail closed when no resolver is available; never fall back to YAML plaintext or log secret values.
- Provider CRUD / adapter source code is not equivalent to real provider connectivity, secret lifecycle acceptance or production readiness.

## Acceptance matrix

| suite_key | Coverage | Current evidence |
|---|---|---|
| `ai-dev.provider-runtime.unit` | OpenAI-compatible/Ollama/Gemini/Anthropic completion and stream mapping, timeout, sanitized errors, malformed terminal events | Test source exists; latest main SHA run pending; NOT_VERIFIED |
| `ai-dev.provider-config.postgres` | Tenant isolation, CRUD, optimistic version conflict, disabled provider behavior | Must be checked against exact current main SHA |
| `ai-dev.secret.vault.integration` | Tenant-bound Vault identity, ACL, exact version, rotation/revocation, audit | NOT_RUN / NOT_VERIFIED |
| `ai-dev.stage-route.snapshot` | Seven stage routes captured and resolved from immutable task snapshot | Source exists; exact current main acceptance NOT_VERIFIED |
| `ai-dev.provider.live` | Real Ollama/OpenAI-compatible/Gemini/Anthropic connectivity and streaming | NOT_RUN |

## Next implementation order

1. Complete production Secret lifecycle: tenant-bound Vault identity/token broker, ACL, audit, provisioning, rotation and revocation.
2. Add or verify real Provider connection tests with strict SSRF policy and no secret leakage.
3. Ensure provider/stage-route changes publish version events and invalidate only appropriate runtime caches; keep existing task snapshots immutable.
4. Bind Agent role selection to actual task stages and persist stage/provider/model provenance for every inference.
5. Reuse one exact-head shared acceptance suite for Provider CRUD, adapter unit tests and snapshot integration; do not rerun stable unrelated suites.

## Operational rule

A code file or test file on main is source presence only. Mark PASS only when a recorded run is bound to the exact source SHA and the relevant suite completed successfully. Local Maven/PostgreSQL/Vault/live-provider checks remain NOT_RUN until local evidence is committed.


## 2026-12-02 — Provider egress and Secret boundary source audit

The mainline source audit confirms the following controls are implemented (source-level verification only; exact-head CI and runtime acceptance still required):

- `ProviderAddressResolverGroup` validates the complete DNS answer set, not only the first address. Empty or mixed public/private answers fail closed.
- The validated `InetAddress` values are returned as resolved socket addresses, pinning the connection to the addresses that passed validation and avoiding a second hostname lookup.
- Proxy-side DNS resolution is intentionally not enabled by the provider transport.
- `ProviderHttpClientFactory` separates the public-provider resolver from the explicit Ollama loopback allowance. Loopback is rejected for public providers and only allowed on the Ollama path.
- `PlatformAiDevSecretResolver` requires authenticated tenant context, rejects platform-admin context, fixes the purpose to `AI_DEV_MODEL_PROVIDER`, resolves an exact secret version and fails closed when the platform Secret SPI is absent.
- Tests exist for mixed DNS rejection, resolved-address pinning, loopback policy, tenant-context requirement, platform-admin rejection, exact secret version and missing resolver.

Remaining boundary: the above is not evidence of a production Vault tenant identity/token broker, ACL policy, audit trail, secret provisioning/rotation/revocation, or live DNS rebinding/egress integration acceptance. These remain explicit NOT_VERIFIED gates. Do not claim full SSRF or Vault production acceptance from unit source alone.


## 2026-12-02 — Resolver-boundary path traversal hardening

- Backend PR #1123 now rejects both leading traversal and nested path segments equal to `.` or `..` at the final Platform Secret SPI resolver boundary.
- Exact current HEAD `55f8fb93d018b44fc3cc4932d6d7a149eeb305cd`; run `46820307770` pending.
- Local Maven NOT_RUN. Do not claim this hardening accepted until exact-head unit CI passes.


## 2026-12-04 配置域拆分与当前源代码核对

当前前端把 Provider 作为 AI 配置目录的独立子菜单；后端共享 API 为 `/ai/v1/config/providers`，旧 `/ai-dev/v1/model-providers` 仅作兼容别名。Controller 当前仍位于 `onevue-ai-dev` 的 `ModelProviderController` / `ModelProviderService`，所以“菜单和 API 已统一”不代表控制器/服务代码已全部迁出 AI Dev。

同时，`onevue-ai-config` 已有 `DatabaseProviderConfigurationManagement`，实现 Core 的 `ProviderConfigurationManagement` 与 `ProviderRuntimeLookup`，使用专属 `aiConfigDatabaseClient` 写入 `ai_config.ai_model_provider_config`。只有独立 R2DBC/Flyway 六项连接配置满足条件时才启用；未配置时仍保留 Core 兼容实现。部署独立数据库、角色权限和真实数据迁移尚未完成验收。

Provider 迁移账本 V5 已存在于当前 Backend main（提交 `d7ffb2bcb105bec10f940871892e8c2a43b0f6aa`，V5 文件 blob `a3c86597495d66ecfec73608141cda1dbe69fa05`）。当前 `ProviderMigrationExecutor` 仍使用全量读取与 `collectList()`；V5 checkpoint/lease/audit schema 不能被描述为已实现分页、租约恢复或页级事务。PR #1330 已关闭未合并，但其 V5 schema commit 已单独进入 main；PR #1331 增量指纹仍为 Draft，且尚未进入 main。


## 2026-12-04 配置域拆分与当前源代码核对

当前前端把 Provider 作为 AI 配置目录的独立子菜单；后端共享 API 为 /ai/v1/config/providers，旧 /ai-dev/v1/model-providers 仅作兼容别名。Controller 当前仍位于 onevue-ai-dev 的 ModelProviderController / ModelProviderService，所以“菜单和 API 已统一”不代表控制器/服务代码已全部迁出 AI Dev。

同时，onevue-ai-config 已有 DatabaseProviderConfigurationManagement，实现 Core 的 ProviderConfigurationManagement 与 ProviderRuntimeLookup，使用专属 aiConfigDatabaseClient 写入 ai_config.ai_model_provider_config。只有独立 R2DBC/Flyway 六项连接配置满足条件时才启用；未配置时仍保留 Core 兼容实现。部署独立数据库、角色权限和真实数据迁移尚未完成验收。

Provider 迁移账本 V5 已存在于当前 Backend main（提交 d7ffb2bcb105bec10f940871892e8c2a43b0f6aa，V5 文件 blob a3c86597495d66ecfec73608141cda1dbe69fa05）。当前 ProviderMigrationExecutor 仍使用全量读取与 collectList；V5 checkpoint/lease/audit schema 不能被描述为已实现分页、租约恢复或页级事务。PR #1330 已关闭未合并，但其 V5 schema commit 已单独进入 main；PR #1331 增量指纹仍为 Draft，尚未进入 main。


### 2026-12-04 增量指纹合并状态刷新

PR #1331 已于 2026-12-04 合并，merge commit 520d835e1a28b2d2534647dfed84f554bf36992a。当前 Backend main 为 964229da7c01119952fe0f4b7b44790997cbb01d，ProviderMigrationFingerprint 已包含 Accumulator；但 ProviderMigrationExecutor 仍使用 sha256(varargs) 和 all().collectList()，增量接口尚未接入执行器。合并后 push workflow run 47326372710 为 PENDING，Jobs API 无 jobs；Maven/JUnit NOT_RUN。
