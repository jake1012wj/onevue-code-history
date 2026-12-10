# 2026-12-10 12:23 验收刷新与移动端 Refresh 调用方源码定位

## 一、Admin PR #436 / E2E

- PR：`jake1012wj/onevue-admin#436`，OPEN / Draft，head `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`。
- Run #2985：ID `48468293849`，测试 SHA `a70c1ecaed42968e1534538aa0a9f11fe17d3b3c`。
  - 基础 Job SUCCESS：Admin page standard unit tests `148887933596`；Typecheck and build `148887933782`；Changed admin page standard `148887933889`。
  - AI Dev E2E `148888379057`：12:23 刷新时第 9 步仍运行；12:25 刷新时第 9 步 `Run AI Dev navigation, configuration and MCP grant E2E` 已 completed / FAILURE；第 10 步需求分析 Review E2E 仍 IN_PROGRESS；第 11 步 Proposal/Request race 仍 PENDING。
  - 第 9 步精确执行 6 个 spec：`ai-dev-workbench-menu.spec.ts`、`ai-dev-configuration-center.spec.ts`、`ai-dev-mcp-tool-grants.spec.ts`、`ai-dev-task-plan-pause-cancel-contract.spec.ts`、`ai-dev-test-design-review.spec.ts`、`ai-dev-workbench-api-flow.spec.ts`；单 Worker，global timeout 25 分钟，trace retain-on-failure。
  - Job logs 两次仍返回 Azure BlobNotFound 404；最新 RequestId `0d5e1a28-401e-00da-765e-88faa5000000`，时间 `2026-12-10T04:25:09Z`。Run artifacts API 仍为空，暂无断言级日志/trace；失败用例数、失败 spec 与根因均 NOT_VERIFIED。
  - AI Studio/video E2E `148888378892` 仍 QUEUED。
- Run #2986：ID `48469179527`，head SHA `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`，状态 PENDING，Jobs 仍为空；PR concurrency 修复尚未 exact-head 验收。
- 已在 Admin Issue #435 追加中文评论，评论 ID `7574979374`，记录第 9 步失败、第 10 步运行及日志 BlobNotFound。
- PR #436 继续保持 Draft；不合并、不部署。不要在 Run #2985 长任务结束前频繁 push 新提交。

## 二、Backend #1600 / Mobile Refresh Token

- Backend main 经 `GET /branches/main` 确认仍为 `608899c194e80187daccdfd7dbf3546e803937c5`。
- Issue #1600 仍 OPEN / P0。
- 直接读取：
  - `onevue-auth/src/main/java/com/onevue/auth/mobile/MobileLoginController.java`
  - `onevue-auth/src/main/java/com/onevue/auth/mobile/MobileRefreshTokenRotationStore.java`
  - `onevue-auth/src/main/java/com/onevue/auth/mobile/MobileRefreshReplayCipher.java`
- Controller 事实：
  - `RefreshRequest(String refreshToken, String deviceId)` 无 idempotencyKey。
  - refresh 仍执行旧 token GET → DEL → authenticateExternal → issue；失败可提前消费旧凭证。
  - issue 分步写 refresh token key、devices hash、expire，不是 Lua 原子提交。
  - logout/devices/kick 仍操作旧格式 key/value；Controller 构造器没有注入 RotationStore 或 ReplayCipher。
- RotationStore 已具备 Reserve/Commit/Release/Replay Lua 和 fencing；Cipher 已具备 AES-GCM v1/v2 解密及 v2 keyring 加密，但两者尚未进入 Controller HTTP 调用链。不能把组件存在等同于端到端交付。
- UniApp 调用方调查：
  - `jake1012wj/uniapp-master` main SHA `ee35b924b5fe4a81a657618eb195369614233787`。
  - `src/common/http.interceptor.ts` blob `8a3e35606076ccdcb0b67edeb0d27fda53631305`：token 是空字符串示例；没有 refresh 调用或 401 refresh 协调。
  - `src/common/request.ts` blob `3bf69b95e655061938c968f29c91961b27d134e6`：通用 uni.request 封装，未见 Refresh Token 持久化/刷新逻辑。
  - `src/pages/template/login/index.vue` blob `2c15fe3305910884877a1fa796dc78b211abd258`：示例手机号验证码 UI，未调用移动端登录/刷新接口。
  - `src/uni_modules/uview-pro/libs/request/index.ts` blob `5078dda555cfae620bb5a82b51a19c90efcc338f`：通用请求库。
  - 仓库 tree 中没有显式命名的 mobile auth/token 模块；GitHub code search 对 `auth/mobile/refresh` 仍无结果。该证据只证明当前可见 UniApp 工程尚未发现接入，不能证明其他仓库、未提交分支或外部分发客户端不存在。
- 当前结论：真实客户端尚未定位，幂等键生成及失败重试复用契约未定义；旧 Redis schema 与新 hash-tag schema 不兼容，不能局部切换 Refresh writer、在线懒迁移或双写。需要继续扩大客户端仓库/分支范围并取得迁移窗口决策。
- Backend Run #9738（ID `48461631244`）对应 main SHA 的 CI SUCCESS；它不代表真实 Redis 多实例轮换协议验收通过。
- 已在 Backend Issue #1600 追加中文评论，评论 ID `7574967229`，记录 Controller 真实调用链缺口及 UniApp 现有入口证据。

## 三、本轮执行边界

- 本轮执行 GitHub 源码、分支、Issue、Actions 状态读取；未执行本地 Maven/Redis/Playwright 命令。
- 无新增产品代码提交；无本地测试退出码/测试计数。
- Admin Run #2985：AI Dev 第 9 步 FAILURE，第 10 步 IN_PROGRESS，第 11 步 PENDING；失败用例计数与根因 NOT_VERIFIED。AI Studio/video QUEUED。
- Admin Run #2986：PENDING / NOT_RUN。
- Backend #1600 端到端轮换：NOT_IMPLEMENTED / NOT_VERIFIED；真实移动端调用方及 Idempotency-Key 契约：NOT_LOCATED。


## 四、2026-12-10 12:27 追加刷新：PR 被关闭、E2E 仍未收敛

- 重新读取 PR #436：状态 `closed`，`merged=false`，`closed_at=2026-12-10T04:25:49Z`；head 仍为 `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`。GitHub API 未返回可确认的关闭操作者/原因。
- 不擅自 reopen PR，不合并、不部署；等待用户确认是否恢复该 PR 或另开修复 PR。
- Run #2985（ID `48468293849`）Jobs API 最新刷新仍显示：
  - 三个基础 Job SUCCESS（`148887933596`、`148887933782`、`148887933889`）。
  - AI Dev Job `148888379057` 仍 IN_PROGRESS；第 9 步 FAILURE，第 10 步需求分析 Review E2E IN_PROGRESS，第 11 步 race PENDING，后续日志清理与 evidence upload 均未开始。
  - AI Studio/video Job `148888378892` QUEUED。
- 再次获取 AI Dev 与 AI Studio Job logs 均返回 BlobNotFound 404；最新 AI Dev RequestId `45a86b1b-801e-007e-585e-88c37a000000`，时间 `2026-12-10T04:27:16Z`；AI Studio RequestId `21dc7fbc-501e-00d6-695e-88176f000000`。Run #2985 artifacts 仍为空。
- Run #2986（ID `48469179527`）仍 PENDING，Jobs 为空。由于 PR 已关闭且 Run #2985 仍有 running Job，不能把 concurrency 修复视为已验收；也不应继续推送提交。
- Workflow 源码确认 Preserve AI Dev Playwright evidence 位于 Job 后段，if: always() 且 continue-on-error: true；但当前仍未到达该步骤。当前失败仅能定位到第 9 步的 6-spec 批次，无法定位具体 spec/test/assertion。
- 证据等级：第 9 步 FAILURE（已确认）；失败用例、根因、通过数 NOT_VERIFIED；第 10 步 IN_PROGRESS；第 11 步 NOT_RUN；AI Studio NOT_RUN；Run #2986 exact-head NOT_RUN。
- 本轮未修改产品代码，未执行本地 Playwright/Maven/Redis；未重跑已通过基础 Job。


## 五、2026-12-10 12:29 追加：第 10 步失败，第 11 步开始；关闭操作者已核实

- 重新刷新 AI Dev Job 148888379057：第 9 步导航/配置/MCP grant FAILURE；第 10 步 requirement analysis review E2E 已 completed / FAILURE；第 11 步 Proposal/Request race E2E 已开始 IN_PROGRESS。Job 整体仍 IN_PROGRESS。
- 三个基础 Job 仍 SUCCESS；AI Studio/video Job 148888378892 仍 QUEUED；Run #2986 仍 PENDING 且 Jobs 为空。
- 重新读取 PR #436 关闭事件，确认 closed event actor 为 GitHub 账号 jake1012wj，时间 2026-12-10T04:25:49Z。PR 未合并。前一节“关闭操作者/原因未知”更正为：关闭操作者已知，关闭原因未见事件说明。尊重关闭动作，不 reopen。
- 第 9、10 步具体失败 spec、断言、通过数和根因仍 NOT_VERIFIED；job logs BlobNotFound，artifacts 尚为空。第 11 步仍运行，不能提前统计。


