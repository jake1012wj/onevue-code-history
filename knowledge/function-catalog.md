# OneVue 功能目录与功能契约（权威文档）

> 状态：**目录基线已建立，菜单逐项盘点进行中**。本文件是所有后续功能开发、修改、重构和验收的入口；未完成代码来源核对的条目不得伪装成完整清单。

## 1. 文档目标与权威性

本目录以实际代码和运行时菜单配置为事实来源，最终覆盖所有产品功能菜单。每个菜单必须有稳定的 `feature_key`，并链接到详细功能契约。功能契约记录业务目标、边界、页面、接口、数据、权限、依赖、验收和变更历史。

发生冲突时按以下顺序处理：

1. 当前主线代码、数据库迁移/种子数据及实际运行时菜单；
2. 本目录和对应功能契约（发现代码与文档不一致时，先登记差异并修正文档/代码，不得默默偏离）；
3. 历史 PR 描述、旧验收报告和会话讨论（仅作为历史证据，不覆盖当前代码事实）。

本文件不替代代码。它定义功能契约和索引，具体实现仍以对应仓库精确 SHA 为准。

## 2. 仓库与模块边界基线

| 仓库/模块 | 已知职责 | 文档状态 |
|---|---|---|
| `onevue-admin` | 正式 React 管理端；登录、仪表盘、用户、机构、公司、岗位、主题/语言等 | README 基线已读取；完整路由/菜单待逐项提取 |
| `onevue-webflux` / `onevue-system` | 用户、角色、权限、菜单、组织、字典、区域、国际化、CMS、消息、调度、审计、监控、代码生成等系统能力 | 模块职责已登记；运行时菜单/API/权限映射待核对 |
| `onevue-webflux` / `onevue-file` | 文件上传、版本、分享、标签、文件夹、预览 | 模块职责已登记；菜单映射待核对 |
| `onevue-webflux` / `onevue-bpm` | Flowable 流程分类、模型、定义、实例、任务、表单、脚本 | 模块职责已登记；菜单映射待核对 |
| `onevue-webflux` / `onevue-ai` | 现有 AI 对话、模型适配、图片/视频/ComfyUI 创作 | 必须与 AI Dev 分离；完整菜单待核对 |
| `onevue-webflux` / `onevue-ai-dev` | 独立 AI 开发工作台：项目、会话、Agent、开发工作流、任务、执行与受控工作区 | 必须与 AI Studio 分离；完整菜单待核对 |
| `onevue-ops` | 本地验收、证据、工作流和 DSH 派发运维能力 | 运维命令/工作流不是产品菜单，单独登记 |
| `onevue-admin-vben` | Vue/Vben 并行候选端 | 当前不替换正式 React 管理端；单独记录，不与 React 菜单重复计数 |

## 3. 菜单总目录

逐项盘点时，每条菜单必须填写以下字段。未查到的值写 `UNKNOWN`，不允许猜测。

| 字段 | 说明 |
|---|---|
| `menu_key` | 运行时菜单 ID/稳定编码；未发现时暂用待分配标识 |
| `feature_key` | 跨仓库稳定业务能力键，格式如 `system.user-management` |
| `parent_menu_key` | 父菜单键；顶级为空 |
| `menu_name` / `i18n_key` | 中文名称与国际化键 |
| `module` | system / file / bpm / ai-studio / ai-dev 等 |
| `route` / `component` | 前端路由和页面组件 |
| `api_contracts` | API 方法、路径、DTO/响应和错误语义 |
| `permission` | 菜单权限、接口权限、数据范围和租户边界 |
| `data_contract` | 表、字段、迁移、索引、数据归属 |
| `dependencies` | 模型、MCP、插件、向量库、ComfyUI、文件服务等 |
| `status` | PLANNED / IMPLEMENTED / PARTIAL / DEPRECATED / REMOVED |
| `source_sha` | 盘点所依据仓库的精确 SHA |
| `detail_doc` | 对应详细功能契约路径 |

### 3.1 已从正式前端 README 确认的页面/入口（非完整菜单清单）

- 登录：账号登录、手机登录演示、二维码登录演示。
- 管理端：仪表盘、用户管理、机构管理、公司管理、岗位管理。
- 全局界面能力：主题设置、语言切换、侧边栏、页签、分页、筛选、CSV 导出。

以上是 README 明确列出的功能入口；正式菜单 ID、父子层级、路由、权限仍须从当前 React 路由与后端运行时菜单数据核实。

