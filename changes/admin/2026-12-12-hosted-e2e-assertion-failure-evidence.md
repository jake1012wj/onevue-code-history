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


## 2026-12-12 14:32 +08:00：AI Studio 工作流页面标准门禁修复

### Run #3003 根因复核

Admin main SHA：`abf6a9f28037f2a8fd720fabce0cff69085e0deb`。

- Run #3003 / ID `48919229876`。
- Typecheck and build Job `150453917776` 的实际失败步骤为 `Enforce admin page standard`，错误精确指向 `src/pages/admin/AiStudioWorkflowsPage.tsx`。
- Changed admin page standard Job `150453918112` 也因同一文件失败。
- TypeScript typecheck、lint、guard syntax/unit、BFF session expiry contract 的实际步骤通过；Vite build 因前置 guard 失败而跳过。
- Unit tests Job SUCCESS。
- Authenticated AI Dev 与 AI Studio E2E 均 SKIPPED，不能记为 PASS/FAIL。
- 两个失败 Job 的诊断 Artifact 上传同时报 `Artifact storage quota has been hit`；这是独立的证据存储问题。

### 修复 PR #449

- PR：https://github.com/jake1012wj/onevue-admin/pull/449
- 分支：`fix/ai-studio-workflows-page-standard-exception-20261212`
- Head SHA：`68b6fbb79104e31906b1170e20ff548ae2f06a07`
- 仅为 `AiStudioWorkflowsPage.tsx` 添加 `@admin-page-special` 例外注释，说明该页面是工作流节点画布/版本编辑/参数配置/素材关联/执行工作台，列表只是选择入口；现有列表仍使用 `AdminPagedTable` 分页。
- 不把复杂工作流编辑器错误重构为普通 CRUD AdminListPage，也不修改业务行为、API、权限和分页。
- 新 Hosted Run #3004 / ID `48931295053` 对应准确 head SHA；当前 Changed admin page standard Job `150493939867` IN_PROGRESS，另外两个 Jobs QUEUED。尚无验收结论。
- Local typecheck/build/E2E：NOT_RUN。
- 不删除 Artifact、不修改 Runner group/配额/并发；Ops Issue #132 评论 `7644485753` 记录了最新 Runner 与配额证据。


## 2026-12-12 14:34 +08:00：PR #449 已进入 Admin main，Hosted Run 尚无结论

- PR #449：`https://github.com/jake1012wj/onevue-admin/pull/449` 已关闭并显示 merged。
- 合并提交：`55680e42dca13284c792244fa4e8fb9797e0d027`；Admin main 当前 SHA 与该合并提交一致。
- 合并内容仅为 `AiStudioWorkflowsPage.tsx` 增加受控 `@admin-page-special` 业务说明，未改变工作流编辑器行为。
- PR 对应 Hosted Run #3004 / ID `48931295053`，head SHA `68b6fbb79104e31906b1170e20ff548ae2f06a07`。最新刷新 Run API 为 QUEUED；Changed admin page standard Job 显示 IN_PROGRESS，但 steps 仍只有 Set up job IN_PROGRESS；其它两个 Job QUEUED。没有门禁执行或测试 PASS 证据。
- PR 合并状态是 GitHub 当前事实；本轮没有调用合并动作。不能把合并本身当成验收通过。
- Local typecheck/build/E2E：NOT_RUN。AI Dev/AI Studio 认证 E2E 仍待新一轮真实执行。


## 2026-12-12 12:42 +08:00：AI Studio 标准门禁已通过，构建仍执行中

- Admin main SHA：`55680e42dca13284c792244fa4e8fb9797e0d027`；PR #449 已合并，merge commit 同该 SHA。
- Run #3004 / ID `48931295053`，对应 PR head `68b6fbb79104e31906b1170e20ff548ae2f06a07`。
- Changed admin page standard Job `150493939867`：SUCCESS；实际执行 checkout、Node setup、TypeScript parser 安装、diff diagnostics 与 Enforce changed admin page standard。
- Admin page standard unit tests Job `150493940167`：SUCCESS；实际执行 guard syntax、guard unit tests 与页面清单盘点。
- Typecheck and build Job `150493940824`：仍 IN_PROGRESS；最新 steps 仅显示 Set up job IN_PROGRESS，尚无 typecheck/build 结果。
- 因此仅能确认本次特殊页面标准门禁和其单测通过；不能把 Typecheck/build 或 authenticated AI Dev/AI Studio E2E 标记 PASS。整条 Admin 验收仍 NOT_VERIFIED。
- Ops Issue #132 已同步评论 `7644641470`，记录 Admin 两个 Job 已执行成功、Backend 仍 PENDING/QUEUED 的对照证据。
- Local typecheck/build/E2E：NOT_RUN；没有删除 Artifact 或修改 Runner 配置。


## 2026-12-12 12:43 +08:00：AI Dev/Studio 认证 E2E 历史 Run 复核