## 六、2026-12-10 12:31 再次刷新：第 11 步仍运行，证据仍缺失

- AI Dev Job 148888379057：第 9 步 FAILURE；第 10 步 FAILURE；第 11 步 Proposal/Request race 仍 IN_PROGRESS。Job 整体仍 IN_PROGRESS。
- Run #2985 三个基础 Job SUCCESS；AI Studio/video Job 148888378892 QUEUED；Run #2986 仍 PENDING 且 Jobs 为空。
- Job logs 再次返回 BlobNotFound 404，RequestId 94c0ca31-f01e-0003-2f5f-887e4f000000，时间 2026-12-10T04:31:01Z；Run #2985 artifacts 仍为空。Evidence upload step 尚未执行。
- 不重复跑基础 PASS；不向已关闭的 PR #436 推送；不重开 PR。第 9/10 步的测试数、具体失败 spec 和根因仍 NOT_VERIFIED；第 11 步仍未结束。


## 七、2026-12-10 12:35：AI Dev 完整失败计数、artifact 配额根因与 Backend 测试覆盖盘点

### Admin Run #2985 / AI Dev

- Run ID 48468293849，测试 HEAD a70c1ecaed42968e1534538aa0a9f11fe17d3b3c。
- 三个基础 Job SUCCESS：148887933596、148887933782、148887933889。
- AI Dev Job 148888379057 最终 FAILURE；steps：
  - 导航/配置/MCP grant 批次：17 failed / 7 passed / 2 skipped，18.2 分钟。
    - MCP Tool Grant 三个用例均等待“授权管理”按钮 120 秒失败。
    - 多个 Task/Proposal fixture 不可见（如 Planning transition race task、Proposal detail race fixture）。
    - TEST_DESIGN 项目选项不可见；workspace-binding API flow 等待项目创建 POST 120 秒；workspace 绑定 fixture 不可见。
    - 403 只读断言未出现预期 .ant-result-403；分页表格预期 10 行实际 0 行。
    - 这些失败显示多个页面/权限/fixture/API mock 前置问题并存，不能简单归因 locator 或单一权限 bug。
  - Requirement analysis：1 failed。模型阶段等待 365005ms；dispatched=[]、requestFailed=[]，浏览器没有观察到预期请求，也没有 transport failure 事件。当前证据优先指向页面动作/路由/请求触发未发生；不能先归因为模型服务慢。
  - Proposal/Request race：15 failed / 1 skipped。多个用例在进入 race 断言前就无法看到 Proposal detail race fixture、Old project planning task、Old session planning task、Parallel pause task one 等 fixture。当前应先核对 mock route 注册、命中次数、响应 envelope、项目/session/task 上下文，再验收竞态逻辑。
- Job logs 已成功读取，不再是 BlobNotFound；Run artifacts API 仍空。日志明确 actions/upload-artifact 在 04:32:36Z 因 GitHub Actions artifact storage quota hit 拒绝上传（30 个文件待上传）。因此 artifacts 为空的直接原因是仓库/组织 artifact 存储配额，不是测试没有生成 trace。失败 trace 文件路径存在于日志中的 runner 工作目录，但当前任务结束后无法通过 artifacts 下载。
- AI Dev Job 后续清理步骤均完成；evidence upload step 本身因配额失败。Job 最终 FAILURE。
- AI Studio/video Job 148888378892 已由 QUEUED 转为 IN_PROGRESS（开始时间 04:32:54Z）；当前步骤状态需继续刷新。
- Run #2986 48469179527 仍 PENDING / Jobs 为空；PR #436 已 CLOSED / NOT MERGED，故该并发修复没有 exact-head 验收证据。

### Backend 现有集成测试覆盖边界（Backend main 608899c194e80187daccdfd7dbf3546e803937c5）

- MobileRefreshTokenRotationStoreIT.java blob b96756d8d170848eb4d7bcfe763c5ea790ad0d50：16 个 Redis 集成测试覆盖 Reserve/Release、Commit 原子 token/device/replay、错误 key 类型、fencing、并发相同/不同 Idempotency-Key、collision、TTL 和 cluster hash tag。它只测试 Store 层，不经过 MobileLoginController，不证明 HTTP 客户端契约、Login/Logout/Kick/Devices 全链路已接入。
- AuthVersionOutboxRepositoryPostgresIT.java blob 91c68e835dda516334120a598fcb85398a88b7d5：7 个真实 PostgreSQL 仓储测试覆盖并发 claim、重试/旧 claim token fencing、lease 超时、worker 错误 owner、认领事务回滚。它不测试业务授权关系 + user.auth_version + Outbox Producer 的同事务原子性。
- AuthVersionOutboxPostgresIT.java blob daf51ceed9d162dc95fbed840920ebe1c7a85a0f：一个 PostgreSQL schema/state machine 约束测试；不能替代 Producer 业务事务测试。
- AuthVersionOutboxProducer.java blob 26a3c87c4d3db0090d472eba979ad958bafc563c：源码确认在主 PostgreSQL transactionManager 中递增 auth_version 并插入 Outbox；RoleService 权限变更调用链已有源码事务接线。剩余测试缺口是使用真实 PostgreSQL 对实际业务 Service/Producer 做“关系变更 + auth_version + Outbox 同时提交/失败回滚”的故障注入，以及 Redis Worker 投影成功/PG ACK 失败重领与 Gateway 旧 JWT 拒绝跨层验收。不要重复新增 Store/Repository 的基础状态机测试。

### 本轮边界

- 本轮读取 GitHub Actions 日志和现有源码/测试文件；未执行本地 Playwright、Maven、PostgreSQL、Redis 或 Gateway。
- 没有新增产品代码提交；测试计数来自 GitHub Actions 真实 Job logs，不是本地执行结果。
- AI Dev 具体失败类别和数量已确认；AI Studio 仍 IN_PROGRESS；PR #436 不 reopen、不合并、不部署。


## 八、2026-12-10 12:38：AI Studio / AI Chat E2E 已结束

- Run #2985 AI Studio/video Job 148888378892 最终状态需以最终 Job refresh 为准；最新 steps 已显示：
  - AI Chat per-conversation model picker：FAILURE，单测 1 failed。
  - 失败点：e2e/ai-chat-per-conversation-model-picker.spec.ts 第 114 行等待 GET /ai/v1/chat/providers/chat-local/models，120 秒无 response。
  - 视频 last-frame、AI Studio/video、AI Configuration、历史工作流、T2I/I2I、image editor、Wan scheduler、video live refresh 等后续步骤因前序失败而 SKIPPED，不计 PASS。
  - 独立 video failed-segment retry：SUCCESS，1 passed / 2.4s；保留此既有成功证据，不重复验收。
  - 日志中 PR frontend 启动、登录页 preflight、main.tsx HTTP 200 均成功；登录 preflight 的 /api/auth/session/me 返回 401 属于未登录状态预检，不是最终登录失败。
  - AI Chat 测试已在登录前注册 providers 与 provider-models response observers；页面挂载后 .ai-assistant-page 可见，但 models response waiter 仍超时。当前不能仅以“listener 注册太晚”解释本次失败；需核对 provider list 实际响应内容、models 请求是否真正发出/被 route 捕获、请求 URL/query、请求是否 pending。由于本次 artifact upload 报告没有找到 playwright-report/test-results 文件，暂无 trace 可用。
- AI Studio Job logs 在 04:36:41Z 可读取；日志 RequestId 6f12011c-701e-0068-7260-8805d4000000 是后续 BlobNotFound 尝试的外部日志服务问题，但步骤详情与 Job log 本身可用。
- Run #2985 当前整体 E2E 尚需刷新 Job final conclusion；AI Dev 已 FAILURE；AI Studio picker 已 FAILURE；video retry 单独 SUCCESS。
- Run #2986 仍 queued / pending，head SHA 3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a；PR #436 closed / not merged，不能宣称并发修复通过。


## 九、2026-12-10 12:40：Run #2985 最终状态确认

- Run #2985 ID 48468293849 最终 COMPLETED / FAILURE，head a70c1ecaed42968e1534538aa0a9f11fe17d3b3c。
- 基础三个 Job 全部 SUCCESS；AI Dev Job 148888379057 FAILURE；AI Studio/video Job 148888378892 FAILURE。
- AI Dev：第 9 步 17 failed / 7 passed / 2 skipped；第 10 步 1 failed；第 11 步 15 failed / 1 skipped。具体 fixture/permission/request-trigger failures 已在上一节归档。
- AI Studio：picker 1 failed，provider models GET response 120s timeout；video retry 1 passed / 2.4s；其余后续步骤 skipped。
- Run artifacts 仍为空：AI Dev upload 因 GitHub Actions artifact storage quota hit；AI Studio upload 因路径无文件，trace 无可下载产物。
- Run #2986 ID 48469179527 仍 QUEUED，head 3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a；未生成 Jobs。PR #436 closed / not merged，不擅自 reopen。
- 结论：Run #2985 workflow FAILURE。不能将三个基础 Job PASS 覆盖 E2E 失败，也不能将 video retry 独立 PASS 解释成 AI Studio/video E2E PASS。


