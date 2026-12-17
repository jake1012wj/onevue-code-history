# OneVue 权限治理与验收推进记录（第42轮）

日期：2026-12-17  
主题：认证 E2E 失败日志恢复、逐项定位、权限证据边界

## 1. 前端主线验收

仓库：`jake1012wj/onevue-admin`  
Workflow run：`49991295033`  
基线 commit：`0bcb2b77a61fa43e899602d602f05ce4428e9007`

| Job | Job ID | 结果 |
|---|---:|---|
| Admin page standard unit tests | `154095332020` | SUCCESS |
| Changed admin page standard | `154095332379` | SUCCESS |
| Typecheck and build | `154095332504` | SUCCESS |
| Authenticated AI Studio and video E2E | `154111781067` | FAILURE |
| Authenticated AI Development Workbench isolation E2E | `154111781276` | FAILURE |

主线菜单相关 E2E：
- `e2e/authz-menu-tree-policy-single-load.spec.ts`：1 passed。
- `e2e/authz-menu-unified-historical-permissions.spec.ts`：1 passed。
- AI Chat 会话模型选择器：1 passed。
- AI Provider 模型目录请求所有权：2 passed。

## 2. AI Studio / 视频 E2E 原始失败证据

Job `154111781067` 已 completed / FAILURE。重新读取原始 Job log 成功，之前的 BlobNotFound 不再是本轮日志获取阻塞。主要测试结果：

- `e2e/ai-studio-video-last-frame-continuation.spec.ts`：3 failed / 2 passed。3 个 video MIME 场景中 `calls.lastFrame` 期望大于 0、实际为 0；尚未证明是服务端接口故障还是浏览器操作/路由拦截未触发。
- AI Studio 菜单、模型中心兼容、路由守卫、权限隔离、视频 Range 组合：13 failed / 4 passed。日志包含页面 surface locator 超时、模型中心导航节点数量为 0、部分断言 `Received: false`；不能将这些失败直接等同于后端 5xx。
- AI Configuration menu：4 failed / 1 passed。需要继续对照实际菜单树与测试期望。
- `e2e/ai-studio-version-restore.spec.ts`：6 failed。恢复流程中 snapshot 请求标记未触发；校验失败提示、无效图提示和 sessionStorage 故障提示均未出现。尚未定位是请求路径、权限/页面状态还是恢复逻辑问题。
- `e2e/ai-studio-quick-t2i-sampler-scheduler.spec.ts`：3 failed / 4 passed。失败集中在独立批次按钮持续 disabled 或后续请求未完成。
- `e2e/ai-studio-image-editor-roundtrip.spec.ts`：10 failed / 1 passed。日志确认缺失素材错误契约预期 `AI_STUDIO_INPUT_ASSET_UNAVAILABLE`，实际返回 `AI_STUDIO_MODEL_DEPENDENCY_NOT_READY`；另有编辑器往返、批次与 IP-Adapter 断言失败。
- `e2e/ai-studio-quick-video-base-precision.spec.ts` + `e2e/ai-studio-quick-video-scheduler.spec.ts`：4 failed / 13 passed / 6 skipped。包括基础精度控件预期 disabled、独立批次提交按钮持续 disabled、I2V 下拉框找不到测试素材 `tenant-reference.webp`。
- `e2e/ai-studio-video-segment-live-refresh.spec.ts`：1 passed。
- `e2e/ai-studio-video-segment-retry.spec.ts`：1 passed。

### 2.1 已核实的权限门禁与测试前置条件

