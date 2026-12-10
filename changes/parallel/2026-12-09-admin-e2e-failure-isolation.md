# 2026-12-09 Admin 主干 E2E 失败定位与并行验收状态更新

## 精确基线

- Admin main：`acd38e9ee7ffc7919cca549dc2d265f8c39784c2`
- Admin main push Run：`48280197524`
- Backend main：`06048f39069010dc6837cae4c49b82ba0662b4d4`
- Backend main push Run：`48301381578`
- Ops main：`b2d02b6b4fb8e863dc38bf25f30eb55c3b8ea3f6`
- Ops main push Run：`48290493115`

## Admin Run #48280197524：拆分 Job 结果

PASS：
- Changed admin page standard
- Admin page standard unit tests
- Typecheck and build（包含 Full repository lint audit、Build Vite application）

FAIL：
- Authenticated AI Studio and video E2E
- Authenticated AI Development Workbench isolation E2E

### AI Chat E2E 的可复现失败点

Job：`148233075491`，Runner：`onevue-mac`，机器：`Daveys-Mac-mini`。

失败用例：
`e2e/ai-chat-per-conversation-model-picker.spec.ts:16`

失败位置：
`e2e/ai-chat-per-conversation-model-picker.spec.ts:120`

实际错误：
- Playwright Test timeout 120000ms。
- 等待 `.ant-select-item-option-content` 中包含 `Local Ollama · qwen3.5:latest` 的选项。
- 页面本身已成功打开 AI Assistant，picker 可见；失败发生在动态 Provider 模型选项未被选择器渲染/匹配到的阶段。
- 后续测试因该步骤失败被跳过；视频 segment retry 独立步骤随后 PASS（不能抵消本 Job 的失败）。

已核对的源文件：
- `src/pages/admin/AiAssistantPage.tsx` blob `b9af6d84dabf623d82b036941e21d82f57ec92d9`
- `src/api/ai.ts` blob `d94784c6d0ef6975963a1539462797e21329f456`
- `e2e/ai-chat-per-conversation-model-picker.spec.ts` blob `87e25a3455ebf27c427c64ad15269393e5e103f3`

生产代码目录拼装逻辑：Provider list -> 并发请求各 Provider models -> `setProviderModelOptions(catalogs.flat())`；选项 label 使用 `displayName · modelId`。

### 下一步定位要求（不要先加等待）

1. 在 E2E 中记录每个 mock route 的命中次数、请求 URL、响应体结构和状态码；Provider list 与 model catalog 两条请求都必须断言被调用。
2. 对模型目录使用明确的 Promise gate：先打开 picker，等待 provider list 与 catalog 请求均结束，再断言实际 option value/label。
3. 测试失败时输出 picker 当前 value、options DOM 文本、React 页面错误、console error 和相关网络请求；不要仅延长 timeout。
4. 区分以下情况：
   - route 未命中（请求路径/代理前缀/页面请求未触发）
   - provider list envelope 解析失败
   - catalog response envelope 解析失败
   - catalog 请求异常后只回退 defaultModel，导致 qwen 选项缺失
   - 选项已存在但 locator 文案不匹配
5. 生产代码继续保持 Provider catalog 异常时 defaultModel fallback，但 UI 应明确告知目录不可用；不要静默吞掉错误让用户误以为完整目录已加载。
6. 修复后 E2E 必须断言动态 qwen -> legacy model -> send 的请求体；随后切换会话和 reload 验证选择隔离与持久化。

### AI Dev E2E 失败分类

Job：`148233075548`。

- 授权管理按钮多次 120 秒超时未出现。
- 多个 proposal/task 用例无法在页面中找到创建的 task title。
- 15 failed、1 skipped。
- 当前日志表明不是简单的单个 locator 误差；需先确认 E2E fixture 创建 API 是否成功、响应是否落入测试用户/租户、导航后列表查询是否返回对应 task，再修复权限或 UI。
- 不得将所有失败简单归类为“等待不够”；保留各测试原始失败和 trace。

## Ops Run #48290493115

四个 Job FAILURE。前次读取显示 runner_id=0、runner_name 空、steps 空；本轮下载日志仍返回 BlobNotFound。标记为 CI job/log infrastructure 未执行证据，不能归因为 Python/Bash/JSON 代码失败。

