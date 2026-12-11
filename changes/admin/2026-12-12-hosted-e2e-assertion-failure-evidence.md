# 2026-12-12 Admin Hosted E2E 断言级失败证据与并行推进记录

## 范围与证据来源

- 仓库：`jake1012wj/onevue-admin`
- Hosted workflow run：`48816391891`
- AI Studio/video job：`150128985926`，最终 `completed / cancelled`
- AI Dev isolation job：`150128985775`，本次刷新仍为 `queued`
- 证据：GitHub Actions job steps 与原始 job log；本记录不把日志线索等同于生产根因。
- 本地独立验收：`NOT_RUN`。本轮未执行本地 Runner、Playwright、TypeScript 或构建。

## 断言级失败

1. AI Chat per-conversation model picker：`e2e/ai-chat-per-conversation-model-picker.spec.ts:120` 等待 `Local Ollama · qwen3.5:latest` 选项，120 秒超时。结合 Admin #443 已关闭前的PR描述，当前最强线索是 AI Chat 页面没有发出 Provider registry 请求；#443 仅增加E2E断言、未修改生产代码，并于 2026-12-11 关闭（未合并）。因此优先追踪页面初始化/Provider catalog hook是否调用、功能开关/权限/路由是否阻断，再检查模型目录；不要把问题简化为选项渲染超时。
2. 视频末帧续接：`e2e/ai-studio-video-last-frame-continuation.spec.ts:181` 多种样例的预期计数保持 0，10 秒超时。需先确认计数器具体监听的请求/事件，再判断服务端路径。
3. AI 路由守卫：`e2e/ai-menu-route-guard.spec.ts:49` 的 `intercepted` 为 false；登录和菜单响应检查已通过。需检查路由拦截与监听挂载时序。
4. AI Studio menu HTTP health：`e2e/ai-studio-menu-http-health.spec.ts:56` 发现 HTTP 5xx；现有日志摘录未给出足够完整的 URL/状态码，不能猜测具体接口。
5. 统一模型中心 Modelfile：`e2e/ai-studio-menu-layout.spec.ts:213` 找不到 `qwen3.5:latest`。错误上下文显示 Ollama 与 ComfyUI 服务不可用、资源数量为 0；应先核对集成测试环境依赖健康。
6. 模型中心布局：同文件 `:289` 期待旧文案“ Ollama 模型下载”，实际页面呈现“统一模型中心”并报告运行时服务不可用。需要判断是过期断言还是页面缺少能力，不能简单延长超时。
7. 模型中心菜单去重：`e2e/ai-studio-model-center-menu-dedup.spec.ts:229` 的 `injectedDuplicateNodes` 为 false；登录与菜单响应通过，但预期注入的重复节点未出现。
8. 版本血缘：`e2e/ai-studio-version-lineage-inspector.spec.ts:83` 等待条件 10 秒未满足。
9. AI 顶层导航：`e2e/ai-top-navigation-root-compat.spec.ts:61` 前置条件失败，实际菜单没有测试要求的可剥离 `/ai` 根节点。

## 作业执行与证据归档

- Job 中多个 Playwright suite 确实执行并产生断言失败；图像编辑 round-trip 最终取消，后续 Wan scheduler、视频 live refresh recovery、视频运行中重试被跳过。
- `Preserve Playwright evidence` 步骤执行成功，但原始日志明确报 `Failed to CreateArtifact: Artifact storage quota has been hit`，因此 Run Artifacts API 为空。不得将“步骤成功”误读为 Artifact 已可下载。
- Runner 诊断显示任务在自托管 macOS Runner 执行；AI Dev job 仍 queued 属于另一条独立队列状态，不能与上述测试失败混为一谈。

## 同一 Run 的其他检查

以下 Hosted Jobs 均为 `completed / success`：
- Typecheck and build：`150093425231`，包含项目引用类型检查、全仓 lint、变更文件 ESLint、guard syntax/unit、BFF session expiry contract、页面标准与 Vite build。
- Changed admin page standard：`150093425673`。
- Admin page standard unit tests：`150093425863`。

这些结果仅代表对应 Hosted Job，不代表 AI Studio/AI Dev E2E 通过，也不代表 Local Runner 通过。

## 下一步分流

