# 2026-12-10 Swagger 当前 main 八服务矩阵（第一轮静态盘点）

## 基线与边界

- 仓库：`jake1012wj/onevue-webflux`
- Backend main：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- 盘点方式：通过 GitHub Contents API 读取 main 文件；没有本地检出，也未执行 Maven 或运行时 HTTP。
- 范围：Gateway/Auth/System/File/BPM/AI Chat/AI Dev/AI Studio。
- 本轮结论是静态配置存在性和 OpenAPI 认证声明一致性，不代表服务已启动或 Gateway 路由已验证。

## 八服务依赖、文档路径和认证方案初步矩阵

| 服务 | springdoc module POM | api-docs path | swagger-ui path | OpenAPI schemes | Global security requirement |
|---|---|---|---|---|---|
| Gateway | WebFlux UI present | `/v3/api-docs` | `/swagger-ui.html` | 本轮未读取 Gateway OpenAPI bean | 未确认 |
| Auth | WebFlux UI present | 当前文件未读取 | 当前文件未读取 | Cookie + CSRF | 未设置 |
| System | WebFlux UI present | 当前文件未读取 | 当前文件未读取 | Bearer + Cookie + CSRF | Bearer OR Cookie |
| File | WebFlux UI present | `/file/v3/api-docs` | `/file/swagger-ui.html` | Bearer + Cookie + CSRF | 未设置 |
| BPM | **WebMVC UI present**（不是 WebFlux UI） | `/bpm/v3/api-docs` | `/bpm/swagger-ui.html` | Bearer + Cookie + CSRF | 未设置 |
| AI Chat | WebFlux UI present | `/ai/v3/api-docs` | `/ai/swagger-ui.html` | Bearer + Cookie + CSRF | 未设置 |
| AI Dev | WebFlux UI present | `/ai-dev/v3/api-docs` | `/ai-dev/swagger-ui.html` | Bearer + Cookie + CSRF | 未设置 |
| AI Studio | WebFlux UI present | `/ai/studio/v3/api-docs` | `/ai/studio/swagger-ui.html` | Bearer + Cookie + CSRF | 未设置 |

### POM 证据（module POM blob SHA）

- Gateway `23afc052721b55dd0f96a83e12c19204641a3b66`
- Auth `9ce7217cee935dd6e48edd7abf0408678b17b627`
- System `7e3fad4a665b07e22b1cee8499aefaf96e37a777`
- File `81477e9f7eb66c7eeb4304a9da1ee4ed6401b1aa`
- BPM `ec8a1fcc0ea11332fb4e3d8f8c896597c2a802d9`
- AI Chat `1e47953d978dd5ad58e0b764c803fb7a53d26572`
- AI Dev `c734fbd83d861508fdbb5d764b837b27f1a1f707`
- AI Studio `9457c457aeeb043d2c9b8aec80fe1eca994b9e46`

### application.yml 与 OpenAPIConfiguration 证据

- Gateway application.yml blob `4212e7333e7336e6864b59a7eeec43289906e0c9`：显式 /v3/api-docs 与 /swagger-ui.html。
- System OpenApiConfiguration blob `97cb8c5658511b12f944522a56773550d80f4f54`：声明 bearerAuth、onevueSession、csrfToken，并全局添加两个 SecurityRequirement。OpenAPI SecurityRequirement 列表表达 OR 关系，因此当前是 Bearer OR Cookie，并非两者同时要求；且没有按操作区分公开接口和写请求 CSRF。
- Auth OpenApiConfiguration blob `7432613e5f2c51f4f7ae45c3c7f0282afb1ace92`：声明 Cookie + CSRF scheme，无 global security item。
- File OpenApiConfiguration blob `9300042aaf826cc8e55b9f661aed0fc212340b79`：声明 Bearer + Cookie + CSRF scheme，无 global security item。
- BPM OpenApiConfiguration blob `e323076c213300368c82173139bb7cc8756e8909`：声明 Bearer + Cookie + CSRF scheme，无 global security item。
- AI Chat OpenApiConfiguration blob `a1ee61711dceae44222d98e4f162522f5a0a6eac`：声明 Bearer + Cookie + CSRF scheme，无 global security item。
- AI Dev OpenApiConfiguration blob `425ebc5ce6183778307ac0efd7ce7353f6ff45a6`：声明 Bearer + Cookie + CSRF scheme，无 global security item。
- AI Studio OpenApiConfiguration blob `f98ae69213bcf5d45b4f09664af492f3eb51c378`：声明 Bearer + Cookie + CSRF scheme，无 global security item。
- AI Chat application.yml blob `7308c0dec8bf3612f663a53aa5a940040fcaf91b`：/ai/v3/api-docs、/ai/swagger-ui.html。
- AI Dev application.yml blob `482a861d34b89248e38b35d803401a26e2f9b786`：/ai-dev/v3/api-docs、/ai-dev/swagger-ui.html。
- AI Studio application.yml blob `3bb903edb5e0bbda336f3dcbb5c6901288d08b6f`：/ai/studio/v3/api-docs、/ai/studio/swagger-ui.html。
- File application.yml blob `d85b9191fe95029f26ec8cf439a37fb9f7d46955`：/file/v3/api-docs、/file/swagger-ui.html。
- BPM application.yml blob `6957668afc4fac220a5ccda018273f3998f33c66`：/bpm/v3/api-docs、/bpm/swagger-ui.html。