## Backend Run #48301381578

本轮刷新时：
- Unit tests：IN_PROGRESS（仅 setup job step 进行中）
- PostgreSQL integration tests：QUEUED
- Alert adapter security smoke：QUEUED

这些都不是 PASS。等待该 SHA 的全部 Job 实际结束后再形成合并后验收结论。

## 本轮验收纪律

- Admin build/Typecheck/lint/页面标准单测 PASS 不等于 E2E PASS。
- AI Chat E2E 与 AI Dev E2E 的失败必须分开追踪。
- Backend QUEUED/IN_PROGRESS 不得记 PASS。
- Ops BlobNotFound 不得记成代码失败。
- 不进行未经授权的合并、部署或强推。


## 2026-12-10：Admin main 最新 Push Run #2982 失败复核

精确主线：
- Admin main HEAD：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`
- Workflow：`frontend-ci`
- Run #2982 / ID：`48383335470`
- Run conclusion：FAILURE

### 已通过的基础 Job
- Typecheck and build：SUCCESS
- Admin page standard unit tests：SUCCESS
- Changed admin page standard：SUCCESS

### 仍失败的两个认证 E2E Job

1. Authenticated AI Development Workbench isolation E2E，Job ID `148618779991`
   - 15 failed。
   - 多处失败在等待 `Proposal detail race fixture` 页面文本出现，Playwright locator 超时。
   - 失败文件：`e2e/ai-dev-proposal-request-race.spec.ts`，blob `f876fa867f9d816ae43b0a30cbeb1d9bab11be38`。
   - 当前测试通过 route mock 提供 projects/sessions/tasks/proposals；失败点说明任务标题没有进入页面 DOM。下一步必须先逐个断言 mock route 是否命中、响应是否被任务列表消费、导航后的项目/会话选择是否正确；不能先盲目延长 timeout。
   - 该 Job 另有 artifact upload 报错：GitHub Actions artifact storage quota exceeded。它是证据上传基础设施失败，不能与 15 个 Playwright 断言失败混为一谈。

2. Authenticated AI Studio and video E2E，Job ID `148618780109`
   - `e2e/ai-studio-video-segment-retry.spec.ts` 中失败片段恢复测试超时，日志定位到恢复弹窗/按钮定位交互阶段。
   - 测试源码 blob `9b4a63769a33a23a625e270713b24e0cba55432b`。
   - 下一步需从 trace/network 检查执行历史页的表格行、失败片段状态和“重试此片段”按钮是否实际渲染；不得仅增加全局 timeout。

### 证据限制
- 上述为 GitHub Actions 实际运行日志，不是本地 Runner exact-head 复验。
- 本轮未执行本地 TypeScript、ESLint、Vite build 或 Playwright。
- 未将 Run #2982 标记为 PASS；基础三个 Job PASS 不覆盖两个失败的认证 E2E Job。
- Backend main Run #9738 / ID `48461631244` 在本轮刷新时仍 pending，Jobs API 返回空数组；不可判定 Backend CI PASS/FAIL。

### 下一轮去重规则
先复用 Run #2982 的失败 trace/log，不重复运行基础 typecheck/build/standard tests，除非代码变更影响这些共享检查。优先定位两个 E2E 的数据/路由/页面状态差异；artifact quota 单独作为 CI 证据保留问题追踪。


## 2026-12-10：E2E 浏览器会话隔离范围复核（Admin #409）

Admin main `b48bb799e09e4ba4f8a2633bb5197e1ea0057d77` 的 `playwright.config.ts` blob `a68baf15ca47e65eab310f2a1bf430cf46071544`：
- 默认 chrome project 使用 Playwright 自己创建的 Desktop Chrome context，不附着用户当前浏览器。
- 目前仅 AI Configuration 有独立 auth-setup project 和 storageState 复用。
- 其他 AI Dev/AI Studio 认证 E2E 仍有 spec 自行登录；尚未完成全仓通用 auth setup 和普通用例复用。
- 尚未证明全仓静态门禁可阻止普通业务 spec 重复 login/reload/清理认证态。

因此 #409 不是“浏览器连接用户窗口”的已证实问题，而是 storageState 复用覆盖范围不足。最近 Run #2982 两组 E2E 失败分别是 AI Dev task fixture 未渲染、AI Studio segment retry locator 超时；现有日志不支持把它们归因为浏览器会话污染。

本轮已在 Admin #409 留下评论 `7573929863`。未运行本地 Playwright；状态保持未验收。


## 2026-12-10：Run #2982 Job/步骤级复核与前次结论纠正

重新读取 Admin Run #2982（`48383335470`）的 Job 列表与日志后，纠正上文对第二个 Job 的描述：

### AI Dev Job（ID `148618779991`）
Job 失败实际覆盖 17 个用例，不是只有 proposal detail fixture：
- MCP Tool Grant 三个用例都找不到“授权管理”按钮；
- Task plan/pause/cancel 多个用例找不到 `Planning transition race task`；
- TEST_DESIGN 找不到 mock project 选项；
- API flow 等待 workspace-binding GET 超时；
- 分页用例实际得到 0 行；
- 需求分析用例等待 365 秒，诊断为 `dispatched=[]`、`requestFailed=[]`，浏览器没有观察到预期模型阶段请求；
- Proposal race 用例找不到 `Proposal detail race fixture`。
这表明失败分布在页面权限/配置数据、任务 fixture/上下文、API 请求触发和模型流程动作等多个层次。应先检查请求是否发出、mock 是否命中、响应是否消费，再检查 UI，不可全部归因于 locator 或 provider 网络。

### AI Studio / AI Chat Job（ID `148618780109`）
- 首个失败步骤是 `e2e/ai-chat-per-conversation-model-picker.spec.ts`：下拉中没有 `Local Ollama · qwen3.5:latest`。
- 独立步骤 `Run failed video segment retry while execution is RUNNING E2E` 实际 SUCCESS。
- 其他后续 AI Studio/video 步骤因 workflow step 依赖被跳过；不能判为失败，也不能判为通过。
- AI Chat 选项生成链路是 `fetchAiChatProviders` → `fetchAiChatProviderModels`，由 provider displayName + modelId 构造 option label。下一步检查两个 API mock 命中、options 数组和 loading/disabled 状态，不应直接增加 timeout。

### 基础 Job
Typecheck/build、Changed admin page standard、Admin page standard unit tests 均 SUCCESS。它们不能覆盖认证 E2E 失败。

### 新追踪项
已创建 Admin Issue #435：
https://github.com/jake1012wj/onevue-admin/issues/435
标题：`[P1][E2E] 修复 Run #2982 中 AI Dev 与 AI Chat 认证用例失败`