### 3.2 AI 模块边界（强约束）

- AI Studio（现有 `onevue-ai`）：模型中心/Ollama 模型管理、AI 资产库、创作版本管理、图片/视频/ComfyUI 创作等媒体能力。菜单名称及实际实现状态逐项核对；不得将未实现页面写成已实现。
- AI Dev（独立 `onevue-ai-dev`）：项目、开发会话、Agent/角色、开发工作流、需求分析、TEST_DESIGN、TEST_EXECUTION、ACCEPTANCE_ANALYSIS、受控工作区和交付等开发工作台能力。以当前菜单和 API 实际实现为准。
- 模型供应商/凭证等平台公共能力由平台统一治理；AI Dev 不复制 AI Studio 或平台公共菜单。
- 两个模块的菜单、路由、权限、API、数据表和验收范围分别管理；不得因名称相似而合并。

## 4. 详细功能契约模板

每个 `feature_key` 建立 `features/<module>/<feature-key>.md`，至少包含：

1. 功能目的、用户角色、业务流程与非目标；
2. 菜单层级、路由、页面组件、入口/出口；
3. 页面行为：查询、筛选、排序、分页、表格、表单、校验、空态、错误态、加载态；
4. API 契约：方法、路径、请求/响应、幂等、错误码、兼容性；
5. 数据契约：表/字段/关系/租户列/索引/迁移与回滚约束；
6. 权限契约：菜单权限、API 权限、角色、租户和数据范围；
7. 外部依赖：模型/MCP/插件/向量库/Provider/文件等及缺失时行为；
8. 状态机、并发、重试、审计和安全边界；
9. 验收矩阵：`feature_key + suite_key`、命令、前置环境、历史证据、复验级别；
10. 变更记录：日期、仓库、分支、精确 HEAD、PR、文件、原因、影响和验收结果。

## 5. 开发变更门禁

- 新增菜单/功能：先分配 `feature_key`，补齐功能定义、模块边界、页面/API/权限/数据契约，再开始实现。
- 修改现有功能：先读取本目录和详细契约；若文档缺失，先补齐基线再修改。
- 删除/合并菜单：记录来源、使用情况、替代入口、迁移兼容和删除验收。
- 跨层修改：同步更新前端、后端、API、数据、权限和验收契约。
- 菜单显示不等于功能完成；页面、API、权限、数据和关键业务链路必须分别核验。
- 每次代码修改仍遵守 README 中 code-history 记录规则；功能事实更新到本目录/详细契约，变更流水更新到 history/changes。
- 验收状态只允许 PASS / FAIL / NOT_RUN / NOT_VERIFIED / STALE_FOR_CURRENT_HEAD；不得把远端 CI 或旧 SHA 的 PASS 伪装为当前 HEAD 本地 PASS。

## 6. 菜单盘点执行顺序

1. 正式 React 管理端：读取路由注册、动态菜单渲染、权限码和页面组件，生成前端菜单清单。
2. 后端系统菜单：读取 Flyway/seed/菜单 API/权限资源，映射菜单 ID、父子关系、权限和 API。
3. 文件、BPM、AI Studio、AI Dev：逐模块对照前后端路由、菜单数据、控制器、数据迁移和页面实现。
4. 对照实际运行时菜单（可用本地数据库/登录会话时）核对动态菜单，记录静态与运行时差异。
5. 对所有菜单分配 feature_key，生成覆盖率统计：总菜单数、已建契约、部分实现、缺失页面/API、重复/孤儿菜单。
6. 将每项功能的历史验收与变更按 feature_key 汇总；旧 PR/会话只作为证据来源，不重复建立同一功能条目。

**当前未完成项：** 完整路由/菜单源文件与运行时菜单数据尚未在本次盘点中读取，因此本目录当前是功能契约基线，不是“全部菜单已核验”的最终清单。完成第 1–4 步后，方可将状态改为 COMPLETE。


## 7. Initial detailed contracts created (2026-12-02)

The following formal React entry-point contracts have been split into individual files using the frontend README as the initial evidence source:

