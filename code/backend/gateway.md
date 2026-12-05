# onevue-gateway：统一入口与安全网关

- Maven 模块：onevue-gateway
- Backend main：964229da7c01119952fe0f4b7b44790997cbb01d
- 代表文件：SecurityConfig.java blob a1b4955e339f6b66c04e7c1944621eca1e35207c；CsrfWebFilter.java blob 5ecaff6c00c66f4a681a34a4e9134f943c5bebd0
- 状态：SOURCE_RECONCILED

## 功能范围

- WebFlux Gateway 路由和服务发现，统一转发到 Auth、System、File、BPM、AI Chat、AI Studio、AI Dev 等服务。
- Bearer JWT 与 BFF Session Cookie 解析，认证主体转换和统一 AuthenticationEntryPoint。
- JWT issuer/audience/签名验证、Auth Version 检查。
- CSRF 双提交校验、Origin/Referer 约束、安全响应头。
- TraceFilter 签名、请求链路 ID、内部服务请求验证；ContextInitFilter 传递认证/租户上下文。
- Redis 会话/nonce/缓存配置与内部 metrics。

## 关键过滤器

BffSessionTokenResolver、JwtAuthConverter、TokenAuthConverter、AuthVersionFilter、CsrfWebFilter、SecurityHeadersWebFilter、TraceFilter、ContextInitFilter。

## 安全约束

- 未认证请求不得通过伪造 header 注入 user/tenant 身份。
- BFF Cookie 请求必须校验 CSRF 和允许来源；GET/HEAD 等安全方法策略与状态变更方法分开。
- 内部签名要校验 timestamp/nonce/签名，防止重放；traceId 仅用于关联，不是身份凭据。
- 路由规则必须保证更具体的 AI Studio/Dev 路由优先于通用 AI Chat 路由，避免跨服务错误转发。

## 验收

JWT issuer/audience、Cookie/CSRF、CORS、Origin、Auth Version、签名/nonce 重放、路由身份、服务不可用、traceId 和内部 metrics。当前 Maven/集成 E2E NOT_RUN。