本轮仅读取 GitHub Actions 实际 Job/日志及源码，并创建追踪 Issue；没有修改产品代码、没有运行本地 Playwright。

## 2026-12-10：AI Chat 动态模型选择 E2E 异步就绪修复候选

### 源码证据
- Admin main：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`
- 测试文件原 blob：`87e25a3455ebf27c427c64ad15269393e5e103f3`
- `AiAssistantPage` 的动态选项通过异步 `fetchAiChatProviders()` 后再并发请求 Provider model catalog 构造；页面可见不等于动态选项已就绪。
- 原 E2E 在 `aiAssistant` 页面可见后立即打开 Select 并查找动态 option，没有等待两个 API 响应，存在异步竞态。

### 已提交候选
- Draft PR：https://github.com/jake1012wj/onevue-admin/pull/436
- Branch：`fix/e2e-ai-chat-provider-model-picker-readiness`
- Exact head：`105fa2861cbd9c03afc007f386ab6a3f67001595`
- 改动：先注册 Provider list 与 `chat-local` model catalog response waiter；导航后等待两个 GET 成功，断言模型目录包含 `qwen3.5:latest`；再断言动态选项可见后点击。
- Admin Issue #435 已关联该 PR，评论 ID `7574092922`。

### 验收状态
- PR #436 Run #2983 / ID `48465592233`：本次记录时 QUEUED，未有 Jobs 结果。
- 目标 Playwright 用例：NOT_RUN。
- 该变更仅为测试时序修复候选，不改变生产代码；不能将其表述为根因已最终确认或 E2E 已 PASS。
- PR 保持 Draft，必须等待 exact-head 运行结果；若模型目录请求没有发生，需进一步查路由/权限/页面生命周期，不能以超时增长替代诊断。



## 2026-12-10：PR #436 Run #2983 认证 E2E 持续执行记录

### Exact SHA 与基础验收
- Admin PR #436 仍为 OPEN / Draft，未合并；head SHA：`105fa2861cbd9c03afc007f386ab6a3f67001595`，base SHA：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`。
- Run #2983 / ID `48465592233` 的 Jobs API 当前显示：Changed admin page standard SUCCESS、Typecheck and build SUCCESS、Admin page standard unit tests SUCCESS。
- Workflow run summary endpoint 的顶层 status 仍返回 QUEUED，和 Jobs API 中存在运行中的 Job 不一致；状态判断以逐 Job/步骤 API 为准，不将顶层状态误读为全部排队。