| feature_key | Contract | Known implementation |
|---|---|---|
| `auth.login` | `features/auth/login.md` | Account login; phone/QR are demo-only; legacy/BFF session distinction |
| `system.dashboard` | `features/system/dashboard.md` | Tenant dashboard statistics and traffic/conversion visualizations |
| `system.user-management` | `features/system/user-management.md` | User/employee CRUD, role assignment, password reset |
| `system.office-management` | `features/system/office-management.md` | Office tree/list and child organization operations |
| `system.company-management` | `features/system/company-management.md` | Company tree/list and hierarchy-aware deletion |
| `system.post-management` | `features/system/post-management.md` | Post list and CRUD |

These are initial functional contracts, not final route/permission verification. Their `menu_key`, route/component, precise source commit SHA, complete DTOs, permission codes and detailed runtime behavior remain explicitly UNKNOWN/NOT_VERIFIED until source files and runtime menu rows are inspected. Do not use README-only descriptions to claim full menu inventory completion.


## 8. AI module functional contracts (2026-12-02)

| feature_key | Contract | Boundary |
|---|---|---|
| `ai-studio.model-center` | `features/ai-studio/model-center.md` | AI Studio model inventory/Ollama; unify duplicate model-management entry |
| `ai-studio.asset-library` | `features/ai-studio/asset-library.md` | Rename legacy image asset label to AI asset library; media assets only |
| `ai-studio.creative-version-workspace` | `features/ai-studio/creative-version-workspace.md` | AI creation snapshots/version/restore; not Git/code versions |
| `ai-dev.test-design.review-lifecycle` | `features/ai-dev/test-design-review-lifecycle.md` | Human review and exact execution selector mapping |
| `ai-dev.test-execution.signed-testcase-results-v2` | `features/ai-dev/test-execution-evidence.md` | Trusted signed Runner test-case evidence |
| `ai-dev.acceptance.analysis-orchestration` | `features/ai-dev/acceptance-analysis.md` | Requirement-level PASS/FAIL/NOT_RUN immutable receipt |

AI module documents distinguish confirmed implementation, partial work and unknown menu exposure. A workflow capability is not automatically a sidebar menu; each `menu_key` and route must be verified from actual frontend/runtime sources.


## 9. Additional AI workbench and media capabilities (2026-12-02)

| feature_key | Contract | Status boundary |
|---|---|---|
| `ai-dev.project-workspace` | `features/ai-dev/project-workspace.md` | Project and controlled workspace; module exists, full UI/menu not verified |
| `ai-dev.session-management` | `features/ai-dev/session-management.md` | Project-bound development sessions; UI/menu not verified |
| `ai-dev.agent-orchestration` | `features/ai-dev/agent-orchestration.md` | Configurable role models, MCP/plugins/vector DB; planned/partial until source is checked |
| `ai-studio.media-generation` | `features/ai-studio/media-generation.md` | Image/video/ComfyUI creative workflows; real provider consumption has separate gate |

The contracts above document product capabilities and boundaries. They are not evidence that each capability currently has a standalone sidebar menu. The final menu count must be generated from the actual React route registry + backend runtime menu source and then reconciled against these feature contracts.


## 10. Verified frontend route registry and AI navigation

- Canonical route inventory: `knowledge/menu-inventory.md`.
- Formal React source baseline: main `d977bf2677a0001c0ceed829c1afa9d32caebda9`.
- `src/pages/admin/routes.ts` contains 83 route keys: 78 canonical routes + 5 legacy AI Dev aliases. `AdminLayout.tsx` maps all 78 canonical routes to page components/sections.
- AI Studio V188 contains eight menu pages under `/ai/studio`; current migration still has separate `统一模型中心` and `Ollama 模型管理`, and still calls the assets page `图片资产库`. These are documented as outstanding alignment changes, not completed renames/merges.
- AI Dev V212 defines eight direct product areas under the sibling root `/ai-dev`: overview, project space, sessions, plans, agents, automation, execution/acceptance, code delivery. The former `/ai-dev/workbench-menu` folder is retired; legacy hash routes are compatibility aliases only.
- Runtime database menu rows and role grants are not accessible in this source inspection. Therefore route inventory is verified, while complete runtime menu inventory remains IN_PROGRESS.


## 11. AI menu-level contracts completed

The canonical AI navigation now has a detailed contract per page (menu metadata verified against V188/V212):

