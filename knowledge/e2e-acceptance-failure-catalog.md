# E2E 验收失败与根因目录（2026-12-03）

> 用途：同一功能复验时先查本目录，按“现象 → 根因 → 固定修复 → 验证”直接匹配，避免反复从零排查。
> 范围：React/Playwright E2E、Runner manifest、AI Dev/AI Studio 前置数据。
> 记录原则：只记录已实际观察到的失败；未复验通过的事项标 `NOT_RUN` / `NOT_VERIFIED`。

## A. Playwright 选择器与 AntD 语义

### A1. 两字中文按钮实际可访问名带空格

- 现象：`getByRole('button', { name: '编辑' })` 超时；DOM 文本是 `编 辑`、`确 定`、`收 藏`、`刷 新`。
- 根因：AntD 对两个中文字符的按钮自动插入空格。
- 固定修复：使用 `/^编\s*辑$/`、`/确\s*定/`、`/收\s*藏/`；不要用无空格 exact 文本。
- 证据：Frontend #322、#329、#335 验收日志。
- 状态：已修复；后续新按钮默认按正则验收。

### A2. AntD v6 Select 的已选项 class 变化

- 现象：`.ant-select-selection-item` 找不到，页面实际显示已选模型。
- 根因：AntD 6 使用 `.ant-select-content`，不是旧版 `.ant-select-selection-item`。
- 固定修复：定位 `.ai-model-picker .ant-select-content` 或使用 `[title]`；下拉项用 `.ant-select-item-option-content`。
- 证据：Frontend #323。
- 状态：已修复。

### A3. 下拉项“元素在视口外”导致 click 超时

- 现象：locator 已解析到 `.ant-select-item-option`，但 `element is outside of the viewport`。
- 根因：AntD 下拉浮层在 720p 视口中超出可点击区域，Playwright 自动滚动仍无法命中。
- 固定修复：对选项使用 `evaluate((el) => (el as HTMLElement).click())`；或键盘选择；不要反复 `.click()`。
- 证据：Frontend #330、#331、#333/#335 的工作台项目/会话选择。
- 状态：测试侧已修复；产品布局仍建议后续优化下拉定位。

### A4. strict mode violation：同一文本命中多个元素

- 现象：`getByText('收藏执行')` / `FAIL` / `PASS` / `tests.test_requirement` 命中 2–4 个元素。
- 根因：筛选器已选值、下拉选项、表格固定列克隆、验收明细同时渲染同一文本。
- 固定修复：限定 row/dialog 范围；对状态标签用 `.first()`；筛选下拉用 `.ant-select-item-option-content`，不要全局文本。
- 证据：Frontend #329、#335、#337。
- 状态：已修复；属于高频问题。

### A5. 表格 ID 截断导致 exact 文本失败

- 现象：`getByText(execution.id)` 不可见；单元格显示 `exec-lin…`。
- 根因：列宽省略号截断 DOM 文本。
- 固定修复：用 workflowId/row 过滤，或断言 `row` 可见；必要时读 `title` 属性。
- 证据：Frontend #332、#337。
- 状态：已修复。

### A6. 隐藏弹窗仍留在 DOM，`ant-modal-close` 多匹配

- 现象：`locator('.ant-modal-close')` strict violation，命中 2–3 个；点击被遮罩/旧弹窗阻塞。
- 根因：AntD Modal 关闭后 DOM 保留；测试连续打开快照、计划、测试设计弹窗。
- 固定修复：`.ant-modal-close:visible` 或 `.ant-modal-wrap:visible .ant-modal-close`；关闭后等待目标弹窗出现。
- 证据：Frontend #335（`任务运行配置快照`、`AI 任务计划预览`、测试设计）。
- 状态：测试侧已修复；#335 仍有状态刷新问题未验收。

## B. 测试结构与 React 生命周期

### B1. test 被放在 describe 外，beforeEach 未执行

- 现象：页面 `about:blank#/aiDevAgents`，body 为空，随后 `getByTitle('收藏执行')` 超时；无登录请求。
- 根因：文件中 describe 被提前 `})` 关闭，新增 test 落在顶层；beforeEach 不执行。
- 固定修复：新增 test 前检查 `npx playwright test --list <spec>` 的 describe 归属；确保只保留一个文件末尾 `})`。
- 证据：Frontend #328 首次运行。
- 状态：已修复；**新增 test 必须先 `--list` 验证数量与层级**。

### B2. page.route 回调少一个 `}` / `)`

- 现象：`SyntaxError: Unexpected token (287:0)`、`'}' expected`、`No tests found`。
- 根因：嵌套 `page.route(..., async route => { return condition ? route.fulfill({...}) : ... })` 闭合数量错误；或 ternary 对象工厂多/少括号。
- 固定修复：用 TypeScript parser 先验：
  `node -e "const fs=require('fs'),ts=require('typescript');const f=ts.createSourceFile('x',fs.readFileSync('spec','utf8'),99,true);console.log(f.parseDiagnostics)"`
  然后 `npx playwright test --list <spec>`。
- 证据：Frontend #335 复验多次。
- 状态：已修复。

### B3. 规划成功弹窗未关闭，后续按钮被遮挡

- 现象：点击“测试设计”超时，页面快照显示“AI 任务计划预览”仍打开。
- 根因：生成计划成功后 product 打开 preview modal，测试未关闭就操作表格行。
- 固定修复：断言预览内容后关闭可见 modal，再继续。
- 证据：Frontend #335。
- 状态：测试侧已加关闭；状态刷新仍未通过。

### B4. 规划后任务行状态未刷新为“待执行”

- 现象：`toContainText('待执行')` 实际 `待规划`；计划 modal 已显示计划 JSON。
- 根因：plan 成功后 `refreshTasks()` 返回旧状态并覆盖本地状态；仅靠刷新 GET 不能反映 mocked plan 结果。
- 固定修复（建议）：plan 成功后使用返回的 `planned` task 做本地 upsert，且在 refresh 完成后再合并，避免旧响应覆盖。
- 证据：Frontend #333/#335 多轮复验；#335 head `4e228df9` 仍在关闭计划弹窗后被后续 refresh 覆盖回 CREATED，`测试设计` 按钮随之消失。
- 状态：`NOT_VERIFIED`；#335 仍 open。修复方向：计划成功后以返回 task 做权威 upsert，并让 refresh 结果与本地版本/status 合并，禁止旧响应回退状态。

### B5. 多次本地 LLM 推理共用短测试超时

- 现象：需求分析/计划 E2E 在模型推理阶段可能出现 Playwright 等待超时；同一条长流程连续执行两次需求分析和一次计划生成。
- 已确认的测试配置风险：Frontend #331 原测试总时限为 120 秒；模型接口使用默认 `page.waitForResponse` 等待时间（30 秒）。这不足以稳定覆盖慢速本地模型推理，但仅凭配置不能断言它就是某次超时的唯一根因。
- 已有环境根因记录：优先检查本目录 C1-C4。特别是 C2：容器到宿主 Ollama 的 HTTP 路径不可达；宿主机 curl 成功不能证明容器内请求可用。503 / provider endpoint unavailable 是环境链路故障，不应通过单纯增加 Playwright timeout 掩盖。
- 固定修复：模型推理请求单独使用 180 秒 response timeout；包含三次模型推理的完整流程使用 480 秒 test timeout；HTTP 非 2xx 时输出阶段名、状态码和响应体；等待超时时输出阶段名并指向 C1-C4。普通登录、CRUD 和审核请求继续使用默认超时。
- 验收前置：从 AI Dev 容器内部对配置的 Provider endpoint 做 HTTP 探测；分别确认连接、响应状态和模型可用。若收到 503，先修复容器网络/Provider 配置，不要继续盲目重跑。
- 证据：Frontend #331 原始 E2E spec；最终修复 HEAD `74db918459727f84fafbd8958816c49ddfd0bf0a`（模型阶段超时、错误诊断、AntD 下拉和可见 Modal 修复）。
- 状态：代码修复已提交；Playwright 复验 `NOT_RUN`。当前 GitHub CI #47058190843 的 E2E jobs 是 `SKIPPED`，该 run 本身没有执行 E2E，因此不能把它记作 E2E timeout 或 PASS。

## C. AI Dev 前置环境与接口

### C1. 要求分析 409：无启用模型供应商

- 现象：`/requirements/analyze` 返回 409，服务日志 `No enabled model provider configured for route ollama`。
- 根因：租户未配置 provider，或 provider 缓存/配置未生效。
- 固定修复：为验收租户配置 `OLLAMA` provider（`/api/chat`），重启 ai-dev 使配置缓存失效。
- 证据：Frontend #331 复验。
- 状态：配置后转为 C2。

### C2. 要求分析 503：provider endpoint unavailable

- 现象：`503 Model provider endpoint is unavailable`；宿主 `curl 127.0.0.1:11434` 正常。
- 根因：容器到宿主 Ollama 的 HTTP 路径不可达（Ollama 仅监听 IPv6 `*:11434`；`host.docker.internal` 解析/路由不稳定）。
- 固定修复：优先让 Ollama 监听 `0.0.0.0:11434`，或增加容器可达的 IPv4 端口转发；验收前先做容器内 HTTP 探测，不能只看宿主 curl。
- 证据：Frontend #331；容器内 TCP 可连但 HTTP 仍失败。
- 状态：`NOT_VERIFIED`；#331 open。

### C3. 任务快照 agentProfiles 非法/重复