### 认证 E2E 步骤级状态
- AI Dev Job ID `148877300643`：凭据检查、依赖安装、Chromium 安装、PR 前端启动、登录页预检均 SUCCESS；`Run AI Dev navigation, configuration and MCP grant E2E` 当前 IN_PROGRESS。后续需求分析与 proposal/request race 步骤仍 PENDING。
- AI Studio/video Job ID `148877300860`：Jobs API 当前 QUEUED，尚无可读取的步骤；AI Chat model picker 目标步骤尚未执行。
- 因此 PR #436 的目标模型选择 E2E 仍 NOT_RUN / NOT_VERIFIED；AI Dev 当前运行步骤也尚未给出最终结果。不可提前宣布通过或失败。
- 尝试读取 AI Dev Job 日志时，日志下载端点返回 BlobNotFound；没有可用日志证据，不据此推断测试失败。后续优先读取 Job steps、artifacts 和最终结论。

### Backend 独立验收状态
- Backend main 当前 SHA：`608899c194e80187daccdfd7dbf3546e803937c5`。
- main push Run #9738 / ID `48461631244` 仍为 QUEUED；尚无可继承的 PASS 证据。
- Mobile Refresh P0 的 Controller 旧 schema 与 RotationStore 未接线问题仍未解决；本轮未运行 Maven、Redis Cluster、HTTP 或移动端测试。

### 本轮执行边界
- 本轮刷新 PR、Workflow、Jobs、Steps 和 Code History 文件；没有改产品代码、没有重跑 CI、没有合并或部署。
- 后续应等待当前认证 E2E 得出结果，按真实失败步骤修复；不得重复已 SUCCESS 的三个基础 Job，除非后续改动影响其覆盖范围。


## 2026-12-10：PR #436 Run #2984 Runner 启动及目标 E2E 执行中

- Admin PR #436：OPEN / Draft，HEAD `bd13c283e3e0d5356a3b28e95f960d09f6aa0d05`；Run #2984 / ID `48466817092`。
- Admin page standard unit tests Job `148882957723`：SUCCESS。
- Changed admin page standard Job `148882958086`：SUCCESS。
- Typecheck and build Job `148882958119`：SUCCESS（包含 TypeScript references、full repository lint audit、Vite build）。
- Authenticated AI Studio and video E2E Job `148883623462`：IN_PROGRESS；凭据、依赖、Chromium、PR 前端启动、FFmpeg H.264 预检、登录页预检均 SUCCESS；`Run AI Chat per-conversation model picker E2E` 当前 IN_PROGRESS。
- Authenticated AI Development Workbench isolation E2E Job `148883623523`：QUEUED。
- 当前 SHA 的三个基础 Job 已 SUCCESS，不需重复运行。AI Chat 目标用例尚无最终结论，不能判 PASS/FAIL；AI Dev 尚未启动。PR 继续 Draft，不合并；本轮未修改产品代码或本地运行 Playwright。


## 2026-12-10：Run #2984 目标 E2E 失败根因与第三轮修复