- AI Chat：Admin #443 已关闭且未合并，不能再等待其CI作为诊断结果。根据PR描述“AI Chat never requests its Provider registry endpoint”，优先追踪页面初始化到Provider registry API的调用链（组件挂载、权限/功能开关、catalog hook与API client），再检查模型目录；不要仅增加超时。
- 视频续接：检查测试监听器、端点请求与事件计数器的对应关系。
- 菜单路由、顶层导航、菜单去重：核对fixture构造和真实菜单API契约，区分产品回归与测试前置条件失效。
- 模型中心：先检查集成环境 Ollama/ComfyUI 健康与资产初始化，再决定页面实现或测试断言修复。
- HTTP 5xx、版本血缘、T2I/I2I：取得具体 URL、响应、请求链或 trace 后按失败项最小修复。
- 图像编辑、Wan、视频恢复/重试：对被取消/跳过的用例分别安排执行，不能用其他suite的PASS替代。
- Runner证据：配额恢复前采用不泄露认证状态/凭据的轻量日志摘要或受控外部归档方案；不因缩减Artifact而丢失断言信息。

## 验收纪律

Hosted 与 Local 两条泳道独立。Queued 不等于执行，步骤成功不等于整个 job 成功，部分suite成功不等于全套通过。所有未实际执行的新修复测试保持 `NOT_RUN`；不重跑同一 SHA 已成功的共享检查，除非差异路径或环境专属覆盖要求。


## 2026-12-12 后续推进：AI Chat Provider 生产诊断与请求断言双轨 PR

以 Admin main `67ef6902465fb991aa70fdfe77ea8ad1dd39a809` 为共同基线，新增两条独立 Draft PR：

1. **PR #444 — E2E 请求可观测性**  
   https://github.com/jake1012wj/onevue-admin/pull/444  
   Head: `ee62f6fc5de0abfef9f8c323a725aaa65afc92a6`  
   仅修改 `e2e/ai-chat-per-conversation-model-picker.spec.ts`。分别记录并断言 Provider registry `/ai/v1/chat/providers` 与 model catalog `/ai/v1/chat/providers/chat-local/models` 请求的命中次数、mock状态和pathname。其目的是将页面可见但模型选项超时拆分为可定位的请求层级；不代表请求已在CI实际命中。

2. **PR #445 — 生产前端失败可见化**  
   https://github.com/jake1012wj/onevue-admin/pull/445  
   Head: `b989ba4f27747346480f248200e9a26ff5c30417`  
   修改 `src/pages/admin/AiAssistantPage.tsx`：Provider registry失败不再静默清空选项；单个供应商模型目录失败时记录供应商名称，保留默认模型（如有）并显示部分失败提示。没有改变API、权限语义或模型选择回退。

### CI 与边界

- PR #444 Hosted Run `48839878518`：查询时三个Job均为 `queued`（Admin page standard unit tests、Typecheck and build、Changed admin page standard）。
- PR #445 Hosted Run `48840279211`：查询时同样三个Job均为 `queued`。
- 两条PR均未合并、未获得测试PASS；Local Runner仍为 `NOT_RUN`。
- 两条PR分开是为了让请求链路断言与生产错误可见性各自可审查；不能把#445的错误提示视为Provider后端故障已经修复，也不能把#444的mock请求断言视为真实服务端集成验证。
- 下一步：待CI真正执行后，先按registry请求是否命中、model catalog请求是否命中、页面options是否生成分层定位；再补充registry失败、单Provider模型目录失败的组件/E2E覆盖。若UI文案纳入i18n，应在独立差异中补齐中英文资源，避免硬编码文案扩散。


## 2026-12-12 后续推进：AI Chat Provider 错误提示国际化

### Admin PR #445 最新变更
- PR: https://github.com/jake1012wj/onevue-admin/pull/445
- 当前 head: `9693a622dc83da6784cfa0b13f0a14de56b2faaa`
- 生产页面 Provider registry / model catalog 加载失败提示继续保留在 `role=alert`。
- 已将部分 Provider 模型目录失败提示和 registry 整体失败提示分别接入：
  - `src/i18n/locales/zh-CN.ts`
  - `src/i18n/locales/en-US.ts`
- 页面使用 `useI18n().t` 与参数插值，不再硬编码中文错误文案。
- PR 描述同步更新了国际化范围和验收状态。

