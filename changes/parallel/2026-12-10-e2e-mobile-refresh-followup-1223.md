# 2026-12-10 12:23 验收刷新与移动端 Refresh 调用方源码定位

## 一、Admin PR #436 / E2E

- PR：`jake1012wj/onevue-admin#436`，OPEN / Draft，head `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`。
- Run #2985：ID `48468293849`，触发 SHA `a70c1ecaed42968e1534538aa0a9f11fe17d3b3c`。
  - 基础 Job SUCCESS：Admin page standard unit tests `148887933596`；Typecheck and build `148887933782`；Changed admin page standard `148887933889`。
  - AI Dev E2E `148888379057`：刷新时仍 IN_PROGRESS；第 9 步导航/配置/MCP grant 正在运行；第 10 步需求分析、第 11 步 Proposal/Request race 均 PENDING。
  - AI Studio/video E2E `148888378892`：QUEUED。
  - Job logs 再次返回 Azure BlobNotFound 404，RequestId `a7cdf9ba-d01e-000f-1d5e-8828eb000000`，时间 `2026-12-10T04:23:07Z`；Run artifacts 返回空数组。无可用 Playwright 断言日志/trace，测试计数 NOT_VERIFIED。
- Run #2986：ID `48469179527`，head SHA `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`，状态 PENDING，Jobs 仍为空；PR concurrency 修复尚未 exact-head 验收。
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

## 三、本轮执行边界

- 本轮执行 GitHub 源码、分支、Issue、Actions 状态读取；未执行本地 Maven/Redis/Playwright 命令。
- 无新增产品代码提交；无本地测试退出码/测试计数。
- Admin Run #2985 E2E：IN_PROGRESS / NOT_VERIFIED；AI Studio/video：QUEUED / NOT_RUN；Run #2986：PENDING / NOT_RUN。
- Backend #1600 端到端轮换：NOT_IMPLEMENTED / NOT_VERIFIED；真实移动端调用方及 Idempotency-Key 契约：NOT_LOCATED。