### 精确执行证据
- Run #2984 / `48466817092`，Admin PR #436 HEAD 当时为 `bd13c283e3e0d5356a3b28e95f960d09f6aa0d05`。
- AI Studio/video Job `148883623462`：FAILURE。
- AI Chat 测试 `e2e/ai-chat-per-conversation-model-picker.spec.ts` 在 120 秒后由 `page.waitForResponse` 超时；未观察到 `GET /ai/v1/chat/providers/chat-local/models` 响应。不是模型目录 JSON 已返回后断言失败。
- 同 Job 的独立 `Run failed video segment retry while execution is RUNNING E2E`：SUCCESS（1 passed / 2.1s）。
- 其他 AI Studio/video 步骤因先前步骤失败而 SKIPPED；不计 PASS。
- Job 日志没有输出网络请求/route hit 诊断；Artifacts API 返回空列表，不能进一步确认服务端实际收到的请求 URL。

### 源码时序定位与修复
- 测试先完成登录，再创建 Provider list / model catalog 的 `waitForResponse` observer。
- `AiAssistantPage` 的 Provider 加载使用 `useEffect(..., [])`，只在组件首次挂载时发起；如果登录后默认路由已挂载助手页，响应可能在 waiter 创建前完成，随后重复 pushState 到同一路由不会重新触发 effect。
- 这是由测试代码顺序与组件一次性 effect 共同形成的可验证竞态假设；Run 日志证实 waiter 没收到目标响应，但未保留 route/network trace 证明请求是否早已发生，因此仍需 exact-head 复验。
- 已将两个 response observer 移到登录前注册，保证覆盖登录重定向期间可能发生的首次挂载请求；登录后再确保助手路由激活。
- 新提交：`a70c1ecaed42968e1534538aa0a9f11fe17d3b3c`，仅修改目标 E2E 测试文件。
- 新 SHA 的 pull_request workflow 查询尚未返回 Run；新提交的所有验收保持 NOT_RUN / NOT_VERIFIED，不能继承 Run #2984 旧 SHA 的三个基础 Job SUCCESS。

### 同一 Run 中 AI Dev
- AI Dev Job `148883623523`：最近读取时 IN_PROGRESS；`Run AI Dev navigation, configuration and MCP grant E2E` 正在执行。
- 需求分析与 proposal/request race 尚未开始；继续按当前 Run 逐步骤刷新。


## 2026-12-10：PR #436 第三轮修复触发 Run #2985

- 新提交 exact SHA：`a70c1ecaed42968e1534538aa0a9f11fe17d3b3c`；已从该 SHA 的文件内容复核两个 Provider response observer 确实位于 `page.goto` 登录流程之前。
- 新 pull_request workflow：Run #2985 / ID `48468293849`，frontend-ci，首次查询状态 PENDING。
- Run #2985 尚无 Job 级结果；新 SHA 的 typecheck/build/单测/AI Chat E2E 全部暂记 NOT_RUN / NOT_VERIFIED，不能继承 Run #2984 的结果。
- Run #2984 的 AI Dev Job `148883623523` 在最新刷新时仍 IN_PROGRESS，当前步骤已推进至 `Run AI Dev requirement analysis review E2E`；导航/配置/MCP grant 步骤已结束，但 Job 最终结论尚未给出，不能推断成功。


## 2026-12-10：Run #2985 与并行 AI Dev 状态再次刷新

- PR #436 修复 SHA `a70c1ecaed42968e1534538aa0a9f11fe17d3b3c` 关联 Run #2985 / ID `48468293849`：最新 Jobs API 仍返回空数组；状态保持 PENDING / 尚无 Job，不判定为失败，也不将旧 SHA 的 SUCCESS 继承到新 SHA。
- Run #2984 / ID `48466817092` 的 AI Dev Job `148883623523` 仍 IN_PROGRESS。最新步骤：`Run AI Dev navigation, configuration and MCP grant E2E` 已结束但结论为 CANCELLED；`Run AI Dev requirement analysis review E2E` 正在执行；proposal/request race 尚未开始。该取消步骤不计 PASS，AI Dev Job 也不能判整体成功。
- 新 Run #2985 仍无 Job 时，不再追加无证据的测试代码改动，以免不断改变待验收 SHA；先等调度和真实 Job 证据。下一次刷新重点取 Run #2985 Jobs，以及 Run #2984 AI Dev Job 完成后的日志/Playwright 报告。
- Mobile Refresh Issue #1600 仍 OPEN。Backend Run #9738 在 exact source SHA `608899c194e80187daccdfd7dbf3546e803937c5` 的全部三个 Job 已 SUCCESS，但其 Mobile Rotation Redis IT 仅覆盖 Store，不等于 Controller 全链路完成；不重复执行已通过测试。