## 十、2026-12-10 12:43：Run #2986 已实际启动部分 Job；Outbox 测试覆盖再校正

### Admin Run #2986

- Run ID 48469179527，修复 HEAD 3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a。
- Run API 的状态字段仍显示 QUEUED（updated_at 04:42:21Z），但 Jobs API 已出现 5 个 Job：三个基础 Job 148902729302 / 148902729504 / 148902729539 全 SUCCESS；AI Studio Job 148904829580 已 IN_PROGRESS；AI Dev Job 148904829523 仍 QUEUED。判断运行进度以 Jobs/steps 为准，Run API status 与 Job 状态存在短暂不一致。
- AI Studio Job 已完成 checkout、Node、凭据校验、依赖安装、Chromium、PR frontend 启动、FFmpeg 检查和登录页 preflight；当前唯一运行步骤仍为 AI Chat per-conversation model picker E2E。后续视频/AI Studio 用例尚未执行。
- 当前没有可用 Job logs 输出，尚未取得新的 picker 结果；不把持续 IN_PROGRESS 误报为失败或通过。
- Run artifacts 目前仍为空；AI Dev Job 尚未启动。
- PR #436 仍 CLOSED / NOT MERGED。此轮 exact-head workflow 自动运行不等于授权 reopen PR 或合并。

### Backend Outbox 覆盖更精确的边界

此前将 ACK 失败测试描述为完全缺失，需要更正：
- `AuthVersionOutboxWorkerTest.acknowledgementFailureAfterSuccessfulProjectionMustScheduleRetry` 已存在，使用 mock Repository/ProjectionStore 验证 Redis projection success 后 PostgreSQL ACK 抛错时 Worker 会尝试 markRetry。
- `AuthVersionOutboxWorkerTest.projectionFailureMustScheduleRetryWithoutAcknowledgingEvent`、`emptyProjectionResultMustScheduleRetryWithoutAcknowledgingEvent`、`finalAttemptMustMoveFailedEventToDeadLetter` 也已覆盖 Worker 单元逻辑。
- `AuthVersionFilterTest` 已覆盖缺少 authVersion、缺少 Redis 当前版本、版本匹配、Redis unavailable 返回服务不可用等 Filter 单测。
- `AuthVersionOutboxRepositoryPostgresIT` 已覆盖真实 PG claim / retry / fencing / lease / transaction rollback。
- `AuthVersionOutboxProducerTest` 是输入校验和空用户列表等 mock 单测；仍未替代真实 PG 业务授权 Service + Producer 原子事务故障注入。

因此不再把“ACK 失败后 Worker 是否调用 retry”或“Gateway Filter Redis fail-closed 单测”列为缺失。真正剩余的是**跨基础设施真实集成**：
1. 真实 PostgreSQL Repository + 真实 Redis ProjectionStore + Worker 的组合 IT：先投影成功，再注入一次 PG ACK 失败，确认事件留在可重试状态；第二轮重领重复投影后最终 Delivered，且 Redis 版本单调不降。
2. 真实业务 Service/RoleService + Producer + PostgreSQL：关系变更、auth_version 增量、Outbox 插入同一事务提交；Producer/insert 故障时关系与 auth_version 一并回滚。
3. Gateway 端到端：真实签发旧 JWT，授权版本变化由 Worker 投影 Redis，旧 JWT 被 Gateway 拒绝；Redis 不可用时 API fail-closed。已有 Filter 单测不替代跨服务验证。

本节修正历史描述，避免重复建设已有 mock 单测。


## 十一、2026-12-10 12:47：AI Studio trace 丢失的第二根因已由 workflow/config 交叉验证

- Run #2986 AI Studio Job 148904829580：AI Chat picker FAILURE；视频片段 retry SUCCESS（1 passed）；其他后续步骤 SKIPPED。
- Playwright config（branch SHA 3b4cee78）没有显式 outputDir，Playwright 默认输出到 `test-results`。该 job 以多个独立 `npx playwright test` 命令串行运行不同 spec，最后再统一上传 `playwright-report/` 和 `test-results/`。
- picker 失败日志明确 trace 已生成：`test-results/ai-chat-per-conversation-m-502ba-hing-and-reloading-sessions-chrome/trace.zip`，同时有 error-context.md。
- picker 失败后，工作流继续启动独立的视频 retry Playwright 命令（该测试 1 passed / 2.2s）。Playwright 每次运行会清理本次 run 的 outputDir；由于多个命令共用默认 `test-results`，后一个 invocation 清除了 picker 的失败 trace。最终上传步骤日志明确 `No files were found with the provided path: playwright-report/ test-results/`，Run artifacts 为空。
- 因此 AI Studio 证据丢失不是“Playwright 没生成 trace”，也不是 Actions quota；是**多次 Playwright invocation 共用同一个 outputDir，后续 run 清理了前序失败产物**。这是由失败日志的 trace path、工作流调用顺序、Playwright 配置默认 outputDir 和上传步骤无文件四项证据闭环。
- 同类风险也存在于 AI Dev Job 的三个独立 Playwright 命令：navigation/config/MCP、requirement analysis、proposal/race。后续 invocation 会覆盖先前批次 trace；最后一个批次的 trace 又因 Actions artifact storage quota hit 未能上传。
- 建议修复（尚未实施）：给每个 Playwright invocation 指定唯一输出目录，例如 `--output=test-results/ai-chat-picker`、`test-results/video-retry`、`test-results/ai-dev-navigation`、`test-results/ai-dev-requirement`、`test-results/ai-dev-race`；最终统一上传 `test-results/`。每个批次单独保存，避免后续 run 清理前序证据。另需处理 artifact quota：降低保留周期、缩小上传范围，并由管理员清理旧 artifacts；不擅自删除仓库 artifacts。
- AI Dev Job 148904829523 已从 QUEUED 转为 IN_PROGRESS；当前 navigation/config/MCP grant 第一个 E2E 批次仍 IN_PROGRESS。尚未取得其新测试结果。


## 十二、2026-12-10 12:48：Run #2986 AI Studio Job 终态更新

- AI Studio/video Job 148904829580 已 COMPLETED / FAILURE。AI Chat picker 单项 1 failed，120s 等待 `GET /ai/v1/chat/providers/chat-local/models` 无 response；视频片段 retry 单独 1 passed / 2.2s；其余后续步骤 skipped。Job cleanup 完成，Preserve evidence step 执行但找不到 playwright-report/test-results 文件，artifacts API 为空。此前发现的同 outputDir 多次 invocation 清理 trace 是此次无证据文件的根因。
- AI Dev Job 148904829523 仍 IN_PROGRESS；navigation/config/MCP grant 批次仍在执行，requirement/race 两批尚未开始。
- Run #2986 整体 IN_PROGRESS；三个基础 Job SUCCESS。不能因 AI Studio 已失败就把 AI Dev 尚未执行的步骤提前判失败。


## 十三、2026-12-10 13:05：AI Chat Provider 模型目录等待超时的证据边界补充

### 最新日志可确认的事实
- Run #2986 AI Studio Job 148904829580 的失败栈明确停在 E2E spec 第 114 行创建的 `page.waitForResponse(providerModelsResponse)`，120 秒内没有观察到匹配的响应；不是在模型目录响应体断言处失败，也不是在模型选项渲染断言处失败。
- PR head spec SHA `ba9458339607c6e7a12a8d2c77a01b6b41a8f802` 在登录前已注册 page.route mocks，并创建 Provider list 与 model catalog 的 waitForResponse；模型目录路由 pattern 为 `**/ai/v1/chat/providers/*/models`。失败点是匹配响应未出现。
- Admin HTTP 客户端默认 baseURL 为 `/api`，Vite 将 `/api` rewrite 后转发网关；因此不能只凭 path pattern 文字就断言 route glob 不匹配，也不能推断后端接口一定 404。
- AI Assistant 页面 provider 加载 effect 会先调用 `fetchAiChatProviders`，再对返回 providers 调用 `fetchAiChatProviderModels(providerKey)`。失败意味着 E2E 没观察到对应模型目录响应；目前缺少 request/route handler/console 级证据，尚不能区分“请求未发出、route handler 未命中、请求中途失败或响应被取消”。
- Backend main 的 `AiChatProviderCatalogController` 明确声明 `GET /ai/v1/chat/providers/{providerKey}/models` 且要求 fully authenticated；`DynamicModelCatalogService` 对上游模型目录请求有 8 秒 timeout，错误会映射为 502。对应 Controller contract test 与 DynamicModelCatalogServiceTest 已存在；它们不是此次 E2E 的运行证据。