源码：
- `src/pages/admin/AiStudioWorkflowsPage.tsx` 通过 `usePermission()` 分别读取 `ai:studio:workflow:write` 与 `ai:studio:execution:submit`。
- `src/pages/admin/AiStudioQuickImageGenerate.tsx` 独立批次按钮同时要求 `canWrite && canExecute)，并要求模型、节点、sampler/scheduler 契约就绪。
- `src/pages/admin/AiStudioQuickVideoGenerate.tsx` 独立批次按钮同时要求当前模式的 workflow write 权限、execution submit 权限、模型库存、节点规格、scheduler 与 precision 契约。

测试前置条件不完整：
- Wan 独立 T2V 批次测试只预检 `ai:studio:execution:submit`，没有预检当前模式的 `ai:studio:workflow:write`。
- I2V 批次和幂等重试测试没有同时核验这两项权限。
- Quick T2I 独立批次正向测试没有先验证两项权限。
因此按钮 disabled 与权限门禁源码相符，但当前日志没有记录账号的完整权限集合；**不能断言是生产授权缺失，也不能通过删除权限门禁来修测试**。下一步应补齐账号权限证据与测试前置条件，并保留负向权限测试。

### 2.2 菜单测试差异

- `e2e/ai-studio-model-center-menu-dedup.spec.ts` 期待“统一模型中心”导航项，但运行时 count 为 0。
- `e2e/ai-studio-menu-layout.spec.ts` 期待模型中心页面容器可见，实际未找到。
- `e2e/ai-menu-route-guard.spec.ts` 的菜单 API response 已出现，但测试内 `intercepted` 仍为 false；需进一步核实拦截时序/请求路径与实际缓存行为，不能直接调整权限守卫放行。
- MenuPage 新的单次聚合读取与统一工作台历史权限 E2E 已通过；这不代表 AI Studio 菜单映射也已通过。

### 2.3 产物问题

Job 日志明确显示 Playwright 报告与 trace 文件准备上传 86 个文件，但 GitHub Actions 报错：
`Artifact storage quota has been hit. Unable to upload any new artifacts.`
本轮 artifacts 查询为空。原始 Job log 可读，Playwright trace/error-context 路径已在 runner 日志中出现，但 GitHub 未成功保存 artifact。不得将“Preserve Playwright evidence”步骤成功误写成产物上传成功。

## 3. AI Dev 隔离 E2E 原始结果

Job `154111781276` 已 completed / FAILURE。

- AI Dev navigation/configuration/MCP grant 组合：2 failed / 22 passed。
- `e2e/ai-dev-workbench-api-flow.spec.ts`：读取任务配置快照的 response `ok()` 为 false；需要补充实际 HTTP 状态与响应体，当前不能猜测为权限或接口缺陷。
- `e2e/ai-dev-workbench-menu.spec.ts`：配置目录 children 期望 6 个路径，实际多出 `/ai/configuration/provider-network-policy`。这是测试期望与当前菜单树不一致的直接证据，需确认新增菜单是否为预期功能，再更新契约测试或修正菜单。
- `e2e/ai-dev-requirement-analysis-flow.spec.ts`：需求分析模型阶段返回 HTTP 500，`msgCode=MESSAGE-SYS-ERROR`，服务端 message 为“系统异常”；必须用 trace/log 追踪 AI Dev 后端模型调用链，不能用 UI 断言规避。
- `e2e/ai-dev-proposal-request-race.spec.ts`：15 passed，proposal/request race 专项保持通过。
- Job 最终 FAILURE；不把 22/26 或 15/16 的局部通过包装成整体通过。

## 4. Scanner 分支与管理端框架门禁

Scanner 分支：
- `fix/authz-run-action-evidence-review-20261217`
- HEAD：`5337cc846f67c44549f7ca192e974b56a52f4a95`
- base：`0bcb2b77a61fa43e899602d602f05ce4428e9007`
- compare：ahead 16 / behind 0，仅 scanner 与对应测试文件变化。
- 分支专项测试仍 `NOT_RUN`；本轮没有本地执行证据，也没有创建新 PR。

AdminListPage 门禁：此前已确认只要文件任意位置出现表格组件，就可能将整页误分类为列表页；Modal/Drawer/Tab/详情嵌套结构分类仍需补测试，不能机械批量迁移。

## 5. 真实权限数据与生产安全边界

- 真实租户菜单 snapshot、可信 menuId、完整 tenant MENU/BUTTON 节点仍未取得。
- 页面操作 → MENU/BUTTON 与 MENU/BUTTON → 页面操作/API 的生产双向核验仍为 `NOT_VERIFIED`。
- 本轮无生产 MENU/BUTTON 写入；不以 route、权限码前缀或名称相似度推断 menuId。
- 权限快照只读端点已合并，但当前尚无可用于生产核验的租户快照输出。

## 6. 下一步执行顺序

1. 先按真实权限集合核验 E2E 主账号：至少分别检查 workflow write、execution submit、T2V/I2V 模板权限；不得泄露账号凭据。
2. 修复/补齐 Quick T2I 与 Wan 正向测试的权限前置条件；保留负向测试验证未授权时按钮禁用与服务端拒绝。
3. 逐项定位 last-frame、history restore、I2V asset fixture 与 AI Studio menu 页面失败；先取得实际请求 URL、HTTP 状态、响应体和 trace，再决定改产品代码还是测试契约。
4. AI Dev requirement analysis 的 HTTP 500 按 traceId/后端日志追踪模型阶段；API-flow 快照请求补充状态码/响应体；菜单子节点新增项确认产品意图后再更新契约。
5. 查清 GitHub Actions artifact quota 并恢复可用证据存储；在没有 runner 本机 trace 的情况下，不把日志摘要当作完整 trace。
6. runner 已完成本轮认证 E2E 后，再安排 scanner 分支测试；不重复触发已完成的同一套 E2E。
7. 取得可信租户快照后，继续菜单 BUTTON 双向逐项对账与真实挂载整改。

状态口径：通过项仅限明确 SUCCESS 的 Job/测试；失败、跳过、未执行和未验证分别记录，不合并口径。


## 第42轮补充：Scanner Draft PR 与独立 CI 排队

认证 E2E run `49991295033` 的两个认证 Job 均已 completed / FAILURE，runner 不再处于此前等待状态。为继续权限扫描器开发与验收，已创建 Draft PR：

- PR：[#558 权限扫描：补齐 useCrudForm runAction 委派与别名证据](https://github.com/jake1012wj/onevue-admin/pull/558)
- 分支：`fix/authz-run-action-evidence-review-20261217`
- HEAD：`5337cc846f67c44549f7ca192e974b56a52f4a95`
- base：`main` / `0bcb2b77a61fa43e899602d602f05ce4428e9007`
- ahead 16 / behind 0；仅 scanner 与测试两个文件变更（+291 / -1）。
- PR 保持 Draft，未合并；本地测试仍 NOT_RUN。

PR workflow run `50000032956`（frontend-ci）已创建，当前 QUEUED；Job：
- Typecheck and build：`154123819986`，IN_PROGRESS（目前仅 Set up job 步骤运行中）。
- Admin page standard unit tests：`154123820497`，QUEUED。
- Changed admin page standard：`154123820524`，QUEUED。

本次 PR workflow 未包含认证 E2E Job，避免再次运行本轮已完成且失败的长时认证 E2E；scanner 专项测试预计由 Admin page standard unit tests 覆盖，必须等实际日志确认。以上没有任何测试结果标记 PASS。


## 第42轮第二次补充：PR #558 首轮 CI 状态与扫描器测试确认

PR workflow run `50000032956`（frontend-ci）已启动。Typecheck and build Job `154123819986` 最终 SUCCESS，以下步骤均 SUCCESS：
- Install dependencies
- Typecheck project references
- Full repository lint audit
- ESLint changed quick-sampler files
- Validate admin page guard syntax
- Test admin page standard guard
- Test menu resource tree single-load contract
- Test BFF session expiry response contract
- Enforce admin page standard
- Build Vite application

重要核验：`package.json` 的 `test:unit:admin-page-standard` 脚本实际聚合运行多份 Node test 文件，其中明确包含 `tools/authz-frontend-source-inventory.test.mjs`、`tools/menu-button-reconciliation.test.mjs`、`tools/authz-menu-button-audit.test.mjs`。因此上述 `Test admin page standard guard` 步骤 SUCCESS 已包含 scanner 专项单测；此前根据 workflow 步骤名称误判“未包含 scanner test”已更正。GitHub Job logs 当前 BlobNotFound，无法取得 TAP 测试总数，故只记录步骤级 SUCCESS，不伪造测试数。

同一 workflow 中其他 Job 当前状态：
- Admin page standard unit tests `154123820497`：QUEUED。
- Changed admin page standard `154123820524`：QUEUED。
- Authenticated AI Development Workbench isolation E2E `154124896659`：QUEUED。
- Authenticated AI Studio and video E2E `154124896695`：QUEUED。

上述 E2E 是 PR workflow 自动触发的队列任务，不是本轮手动重复触发；不再额外 dispatch 或 rerun。PR 保持 Draft，未合并。

## 第43轮补充：统一管理页门禁的 AST 上下文盲区

复核 `tools/check-admin-page-standard.mjs`（main blob `980929d102c8baf28ba6aaa66d2be64b16012ede`）与 `tools/check-admin-page-standard.test.mjs`（main blob `7185d2586cf18dcbbc1ec1aef51f411bf510afb3`）：

- 当前 `visit()` 对整个 SourceFile 递归，任何位置遇到 `Table/AdminTable/AdminPagedTable/AdminDataView/AdminListPage` 就置 `hasListComponent=true`；遇到任意直接表格就置 `hasDirectTable=true`。
- 当前逻辑没有区分 route 主内容、Modal、Drawer、详情区、Tab pane、嵌入式数据表或复合组件 slot。
- 若一个页面在 Modal/Drawer/详情 Tab 中嵌入只读表格，可能被误分类为整页 CRUD 列表。
- 若同一文件既有 AdminListPage 又在另一处直接使用底层 Table，当前全局布尔值可能把两者混合判断，未建立主列表入口与旁路表格的结构关联。
- 现有测试 18 项，覆盖 JSX/React.createElement、别名、namespace、rowKey、special annotation、BigInt 风险、数据策略/BPM 权限等，但没有嵌套上下文分类 fixture。

建议的下一轮实现边界（尚未改代码）：建立 JSX/React element ancestor context，至少区分 route-level main content、Modal、Drawer、Tabs/TabPane、Detail/Descriptions/section、slot/embedded component；同一页面存在 AdminListPage + secondary table 时分别记录主列表与嵌套表格，不能用单一全局 hasDirectTable 代替。新增 standalone route CRUD、Modal、Drawer、detail nested、Tabs、多表混合、complex special page 六类 fixture。不得以批量添加 `@admin-page-special` 绕过门禁。

本轮仅完成源码与测试覆盖静态审查，未修改门禁实现，未执行测试；状态 NOT_RUN。此项与 PR #558 的权限交互扫描器验收分开跟踪。

## 第43轮 PR #558 验收队列状态

Workflow `50000032956` 最新检查：
- Typecheck and build Job `154123819986`：completed / SUCCESS；全仓 lint、scanner 所在聚合 guard test 步骤、build 均 SUCCESS。
- Changed admin page standard Job `154123820524`：已完成 Enforce changed admin page standard、diagnostics 等步骤，最后 Complete job 仍 IN_PROGRESS；不得提前标记 SUCCESS。
- Admin page standard unit tests Job `154123820497`：QUEUED。
- Authenticated AI Development Workbench isolation E2E `154124896659`：QUEUED。
- Authenticated AI Studio and video E2E `154124896695`：QUEUED。

没有重新 dispatch/rerun。

## 第44轮：权限扫描器跨作用域与跨文件别名边界复核

PR #558 当前分支 HEAD 仍为 `5337cc846f67c44549f7ca192e974b56a52f4a95`，scanner blob `12cedd3b0eb745205c941e28ea729f8548811999`，tests blob `d5898d26ea7fa652de7fb178ba3be7df57235186`。本轮只做静态审查，未改代码、未执行新测试。

发现后续需要用测试明确约束的保守性边界：

1. `resolveHandlerApiEvidence()` 与 `collectImportedApiEvidenceForExpression()` 用全文件级 `Map<name, declaration>` 建立局部变量/函数索引；相同标识符在不同函数/块作用域声明时，后写入者覆盖前者。当前行为可能将某个 JSX handler 的同名局部引用错误解析到另一个作用域的函数/API。应改为按 lexical scope/声明符号解析，或遇到同名多声明直接标记 ambiguous REVIEW。
2. `collectImportedApiEvidence()` 当前只识别 named imports；default import、namespace import、re-export/barrel export 与多层 wrapper 不完整时必须保持 unresolved REVIEW，不能因为同名符号就推断 endpoint。
3. 跨文件 wrapper 索引对目标模块所有 function/variable 声明建立单一 Map，且递归深度/visited 以名称为键；模块内部同名局部函数或闭包变量可能遮蔽真实导出函数。应从准确 export symbol 出发，限定导出绑定与词法作用域，遇歧义保留 REVIEW。
4. 当前 runAction const resolver 对重复 const 名采取 ambiguous，较为保守；新增 lexical resolver 时不得退化成全局最后写入覆盖。

建议新增 fixtures：两个不同函数作用域都声明 `save`、局部 const 遮蔽导入 API 名、default import wrapper、namespace import、barrel re-export、wrapper 两层调用、闭包内同名标识符。预期：只在符号绑定唯一且调用链可证明时输出 endpoint candidate；其余必须显式 REVIEW/ambiguous。

Workflow `50000032956` 最新状态：Typecheck/build Job `154123819986` SUCCESS；Changed admin page standard `154123820524` SUCCESS；Admin page standard unit tests `154123820497` IN_PROGRESS（当前步骤仅 Set up job in progress）；两个认证 E2E Jobs `154124896659`、`154124896695` 仍 QUEUED。未手动 rerun/dispatch，PR #558 保持 Draft。


## 第45轮：PR #558 单测完成，门禁报告与 E2E 运行状态复核

Workflow `50000032956` 最新状态：
- Typecheck and build Job `154123819986`：SUCCESS。
- Changed admin page standard Job `154123820524`：SUCCESS。
- Admin page standard unit tests Job `154123820497`：SUCCESS。
- Authenticated AI Development Workbench isolation E2E Job `154124896659`：QUEUED（尚无可读取步骤）。
- Authenticated AI Studio and video E2E Job `154124896695`：IN_PROGRESS；本次读取时依赖安装正在运行，Playwright/浏览器安装、集成后端启动、登录预检及测试步骤尚未开始。

已读取 Admin page standard unit tests 原始 Job log：
- `Run guard unit tests`：TAP `tests=138, pass=138, fail=0, cancelled=0, skipped=0, todo=0`，duration 18.5s。
- 后续全量盘点命令 `node tools/check-admin-page-standard.mjs --all` 输出 exit code 1，但该步骤标注为 non-blocking migration report，Job 的该步骤与 Job 最终结论仍 SUCCESS。该报告并未通过：候选页面 92、识别列表页 63、标准入口 10、特殊例外 8；仍列出多个待迁移/待核验页面。
- 诊断 artifact 上传失败：GitHub Actions artifact storage quota reached。日志本身已通过 Job logs 读取，不能声称 artifact 上传成功。
- 因此应区分：138 项 guard unit tests 全部通过；全量存量页面标准化报告仍有失败项且非阻断；Job 总体 SUCCESS。

Studio E2E 当前只到 Install dependencies IN_PROGRESS，不能将测试结果预判为成功/失败。未手动 dispatch/rerun。


## 第46轮：认证 E2E 进入执行阶段并发现视频续帧专项失败

复核 workflow run `50000032956`，未手动 dispatch/rerun：

- Authenticated AI Studio and video E2E Job `154124896695`：环境配置、依赖安装、Playwright Chromium 安装、PR 前端对接集成后端、FFmpeg H.264 检查、登录页预检均 SUCCESS。
- 下列专项步骤 SUCCESS：菜单资源树单次加载、统一历史权限工作台、AI Chat 会话模型选择器、AI Provider 模型目录配置。
- `Run video last-frame continuation E2E`（step 16）：FAILURE。该失败只说明此专项步骤失败，不代表 Job 后续综合 E2E 已结束；step 17 `Run authenticated AI Studio and video E2E` 当前 IN_PROGRESS，后续配置菜单、工作流恢复、T2I/I2I、图片编辑器、Wan 调度器与视频分段步骤仍待执行。
- Authenticated AI Development Workbench isolation E2E Job `154124896659`：步骤接口返回空数组，未取得可验证的开始/结束步骤；保持 QUEUED / 状态待复核，不标记 PASS。
- 拉取 AI Studio Job logs 返回 GitHub BlobNotFound（HTTP 404），因此当前缺少 step 16 的断言详情、请求响应和堆栈。根因 NOT_VERIFIED；不以猜测替代日志，不放宽视频续帧断言，不移除产品权限门禁。
- 之前已完成的 138/138 guard 单测与本轮 E2E 独立记录，不将单测通过推导为 E2E 通过。
- PR #558 保持 Draft，未合并；本轮未创建额外 CI 任务。


## 第47轮：视频续帧 E2E 失败路径静态溯源（尚未取得运行时根因）

本轮复核 workflow `50000032956`、测试规格与页面/API 实现，未重跑 CI：

- AI Studio/video Job `154124896695` 仍为 IN_PROGRESS；step 16 `Run video last-frame continuation E2E` 为 FAILURE；step 17 综合 E2E 仍 IN_PROGRESS。AI Dev isolation Job `154124896659` 仍 QUEUED，步骤接口为空。
- 再次下载 AI Studio Job logs 返回 BlobNotFound（HTTP 404），运行时失败断言/trace 不可读取。运行时根因仍 NOT_VERIFIED。
- 静态确认测试文件 `e2e/ai-studio-video-last-frame-continuation.spec.ts` 对三种视频 MIME 分别断言 `calls.lastFrame === 1`，然后断言输入资产上传、Provider 上传及 sessionStorage 来源链；测试在执行历史详情页点击“从末帧继续生成”后等待调用计数。
- 静态确认按钮渲染条件：`canReadFiles`（权限 `system:file:read`）、`hasWorkflowWrite()`（权限 `ai:studio:workflow:write`）、资产 INGESTED、视频 MIME、媒体探测通过、文件大小不超过 32 MiB；按钮 disabled 条件还包含 `isVideoPlaybackVerified(asset)`、文件大小和并发提取状态。
- 测试 mock 的资产字段为 `assetStatus=INGESTED`、`mediaProbeStatus=PROBED`、`frameContractStatus=MATCH`、`fileSize=5`，符合静态 readiness helper 和大小约束。API 函数 POST `/ai/studio/executions/{executionId}/assets/{assetId}/last-frame`，并校验返回 JPEG MIME、大小及 SOI/EOI 签名。
- 因而当前最值得优先验证的分支是：认证 E2E 账号是否同时具备 `system:file:read` 与 `ai:studio:workflow:write`，以及页面上的末帧按钮是否实际 enabled。若按钮不可用，调用计数为 0 是权限/按钮门禁路径；若按钮 enabled，则继续检查 click handler、代理路由与 API 请求。此为静态排查顺序，不是已证实根因。
- 修复验收要求：在测试中先显式断言按钮可见且 enabled，并输出必要权限状态/可读 UI 证据；随后断言实际 POST 的 method/path/status，再检查两段上传及 lineage/sessionStorage。不要绕过生产权限判断，也不要为了通过测试把按钮改为无条件可用。
- 本轮未改源代码、未运行新测试；没有把静态推断记录成运行时结论。


## 第48轮：认证 E2E 队列复核与阻塞边界确认

复核 workflow run `50000032956`，没有触发 rerun/dispatch：

- Typecheck and build Job `154123819986`：completed / SUCCESS。
- Admin page standard unit tests Job `154123820497`：completed / SUCCESS（此前已取到 TAP 138 tests / 138 pass / 0 fail；存量标准化盘点命令 exit 1 属非阻断迁移报告）。
- Changed admin page standard Job `154123820524`：completed / SUCCESS。
- Authenticated AI Studio and video E2E Job `154124896695`：仍 IN_PROGRESS。步骤 1–15 SUCCESS；step 16 `Run video last-frame continuation E2E` FAILURE；step 17 `Run authenticated AI Studio and video E2E` IN_PROGRESS；step 18–25 均 PENDING（配置菜单、历史工作流恢复、T2I/I2I、图片编辑器、Wan 调度、视频分段恢复/重试）。
- Authenticated AI Development Workbench isolation E2E Job `154124896659`：步骤列表为空，仍 QUEUED / 状态待复核。
- AI Studio Job logs 仍返回 BlobNotFound；不能取得失败测试输出。没有运行时证据证明 E2E 账号缺少 `system:file:read` 或 `ai:studio:workflow:write`，也不能证明按钮未启用；两项均 NOT_VERIFIED。
- 本轮进一步确认工作流后续综合 E2E 尚未执行完，不能把 step 16 单项 FAILURE 等同 Job 最终 FAILURE，也不能将步骤 1–15 SUCCESS 等同整套 E2E 通过。
- 本轮未修改代码、未重复派发 CI；保持权限门禁和 E2E 断言不变。下一步需要恢复可读的 step 16 日志/Playwright evidence，或在下一次受控测试中增加按钮 enabled 与 POST method/path/status 的显式诊断断言。


## 第49轮：扫描器跨词法作用域同名回调误关联防护

针对第47轮静态审查发现的高风险问题，已在 PR #558 分支提交保守修复：

- 原实现将当前文件所有 FunctionDeclaration / VariableDeclaration 按名称写入单值 Map；不同函数/闭包中同名声明会互相覆盖，可能将另一个作用域的 endpoint 误挂到按钮回调。
- 新实现将同名声明保留为数组；只有当前文件中名称唯一时才继续解析。出现多个同名声明时，callbackResolved=false，并将名称及“同名声明存在词法作用域歧义”写入 unresolvedIdentifiers；不再猜测绑定目标。
- 新增回归测试：顶层保存回调与嵌套函数内同名删除回调并存时，按钮引用 save 不得被错误关联到删除 endpoint。
- 代码提交：`8ebc4b38a9c6321dd8b7244317594743da683b39`（扫描器）；`7c6ec5782dd00788616732efabded3ffe346fb22`（回归测试）。
- PR #558 仍 Draft；本轮未声称测试已运行，新增用例 CI 状态待确认。跨文件导入默认/命名空间导入、barrel re-export、多层 wrapper 仍是后续 REVIEW 范围；本次不扩大为未经验证的解析能力。
- workflow `50000032956` 复核仍为：AI Studio/video E2E IN_PROGRESS（step 16 FAILURE、step 17 IN_PROGRESS、step 18–25 PENDING）；AI Dev isolation E2E QUEUED。未重跑或重复派发。
- 真实租户快照仍未取得，生产 MENU/BUTTON 双向挂载审计仍 NOT_VERIFIED；不推断 menuId、不写生产权限。


## 第49轮补充：旧认证 E2E 运行最终状态与新提交 CI

再次轮询确认 workflow run `50000032956` 的最终状态发生变化：
- Authenticated AI Development Workbench isolation E2E Job `154124896659`：completed / CANCELLED。
- Authenticated AI Studio and video E2E Job `154124896695`：completed / CANCELLED。此前已观测 step 16 FAILURE、step 17 IN_PROGRESS、后续步骤 PENDING；最终 Job 结论是 CANCELLED，不是 FAILURE，也不是 SUCCESS。日志仍 BlobNotFound，根因未验证。
- 本轮扫描器代码与回归测试提交触发新 workflow run `50001900496`：
  - Admin page standard unit tests Job `154130048262`：IN_PROGRESS。
  - Typecheck and build Job `154130048679`：QUEUED。
  - Changed admin page standard Job `154130048844`：QUEUED。
- 新提交 CI 尚无结论；不得把 QUEUED/IN_PROGRESS 记为通过。


## 第50轮：默认导入 API 追踪扩展与验收状态复核

- PR #558 Draft 分支新增 default import 符号解析；具名形式 `export default function saveUser` 可追踪到 endpoint 字面量。
- 匿名 default export、默认导出变量重导出等未覆盖场景仍保持 unresolved/review。
- 新增默认导入 API 回归测试，期望识别 `/system/user/save` 与 `CROSS_FILE_API_WRAPPER_ENDPOINT`。
- 提交：扫描器 `e0d948e035185bea0365dcbfeb864eac02779712`；测试 `242f522c721353a64c30b50e6e13129c3c5de120`。最新 HEAD 尚无可见 CI run；测试 NOT_RUN/NOT_VERIFIED。
- 旧 run `50001900496`：Admin page standard unit tests `154130048262` IN_PROGRESS；Typecheck/build `154130048679` CANCELLED；Changed admin page standard `154130048844` CANCELLED；AI Dev isolation `154130778286` CANCELLED；AI Studio/video `154130778439` CANCELLED。该 run 不构成最新提交验收。
- 本轮未启动重复 workflow；生产 MENU/BUTTON 双向审计仍 NOT_VERIFIED，未推断 menuId、未写生产权限。


## 第51轮：默认导入追踪 CI 失败定位与二次修复

- Workflow `50002158679` 的 Admin page standard unit tests Job `154130941147` 实际失败；日志 TAP：`tests=140, pass=139, fail=1, cancelled=0, skipped=0`。
- 唯一失败为默认导入回归测试（测试文件第719行）：读取 `importedApiEvidence[0].path` 时 undefined。
- 追踪确认两层缺陷：上层 `collectImportedApiEvidenceForExpression()` 仅识别 named imports，未把 default import 符号传给下层；补充后又发现具名 default export function 的 AST 函数名会再次命中自身声明，递归提前返回并跳过函数体 endpoint。
- 修复提交：`9dc68c5a433f276434d82a71eb8347ddd63b51eb`（上层 default import 绑定收集）；`3bff61f9a2048a6ab452fb437a9411da52b01a7e`（避免 default function 自递归跳过函数体）。
- Workflow `50002692348`（对应前一修复提交）当时 Typecheck/build Job `154132758821` IN_PROGRESS；Admin page standard unit tests Job `154132759271` CANCELLED；Changed admin page standard Job `154132759660` CANCELLED。该 run 未构成完整验收。
- 最新提交触发 workflow `50002781996`，读取时尚无 jobs（pending）；最新修复尚未验收。没有手动 rerun/dispatch。
- 生产租户快照仍未取得；MENU/BUTTON 双向生产核验 NOT_VERIFIED，不推断 menuId，不写生产权限。


## 第52轮：namespace import API 追踪扩展与 PR 恢复

- 发现 PR #558 在继续修改期间已处于 CLOSED 且未合并；为保持验收链连续，已重新打开并维持 Draft。当前 PR head：`d9ff5b6216c1e57635a356401ba382ef04548aa0`。
- 继续扩展 `collectImportedApiEvidence`：识别 `import * as userApi` 与成员调用 `userApi.saveUser`，以成员导出名追踪到 API 模块 endpoint。
- 上层 `collectImportedApiEvidenceForExpression` 同步建立 namespace import 索引，识别 property-access 表达式；下层 collector 对 namespace 成员映射导出名。没有把整个 namespace 对象当作函数调用。
- 新增 namespace import 回归测试，断言 `userApi.saveUser` 追踪到 `/system/user/save`，并保留 `CROSS_FILE_API_WRAPPER_ENDPOINT` 类型。
- 本轮代码提交：`3d3cb1a6694297c4c315d9fc995a9ca803588523`、`5b286f576847908c3f79c2cd8b599981f16043ce`、`2e6187795ccfb39499b945d9ad740e61240b254a`、测试 `4acb6636d0316232bc2a59cb3200125d6c7f3cc7`、上层 namespace 索引补齐 `d9ff5b6216c1e57635a356401ba382ef04548aa0`。
- Workflow `50002781996` 对应先前 head `3bff61f9a2048a6ab452fb437a9411da52b01a7e`：Typecheck/build Job `154133133619` IN_PROGRESS（typecheck step success，full repository lint audit in progress）；Changed admin page standard `154133134063` QUEUED；Admin page standard unit tests `154133134291` QUEUED。最新 PR head `d9ff5b6...` 尚未发现对应 CI run；故 namespace 测试 NOT_RUN/NOT_VERIFIED。
- 旧测试失败仍记录为 139/140 pass、1 fail；后续修复尚未取得最新 HEAD 的验收结果。PR 当前 OPEN + DRAFT，未合并。
- 真实租户 MENU/BUTTON 核验仍 NOT_VERIFIED；未推断 menuId，未修改生产授权数据。


## 第53轮：管理页门禁嵌套上下文治理（独立 PR #559）

- 新建 Draft PR #559：`https://github.com/jake1012wj/onevue-admin/pull/559`，分支 `fix/admin-page-standard-nested-context-20261217`。
- 变更 `tools/check-admin-page-standard.mjs`：门禁识别 Modal、Drawer、Descriptions、DescriptionList、Detail、DetailView、DetailPanel、RecordDetail、TabPane、TabsPane 等明确展示容器；其内部嵌套表格不再计为路由主内容 CRUD 列表。未知容器保持严格检查，不通过大范围豁免规避门禁。
- 主内容区 AdminListPage 与弹窗只读表格共存时，不再误报直接表格绕行；主内容区独立 Table 仍会触发门禁。
- 新增测试覆盖 Modal、Drawer、Descriptions、DetailPanel、Tabs.TabPane；主列表+弹窗表格；主列表+独立底层表格。
- PR #559 head `26f180f67ea8c096177cbd887646bf431b6458f6`。Workflow `50003326017` 已触发，Jobs：Typecheck/build `154134660864` QUEUED；Changed admin page standard `154134661234` QUEUED；Admin page standard unit tests `154134661290` QUEUED。新测试尚未执行，NOT_VERIFIED。
- PR #558 最新 head `d9ff5b6216c1e57635a356401ba382ef04548aa0` 已重新打开并保持 Draft；但尚未发现该 head 对应的 pull_request workflow。前序 run `50002781996` 中 Typecheck/build Job `154133133619` SUCCESS（针对前一代码状态）；Changed standard `154133134063` IN_PROGRESS；unit tests `154133134291` QUEUED；AI Dev / AI Studio E2E `154134094330` / `154134094303` QUEUED。不能将这些结果等同最新 namespace import HEAD 的验收。
- 历史生产权限限制保持：真实租户 MENU/BUTTON 双向核验 NOT_VERIFIED，不猜测 menuId，不写生产权限。