### AI Studio — 8 page menus
| path | feature_key | contract |
|---|---|---|
| `/ai/studio/engines` | `ai-studio.engines` | `features/ai-studio/engines.md` |
| `/ai/studio/models` | `ai-studio.model-center` | `features/ai-studio/model-center.md` |
| `/ai/studio/ollama` | `ai-studio.ollama-management` | `features/ai-studio/ollama-management.md` |
| `/ai/studio/workflows` | `ai-studio.workflow-orchestration` | `features/ai-studio/workflow-orchestration.md` |
| `/ai/studio/executions` | `ai-studio.execution-history` | `features/ai-studio/execution-history.md` |
| `/ai/studio/versions` | `ai-studio.creative-version-workspace` | `features/ai-studio/creative-version-workspace.md` |
| `/ai/studio/assets` | `ai-studio.asset-library` | `features/ai-studio/asset-library.md` |
| `/ai/studio/model-profiles` | `ai-studio.model-resource-profiles` | `features/ai-studio/model-resource-profiles.md` |

### AI Dev — 8 canonical page menus
| path | feature_key | contract |
|---|---|---|
| `/ai-dev/overview` | `ai-dev.overview` | `features/ai-dev/overview.md` |
| `/ai-dev/project-space` | `ai-dev.project-workspace` | `features/ai-dev/project-workspace.md` |
| `/ai-dev/sessions` | `ai-dev.session-management` | `features/ai-dev/session-management.md` |
| `/ai-dev/plans` | `ai-dev.task-plans` | `features/ai-dev/task-plans.md` |
| `/ai-dev/agents` | `ai-dev.agent-orchestration` | `features/ai-dev/agent-orchestration.md` |
| `/ai-dev/automation` | `ai-dev.automation-workflows` | `features/ai-dev/automation-workflows.md` |
| `/ai-dev/execution` | `ai-dev.execution-and-acceptance` | `features/ai-dev/execution-workspace.md` |
| `/ai-dev/delivery` | `ai-dev.code-delivery` | `features/ai-dev/code-delivery.md` |

AI menu contract status: all 16 canonical AI page routes now have individual feature contracts. AI Assistant `/ai/assistant` is a separate conversational assistant page and still needs its own detailed contract. Root/group nodes are navigation containers, not duplicate page capabilities.


## 12. AI Assistant page contract
- `/ai/assistant` → `ai/AiAssistantPage` → `ai-assistant.chat` → `features/ai-assistant/chat.md`.
- AI Assistant is a separate conversational page; AI Studio is the media/model creation area, and AI Dev is the independent Java development workbench.


## 13. Remaining AI menu page contracts

### AI Studio
| path | feature_key | contract |
|---|---|---|
| `/ai/studio/engines` | `ai-studio.engines` | `features/ai-studio/engines.md` |
| `/ai/studio/ollama` | `ai-studio.ollama-management` | `features/ai-studio/ollama-management.md` |
| `/ai/studio/workflows` | `ai-studio.workflow-orchestration` | `features/ai-studio/workflow-orchestration.md` |
| `/ai/studio/executions` | `ai-studio.execution-history` | `features/ai-studio/execution-history.md` |
| `/ai/studio/model-profiles` | `ai-studio.model-resource-profiles` | `features/ai-studio/model-resource-profiles.md` |

### AI Dev
| path | feature_key | contract |
|---|---|---|
| `/ai-dev/overview` | `ai-dev.overview` | `features/ai-dev/overview.md` |
| `/ai-dev/plans` | `ai-dev.task-plans` | `features/ai-dev/task-plans.md` |
| `/ai-dev/automation` | `ai-dev.automation-workflows` | `features/ai-dev/automation-workflows.md` |
| `/ai-dev/execution` | `ai-dev.execution-and-acceptance` | `features/ai-dev/execution-workspace.md` |
| `/ai-dev/delivery` | `ai-dev.code-delivery` | `features/ai-dev/code-delivery.md` |

AI page coverage: 17/17 user-facing AI page routes now have individual contracts (AI Assistant 1 + AI Studio 8 + AI Dev 8). Root/folder navigation nodes are documented separately and are not counted as functional pages.


## 14. Current coverage snapshot (verified from repository tree)

At coverage snapshot commit `c0ad825216c8f3f13053b04d01efb1ac78812c52`, the repository contains **79 feature contract files**:

| Module | Contracts |
|---|---:|
| system | 30 |
| AI Dev | 11 |
| AI Studio | 9 |
| BPM | 11 |
| CMS | 6 |
| file | 4 |
| message | 2 |
| mobile | 2 |
| security | 2 |
| AI Assistant | 1 |
| auth | 1 |
| **Total** | **79** |