### 当前判断
- **已证实**：120 秒没有匹配的浏览器 response；spec 失败发生在响应等待阶段。
- **未证实**：实际模型目录请求是否发出、是否命中 Playwright route、是否抵达网关/AI Dev Controller、是否遭遇浏览器请求取消。
- 暂不修改后端 Provider Controller 或放宽 8 秒上游超时。下一次可执行验收应在同一测试中记录 `page.on('request')`、`requestfailed`、`response`，并在 route handler 中写入命中标记；waitForResponse 采用有限等待后输出这些诊断，避免再次只有 120 秒 timeout。
- AI Dev Job 148904829523 当前仍在第一个 navigation/config/MCP grant batch；requirement/race 尚 pending。没有新的 step/log 断言证据，继续记 IN_PROGRESS。


## 十四、2026-12-10 13:08：UniApp 分支范围核验

- 重新读取 GitHub branches API：`jake1012wj/uniapp-master` 当前仅有 `main` 分支，HEAD `ee35b924b5fe4a81a657618eb195369614233787`。因此此前对 UniApp 默认分支的 Refresh 调用方检查已覆盖该仓库当前全部远端分支，不存在尚未检查的同仓库功能分支。
- 这仍不排除外部仓库、其他组织、未公开/未连接仓库或已分发客户端；真实移动端调用方与 Idempotency-Key 重试复用契约继续 NOT_LOCATED。
- 不因“当前仓库只有 main”而把客户端不存在作为事实，也不放宽 Refresh writer 安全门禁。


## 十五、2026-12-10 13:18：Run #2986 再次刷新与主线/PR 边界

### Run #2986 最新状态
- Admin main 当前 HEAD：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`；Backend main 当前 HEAD：`608899c194e80187daccdfd7dbf3546e803937c5`。
- Admin 仓库当前没有 OPEN PR。PR #436 仍遵循此前用户关闭决定，不重开、不创建替代 PR 绕过。
- Run #2986 基础三个 Job 仍 SUCCESS；AI Studio/video Job `148904829580` 为 FAILURE；AI Dev Job `148904829523` 仍 IN_PROGRESS。
- AI Dev 第一个 navigation/config/MCP grant batch 仍 IN_PROGRESS；requirement analysis 与 proposal/request race 仍 PENDING。最新 logs API 返回空内容，Run artifacts 仍为空；当前没有新失败断言或可审查 trace，故只能记录 IN_PROGRESS / NOT_VERIFIED。
- AI Studio picker 的失败仍在 `waitForResponse` 120 秒等待阶段；video failed-segment retry 为 1 passed。没有新增证据改变先前根因边界。

### 本轮新增 Backend 验收基础设施结论
- Backend 当前 root POM 和 onevue-auth POM 未发现 Testcontainers 依赖；现有 integration 测试依赖外部专用 PostgreSQL/Redis 环境变量。
- Outbox 真实 PostgreSQL IT 的隔离数据库、独立 app/admin 凭据、Redis 显式开关/主机/端口，以及 Worker.runOnce() 真实驱动入口已核实。
- Code History 跨基础设施测试方案已追加第七节，提交见本次并行记录关联的方案更新；Backend Issue #1559 已追加评论说明先做真实 PG+Redis Worker ACK 故障恢复场景，A/C 保持真实服务链路要求。
- 因当前对话没有可验证的专用 PostgreSQL/Redis 端点和隔离凭据，场景 A/B/C 均 NOT_RUN；没有执行 Maven/Failsafe。

### 运行状态声明
- 本轮未执行本地 Maven、Playwright、PostgreSQL 或 Redis 测试。
- 没有新增产品代码提交；仅更新 Code History 与 Issue 证据说明。


## 十六、2026-12-10 13:42：Admin main Run #2982 深入失败日志与 PR #436 分支问题区分

- Admin main 精确 SHA `b48bb799e09e4ba4f8a2633bb5197e1ea0057d77` 的 Push Run #2982 / `48383335470` 已完成，基础 Typecheck/build、Changed admin page standard、Admin page standard unit tests 三个 Job SUCCESS；AI Dev 和 AI Studio E2E Job FAILURE。
- AI Dev Job `148618779991`：navigation/config/MCP 命令运行 26 个用例，日志失败清单 17 项；失败主要落在授权管理按钮缺失、初始任务/项目 fixture 不可见、workspace-binding GET 未观察到、表格数据 0 行等前置装载问题。Requirement analysis 单用例 365 秒后失败，明确 `dispatched=[]` 且 `requestFailed=[]`，应先查前端是否触发请求，不应归因于模型推理慢。Proposal race 批次 16 项中 15 失败、1 跳过；15 个失败全部在 `task.title` / proposal title fixture 初始可见性断言，race 行为没有真正执行，不能统计成 15 个并发逻辑缺陷。
- AI Studio Job `148618780109`：Picker 可见，但选择 `Local Ollama · qwen3.5:latest` 选项等待 120 秒超时；测试源码有三个 API mock，但本次日志无 route-hit 诊断，暂不能确定具体 mock 未命中还是 UI state 未更新。视频 failed-segment retry 1 passed（2.6 秒），其它步骤因前置失败跳过。
- 证据保存根因需区分：Run #2982 AI Dev traces 已生成且上传步骤发现 30 文件，随后明确被 GitHub Actions Artifact storage quota 拒绝；PR #436 / Run #2986 则有共享默认 outputDir 被后续 Playwright invocation 清理的独立问题。
- 已把精确日志结论和修复顺序补充到 Code History `knowledge/e2e-acceptance-failure-catalog.md`。本轮未修改产品代码、未执行本地测试；以上是 GitHub Actions 真实日志分析。


## 十七、2026-12-10 13:48：Run #2986 AI Dev 第一批已失败，需求分析批次开始

- 最新 Jobs/steps 刷新：AI Dev Job `148904829523` 的 `Run AI Dev navigation, configuration and MCP grant E2E` 已 `completed / failure`；`Run AI Dev requirement analysis review E2E` 已从 pending 转为 `in_progress`；`Run AI Dev proposal/request race E2E` 仍 `pending`。
- 本轮 logs API 对 AI Dev Job 仍返回空内容，暂时没有第一批测试的失败断言、计数或 trace 可分析。不能把 Admin main Run #2982 的失败用例或 PR #436 的结果直接继承到当前 PR head SHA `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`。
- Run #2986 三个基础 Job 仍 SUCCESS；AI Studio/video Job `148904829580` FAILURE；AI Dev Job整体 IN_PROGRESS；Run artifacts 仍为空。
- 当前第一批状态 `FAILURE / NOT_VERIFIED`（Job failure 已确定，具体测试根因因日志不可用而 NOT_VERIFIED）；第二批 `IN_PROGRESS`；第三批 `PENDING`。
- Admin main Run #2982 的详细失败归因已单独归档到 `knowledge/e2e-acceptance-failure-catalog.md`，不可混淆不同 SHA、不同 run。


## 十八、2026-12-10 13:53：Run #2986 AI Dev 第二批失败、第三批执行中

### 精确运行状态
- Admin PR Run #2986 / ID `48469179527`，PR head SHA `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`，Run overall 仍 `in_progress`。
- 三个基础 Job：Admin page standard unit tests、Changed admin page standard、Typecheck and build 均 `completed / success`。
- AI Studio/video Job `148904829580`：`completed / failure`。步骤级证据：AI Chat picker `completed / failure`；video last-frame continuation、authenticated Studio、AI Configuration、historical restore、T2I/I2I、image editor、Wan、segment live refresh 均 skipped；failed-segment retry 单独 `completed / success`。日志再次确认 picker 在 spec 第 114 行 `page.waitForResponse(providerModelsResponse)` 120 秒超时，`1 failed`；retry `1 passed (2.2s)`。
- AI Dev Job `148904829523`：navigation/config/MCP 第一批 `completed / failure`；requirement analysis 第二批已 `completed / failure`；proposal/request race 第三批 `in_progress`。cleanup、日志 dump、evidence upload 等后续步骤尚 pending。
- AI Dev 当前 Job logs 下载端点返回 BlobNotFound/404（该 Job 尚未完成），因此本次无法取得第二批测试断言/计数；不可臆测其具体失败根因，也不能继承 main Run #2982 的失败栈。
- Run artifacts API 仍为空；不能声称已有 trace。

### 验收判定
- 当前精确 PR head 已确定至少 AI Dev 两个独立 E2E 批次失败，但具体测试级根因仍 `NOT_VERIFIED`；第三批 race 尚未完成。
- 不重复基础三个 SUCCESS，不把独立视频 retry 的 PASS 归入整体 AI Studio PASS。
- 等第三批结束并完成 cleanup/evidence 后，优先取完整 Job logs 与 trace，逐项核对测试名、断言、请求事件、route hit 和 fixture。若日志仍不可取，明确标注证据不可用，不用旧 SHA 的失败记录替代。


## 十九、2026-12-10 14:05：Run #2986 最终终态与三批 AI Dev 完整统计

- Run #2986 / `48469179527` / PR head `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a` 已 `completed / failure`。三个基础 Job SUCCESS，AI Dev 与 AI Studio/video 两个 E2E Job FAILURE；Artifacts API 为空。
- AI Dev navigation/config/MCP 批次：26 tests，17 failed / 7 passed / 2 skipped（18.2m）。MCP 授权管理 3 个用例均 120 秒等待按钮失败；多个 Task fixture 初始不可见；TEST_DESIGN 控件等待超时；workspace-binding GET 无响应；workspace-binding fixture 不可见；403 页面 locator 不存在；Remote Git metadata fixture 不可见；分页预期行数 0。失败根因尚需 route/request/permission/fixture diagnostics，不能按单项业务 bug 分拆。
- AI Dev requirement analysis：1 failed（6.1m），错误 `dispatched=[]`、`requestFailed=[]`；浏览器未观察到需求分析 POST，优先查点击/权限/事件 handler 与 request listener，不应继续延长 timeout。
- AI Dev proposal race：16 tests，15 failed / 1 skipped；15 个失败均在 task/proposal fixture title 的初始可见性断言，核心 race 断言未执行。
- AI Dev 失败 trace/error-context 已生成，上传 step 识别 30 文件，但 GitHub Actions Artifact storage quota 拒绝上传；这是配额导致证据不可下载，不是 trace 未生成。
- AI Studio：picker 1 failed（120s waitForResponse），video failed-segment retry 1 passed（2.2s），其他 Studio/video 步骤 skipped。
- 完整失败分层、证据限制、修复顺序已归档 `knowledge/e2e-acceptance-failure-catalog.md`。PR #436 保持用户关闭状态。



## 二十、2026-12-10 继续推进：精确 SHA 前端装载链静态复核与可执行诊断要求

### 基线与当前仓库状态

- Admin PR #436 head：`3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`，PR CLOSED / NOT MERGED；Run #2986（`48469179527`）COMPLETED / FAILURE。
- Admin main：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`；当前没有 OPEN PR。Admin Issue #435 仍 OPEN，承接 E2E 根因修复。
- Backend main：`608899c194e80187daccdfd7dbf3546e803937c5`。Backend 最新提交仍是此前已验收的 Refresh Replay v2 startup guard；本轮未发现新的产品代码提交。
- Code History main 在本轮开始前已包含 Run #2986 最终失败归档（提交 `70d7d42ea4361f61d8481d51c2494bb6d404b7f3`）及 MCP/模型目录诊断边界（`e6dd76b2d19f6a32d55f9c205f7016b3460eaeb8`）。