## 2026-12-10：E2E 工作流并发取消风险复核

### 源码证据
- Admin `.github/workflows/frontend-ci.yml` 当前 blob：`3e2ff57e765389b1eb1d0d63ddc9a292e0eda036`。
- Workflow 顶层配置（第 18-19 行）：`concurrency.group: frontend-ci-${{ github.ref }}`，`cancel-in-progress: true`。
- AI Dev 独立 Job `ai-dev-isolation-e2e` 的 `timeout-minutes: 45`；导航/配置/MCP grant、需求分析 review、proposal/request race 三组测试在同一 Job 内串行执行。
- Run #2984 / Job `148883623523` 最新 Jobs API：导航/配置/MCP grant 步骤为 CANCELLED；需求分析 review 步骤仍 IN_PROGRESS；proposal/request race 尚未开始。
- Run #2985 / ID `48468293849` 仍 PENDING，Jobs API 为空。

### 影响与证据边界
- 已确认配置允许同一 ref 的新 Workflow Run 取消正在执行的旧 Run；这对 45 分钟 AI Dev 串行 E2E 是调度风险。
- 目前不能仅凭 step conclusion=CANCELLED 断言它一定由全局 concurrency 触发；当前仍有 AI Dev 后续步骤运行，需保留该因果不确定性。
- 不应盲目增加 timeout。下一步先读取 Run/Job cancellation metadata 与可用 runner 日志；若证实是并发策略造成，再将构建/短检查与长 E2E 的并发组拆分，或采用不取消正在运行 E2E 的策略，并保留新 SHA 的逐项验收。
- 不应在 Run #2984 长 Job 仍运行时反复 push 修复提交；先等待该轮完成或明确取消原因，再决定下一 SHA，避免无效调度和证据覆盖。

### 当前精确状态
- PR #436 第三轮修复 SHA：`a70c1ecaed42968e1534538aa0a9f11fe17d3b3c`。
- Run #2985：PENDING / Jobs 空数组；新 SHA 验收 NOT_RUN / NOT_VERIFIED。
- Run #2984 AI Dev Job：IN_PROGRESS；前置导航/MCP 步骤 CANCELLED，需求分析 review IN_PROGRESS，proposal race PENDING。


## 2026-12-10：Run #2985 已进入 Runner，Run #2984 AI Dev 被取消

- 再次刷新 Run #2985 / ID `48468293849`：状态由 PENDING 推进到 QUEUED，Jobs API 已生成三个 Job。
- Typecheck and build Job `148887933782`：IN_PROGRESS，当前执行 Full repository lint audit。
- Admin page standard unit tests Job `148887933596`：QUEUED。
- Changed admin page standard Job `148887933889`：QUEUED。
- Run #2984 的 AI Dev Job `148883623523`：已从 IN_PROGRESS 变为 COMPLETED / CANCELLED。导航/配置/MCP grant 步骤结论 CANCELLED；需求分析 review 步骤在取消时仍 IN_PROGRESS；proposal/request race 未开始。
- Job logs endpoint 对 AI Dev Job 返回 BlobNotFound（404），因此当前没有 Playwright trace/log 可定位具体中断断言；不将 CANCELLED 归因为产品代码失败。
- 结合 workflow 顶层 `concurrency.group=frontend-ci-${{ github.ref }}` + `cancel-in-progress: true`，以及新 SHA Run #2985 入队、旧 Run #2984 长任务被取消的时间关系，强烈提示是新 Run 替换旧 Run 的并发取消策略所致；GitHub 未返回 cancellation reason 字段，故记录为高可信调度归因而非日志直接证明。
- Run #2985 当前只执行基础 build/guard Job，E2E Jobs 尚未入队；继续等待 build 完成后刷新，不对新 SHA 提前判 PASS。


