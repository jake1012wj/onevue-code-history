# OneVue 全部后端服务 Swagger/OpenAPI 覆盖（2026-12-09）

## 目标与范围
用户要求所有模块具备 Swagger。盘点 backend 仓库中的 Spring Boot 入口后，确认 8 个可独立运行服务：
- onevue-gateway
- onevue-auth
- onevue-system
- onevue-file
- onevue-bpm
- onevue-ai-chat
- onevue-ai-dev
- onevue-ai-studio

共享库/测试支持模块（onevue-ai-config、onevue-ai-core、onevue-common、onevue-framework、onevue-fencing、onevue-test-support、onevue-ai-test-support）不独立启动、无独立监听端口；它们的 Controller 如被服务扫描，应归属宿主服务的 OpenAPI 文档，不创建虚构的独立 Swagger URL。

## 后端实现
- Backend PR #1596：`https://github.com/jake1012wj/onevue-webflux/pull/1596`
- 分支：`feat/all-services-openapi`
- HEAD：`fcc706af0ae96aad1431406c2860cb52d4ecfabb`
- 基于最新 main `82f21bbdbb49bec8c4872ac84eaa8f12b8f9b14c`。
- WebFlux 服务使用 `springdoc-openapi-starter-webflux-ui`；BPM MVC 服务使用 `springdoc-openapi-starter-webmvc-ui`；版本由根 POM 管理。
- 各服务配置与 Gateway 路由前缀对应的 Swagger UI / OpenAPI JSON 路径，并关闭默认外部 Swagger 示例地址。
- 文档端点沿用现有服务安全链；没有放宽业务 API 的认证规则。Auth 的 `/auth/**` 原有 permitAll 规则意味着 Auth 文档端点也在该既有公开路径范围内。

## 八个服务入口
| 服务 | Swagger UI | OpenAPI JSON |
|---|---|---|
| Gateway | `/swagger-ui.html` | `/v3/api-docs` |
| Auth | `/auth/swagger-ui.html` | `/auth/v3/api-docs` |
| System | `/system/swagger-ui.html` | `/system/v3/api-docs` |
| File | `/file/swagger-ui.html` | `/file/v3/api-docs` |
| BPM | `/bpm/swagger-ui.html` | `/bpm/v3/api-docs` |
| AI Chat | `/ai/swagger-ui.html` | `/ai/v3/api-docs` |
| AI Dev | `/ai-dev/swagger-ui.html` | `/ai-dev/v3/api-docs` |
| AI Studio | `/ai/studio/swagger-ui.html` | `/ai/studio/v3/api-docs` |

## 前端实现
- Frontend PR #433：`https://github.com/jake1012wj/onevue-admin/pull/433`
- 最新 HEAD：`0c6b721850d56f2d6e078459654f9bb41bd20857`
- Swagger 页面增加 8 个服务选择项，切换时同步 Swagger UI 与 OpenAPI JSON 地址；支持自定义两个地址。
- 页面不改变 BFF 会话或 API 拦截器。

## PR / CI 状态
- Backend PR #1596 Draft/OPEN，mergeable=true。Run `48346419592` QUEUED，三个 Jobs 均 QUEUED，尚无执行结果。
- Frontend PR #433 Draft/OPEN，mergeable=true。Run `48345855588` PENDING，三个 Jobs 均 QUEUED，尚无执行结果。
- 早期 Backend PR #1595 因基于过期 main 被新 PR #1596 替代并关闭，避免重复验收。
- 本轮没有本地 Maven/npm 执行证据，也没有真实 Gateway 环境的八服务联调证据。

## 后续验收清单
1. 全仓 Maven compile/test/package，确认 WebFlux 与 MVC Springdoc starter 的依赖兼容和启动自动配置。
2. 八个服务分别直连验证 swagger-ui、swagger-config、swagger-ui 静态资源、OpenAPI JSON。
3. 经 Gateway 验证路径前缀转发与 Swagger UI 所引用资源 URL；特别检查 UI 资源是否落到未代理的根路径。
4. 验证 Swagger iframe 的 CSP / X-Frame-Options。
5. 用真实 Cookie/JWT 测试 Try it out；确认业务 API 未授权仍拒绝，文档端点访问边界符合安全策略。
6. 统计每个 Controller 的 `@Tag`、`@Operation`、参数/响应 `@Schema`、示例、错误码和鉴权说明覆盖率；运行 UI/JSON 能力不等于接口描述完整。
7. 对公共库中的接口/Controller 归属进行扫描，确保宿主服务组件扫描确实收录，不遗漏。


## 服务级 OpenAPI 元数据补充
- 在 AI Chat、AI Dev、AI Studio、Auth、File、BPM、Gateway 增加各自中文服务标题/说明和认证方案组件。
- AI Chat / AI Dev / AI Studio / File / BPM 使用 Bearer JWT；Auth 使用 BFF Session Cookie + CSRF Header；Gateway 同时提供 Bearer、Cookie、CSRF 方案；System 继续使用既有 OpenAPI 配置。
- 这些配置只建立服务级描述与可选择的认证方案，不代表每个操作已经完整绑定 SecurityRequirement，也不代表所有 Controller 参数、响应和错误码注解齐全。
- 最新 Backend PR #1596 HEAD 为 `f17c60cdc4e19cba60163d9387ffb74b4301de0e`。PR 仍 Draft；对应 CI 需按最新 SHA 重新刷新，当前没有测试通过证据。

