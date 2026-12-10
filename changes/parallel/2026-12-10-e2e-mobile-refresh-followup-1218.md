# 2026-12-10 12:18：E2E 长任务与移动端刷新协议再次刷新

## Admin PR #436 / Issue #435

### Run #2985（ID `48468293849`，observer 修复 SHA `a70c1ecaed42968e1534538aa0a9f11fe17d3b3c`）

最新 Jobs API 返回：
- Admin page standard unit tests Job `148887933596`：completed / success；guard syntax、guard unit tests、全量页面 inventory 步骤均 success。
- Typecheck and build Job `148887933782`：completed / success；TypeScript project references、Full repository lint audit、changed quick-sampler ESLint、guard tests、BFF session expiry response contract、page standard enforcement、Vite build 均 success。
- Changed admin page standard Job `148887933889`：completed / success。
- AI Dev E2E Job `148888379057`：仍 in_progress。第 9 步导航/配置/MCP grant E2E 仍 in_progress；第 10 步 requirement analysis、第 11 步 proposal/request race 仍 pending。
- AI Studio/video E2E Job `148888378892`：仍 queued。
- Run artifacts API 返回空数组；再次读取 AI Dev Job logs 返回 Azure BlobNotFound 404（RequestId `da0967a7-601e-00fc-685d-88622a000000`，时间 `2026-12-10T04:18:36Z`）。没有断言级日志/trace。
- Run #2986（workflow 修复 SHA `3b4cee781c28c63e3d44fc4c29fc2abb36dc4f7a`）Jobs API 仍返回空数组；仍不可验收。
- 不将上述三个基础 Job 的 PASS 外推到 E2E，也不把 queued/pending 记为 PASS。

### Issue #435 当前验收背景

重新读取 Issue #435 正文，Run #2982 的历史 17 个 AI Dev 失败类别包括 MCP 授权按钮、task/proposal fixture、TEST_DESIGN mock project、workspace binding 请求、分页数据、需求分析请求未 dispatch 等；AI Chat 的首个失败是模型下拉缺少 `Local Ollama · qwen3.5:latest`。这些是旧 Run #2982 的历史证据，不可当作 Run #2985 的当前失败。视频片段 retry 在旧 Run 中独立 SUCCESS，不重复验收。

## Backend Issue #1600

- 重新读取 Issue #1600：仍 OPEN，P0 DoD 仍要求 Reserve/Commit/Release、响应 AES-GCM Replay、登录/注销/踢设备一致性及真实 Redis 多实例故障注入。
- Backend main 仍以已核查 SHA `608899c194e80187daccdfd7dbf3546e803937c5` 为当前证据基线；Controller 仍未接入 RotationStore/Cipher，客户端幂等键和迁移方案仍未确定。
- 对 UniApp 仓库 `refreshToken` 与 `/auth/mobile/refresh` 再次 code search 均无命中。当前搜索索引未命中不构成不存在客户端调用方的证明。
- 不做局部 Refresh writer，不启用 Replay v2，不采用旧 key 在线懒迁移或新旧双 writer。

## 本轮执行记录

- 实际调用：Run #2985/#2986 Jobs API、Run #2985 artifacts API、AI Dev Job steps/logs API、Issue #435/#1600 fetch、UniApp code search。
- 没有本地 Maven/Playwright 命令执行，没有新增产品代码提交。
- Code History 此记录本身为验收状态归档；未运行测试。
- PR #436 继续 Draft；Issue #435、#1600 保持 OPEN。