Navigation cross-reference:
- `knowledge/menu-inventory.md`: all 78 canonical React route keys, 5 legacy aliases, route/component mapping and feature links.
- `knowledge/system-menu-seed-inventory.md`: system/content/file/BPM/mobile seed menu names, paths, groups, known permission codes and hidden/merged legacy nodes.
- AI page coverage: AI Assistant 1 + AI Studio 8 + AI Dev 8 = 17/17 user-facing AI pages have individual contracts.

**Important limitation:** 79 feature files and route mapping do not prove the live database contains the same active menu rows or role grants. Runtime `onevue_menu`, `onevue_role_menu`, hidden/deleted/status/scope fields and per-tenant menus still require a read-only DB reconciliation before the overall menu inventory can be marked COMPLETE.


## 15. AI Dev shared UI contract
All eight AI Dev pages must follow `knowledge/ai-dev-ui-acceptance.md`: every Table (including nested TEST_DESIGN cases) has pagination; every page content root is vertically scrollable with a constrained height/min-height; long detail blocks use bounded internal scroll. This is a cross-page requirement, not optional per page.


## 16. AI Dev model-provider configuration capability

This is a cross-page configuration capability, not an additional menu route:
- `feature_key=ai-dev.model-provider-configuration` → `features/ai-dev/model-provider-configuration.md`.
- Backend API: `/ai-dev/v1/model-providers`; stage route API: `/ai-dev/v1/stage-model-routes`.
- The capability contract records tenant-scoped Provider CRUD, OpenAI-compatible/Ollama/Gemini/Anthropic runtime adapters, stage route snapshots, and the remaining Vault production lifecycle gates.
- Do not increment the 17/17 AI page route coverage count: this is a supporting capability contract, not a new page.
- Feature contract inventory count increases from 79 to 80; AI Dev contracts increase from 11 to 12.


## 2026-12-02 — Agent Profile task snapshot slice

