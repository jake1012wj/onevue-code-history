## 2026-12-10：Outbox deadline 候选状态复核

分支 `fix/auth-version-outbox-projection-deadline` HEAD `513cf68bdbf4f0bbc98c1db84c0b1091cd9dc476`，相对 main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde` ahead 38 / behind 0。exact-head push workflow 查询为空。

Worker 对 `projectionStore.advance()` 增加可配置总时限（默认 PT5M），超时映射为 `REDIS_PROJECTION_TIMEOUT` 并走投影失败重试路径；新增“投影永不完成但 lease heartbeat 成功”的虚拟时间测试。

静态检查确认测试导入了 Sinks、StepVerifier，新增测试调用 8 参数构造器，Worker 生产构造器由 `@Autowired` 指定；但没有运行编译或测试，不能排除 Reactor 调度/取消语义、测试时钟或运行环境问题。

未完成验收：
- Maven 单测 NOT_RUN；
- Redis/PostgreSQL Worker IT NOT_RUN；
- PostgreSQL Flyway V292/V293 NOT_RUN；
- production worker enabled、timeout、Redis topology NOT_VERIFIED。
