# AI Dev 会话租约与核心登录隔离验收（2026-12-10）

## 关联工作项

- [#1587 AI 会话租约/隔离改动影响核心登录的跨模块回归](https://github.com/jake1012wj/onevue-webflux/issues/1587)
- [PR #1594](https://github.com/jake1012wj/onevue-webflux/pull/1594) Auth/AI Dev session isolation regression work

## PR #1594 状态更正

PR #1594 当前为 CLOSED + MERGED，merge commit：

`27a43d16ace56a1b2d20f82fbcd3b3ded56bf523`

针对该精确 merge SHA 查询 push workflow，当前没有可关联的 workflow run。不能据此判定测试失败，也不能判定通过，CI 状态保持 NOT_VERIFIED。

PR #1594 新增的 `BffSessionControllerTest.loginCookieRemainsUsableAcrossMeAndRefreshRequests` 使用 mock `BffSessionService`。它只证明真实 Controller HTTP 路由下 Cookie/HTTP 编排，不证明真实 Redis session store、PostgreSQL、Gateway protected API 或真实凭据登录链路。

## 当前已确认的领域隔离边界

- 核心 BFF 登录由 Auth BFF 管理，核心 Redis 会话由 `RedisAuthSessionStore` 管理。
- AI Dev snapshot lease 使用独立 lease 表，以 tenant/task/token hash/lease version 做 fencing。
- 静态源码复核未证明 AI lease 直接调用 AuthSessionStore/AuthVersionStore/RedisAuthSessionStore；不能未经证据将登录异常归因于 AI lease SQL 直接删除认证会话。
- 真实根因仍需从 Bean 装配、TransactionManager/ConnectionFactory、Reactor Context、共享 Redis namespace、测试 fixture cleanup、异常传播和前端 401 处理等方向定位。

## 强制回归矩阵

1. 登录后执行 AI lease acquire/heartbeat/consume/release；前后比较 Auth session JSON/hash、user session index、auth_version、Cookie、revoke tombstone。
2. 覆盖 AI Worker timeout/error/cancel/lease expiry/reacquire/old-token release；同一 Cookie 仍可访问 `/auth/session/me` 与 Gateway protected endpoint。
3. 使用真实 Redis + PostgreSQL，验证 BFF login -> me -> refresh -> me -> Gateway protected API 同 Cookie 连续性。
4. 验证 AI Dev ApplicationContext 启停、migration 和 fixture cleanup 不改变 Auth Bean/TransactionManager 装配，不清理认证 key。
5. 明确 AI lease 事务管理器绑定 AI 数据源；认证事务与 AI 事务不能共享隐式可变状态。
6. 分别验证 AI 请求 401/403/404/409/5xx/timeout；只有 Auth 明确判定会话失效时才允许清理认证 Cookie。
7. 禁止 FLUSHDB、Redis 通配符删除和 tenant-wide SQL 清理；旧 token/version 不能释放新租约。

## 当前状态

| 验收项 | 状态 |
|---|---|
| AI lease 与 AuthSessionStore 静态边界 | PARTIAL |
| PR #1594 Controller mock Cookie 回归 | 已合并，测试执行结果 NOT_VERIFIED |
| 真实 Redis + PostgreSQL + BFF + Gateway 同 Cookie E2E | NOT_RUN |
| AI lease timeout/cancel/expiry 与登录态隔离 | NOT_RUN |
| Bean/事务/Reactor Context/cleanup 根因定位 | NOT_VERIFIED |

本轮仅做 GitHub 源码/状态复核和 Code History 记录；没有执行本地 Maven、Redis、PostgreSQL 或真实浏览器测试，没有部署。