- New task runtime snapshots now include versioned effective Agent Profile metadata under `agentProfiles` (PR #1124, exact HEAD `bcdd8805f2e53195417054cb2c0ecab4fd1c30b3`).
- This is configuration capture, not yet runtime role-specific routing. Catalog claims for role-specific model selection remain NOT_VERIFIED until execution stages consume the snapshot and regression tests pass.


## 2026-12-02 — Agent Profile execution contract status correction

- PR #1124 now has a production PLANNER execution path consuming frozen task-time prompt and modelRoute (exact backend HEAD `c1b77529a84b11fac7a01a55b502ff45f094b1f5`). This advances beyond metadata-only capture, but does not establish full role orchestration.
- Effective coverage: PLANNER = IN_PROGRESS / source wired, CI NOT_VERIFIED, local acceptance NOT_RUN.
- DEVELOPER, REVIEWER and TESTER remain NOT_IMPLEMENTED at execution boundary; their services still consume stage routes directly despite profile snapshots being present.
- Do not describe the capability as complete or mark the model-provider/Agent Profile selection contract PASS until each role consumes its frozen profile and role-specific regression + task-creation config-drift integration tests pass.


## 2026-12-02 — Agent Profile role execution implementation status refresh

- PR #1125 now wires DEVELOPER, REVIEWER and TESTER execution paths to frozen task-time Agent Profile snapshots (current exact head `f153ddb055e110fb990205a754f0e679673f18ce`, stacked on #1124). This is IN_PROGRESS pending exact-head CI and local acceptance, not PASS.
- Combined source coverage with PR #1124: PLANNER + DEVELOPER + REVIEWER + TESTER have implementation wiring. Do not mark the overall contract complete: config-drift PostgreSQL integration coverage and canonical REQUIREMENT_ANALYSIS / TEST_EXECUTION mapping remain outstanding.


## 2026-12-02 — Current role execution and config-drift coverage status

- #1123 merged to main at `de3b417f3c0dcc1f92b2ee755cb98b4a94264ad3`.
- #1124 current HEAD `8ff3d5869ddd7ebff8f2906a0d29bca5af533db3`: PLANNER frozen profile execution wired; exact-head CI pending.
- #1125 current HEAD `8262eec676c7e559786cad067c3983e321b2295c`: DEVELOPER, REVIEWER, TESTER frozen profile execution wired; task-time profile drift PostgreSQL integration test added; exact-head CI pending.
- Overall Agent Profile orchestration remains IN_PROGRESS, not PASS. Local acceptance NOT_RUN. REQUIREMENT_ANALYSIS and TEST_EXECUTION role ownership still require a canonical contract.


## 2026-12-02 — Requirements Analyst role capability

- Dedicated role `REQUIREMENTS_ANALYST` added in backend PR #1126 and frontend PR #313. It maps to REQUIREMENT_ANALYSIS; PLANNER remains plan design, DEVELOPER code implementation, REVIEWER code review, TESTER test design.
- TEST_EXECUTION is performed by the external Runner/worker dispatch subsystem and is not an LLM Agent role.
- Backend #1126 exact HEAD `8f854987e88e137841d39f2a708c6d0a65638917`, CI PENDING. Frontend #313 exact HEAD `fdc1e0ebe4f6c04aaf751cef0782eed766921955`, Typecheck/build and AI Dev isolation E2E PASS; AI Studio/video E2E still IN_PROGRESS.
- Overall Agent role configuration remains IN_PROGRESS, not PASS. Local acceptance NOT_RUN.
undefined

## 2026-12-02 — Current mainline status

- REQUIREMENTS_ANALYST is now present in backend main enum, snapshot validation and REQUIREMENT_ANALYSIS service binding; V250 is present.
- Main backend exact HEAD `0beaadb2e69e02d1be277a216aa12cfe23293157`, workflow run `46827243855` PENDING/no jobs exposed; local Maven/PostgreSQL NOT_RUN.
- Flyway role-constraint regression assertion is in follow-up PR #1127, exact HEAD `1928d682dfe766bf568d8cb0543b5f15090b7416`, run `46827376026` QUEUED.
- Frontend #313 exact HEAD `fdc1e0ebe4f6c04aaf751cef0782eed766921955`, all three CI jobs PASS; local acceptance NOT_RUN.
- Overall role orchestration remains IN_PROGRESS, not PASS.


## 2026-12-02 — Explicit acceptance-model and reflection gaps

- Current RoleCode includes REFLECTION but there is no production ReflectionEngine implementation; this role is not executable.
- AcceptanceAnalysisReceiptService uses the deterministic, model-free AcceptanceEvidenceEvaluator and does not consume an Agent Profile. A configurable ACCEPTANCE_ANALYST is still NOT_IMPLEMENTED.
- Preserve deterministic evidence verdicts as authoritative. Any future Acceptance Analyst output is advisory only and must not change PASS/FAIL/NOT_RUN or bypass verified Runner evidence.


## 2026-12-04 AI 模块功能契约补齐

本节为 AI 功能菜单建立独立 feature_key，不把同一套共享配置能力重复登记到 AI Studio、AI Dev 和 AI Chat。

| feature_key | 功能契约 | 所属模块 | 当前状态边界 |
|---|---|---|---|
| `ai-core.runtime-foundation` | `features/ai-core/overview.md` | AI Core | 共享协议/适配器/运行时；不拥有产品菜单和业务数据 |
| `ai-chat.conversation` | `features/ai-chat/overview.md` | AI Chat | 对话与会话模型偏好；不拥有媒体工作流 |
| `ai-configuration.overview` | `features/ai-configuration/overview.md` | AI Configuration | 配置目录已拆分；物理数据库与服务代码迁移仍部分完成 |
| `ai-configuration.providers` | `features/ai-configuration/providers.md` | AI Configuration | Provider CRUD/模型目录与独立 DB adapter；迁移执行器尚未分页恢复 |
| `ai-configuration.mcp-servers` | `features/ai-configuration/mcp-servers.md` | AI Configuration | MCP Server 配置与连接检查；Worker 执行仍受限 |
| `ai-configuration.plugins` | `features/ai-configuration/plugins.md` | AI Configuration | Plugin Manifest/版本配置；执行能力未开放 |
| `ai-configuration.vector-stores` | `features/ai-configuration/vector-stores.md` | AI Configuration | 向量库连接/索引参数；实时索引执行未验收 |
| `ai-configuration.tool-catalog` | `features/ai-configuration/tool-catalog.md` | AI Configuration | MCP Tool Manifest/JSON Schema/授权；不能等同工具可执行 |
| `ai-configuration.comfyui` | `features/ai-configuration/comfyui-configuration.md` | AI Configuration（入口）/ AI Studio（运行时） | 独立只读配置页；运行时服务与生成仍属于 Studio |
| `ai-studio.media-workbench` | `features/ai-studio/overview.md` | AI Studio | 图片/视频/工作流/资产/版本；真实 ComfyUI 生成需独立验收 |
| `ai-dev.software-workbench` | `features/ai-dev/overview.md` | AI Dev | 项目/会话/Agent/任务/Worker/验收/交付；全链路多 Agent 完成度需逐项核验 |

### AI 模块边界权威说明

- 模块依赖方向、配置数据归属、跨域访问禁止项见 `code/architecture/ai-module-boundaries.md`。
- Provider V1–V5 schema、独立连接配置、迁移账本与未完成恢复逻辑见 `code/backend/ai-config-provider-migration.md`。
- 六个菜单 route key、页面组件和权限映射见 `code/frontend/ai-configuration-navigation.md`。
- 本节记录的是功能目录；菜单实时授权、数据库部署状态和运行时可用性仍需按实际环境验收，不得仅凭页面存在标记完整。


## 2026-12-04 AI 模块功能契约补齐

本节为 AI 功能菜单建立独立 feature_key，不把同一套共享配置能力重复登记到 AI Studio、AI Dev 和 AI Chat。

| feature_key | 功能契约 | 所属模块 | 当前状态边界 |
|---|---|---|---|
| ai-core.runtime-foundation | features/ai-core/overview.md | AI Core | 共享协议/适配器/运行时；不拥有产品菜单和业务数据 |
| ai-chat.conversation | features/ai-chat/overview.md | AI Chat | 对话与会话模型偏好；不拥有媒体工作流 |
| ai-configuration.overview | features/ai-configuration/overview.md | AI Configuration | 配置目录已拆分；物理数据库与服务代码迁移仍部分完成 |
| ai-configuration.providers | features/ai-configuration/providers.md | AI Configuration | Provider CRUD/模型目录与独立 DB adapter；迁移执行器尚未分页恢复 |
| ai-configuration.mcp-servers | features/ai-configuration/mcp-servers.md | AI Configuration | MCP Server 配置与连接检查；Worker 执行仍受限 |
| ai-configuration.plugins | features/ai-configuration/plugins.md | AI Configuration | Plugin Manifest/版本配置；执行能力未开放 |
| ai-configuration.vector-stores | features/ai-configuration/vector-stores.md | AI Configuration | 向量库连接/索引参数；实时索引执行未验收 |
| ai-configuration.tool-catalog | features/ai-configuration/tool-catalog.md | AI Configuration | MCP Tool Manifest/JSON Schema/授权；不能等同工具可执行 |
| ai-configuration.comfyui | features/ai-configuration/comfyui-configuration.md | AI Configuration 入口 / AI Studio 运行时 | 独立只读配置页；运行时服务与生成仍属于 Studio |
| ai-studio.media-workbench | features/ai-studio/overview.md | AI Studio | 图片/视频/工作流/资产/版本；真实 ComfyUI 生成需独立验收 |
| ai-dev.software-workbench | features/ai-dev/overview.md | AI Dev | 项目/会话/Agent/任务/Worker/验收/交付；全链路多 Agent 完成度需逐项核验 |

模块依赖方向、配置数据归属和禁止耦合见 code/architecture/ai-module-boundaries.md；Provider V1–V5 schema 和迁移执行器限制见 code/backend/ai-config-provider-migration.md；六个菜单 route key、页面组件和权限映射见 code/frontend/ai-configuration-navigation.md。


## 10. 移动端 Refresh Token 迁移专项契约（2026-12-10）

| feature_key | 契约 | 当前状态 |
|---|---|---|
| `auth.mobile-refresh-token-rotation` | `features/auth/mobile-refresh-token-rotation.md`（待从源码逐项核对） | Phase 1 组件分支已关闭且未合并；Controller 尚未接入 |
| `auth.mobile-refresh-token-legacy-key-migration` | `features/auth/mobile-refresh-token-legacy-key-migration.md` | 迁移设计已建立；工具、冻结/排空、Redis Cluster 实测均 NOT_RUN |

关键契约：旧/新 Redis key 不同 slot 时，不得假设跨 slot Lua 原子性；迁移前冻结并排空旧 writer；NX 写入、TTL 不延长、目标核验、旧值 compare-and-delete、全量残留扫描和中断恢复缺一不可。完成设计文档不代表迁移已实现或验收。