### 验收状态（本次刷新）
- Hosted Run `48841316842`: `pending`。
- Jobs：Changed admin page standard、Admin page standard unit tests、Typecheck and build 均 `queued`。
- 尚无 Hosted PASS/FAIL 结论；Local Runner `NOT_RUN`。
- PR #444 head `ee62f6fc5de0abfef9f8c323a725aaa65afc92a6` 的 Run `48839878518` 仍 `queued`，三个 Job 仍排队。
- 不将排队、PR可合并状态或代码提交视为测试通过。

### 下一步
- 等待两条独立 Run 实际启动，先检查 #445 TypeScript/build 与页面标准测试；若失败，仅针对失败 Job 和精确 SHA 诊断。
- 补充 Provider registry 失败、单Provider model catalog失败的组件级测试，断言 alert 文案、默认模型保留及部分失败行为。
- Local Runner 未执行前继续保持 `NOT_RUN`。


## 2026-12-12 后续推进：AI Configuration E2E 前置缺陷已形成独立修复 PR

### 新日志证据
重新读取 Admin Run `48816391891` 的 AI Studio/video Job `150128985926` 完整日志，补充确认：
- `e2e/ai-configuration-menu.spec.ts:12` 在尚未导航到应用 Origin 的页面上执行相对路径 `fetch('/api/system/menu/findListByUserId')`，报 `Failed to parse URL`。
- 同文件 `:136`、`:259`、`:331` 调用未定义的 `navigateWithinAdmin`，报 `ReferenceError`。
- 因此这部分 AI Configuration E2E 失败首先属于测试登录/路由准备缺陷，不能直接归因于生产菜单或权限代码。

### 已提交的测试修复
- Draft PR #446: https://github.com/jake1012wj/onevue-admin/pull/446
- Branch: `fix/ai-configuration-e2e-auth-navigation-20261212`
- Head: `76ec6b874b2b0ffc3ccf94f356f169cfeabdf6f1`
- Base: Admin main `67ef6902465fb991aa70fdfe77ea8ad1dd39a809`
- 为 AI Configuration 测试增加显式登录，确保相对URL在应用Origin中解析；补齐统一的 `navigateWithinAdmin` SPA导航helper，并在配置路由、本地环境扫描和ComfyUI/Studio交叉验证前建立登录上下文。
- 仅改E2E文件，不改生产组件、API或权限语义。
- PR创建后未发现对应CI Run；保持 Draft / `NOT_VERIFIED`，Local仍 `NOT_RUN`。

## 2026-12-12 后续推进：AI Studio/Video 失败按类别拆分

从 Job `150128985926` 日志进一步确认：
1. **AI Chat模型选择**：`e2e/ai-chat-per-conversation-model-picker.spec.ts:120` 等待 `Local Ollama · qwen3.5:latest` 120秒超时。不是AI Configuration helper缺失可解释的全部问题；PR #444 的registry/model catalog请求观测仍待执行，PR #445错误可见化也待执行。
2. **视频末帧续接**：`e2e/ai-studio-video-last-frame-continuation.spec.ts:181` 的 `calls.preview` 对多个媒体样例均为0。需确认前端交互是否触发、请求URL/方法是否改变及计数器监听目标，不能简单扩大超时。
3. **AI Studio HTTP健康**：`e2e/ai-studio-menu-http-health.spec.ts:56` 明确发现5xx；现有摘要未能提取所有失败URL和状态码，尚不能指定生产根因。
4. **模型中心**：`ai-studio-menu-layout.spec.ts:213` 找不到 `qwen3.5:latest`；同文件 `:289` 的旧文案断言与当前“统一模型中心”不一致，需分别核验运行时Ollama可用性和测试文案契约。
5. **AI配置菜单测试**：除前述已由PR #446修复的测试准备缺陷外，不能把PR未执行说成修复通过。
6. **版本恢复**：`ai-studio-version-restore.spec.ts` 多个恢复结果元素不可见，需先核对页面路由、列表和恢复动作是否成功，再判断后续断言是否级联失败。
7. **快速T2I**：`ai-studio-quick-t2i-sampler-scheduler.spec.ts:316` 点击超时，`:342` 按钮仍disabled；需要检查模型/ComfyUI依赖就绪与前端禁用条件。
8. **图像编辑**：出现 `/tmp/e2e_ref.png`、`/tmp/e2e_inpaint.png` 不存在；另有测试期望 `AI_STUDIO_INPUT_ASSET_UNAVAILABLE`，实际返回 `AI_STUDIO_MODEL_DEPENDENCY_NOT_READY`。这至少包含fixture缺失和错误契约/依赖优先级两类问题，不能合并成一个根因。
9. **AI route guard / 顶层导航**：route guard 的 `intercepted=false`，top navigation测试要求的可剥离 `/ai` 根节点在实际菜单中不存在；应先核对真实菜单契约与测试fixture，不应擅自更改权限策略。
10. **视频播放能力**：同一日志中普通视频Range和大视频Range请求出现HTTP 206及有效Content-Range记录；这只证明该次视频播放Range用例路径有成功证据，不代表末帧续接成功。