- 现象：`500 Task runtime configuration snapshot is invalid: Agent profile snapshot entry is invalid or has duplicate roles`。
- 根因：历史 E2E 留下的 `e2e-developer-*` profile 的 `model_route` 为空；并非真正重复，校验消息是聚合的。
- 固定修复：清理租户测试 profile；或 snapshot 生成时排除非法 route 并保留可诊断原因。
- 证据：Backend 验收环境，Frontend #331 首次分析。
- 状态：测试数据已清理；产品错误信息仍建议拆分。

### C4. 阶段路由缺失 409

- 现象：`Task runtime snapshot has no enabled route for stage REQUIREMENT_ANALYSIS`。
- 根因：任务创建时快照没有 stage route；事后补路由不影响旧任务快照。
- 固定修复：在创建任务前配置 `REQUIREMENT_ANALYSIS` / `PLAN_DESIGN` 路由；旧任务需新建。
- 证据：Frontend #331。
- 状态：已配置；被 C2 阻断。

## D. Runner / 证据

### D1. manifest 分支名与本地分支不一致

- 现象：Runner `NOT_RUN`，`preflight_error=current branch does not match manifest`。
- 根因：只把远端分支 push 成带后缀名，本地仍是无后缀分支。
- 固定修复：`git checkout -B <manifest.branch> <exact-sha>` 后再跑；manifest 用 40 位 SHA。
- 证据：Frontend #322 首跑。
- 状态：已修复。

### D2. 非管理员验收凭据缺失导致 SKIPPED

- 现象：`ai-studio-e2e` 返回 `ok=true` 但 `skipped=["missing env: E2E_NON_ADMIN_USERNAME,..."]`。
- 根因：workflow 将缺凭据视为 SKIPPED，不能当 PASS。
- 固定修复：运行前显式提供专用非管理员凭据；Runner/报告必须把 skipped 标为 NOT_RUN，不得计 PASS。
- 证据：Ops #101 首跑。
- 状态：已修复；后续必须区分 SKIPPED 与 PASS。

## E. 复验建议顺序

1. `node`/TS parser 检查 spec 语法。
2. `npx playwright test --list <spec>` 确认 test 数量与 describe。
3. 只跑失败用例，确认选择器/DOM，再跑完整 spec。
4. 产品/接口阻塞先查后端日志的 cause，不要用修改测试掩盖 4xx/5xx。
5. 任何 PASS 必须绑定精确 40 位 HEAD + 实际命令 + 证据目录；不同 SHA 只能标历史证据。


## B5 复核补充（2026-12-04）：浏览器 Axios 客户端超时早于模型 E2E 等待

- 新发现：Frontend #354/#357 的 `src/api/http.ts` Axios 全局 timeout 为 15 秒，而 `analyzeAiDevTaskRequirements()` 和 `planAiDevTask()` 没有单独覆盖 timeout。Playwright 虽为模型响应等待 180 秒，Axios 仍会先在 15 秒主动终止请求。
- 该问题与 C1-C4 是不同层次：C1-C4 解释 Provider 配置/网络/快照路由错误；15 秒 Axios timeout 是前端客户端主动中止，不能靠增加 Playwright 等待时间解决。
- 固定修复：模型推理 API 使用独立 180 秒 Axios timeout；普通 API 保留全局 15 秒。E2E response wait 使用 185 秒，确保能观察客户端 timeout 后的失败响应/transport failure，并记录 request 是否已发出与 requestfailed 原因。
- 代码修复已在 Frontend PR #357 提交；TypeScript、ESLint、Vite build、Playwright --list、容器内 Provider 探测及真实模型 E2E 仍 NOT_RUN。不可将代码提交当作验收 PASS。


## E.3 Shared AI configuration pagination E2E mocks retired API routes (2026-12-04)

- 现象：AI 配置中心已从 AI Dev 私有配置页面迁移到共享 `AiConfigurationPage`，但历史分页 E2E 仍 mock `/ai-dev/v1/{mcp-servers,plugins,vector-stores,...}`，页面实际调用 `/ai/v1/config/{providers,mcp-servers,plugins,vector-stores}` 和 per-server `/tools`。
- 另一个漂移点：历史用例导航到 `aiDevAgents`，但断言 AI 配置中心标题；Agent 团队与 AI 配置中心是不同页面职责。配置测试应使用 `aiDevConfiguration` 兼容路由。
- 固定修复：按当前 API wrapper 路径 mock Provider、MCP Server、MCP Tool Manifest、Plugin、Vector Store 五组数据；每组 11 行，逐表验证 10→1 分页、页码切换；断言所有五组新 API 请求均实际发生，且没有请求旧 `/ai-dev/v1/` 配置路径。
- 证据：Frontend Draft PR #359，head `b17c05d57a388fdbe13434139fa37ab903b3e80b`。
- 验收：exact-head CI #2569 (run `47260973437`) failed before visible steps, Build Job steps=null, Logs BlobNotFound, no artifacts, authenticated E2E skipped. Local parser/typecheck/lint/build/Playwright remain NOT_RUN. This is test fixture correction only, not PASS.
- 复验：先 `npx playwright test --list e2e/ai-dev-workbench-menu.spec.ts`，再运行该 spec 的配置中心用例，最后完整 spec；检查实际 route 是否为 `aiDevConfiguration`，并绑定精确 SHA 和原始报告。


## E.4 Provider model catalog lookup stale-response race (2026-12-04)

- 现象：共享 AI 配置页 Provider「读取模型」复用通用 refresh request ID，但 finally 无条件清空单一 loading key。刷新/请求交错时旧请求可能覆盖模型目录、清除新请求 loading 或弹出过期错误。
- 修复：使用独立单调 request sequence 和 providerKey → request ID 映射；只允许当前请求更新结果/提示/清理 loading；完整 refresh 使在途目录请求失效；同一时间只允许读取一个 Provider。
- 代码：Frontend 分支 `fix/ai-config-provider-catalog-race-20261204`，提交 `da191600cecc019c6fd329af48d9769e9f46c647`。
- 验收记录：`doc/acceptance/AI_CONFIGURATION_PROVIDER_CATALOG_RACE_20261204.md`；TypeScript/ESLint/Build/Playwright/真实 Provider 仍 NOT_RUN，不能标记 PASS。
- 复验重点：慢响应 Provider A → 刷新 → Provider B；确认 A 不更新目录、不弹旧错误、不清除 B 的 loading；B 返回后只更新 B 的模型目录。


### E.4 CI status update

- Provider catalog race fix exact code/E2E head `e10bbde30583dbc4abec6546e1e83af00c59972f` triggered frontend-ci #2573 (`47261646448`): build Job steps=null, Logs BlobNotFound, no artifacts, authenticated E2E skipped.
- No command execution is evidenced; local exact-head checks and the new delayed-response Playwright scenario remain NOT_RUN. Do not classify as code failure or PASS.
- Frontend Draft PR #360 now includes the CI observation; latest docs-only PR head is `3896ed81ab2b1147c553a0276b775ba393b254ad`.
## F. AI Dev 需求分析请求无响应（2026-12-04）

- 现象：`POST /ai-dev/v1/tasks/{id}/requirements/analyze` 进入 `TaskController` 后 180s 无响应；无 `ai_dev_task_stage_analysis` 记录。
- 已排除：
  - 端点不存在：部署新 jar 后已映射。
  - Spring 构造器：`ModelProviderService` 需 `@Autowired` 标注 `DatabaseClient` 构造器。
  - 容器网络：ai-dev → `192.168.2.6:1234` 可连接，出现 TIME_WAIT。
- 关键变量：需求分析 prompt 约 732 字符，中文 JSON 约束；`max_output_tokens` 原为 2048。
- 实测 LM Studio `google/gemma-4-e4b`：
  - 短 prompt + 256 tokens：约 6s。
  - 732 字符需求分析 prompt + 256 tokens：约 31s（直接 curl）。
  - 同 prompt + 2048 tokens：>120s 未返回。
- 结论：长输出上限与本地模型推理速度不匹配；默认 `ProviderTimeoutPolicy` 90s 会先超时。
- 处置建议：
  1. 为 REQUIREMENT_ANALYSIS 显式设置 `max_output_tokens<=512`，并实测返回完整 JSON。
  2. provider `runtimeOptions.timeoutMs` 与模型速度匹配，且不得高于测试等待预算。
  3. 备选模型（本环境实测短请求）：`qwen/qwen3.5-9b` 约 25s/256 tokens；`deepseek-v4-pro-qwen3.5-9b-mtp` 待测。
  4. LM Studio 为单队列时，被放弃的长请求会阻塞后续请求；复验前应等待队列清空或重启模型服务。
- 证据：Backend `eb0fd7ec`、Frontend #354 `c57a5e6c`；ai-dev 调试日志 `AI_DEBUG_BODY`.


## E.5 AI Configuration menu split acceptance (2026-12-04)

- 需求：AI 配置作为独立目录，拆分 AI 供应商、MCP Server、功能插件、AI 向量库、工具清单、ComfyUI 配置六个子菜单；AI Studio 与 AI Dev 保持独立业务边界。
- 前端实现：Frontend Draft PR #361；子页复用共享配置 API，工具清单独立呈现；ComfyUI 页隐藏 Ollama，并跳过 Ollama inventory / AI Studio model-agent 数据请求。新增菜单树和路由隔离 E2E。
- 后端实现：Backend Draft PR #1282，Flyway V269；把 /ai/configuration 变为目录并创建六个叶子节点，补齐 ai:config 权限和旧权限映射，附 SQL verification。
- 验收：Frontend exact code head `d2afbcedb7eba8a58057caadc7d3c8e1e688c0d8` 的 CI #2575 (`47263740013`) 在可见步骤前失败：Build Job steps=null、Logs BlobNotFound、无 artifacts，认证 E2E 跳过。未证明源码命令执行；TypeScript/ESLint/Vite/Playwright 本地检查 NOT_RUN。
- Backend V269 Flyway PostgreSQL、菜单角色树、权限映射与 Maven 验收 NOT_RUN；不能因 migration 文件已提交而标记通过。
- 重要边界：ComfyUI 当前页仅展示部署配置来源的状态/GPU/模型资源，服务地址和凭据尚无 UI 写 API；创作工作流与生成资产仍属 AI Studio。
- 复验：先在 V268 PostgreSQL 基线应用 V269，再运行 `doc/sql/ai-configuration-menu-v269-verification.sql`；验证角色菜单树和权限隔离；前端执行 `npx playwright test --list e2e/ai-configuration-menu.spec.ts` 后运行完整 spec，最后 TypeScript/ESLint/Vite build。


