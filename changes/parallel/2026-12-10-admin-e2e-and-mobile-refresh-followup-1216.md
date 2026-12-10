# 2026-12-10 12:16：Admin E2E 与 Mobile Refresh Token 复核

## Admin PR #436

- AI Chat observer 修复 SHA：`a70c1ecaed42968e1534538aa0a9f11fe17d3b3c`。
- Run #2985 / ID `48468293849`：基础三项 Job SUCCESS：
  - Unit guard Job `148887933596`
  - Typecheck / lint / build Job `148887933782`
  - Changed-page guard Job `148887933889`
- AI Dev E2E Job `148888379057` 仍 IN_PROGRESS；第 9 步“Run AI Dev navigation, configuration and MCP grant E2E”仍 IN_PROGRESS；需求分析与 proposal/request race 两步仍 PENDING。
- AI Studio/video E2E Job `148888378892` 仍 QUEUED。
- 对 AI Dev Job 再次获取日志，GitHub 返回 Azure BlobNotFound 404（RequestId `f0af7ebf-501e-00ff-165d-88612d000000`，时间 `2026-12-10T04:16:28Z`）；Run artifacts API 返回空数组。当前无法取得 Playwright 断言级日志或 trace，不能统计通过/失败数。
- workflow 并发修复 SHA `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a` 对应 Run #2986 / ID `48469179527` 仍 PENDING，Jobs API 返回空数组。
- 已重新读取该 SHA 的 `.github/workflows/frontend-ci.yml`，blob `8d9095a8c98d1b90e24050b0d409afe95b10650e`。顶层配置为同 ref concurrency group，PR 事件 `cancel-in-progress=false`，其他事件仍允许取消旧 Run。配置源码正确，但该修复仍未获得 exact-head CI 结果，NOT_RUN / NOT_VERIFIED。
- E2E 命令仍将 6 个 spec 串行放入同一命令（`--workers=1`，`--global-timeout 1500000`）；后续需求分析和 proposal/request race 依次等待该步骤完成。仅记录执行结构，不推断产品功能失败。
- 本轮未修改 Admin 产品代码、未重跑测试、未合并 PR；PR #436 保持 Draft。

## Backend Issue #1600

- Backend main HEAD 仍为 `608899c194e80187daccdfd7dbf3546e803937c5`；最新提交列表没有发现更新的 main commit。
- 重新按正确路径读取 `onevue-auth/src/main/java/com/onevue/auth/mobile/MobileLoginController.java`，blob `0d073341477c88fad22ecb43ad30c40198c6ef22`。
- Controller 构造器仍未注入 RotationStore/Cipher；内部 `RefreshRequest` 仍只有 `refreshToken`、`deviceId`。因此 Controller 仍未接入 Reserve/Commit/Release 和响应 Replay。
- 本轮尝试在 `jake1012wj/uniapp-master` 搜索 `refreshToken`、`/auth/mobile/refresh` 及在 Admin 搜索 refresh token，GitHub code search 均未返回结果。该结果只表示当前搜索索引未命中，不能证明不存在真实移动端调用方。
- Issue #1600 保持 OPEN；未提交局部 Controller 改动，未启用 Replay v2。禁止在线懒迁移和新旧双 writer 的安全边界不变。

## 本轮执行边界

- 本轮实际执行：GitHub Actions Jobs/Steps/Logs/Artifacts 刷新；workflow 精确 SHA 文件读取；Backend Controller 精确 SHA 文件读取；GitHub code search。
- 没有本地命令执行，没有新增测试，没有产品代码提交。
- 未验证事项继续标记 NOT_RUN / NOT_VERIFIED；不得把 QUEUED、IN_PROGRESS、无日志或空 artifacts 计作 PASS。