## 第54轮：修复 namespace import 根符号解析缺陷

- 复核 PR #558 最新代码时发现 namespace 成员解析中根标识符取值错误：对 `userApi.saveUser` 应取 `expression.expression.text`，此前误引用不存在的 `expression.importedSymbol`。
- 已修复 `tools/authz-frontend-source-inventory.mjs`，提交 `8d899e33d04a507a0ea45ab1f58e6794f8e9ae1d`。
- 该修复属于代码静态检查发现，尚未执行本地专项测试；最新提交暂无可见 pull_request workflow run，故 namespace import 回归仍 NOT_VERIFIED。
- PR #558 保持 OPEN + DRAFT；PR #559 的 workflow `50003326017` 三个 jobs 仍 QUEUED，未重复触发。
- PR #558 前一 workflow `50002781996`：Typecheck/build SUCCESS、Changed admin page standard SUCCESS，但 Admin page standard unit tests 和 AI Studio / AI Dev E2E 仍 QUEUED。不得把部分成功写成整体验收通过。


## 第55轮：双 PR 验收状态复核与历史记录补齐

- PR #558（权限扫描器跨文件 API 追踪）保持 OPEN + DRAFT，最新 HEAD 为 `8d899e33d04a507a0ea45ab1f58e6794f8e9ae1d`。对该 SHA 查询 pull_request workflow runs 返回空数组；因此最新 namespace import 根符号修复没有对应 CI 证据，专项回归仍 NOT_VERIFIED。
- PR #558 前序 workflow `50002781996` 的 Typecheck/build Job `154133133619` 与 Changed admin page standard Job `154133134063` 均 SUCCESS，但它们针对旧于当前 HEAD 的代码。Admin page standard unit tests Job `154133134291` 的测试步骤已完成 SUCCESS，清理步骤仍 IN_PROGRESS，Job 最终结论尚未完成；TAP 数量未在本轮取得，不能据此记录测试总数或整 Job PASS。AI Studio/video E2E `154134094303` 与 AI Dev isolation E2E `154134094330` 仍 QUEUED。
- PR #559（管理页门禁嵌套展示上下文）保持 OPEN + DRAFT，HEAD `26f180f67ea8c096177cbd887646bf431b6458f6`。Workflow `50003326017` 的 Typecheck/build Job `154134660864`、Changed admin page standard Job `154134661234`、Admin page standard unit tests Job `154134661290` 全部 QUEUED；未重复派发 CI。
- 本轮只复核 GitHub 状态并补齐历史，没有声称本地测试已执行，没有合并 PR，也没有修改真实 MENU/BUTTON 数据。
- 生产租户 snapshot 尚未取得；菜单操作 → BUTTON/MENU 与 BUTTON → 页面操作/API 的双向生产核验仍 NOT_VERIFIED。禁止根据路由、名称或权限码推断 menuId。