### AI Dev 独立验收状态修正
- Run `48816391891` 的 AI Dev isolation Job `150128985775` 已从排队转为 `IN_PROGRESS`。
- 已成功完成凭据检查、依赖安装、Chromium安装、PR前端启动和登录页预检。
- 当前停留在 `Run AI Dev navigation, configuration and MCP grant E2E`；需求分析评审与proposal/request race步骤仍为 `pending`，尚无最终结果。
- AI Studio/video Job `150128985926` 已结束，最终 `cancelled`；其中多个测试断言失败，图像编辑后续步骤被取消，Wan及视频恢复/重试专项跳过。
- 同Run的Typecheck/build、Changed admin page standard、Admin page standard unit tests仍为各自Job级Hosted PASS，不可外推到E2E。
- PR #444 Run `48839878518` 与PR #445 Run `48841316842` 最新刷新时各自三个Job仍QUEUED、无Runner分配。
- Local Runner仍 `NOT_RUN`；Artifacts API为空，日志明确Artifact存储配额耗尽，不能声称trace已归档可下载。

### 后续执行顺序
- 先让PR #446获得一次真实CI执行，验证测试登录和路由准备修复。
- AI Chat按registry请求、model catalog请求、options组装分层诊断。
- AI Studio把末帧续接、5xx具体接口、模型/ComfyUI依赖、版本恢复、图像编辑fixture拆成独立验收项。
- 继续跟进AI Dev当前Job，待第9步完成后读取需求分析和竞态专项结果。
- 不因基础Job成功、日志有Range 206、或某一测试准备修复而将整个AI Studio/AI Dev标记PASS。


## 2026-12-12 后续推进：AI Studio 5xx 精确到 ComfyUI 节点元数据接口族

进一步读取 Job `150128985926` 的失败上下文，`ai-studio-menu-http-health.spec.ts:56` 的 5xx 并非无差别分布：所有已展开的失败请求都发生在 `aiStudioWorkflows` 路由，路径属于：
`/api/ai/v1/studio/providers/comfyui/nodes/{nodeClass}`。
已看到HTTP 500的节点类型包括：
- `IPAdapterModelLoader`
- `ControlNetLoader`
- `CheckpointLoaderSimple`
- `IPAdapterUnifiedLoader`
- `LoraLoader`
- `DepthAnythingV2Preprocessor`
- `CannyEdgePreprocessor`
- `LoadWanVideoT5TextEncoder`
- `WanVideoModelLoader`
- `OpenposePreprocessor`
- `WanVideoVAELoader`
- `UpscaleModelLoader`
- `LoadImage`

这些是ComfyUI节点元数据读取接口。与同次运行中ComfyUI依赖不可用的线索相符，当前优先检查后端ComfyUI节点元数据代理、ComfyUI健康状态和异常响应处理；但尚无后端响应体/服务端日志，不能把依赖不可用当作已证实根因。应核实服务不可用时接口契约是否应返回可识别的降级/依赖未就绪错误，并让Studio工作流页显示可操作的降级提示，而不是无解释地呈现500。


### PR #446 认证态实现校正
进一步核对 `playwright.config.ts` 与 `e2e/ai-config.setup.ts` 后，确认 `ai-config-authenticated` project 已由独立 setup job 生成专用 `storageState`。因此PR #446最终实现不是重复登录，而是复用该隔离认证态，显式 `page.goto('/')` 进入应用Origin并等待导航栏，再使用 `navigateWithinAdmin` 完成SPA路由跳转。最新Head为 `76ec6b874b2b0ffc3ccf94f356f169cfeabdf6f1`。仍未执行CI/Playwright，保持 `NOT_VERIFIED`。