### Admin 精确 SHA 源码复核

本轮通过 GitHub raw 源码读取以下精确 SHA 文件（只读静态检查，没有执行浏览器测试）：

- `src/api/aiDevWorkbench.ts`
- `src/pages/admin/AiDevWorkbenchPage.tsx`
- `src/pages/admin/AiAssistantPage.tsx`

确认的前端请求链：

1. AI Dev 项目列表由 `fetchAiDevProjects()` 请求 `GET /ai-dev/v1/projects`。
2. 项目变更后，`refreshSessions(projectId)` 先清空 sessions/tasks/sessionId，再请求 `GET /ai-dev/v1/projects/{projectId}/sessions`；成功后才选择 session。
3. session 变化后，`refreshTasks(projectId, sessionId)` 清空 tasks，再请求 `GET /ai-dev/v1/projects/{projectId}/sessions/{sessionId}/tasks`。
4. 任务需求分析 API wrapper 是 `POST /ai-dev/v1/tasks/{taskId}/requirements/analyze`，使用 `AI_DEV_MODEL_REQUEST_TIMEOUT_MS`；wrapper 的存在不证明 UI handler 已触发。
5. AI Assistant 的 Provider effect 先请求 `fetchAiChatProviders()`，然后对每个 provider 并行调用 `fetchAiChatProviderModels(providerKey)`；模型 options 只有在目录 Promise 完成后才写入 state。单个目录请求失败时仅回退到 provider.defaultModel（若存在），Provider list 整体失败则 options 置空。

### 对 Run #2986 失败的严格解释

- 任务/提案 fixture 标题不可见与上述分层装载链一致：若项目列表、会话列表或任务列表任一 mock 未命中、返回 envelope 不符或响应为空，下游状态会被清空，最终 title locator 不可见。但本轮静态源码不能证明哪一个 API mock 实际未命中，不能据此宣称已找到根因。
- 需求分析日志的 `dispatched=[]`、`requestFailed=[]` 表明浏览器监听器未观察到预期请求；下一步必须先证明点击/handler 被执行，再检查请求发出。不能只改 API timeout。
- MCP 授权入口失败必须先分别记录页面加载完成、当前用户权限码、MCP server/manifest 查询结果、工具表格行数及授权按钮是否渲染；不能仅改 locator 名称或放宽权限。
- Provider 模型目录超时目前只证明 120 秒没有观察到匹配 response。必须同步采集 request、requestfailed、response、route handler hit、Provider list 响应 providerKey、模型目录 URL/status 和最终 options 数量，才能区分请求未发出、mock 未命中、请求失败/取消与 UI state 未更新。
- 由于 #436 已关闭，本轮没有向该分支推送代码，也没有新建替代 PR 绕过关闭决定。上述诊断要求应由后续获授权的新工作分支在 Admin Issue #435 下实施。

### 下一轮 E2E 修复的最小证据契约

每个关键 route mock 必须有独立计数和响应摘要（不得记录 token/secret）：

| 链路 | 必须记录的事件 | 失败时最少诊断 |
|---|---|---|
| AI Dev projects | request + route hit + response | HTTP status、envelope 成功标志、项目数量 |
| AI Dev sessions | request + route hit + response | projectId、HTTP status、会话数量 |
| AI Dev tasks | request + route hit + response | projectId/sessionId、HTTP status、任务数量 |
| Workspace binding | 项目创建 POST + binding GET | 创建返回 projectId、GET 是否发出、status |
| Requirement analysis | 点击动作 + handler 标记 + POST request/response | taskId、是否派发、status；不得记录凭据 |
| MCP grant | server/manifest 请求 + 权限快照 + DOM 行数 | 当前权限码、manifest 数、按钮可见性 |
| Provider catalog | providers request/response + 每个 models route hit/request/response | providerKey、status、模型数、最终 option 数 |

- Playwright listener 必须在触发页面动作/挂载请求前注册；route handler 应显式写入命中标记。
- 等待使用有限 timeout；超时错误必须附带上述诊断摘要，禁止再次只输出长时间 waitForResponse timeout。
- 每个独立 Playwright invocation 使用唯一 `--output` 目录，避免后续 invocation 清理前序 trace；上传范围与保留周期需结合 Actions storage quota 处理。
- fixture 恢复后才运行 proposal/request race 核心断言；若 fixture 未建立，该用例应以清晰的 setup failure 结束，不能统计为 race 逻辑失败。
- 不重复 Run #2986 三个基础 Job 的既有 PASS；修复后的 exact-head 定向 E2E 和受影响共享检查才需要重新执行。

### 并行任务与状态

- Admin #435：保持 OPEN；当前修复优先级为 fixture 请求链 → MCP 权限/manifest → requirement dispatch → Provider catalog diagnostics；各项按独立证据修复。
- Admin #425：AdminListPage 全量迁移率仍 NOT_VERIFIED；ConfigPage PR #426 的 typecheck/lint/build/E2E 不能因 PR 存在而视为 PASS。应先刷新该 PR exact-head workflow，再按候选页批次迁移。
- Admin #386 / Backend #1464：继续复用 RolePage 已存在的统一授权树 GET；当前主要差距仍是 MenuPage 资源树整合、角色授权聚合写入/revision 和真实数据权限 PEP，不能重复实现已存在的 RolePage snapshot GET。
- Backend #1559：真实 PostgreSQL + Redis Worker ACK 故障恢复优先；A/B/C 跨基础设施场景仍 NOT_RUN，缺少隔离测试端点与凭据，不访问共享/生产环境。
- Backend #1600：真实移动端调用方与 Idempotency-Key 客户端重试协议仍未定位；不局部切换 Refresh writer、不在线懒迁移、不双写。
- 本轮没有本地 checkout/Runner 执行环境，也没有执行 Playwright、Maven、PostgreSQL 或 Redis；没有产品代码提交。静态源码结论不作为运行验收 PASS。


## 二十一、2026-12-10：AdminListPage 全量盘点与 ConfigPage 验收状态纠偏