## 第55轮补充：旧 HEAD 单测 Job 完成与 AI Dev E2E 启动

后续轮询取得状态变化，补充更正第55轮快照：
- PR #558 前序 workflow `50002781996` 的 Admin page standard unit tests Job `154133134291` 已 completed / SUCCESS；其步骤 7（Run guard unit tests）SUCCESS，步骤 8（Inventory all admin pages，非阻断迁移报告）SUCCESS，步骤 9（Preserve guard unit diagnostics）SUCCESS。该 Job 针对旧于当前 PR HEAD `8d899e33d04a507a0ea45ab1f58e6794f8e9ae1d` 的提交，不能作为最新 namespace 修复的 CI 验收。当前未取得 TAP 数量。
- 同一旧 workflow 的 Authenticated AI Development Workbench isolation E2E Job `154134094330` 已由 QUEUED 进入 IN_PROGRESS，但目前只有 Set up job 步骤 IN_PROGRESS，测试尚未开始；AI Studio/video E2E Job `154134094303` 仍 QUEUED。
- PR #559 workflow `50003326017` 的三个 Job 仍 QUEUED；没有重复触发。


## 第56轮：最新 HEAD CI 缺口确认与认证 E2E 启动追踪

- PR #558 当前仍 OPEN + DRAFT，HEAD `8d899e33d04a507a0ea45ab1f58e6794f8e9ae1d`。对该 SHA 分别查询 `pull_request` 与 `push` workflow runs 均返回空数组；最新 namespace import 修复没有对应 CI run，不能标记验收通过。
- PR #558 旧 workflow `50002781996`：Typecheck/build Job `154133133619` SUCCESS；Changed admin page standard Job `154133134063` SUCCESS；Admin page standard unit tests Job `154133134291` SUCCESS。以上均为旧于当前 HEAD 的代码。
- 同一 workflow 的 AI Dev isolation E2E Job `154134094330` 已执行环境配置、凭据存在性检查、依赖安装和 Chromium 安装；当前 step 9 `Start PR frontend for AI Dev isolation` IN_PROGRESS，step 10–17 尚未执行。没有记录或输出凭据内容。AI Studio/video E2E Job `154134094303` 仍 QUEUED。
- PR #559 仍 OPEN + DRAFT，HEAD `26f180f67ea8c096177cbd887646bf431b6458f6`；Workflow `50003326017` 三个 Job `154134660864`、`154134661234`、`154134661290` 仍 QUEUED。
- 静态审查 PR #558 当前 patch：namespace import 仅识别直接成员属性访问，跨 barrel re-export、多层重导出、namespace 链式属性等尚未证明；这些保持 REVIEW/未覆盖，不提升为已追踪 endpoint。PR #559 明确排除的展示容器仅限白名单，未知容器保持严格检查。
- 本轮未新增代码提交、未触发重复 CI、未合并 PR。生产租户快照仍不可用，生产 MENU/BUTTON 双向核验 NOT_VERIFIED；不推断 menuId，不修改生产授权记录。


