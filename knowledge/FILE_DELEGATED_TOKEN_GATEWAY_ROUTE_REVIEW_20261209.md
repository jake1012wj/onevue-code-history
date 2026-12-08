# onevue-file 委托 Token 与 Gateway 路由审查（2026-12-09）

## 1. 审查基线与结论

Backend main：be5bc6a3871a3629e3e66956bc00e12dd73d8808

本轮直接读取 Gateway、File 的安全配置与 local profile 路由配置，得到以下结论：

1. 本地 local profile 明确存在 Gateway -> File 路由：/file/** -> http://localhost:8084。
2. Gateway SecurityConfig.jwtDecoder 使用 OneVueJwtValidators.create(issuer, audience, enforce)，默认 audience 是 onevue-api；enforce=true 时要求 JWT aud 包含该 audience。
3. File FileSecurityConfig.jwtDecoder 对委托 Token 使用单独的 DelegatedAssetJwtValidator，要求 audience 精确为 onevue-file，并验证 purpose/scope/permissions/roles/主体/资源/有效期。
4. 因此，在 local profile 的 /file/** 路由上，携带仅有 onevue-file audience 的委托 Token 会先经过 Gateway Resource Server；若 Gateway 的 ONEVUE_AUTH_JWT_ENFORCE=true，Gateway 标准 audience 校验会在请求到达 File 前拒绝该 Token。
5. Gateway AuthVersionFilter 只对 OnevueAuthenticationToken 读取 userId/authVersion；委托 Token 不应通过伪造 authVersion 或全局关闭过滤器解决。
6. 当前证据只证明 local profile 的静态路由。dev/prod profile 通过 Nacos 动态配置，尚未取得实际 Nacos route 数据，不能据此宣称生产请求必经 Gateway 或必然绕过 Gateway。

## 2. 源码证据

### 2.1 Gateway local route

文件：onevue-gateway/src/main/resources/application-local.yml

- id: onevue-file
  uri: http://localhost:8084
  predicates:
    - Path=/file/**

该配置说明 local profile 下 /file/** 请求由 Gateway 转发到 File 服务 8084。

### 2.2 Gateway JWT 校验

文件：onevue-gateway/src/main/java/com/onevue/gateway/config/SecurityConfig.java

- jwtDecoder 使用 OneVueJwtValidators.create(issuer, audience, enforce)。
- audience 默认配置为 onevue-api。
- Resource Server 使用 TokenAuthConverter 和 Gateway JwtAuthConverter。

文件：onevue-framework/src/main/java/com/onevue/framework/security/OneVueJwtValidators.java

- enforce=true 时检查 issuer，并要求 aud 包含配置的 audience。
- 因而仅含 onevue-file 的 delegated JWT 不满足 Gateway 默认 onevue-api audience。

### 2.3 File JWT 校验

文件：onevue-file/src/main/java/com/onevue/file/config/FileSecurityConfig.java

- 通过 DelegatedAssetJwtValidator.isDelegatedToken(jwt) 分流。
- 委托 Token 走 timestamp + delegated validator。
- 普通 Token 走 OneVueJwtValidators.create(issuer, audience, enforce)。

文件：onevue-file/src/main/java/com/onevue/file/security/DelegatedAssetJwtValidator.java

委托 Token audience 必须精确为 ["onevue-file"]，并校验 purpose/scope、permissions、空 roles、platformAdmin=false、jti、username/subject、userId、tenantId、executionId、assetId/fileId 和最长 60 秒有效期。

## 3. 风险判断

当前 Gateway 和 File 各自的 audience 策略存在边界不一致：

- File 能识别并严格校验 onevue-file delegated JWT；
- Gateway 当前 decoder 只按普通 API audience 进行统一校验；
- 因此 local profile 经 Gateway 的 delegated file request 存在 Gateway 前置拒绝风险；
- 若生产 Nacos 路由把 File 暴露为直连，虽然可以绕开 Gateway audience 校验，但必须另外证明网络边界、入口 ACL、TLS/服务间认证和 File 服务不可被非受信网络直接访问。

不能通过以下方式“修复”：
1. 给 delegated Token 补普通 authVersion；
2. 将 onevue-file audience 添加到全局普通 API audience；
3. 对所有 /file/** 或整个 File 服务关闭 Gateway 认证版本检查；
4. 仅凭 File 自身 validator 正确就认定端到端链路正确。

## 4. 候选解决方向（待安全评审）

优先评估按明确路由范围进行凭证类型分流，不扩大普通 API Token 的信任范围：

- 在 Gateway 的 JWT decoder/认证入口，只有明确标记为 File delegated purpose 且 audience 精确为 onevue-file 的 Token，才进入与 File 相同或等价的窄验证器；
- 仅允许该 Token 访问经过明确白名单的文件委托路由/方法；普通用户 Token 仍执行 issuer + onevue-api audience + authVersion 检查；
- Gateway 对 delegated Token 不执行普通 user-global authVersion 检查，但必须确保它不能访问任何普通 API 路由；
- File 服务继续执行自身完整 delegated validator、资源绑定和方法权限校验，Gateway 放行不能替代 File 的最终授权；
- 如果无法在 Gateway 安全地实现路径与 Token 类型绑定，则采用隔离的内部服务入口/独立受信路由，不允许全局 audience 放宽。

任何方案都必须证明：
1. delegated Token 不能访问非 File 路由；
2. 普通 API Token 不能借 delegated 路由绕过权限检查；
3. purpose/scope/assetId/executionId/userId/tenantId 的资源绑定不可被重放或替换；
4. File 服务不能被绕过 Gateway 直接暴露给不受信客户端；
5. token 到期、撤销、重放和网关故障时 fail-closed。

## 5. 尚待取得的生产拓扑证据

- Nacos 中实际生效的 onevue-gateway-dev.yaml、onevue-gateway-prod.yaml 路由内容；
- File 服务注册名、Gateway 路由 URI、路径改写和过滤器顺序；
- Ingress / LoadBalancer / Service Mesh 是否提供绕过 Gateway 直连 File 的入口；
- AI Studio 调用 File 时实际请求 URL、Authorization 头传递方式，以及请求是否经过 Gateway；
- 生产 ONEVUE_AUTH_JWT_ENFORCE 与 File audience 配置值。

未获得以上运行环境证据前，生产路由状态标记 NOT_VERIFIED。

## 6. 验收矩阵

| 请求类型 | Gateway 预期 | File 预期 |
|---|---|---|
| 普通 API JWT + onevue-api | authVersion 匹配才放行 | 普通 JWT 校验 |
| 普通 API JWT 缺 authVersion | 401 | 不应依赖 File 补救 |
| 普通 API JWT + Redis 不可用 | 503 | 不应放行 |
| delegated JWT + onevue-file + 允许的文件委托路由 | 仅在评审批准的窄路由分流下放行 | delegated validator 全量校验 |
| delegated JWT + onevue-file + 普通 API 路由 | 必须拒绝 | 不应到达普通 API |
| delegated JWT purpose/scope/资源声明错误 | 拒绝 | 拒绝 |
| delegated JWT 过期/重放/资源不匹配 | 拒绝 | 拒绝 |
| 生产实际路由未取证 | NOT_VERIFIED | NOT_VERIFIED |

## 7. 本轮实施边界

- 本轮只做源码与配置审查，未修改 Backend 运行时代码。
- Gateway Maven、File Maven、delegated Token 集成测试、本地可信 Runner：NOT_RUN。
- local profile 静态路由：源码已确认。
- dev/prod Nacos 实际路由：NOT_VERIFIED。
- 本文是安全评审输入，不是运行时放行授权。