- Latest docs-only PR #361 head `a83fe44a62dbbf521103d9d85f37b31130bb2a6f` also triggered frontend-ci #2576 (`47263820433`): Build Job steps=null, Logs BlobNotFound, no artifacts, authenticated E2E skipped. It repeats the pre-step observability failure and does not establish a source-level failure or PASS.


- Follow-up frontend refinements after CI #2576: corrected section-selector rendering, legacy `aiConfiguration` bookmark alias, and asserted ComfyUI route does not request Ollama inventory while AI Studio still renders Ollama. Implementation source commit `7d6f16f5524fb636e75ffcb36234e722719d84e0`; latest acceptance-doc commit `33f683ba1c320391d85afd59ea36de58f64592ef`. No exact-head local validation evidence; NOT_RUN.


- Follow-up exact docs head `33f683ba1c320391d85afd59ea36de58f64592ef` triggered frontend-ci #2580 (`47264243183`): Typecheck/build Job steps=null, Logs BlobNotFound, no artifacts; authenticated AI Studio and AI Dev E2E skipped. No build/test command execution is evidenced; local checks remain NOT_RUN.


- ComfyUI route was further isolated from AI Studio operations: it skips Ollama inventory, Provider capacity API, Model Agent APIs and model-agent/model-asset admin panels; AI Studio engine view retains those panels. Regression E2E now asserts the separation. Code commit `f9490e9d6b6b775a255c64ef4c476174e0640682`, E2E commit `b70fd3f87fd77edd267e81fef40cfd7058563a2d`; execution remains NOT_RUN.


- Backend PR #1282 CI #7979 (`47263762279`) progressed: PostgreSQL job successfully initialized the empty schema and applied all migrations including V269 to `onevue_it_ci`; Flyway empty/upgrade integration test was still in progress at last check, with remaining PostgreSQL and unit suites pending. Record migration application as PASS for this CI run only; full backend acceptance remains NOT_VERIFIED.


- Backend CI #7979 PostgreSQL job `144809298806` completed **Flyway empty/upgrade IT** successfully (step 14), confirming the CI V268 database upgrades through V269. Other PostgreSQL suites remained in progress and Unit tests queued at the time of observation; full backend acceptance remains pending.
### F.1 追加根因（2026-12-04 复验）

- Axios 全局 timeout 15s，`analyzeAiDevTaskRequirements`/`planAiDevTask` 未覆盖，浏览器会在模型返回前主动中止；PR #357 已加 180s 独立 timeout。
- 后端解析只接受纯 JSON；本地 gemma/qwen 返回 ```json ... ``` markdown 围栏，导致 502 `does not match the required JSON contract`。
- 修复：`TaskStageAnalysisService.unwrapJsonOutput` 提取首个 `{` 到最后一个 `}`；Backend #1281 合并 `e7dd8990`，单测 570/0。
- 复验：首次需求分析已成功落库；完整用例仍受单阶段约 4m37s 的模型时延影响，第二次分析+审阅+规划超出 720s 测试预算。
- 备选模型：`qwen/qwen3.5-9b` 仍输出 reasoning_content；`deepseek-v4-pro-qwen3.5-9b-mtp` 未实测。


- Backend V269 follow-up added database-level assertions to FlywayMigrationIT: a role seeded with legacy read permissions must receive only the six shared read capabilities/menu pages and both ancestors, no write grants, while global ADMIN receives all 11 configuration permissions. AI Studio, AI Dev and AI Configuration sibling boundaries are asserted. Test head `4ca3beac9bcf312ccb24ae7eaffd16b6eb09ef57`; backend CI #7982 pending. Earlier #7979 Flyway IT PASS did not include these new assertions.


## E.6 Backend CI #7979 exposed stale AI Chat test compilation failure (2026-12-04)

- Backend CI #7979 (`47263762279`) applied V269 and passed Flyway empty/upgrade IT; PostgreSQL report contained 301 tests with 0 failures/errors, but job failed downstream. Unit report contained 598 tests with 0 failures/errors, but Maven testCompile failed in onevue-ai-chat.
- Root cause: obsolete `ChatProviderModelCatalogTest.java` referenced removed production types `ChatProviderHttpClientFactory` and `ChatProviderModelCatalog`. Current Chat implementation persists providerKey/modelId through `ChatProviderSelectionValidator` and `ChatSessionModelPreferenceService`; existing `ChatProviderSelectionValidatorTest` covers that current behavior.
- Repair: deleted the stale test file, added dedicated V269 menu/permission migration assertions to FlywayMigrationIT, and wrote `doc/acceptance/AI_CONFIGURATION_MENU_V269_20261204.md`.
- Repair code head `513e416e4d14b53888bf0f65d9ce518d4b6a668d`; CI #7982 (`47265292426`) pending. Do not mark backend acceptance PASS until new exact-head Flyway, PostgreSQL and Unit suites complete.


- Latest frontend code head `df39fdd2d335431ee5ba63a23574e6f5721bb1d9` CI #2585 (`47265798821`) repeats the pre-step failure: Build Job steps=null, Logs BlobNotFound, no artifacts, authenticated E2E skipped. No TypeScript/ESLint/Vite/Playwright execution evidence; local checks remain NOT_RUN.


- Backend CI #7984 update: Unit tests job `144816456635` PASS (Maven BUILD SUCCESS, 1,945 tests, 0 failures/errors, 5 skipped); Alert adapter security smoke PASS. PostgreSQL integration job remains queued; V269 FlywayMigrationIT role/menu assertions are not yet verified on the latest head.


- Frontend menu split added five independently lazy-loaded wrapper pages (AI Providers, MCP Servers, Plugins, Vector Stores, Tool Manifest) over the shared CRUD implementation, each with its own heading and data-fetch scope. Latest source/E2E head `8e14f9d5b344e256763d7573161b65012b947c3e`; CI #2593 (`47266154115`) repeated the pre-step failure: steps=null, Logs BlobNotFound, no artifacts, authenticated E2E skipped. Local TypeScript/ESLint/Vite/Playwright remain NOT_RUN.


## E.5 AI Configuration menu directory split (2026-12-04)

- 需求：将 AI 配置从聚合页拆为独立目录及 AI 供应商、MCP Server、功能插件、AI 向量库、工具清单、ComfyUI 配置六个子页面；AI Studio、AI Dev、AI 对话仍为独立业务域。
- 前端分支 `jake1012wj/onevue-admin:feat/ai-config-menu-pages-20261204`：六个路由/页面、按 section 只加载对应配置 API、工具清单从 MCP Server 页面拆出、ComfyUI 状态页、菜单国际化及专项 E2E。
- 后端分支 `jake1012wj/onevue-webflux:feat/ai-config-menu-pages-20261204`：Flyway `V269__ai_configuration_navigation_pages.sql` 建立 AI 配置父目录和六个子菜单，复用现有读取权限与角色菜单授权。
- ComfyUI 目前只有状态和节点元数据读取 API，没有安全配置写入 API；页面明确只读，不伪造可编辑配置。需后续单独实现后端配置 API。
- 验收：前端 TypeScript/ESLint/Build/Playwright、后端 Flyway/PostgreSQL IT 均 NOT_RUN；不标记 PASS，不合并。


- Hardened the V269 least-privilege FlywayMigrationIT fixture from role ID 3 to reserved test ID 990004 to avoid baseline collisions; production migration remains ID-independent. Backend test commit `2258395187c675476d70d5df8015e3a65f6f47af`.


- Frontend CI #2594 (`47266358804`) on acceptance-doc head `781a34a8978614db06d7c109c7355a0a348f68f8` repeated the pre-step failure: Build Job steps=null, Logs BlobNotFound, no artifacts; authenticated E2E skipped. No frontend build/test execution evidence; local checks remain NOT_RUN.


- Backend CI #7984 PostgreSQL job `144816457131`: V269 migration application and Flyway empty/upgrade IT passed (step 14); AI Redis shared-state IT also passed (step 26), clearing the prior #7979 compile blocker after stale test deletion. File object staging/cleanup IT was still running. Latest fixture-ID hardening commit `2258395187c675476d70d5df8015e3a65f6f47af`; exact-head CI #7987 pending.


### E.5 CI status update

- Frontend PR #362 exact code head `25bd80d35d7114f23c1f0b64f5f1bd05be57e53f` triggered CI #2597 (`47266778945`): typecheck/build Job steps=null, Logs BlobNotFound, no artifacts, authenticated E2E skipped. No commands are evidenced; local checks remain NOT_RUN.
- Backend PR #1283 CI #7988 (`47266707891`) was queued when checked; unit, PostgreSQL IT and security smoke jobs were still queued. No backend test result yet.
- Both PRs remain Draft and must not merge before local migration, frontend checks and role-based menu acceptance.