## 第57轮：AI Dev 认证 E2E 暴露两项失败，等待日志证据

- PR #558 仍 OPEN + DRAFT，HEAD `8d899e33d04a507a0ea45ab1f58e6794f8e9ae1d`，该 HEAD 仍无 pull_request 或 push workflow run。最新 namespace import 变更 NOT_VERIFIED。
- 旧 workflow `50002781996` 的 AI Dev isolation E2E Job `154134094330` 已进入测试执行：步骤 1–10（初始化、配置存在性检查、依赖/浏览器安装、启动前端、登录页预检）SUCCESS；step 11 `Run AI Dev navigation, configuration and MCP grant E2E` FAILURE；step 12 `Run AI Dev requirement analysis review E2E` FAILURE；step 13 `Run AI Dev proposal/request race E2E` 当时 IN_PROGRESS。Job 尚未完成，不能写最终 Job 结论。
- 拉取 Job `154134094330` 日志返回 GitHub BlobNotFound HTTP 404，失败断言/堆栈不可读；当前失败根因 NOT_VERIFIED。不得猜测为权限、登录或代码问题，不放宽 E2E 断言。
- AI Studio/video Job `154134094303` 仍 QUEUED。PR #559 Workflow `50003326017` 三个 Job 仍 QUEUED，未重复触发。
- 本轮无源代码修改、无 CI 重复派发、无 PR 合并。生产租户 MENU/BUTTON 双向核验仍 NOT_VERIFIED；未推断 menuId、未写生产授权。


## 第58轮：AI Dev E2E 完整日志取证与执行版本校准

- 已下载并读取 Job `154134094330` 完整日志（54,345 字符）。该 Job 最终 FAILURE；step 11、12 各有失败，step 13 proposal/request race SUCCESS（16 项用例均完成）；清理步骤 SUCCESS。
- 关键版本校准：Workflow `50002781996` 实际 head_sha 为 `3bff61f9a2048a6ab452fb437a9411da52b01a7e`，而 PR #558 当前 HEAD 已推进至 `8d899e33d04a507a0ea45ab1f58e6794f8e9ae1d`。因此这些 E2E 结果是旧执行 SHA 的证据，不能作为最新 PR HEAD 的验收结论，也不能误记到最新 namespace import 修改上。
- API flow 失败：`e2e/ai-dev-workbench-api-flow.spec.ts:88`，GET runtime-config-snapshot 响应 `ok() === false`；日志没有保留 HTTP status/body，trace/error-context 未能从日志获取。具体是路由/权限/服务端异常仍 NOT_VERIFIED。
- 菜单失败：`e2e/ai-dev-workbench-menu.spec.ts:72`，AI configuration children 实际比期望多一项 `/ai/configuration/provider-network-policy`。这是明确的契约差异；需要对照真实菜单配置来源和页面功能决定是补齐验收期望还是纠正错误挂载，不能直接删菜单节点或放宽断言。
- 需求分析失败：`e2e/ai-dev-requirement-analysis-flow.spec.ts:157`，`initial requirement analysis` 返回 HTTP 500，响应 code=5000、msgCode=MESSAGE-SYS-ERROR、message=系统异常，traceId 未提供。需追踪后端异常与容器到模型 provider 调用链；不能把此项归因于凭据/模型地址而无证据。
- Artifact 上传步骤因 GitHub Actions artifact storage quota hit 而失败，尽管证据收集/清理步骤完成；本次 run 没有可下载的 artifacts。保留在日志里的 Playwright trace 路径只是 Runner 本地路径，不代表已上传。
- PR #558 当前 HEAD `8d899e33d04a507a0ea45ab1f58e6794f8e9ae1d`；该旧 workflow head SHA `3bff61f9a2048a6ab452fb437a9411da52b01a7e`，不可替代最新 HEAD 的 CI。PR #559 三个 Job `154134660864`、`154134661234`、`154134661290` 仍 QUEUED；AI Studio/video Job `154134094303` 仍 QUEUED，未重复触发。
- 本轮未修改源代码、未合并 PR、未触碰生产权限。菜单额外节点的归属、snapshot HTTP 失败根因、需求分析 500 根因仍待进一步证据。


