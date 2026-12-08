# onevue-framework：WebFlux 平台运行时基础

- Maven 模块：onevue-framework
- Backend main：964229da7c01119952fe0f4b7b44790997cbb01d
- 代表文件：TenantContext.java blob 56d1d166372e74e5f151a6f65c24e1d07808cd5d；GlobalResponseHandler.java blob 457df0923ad97a1078641d0748d96db96337f0f0
- 状态：SOURCE_RECONCILED

## 功能范围

- Reactor TenantContext：在异步链路中传播 tenant/user/platform-admin/member-role；requireTenantId 缺失时 fail closed。
- ContextInitFilter、SecurityVerifyFilter、ReplayProtectSign：上下文初始化、内部签名和防重放。
- GlobalResponseHandler、ReactiveExecutor、GlobalExceptionHandler：统一响应、异步执行归一化、异常映射和国际化；SSE、Actuator、文件流和 IgnoreResultWrapper 不应被 JSON 包装破坏。
- Nacos 动态配置加载、刷新监听、配置 Guard、国际化 LocaleResolver/I18nMessageResolver。
- Redis 响应式配置、缓存注解/AOP、缓存执行器、分布式锁和 SingleFlight。
- PlatformSecretResolver、Vault KV v2 Resolver、Vault token provider、SSO secret cipher。
- Jackson 模块、JSON 工具和常用工具类。

## 关键安全/一致性规则

- TenantContext.requireTenantId 是租户业务查询入口；不能缺失时退化成全表查询。
- 平台管理员跨租户访问需显式 X-Tenant-Id 并通过平台管理员校验。
- GlobalResponseHandler 必须识别 SSE、文件流、Actuator 与 IgnoreResultWrapper。
- 分布式锁只提供协调机制；对数据库写入正确性需要结合 fencing token/CAS，不能仅依赖锁租约。
- Secret resolver 只返回受控用途的凭证，日志不得记录 Secret 明文。

## 验收

Reactor Context 丢失、并行链路租户串扰、无租户 fail closed、SSE/文件响应、Actuator scrape、Nacos 刷新、Redis 失联、锁过期、Vault rotation、签名重放和异常脱敏。当前 Maven/服务启动 NOT_RUN。
