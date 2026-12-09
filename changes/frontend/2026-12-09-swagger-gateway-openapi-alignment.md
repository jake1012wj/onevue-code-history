# Swagger 前端入口与系统服务网关路径配套（2026-12-09）

## 本轮发现
- 前端 PR #433 的默认地址为 `/system/swagger-ui.html` 和 `/system/v3/api-docs`。
- 检查 `onevue-gateway/src/main/resources/application-local.yml` 后确认 Gateway 的 `/system/**` 路由将原始路径直接转发到 onevue-system，没有 StripPrefix 或 RewritePath。
- onevue-system 原先未配置 Springdoc 路径前缀，因此 Springdoc 默认根路径和 Gateway 的 `/system/**` 不匹配。仅增加前端 iframe 会造成默认文档入口无法可靠访问。
- BPM 也引入 Springdoc UI，但当前没有证据证明 AI Chat / AI Dev / AI Studio 等服务都已经提供 Springdoc；前端默认文档入口当前只覆盖系统服务，不应宣称全平台 API 文档已齐全。

## 本轮代码
- Backend 新建 PR #1595：`fix/system-openapi-gateway-paths`。
- HEAD：`e7f87bd5c33434dbab29ac50088733b6d0c76c57`。
- 修改 `onevue-system/src/main/resources/application.yml` 根级 Springdoc 配置：
  - `springdoc.api-docs.path=/system/v3/api-docs`
  - `springdoc.swagger-ui.path=/system/swagger-ui.html`
- PR Draft/OPEN、mergeable=true、未合并；当前 HEAD 无 workflow runs / combined status。
- 前端 PR #433 描述已补充后端配套依赖、验收边界及服务覆盖范围说明。

## 现有验收状态
- 前端 PR #433 HEAD `d820e271386473e82193753c59315ae303b75877`：Run `48343195025` 仍 QUEUED，三个 Job 均 QUEUED，未有构建/测试结果。
- Backend AI Auth PR #1594 HEAD `3ffdc31bd40a5ccd7b0fd0065fba8a39e4eab6e3`：Run `48341158459` PENDING，Jobs 为空；真实 Redis/PostgreSQL 和 BFF/Gateway 同 Cookie E2E 未验证。
- 本轮没有本地 Maven/npm 执行证据，也没有真实网关运行时请求证据。
- PR #1595 必须验证 Swagger UI 的静态资源与 config URL、OpenAPI JSON URL，以及登录 Cookie 和业务接口授权边界。