## 2026-12-10：PR E2E 并发取消策略已修复并触发新提交

### 根因与实现
- 已复核 Admin workflow 原配置：顶层 `concurrency.group=frontend-ci-${{ github.ref }}` 且 `cancel-in-progress: true`；同一 PR ref 新 Run 会取消仍在执行的旧 Run。
- Run #2984 AI Dev 45 分钟 Job 在新 Run #2985 触发后结束为 CANCELLED；其需求分析步骤未完成，proposal race 未开始。Job logs API 返回 BlobNotFound，GitHub 未提供 cancellation reason 字段；结合时间线和配置，判定为高可信并发取消问题。
- 已在 PR #436 分支修改 `.github/workflows/frontend-ci.yml`：PR 事件使用 `cancel-in-progress: false`，其他事件仍保持可取消旧 Run。中文注释说明原因。
- 修复提交：`3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`；新 workflow 文件 blob：`8d9095a8c98d1b90e24050b0d409afe95b10650e`。已重新读取文件，确认配置内容准确。
- 该策略让正在执行的 PR E2E 完成；同一 ref 后续新 Run 排队，避免中断长任务。仍遵守 GitHub concurrency 同组最多一个 running + 一个 pending 的限制。

### Run #2985（原 AI Chat observer 修复 SHA）
- Run #2985 / `48468293849`：基础 Jobs 当前进展：
  - Admin page standard unit tests `148887933596`：SUCCESS。
  - Typecheck and build `148887933782`：SUCCESS。
  - Changed admin page standard `148887933889`：IN_PROGRESS。
  - Authenticated AI Studio/video E2E `148888378892`：QUEUED。
  - Authenticated AI Dev isolation E2E `148888379057`：QUEUED。
- 以上结果属于 SHA `a70c1ecaed42968e1534538aa0a9f11fe17d3b3c`；workflow 修复提交 `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a` 的新 SHA 尚未取得关联 Run，不得继承 Run #2985 的结果。
- 本次 workflow 修改本身尚未通过 exact-head CI 验证；后续新 Run 需验证表达式语法和并发行为。


## 2026-12-10：并发策略修复后的 Run #2985 / #2986 状态

- workflow 修复 SHA `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a` 已关联 Run #2986 / ID `48469179527`，当前 PENDING。由于 PR 并发策略现为不取消运行中任务，新 Run 排队等待旧 Run，不再立即中断旧 E2E。
- Run #2985 / ID `48468293849` 的三个基础 Job 全部 SUCCESS：
  - Admin page standard unit tests `148887933596`：SUCCESS。
  - Typecheck and build `148887933782`：SUCCESS。
  - Changed admin page standard `148887933889`：SUCCESS。
- Run #2985 的 Authenticated AI Development Workbench isolation E2E Job `148888379057`：IN_PROGRESS，已进入 Runner 执行（当前 checkout 步骤 IN_PROGRESS）。
- Run #2985 的 Authenticated AI Studio and video E2E Job `148888378892`：QUEUED。
- 这些测试结果属于 observer 修复 SHA `a70c1ecaed42968e1534538aa0a9f11fe17d3b3c`，不属于 workflow 修复 SHA #2986。Run #2986 尚未产生 Job 结果，不能继承。


## 2026-12-10：继续刷新 Run #2985 / #2986

### Run #2985（旧 SHA `a70c1ecaed42968e1534538aa0a9f11fe17d3b3c`）
- 基础三 Job 均 SUCCESS：
  - `148887933596` Admin page standard unit tests
  - `148887933782` Typecheck and build
  - `148887933889` Changed admin page standard
- AI Dev Job `148888379057` 仍 IN_PROGRESS；当前第 9 步 `Run AI Dev navigation, configuration and MCP grant E2E` IN_PROGRESS。需求分析和 proposal race 尚未开始。
- AI Studio/video Job `148888378892` 仍 QUEUED。
- Job logs API 对 AI Dev Job 返回 BlobNotFound（404），没有可读取日志；不能报告测试断言结果。
### Run #2986（workflow 修复 SHA `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`）
- Run ID `48469179527` 仍 PENDING，Jobs 尚未生成；等待同 ref 当前 Run #2985 完成。
- PR concurrency 修复当前尚未 exact-head 执行，NOT_RUN / NOT_VERIFIED。


