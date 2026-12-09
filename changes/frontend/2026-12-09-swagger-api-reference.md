# 前端 Swagger API 接口展示页（2026-12-09）

## 需求
在 OneVue Admin 前端增加独立的 Swagger 接口展示页面，作为前后端接口对接和联调参照。

## 实现
- 仓库：`jake1012wj/onevue-admin`
- PR：#433（Draft / OPEN）
- 分支：`feature/frontend-swagger-api-reference`
- 当前 HEAD：`d820e271386473e82193753c59315ae303b75877`
- 新增 `src/pages/admin/ApiDocsPage.tsx`，复用后端 Springdoc Swagger UI，不新增 Swagger UI npm 依赖。
- 页面入口加入“系统管理 -> 设置 -> 接口文档”，注册 `apiDocs` hash route。
- 提供 Swagger UI iframe、环境地址覆盖、页面地址切换、打开新窗口、复制地址、OpenAPI JSON 直达。
- 地址只允许 HTTP/HTTPS，空地址与脚本协议拒绝。
- 默认基于 `apiBaseUrl()`，指向系统服务网关路径 `/system/swagger-ui.html` 与 `/system/v3/api-docs`；支持 `VITE_SWAGGER_UI_URL`、`VITE_OPENAPI_JSON_URL` 覆盖。
- 补充 BFF Cookie/CSRF、请求头、响应契约和跨域 Cookie 限制说明；新增中英文菜单文案。

## 后端依据
- Backend `onevue-system/src/main/java/com/onevue/system/config/OpenApiConfiguration.java` 已配置系统服务 OpenAPI 元数据和 Bearer JWT 安全方案。
- Gateway local 路由将 `/system/**` 转发到 onevue-system；前端 API base URL 在开发环境使用 `/api` 代理并剥离前缀。
- 部署环境如网关路径不同，可用上述两个 Vite 环境变量覆盖文档地址。

## 验收状态
- 前端 PR #433 最新 SHA `d820e271...` 的 frontend-ci Run `48343195025` 为 QUEUED；3 个 Job（Changed admin page standard、Admin page standard unit tests、Typecheck and build）均 QUEUED。
- 之前 SHA `cdc057e...` 对应 Run `48343010893` 已 CANCELLED，不能用于最新 SHA 验收。
- 最新 SHA combined status 为空；TypeScript/build、lint、E2E 和真实网关 Swagger iframe 联调均尚未取得通过证据。
- 需要在真实环境验证 `/api/system/swagger-ui.html`、`/api/system/v3/api-docs`、iframe CSP/X-Frame-Options、Cookie/CSRF 行为。
- PR 保持 Draft，不合并、不部署。


## Swagger 服务目录扩展
- 前端 Swagger 工作台增加 Boot 4 AI 实验服务选项，地址通过 `VITE_BOOT4_AI_SWAGGER_UI_URL` 与 `VITE_BOOT4_AI_OPENAPI_JSON_URL` 注入；不猜测实验服务端口。
- Frontend PR #433 最新 HEAD `94cd66a647849cc2cc0cbbb59cf1b34e11177333`，Draft/OPEN，mergeable=true；Run `48349113256` QUEUED，Typecheck/build、单测和变更页面标准检查均 QUEUED。
- 前端页面是否能真实展示，仍取决于 Gateway 对 Swagger UI HTML 的同源 iframe 安全头例外；后端 PR #1597 已针对该问题修复，但尚待 CI 和真实浏览器联调。