## 第59轮：管理页门禁全量步骤通过、认证 E2E 队列与 HEAD 差异复核

- PR #559 workflow `50003326017`，HEAD `26f180f67ea8c096177cbd887646bf431b6458f6`。Typecheck and build Job `154134660864` 的依赖安装、项目引用类型检查、全仓 lint、变更文件 ESLint、门禁脚本语法、门禁单测、菜单树单次加载契约、BFF session expiry 契约、管理页标准执行、Vite build、诊断保留等步骤均已 SUCCESS；Job 在本次轮询时仍停留于 Complete job / IN_PROGRESS，不能写最终 Job SUCCESS。Changed admin page standard Job `154134661234` 与 Admin page standard unit tests Job `154134661290` 仍 QUEUED。Workflow API 仍返回 status=queued、conclusion=null。
- PR #559 保持 OPEN + DRAFT；没有合并。已验证的是 Job 内列出的步骤，不将 workflow 或尚未完成的 Job 整体记为 PASS。
- PR #558 旧 workflow `50002781996` 的 Typecheck/build Job `154133133619`、Changed admin page standard Job `154133134063`、Admin page standard unit tests Job `154133134291` 均最终 completed / SUCCESS；但该 workflow head SHA 是旧版本 `3bff61f9a2048a6ab452fb437a9411da52b01a7e`，不是 PR 当前 HEAD `8d899e33d04a507a0ea45ab1f58e6794f8e9ae1d`。因此只能记录为旧 SHA 的通过证据。
- 同一旧 workflow 的 AI Dev isolation E2E Job `154134094330` 最终 FAILURE（两项流程测试失败、一项 proposal/request race 测试成功，16 项）；AI Studio/video E2E Job `154134094303` 仍 QUEUED。AI Dev 三个失败/差异线索及 artifact quota 问题按第58轮继续追踪。
- 对 PR #558 当前 HEAD `8d899e33d04a507a0ea45ab1f58e6794f8e9ae1d` 的 commit status 返回 pending、total_count=0；check-runs total_count=0；pull_request 与 push 两类 commit workflow 查询均无记录。仓库 Actions 最近运行列表中，PR #558 的最近 workflow 仍是旧 SHA 的 `50002781996`。原因尚未证实，不能声称最新 HEAD 已验收，也不通过空提交制造运行记录。
- 本轮未修改业务代码、未触发重复 CI、未合并 PR。生产租户菜单快照仍未取得；生产 MENU/BUTTON 双向核验 NOT_VERIFIED，不根据路由、名称或权限码推断 menuId，不修改生产授权数据。


## 第60轮：历史主线失败分层取证与 AI Studio / AI Dev E2E 失败证据补全

- 重新检查主线 push workflow `49991295033`（head SHA `0bcb2b77a61fa43e899602d602f05ce4428e9007`）及此前失败分支 workflow `49990856871`（分支 `fix/menu-page-embed-policy-summary-20261217`）。主线该次普通构建 Job `154095332504`、变更页面门禁 Job `154095332379`、门禁单测 Job `154095332020` 均 SUCCESS；但认证 AI Studio/video E2E Job `154111781067` 与 AI Dev isolation E2E Job `154111781276` 均 FAILURE。说明不能因静态检查通过就宣称 AI 模块验收通过。
- 主线 AI Dev isolation Job `154111781276`：导航/配置/MCP E2E 两项失败，其中日志明确记录 AI 配置子菜单实际多出 `/ai/configuration/provider-network-policy`；需求分析测试 initial requirement analysis 返回 HTTP 500，响应 code=5000、msgCode=MESSAGE-SYS-ERROR、traceId=null；proposal/request race 测试 15 passed、1 skipped。Artifact 上传因 GitHub Actions storage quota hit 失败，trace 未形成可下载 artifact。以上均是 SHA `0bcb2b77...` 的证据，不能自动归因到 PR #558 最新 HEAD。
- 主线 AI Studio/video Job `154111781067` 失败项包含历史工作流恢复、视频末帧续写、AI Studio 主流程、AI 配置菜单/页面隔离、快速 T2I/I2I、图像编辑 round-trip、Wan scheduler/precision。日志可见的具体现象包括：历史恢复相关 sessionStorage readback/cleanup 失败时目标元素不可见；视频交互 locator.click 超时；T2I/I2I 测试引用的 `/tmp/e2e_ref.png`、`/tmp/e2e_inpaint.png` 文件缺失；部分请求等待 30 秒超时；断言期望 `AI_STUDIO_INPUT_ASSET_UNAVAILABLE` 但实际返回不匹配；部分页面元素不可见；Wan 任务状态按钮 enabled/disabled 与断言不一致。以上是失败症状，不等于已确认根因。视频 segment live refresh recovery 与 RUNNING 状态下失败 segment retry 两项通过。
- 前序失败分支 workflow `49990856871` 的 admin page standard unit tests Job `154094121817` 失败，测试报告为 131 tests / 127 pass / 4 fail：MenuPage FormDialog submit 被归类为 `DIRECT_ACTION_OR_UNRESOLVED_REVIEW` 而期望 `FORM_SUBMIT_TRIGGER_REVIEW`；MenuPage AST 清单定位不一致；数据权限分离测试误把 `dataPolicySummary` 文本匹配到错误上下文。随后主线 workflow `49991295033` 同类门禁单测 Job `154095332020` 已 SUCCESS，因此该失败属于此前分支快照，不能直接称为当前主线仍失败；但应保留为 scanner regression 历史并确认后续修复证据。
- 当前 PR #559 workflow `50003326017` 最新复核仍只有 Typecheck/build Job `154134660864` SUCCESS；Changed admin page standard `154134661234`、Admin page standard unit tests `154134661290`、AI Studio/video E2E `154140367704`、AI Dev isolation E2E `154140367714` 均 QUEUED，workflow 状态仍 queued。不得重复派发。
- PR #558 最新 HEAD `8d899e33d04a507a0ea45ab1f58e6794f8e9ae1d` 的最新对应 CI 仍未建立；旧 SHA E2E 结果不代表当前 HEAD。
- 本轮补齐历史 workflow 失败日志证据；未修改业务代码、未合并 PR、未修改生产 MENU/BUTTON。生产租户 snapshot 与 MENU/BUTTON 双向挂载核验仍 NOT_VERIFIED；继续禁止推断 menuId。


## 第61轮：CI 触发配置排除项与 AI Studio fixture 顺序根因定位

- 再次轮询 PR #559 workflow `50003326017`：Typecheck/build Job `154134660864` SUCCESS；Changed admin page standard `154134661234`、Admin page standard unit tests `154134661290`、AI Studio/video E2E `154140367704`、AI Dev isolation E2E `154140367714` 仍 QUEUED。没有重复派发。
- 检查 `main:.github/workflows/frontend-ci.yml`：文件明确配置 `on.pull_request`、`on.push.branches: [main]`、`workflow_dispatch`；未发现 PR #558 最新 SHA 无匹配 workflow 的原因。该发现只排除“workflow 文件完全没有 pull_request 触发器”，不能据此断定事件被过滤/跳过；仍需 GitHub event/commit 状态侧证。
- 新定位 AI Studio fixture 的顺序问题：同一 workflow 的 AI Studio job 中，`Run authenticated quick T2I and I2I sampler E2E`（run-9）先于 `Prepare AI Studio image editor upload fixtures` 执行；后者才写入 `/tmp/e2e_ref.png`、`/tmp/e2e_inpaint.png`、`/tmp/e2e_inpaint_mask.png`。因此 run-9 内出现 `ENOENT /tmp/e2e_ref.png`、`ENOENT /tmp/e2e_inpaint.png` 的直接原因是 workflow 在生成 fixture 前先运行依赖这些路径的测试（基于 YAML 执行顺序与日志中的 ENOENT）；不是模型服务或认证凭据问题。应将 fixture 准备步骤移到 run-9 之前，或让依赖测试独立准备 fixture。当前尚未提交此修复。
- 其它 AI Studio 失败（locator 不可见、按钮状态断言不符、请求超时、输入资产错误码不符）不能由 fixture 顺序一并解释，仍需逐项 trace / 请求响应证据。
- PR #558 最新 HEAD `8d899e33d04a507a0ea45ab1f58e6794f8e9ae1d` 的 pull_request 与 push 两类 commit workflow runs 查询仍为空；workflow YAML 有 pull_request 触发器，但未确认实际事件为何未建立 run。保持不触发空提交。
- 本轮只完成配置与日志取证；未改业务代码、未合并 PR、未修改生产授权。生产租户 MENU/BUTTON 双向核验仍 NOT_VERIFIED。