## 2026-12-10 13:10 后续复核：Run #2985 长任务仍未产出可读验收证据

再次读取 GitHub Actions Jobs API：

- Run #2985 / ID `48468293849`（observer 修复 SHA `a70c1ecaed42968e1534538aa0a9f11fe17d3b3c`）三个基础 Job 均 `completed / success`：
  - Admin page standard unit tests：Job `148887933596`。
  - Typecheck and build：Job `148887933782`，包括 typecheck、Full repository lint audit、Vite build 均 SUCCESS。
  - Changed admin page standard：Job `148887933889`。
- AI Dev isolation E2E：Job `148888379057` 仍 `in_progress`；第 9 步 `Run AI Dev navigation, configuration and MCP grant E2E` 仍 `in_progress`。其前置登录页、依赖安装、Chromium 安装、PR frontend 启动及登录页 preflight 均 SUCCESS；当前步骤没有 conclusion，不能统计测试通过数。
- AI Studio/video E2E：Job `148888378892` 仍 `queued`。
- 再次请求 AI Dev Job logs（`148888379057`）仍返回 GitHub Azure BlobNotFound 404；Run artifacts API 返回空数组。没有可供断言级诊断的 trace/log。

### Run #2986 并发修复
- Run #2986 / ID `48469179527`（workflow 修复 SHA `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`）Jobs API 仍为空；状态保持 PENDING / NOT_RUN / NOT_VERIFIED。
- 不能把 Run #2985 三个基础 Job 的 SUCCESS 继承给 Run #2986；也不能把尚在运行的 AI Dev 或排队中的 AI Studio 算 PASS。

### Backend P0 交叉刷新
- Backend main SHA 仍为 `608899c194e80187daccdfd7dbf3546e803937c5`；其 Push Run #9738 / ID `48461631244` 为 `completed / success`。
- Issue #1600 仍 OPEN。Replay v2 keyring 启动门禁已具备但默认关闭；MobileLoginController/RefreshRequest/客户端幂等协议尚未由该提交接线。不得宣称移动端端到端轮换完成。

本次只刷新 Jobs、Artifacts、Job logs 与 Issue 状态，没有运行本地命令、没有新增测试、没有新产品代码提交。PR #436 继续 Draft，不合并。


## 2026-12-10 13:15：AI Dev E2E 串行结构复核（仅结构证据，不推断产品失败）

重新读取 PR #436 workflow 修复 SHA `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a` 上 `.github/workflows/frontend-ci.yml`（blob `8d9095a8c98d1b90e24050b0d409afe95b10650e`）：

- PR concurrency 已明确 `cancel-in-progress: ${{ github.event_name != 'pull_request' }}`；PR 同 ref 新 Run 不取消当前运行任务。
- `ai-dev-isolation-e2e` 整体 Job timeout 为 45 分钟，单 Runner 自托管 `onevue-mac`。
- 当前仍运行的第 9 步把 6 个 spec 放在同一个 `npx playwright test` 命令中，`--workers=1`，`--global-timeout 1500000`（25 分钟）；这些文件依次覆盖菜单、配置中心、MCP grant、task plan pause/cancel、test design review、workbench API flow。
- 后续 requirement-analysis review 与 proposal/request race 是两个独立步骤，均设置 `if: always()`；但必须等前一条长命令退出后才会开始。
- 由于当前 Job API 仍显示第 9 步 IN_PROGRESS，后两步 PENDING，不能把后续套件记为已执行。当前步骤内部各 spec 的逐项 pass/fail 数无法从 Jobs API 得到。
- Job logs API 仍 BlobNotFound，Artifacts API 为空；没有可读 Playwright trace/report。

这说明 E2E 被组织为长串行阶段，解释了为什么后续套件暂时未开始，但不能据此认定某个 spec 卡死或产品功能失败。暂不拆分 Job/改并发，以免在当前精确 SHA 验收途中改变执行环境；待 Job 完成并取得报告后，按耗时和失败证据决定是否并行拆分。Run #2986（workflow 修复 SHA）仍 PENDING、无 Jobs。