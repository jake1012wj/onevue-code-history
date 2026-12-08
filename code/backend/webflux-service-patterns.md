# Backend WebFlux 服务实现约定

- status: PARTIAL
- applies_to: onevue-webflux / Spring Boot WebFlux services

## 约定

- 响应式链路保持端到端非阻塞；不要在 Reactor 链路中调用 `block()` 或隐式切换到阻塞 I/O。
- Controller 负责 HTTP/DTO 边界，Service 负责业务规则和事务边界，Repository 负责持久化；跨租户校验必须在服务端执行。
- 错误路径应返回明确的业务错误，不得把异常吞掉并伪装成空结果。
- WebFlux Controller 测试使用与生产等价的安全过滤器和 Codec 配置；测试 fixture 应满足租户上下文依赖。
- 事务与 R2DBC 事务管理器保持响应式上下文；需要原子更新的业务状态和审计记录必须在同一事务内。
- 公共 Provider 凭证/模型路由应复用平台设施，业务模块不重复存储密钥。

## 验收重点

单元测试、WebFlux HTTP 安全测试、R2DBC/PostgreSQL 集成测试、租户隔离、事务原子性、取消/超时和异常传播。

## 注意

本说明是跨项目实现约束；具体类名、Bean 和模块依赖以目标分支代码为准。未经当前 SHA 源码核验的实现细节标记 NOT_VERIFIED。