- Backend CI #7984 (`47265631888`) completed all jobs PASS: Unit 1,945 tests / 0 failures / 0 errors / 5 skipped; PostgreSQL 400 tests / 0 failures / 0 errors / 0 skipped, including FlywayMigrationIT 1/1; Alert adapter smoke 18/18. The stale ChatProviderModelCatalogTest compile blocker is resolved. Exact latest fixture-ID hardening (role ID 990004) is pending CI #7987.


- Frontend docs-head CI #2596 (`47266755692`) on `3b8100861f5fa1d0c0140301841b4f919a1a8916`: Build Job `144819146181` failed with steps=null, Logs BlobNotFound, no artifacts; authenticated AI Studio/AI Dev E2E skipped. Same pre-step observability failure, no source diagnostic or build/test execution evidence; local checks remain NOT_RUN.


### E.5 backend migration CI progress

- Backend PR #1283 run #7988 (`47266707891`), migration source head `fcd519cd85139c33eeddd620f2928482feeffe01`.
- Flyway migration apply and Flyway empty/upgrade IT passed; Ollama model lifecycle PostgreSQL IT and Auth persistence/MFA concurrency IT also passed.
- Tenant role isolation IT was in progress at last check; remaining PostgreSQL suites and Unit tests not complete. Do not mark backend CI PASS yet.


- Latest backend acceptance-document head `48be97c3d7a72813d4c3326d66c9faa4e648b86c` triggered CI #7990 (`47267009343`), currently pending. Earlier #7984 passed all jobs; #7990 confirms the final role-ID hardening and latest docs on exact head.


### E.5 duplicate branch consolidation