## 最新补充（服务级认证方案）
- AI Chat、AI Dev、AI Studio、File、BPM 的 OpenAPI Components 同时提供 Bearer JWT、BFF Session Cookie、CSRF Header 三种认证方案；Auth 提供 Cookie + CSRF；Gateway 提供 Bearer + Cookie + CSRF；System 提供 Bearer + Cookie 两种全局可选认证方案，并将 Cookie 作为 Bearer 的替代项。
- AI Dev 的 `SecurityVerifyFilter` 仍要求经过 Gateway 的请求携带网关签名；该过滤器未被放宽。Swagger 经 Gateway 使用时必须验证 Gateway 确实为 UI、swagger-config、静态资源和 Try it out 请求正确签名。
- Backend PR #1596 最新 HEAD：`3dd4c9d4fa1e9c78eb93a8c3c4fdb17b6c67361b`；Run `48347634179` PENDING，Jobs 尚未分配。
- Frontend PR #433 HEAD：`0c6b721850d56f2d6e078459654f9bb41bd20857`；Run `48345855588` PENDING，三个 Jobs QUEUED。
- Backend PR #1594 已由 GitHub 合并，merge commit `27a43d16ace56a1b2d20f82fbcd3b3ded56bf523`；该 merge commit 尚无可用 workflow run 证据，不能因此声称完整 BFF/Redis/PostgreSQL/Gateway 端到端验收通过。

## 实验 Boot 4 应用纳入范围
- 进一步扫描所有 Maven POM 与 Spring Boot Application 入口，发现 `experiment/boot4/overlay/ai/AiApplication.java` 是独立可执行的 Boot 4 实验 AI 应用。
- 已在 `experiment/boot4/modules/ai/pom.xml` 增加 Springdoc WebFlux UI 依赖，并新增实验专用 OpenAPI 元数据类；与生产 8 个服务分开标识，默认根路径文档入口。
- 其余 `experiment/boot4/modules/auth/file/gateway/system` 等是从生产模块映射源代码的构建模块，没有独立 Application 入口，不单独创建 Swagger 站点。
- Backend PR #1596 最新 HEAD：`fcdd253459ab21b0eced7a0efd44eafb12d257d1`；仍需检查此最新 SHA 的 CI 结果和运行时验证。

## 本轮新增的网关可用性修复
- 真实检查 Nacos 配置发现，Gateway 的 dev/prod 显式路由原来均未包含 `onevue-bpm`；虽然 BPM 本身有 Swagger 依赖和 /bpm 文档路径，经过 Gateway 仍不可达。已在两份 Nacos 配置加入 `lb://onevue-bpm`、`Path=/bpm/**`，local profile 原本已有该路由。
- 发现 Gateway `SecurityHeadersWebFilter` 对所有页面统一设置 `X-Frame-Options: DENY` 与 CSP `frame-ancestors 'none'`，会阻断前端 iframe Swagger 工作台。现仅对 Swagger UI HTML 入口（`/swagger-ui.html`、各服务前缀下的 `/swagger-ui.html`、Swagger UI index）设置 `SAMEORIGIN` + `frame-ancestors 'self'`；业务 API、OpenAPI JSON 和其他页面仍为 DENY/none。
- 新增 `SecurityHeadersWebFilterTest`，覆盖 Swagger UI 同源嵌入成功边界和业务接口/OpenAPI JSON 不可嵌入边界。
- 前端页面目录增加 Boot 4 AI 实验服务选择项，独立地址由 `VITE_BOOT4_AI_SWAGGER_UI_URL`、`VITE_BOOT4_AI_OPENAPI_JSON_URL` 配置；没有臆造实验服务端口。
- Backend PR #1596 最新 HEAD：`60ea6a543a15feec36e2a494c8f36036bdc35c43`；Frontend PR #433 最新 HEAD：`94cd66a647849cc2cc0cbbb59cf1b34e11177333`。
- 上述最新 SHA 均尚无 CI 完成证据；不声称 Maven、前端构建或真实网关联调通过。


## 最新主线重整与 PR #1597
- 旧 Backend PR #1596 分支基于 `82f21bb...`，期间 main 前进 18 个提交并发生分叉。未强推旧分支；新建 `feat/all-services-openapi-current`，以最新 main `c7c0be95ad941f68cf328be0febc3050fc1533b0` 为基线，逐文件保留尚需的 14 项改动并保留主线已合入的 Swagger 基础配置。
- 新 Backend PR #1597：`https://github.com/jake1012wj/onevue-webflux/pull/1597`，HEAD `95bb3a9db8f27d802528edaa7585c0847c3a06ca`，Draft/OPEN，mergeable=true。旧 #1596 已关闭（未合并），后续验收只跟踪 #1597。
- 新 PR 包含 14 个文件：2 份 Nacos BPM 路由、Boot 4 AI 实验依赖/元数据、7 个服务 OpenAPI 元数据配置、Gateway Swagger iframe 安全头修复和回归测试、System 认证方案扩展。
- Backend CI Run `48350748649` QUEUED，尚未执行；没有 Maven 通过证据。