### 最新主干与精确执行证据

- Admin main：b48bb799e09e4ba4f8a2633bb5197e1ea0057d77。
- 当前 Admin 无 OPEN PR；PR #426 已 MERGED，PR #429 CLOSED / NOT MERGED；不得把 #429 当作当前待合并修复。
- PR #429 精确 head：d8065bdfe2f36a94ed3dc6e644d4173509950d55，Run #48313339679。
- Run #48313339679 的三个基础 Job 均 COMPLETED / SUCCESS：
  - Admin page standard unit tests：18/18 PASS，0 failed，0 skipped。
  - Changed admin page standard：SUCCESS。
  - Typecheck and build：SUCCESS，步骤包含 TypeScript project references、full repository lint audit、changed quick-sampler ESLint、guard syntax/unit tests、changed-page enforcement、Vite build。
- 同一 Run 的 AI Dev isolation E2E 和 AI Studio E2E 均 FAILURE；AI Studio failed-segment retry 子测试 1 passed（2.6s），Picker 仍失败。Run artifacts API 为空；AI Dev 日志明确上传因 Actions storage quota hit 失败。
- Admin main Run #2982（48383335470，SHA b48bb799e09e4ba4f8a2633bb5197e1ea0057d77）的 Typecheck/build、Changed page standard、Admin page standard unit tests 三个 Job 也全部 SUCCESS；AI Dev 与 AI Studio E2E 两个 Job FAILURE。不可把 E2E 失败归因于 TypeScript/build，也不可把基础 Job SUCCESS 推广成整个 Run PASS。

### ConfigPage 迁移纠偏

- PR #426 已 MERGED，ConfigPage 已进入 main 并使用 AdminListPage。
- PR #429 关闭且未合并；其修复与 main 已存在的语法结构等价，不能继续称其为待合并修复。
- Admin main 精确 SHA b48bb799e09e4ba4f8a2633bb5197e1ea0057d77 的 ConfigPage blob 1ae984fd8643c4dd8a1675d98fe3c5ca47b366a9 已读取，末尾函数返回表达式和函数体闭合结构完整。
- 因此 ConfigPage 的 TypeScript/build 已被后续 main Run 的基础 Job 覆盖为 PASS；但 ConfigPage 专项 E2E 未在上述 Run 中执行，保持 NOT_RUN。不要再引用 PR #426 最初的旧队列状态或旧 TS1005 记录当作当前状态。

### AdminListPage 全量盘点的真实结果

Run #48313339679 / Job 148336042419 执行命令：node tools/check-admin-page-standard.mjs --all。
- 结果日志：候选页面 89、识别列表页 61、标准入口 5、特殊例外 1。
- 同 Job 的 guard 单测：18 tests，18 pass，0 fail，0 skipped。
- --all 步骤标记为 non-blocking migration report；它列出未迁移候选，但不会因存量迁移不完整使该 Job 失败。因此这不是 61 个列表页已全部迁移，也不是全量门禁 PASS。
- 当前 main Git tree 统计 src/pages/admin 下直接 TSX 页面文件 89 个（排除 components 子目录）；这是文件数，不等于列表页数量。
- 报告列出的未迁移候选包括 AdminLevelPage、AiConfigurationPage、AiDevDeliveryPage、AiDevWorkbenchPage、AiStudioEnginesPage、AiStudioExecutionsPage、AiStudioModelCenterPage、AiStudioModelProfilesPage、AiStudioOllamaPage、AiStudioWorkflowsPage、AreaPage、AuditPage、Bpm 系列、CacheMonitorPage、DataMonitorPage、DataSourcePage、DbTablePage、DictPage、FilePage、I18nPage、JobPage、McpToolGrantPanel、MenuPage、RolePage、UserPage 等。该输出需逐页分类，不能把每个组件文件机械视为 CRUD 页面。
- 下一步应先取得 --all 完整清单并分类为普通 CRUD 列表、复杂业务列表、非列表/面板组件；对真实 CRUD 页面按业务域迁移，复杂页面先补齐框架扩展点或给出具体中文 special 理由。不得为了过门禁滥加例外。

### AI Dev E2E 的可复用失败归因补充

Run #48383335470 / Job 148618779991 的日志再次确认：
- 导航/配置/MCP 批次：17 failed、2 skipped、7 passed（18.2m）。具体失败包含 TEST_DESIGN 下拉中找不到项目、workspace-binding GET 等待 120 秒未观察到、trusted workspace 元数据不可见、403 页面 locator 不存在、分页项目行数为 0，以及多个授权入口点击超时。
- Requirement analysis：等待 365 秒，dispatched=[]、requestFailed=[]；优先定位 UI handler/事件和权限，不延长等待。
- Proposal/request race：15 failed、1 skipped，失败主要是 task title 初始 fixture 不可见（包括多个 proposal race test）；race 行为没有进入断言阶段，不能把 15 项写成 15 个并发业务 bug。
- Preserve evidence 结束，但 artifact upload 因 GitHub Actions storage quota hit 失败。
- 这些日志来自 main Run #2982 SHA；PR #436 / Run #2986 的同类失败应保留各自精确 SHA 证据，不混为同一次执行。

### 下一步

1. AdminListPage：先分类 61 个列表页，按标准 CRUD 优先，复杂页后置；全量门禁仍 NOT_VERIFIED。
2. AI Dev：在获授权的新分支增加 route-hit/request/response 诊断，先修 fixture setup，再运行 proposal race 核心断言。
3. AI Studio：补 Provider/model catalog request 与 route-hit 诊断；保留视频 retry 的既有 PASS，不重复基础成功测试。
4. Admin #435：更新本节纠偏与执行数据，避免 Issue 继续引用旧 PR 队列状态。
5. Backend：继续优先真实 PG+Redis Worker ACK 恢复、业务事务回滚和 Gateway 跨层验证；当前环境不足时保持 NOT_RUN。
6. 本轮只执行 GitHub 日志/源码读取和文档归档，没有本地 checkout、Playwright、Maven、PG 或 Redis 执行；没有产品代码提交。

## 二十二、2026-12-10：Admin 最新 PR head 与 Backend CI 真实基础设施证据

### Admin 最新运行（Run #2986）
- PR #436 仍 CLOSED / NOT MERGED；head SHA 3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a；对应 Run 48469179527，整体 FAILURE。该分支不重开、不合并、不创建替代 PR 绕过关闭决定。
- 三个基础 Job 全部 SUCCESS：Admin page standard unit tests、Changed admin page standard、Typecheck and build。Typecheck/build 还通过 BFF session expiry response contract 测试。
- AI Dev Job 148904829523：导航/配置/MCP、需求分析、proposal/request race 三个步骤均 FAILURE。最新 proposal/request race 仍为 15 failed、1 skipped，失败均在 proposal/task/session fixture 文本初始不可见，未进入 race 业务断言；artifact upload 仍因 Actions storage quota hit 失败。
- AI Studio Job 148904829580：per-conversation model picker 在等待 /ai/v1/chat/providers/chat-local/models response 120 秒后失败；视频 failed-segment retry 子测试 1 passed（2.2s）；其他步骤跳过。此轮日志没有 request/route-hit 标记，不能断言请求没发出或 mock glob 未命中。
- 当前 fix/e2e-ai-chat-provider-model-picker-readiness 分支 head 仍精确指向 3b4cee...；没有新的产品修复提交。Admin main 仍 b48bb799...。

### Backend CI 真实 PG/Redis 证据（Run #9738）
- Backend main SHA 608899c194e80187daccdfd7dbf3546e803937c5，Run 48461631244 COMPLETED / SUCCESS；Unit tests、PostgreSQL integration tests、Alert adapter security smoke 三 Job 全部 SUCCESS。
- PostgreSQL integration job 148872538483 的真实 CI 依赖环境已启用 Redis：ONEVUE_TEST_REDIS_ENABLED=true，host 127.0.0.1，动态端口 52495（仅记录端口事实，不可在本轮后续尝试连接该已销毁 CI 环境）。
- 日志汇总：TOTAL tests=569 failures=0 errors=0 skipped=1；AI_DEV_TOTAL tests=123 failures=0 errors=0 skipped=1。
- 已 PASS 的关键集成类包括 AuthVersionOutboxRepositoryPostgresIT 7/7、AuthVersionOutboxPostgresIT 1/1、MobileRefreshTokenRotationStoreIT 16/16、RedisAuthSessionStoreIT 5/5、RedisAuthAttemptLimiterIT 7/7，以及 RBAC User/Office scope、MenuDataPolicyRepository、PermissionRepository locking 等 PostgreSQL IT。
- 这些证据证明 CI 已具备一次性隔离 PostgreSQL + Redis 服务编排，且相关 repository/store 集成套件真实执行成功。它不证明 Outbox Worker ACK 失败恢复、RoleService 业务事务 + Producer 原子性、Gateway 旧 JWT 撤权跨层链路已覆盖；这些仍是待新增场景。
- 因 CI 有真实隔离依赖，后续不再把“本地缺少端点/凭据”描述成“项目没有可用真实集成环境”。应将新增 B/A/C 测试接入既有 PostgreSQL integration job，复用其 run-scoped disposable DB/Redis 与 XML 汇总门禁。

