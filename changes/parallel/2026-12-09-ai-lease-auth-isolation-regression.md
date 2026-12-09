# AI 会话租约/隔离与核心登录回归专项（2026-12-09）

## 结论摘要

用户反馈 AI 会话租约或隔离每次变更都会影响核心登录。本轮按 P0 认证回归风险处理，复核 Backend main：

- Backend main：`06048f39069010dc6837cae4c49b82ba0662b4d4`
- 新建专项跟踪：Backend Issue #1587  
  https://github.com/jake1012wj/onevue-webflux/issues/1587

本轮完成源码静态追踪和回归边界定义；**没有证据证明 AI lease SQL 直接操作核心 Auth Session**，因此不编造根因、不盲目改认证生产代码。真正的跨模块耦合还需要从 Spring Bean/TransactionManager、WebFlux filter、Reactor Context、测试清理和运行时 HTTP/Redis 证据定位。

## 已确认源码边界

### 核心认证会话

- `BffSessionService.login`：authenticate → `AuthVersionStore.set` → MFA state → token → `AuthSessionStore.save`。
- `AuthSessionStore` 属于 `onevue-auth` 的认证会话接口。
- `RedisAuthSessionStore` 的 Redis key namespace：
  - `onevue:auth:session:`
  - `onevue:auth:session-pending:`
  - `onevue:auth:user:sessions:`
- 删除认证会话还会发布 WebSocket revoke tombstone/event。AI lease 不得触发该删除/发布路径。

### AI Dev snapshot lease

- `SnapshotCaptureLeaseRepository` 位于 `onevue-ai-dev`。
- 独立 PostgreSQL 表：`ai_dev_snapshot_capture_lease`。
- fencing 身份：tenant + task + token_hash + lease_version。
- acquire/consume 对 AI task 行加锁，并校验 AI project/session/task 的 ACTIVE、未删除状态。
- release 只对精确 token/version 的 AI lease 行执行条件更新。
- Worker 调用位于 acquire 短事务提交之后。
- `AiDevWorkerWorkspaceSnapshotProvider` 使用 `Mono.usingWhen` 处理 Worker error/cancel 的 lease release。
- 相关 PR #894 merge commit：`87c0db0f37411edb86d22cfd7f826894ef2d84ac`。PR 描述明确本地 Maven/PostgreSQL 未执行；不能将源码存在视为验收通过。

## 根因假设（尚待证据）

1. AI Dev `@Transactional` 与认证事务解析到错误或共享 TransactionManager。
2. AI Dev 配置、组件扫描或条件 Bean 改变 Auth BFF/RedisAuthSessionStore/AuthVersionStore 的装配。
3. AI lease 测试 fixture cleanup 清理了共享 auth 数据、公共 Redis key 或共享测试用户。
4. AI 请求 timeout/cancel/error 被全局 filter/异常处理转换成认证失败，并触发前端清 Cookie/重登。
5. AI tenant/security Reactor Context 处理覆盖、清空或丢失核心认证上下文。
6. AI session/task/project 错误复用 AuthSession、BFF sessionId、auth_version 或认证 Redis namespace。

以上均为待验证假设，不是已确认根因。

## 修复硬约束

- AI session/task/lease 独立领域模型、表、Redis namespace、Repository、事务边界和生命周期。
- AI lease acquire/heartbeat/consume/release 不得调用 logout、`deleteAllByUserId`、`AuthVersionStore.set/bump`、`revokeAll` 或 auth WebSocket revoke。
- 事务管理器显式限定 AI Dev 数据源/ConnectionFactory；不得依赖隐式默认 Bean 选择。
- AI timeout/error/cancel 只能释放精确 AI lease；旧 token/version 不得影响新租约。
- AI 错误不得清理认证 Cookie/session；只有 Auth 服务明确认证失效才允许认证态处理。
- 禁止 Redis `FLUSHDB`、认证/AI namespace 通配符混用、tenant-wide fixture delete。
- 不得通过关闭 auth_version 校验或 Redis fail-open 绕过回归。

## 必须通过的组合回归矩阵

1. 已登录用户执行 AI lease acquire/consume/release 后，认证 session、user index、auth_version、Cookie 不变。
2. AI Worker timeout/error/cancel/lease expiry/reacquire/old-token release 后，`/auth/me` 和受保护 API 仍可用。
3. AI 跨 tenant/project/task 被拒绝时，不删除/覆盖用户认证会话。
4. AI ApplicationContext 启停、migration、fixture cleanup 后，核心登录/refresh/logout/并发登录正常。
5. AI 401/403/404/409/5xx 与 timeout 的响应语义分离；非认证错误不能被映射为登出。
6. Auth BFF + AI Dev 使用真实 Redis + PostgreSQL 组合 IT，核验 Bean、TransactionManager、Reactor Context、异常传播。
7. 对认证 session JSON/key、user index、auth_version、revoke tombstone、Cookie 和 AI lease 行进行前后快照断言。

## 本轮交付与验收边界

- 源码静态复核：PARTIAL。
- 已证实模块/表/接口分离：PASS（仅静态源码事实）。
- 真实登录故障根因：NOT_VERIFIED。
- 生产代码修复：NOT_STARTED。
- PostgreSQL + Redis + Auth BFF 组合测试：NOT_RUN。
- onevue-mac 本地 Runner：NOT_RUN。
- 未合并、未部署、未修改认证核心行为。

## 下一批执行

1. 从 Spring 配置树核对所有 R2DBC ConnectionFactory、ReactiveTransactionManager、`@EnableTransactionManagement` 和 Bean 名称/Primary/Qualifier。
2. 追踪 Auth BFF filter、Gateway AuthVersionFilter、前端 401 handler 与 AI API 异常映射，确定是否存在 AI 错误触发 logout/清 Cookie。
3. 审查 AI Dev 所有 fixture cleanup SQL 与 Redis cleanup，确认不跨域清理。
4. 加入组合 IT 与可观测快照，复现后只修复被证实的耦合点。
5. 在 onevue-mac 对精确 SHA 执行 Maven/JUnit/PostgreSQL/Redis/Auth BFF E2E，并归档原始日志。