- During parallel implementation review, found a more complete existing frontend PR #361 and backend PR #1282. #361 has six page modules, ComfyUI/Ollama separation and menu/API E2E; #1282 has V269 shared permission migration, legacy grant mapping, FlywayMigrationIT assertions, SQL verification and architecture docs.
- The duplicate PRs created in this turn (#362 and #1283) were closed rather than keeping competing route names and duplicate V269 migrations.
- Transferred the hidden legacy `aiConfiguration` route guard and its regression assertion to Frontend PR #361 (commits `db5196b6`, `a55f14e8`).
- Continue on Frontend #361 + Backend #1282. ComfyUI dynamic write configuration is a separate follow-up Backend issue #1284; current UI remains read-only/deployment-managed.
- Backend #1282 exact-head CI #7990 (`47267009343`) remains pending; Frontend #361 has no successful exact-head CI evidence yet. Do not merge.


### E.5 frontend exact-head CI update

- Consolidated Frontend PR #361 source head `a55f14e8a7fb66c7ca2796ed43bac02f6e2f6636` triggered CI #2602 (`47267664030`): build job steps=null, Logs BlobNotFound, no artifacts, authenticated E2E skipped.
- No commands are evidenced; TypeScript/ESLint/Build/Playwright remain NOT_RUN. Keep PR #361 Draft and do not interpret this as a source-level failure or PASS.


### E.5 latest consolidated branch heads

- Frontend PR #361 latest source head `c3c2a28c208880563bf688862fecf0a7561f6a8d` includes the legacy-route compatibility regression and ComfyUI deployment-property boundary notice. Docs head `c4c013077b691c04f824bd170403334645b48d95`. No workflow run is attached to the latest code head; previous #2602 remains a pre-step BlobNotFound failure.
- Backend PR #1282 latest exact source/test head `48be97c3d7a72813d4c3326d66c9faa4e648b86c`; CI #7990 (`47267009343`) is pending and has not started visible jobs. Earlier #7984 passed all jobs, but #7990 is required for exact latest-head fixture hardening.
- Follow-up ComfyUI runtime config API issue #1284 is open; the menu PR remains read-only and does not claim dynamic editing.


### E.5 frontend exact-head CI #2604

- Consolidated Frontend PR #361 source head `c3c2a28c208880563bf688862fecf0a7561f6a8d` triggered CI #2604 (`47268110335`): typecheck/build job `steps=null`, Logs BlobNotFound, no artifacts, authenticated E2E skipped.
- No command execution is evidenced; local TypeScript/ESLint/Build/Playwright remain NOT_RUN. Keep Draft; do not treat this as a source diagnostic or PASS.


### E.5 superseded backend CI #7988 final result

- Closed duplicate Backend PR #1283 run #7988 (`47266707891`) completed with PostgreSQL integration job FAILURE at `AI Redis shared-state IT` and Unit job FAILURE at `Run unit tests`; Alert adapter smoke passed.
- The superset Backend PR #1282 documents and repairs the stale AI Chat testCompile blocker by removing obsolete `ChatProviderModelCatalogTest`, and adds V269-specific FlywayMigrationIT assertions. Earlier #1282 run #7984 passed all jobs (Unit 1,945 tests, PostgreSQL 400 tests, Alert smoke 18/18); exact latest head awaits #7990.
- Do not use #1283's partial migration/Flyway success as full acceptance evidence.

# E.5 CI Runner / workflow 复核补充（2026-12-04）

- Frontend #361 workflow 定义 `.github/workflows/frontend-ci.yml`：Typecheck/build 使用 GitHub-hosted `ubuntu-latest`；两个认证 E2E job 使用 `[self-hosted, macOS, ARM64, onevue-mac]`，并且都依赖 build 成功。
- Frontend CI #2604 (`47268110335`) 的 Typecheck/build job `144823696981` 已结束 failure，但 GitHub Jobs API 返回 `steps=null`、`logs_url=null`；run artifacts 为空；两个依赖 build 的认证 E2E job 均 skipped。由于失败 job 是 `ubuntu-latest` 而不是私有 macOS Runner，当前证据不足以把根因归到 onevue-mac Runner、Playwright、TypeScript 或代码；更接近 GitHub-hosted job 初始化/日志采集层故障，但仍需 GitHub run/job 事件或支持日志才能定因。
- Backend #1282 workflow 定义 `.github/workflows/backend-ci.yml`：Unit、PostgreSQL integration、Alert smoke 三个 job 均使用同一组 `[self-hosted, macOS, ARM64, onevue-mac]` labels；workflow concurrency group 为 `backend-ci-${{ github.ref }}` 且 `cancel-in-progress: false`。
- Backend CI #7990 (`47267009343`) 当前 jobs API 已返回三个 job，但三者均 queued，`steps=null`。这表示 run 已创建且 job 已入队，不能误报为“没有 job”；可能受同一 ref 的 concurrency 队列或 self-hosted Runner 可用性影响，现有信息尚不能区分。继续检查 Runner 在线状态/前序同 ref run 释放情况，不重复创建无效 rerun。
- Frontend #2604 无 artifacts；Backend #7990 尚未产生 artifacts（job queued）。上述状态均不构成任何代码测试 PASS 或 FAIL。
- 当前处理：保持 Frontend #361 / Backend #1282 Draft；本执行环境没有项目本地 checkout，TypeScript、ESLint、Vite、Playwright、Maven 与数据库角色菜单验收均 `NOT_RUN`。只在精确 SHA 对应的命令/报告可见后更新 PASS。

- Frontend latest docs-only head `36fc2afc5043b9c354a509f78b73fc0fac0a4730` triggered CI #2606 (`47268373637`): Typecheck/build job `144824576907` again completed failure with `steps=null` and `logs_url=null`; authenticated AI Studio/video and AI Dev E2E jobs skipped; artifacts empty. This is a third recent recurrence on the consolidated PR path (#2602/#2604/#2606), still without source-level diagnostics or proof any build/test command executed.
- Since #2606 is docs-head and #2604 is the latest source-code-head run, neither establishes the source implementation as failed or passed. Stop creating repetitive workflow reruns until GitHub-hosted runner initialization/log retrieval is diagnosed; local checks remain `NOT_RUN`.
## E.7 AI 配置菜单拆分 CI 基础设施跟踪（2026-12-04）

- Frontend #361 latest docs-head CI #2606 (`47268373637`) again failed before visible steps: build job `144824576907` had `steps=null`, `logs_url=null`, no artifacts; both authenticated E2E jobs skipped. Workflow source confirms build uses GitHub-hosted `ubuntu-latest`; `onevue-mac` is only used by downstream authenticated E2E. Do not attribute this failure to the private Mac runner or to TypeScript/ESLint/Vite without step evidence.
- Opened Frontend issue [#363](https://github.com/jake1012wj/onevue-admin/issues/363) to investigate repeated GitHub-hosted job pre-step failures and missing logs. Acceptance requires a runner-assigned exact-head run with visible steps and retrievable diagnostics.
- Backend #1282 exact-head run #7990 (`47267009343`) remains with three queued jobs: Unit `144825847035`, PostgreSQL `144825847157`, Alert smoke `144825846778`; all use `[self-hosted, macOS, ARM64, onevue-mac]`. Workflow concurrency group is same-ref serialized and `cancel-in-progress: false`; runner availability and queue contention remain unconfirmed.
- Opened Backend issue [#1286](https://github.com/jake1012wj/onevue-webflux/issues/1286) to inspect runner inventory, same-ref queue and capacity. Do not cancel active runs or change concurrency policy without confirming resource ownership and runner state.
- Added status comments to Frontend PR #361 and Backend PR #1282. Both remain Draft. Local acceptance (frontend TypeScript/ESLint/Vite/Playwright and backend Maven/PostgreSQL role-menu checks) remains NOT_RUN.


## E.7 exact-head follow-up（2026-12-04，二次复核）

- Frontend PR #361 的 acceptance 文档发现历史版本号笔误：原写 V251，实际后端菜单迁移文件为 `V269__ai_configuration_navigation_modules.sql`（Backend PR #1282）。已在 Frontend 分支修正，并补充 CI #2604 的可观测性证据。
- 修正文档提交：`2e9d67a278474e1b05c1bb22bbec0612de3aa076`；该提交是 docs-only，不改变前端实现代码。提交后尚未观察到新的 workflow run，不能将其视为新一轮验收。
- CI #2604（run `47268110335`）复查：Build Job `144823696981` = failure，`steps=null`、`logs_url=null`；artifact 列表为空；两个依赖 build 的认证 E2E jobs 均 skipped。Workflow 明确 build job 为 GitHub-hosted `ubuntu-latest`，故不能归因于 `onevue-mac` runner；没有证据证明 npm install、tsc、eslint、vite 或 Playwright 已运行。
- Frontend #361 最新分支 head 已更新为上述 docs-only commit；TypeScript/ESLint/Vite/Playwright 本地验收仍 NOT_RUN，PR 保持 Draft。
- Backend #1282 CI #7990（run `47267009343`）复查后仍有三个 queued jobs：Unit `144825847035`、PostgreSQL `144825847157`、Alert smoke `144825846778`，均 `steps=null`。Backend workflow 三个 job 使用 `[self-hosted, macOS, ARM64, onevue-mac]`，并配置同 ref concurrency group + `cancel-in-progress: false`；当前不能区分是同 ref 队列还是 runner 容量问题。
- 不重复盲目 rerun，不取消未知资源所有权的任务；继续通过 #363 / #1286 诊断。前后端均不合并，旧 SHA 的历史 PASS 不替代最新 SHA 验收。


- Follow-up docs-only head `2e9d67a278474e1b05c1bb22bbec0612de3aa076` triggered Frontend CI #2607 (run `47269872861`): Build Job `144829576718` again concluded failure with `steps=null`, `logs_url=null`, and no artifacts; authenticated AI Studio/video and AI Dev isolation E2E jobs were skipped. This reproduces the same pre-step observability failure even for the docs-only correction; it provides no evidence of source/build/test command execution. Do not keep editing the frontend acceptance document solely to record each recurrence, as every docs commit retriggers the same workflow; keep the detailed recurring incident history here and in issue #363.


## E.8 ComfyUI runtime configuration architecture review（2026-12-04）

- 复核 Backend issue #1284 与当前 `onevue-ai-studio` 源码：`ComfyUiProviderController` 只有 status / node metadata GET；`ComfyUiProperties`、`ComfyUiInstancePoolProperties` 均为部署配置；Pool 已限制最多 32 个实例并校验实例 ID、HTTP(S) URL 结构、并发、VRAM 和资源组预算。
- `ComfyUiProviderInstanceRegistry` 是启动时构建的 immutable registry，client、enabled、priority、resource-group policy 都来自部署属性快照。因此只增加数据库 CRUD 不会改变实际调度；需要 candidate client 构建、验证、DB 激活指针提交后原子发布运行时快照。
- 已在 Backend issue #1284 留下实现边界/API 契约评审：部署端点 profile/egress allowlist、Vault secret 不回传、全局权限、乐观并发、版本状态机、原子激活、last-known-good rollback、执行 affinity 保留/旧快照 drain。
- 该动作属于设计评审，不是功能实现；未创建运行时 API、数据库迁移或前端写控件。Frontend ComfyUI 页继续只读，直到后端完整实现并完成本地验收与浏览器 E2E。
- Frontend #361/#2607 最新复核仍为 build job failure、steps/logs/artifacts 不可用，认证 E2E skipped；Backend #1282/#7990 三个 self-hosted jobs 仍 queued。没有新增 PASS 证据。


## E.9 Backend AI configuration exact-code CI acceptance recovered（2026-12-04）

- 复查 Backend branch 所有 workflow runs 后发现，#7990 并非唯一有效证据：#7987（run `47266580035`）已对 PR #1282 的 head `f0a459c0c941b44f2b3cbaed3160890f2c66a3e5` 完整执行并三个 Job 全部 PASS。
- Unit Job `144819530899`：Maven `./mvnw -B -ntp test`，BUILD SUCCESS；合计 1,945 tests、0 failures、0 errors、5 skipped。
- PostgreSQL Job `144819531304`：BUILD SUCCESS；合计 400 tests、0 failures、0 errors、0 skipped；V269 `FlywayMigrationIT` 明确报告 `tests=1 failures=0 errors=0 skipped=0`，包含 V269 菜单、角色授权/最小权限断言。
- Alert smoke Job `144819531310`：18/18 PASS。
- Runner 证据：三个 job 日志可读取；Runner name `onevue-mac-webflux-2`，machine `Daveys-Mac-mini`。这证明 self-hosted runner 在 #7987 执行时可用；不代表当前时刻 runner 仍在线。
- Run #7987 artifacts：`unit-test-diagnostics`、`postgres-integration-diagnostics`、`alert-adapter-diagnostics`，均已上传且未过期（检查时）。
- 对比已测 head `f0a459c0...` 与 PR 当前 head `48be97c3...`：GitHub compare 显示 ahead_by=2，但变更文件仅 `doc/acceptance/AI_CONFIGURATION_MENU_V269_20261204.md`，新增 14 行、无代码/测试文件变化。因此当前 PR 代码和测试与 #7987 通过时一致；#7990 是随后 docs-only head 的队列运行，不需要把它当作代码测试未通过。
- #7990（run `47267009343`）仍 queued，三个 jobs 尚未分配步骤；保留为文档头 workflow/队列诊断，不取消未知任务，也不重复 rerun。Issue #1286 增补此结论。
- 重要边界：这是 GitHub self-hosted CI 证据，不等于用户要求的本地验收。当前对话执行环境没有项目本地 checkout；用户本地 Maven/Flyway/角色菜单验收仍 NOT_RUN。PR #1282 继续 Draft，直到用户本地验收完成。


## F.2 Frontend #357 requirement-analysis timeout repair follow-up（2026-12-04）

- 已确认旧 Frontend #331 已关闭并由 #354 → #357 主线重建替代；不要重新启用旧 #331 分支。当前有效 PR 为 #357，head `79b232ad34ada947b4eb19a4e97d74f85a62444b`，Draft/open/mergeable。
- #357 代码在 `src/api/aiDevWorkbench.ts` 为需求分析与计划生成两个模型 POST 设置独立 Axios timeout 180s，普通 API 仍保持全局 15s；Playwright 模型阶段等待 185s，并记录 request/requestfailed、elapsed/status/requestId。
- exact code commits：`d57a34afab2d1337b5c68ca280ab8031e7bc6a0d`、`c4b770c30ce6ac818848aee6eba0c42771ba3818`、`4f66b6506d8fcc58eb60bb0415290539113b30ba`；最新 docs head `79b232ad...`。
- 对应 CI #2560/#2561/#2562/#2563（runs `47256564374`, `47256595803`, `47256626543`, `47256671650`）全部在 3 秒左右结束 failure；每次 Build Job 均 `steps=null`、`logs_url=null`，两个认证 E2E jobs skipped。无法证明 npm ci、tsc、eslint、vite 或 Playwright 已启动；这是共享 Frontend GitHub-hosted job pre-step 可观测性阻塞，不是 #357 的代码诊断，也不能标 PASS。
- 该代码修复目前没有任何有效的 TypeScript/ESLint/Vite/Playwright 结果；本地验收 NOT_RUN。下一步先恢复 Frontend CI build job 初始化/日志可读性，随后对最新代码 head 执行 parser/typecheck/lint/build、Playwright --list、容器内 Provider HTTP 探测及真实模型 E2E。
- 重要 E2E 时间预算：完整 spec 有两次需求分析和一次计划生成，单个 Axios 模型请求上限 180s，完整测试 720s。必须实测模型端到端延迟和后端 ProviderTimeoutPolicy；不得仅通过无限放大 Playwright timeout 掩盖服务端超时、Provider 503 或容器网络故障。


## E.10 Backend #1282 exact-head CI #7990 continued execution（2026-12-04）

- 更正本目录 E.9 对 #7990 的旧状态描述：run `47267009343` 后续已开始执行，不再是“三个 jobs 均 queued”。
- 精确 PR head：`48be97c3d7a72813d4c3326d66c9faa4e648b86c`。该 head 相对已完整通过代码/测试 CI 的 `f0a459c0c941b44f2b3cbaed3160890f2c66a3e5` 只增加验收文档 14 行，无源码/测试变更（见 E.9 的 compare 记录）。
- Unit Job `144825847035`：completed SUCCESS；Maven unit tests、OneVue model Agent tests、WAL retention regression、summary 与 diagnostics steps 均成功，artifact `unit-test-diagnostics`（`15810862324`）可用。
- Alert adapter security smoke Job `144825846778`：completed SUCCESS；smoke、result publish 与 diagnostics steps 均成功。
- PostgreSQL Job `144825847157`：截至本次检查仍 IN_PROGRESS。已成功完成数据库空库检查、schema 初始化、全部迁移（含 V269）、Flyway empty/upgrade IT、Ollama lifecycle、Auth/MFA concurrency、tenant role isolation、PostgreSQL routing、Redis session multi-instance/limiter、AI Studio workflow persistence、AI Studio model resource estimate review、AI Studio convergence/probe fencing、AI Dev snapshot lease/parent admission、AI Dev acceptance receipt、AI Redis shared-state 等步骤。
- 当前运行中的最后一个业务测试步骤为 `File object staging and cleanup IT`；后续仍需 Stop CI dependencies、publish per-suite summaries、preserve diagnostics 和 job cleanup。
- 本次可将 Unit 与 Alert smoke 记录为 CI PASS；PostgreSQL 已完成的单独步骤为 SUCCESS，但整个 PostgreSQL job 仍 NOT_COMPLETE，不能将集成套件整体标记 PASS。
- 用户要求的本地 Maven/Flyway/角色菜单验收仍 NOT_RUN；PR #1282 保持 Draft，不合并。等待 PostgreSQL job 最终结论和测试汇总，再更新验收状态。


## E.11 Backend #1282 exact-head CI #7990 completed — all jobs PASS（2026-12-04）

- 精确 PR head：`48be97c3d7a72813d4c3326d66c9faa4e648b86c`；workflow run #7990：`47267009343`，三个 jobs 均已 completed / success。
- Unit tests Job `144825847035`：日志汇总 `TOTAL: tests=1945 failures=0 errors=0 skipped=5`；OneVue model Agent tests、WAL retention regression、summary/diagnostics 均成功。
- PostgreSQL integration Job `144825847157`：日志汇总 `TOTAL: tests=400 failures=0 errors=0 skipped=0`；FlywayMigrationIT 1/1 PASS。覆盖 V269 migration/empty-upgrade、认证/MFA、租户角色隔离、PostgreSQL routing、Redis session/limiter、AI Studio workflow/resource estimate/convergence/probe fencing、AI Dev snapshot lease/parent admission/acceptance receipt、AI Redis shared-state、file object staging/cleanup。
- Alert adapter security smoke Job `144825846778`：日志明确 `18/18 项通过`。
- 三个诊断 artifacts 均已成功上传且未过期：`unit-test-diagnostics` ID `15810862324`；`postgres-integration-diagnostics` ID `15811401919`；`alert-adapter-diagnostics` ID `15810744859`。
- 因而 Backend PR #1282 当前精确提交的 GitHub CI 可标记 **PASS**，取代 E.10 中“PostgreSQL 仍运行”的中间状态。E.9 记录的旧 #7987 通过证据仍保留作历史对照。
- 验收边界：这仅证明 GitHub self-hosted CI；用户本地验收（实际环境 SQL 验证、菜单角色可见性/权限 HTTP 验证）仍 NOT_RUN。PR #1282 保持 Draft，不合并，等待用户本地验收。


## E.12 Exact-head Backend completion + Frontend status + ComfyUI source review（2026-12-04）

- Backend #1282 exact head `48be97c3d7a72813d4c3326d66c9faa4e648b86c`, run #7990 (`47267009343`) is now fully completed: Unit 1,945 tests / 0 failures / 0 errors / 5 skipped; PostgreSQL 400 / 0 / 0 / 0; FlywayMigrationIT 1/1; Alert smoke 18/18. All three jobs SUCCESS and diagnostics artifacts uploaded. Full evidence is in E.11; PR description and comment updated. CI PASS, local acceptance NOT_RUN, Draft retained.
- Frontend #361 current PR metadata head `2e9d67a278474e1b05c1bb22bbec0612de3aa076`, run #2607 (`47269872861`): build job `144829576718` FAILURE with `steps=null`, `logs_url=null`; authenticated AI Studio/video and AI Dev E2E jobs skipped. No source/build command execution is evidenced. PR body and issue #363 updated; do not generate docs-only commits or blind retries.
- Frontend #357 current PR metadata head `79b232ad34ada947b4eb19a4e97d74f85a62444b`, run #2563 (`47256671650`): build job `144785559247` failed with empty steps/BlobNotFound/no artifacts; authenticated E2E skipped. The 180s frontend model request timeout is only a client-side correction; backend effective provider timeout and real model E2E remain NOT_RUN. PR body now explicitly marks current head and acceptance boundaries.
- ComfyUI source review against main confirmed controller has only GET status/node discovery; `ComfyUiProviderInstanceRegistry` is constructor-built immutable snapshot; `ComfyUiInstancePoolProperties` validates shape/capacity but not DNS/IP egress policy; legacy deployment properties remain fallback. Issue #1284 received a source-anchored rollout plan: versioned aggregate/audit, endpoint egress policy before probes, candidate validation, atomic snapshot activation, affinity drain, rollback and restart reconciliation. No runtime write endpoint was implemented; UI stays read-only.


## E.13 AI Dev timeout source audit — Provider timeout and task snapshot semantics（2026-12-04）

- Main source trace: `StageAwareAiRuntime.inferenceForTask` resolves stage route from task snapshot and passes `stageCode`, `temperature`, `contextBudgetTokens`, `stageRouteVersion`; stage `maxOutputTokens` is copied into `InferenceRequest`.
- `PlatformAiRuntime.inference` independently resolves the Provider record live by `route.modelType()`, validates Provider budget, resolves the secret and applies `ProviderTimeoutPolicy`.
- Shared policy: default 90,000ms; allowed range 1,000–600,000ms. Completion uses `Mono.timeout` (total response deadline); stream uses `Flux.timeout` (inter-signal idle deadline, reset by emitted chunks).
- Consequently browser Axios 180s and Playwright 185s do not extend the backend 90s completion deadline. Provider `runtimeOptions.timeoutMs` is the effective server-side value. Do not globally increase the default; configure the selected provider explicitly only when measured latency warrants it. Stage `maxOutputTokens` should independently bound REQUIREMENT_ANALYSIS (candidate <=512) and complete schema-valid JSON must be verified.
- Source-level contract gap: stage route is snapshot-bound, but provider configuration version, runtimeOptions, adapter/model/endpoint and credential version are resolved live at inference time. Existing tasks may therefore observe provider changes after creation. This conflicts with strict immutable task runtime configuration semantics.
- Follow-up posted to Backend issue #975: capture redacted provider version/runtime policy into task snapshot; resolve exact provider version or fail closed; record effective timeout/provider version/token/latency/first-token/failure evidence; add mock rotation/timeout/cancel tests and separate real LM Studio E2E.
- This is a source audit and issue refinement only. No source behavior changed; local Maven, PostgreSQL, authenticated API, browser E2E and real model inference remain NOT_RUN.


## E.14 AI Dev Provider 180s timeout regression test PR #1287（2026-12-04）

- Created Draft PR #1287: https://github.com/jake1012wj/onevue-webflux/pull/1287
- Branch `test/ai-dev-provider-timeout-180s-20261204`; exact current head `852ba6295b118ed08bfea0993845171506b13c7d`.
- One test-only change to `onevue-ai-dev/src/test/java/com/onevue/ai/dev/runtime/PlatformAiRuntimeTest.java`: virtual-time test exercises the real AI Dev `PlatformAiRuntime.inference()` chain using LM Studio `runtimeOptions.timeoutMs=180000`; asserts it is still pending beyond the old 90s default boundary and returns sanitized 504 at the configured 180s deadline.
- No global timeout default change; no production code change. Test fixture JSON was reviewed and corrected in the second commit.
- Exact-head Backend CI run `47273137372` is pending at last check. Focused Maven, full AI Dev tests, PostgreSQL and real LM Studio E2E remain NOT_RUN. PR Draft.
- This regression test does not solve the separate task snapshot gap: provider config version/runtimeOptions are still resolved live rather than pinned in the task snapshot. That gap is tracked in Issue #975.


## E.15 Backend #1282 mainline drift after CI PASS（2026-12-04）

- PR #1282 exact head `48be97c3d7a72813d4c3326d66c9faa4e648b86c` still has exact-head CI #7990 PASS (1,945 unit / 0 fail / 0 error / 5 skipped; 400 PostgreSQL / 0 fail / 0 error / 0 skipped; alert 18/18).
- Current main advanced to `45773444f3047ac9a69c2800ce5b839abf7f10df`. Compare main...PR head is now diverged: 14 ahead / 2 behind. GitHub currently says mergeable=true, but the two newer main commits are not covered by #7990.
- PR comment records the drift; keep Draft. Before merge, replay/rebase on current main and rerun exact-head backend CI. User-local V269 SQL/menu/role authorization acceptance remains NOT_RUN.
- No merge or local acceptance is claimed.


## E.16 AI Dev completion + stream timeout regression coverage expanded（2026-12-04）

- Draft PR #1287: https://github.com/jake1012wj/onevue-webflux/pull/1287
- Branch `test/ai-dev-provider-timeout-180s-20261204`; latest exact HEAD `be0010189ed608aeb677f3b54badb178847e5b4b`; one test file changed, `PlatformAiRuntimeTest.java`.
- Added two virtual-time tests on the actual `PlatformAiRuntime` path:
  1. Completion Mono: Provider `runtimeOptions.timeoutMs=180000`; must remain alive past old 90s default and fail with sanitized 504 at configured 180s deadline.
  2. Streaming Flux: Provider `runtimeOptions.timeoutMs=5000`; no emitted chunks must fail with sanitized 504 `Model provider stream timed out` at configured idle interval.
- No production code or global timeout default changed. Fixture JSON was rechecked in final patch: 180000ms completion and 5000ms stream are independently configured.
- Exact-head Backend CI #7998 / run `47273642412` is pending and currently has zero materialized jobs; do not infer tests started. Focused Maven, full AI Dev suite, PostgreSQL, local acceptance and real LM Studio inference remain NOT_RUN.
- Provider configuration version/runtimeOptions still are not pinned into task snapshots; issue #975 tracks that separate production change.
- PR remains Draft. No merge.


## E.17 AI Dev task snapshot pins shared Provider version（2026-12-04）

- Draft Backend PR #1288: https://github.com/jake1012wj/onevue-webflux/pull/1288
- Branch `fix/ai-dev-provider-version-snapshot-20261204`; latest exact HEAD `760681f355942be4c75ae3f3daf0d9e4b04047a7`; base main `45773444f3047ac9a69c2800ce5b839abf7f10df`, 20 ahead / 0 behind.
- New task snapshot schema is v4. Every captured stage route contains a `providerVersion` marker sourced from tenant-scoped shared `ai_model_provider_config`. A JSON null means no Provider existed at task creation; the secret reference is never copied into task snapshot JSON.
- `StageModelRouteService.resolveForTask` reads the frozen provider version; `StageAwareAiRuntime` propagates it; `PlatformAiRuntime` requires an exact current Provider version for both completion and streaming inference. Missing or drifted versions fail closed with HTTP 409, preventing old tasks from silently switching to newly edited endpoint/model/runtimeOptions/credential metadata.
- Added unit coverage for exact-version resolution, drift rejection, missing binding, metadata propagation, and v4 snapshot validation. Extended PostgreSQL IT to capture Provider v7, update registry to v8, confirm the task snapshot remains v7, and reject runtime resolution.
- Important limitation: shared Provider storage is latest-row mutable, not historical revision storage. This implementation safely blocks on drift; it does not replay old endpoint configurations. Historical execution requires immutable Provider revision storage and credential-version retention.
- Exact-head Backend CI #8003 / run `47275132904` is pending. Focused Maven/JUnit, full AI Dev tests, PostgreSQL/Flyway, authenticated API and real LM Studio acceptance remain NOT_RUN. Keep PR Draft; no merge.

- Follow-up at final review: added a separate PlatformAiRuntime streaming-path regression test to ensure a drifted Provider version is rejected before upstream stream creation. Final PR HEAD is now `a4150793e203a3a12500ab3f69dab4e78c1511da`; latest exact-head CI has not materialized yet. Prior CI run #8003 does not cover this last test.


## E.18 AI Dev Provider snapshot pins immutable row identity + version（2026-12-04）

- Draft Backend PR #1288: https://github.com/jake1012wj/onevue-webflux/pull/1288
- Branch `fix/ai-dev-provider-version-snapshot-20261204`; latest exact HEAD `e1e122a6a9fffbb44ae9022ff3de335c8211ae32`; base main `45773444f3047ac9a69c2800ce5b839abf7f10df`, 45 ahead / 0 behind.
- Closed the version-only identity hole: a Provider could be deleted and recreated with the same providerKey and same version number. V4 task stage-route snapshots now capture both `providerId` and `providerVersion`; both null means no Provider existed at task creation.
- Shared `TenantProviderRegistry` now returns the persisted Provider row ID. `StageModelRouteService` resolves the frozen ID/version pair, `StageAwareAiRuntime` propagates both, and `PlatformAiRuntime` requires an exact match for both completion and streaming inference. Update, delete, and same-key/same-version recreation all fail closed with HTTP 409.
- Snapshot validator requires both V4 fields and enforces paired-null semantics, positive Provider ID, and nonnegative Provider version. Secret refs/secret material remain excluded.
- Added/updated unit tests for exact identity+version, ID mismatch, version drift, missing binding, stream fail-closed and metadata propagation. PostgreSQL IT now exercises Provider v7 -> update v8 -> delete/recreate at v7 with a new row ID, and proves the original task binding cannot resolve the replacement.
- Repaired two failures observed in previous exact-head CI #8004 / run `47275301219`: `SessionTaskParentAdmissionPostgresIT` expected snapshot schema v3 after the implementation had bumped it to v4; assertion now expects v4. Unit test compilation referenced deleted `ChatProviderHttpClientFactory` and `ChatProviderModelCatalog`; removed that obsolete test file, while current shared-provider selection remains covered by `ChatProviderSelectionValidatorTest`.
- Prior CI #8004 result: alert security smoke PASS; unit tests FAIL at chat test compilation; PostgreSQL migration and preceding suites PASS, AI Dev parent admission suite FAIL on expected 3 vs actual 4 snapshot version. These results apply to old HEAD `a4150793e203a3a12500ab3f69dab4e78c1511da`, not current HEAD.
- Latest exact-head CI #8017 / run `47276939341` is pending. Focused Maven/JUnit, full AI Dev suite, PostgreSQL/Flyway, authenticated API and real LM Studio acceptance remain NOT_RUN. Keep PR Draft; no merge.
- Limitation remains: Provider storage is still latest-row mutable, not historical revision storage. This is safe identity/version pinning with fail-closed behavior, not historical replay. Full replay requires immutable Provider revision storage and secret-version retention.

- Final follow-up: runtime route validation also rejects Provider ID/version null-pair mismatch and non-positive IDs; tests cover both invalid pair shapes. Latest exact PR #1288 HEAD is now `a2e23d94cfd41f5d4386fb851d625d0fa3153c6b`; prior CI #8017 does not cover this last validation update, and a new exact-head CI run has not materialized yet.

## F. 全局测试运行时限短于单用例预算

### F1. Playwright globalTimeout 提前终止长模型流程

- 现象：单个 AI Dev 需求分析用例配置 `test.setTimeout(480_000)`，但整个 Playwright 运行在 300 秒附近提前结束。
- 根因：Frontend `playwright.config.ts` 的 `globalTimeout: 300_000` 小于 #331 用例的 480 秒时限。单用例 timeout 不能覆盖或延长 runner 的全局 timeout。
- 固定修复：全局时限必须大于长流程用例预算，并留出启动、收尾和报告生成余量；Frontend #331 专项将 globalTimeout 调整为 600 秒，普通 test timeout 保持 120 秒，模型 response timeout 保持 180 秒。
- 证据：Frontend main 的 `playwright.config.ts` 与 #331 E2E spec；修复提交 `4caecaba0e15aaf13df15fdfd9a0baf4e2de4fa6`。
- 状态：配置修复已提交到 Frontend PR #352；TypeScript、Playwright --list、完整 E2E 均 NOT_RUN，尚未验收通过。
- 注意：该配置冲突与 C1-C4 Provider/任务快照环境问题是不同根因。若接口返回 409/503/500，应按 C1-C4 修复，不得通过继续放大 timeout 掩盖。


## 2026-12-10：Admin main Run #2982 认证 E2E 失败的分类记录

精确提交：Admin main `b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`。
Run #2982：`48383335470`。

### AI Dev Job（`148618779991`）
- MCP Tool Grant 三个用例无法找到“授权管理”入口：先查认证权限集合、MCP Server/Manifest 数据与列表渲染，不先调整 locator。
- Task plan/pause/cancel、Proposal race 多个 fixture title 不可见；先检查 route handler 命中、项目/会话/任务响应及 UI 上下文状态。
- TEST_DESIGN 找不到 project option；检查任务卡片项目选择器数据源。
- API flow 等待 workspace-binding GET 未观察到；检查创建项目后刷新/绑定查询触发链。
- 分页断言得到 0 行；检查 mock rows 是否进入正确 Table 和分页状态。
- 需求分析用例等待模型阶段响应 365 秒，明确 `dispatched=[]`、`requestFailed=[]`；浏览器没有发出/观察到预期请求。此类问题应先查 UI 触发、权限和请求分发，不得误判 provider 网络慢。
- Proposal race fixture title 不可见，具体见 Admin #435。

### AI Chat / AI Studio Job（`148618780109`）
- 首个失败步骤为 AI Chat per-conversation model picker：下拉选项缺少 `Local Ollama · qwen3.5:latest`。
- 当前 UI 选项生成链路：`fetchAiChatProviders` → `fetchAiChatProviderModels(providerKey)` → `displayName · modelId`。
- 需核对 providers/catalog 两个 mock 路由是否命中、option state 是否为空、picker 是否仍处于 loading/disabled。
- 后续视频和 Studio 步骤因前置步骤失败被跳过，不能判定结果。
- 独立的“失败片段重试且执行仍 RUNNING”步骤实际 SUCCESS；不得重复归入失败项。

### 不可重复验收规则
- 同一 SHA 的基础 typecheck/build、Admin page standard unit tests、changed-page standard 已 SUCCESS；没有受影响时不重复执行。
- 已通过的视频片段重试 E2E 保留精确 SHA/Run 证据，除非其依赖代码改变，不重复执行。
- 每个 mock 驱动 E2E 应记录关键 endpoint hit count、返回数据和 UI 结果；模型 E2E 先确认浏览器 request dispatch，再检查 provider。
- 修复必须产生新 exact-head commit 并运行受影响用例；当前没有本地 Runner exact-head PASS 证据，全部保持 NOT_VERIFIED。
- 追踪 Issue：https://github.com/jake1012wj/onevue-admin/issues/435。


## 2026-12-10：Admin main Run #2982 深入日志复核（失败根因分层与历史纠偏）

精确 source：`jake1012wj/onevue-admin@b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`；Push Run #2982 / ID `48383335470`。

### AI Dev navigation/config/MCP 批次（Job `148618779991`）
- 运行 26 个用例，日志失败清单列出 17 个失败用例。
- MCP grant 3 个用例均在 `getByRole('button', { name: '授权管理' })` 等待 120 秒失败；尚未证明是 locator 文案错误，需核对配置页是否实际加载、授权数据和权限状态。
- Task plan/pause/cancel 多个用例在初始 `task.title` 可见性断言失败；TEST_DESIGN 在项目下拉列表找不到 fixture 项目；分页断言表格行为 0 行；这些不是各自的并发/分页业务断言已经失败，而是上游 fixture/数据装载未建立。
- API flow 在创建项目后等待 GET `/api/ai-dev/v1/projects/{id}/workspace-binding`，120 秒未观察到响应；需核对请求是否触发及 endpoint/路由。
- 直接 AI Dev 路由 403 用例没有出现 `.ant-result-403`；需先核实路由守卫/权限返回的实际页面状态。

### AI Dev requirement analysis 批次（同 Job）
- 只有 1 个真实模型流程用例，等待 365 秒后失败。
- 失败诊断明确 `dispatched=[] (request was not observed)`、`requestFailed=[] (no browser transport failure event observed)`。
- 这不是“模型推理慢”的证据。预期 `/ai-dev/v1/tasks/{id}/requirements/analyze` 请求没有被浏览器观察到；优先检查按钮/权限/任务上下文/前端事件分发，再检查 provider 网络。

### AI Dev proposal/request race 批次（同 Job）
- 16 个用例中日志列出 15 个失败、1 个跳过。
- **重要纠偏：15 个失败全部在进入被测 race 行为前，首先等待 fixture task/proposal title 可见时失败**（如 `Proposal detail race fixture`、`Old project planning task`、`Parallel pause task one`），不是 15 个独立的 stale-response/race 实现缺陷。
- 因此该批次只能判定 fixture/data-loading prerequisite FAILURE；race 行为本身未被有效执行，不能将其作为 15 项产品并发逻辑回归结论。
- 需先证明 `page.route` handler 命中并返回数据、projects/sessions/tasks 请求真实发生、组件在 `aiDevPlans` section 发起加载，再重跑受影响用例。

### AI Studio / AI Chat（Job `148618780109`）
- 模型选择器可见，但测试点击 `Local Ollama · qwen3.5:latest` 选项时 120 秒超时。
- 测试源码已 mock `/ai/v1/models`、`/ai/v1/chat/providers` 和 `/ai/v1/chat/providers/*/models`，但该次日志没有记录 route handler hit/request/response，因此目前不能断言哪条 mock 没命中。
- 前端代码对 catalog 请求失败会 fallback 到 provider.defaultModel；若 catalog 不成功，默认 llama 模型可能仍可显示，但 qwen3.5 不会出现。这是待验证的分支解释，不是已证实的网络根因。
- 后续视频 failed-segment retry 1 passed（2.6s）；其它视频/Studio用例被前置 picker 失败跳过。

### Evidence upload：与 PR #436 trace 清理问题分开
- Run #2982 AI Dev 的 trace/error-context 确实已生成，上传步骤发现 30 个文件，但 `actions/upload-artifact` 返回 `Artifact storage quota has been hit`。
- 因此 Run #2982 的证据缺失是 Actions storage quota，不是 trace 没生成。
- PR #436 / Run #2986 另有多个 Playwright invocation 共用默认 `test-results` 导致后续 invocation 清理前序 trace 的问题。两者必须分开记录，不能把 quota 和 outputDir 清理混成一个根因。

### 修复和重验顺序
1. 为 mock 驱动 E2E 增加 route-hit/request/response 计数与缺失 fixture 的诊断；先验证 projects/sessions/tasks fixtures 被真实请求并展示。
2. MCP 配置页检查授权管理入口、用户权限与页面加载，不先改 locator。
3. 对 requirement analysis 先验证按钮是否触发 POST，再验证 Provider 网络；不得通过延长 timeout 掩盖 `dispatched=[]`。
4. 对 AI Chat 增加 providers/catalog 两个请求与 route hit 诊断，确认 qwen option state 后再修。
5. 修复后仅重跑受影响 spec，记录精确 SHA、测试数量、失败与 trace 路径；已通过基础 build/unit 不重复跑。


## 2026-12-10：Admin PR #436 / Run #2986 完整 E2E 终态（精确 SHA 3b4cee78）

来源：`jake1012wj/onevue-admin` PR #436 head `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`，Run #2986 / ID `48469179527`。Run 已 `completed / failure`，两个 E2E Job 全部终态；Artifacts API 为空。

### AI Dev Job `148904829523`
1. **导航/配置/MCP 批次**：26 tests，`17 failed / 7 passed / 2 skipped`，耗时 18.2m。
   - MCP Tool Grant 3/3 测试都卡在 `getByRole('button', { name: '授权管理' }).click()`，120 秒超时；页面配置入口标题已被 `openConfiguration` 断言通过，但目标工具行的授权按钮未出现。测试源码在工具清单页先 mock MCP servers 和 tools，再从每个 manifest row 渲染 `McpToolGrantPanel`；按钮由组件渲染。当前证据是“目标按钮不存在/不可见”，还不能断言具体是 server/tools mock 未命中、工具行为空、或权限条件未满足。需加请求与 mock route hit、mcpServers/mcpTools 行数、权限值诊断。
   - Task plan/pause/cancel 相关多项失败在 `Planning transition race task` 初始可见性；TEST_DESIGN 用例等待控件 click 120 秒；API flow 等待 workspace-binding GET 120 秒无响应；workspace binding 用例找不到 `trusted-workspace-01`；无权限用例未找到 `.ant-result-403`；Remote Git metadata fixture 不可见；分页表格预期行数为 0。不能把这些分别计作底层业务 race、API 版本或分页逻辑缺陷，先验证每个 fixture/request。
   - 该批次 7 个通过项保留为通过，不重复运行；17 failed 是当前 SHA 的真实 E2E 失败数，不可与 main Run #2982 结果混算。
2. **需求分析批次**：1 test，`1 failed`，6.1m。点击需求分析后等待模型阶段响应 365004ms；失败诊断 `dispatched=[] (request was not observed)` 且 `requestFailed=[]`。证据证明浏览器未观察到预期 POST，不证明容器到 Provider 网络已发起请求；优先检查按钮 click、task row/权限、前端 handler 是否执行和 request listener 安装时机，再查容器/provider HTTP。
3. **Proposal/request race 批次**：16 tests，`15 failed / 1 skipped`。15 个失败全部在 `task.title` fixture 可见性断言（例如 `Proposal detail race fixture`、`Old project planning task`、`Parallel pause task one`）处退出，没有执行 stale response / mutation race 核心断言。只能判定 fixture 初始化未通过，不能判定 15 个产品 race bug。
4. **证据保存**：每个失败 trace/error-context 已在 Playwright 日志中生成，上传步骤明确检测到 30 个文件，但 GitHub Actions 返回 `Artifact storage quota has been hit`。因此本次失败证据并非未生成，而是上传被配额拒绝；Artifacts API 最终为空。需要降低报告/视频/trace保留体积、短期 retention 或单独上传失败 trace；不得无授权删除已有 artifact。

### AI Studio/video Job `148904829580`
- Picker `1 failed`：`e2e/ai-chat-per-conversation-model-picker.spec.ts:114` 等待 `providerModelsResponse` 120000ms timeout；未执行后续 Studio/video 主流程。
- 独立 failed-segment retry：`1 passed (2.2s)`；last-frame continuation、Studio、Configuration、historical restore、T2I/I2I、image editor、Wan、segment refresh 等均 skipped。
- evidence upload step 运行但没有文件；与 AI Dev 30 个文件因 quota 上传失败是不同表现。

### Run 最终判定
- 三个基础 Job（Admin page standard unit tests、Changed admin page standard、Typecheck and build）SUCCESS。
- AI Dev Job FAILURE；AI Studio/video Job FAILURE；Run #2986 overall `completed / failure`。
- 不得将 7 个 AI Dev pass 或 1 个 video retry pass 扩大解释为 E2E Job/Run 通过。
- PR #436 已由用户关闭，不 reopen、不合并、不部署、不创建替代 PR 绕过。上述分析只归档，不修改关闭分支。


### 补充：MCP 授权按钮缺失的源码判定边界（PR #436 head）
- `McpToolGrantPanel` 的“授权管理”按钮在组件中始终渲染，只有 `disabled={!canRead}`；因此仅仅缺少 grant-read 权限不会让 `getByRole('button', { name: '授权管理' })` 找不到按钮。
- `AiConfigurationPage` 的工具表格只有在 `mcpTools` 有 manifest 行且能通过 `serverId` 找到 `mcpServers` 对应 server 时才渲染 `McpToolGrantPanel`；否则显示“Server 不可用”或空表。
- 因而 3 个 MCP E2E 找不到按钮的源码优先排查方向应收敛为：工具 manifest 行未加载/未渲染、server 列表与 manifest `serverId` 关联失败、工具清单请求/mock 未命中、或测试实际页面不是预期 section。权限不足可能导致按钮 disabled，但不能单独解释 locator 不存在。
- 这是基于当前 PR head 组件渲染结构的源码推断，不是浏览器 route-hit 证据；仍需在测试中记录 MCP servers/tools 请求、mock handler hit、响应数据行数、`mcpTools` 行数和 `mcpServers.find(serverId)` 结果后才能定根因。

### 补充：AI Chat Provider catalog 的 URL 合约核对（PR #436 head）
- 前端 API 使用 `/ai/v1/chat/providers/${encodeURIComponent(providerKey)}/models`；测试注册 `**/ai/v1/chat/providers/*/models`，并等待 URL 包含 `/ai/v1/chat/providers/chat-local/models`。`chat-local` 不含需编码字符，静态路径看不出明确的 endpoint 拼写不一致。
- 测试同时等待 Provider list 与 catalog response，但最终失败只明确指出 catalog waiter 120 秒超时；日志没有单独证明 Provider list waiter 是否先成功，也没有 route-hit 计数。
- 因此不能宣称 glob 一定匹配失败，也不能宣称模型目录请求根本未发送；应把两个 response waiter 拆开诊断，并记录 provider list body、每个 providerKey 的 catalog request、route hit、requestfailed、response status 和 catalog UI option count。