- PR #446（head `76ec6b874b2b0ffc3ccf94f356f169cfeabdf6f1`）已 CLOSED / 未合并；Run `48843431966` CANCELLED。
- PR #447（head `adfde9566adc6fbec009c40a2503fb768cbb5438`）已 CLOSED / 未合并；Run `48845015180` CANCELLED。
- PR #448（head `409736e5ad3b0a9d3d29625915473d8c47889ace`）已合并，但 Run `48845502894` FAILURE：Changed admin page standard 与 Typecheck/build 的 Enforce admin page standard 失败；typecheck、lint、guard syntax/unit、BFF session expiry contract 成功；Vite build 跳过；authenticated AI Dev/AI Studio E2E 均 SKIPPED。
- PR #449 后续针对同一工作流编辑器页面补充 special-page guard 说明。新 Run #3004 中 Changed admin page standard Job `150493939867` SUCCESS，Admin page standard unit tests Job `150493940167` SUCCESS；Typecheck/build Job `150493940824` 仍 IN_PROGRESS，最新步骤仅 Set up job IN_PROGRESS。
- 因此 #449 已证明页面标准门禁和对应单测通过，但完整构建与 authenticated E2E 仍无结果。AI Dev/AI Chat #2982 中的真实业务失败分类没有因此自动修复。
- Admin Issue #435 最新交叉核验评论：`7644664538`。本轮未运行 Playwright 或 Local Runner；NOT_RUN / NOT_VERIFIED。


## 2026-12-12 继续验收：PR #449 完整构建成功，认证 E2E 仍排队

- Admin Run #3004 / `48931295053`，PR #449 head `68b6fbb79104e31906b1170e20ff548ae2f06a07`。
- Changed admin page standard Job `150493939867` SUCCESS。
- Admin page standard unit tests Job `150493940167` SUCCESS。
- Typecheck and build Job `150493940824` SUCCESS；TypeScript project references、全仓 lint、BFF session expiry contract、页面标准门禁、Vite build 均实际完成。
- Authenticated AI Development Workbench isolation E2E Job `150497569393` 与 Authenticated AI Studio and video E2E Job `150497569400` 均 QUEUED，steps 为空。业务认证 E2E 仍 NOT_VERIFIED。
- Admin Issue #435 最新评论 `7644693703` 记录该状态；本轮没有本地 Playwright 执行记录。


## 2026-12-12 13:00 +08:00：Admin 菜单页收敛到统一资源目录 PR #450

- Admin PR #450：https://github.com/jake1012wj/onevue-admin/pull/450
- 分支：`feat/rbac-resource-tree-permission-governance-20261212`
- head SHA：`4ccf0c6937ebf4ec538d596f6118a266680bd5e6`
- 移除 MenuPage 中平级“按钮权限”Tab；菜单管理页通过一次 `fetchAuthorizationResourceCatalog()` 获取菜单、数据策略摘要与历史未关联权限。
- 已映射 BUTTON 继续通过菜单树的 type=3 子节点维护；历史 unmappedPermissions 在同页治理面板中支持搜索、状态筛选、客户端分页、编辑、单项删除和批量删除。
- PermissionPage 已改为受控数据组件，不再调用 `fetchPermissionsPage()`；新增孤儿权限入口关闭，避免新权限脱离所属 MENU。
- 变更后重新加载统一资源目录；角色 scoped 授权快照、机构授权语义不变。
- Backend 配套 PR #1669 强制新 BUTTON 的父级必须为 MENU。
- CI Run `48933732115` 三 Job 全部 QUEUED；本地 TypeScript/Lint/Vite/Playwright NOT_RUN。


## 2026-12-12 13:03 +08:00：Admin PR #450 最新 head 与 CI 运行

- PR #450 为页面标题国际化新增提交后，最新 head 更新为 `38cd69cf1c130def56780279287fb1276a5e0623`。
- 对应最新 Run #3007 / `48934060936`，状态 QUEUED；尚无 Job 执行证据。
- 旧 head `4ccf0c6937ebf4ec538d596f6118a266680bd5e6` 的 Run #3006 不再是最新验收基线。
- Admin Issue #386 最新 head 更新评论：`7644977865`。


## 2026-12-12 13:04 +08:00：Admin PR #450 最新 UI 约束

- PR #450 最新 head：`fb752318d638ba7d90712b6aba99a9a6530fff06`。
- BUTTON(type=3) 表单选择父级时，TreeSelect 只允许 type=2 MENU，根节点、目录、BUTTON 禁选；后端 #1669 仍执行权威服务端校验。
- 最新 Run #3008 / `48934166868` 为 PENDING，尚无 Job 执行结果；本地检查 NOT_RUN。
- Admin Issue #386 最新状态评论：`7645001465`。


## 2026-12-12 13:05 +08:00：AI Studio E2E 已分配但停留在 Setup