### 下一步收敛
1. Admin #435：fixture setup 与页面初始装载为第一优先；模型目录需要 request/route-hit/response 三类证据；不得重跑基础三个成功 Job。
2. Backend #1559：优先新增 Worker + Repository + Redis ProjectionStore 的 ACK transient failure/reclaim/idempotent projection/terminal delivery 集成场景；在同一 CI disposable services 中执行。之后补真实 RoleService 事务回滚与 Gateway filter chain。
3. 本节只使用已完成 GitHub Actions logs/branch/ref 元数据；没有重跑测试、连接已销毁 CI Redis 或修改产品代码。
## 2026-12-10 Run #2986 日志二次复核
- Admin workflow run ID `48469179527`，run #2986，head SHA `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`，最终 FAILURE。
- 基础 Jobs：Admin page standard unit tests、Changed admin page standard、Typecheck and build 均 SUCCESS。
- AI Dev Job `148904829523`：15 failed、1 skipped。15 个用例共同卡在 `e2e/ai-dev-proposal-request-race.spec.ts:1344` 等待任务 fixture `Proposal detail race fixture` 可见（10 秒超时），尚未执行各自 race 核心断言。错误上下文：`test-results/ai-dev-proposal-request-ra-eccdc-so-revoke-remains-available-chrome/error-context.md`；trace 同目录 `trace.zip`。结论是前置 fixture 未显示，不能归因为业务 race 回归。
- AI Studio/Chat Job `148904829580`：AI Chat model picker 1 failed，精确等待 `GET /ai/v1/chat/providers/chat-local/models` 的 `page.waitForResponse` 120 秒超时（spec 第 114-116 行）；现有日志未证明请求未发出，也未证明 mock 未命中，需补 route-hit/request/requestfailed/response 状态与响应体诊断。
- 同 Job 独立 video segment retry E2E：1 passed，2.2s；保留 PASS，不因同 Job 其他测试失败而重复执行。
- artifact storage quota hit 属于归档基础设施限制，不作为产品测试失败原因。
- 已在 Admin Issue #435 留中文证据评论 ID `7577201885`。PR #436 已由用户主动关闭，遵守不重开、不创建替代 PR 绕过关闭的约束。
## 源码静态复核补充：AI Dev fixture 与 AI Chat route（2026-12-10）
- AI Dev 失败断言：`e2e/ai-dev-proposal-request-race.spec.ts:1344`。用例已在 1290-1304 注册 projects/sessions/tasks route；tasks fixture path `/ai-dev/v1/projects/501/sessions/502/tasks` 与 `src/api/aiDevWorkbench.ts` 的 `fetchAiDevTasks(projectId, sessionId)` 路径结构一致，响应 `{code:200,data:[task]}`；页面 `AiDevWorkbenchPage.refreshTasks` 在 project/session 选择完成后加载，Table 标题列 `dataIndex: title`。静态证据不能证明 glob 不匹配或响应体不兼容，runtime 根因仍未验证。
- AI Chat 当前 spec 已注册 `**/ai/v1/chat/providers/*/models` route，`chat-local` 单段路径表面匹配。旧日志只能证明 waitForResponse 超时，不能证明 request 未发出或 route 未命中。
- 诊断要求：关键 route-hit 计数；监听 request/response/requestfailed、状态码、响应体摘要、pageerror/console error；AI Dev 记录 projects/sessions/tasks 请求顺序、URL、method、状态、解包数据条数、projectId/sessionId；AI Chat 记录 providers/models 请求发出/命中/响应和 picker loading/error/options。
- 不延长 timeout、不 skip、不削弱 race 断言。视频失败段重试 1 PASS 保留，不重复验收。
- Admin PR #436 保持 CLOSED；仅源码分析，不创建替代 PR。Admin Issue #435 评论 ID `7577658850`。

## 二十三、2026-12-10 14:00：再次核验 Admin main 与 E2E 分批状态

### 精确运行状态

- Admin main 当前精确 SHA：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`。
- PR #436：CLOSED / NOT MERGED；不重开、不向关闭分支推送、不创建替代 PR 绕过关闭决定。
- Run #2986：`48469179527`，head SHA `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`，最终 FAILURE。
- 三个基础 Job 均为 SUCCESS：
  - Admin page standard unit tests：Job `148902729302`。
  - Changed admin page standard：Job `148902729504`。
  - Typecheck and build：Job `148902729539`；实际步骤包含 TypeScript project references、全仓 lint、变更文件 ESLint、Admin page guard syntax/unit tests、BFF session expiry contract、changed-page enforcement、Vite build，均 SUCCESS。
- AI Dev isolation E2E：Job `148904829523`，FAILURE；分批测试统计与根因沿用 Issue #435 最新日志复核，不重复推断：navigation/config/MCP 26 tests（17 failed / 7 passed / 2 skipped）；requirement analysis 1 failed；proposal/request race 16 tests（15 failed / 1 skipped）。Proposal race 15 个失败均停在任务 fixture 初始可见性断言，race 核心断言未执行；需求分析日志为 `dispatched=[]`、`requestFailed=[]`；MCP 授权入口问题需结合权限/manifest/DOM 诊断。
- AI Studio/video E2E：Job `148904829580`，FAILURE；model picker 1 failed，等待 `GET /ai/v1/chat/providers/chat-local/models` response 120 秒超时；同 Job 的独立 video failed-segment retry 1 passed（2.2s），保留此 PASS，不重复执行；其他后续步骤因前置失败跳过。
- Run artifacts 为空的原因之一为 GitHub Actions artifact storage quota hit；已有日志中的 trace 路径不能当作可下载 Artifact。

### 对本轮执行的边界纠偏

- 上述基础 Job SUCCESS 不覆盖 AI Dev/AI Studio E2E FAILURE，Run #2986 整体仍为 FAILURE。
- 旧 Run #2982 的失败统计不可直接套用到 Run #2986；不同 SHA 的测试结果分开记录。
- 不以 120 秒 timeout 推断请求未发出；必须采集 request、requestfailed、response、route-hit、响应状态/模型数量和 picker options。
- 不以 fixture title 不可见推断 route glob 不匹配；需记录 projects/sessions/tasks 请求顺序、route-hit、HTTP status、envelope 与返回数量。
- 本次只刷新 GitHub Jobs、steps、Issue #435/#425 评论和 main 源码状态；没有本地 checkout、Playwright、Maven、PostgreSQL 或 Redis 执行，没有产品代码提交。

### 下一轮动作

1. 在 Issue #435 约束下继续根因诊断；先 projects → sessions → tasks fixture，再 MCP 权限/manifest，再 requirement dispatch，再 Provider catalog。
2. 仅运行受影响的定向 E2E 和其必要共享检查；不重跑本 Run 已 PASS 的三个基础 Job。
3. 每个 E2E invocation 使用唯一输出目录；失败输出必须包含 route-hit/request/response/pageerror 摘要，避免 Actions artifact 配额问题吞掉唯一诊断证据。
4. AdminListPage 继续按 Issue #425 的 61 个识别列表页逐页分类；`--all` 是 non-blocking inventory report，不是全量迁移完成门禁。
5. 未在本地 Runner 执行的命令继续标记 NOT_RUN；不将 GitHub hosted/self-hosted workflow 结果伪装成本地执行。


## 二十四、2026-12-10：Admin main E2E 装载链二次静态核验

### 精确源码基线

- Admin main：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`。
- AI Dev race spec：`e2e/ai-dev-proposal-request-race.spec.ts`，blob `f876fa867f9d816ae43b0a30cbeb1d9bab11be38`。
- AI Dev API：`src/api/aiDevWorkbench.ts`，blob `c2240ec96cf565b9ce3dd1828451656a945b70ea`。
- AI Dev page：`src/pages/admin/AiDevWorkbenchPage.tsx`（本次按 main 读取）。
- AI Chat picker spec：`e2e/ai-chat-per-conversation-model-picker.spec.ts`，blob `87e25a3455ebf27c427c64ad15269393e5e103f3`。
- AI Chat page：`src/pages/admin/AiAssistantPage.tsx`，blob `b9af6d84dabf623d82b036941e21d82f57ec92d9`。
- AI Chat API：`src/api/ai.ts`（本次按 main 读取）。

### AI Dev fixture 的页面状态依赖链

源码确认 `AiDevWorkbenchPage` 在 `section === 'tasks'` 时存在明确的串行状态依赖：