## 2026-12-12 再次刷新：AI Dev阶段9失败、阶段10执行；PR #446已触发验收

### AI Dev isolation Run `48816391891`
Job `150128985775` 最新步骤状态：
- 阶段9 `Run AI Dev navigation, configuration and MCP grant E2E` 已结束，结论 `failure`。
- 阶段10 `Run AI Dev requirement analysis review E2E` 当前 `in_progress`。
- 阶段11 `Run AI Dev proposal/request race E2E` 仍 `pending`。
- 认证、依赖、Chromium、前端启动和登录预检均成功。
- 本轮通过Job Logs API拉取阶段9日志返回 `BlobNotFound`，尚无可靠失败断言详情；不推断为MCP或导航生产代码缺陷。整个Job仍 `in_progress`，无最终结论。

### PR #446验收
- PR #446 Head `76ec6b874b2b0ffc3ccf94f356f169cfeabdf6f1` 已触发Run `48843431966`。
- 三个Job（Changed admin page standard、Typecheck and build、Admin page standard unit tests）当前全部 `queued`，尚未分配Runner，故仍 `NOT_VERIFIED`。
- PR保持Draft，Local Runner `NOT_RUN`。

### AI Chat队列
- PR #444 Run `48839878518` 三个Job仍QUEUED。
- PR #445 Run `48841316842` 三个Job仍QUEUED。
- 不重复派发相同SHA的检查；等队列启动后读取分层请求证据。


## 2026-12-12：新增 AI Studio 只读账号布局验收修复 PR #447

- Admin PR [#447](https://github.com/jake1012wj/onevue-admin/pull/447)，Draft，head `adfde9566adc6fbec009c40a2503fb768cbb5438`。
- 源码核验：`src/pages/admin/AiStudioModelCenterPage.tsx` 中“Ollama 模型下载”Card被 `canWrite && ...` 包裹，仅拥有 `ai:studio:model:inventory:write` 权限的账号可见。
- 原E2E `e2e/ai-studio-menu-layout.spec.ts` 在只读账号布局循环中无条件要求下载Card存在，与真实权限契约冲突。
- 修复将断言调整为始终检查“统一模型中心”和“Ollama 模型”清单；若下载Card实际存在则继续检查其可见性；保留原有视口宽度/滚动检查。
- 仅测试断言修复，不改变生产权限或页面功能。
- 当前PR为Draft，Head SHA没有关联Hosted Run；Playwright/Local Runner均未执行，NOT_VERIFIED/NOT_RUN。


## 2026-12-12：AI Studio 两项验收修复与Hosted Run

### PR #447 — 只读模型中心布局断言
- [Admin PR #447](https://github.com/jake1012wj/onevue-admin/pull/447)，head `adfde9566adc6fbec009c40a2503fb768cbb5438`。
- 根因：`AiStudioModelCenterPage` 的“Ollama 模型下载”卡片由 `canWrite && ...` 控制，只读用户不会看到；E2E布局测试却无条件要求该卡片。
- 修复：始终检查统一模型中心和Ollama模型清单；下载卡片存在时再验证可见性，保留布局尺寸断言。
- Hosted Run `48845015180`：3个Job均QUEUED，未分配Runner；NOT_VERIFIED。Local NOT_RUN。

### PR #448 — ComfyUI disabled 时跳过节点元数据请求
- [Admin PR #448](https://github.com/jake1012wj/onevue-admin/pull/448)，head `409736e5ad3b0a9d3d29625915473d8c47889ace`。
- 根因：`AiStudioWorkflowsPage.load()` 原先无条件并发请求13类ComfyUI节点元数据；Backend `ComfyUiProviderClientImpl.objectInfo()` 在Provider disabled时返回错误，触发菜单HTTP health观测到的5xx。
- 修复：先查询Provider status，仅当 `enabled && reachable` 时请求节点元数据；Provider disabled/unreachable或状态读取失败时，保留内置节点规格、将动态选择项置空；新增E2E回归，disabled状态下节点元数据请求数必须为0。
- Backend status/client和Admin page调用链均已静态核验；本次只改Admin前端，不改变后端执行或授权语义。
- Hosted Run `48845502894`：3个Job均QUEUED，未分配Runner；NOT_VERIFIED。Local NOT_RUN。

两项PR均保持Draft，等待Hosted checks完成后再按实际结果修复；不得把QUEUED当PASS。