- Admin Run #3004 / `48931295053` 的 Authenticated AI Studio and video E2E Job `150497569400` 从 QUEUED 变为 IN_PROGRESS。
- 最新步骤只有 `Set up job` = IN_PROGRESS；尚未进入 checkout、Node setup 或 Playwright 测试步骤。
- Job logs endpoint 返回 `BlobNotFound`，当前无可用日志，不能推断业务测试已执行或通过。
- Authenticated AI Development Workbench isolation E2E Job `150497569393` 仍 QUEUED。
- 页面标准、页面标准单测、Typecheck/build 三个 Job 仍 SUCCESS。
- Admin Issue #435 最新评论：`7645014459`；Ops Issue #132 最新评论：`7645016703`。
- AI Studio E2E 状态：RUNNER_SETUP_IN_PROGRESS / NOT_VERIFIED；AI Dev E2E：QUEUED / NOT_VERIFIED。


## 2026-12-12 13:06 +08:00：Admin Run #3004 首个认证用例已开始

- Job `150497569400` 已完成 setup、checkout、Node setup、认证凭据验证、依赖安装、Chromium 安装、PR 前端启动、FFmpeg H.264 检查与登录页 preflight。
- `Run AI Chat per-conversation model picker E2E` step 10 当前 IN_PROGRESS。
- 后续 Video continuation、AI Studio、AI Configuration isolation、历史 workflow restore、T2I/I2I、image editor、Wan scheduler、video recovery 等步骤仍 PENDING。
- Job logs endpoint 仍返回 `BlobNotFound`，没有可读取的 Playwright 断言输出。
- AI Dev isolation E2E Job `150497569393` 仍 QUEUED。
- 因此当前只能标记 AI Chat picker 用例 RUNNING / NOT_VERIFIED，不能标记 PASS；AI Studio 后续用例尚未开始。
- Admin Issue #435 最新评论：`7645029492`；Ops Issue #132 最新评论：`7645030061`。


## 2026-12-12：Run #3004 认证 E2E 实际失败与 Artifact 配额问题

Admin Run #3004 / `48931295053`，Job `150497569400` 日志已可读取。真实失败：
- AI Chat per-conversation picker 缺少 `Local Ollama · qwen3.5:latest` 选项，120s timeout。
- Video last-frame continuation：3 种 MIME 的 `calls.preview > 0` 断言失败，2 passed / 3 failed。
- AI route guard：`intercepted=false`，菜单请求拦截未触发。
- Model Center 页面显示 Ollama / ComfyUI 服务不可用、模型 0 条；Modelfile 与旧 Ollama 布局断言失败。
- Version restore 的 snapshot 请求、checksum/invalid graph/sessionStorage 失败提示契约不符合预期。
- Quick T2I independent batch 按钮始终 disabled（3 failed / 4 passed）。
- Image editor T2I version save 等待 HTTP response 30s timeout，后续用例取消。
- Artifact 上传失败：`Failed to CreateArtifact: Artifact storage quota has been hit`，Playwright traces / error-context 未能上传。
- 三个 Admin page standard / unit / typecheck-build Job SUCCESS；不能覆盖 E2E 失败。
- AI Dev isolation Job `150497569393` 仍 IN_PROGRESS，停留依赖安装阶段，Playwright 尚未开始。
- Admin Issue #435 评论 `7645300782`；Ops Issue #132 评论 `7645301235`。


## 2026-12-12：RBAC 未关联权限治理面板国际化

Admin #450 的历史孤儿权限治理面板不再复用“权限管理”通用标题，也移除中文硬编码空状态：
- zh-CN 增加 `system.field.unmappedPermissions` / `system.field.unmappedPermissionsEmpty`，提交 `1733990af4ac84f7e289f3e44628c43b347d3781`。
- en-US 对应翻译提交 `7f63306eb30a8b1fe2502a6d1582110cb7c5725c`。
- `PermissionPage.tsx` 使用新 key，提交 `f9c8fae911a5eb3ed67e0007ee732fbbdf0d22a5`。
- Admin Run #3009 / `48936265663` QUEUED，尚未验证。
- Admin Issue #386 评论：`7645390602`。


## 2026-12-12：RBAC Admin PR #450 合并与跨仓 API 兼容性

Admin PR #450 已于 `2026-12-12T05:32:27Z` 合并，merge commit `f9c8fae911a5eb3ed67e0007ee732fbbdf0d22a5`。菜单树内按钮权限管理、历史未关联权限治理及 zh-CN/en-US 文案已进入 Admin main。

合并后对照 Backend main 核验：
- `GET /system/authorization/resource-tree` 已由 `AuthorizationResourceCatalogController` 提供。
- `AuthorizationPermissionResource` 已包含 `status`，Admin 页面使用的 `status?: number` 与后端响应契约兼容。
- `AuthorizationResourceTreeService.loadCatalog()` 已将未关联权限作为兼容目录返回，并通过 DTO 映射保留状态。
- 因此 Admin #450 当前资源目录读取不依赖 Backend #1669 尚未合并的写入约束。

验收边界：Admin Run #3009 / `48936265663` 三个 Job 仍 QUEUED，未执行，不能视为 PASS。Admin Issue #386 评论 `7645487022`；Ops Issue #132 评论 `7645487639`。