1. 首次 effect 调用 `refreshProjects()`；请求成功后写入 projects，并将 projectId 设为当前有效选择或第一条项目 ID。
2. projectId 变化后，第二个 effect 才调用 `refreshSessions(projectId)`；该函数在发请求前清空 sessions、tasks、sessionId。
3. sessions 响应成功后写入 sessions，并将 sessionId 设为当前有效选择或第一条会话 ID。
4. projectId 与 sessionId 均存在且 section 为 tasks 时，第三个 effect 才调用 `refreshTasks(projectId, sessionId)`；该函数在发请求前清空 tasks。
5. 页面任务标题最终来自 tasks 表格数据，因此 task fixture 可见性是 projects → sessions → tasks 三层状态全部成功后的结果，不是单一 tasks route 的孤立断言。

这使得下一次运行必须分别记录三个接口的请求、route handler 命中、HTTP status、envelope code、data 类型/数量，以及最终 projectId/sessionId/taskCount。只看到 tasks route 已注册，不能证明它已触发；只看到 response waiter 超时，也不能证明 route glob 不匹配。任何上游为空、异常或响应结构不符都会阻断下游请求。

### AI Chat Provider 目录的 UI 就绪状态

- `AiAssistantPage` 将 Provider 列表和模型目录放在独立 effect 中：先调用 `fetchAiChatProviders()`，再对每个 provider 并行调用 `fetchAiChatProviderModels(providerKey)`，成功后才写入 `providerModelOptions`。
- 页面初始渲染时 `providerModelOptions` 为空；Provider 目录 effect 没有独立的 loading/error 可见状态与页面选择器可用性绑定。现有 `modelsLoading` 状态只由 legacy model inventory effect 设置，不能单独代表动态 Provider catalog 已就绪。
- 当前 main 的 picker E2E 在 picker 可见后立即打开并选择动态选项，没有先断言 Provider GET 与 models GET 已完成。这是明确的测试时序薄弱点，但不能据此解释 Run #2986 的 120 秒 response timeout；Run #2986 仍需 request/requestfailed/response/route-hit 运行时事件才能区分未派发、未命中、失败/取消和 UI state 未更新。
- 不允许仅延长 timeout。测试应在触发前注册网络监听，记录两类 GET 的 request/route-hit/response/status/body 摘要，并在 options 数量与目标 option 可见后再执行选择。

### 本轮执行边界与下一步

- 本轮完成 GitHub main 源码静态读取和调用链复核；未修改产品代码，未执行 Playwright、本地 Runner、Maven、PostgreSQL 或 Redis。
- Admin #435 继续 OPEN；PR #436 继续 CLOSED / NOT MERGED。不得重开关闭 PR，也不得通过替代 PR 绕过关闭决定。
- 下一次有授权的实现工作，应先为 AI Dev 三层 fixture 加运行时诊断，再单独加固 AI Chat Provider catalog 的 ready-state 测试；两个子任务独立验收，不互相阻塞。
- 已通过的基础三项 Job及独立 video retry PASS 均保留，不重复执行。

## 二十五、2026-12-10：PR #436 exact-head Provider 等待器复核补充

### 精确分支证据

- 已关闭 PR #436 的失败 head：`3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`，状态 CLOSED / NOT MERGED；只读审计，不重开、不推送、不创建替代 PR。
- 该 head 的 `e2e/ai-chat-per-conversation-model-picker.spec.ts` blob：`ba9458339607c6e7a12a8d2c77a01b6b41a8f802`。
- `AiAssistantPage.tsx` 与 main blob 相同：`b9af6d84dabf623d82b036941e21d82f57ec92d9`；Provider catalog effect 没有发生代码变化。

### AI Chat 失败不是“等待器注册太晚”

- PR #436 head 的 Provider list 与 models response observers 均在 `page.goto`、登录动作之前注册；两个对应 route mock 也在导航之前安装。因此 Run #2986 的 120 秒 models response 超时不能简单归因为 waiter 安装晚。
- Provider list mock 明确返回 `chat-local`；models mock 明确返回 `chat-local` 的 `llama3.1:latest` 与 `qwen3.5:latest`。但该测试没有记录两个 route handler 的 hit 次数，也没有 request/requestfailed/response 事件、实际 Provider 响应体摘要、pageerror/console error 或组件挂载标记。
- 目前仍无法区分：AI Assistant 页面未挂载、Provider list 请求/解包未成功、模型目录 GET 未发出/失败/取消、route 未命中或页面状态未更新。禁止将某一种推断写成已证实根因。

### AI Dev fixture 保持独立诊断

- proposal/request race spec 的项目、会话、任务 route 均在登录前安装，且静态 URL 与 API path 对齐；但仍缺少 route-hit/request/response/status/data-count 运行时证据。
- task 标题可见仍依赖 projects → sessions → tasks 状态链；fixture 不可见先记为 setup/fixture failure，不得把未执行的 race 核心断言计为业务 race failure。

### 执行边界

- 本节为 exact-head 与 main 文件只读比较，并已在 Admin Issue #435 评论补充；未修改产品代码，未执行 Playwright。PR #436 继续 CLOSED / NOT MERGED。
## 二十六、2026-12-10：Run #2986 原始 E2E Job 日志二次拆分

### AI Dev Job `148904829523`

- 登录预检的 `/api/auth/session/me` 返回 401（18ms），登录页 331ms 正常渲染；这是未登录态预检，不证明登录后的权限和页面数据加载成功。
- MCP grant / workbench 多条用例出现 `locator.click` 120 秒超时；页面数据用例找不到 `trusted-workspace-01`、`Bound metadata project`、`.ant-result-403` 和分页项目行。需要区分菜单/路由/权限/fixture/请求问题，不能统归为 MCP 后端故障。
- task pause/cancel contract 多条用例在 `Planning transition race task` 初始可见性断言失败；pause/cancel race 核心断言没有执行。
- Workbench API flow 在等待 workspace-binding GET response 时 120 秒超时。需要同时观察项目 POST、workspace-binding GET route hit、requestfailed、HTTP status、响应 envelope 与最终页面状态。
- Requirement analysis 用例 365 秒后仍未观察到 `initial requirement analysis` 模型阶段响应；原始日志明确 `dispatched=[]`、`requestFailed=[]`。先查点击 handler/请求 dispatch、任务状态、代理入口和容器到 Provider 路径；不能直接归因推理慢。
- Proposal/request race 15 个失败均在 task/project/session fixture 初始可见性断言；不得计为 15 个业务竞态断言失败。

### AI Studio/video Job `148904829580`

- AI Chat picker 在等待 `GET /ai/v1/chat/providers/chat-local/models` response 120 秒后超时；当前没有 route-hit/request/requestfailed/response status 证据，不能判定是未发请求、mock 未命中、Provider list 解包失败或页面未进入加载链。
- 独立 video failed-segment retry SUCCESS，保留该 PASS；其他后续 AI Studio/video E2E 因前置失败而 SKIPPED，不得算作 PASS。

### 后续最小执行契约

1. AI Dev 先记录页面挂载、菜单路由、用户权限和 projects/sessions/tasks 请求链，再修复 fixture/授权。
2. Requirement analysis 先定位 handler 与 dispatch，确认请求进入代理/后端后再追 Provider 网络链。
3. AI Chat 分别记录 providers list 与 models catalog 的 route-hit、request/requestfailed/response/status/body/options，并显式等待 catalog-ready。
4. 保留已通过 video retry 和基础 unit/typecheck，不重复跑共享检查。

原始证据来自 Admin Run `48469179527` 的 AI Dev Job `148904829523` 与 AI Studio/video Job `148904829580`。本节为原始 Job 日志复核；未修改产品代码、未执行本地 Playwright。PR #436 继续 CLOSED / NOT MERGED。Admin Issue #435 评论 ID `7578545619`。

## 二十七、2026-12-10：关闭 PR 后的 Admin 验收边界再次核对

- Admin Issue #435 仍 OPEN，记录 Run #2986（head `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`）中 AI Dev 与 AI Studio/video E2E 失败。
- Run #2986 的 AI Dev / AI Studio 失败属于该 exact head 的历史证据；不将其转移为 main 当前失败，也不继承旧 head 的基础 Job PASS 到其他 SHA。
- PR #436 当前 CLOSED / NOT MERGED。遵守关闭决定：不重开、不向关闭分支推送、不创建替代 PR 绕过。
- Admin Issue #435 的 AI Chat 诊断仍缺 Provider list/models route-hit、request/requestfailed/response、页面挂载和最终 options 数；AI Dev 诊断仍缺 projects→sessions→tasks 的逐层请求与最终 ID/count。
- 因 PR 已关闭，本轮只记录最小诊断契约，不修改产品代码或测试文件；等待用户明确指定新的工作分支/验收载体后再执行。已通过的 video retry、基础 typecheck/build/unit 不重复运行。

执行边界：本节为 GitHub issue/PR/run 状态核对与历史记录；没有运行 Playwright，也没有修改 Admin 产品代码。
