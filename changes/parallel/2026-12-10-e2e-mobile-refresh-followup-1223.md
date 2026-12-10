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