## 已确认的风险与优先级

### P0：Operation-level security 契约不一致

System 是目前唯一已读到全局 security requirement 的业务服务；其他六个业务服务只声明 scheme，没有默认 requirement。可能导致不同文档对受保护操作的呈现不一致。不能简单给所有操作添加全局认证，因为 Auth 登录/OAuth/回调端点和其他服务的公开探针必须维持匿名；CSRF 也只适用于真实 BFF Cookie 写请求。需要根据 Controller/Router + SecurityWebFilterChain 逐操作生成 security。

### P1：BPM springdoc starter 与其他服务不同

BPM module POM 引入的是 `springdoc-openapi-starter-webmvc-ui`，其余七个服务为 WebFlux UI。需要确认 BPM 的实际 Spring Web Application Type、Controller 技术栈、Gateway 转发和 starter 组合；不能仅根据 YAML 路径判定可访问。

### P1：路径静态存在不等于 Gateway route 生效

本轮尚未核实 Gateway route predicates/filters、服务发现 ID、重写前缀、swagger-config 返回的 url、JS/CSS 资源路径、X-Forwarded-Prefix 和重定向 Location。所有这些均保持 NOT_VERIFIED。

### P1：Gateway 自身文档安全

Gateway application.yml 只证明配置了文档 path，不证明其 SecurityWebFilterChain 对 UI/config/assets/docs 的公开访问范围合理，也不证明普通业务 API 仍被安全保护。需检查实际 SecurityWebFilterChain 与 HTTP IT。

## 下一轮需要的差异化工作

1. 读取八个服务 SecurityWebFilterChain、Gateway RouteLocator 和 OpenAPI operation annotations，生成真实 endpoint 认证矩阵。
2. 为每个 operation 明确 anonymous / bearer / cookie / cookie+csrf；不要用一个全局配置掩盖差异。
3. 确认 BPM 的 WebMVC/WebFlux 技术栈和依赖合理性。
4. 生成并验证八服务的 swagger-config、UI、JS/CSS、OpenAPI JSON 实际请求路径。
5. 通过真实 Gateway HTTP 集成测试验证 UI 可访问但业务 API 未被放宽；真实 BFF Cookie+CSRF 和 Bearer/JWT Try it out 分别测试。

## 验收状态

- 八服务 POM springdoc starter 静态盘点：`STATICALLY_CHECKED`
- 六个业务服务 OpenAPI scheme 静态盘点：`STATICALLY_CHECKED`
- System 全局 security item 与其他服务差异：`CONFIRMED_BY_SOURCE`
- BPM WebMVC starter 与其余 WebFlux starter 不同：`CONFIRMED_BY_POM`
- Gateway route/HTTP UI/config/assets/JSON：`NOT_VERIFIED`
- Operation-level security 与真实 SecurityWebFilterChain 对照：`NOT_VERIFIED`
- Maven/HTTP/Playwright：`NOT_RUN`
- 未修改产品代码、未创建 PR、未合并、未部署。
