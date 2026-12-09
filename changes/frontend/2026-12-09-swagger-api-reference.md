# 前端 Swagger API 接口展示页（2026-12-10 状态刷新）

## 需求与实现

在 OneVue Admin 前端提供独立 Swagger 接口展示页，作为前后端接口对接、接口核对和联调参照。

- 仓库：`jake1012wj/onevue-admin`
- PR：[#433](https://github.com/jake1012wj/onevue-admin/pull/433)
- 页面：`src/pages/admin/ApiDocsPage.tsx`
- 菜单：系统管理 -> 设置 -> 接口文档
- 服务目录：Gateway、Auth、System、File、BPM、AI Chat、AI Dev、AI Studio；Boot 4 AI 实验服务使用独立环境变量配置。
- 能力：Swagger UI iframe、服务切换、Swagger UI/OpenAPI JSON 地址覆盖、HTTP/HTTPS 地址校验、刷新、打开新窗口、复制地址、JSON 直达。
- 地址环境变量：`VITE_SWAGGER_UI_URL`、`VITE_OPENAPI_JSON_URL`；Boot 4 AI 实验服务：`VITE_BOOT4_AI_SWAGGER_UI_URL`、`VITE_BOOT4_AI_OPENAPI_JSON_URL`。
- 页面提供 BFF Cookie/CSRF、请求头、响应契约和跨域 Cookie 限制说明；菜单文案支持中英文。

## PR 与 CI 状态（精确 SHA）

- PR #433 已合并；merge commit：`fcc557386d2684c035f3e0ce97d64e392881d99d`。
- 对该精确 merge SHA 查询 push workflow，Run `48352181188`（frontend-ci，run number 2977）。
- 2026-12-10 最新读取的三个 jobs 均为 QUEUED：Typecheck and build、Admin page standard unit tests、Changed admin page standard。
- 当前没有可核验的 TypeScript/build、单测或变更页标准测试 PASS 证据。PR 已合并不代表验收通过。
- 本轮没有运行本地前端测试，也没有真实浏览器/Gateway 联调。

## 后端联调依赖与阻塞

后端 PR [#1597](https://github.com/jake1012wj/onevue-webflux/pull/1597) 尚为 Draft/Open，HEAD `95bb3a9db8f27d802528edaa7585c0847c3a06ca`。与当前 main 比较：

- compare status：`diverged`
- PR ahead：14 commits
- main ahead：36 commits
- 当前 main commit：`b67023b6f4038da808b0b6a917c2dd6d5f4262c1`
- merge-base：`c7c0be95ad941f68cf328be0febc3050fc1533b0`

PR API 返回 `mergeable=true` 不等于分支已同步；必须先以当前 main 重整分支，再执行测试与验收。

Backend workflow Run `48350748649`：最新 job 快照为 Alert adapter security smoke = IN_PROGRESS，Unit tests = QUEUED，PostgreSQL integration tests = QUEUED。Run 顶层状态仍显示 QUEUED；没有任何可核验 PASS 结论。日志读取接口本轮返回 404，不能推断成功或失败。

## 后端 Swagger 验收门禁

1. OpenAPI security scheme 定义必须绑定到实际 operation；不能只定义 bearer/cookie/CSRF scheme。
2. 按真实 Controller 策略区分公开 Auth 端点、Bearer JWT、BFF Cookie、只读与写操作；仅对确实要求的 BFF 写操作声明 CSRF。
3. Gateway 集成测试覆盖 Swagger redirect、swagger-config、JS/CSS、OpenAPI JSON 和普通业务 API 的安全响应头。
4. 八个生产服务逐一通过 Gateway 验证 UI、文档 JSON、静态资源、认证和 Try it out。
5. 真实浏览器验证同源 iframe 的 CSP/X-Frame-Options、BFF Cookie/CSRF 行为；不能以 Filter 单测替代。
6. 记录精确 SHA、命令、退出码、测试数、失败细节和日志位置。QUEUED/PENDING/CANCELLED 不算 PASS。

## 本轮边界

本轮只刷新验收状态与 Code History 文档；没有修改前后端产品代码，没有执行本地 Maven/npm 测试，没有合并或部署。