## 第62轮：AI Studio E2E fixture 顺序修复 PR

- 根据第61轮已证实的 workflow 顺序问题，创建 Draft PR #560：`https://github.com/jake1012wj/onevue-admin/pull/560`。
- 分支：`fix/ai-studio-e2e-fixture-order-20261217`；HEAD：`c158227dc723d3d6a612cd6b40553bf8d1354f3f`。
- 仅调整 `.github/workflows/frontend-ci.yml` 中步骤顺序：将 `Prepare AI Studio image editor upload fixtures` 前移到 quick T2I/I2I sampler 与 image editor round-trip 之前；不修改测试断言、模型配置、认证配置或业务代码。
- 变更依据：原 workflow 中 run-9 quick T2I/I2I sampler 先于 fixture 创建；失败日志显示 `/tmp/e2e_ref.png` 与 `/tmp/e2e_inpaint.png` ENOENT。调整后 fixture 步骤在两个依赖测试前。
- PR #560 workflow `50005713584` 已创建，当前 QUEUED。Jobs：Changed admin page standard `154142608982` QUEUED；Typecheck/build `154142609377` QUEUED；Admin page standard unit tests `154142609427` QUEUED。尚无 PASS 结果。
- PR #559 旧 workflow `50003326017` 此前核验为 build SUCCESS，其余 4 Jobs QUEUED；本轮未重复触发。
- PR #558 最新 HEAD 仍无 pull_request / push workflow runs；原因未证实。
- 未合并 PR #560；生产 MENU/BUTTON 审计仍 NOT_VERIFIED；未修改任何生产权限。


## 第63轮：排队验收复核与 PR #558 状态缺口复核

- PR #560 workflow `50005713584` 再次轮询：3 个 Jobs（`154142608982`、`154142609377`、`154142609427`）仍全部 QUEUED；没有新增 SUCCESS/FAILURE 证据，未重复触发。
- PR #559 workflow `50003326017`：Typecheck/build Job `154134660864` 为 SUCCESS；其余 `154134661234`、`154134661290`、`154140367704`、`154140367714` 仍 QUEUED。未重复触发。
- PR #558 HEAD `8d899e33d04a507a0ea45ab1f58e6794f8e9ae1d`：再次查询 pull_request 与 push workflow runs 均为空，combined commit statuses 亦为空数组。确认当前可见 GitHub API 状态仍无 CI/status；根因（事件未投递、应用过滤、权限/检查配置或其他原因）仍 NOT_VERIFIED，不能擅自补空提交或制造 CI。
- 本轮没有新测试结果，不能将排队或空状态记为通过。生产权限数据未改，PR #558/#559/#560 均不合并。


## 第64轮：发现 PR #558 / #559 已在 GitHub 合并（合并来源未确认）

- 本轮重新读取 PR 元数据，发现状态与第63轮记录不同：
  - PR #558 已 merged，时间 `2026-12-17T07:58:04Z`，merge commit `10c2f02123017aa5b18f161e605ed3982f0264a3`；原 HEAD `8d899e33d04a507a0ea45ab1f58e6794f8e9ae1d`。
  - PR #559 已 merged，时间 `2026-12-17T07:59:07Z`，merge commit `ce9b65b93c0a4e55c32694d2ddac8d1213371740`；原 HEAD `26f180f67ea8c096177cbd887646bf431b6458f6`。
- 当前会话未执行上述合并；合并操作者/触发来源尚未取得证据，标记 NOT_VERIFIED。两个 PR 的 Draft 字段仍为 true，但 GitHub 状态为 closed+merged。
- 两个 merge commit 的 combined commit statuses 查询均为空；不能据此宣称合并前 CI 通过。PR #559 此前可见 Typecheck/build Job `154134660864` SUCCESS，另 4 个 Job 仍 QUEUED；PR #558 对应最新 HEAD 仍无 workflow runs/statuses。合并后应补做 mainline 验收。
- PR #560 仍 OPEN + DRAFT，HEAD `c158227dc723d3d6a612cd6b40553bf8d1354f3f`，base SHA `7c036e7d33b1c4b30e39c07d3552c7ddab34259e`；workflow `50005713584` 三个 Jobs 仍 QUEUED，未重复触发。
- 旧 AI Dev E2E 日志 `154134094330`：需求分析失败仅能确认请求在 87ms 返回 HTTP 500、通用错误响应 `MESSAGE-SYS-ERROR` 且 traceId 缺失；日志没有服务端异常栈、响应请求 ID或 provider 诊断，后端根因仍 NOT_VERIFIED。菜单测试确认实际 children 多出 `/ai/configuration/provider-network-policy`，不能在未确认菜单契约前删除页面或简单放宽断言。
- 未执行合并、未修改生产权限、未把无状态/排队验收写为 PASS。


## 第65轮：确认 AI Studio fixture 修复尚未进入主线

- 重新读取 `jake1012wj/onevue-admin` 的 main 分支 `.github/workflows/frontend-ci.yml`，当前仍是 quick T2I/I2I sampler（run-9）先执行、`Prepare AI Studio image editor upload fixtures` 后执行；因此主线历史 ENOENT 根因目前仍存在，不能写为已修复。
- PR #560 的 patch 已确认将 fixture 准备步骤移到 sampler 前，改动方向正确；但 PR #560 仍 OPEN + DRAFT，HEAD `c158227dc723d3d6a612cd6b40553bf8d1354f3f`，workflow `50005713584` 仍 QUEUED（三个 Jobs：Changed admin page standard、Typecheck and build、Admin page standard unit tests），没有独立验收结论。
- 对 PR #560 HEAD 查询 pull_request event 返回 workflow `50005713584`；push event 无 run。没有再次触发 CI。
- 这意味着本轮不能将 fixture 修复算作主线已修复；在 CI 结果出来前保持 PR Draft。
- PR #558/#559 已 merged 的事实不变；合并提交 statuses / 相关 workflow 查询未提供通过证据，仍需 mainline 验收。
- AI Dev HTTP 500 仍只有客户端观测的通用错误，没有服务端堆栈/traceId，后端根因 NOT_VERIFIED。


## 第66轮：AI Dev 需求分析链路源码溯源与 Runner 队列核验

- PR #560 workflow `50005713584` 的 API Run 详情确认：
  - head SHA `c158227dc723d3d6a612cd6b40553bf8d1354f3f`，event=pull_request，status=QUEUED。
  - 触发时间 `2026-12-17T07:59:57Z`，未进入执行。
  - 主线 merge #559 push workflow `50005595027`，head SHA `7c036e7d33b1c4b30e39c07d3552c7ddab34259e`，同样 QUEUED。
  - 两个 run 的 Jobs 都包含 Typecheck/build、Changed admin page standard、Admin page standard unit tests，均 QUEUED。当前证据不足以判定 Runner 离线；workflow 使用 self-hosted 标签 `onevue-mac`，两项任务处于等待执行状态。
  - workflow concurrency group 为 `frontend-ci-${{ github.ref }}`，不同 ref 不共享同一 concurrency group；不能简单归因为两个分支相互取消。
- 主线 `.github/workflows/frontend-ci.yml` 的 fixture 顺序仍是 sampler 在前、fixture preparation 在后；PR #560 patch 则是先准备 fixture，再运行 sampler。PR 修复尚未进入 main。
- 对后端 main 源码进行需求分析调用链溯源：
  - `TaskController.analyzeRequirements` → `TaskStageAnalysisService.analyzeRequirements`。
  - 先读取 tenant/user/task/project，再并行读取任务创建时的 runtime config snapshot 与 `REQUIREMENT_ANALYSIS` route。
  - `TaskRuntimeConfigSnapshotController` 的 GET `/ai-dev/v1/tasks/{taskId}/runtime-config-snapshot` → `TaskRuntimeConfigSnapshotService.find`；无 snapshot 返回 404，snapshot JSON/版本不合法返回 500。
  - `TaskService.create` 在同一 SQL CTE 创建 task 时插入 `ai_dev_task_runtime_config_snapshot`，snapshot version=4，包含 stageRoutes / agentProfiles / MCP / plugins / vectorStores 等数据。
  - 分析执行继续通过 `StageAwareAiRuntime.inferenceForResolvedTask` → `AiRuntime.inference`，然后解析输出 JSON 并写入 `ai_dev_task_stage_analysis`。
- 这条源码链路为下一步诊断缩小范围，但历史 E2E 的 HTTP 500 仍缺真实 taskId、响应体/traceId、后端服务日志和 SQL 错误上下文；不能仅凭源码推断为 snapshot 缺失、SQL 函数问题或模型 Provider 问题。根因保持 NOT_VERIFIED。
- PR #558/#559 merge commits 的 check-runs 仍为 total_count=0；main push workflow 目前 QUEUED，不能写为通过。没有重复触发 CI，没有修改生产授权数据。


## 第67轮：AI Dev Agent Profile Provider 快照缺口修复

- 源码根因链（已确认代码行为，不等同于历史 HTTP 500 根因已确认）：
  - `TaskAgentProfileBinding.resolve()` 原先用 Agent Profile 的 `modelRoute` 覆盖阶段路由，但构造 `RuntimeConfig` 时未传入 `providerId/providerVersion`。
  - `StageAwareAiRuntime.toRequest()` 将缺失值写入 `providerConfigId=MISSING`、`providerConfigVersion=MISSING`。
  - `PlatformAiRuntime.resolveProviderForInference()` 对带 `stageCode` 的任务请求明确拒绝缺失 Provider 身份/版本并返回 CONFLICT。
  - 该缺口在 Agent Profile 使用独立 modelRoute 时可确定触发；是否对应历史 E2E 500 仍需真实失败 taskId、响应体和后端日志验证。
- 新建后端 Draft PR #2012：`https://github.com/jake1012wj/onevue-webflux/pull/2012`
  - Branch `fix/ai-dev-agent-profile-provider-snapshot-20261217`
  - HEAD `e1f3b2de4f77f3cb21cd1c16676e13ace445a77d`
  - Base main `95714da0afdbdcaf0f33c74d2287435d1e693038`
  - 5 个文件、151 additions、2 deletions；PR 保持 Draft、未合并。
  - TaskService 创建任务快照时增加 Agent Profile 对应 Provider ID/version。
  - TaskAgentProfileBinding 恢复 Profile Provider 身份；旧快照仅在 Profile route 与 stage route 一致时沿用 stage Provider；独立路由缺少 Provider 元数据时明确冲突。
  - TaskRuntimeConfigSnapshotService 校验可选 Provider 身份/版本必须成对且有效。
  - 增加绑定和快照验证单元测试。
- 后端 PR #2012 workflow `50007702957`，head SHA 精确匹配 `e1f3b2de4f77f3cb21cd1c16676e13ace445a77d`：
  - Alert adapter security smoke Job `154149195040` SUCCESS。
  - Unit tests Job `154149195531` IN_PROGRESS（最新步骤仍在 Set up job）。
  - PostgreSQL integration tests Job `154149195704` QUEUED。
  - 整体尚未完成，不得标记 PASS。
- 前端 PR #560 workflow `50005713584`：3 个 Jobs 仍 QUEUED；main push workflow `50005595027`：3 个 Jobs 仍 QUEUED。未重复触发 CI。
- PR #560 HEAD `c158227dc723d3d6a612cd6b40553bf8d1354f3f` 仍 OPEN + DRAFT；主线 workflow 的 fixture prep 仍在 sampler 后，修复尚未进入 main。
- 本轮没有执行合并，没有修改生产授权数据；历史 E2E 500 仍 NOT_VERIFIED。


### 第67轮补充：后端 CI 已进入实际单元测试步骤

- Run `50007702957` 的 Unit tests Job `154149195531` 已完成 Runner setup、checkout、权限源码清单回归、AI domain boundary 检查、Maven 模块检查、Runner diagnostics 和 Java setup。
- 最新步骤 `Run unit tests` 为 IN_PROGRESS；不是 PASS。
- PostgreSQL integration Job `154149195704` 仍 QUEUED。
- 这证明至少一个 `onevue-mac` Runner 已接收并执行后端 Job；前端 #560 和 main 的 queued 状态不能简单归因为所有 Runner 离线。前端队列的具体等待原因仍未取得证据。
- 由于后端验收仍在运行，本轮不追加新 commit，不重复触发 PR CI，以免同一修复产生并发验收资源浪费。


### 第68轮：PR #2012 单元测试通过，PostgreSQL 集成测试执行中

- 后端 Run `50007702957` 仍对应精确 HEAD `e1f3b2de4f77f3cb21cd1c16676e13ace445a77d`。
- Unit tests Job `154149195531` 已完成，结论 SUCCESS；其中 Run unit tests、OneVue model Agent tests、WAL retention regression 步骤均 SUCCESS。
- Alert adapter security smoke Job `154149195040` SUCCESS。
- PostgreSQL integration tests Job `154149195704` 已从 QUEUED 进入 IN_PROGRESS；当前只看到 Set up job，尚未运行集成测试命令，不能标记 PASS。
- 核验 Provider pin SQL 函数已存在于 main 的 `onevue-system/src/main/resources/db/migration/V271__ai_provider_runtime_pin_functions.sql`：`ai_provider_runtime_id(tenant_id, provider_key)` 和 `ai_provider_runtime_version(tenant_id, provider_key)`，因此 PR #2012 在 TaskService 快照 SQL 中调用的函数名有 migration 定义依据。
- 重新检查 PR #2012 的 5 个文件：绑定测试覆盖 Profile route override、旧快照同路由兼容、旧快照独立路由缺 Provider 时 fail-closed；snapshot validator 覆盖 providerId/providerVersion 成对校验。尚未由测试结果证明 PostgreSQL CTE 的新增字段写入成功，等待集成 Job。
- 前端 PR #560 Run `50005713584` 的三个 Jobs 仍 QUEUED；main push Run `50005595027` 的三个 Jobs 仍 QUEUED。未重复触发。
- PR #2012 与 #560 均保持 OPEN + DRAFT；没有合并、没有改动生产授权数据。


### 第68轮补充：PostgreSQL 集成环境已启动，进入空库检查

- PostgreSQL integration Job `154149195704` 已完成 Runner setup、checkout、PostgreSQL suite coverage gate regression、coverage verify、Runner/Docker diagnostics、Compose 清理、依赖启动、动态端口导出、file storage fixture、Java setup。
- 当前步骤 `Verify the CI database is empty` 为 IN_PROGRESS；尚未初始化 schema，尚未执行 Flyway upgrade/empty IT 或 AI Dev PostgreSQL suites。
- 后续待执行 suites 中包含 AI Dev snapshot lease/parent admission、acceptance receipt、MCP/Plugin/Vector registry、task/workspace lifecycle 等；当前均 pending。
- 因此 PR #2012 的 PostgreSQL 验收仍 IN_PROGRESS，不能据此声称本次 Provider 快照 SQL 已被 PostgreSQL 测试覆盖通过。
- 前端 PR #560 与主线 push workflow 仍各 3 Jobs QUEUED。


### 第69轮：PostgreSQL RBAC 集成测试继续推进

- 后端 Run `50007702957` / PR #2012 精确 HEAD `e1f3b2de4f77f3cb21cd1c16676e13ace445a77d` 仍 IN_PROGRESS。
- PostgreSQL Job `154149195704` 中，Flyway empty/upgrade IT、Ollama model lifecycle、Auth persistence/MFA concurrency、Tenant role isolation、PostgreSQL routing、RBAC 用户授权、RBAC 角色授权与认证版本 Outbox 同事务测试均 SUCCESS。
- 当前正在执行 `RBAC AdminService 授权写入与 Outbox 原子性 PostgreSQL 集成测试`；后续 RBAC 历史权限挂载、菜单树双连接锁、机构授权、菜单与数据适配器、Scoped 授权策略等仍 pending。
- AI Dev snapshot lease/parent admission、acceptance receipt、MCP/Plugin/Vector registry、task/workspace lifecycle、patch approval 等专项仍 pending。故 Provider 快照 SQL 专项尚未完成。
- 前端 PR #560 Run `50005713584` 与 main push Run `50005595027` 各三个 Jobs 仍 QUEUED；没有重复触发。
- PR #2012/#560 保持 OPEN + DRAFT；不合并、不更改生产数据。
