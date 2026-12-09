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



## 2026-12-09 第二轮：确认并修复 401→全局登出误判

### 关键根因已确认（前端行为闭环）

Admin main 原始源码：
- `src/api/http.ts` blob `7986070d8970fd02025c7d5d8f6d84f5fbb2c1ee`：BFF response interceptor 对几乎所有非白名单 URL 的 HTTP 401 派发 `onevue:session-expired`。
- `src/App.tsx` blob `b080fe539454bc4e3e1d0a5a324b5d5fcccbbfad`：监听该事件后调用 `handleLogout()`，BFF logout、清除租户态并转登录页。
- AI Dev `SecurityVerifyFilter` 对签名头缺失/错误会返回 HTTP 401；AI Dev tenant filter 对越权租户返回 403。AI 模块自己的 401 因前端“所有401即会话过期”策略而可能导致核心登录被清除。

这条证据链已证明一个具体的跨模块故障机制：**AI/业务接口非认证语义的 401 被前端误判为核心 BFF 会话过期**。它不等于证明所有历史登录故障都来自此处；但这是已确认、可修复的根因之一。

### Backend 配套修复

- `AuthVersionFilter` 对 stale auth_version 原先抛 `ResponseStatusException(401, "stale auth version")`；`GlobalExceptionHandler` 会将未知 reason 包装为通用 `MESSAGE-SYS-ERROR`，前端无法可靠识别真实撤销。
- 改为 `BizException(MessageConstant.AUTH_SESSION_REVOKED)`，保留 fail-closed 与 HTTP 401，同时返回明确认证业务码。
- Redis auth_version 校验异常仍为 503，不伪装成会话撤销。
- 更新现有 `AuthVersionFilterTest` 对 missing claims / missing Redis version 的断言。

Backend PR #1588：
- https://github.com/jake1012wj/onevue-webflux/pull/1588
- branch `fix/auth-version-expired-session-code`
- HEAD `ff8c5aff3bc5238b41f06b0874d037a3f38baf21`
- production source commit `b7022880e0f87c3408419a636a1d9059640cbdd5`

### Frontend 修复

- 仅 HTTP 401 且 `msgCode` 为 `AUTH-SESSION-REQUIRED` 或 `AUTH-SESSION-REVOKED` 时派发全局 session-expired。
- AI/业务模块的空 body 401、SYS_ERR 401 和其他业务码 401 不再清除核心 BFF 登录态。

Admin PR #431：
- https://github.com/jake1012wj/onevue-admin/pull/431
- branch `fix/auth-expiry-only-on-auth-401`
- HEAD `8a4bd2b751604790d050412edf9bfddeb8a87791`

### 仍需补齐的验收

- Admin TypeScript/build 与响应拦截器测试：NOT_RUN。
- Backend Gateway Unit / 全量 Unit：NOT_RUN。
- PostgreSQL/Redis/Auth BFF 组合 E2E：NOT_RUN。
- 本地 onevue-mac Runner：NOT_RUN（本轮没有获得实际执行记录，不能推断 runner 状态）。
- 两个 PR 均 Draft、OPEN、未合并、未部署。

### 安全验收矩阵

- AI 401 (empty body / generic SYS_ERR) 不登出。
- AI Studio 业务 401 不登出。
- AUTH-SESSION-REQUIRED 与 AUTH-SESSION-REVOKED 明确触发登出。
- MFA 403、auth-version Redis unavailable 503 不登出。
- E2E 使用独立 BrowserContext/storageState，不触碰用户真实浏览器会话。


## CI 与补丁复核更正（2026-12-09 14:00 +0800）

- Admin PR #431 HEAD `8a4bd2b751604790d050412edf9bfddeb8a87791`；Run `48318210082`，三个 Job（Changed admin page standard / Admin page standard unit tests / Typecheck and build）均 QUEUED。
- Backend PR #1588 最新 HEAD `91f8257495b6f0de5e5c3084b6fd54825a4c8527`。Run `48318220119` 是早前 HEAD `ff8c5aff3bc5238b41f06b0874d037a3f38baf21` 的旧验收：PostgreSQL integration IN_PROGRESS、Unit QUEUED、Alert smoke QUEUED。不能将其计为最新 HEAD 的验收证据。
- PR patch review 发现 Backend 测试有两个旧 helper 引用未替换，已修复并提交 `91f8257495b6f0de5e5c3084b6fd54825a4c8527`。新 HEAD 尚无可见 workflow run；必须等待精确 HEAD 的新 Run。
- 两个 PR 仍 Draft/OPEN，未合并、未部署。所有 QUEUED/旧 SHA run 均不计 PASS。


## 2026-12-09 第三轮：精确 SHA CI 与认证业务码契约复核

### 最新 CI 状态
- Admin PR #431 HEAD `8a4bd2b751604790d050412edf9bfddeb8a87791`：Run `48318210082` QUEUED；Changed admin page standard、Admin page standard unit tests、Typecheck and build 三个 Job 均 QUEUED。
- Backend PR #1588 HEAD `91f8257495b6f0de5e5c3084b6fd54825a4c8527`：精确 SHA Run `48318447205` 已出现，当前 PENDING，Jobs 查询为空，不能算 PASS。
- Backend 旧 HEAD `ff8c5aff3bc5238b41f06b0874d037a3f38baf21` 的 Run `48318220119`：PostgreSQL integration Job `148353374956` 仍 IN_PROGRESS。Auth persistence/MFA concurrency、Auth Redis session multi-instance、Auth Redis limiter、AI Studio workflow persistence 已 SUCCESS；ComfyUI runtime summary IT 正在执行；AI Dev snapshot lease/parent admission IT 仍 pending。旧 SHA 结果不能替代最新 SHA 验收。

### 前后端契约静态检查
Backend main 源码确认：
- `MessageConstant.AUTH_SESSION_REQUIRED` = `AUTH-SESSION-REQUIRED`。
- `MessageConstant.AUTH_SESSION_REVOKED` = `AUTH-SESSION-REVOKED`。
- `GlobalExceptionHandler.statusOf` 将两个业务码映射 HTTP 401。
- `BizException.getBizCode()` 是统一业务码来源。
因此 Backend #1588 与 Admin #431 的业务码字符串/HTTP 状态契约匹配；Redis auth_version unavailable 仍为 503。该项是静态源码检查，不替代真实 WebFlux HTTP 集成测试。

### 验收缺口
- Admin PR #431 仅修改 `src/api/http.ts`，PR patch 未包含 interceptor 单测；Admin main 文件树未发现对应 http interceptor unit/spec 文件。AI empty-body 401、generic SYS_ERR 401、显式 session-required/revoked、MFA 403、Redis 503 暂无本 PR 自动化单测证据。
- 最新 Backend Run 为 PENDING 且无可见 Job；旧 SHA PostgreSQL Run 不可挪用。
- 本地 onevue-mac Runner、真实 BrowserContext 隔离 E2E、Auth BFF + AI lease 组合验收仍 NOT_RUN/NOT_VERIFIED。
- 前后端业务码契约 STATIC_CHECK_PASS；两个 PR 仍 Draft/OPEN，未合并、未部署。


## 2026-12-09 第四轮：补齐 Admin 会话过期契约单测并刷新 PostgreSQL 验收

### Admin 新增测试 PR
- 新建 Draft PR #432：https://github.com/jake1012wj/onevue-admin/pull/432
- 分支 `test/auth-session-expiry-interceptor-contract`
- 最新 HEAD `41fb3fb46f6fa74c98099fa997558308c6f2c6df`
- 将 `isSessionExpiredResponse` 抽为 `src/api/session-expiry.mjs`，生产 Axios interceptor 与 Node 单测共用该函数；添加 `src/api/session-expiry.d.mts` 类型声明及 `tools/session-expiry.test.mjs`。
- 9 个场景：空 body AI 401、generic SYS_ERR 401、AI Studio 业务 401、AUTH-SESSION-REQUIRED、AUTH-SESSION-REVOKED、MFA 403、Redis 503、非 Axios 错误、无 response 的网络错误。
- 可执行命令：`node --test tools/session-expiry.test.mjs`。未改 package.json，避免触发不相关的 Ollama probe path-filter workflow。
- 最新 HEAD 精确 Run `48320419773`（frontend-ci）QUEUED；尚无测试结果。PR #432 Draft/OPEN/未合并/未部署。

### CI 中间状态与归因限制
- PR #432 初始中间 SHA `3944c00d7dff82e850a84ea793b92b0f3981672d` 曾因 package.json 临时改动触发 Ollama Probe Self-Test Run `48320120463`，Job `probe-self-test` FAILED。该工作流与会话过期测试无关；日志下载接口返回 BlobNotFound，无法判定失败细节。已在后续提交中将 package.json 恢复为 main 原内容，当前 PR diff 不再包含 package.json；失败记录保留，不将其伪装成测试通过，也不归因于新测试代码。
- PR #432 中间 Run `48320120239` 三个前端 CI Job曾 QUEUED；最新 HEAD 的 Run 是 `48320419773`，仅可记录 QUEUED。
- Admin 原修复 PR #431 HEAD `8a4bd2b751604790d050412edf9bfddeb8a87791` 的 Run `48318210082` 三个 Job仍 QUEUED。

### Backend 旧 SHA PostgreSQL 专项验收推进
- 旧 SHA `ff8c5aff3bc5238b41f06b0874d037a3f38baf21` Run `48318220119` 的 PostgreSQL integration Job `148353374956` 已完成 SUCCESS。
- 该 Job 的全部关键步骤完成 SUCCESS，包括 Auth persistence/MFA concurrency、Auth Redis session multi-instance、Auth Redis limiter、AI Dev snapshot lease and parent admission PostgreSQL IT、AI Dev acceptance receipt、MCP/Plugin/Vector registry、task/workspace lifecycle、patch approval/grant lifecycle、AI Redis shared-state、Worker Stage Outbox 等；PostgreSQL suite summary/diagnostics 步骤也成功。
- 同一旧 SHA Run 的 Unit Job `148353375553` 仍 IN_PROGRESS（只见 Set up job）；Alert adapter security smoke Job `148353375722` QUEUED。
- 以上是旧 SHA 的 PostgreSQL 集成结果，不能作为最新 PR #1588 HEAD `91f8257495b6f0de5e5c3084b6fd54825a4c8527` 的验收。最新 HEAD Run `48318447205` 仍 PENDING、Jobs 列表为空。

### AI lease 与 Auth 隔离代码复核
- `AiDevDatabaseConfiguration` 仅显式导入 R2DBC connection factory builder；公共 `R2dbcMultiDataSourceConfig` 暴露 routing ConnectionFactory、Primary DatabaseClient 和 ReactiveTransactionManager。当前静态证据不足以证明存在 AI lease 专属事务管理器，也不足以证明它会更改 Auth 会话；需进一步追踪应用上下文中配置启用条件、实际 Bean 装配及运行时事务绑定。
- Snapshot lease IT fixture 使用随机 tenant ID，清理动作按 tenant_id + 主键精确删除，并按注册逆序清理 lease/events/task/session/project；未发现 FLUSHDB 或 Auth Redis namespace 通配符清理。
- 本轮未发现 AI lease Repository 直接调用 AuthSessionStore/AuthVersionStore 的证据。真实 Auth BFF + AI lease 同请求前后 session snapshot 组合测试仍未执行。

### 本轮验收结论
- Admin 会话过期判断单测：已编写，NOT_RUN（CI 最新 SHA QUEUED，未获得执行结果）。
- Admin 最新 PR #432 frontend-ci：QUEUED。
- Backend 旧 SHA PostgreSQL integration：PASS；旧 SHA Unit：IN_PROGRESS；旧 SHA Alert smoke：QUEUED。
- Backend 最新 SHA CI：PENDING / NO_JOBS_VISIBLE。
- onevue-mac 本地 Runner、真实 BrowserContext 隔离 E2E、Auth BFF + AI lease 组合验收：NOT_RUN / NOT_VERIFIED。
- 所有相关 PR 保持 Draft；未合并、未部署。


## 2026-12-09 第五轮：修复最新 Backend 分支编译阻塞并让 Admin 单测进入 CI

### Admin PR #432：把测试真正接入流水线
- PR #432 最新 HEAD：`24b6892d8be398a523e9569ab693f91d3d398511`，Draft/OPEN。
- 在 `.github/workflows/frontend-ci.yml` 的 build job 中新增明确步骤 `Test BFF session expiry response contract`，执行 `node --test tools/session-expiry.test.mjs`。之前只有测试文件，CI 并未明确执行；现已修正为流水线显式执行。
- 精确 SHA Run `48321028626`（frontend-ci）QUEUED；三个 Job（Admin page standard unit tests、Typecheck and build、Changed admin page standard）均 QUEUED，尚未执行。
- 之前 HEAD `41fb3fb...` 的 frontend-ci Run `48320419773` 已被新提交的 CI 自动 CANCELLED；不是测试失败。

### Backend PR #1588：发现并修复编译失败
- 旧 SHA `ff8c5aff3bc5238b41f06b0874d037a3f38baf21` 的 Unit Job `148353375553` 已完成 FAILURE。日志定位为 `AuthVersionFilter.java` 第 54/55 行找不到 `ResponseStatusException`、`HttpStatus` 符号；不是测试断言失败。
- 根因：把 stale auth_version 401 改为 `BizException(AUTH_SESSION_REVOKED)` 时，误删了仍用于 Redis unavailable 503 分支的两个 import。
- 已在 Backend PR #1588 当前分支恢复 `org.springframework.http.HttpStatus` 和 `org.springframework.web.server.ResponseStatusException` imports，同时保留 stale-session BizException 语义。
- 修复提交：`c480d3303eccf5b70a9361e46cbd01dcc22990aa`；最新 PR HEAD 即该 SHA，Draft/OPEN。
- 最新精确 SHA Run `48321160640` 已生成，当前 PENDING，Jobs 查询为空。前一 HEAD `91f8257...` 的 Run `48318447205` 已 CANCELLED（被新提交替代）。修复尚未经过新 SHA 编译验收。

### 旧 Backend Run 复核（不可挪用）
- Run `48318220119` 仍 IN_PROGRESS；PostgreSQL integration Job `148353374956` 已 SUCCESS，包含 AI Dev snapshot lease/parent admission、Auth persistence/MFA、Auth Redis multi-instance、Auth Redis limiter 等步骤全部成功。
- 同一 Run 的 Unit Job `148353375553` FAILURE（Gateway compile missing imports）；Alert adapter security smoke Job `148353375722` 仍 IN_PROGRESS（查询时仅 Set up job）。
- Unit 日志汇总在 Gateway 编译失败前已生成 393 tests / 0 failures / 0 errors，但 Maven reactor 整体 BUILD FAILURE；只能称已执行模块报告的部分测试通过，不能称 Unit Job 或 Run 通过。

### 本轮验收结论
- Admin 9 场景会话过期判断测试：代码已写且已接入 CI，NOT_RUN（最新 Run QUEUED）。
- Backend Gateway 编译问题：根因确认，代码已修复；新 SHA CI PENDING，NOT_VERIFIED。
- Backend 旧 SHA PostgreSQL integration：Job PASS；旧 SHA Unit：FAIL；旧 SHA Alert smoke：IN_PROGRESS。Run 整体仍 IN_PROGRESS。
- 最新 Backend SHA `c480d330...`：Run `48321160640` PENDING / NO_JOBS_VISIBLE。
- 最新 Admin SHA `24b6892...`：Run `48321028626` QUEUED / 三 Job QUEUED。
- onevue-mac 人工本地 Node 测试、BrowserContext 隔离 E2E、Auth BFF + AI lease 组合快照仍 NOT_RUN/NOT_VERIFIED。
- 未合并、未部署。


### 第五轮后续：最新 SHA 已分配 CI Job（14:14 UTC）
- Backend PR #1588 最新 SHA `c480d3303eccf5b70a9361e46cbd01dcc22990aa` Run `48321160640` 状态 QUEUED，已出现 3 个 Job：Alert adapter security smoke `148364453030` IN_PROGRESS（查询时仅 Set up job）、PostgreSQL integration `148364453443` QUEUED、Unit tests `148364453568` QUEUED。修复后 Unit 编译验证尚未开始。
- Admin PR #432 最新 SHA `24b6892d8be398a523e9569ab693f91d3d398511` Run `48321028626` 仍 QUEUED，3 个 Job 均 QUEUED。
- Backend 最新过滤器测试方法清单确认覆盖缺失 userId、缺失 authVersion、Redis 无当前版本、匹配版本、Redis 无法验证时返回 503；stale version 走明确 AUTH_SESSION_REVOKED BizException。以上是测试源码覆盖，不代表 CI 执行通过。


## 2026-12-09 第六轮：最新 Backend 安全冒烟通过，继续核对事务与认证隔离

### 最新 SHA CI 状态刷新
- Backend PR #1588 HEAD `c480d3303eccf5b70a9361e46cbd01dcc22990aa`，Run `48321160640`：
  - Alert adapter security smoke Job `148364453030` SUCCESS。步骤包括 checkout、runner diagnostics、Alert adapter and render smoke、publish result、preserve diagnostics，均完成成功。
  - PostgreSQL integration Job `148364453443` IN_PROGRESS；查询时仅 Set up job，测试步骤尚未开始/未显示。
  - Unit tests Job `148364453568` QUEUED。
  - Run 汇总仍 QUEUED，不能称 Backend CI 完成。
- Admin PR #432 HEAD `24b6892d8be398a523e9569ab693f91d3d398511`，Run `48321028626`：三个 Job 仍 QUEUED（Admin page standard unit tests、Typecheck and build、Changed admin page standard）；会话过期 Node 单测尚无执行证据。

### R2DBC / Redis 隔离源码核对
- `AiDevApplication` 限定组件扫描 `com.onevue.ai.dev`，排除 Boot `DataR2dbcAutoConfiguration` 与 JDBC DataSource 自动配置，并说明共享 R2DBC/Redis 配置来自 onevue-framework。
- onevue-framework 的 `META-INF/spring/org.springframework.boot.autoconfigure.AutoConfiguration.imports` 显式导入 `com.onevue.database.config.R2dbcMultiDataSourceConfig`。
- 该共享配置创建 routing ConnectionFactory；Primary `DatabaseClient` 与 `ReactiveTransactionManager`（`R2dbcTransactionManager`）都绑定同一个 routing ConnectionFactory。源码层面没有发现 AI lease 单独创建另一套 R2DBC ConnectionFactory/TransactionManager 的证据。
- `SnapshotCaptureLeaseRepository` 仅依赖 `org.springframework.r2dbc.core.DatabaseClient`；acquire/consume 标注 `@Transactional`，release 是单条条件 UPDATE。它没有引用 Redis template、AuthSessionStore、AuthVersionStore 或认证会话实体。
- `RedisAuthSessionStore` 管理 `onevue:auth:session:`、`onevue:auth:session-pending:`、`onevue:auth:user:sessions:`，是认证模块的 Redis 会话实现；AI lease repository 源码不访问这些 key。
- AuthApplication 扫描 `com.onevue` 并复用框架自动配置；AiDevApplication 是独立应用入口、受限扫描范围。两个应用在部署进程/应用上下文层面分离，不能把“共享配置类”误解成同一运行时事务上下文。
- 现有 `SnapshotCaptureLeaseRepositoryPostgresIT` 通过独立 `TransactionalOperator` 包裹 repository 调用验证 PostgreSQL 行锁/lease 语义；它直接 new repository，不能单独证明 Spring 生产 ApplicationContext 中 `@Transactional` 代理实际绑定的 TransactionManager。另有 PatchApprovalLifecycle 的代理测试，但不是 SnapshotCaptureLeaseRepository 的代理测试。

### 仍需补齐的关键证据
- 尚未看到真实生产上下文中 SnapshotCaptureLeaseRepository 被 AOP 代理、且代理使用共享 routing ConnectionFactory 对应 ReactiveTransactionManager 的专属测试证据。
- 尚未执行“真实/集成 Auth BFF 登录建立 Redis session → AI lease acquire/consume/release（包括错误/cancel）→ 前后比较 session、pending、user index、auth_version、revocation tombstone 和 Cookie/session id”的组合回归。
- 尚未执行独立 BrowserContext/storageState E2E；严禁使用用户当前浏览器上下文。
- 本轮源码复核属于静态依赖/配置分析，不等同运行时隔离验收。

### 本轮判断
- Backend Alert smoke：最新 SHA PASS。
- Backend PostgreSQL：IN_PROGRESS（仅 setup），NOT_VERIFIED。
- Backend Unit：QUEUED，NOT_RUN。
- Admin 9 场景测试：已接入 workflow，但 QUEUED，NOT_RUN。
- R2DBC 共用 routing factory/transaction manager：静态源码支持；Snapshot lease 专属 AOP 代理绑定验证仍缺失。
- AI lease 直接操作 Auth Redis session 的源码证据：未发现；组合回归仍 NOT_RUN。
- PR #1588/#432 均 Draft/OPEN，未合并、未部署。


## 2026-12-09 第七轮：新增 Snapshot Lease 真实事务代理回归测试

### 新增独立测试 PR #1589
- PR：`https://github.com/jake1012wj/onevue-webflux/pull/1589`，Draft/OPEN，未合并。
- 分支：`test/ai-lease-reactive-transaction-proxy`。
- 最新 HEAD：`f2793f1fde64c4664fc77f372adf8485ad747740`。
- 新增 `SnapshotCaptureLeaseRepositoryTransactionalProxyTest`：创建 Spring AnnotationConfigApplicationContext，启用 `@EnableTransactionManagement`，将 `SnapshotCaptureLeaseRepository` 注册为 Bean，使用真实 `R2dbcTransactionManager` + `RoutingConnectionFactory`（master/slave mock）作为事务管理器；断言 Repository 确实是 AOP proxy，ReactiveTransactionManager 是 R2dbcTransactionManager，并通过 master factory 的受控连接错误验证 `consume()` 的 @Transactional advice 在方法逻辑执行前触达 routing factory。
- 测试使用 leaseVersion=0，业务方法本身不访问 DatabaseClient，因此不会依赖 PostgreSQL 或产生数据库写入；受控错误只用于验证事务启动路径。
- 将错误断言改为 root-cause message，避免 Spring 事务层包装异常导致脆弱断言。
- 最新 SHA Run `48322781166` 于 14:21:09Z 创建，状态 PENDING，Jobs 尚未分配/可见；前一 SHA Run `48322574471` 已 CANCELLED（新提交替代），初始提交 Run `48322533478` 被后续 Run 替代。该测试源码尚未获得 CI 执行结果，NOT_RUN/NOT_VERIFIED。

### Backend #1588 PostgreSQL 最新进度
- HEAD `c480d3303eccf5b70a9361e46cbd01dcc22990aa` / Run `48321160640`。
- Alert adapter security smoke `148364453030` SUCCESS。
- PostgreSQL integration `148364453443` 正在执行；已完成的步骤包括 Flyway empty/upgrade、Ollama model lifecycle、Auth persistence/MFA、tenant role isolation、PostgreSQL routing、RBAC、auth Redis multi-instance/limiter、AI Studio workflow persistence、ComfyUI runtime summary、AI Studio model resource estimate、AI Studio convergence/probe fencing。当前进入 `AI Dev snapshot lease and parent admission PostgreSQL IT`（步骤 33）IN_PROGRESS，后续 AI Dev acceptance receipt、MCP/plugin/vector、task/workspace、patch approval 等仍 pending。
- Unit tests Job `148364453568` 仍 QUEUED；Gateway 编译修复尚未由 Unit Job 验证。
- Alert Job 的 artifact 上传日志出现 GitHub Actions artifact storage quota exceeded；该步骤配置 `continue-on-error: true`，Job 最终仍 SUCCESS，属于诊断附件存储限制，不是 Alert smoke 测试失败。

### Admin #432 最新状态
- HEAD `24b6892d8be398a523e9569ab693f91d3d398511` / Run `48321028626`；三个 Job 仍 QUEUED。Node session-expiry contract test 尚未执行。

### 本轮验收判断
- 新增事务代理测试：已提交 PR #1589，待 CI，NOT_RUN。
- Backend Alert smoke：最新 SHA PASS。
- Backend PostgreSQL：多项测试成功，当前 AI Dev snapshot lease + parent admission IT 运行中；不能将单个 Job 视为完成。
- Backend Unit：QUEUED，编译修复 NOT_VERIFIED。
- Admin 9 场景测试：接入 CI，QUEUED，NOT_RUN。
- Auth BFF + AI lease Redis 快照组合回归、独立 BrowserContext E2E：仍 NOT_RUN。
- 所有 PR 保持 Draft，不合并、不部署。


### 第七轮 CI 进度追加（14:23 UTC）
- Backend #1588 精确 HEAD `c480d3303eccf5b70a9361e46cbd01dcc22990aa` 的 PostgreSQL Job `148364453443` 已推进：
  - AI Dev snapshot lease and parent admission PostgreSQL IT（步骤 33）SUCCESS。
  - AI Dev acceptance receipt PostgreSQL IT（步骤 34）SUCCESS。
  - AI Dev MCP, Plugin and Vector registry PostgreSQL IT（步骤 35）IN_PROGRESS。
  - AI Dev task/workspace lifecycle、patch approval/grant lifecycle 尚 pending。
- 这两项 PASS 是当前修复 SHA 的实际 PostgreSQL 集成步骤结果，直接证明 lease/parent admission 与 acceptance receipt 的 PostgreSQL IT 已通过；但整个 PostgreSQL Job 尚未完成，且不替代 Auth BFF + AI lease Redis session 快照组合测试。
- Backend Unit Job 仍 QUEUED；Admin 三 Job 仍 QUEUED。
- PR #1589 最新 SHA `f2793f1fde64c4664fc77f372adf8485ad747740` Run `48322781166` PENDING、Jobs 尚不可见；新事务代理测试仍 NOT_RUN。


## 第八轮推进（2026-12-09 14:30 UTC）：核心修复合并、全量后端验收通过、Redis 隔离组合测试

### 已合并的两个修复 PR（合并由 GitHub 记录确认，本轮没有执行合并操作）
- Backend PR #1588：`c480d3303eccf5b70a9361e46cbd01dcc22990aa`，合并提交 `e5fdc50bf2c4c8b5888ac77b458077d052c02592`，合并时间 14:21:34 UTC。
- Admin PR #431：`8a4bd2b751604790d050412edf9bfddeb8a87791`，合并提交 `9cd4503dededf64b225dc3258fa032a0300d84bd`，合并时间 14:24:04 UTC。
- Backend PR #1588 merge commit 已成为 main HEAD；未执行部署。

### Backend #1588 精确 SHA 的完整 CI 结果
- Run `48321160640` 最终 COMPLETED / SUCCESS。
- Alert adapter security smoke Job `148364453030` SUCCESS。
- PostgreSQL integration Job `148364453443` SUCCESS；全部业务步骤已完成，包括：Snapshot Lease + Parent Admission、Acceptance Receipt、MCP/Plugin/Vector registry、Task/Workspace lifecycle、Patch Approval/Grant lifecycle、Provider dual-PostgreSQL migration、AI Redis shared-state、File object staging/cleanup、Worker Stage Outbox dispatcher，以及 PostgreSQL XML gate regression/scheduled XML checks。
- Unit tests Job `148364453568` SUCCESS；日志统计 447 个测试类结果、总计 4,993 tests、0 failures、0 errors、5 skipped。Maven 输出 BUILD SUCCESS；OneVue model Agent tests 与 WAL retention regression 步骤均 SUCCESS。
- Artifact upload 因 GitHub Actions storage quota exceeded 失败，但 Preserve diagnostics 步骤配置 continue-on-error，三个 Job 与 Run 最终均 SUCCESS；该问题仅影响附件上传。
- 这次 Unit SUCCESS 验证了 AuthVersionFilter Redis unavailable 分支 imports 修复，之前编译错误已消除。

### 新增跨 Redis/PostgreSQL 隔离 PR #1590
- PR：`https://github.com/jake1012wj/onevue-webflux/pull/1590`，Draft/OPEN。
- HEAD `2906e5898b42d531351f35ad294cdf222a72ed48`；Run `48324571998` QUEUED。
- 在既有 `SnapshotCaptureLeaseRepositoryPostgresIT` 中增加真实 Redis + PostgreSQL 组合测试。写入带随机标识的 BFF session、pending-session、user-session index、auth_version、revocation tombstone 五类 key；执行 lease acquire/consume/release；逐项断言五类 Redis 值及用户索引保持不变。
- 测试只删除本次创建的五个 Redis key，不使用 FLUSHDB、KEYS 扫描或通配删除；沿用既有 PostgreSQL 集成测试步骤，不增加 CI selector。
- 该测试证明 AI lease 数据库操作不会改变这些 BFF Redis 状态；不等同于真实 Auth BFF HTTP 登录/cookie 生命周期组合测试，也不等同于浏览器 E2E。精确 SHA 测试仍 NOT_RUN（Run QUEUED）。

### 事务代理专项测试 PR #1589
- PR：`https://github.com/jake1012wj/onevue-webflux/pull/1589`，Draft/OPEN。
- 最新 HEAD `aa6d639f960e0a08f926cafa1cdf00ced1d02733`；Run `48323730315` PENDING，尚无 Jobs。
- 加强测试：同时覆盖 acquire 和 consume 两个 @Transactional 方法；DatabaseClient 改为由同一 RoutingConnectionFactory 构建，不再使用 mock DatabaseClient；受控错误验证两次事务启动均触达 master。
- 精确 SHA 测试 NOT_RUN。

### Admin 当前状态
- Admin PR #431 已合并，merge commit `9cd4503dededf64b225dc3258fa032a0300d84bd`。
- Admin PR #432 HEAD `24b6892d8be398a523e9569ab693f91d3d398511`，Draft/OPEN；Run `48321028626` 三个 Job 仍 QUEUED，会话过期 9 场景 Node 测试尚未执行。
- Backend main merge commit `e5fdc50bf2c4c8b5888ac77b458077d052c02592` 的 main CI Run `48322860200` 仍 QUEUED，不能将 PR SHA 的 SUCCESS 自动视为 main SHA CI 完成。

### 仍未完成的关键验收
- Auth BFF HTTP 登录、Cookie/session id 保持、Redis session/pending/user index/auth_version/tombstone 快照的完整端到端组合：NOT_RUN。
- 独立 BrowserContext/storageState E2E：NOT_RUN；禁止刷新或登出用户真实浏览器会话。
- PR #1589、#1590 和 Admin #432 的精确最新 SHA CI：等待执行。
- 本轮没有执行合并或部署；上述 #1588/#431 合并是 GitHub 远端记录显示的既成事实。


### 第八轮追加：Backend 修复 SHA 全部 Job 通过；跨存储测试改为真实 Auth BFF Store
- Backend #1588 Run `48321160640` 已 COMPLETED / SUCCESS：Alert smoke、PostgreSQL integration、Unit tests 三个 Job 全部成功。
- Unit Job 日志统计：447 个测试类结果，4,993 tests，0 failures，0 errors，5 skipped；Maven BUILD SUCCESS；Model Agent tests、WAL retention regression 成功。Artifact upload 受 GitHub Actions storage quota 限制失败，但 continue-on-error，Job 最终 SUCCESS。
- Admin #431 也已合并（merge commit `9cd4503dededf64b225dc3258fa032a0300d84bd`）；本轮没有执行这两个合并，也没有部署。
- PR #1590 已进一步加强，最新 HEAD `488a09c41c4e56e4c490cf367645ed9636d80f62`，Run `48325352657` PENDING。AI Dev 的 `onevue-auth` 依赖仅 test scope，生产依赖仍不引入 Auth 模块；测试直接使用真实 `RedisAuthSessionStore` 保存完整 session 和 MFA pending session，并通过 `AuthVersionProjectionStore` 写入 auth_version，建立真实 revocation tombstone；执行 PostgreSQL lease acquire/consume/release 后，逐项比较会话对象、pending 会话、user-session index、auth_version 和 tombstone 未变。测试清理仅限定随机用户的会话及其 key，不执行全库清理。
- PR #1590 是 Redis store + PostgreSQL lease 的真实跨存储状态隔离集成测试，但尚未覆盖 BFF HTTP cookie/controller 登录链路或独立 BrowserContext；这些仍 NOT_RUN。
- PR #1589 最新 HEAD `aa6d639f960e0a08f926cafa1cdf00ced1d02733`，Run `48323730315` PENDING，事务代理测试扩展至 acquire + consume；未执行。
- Admin #432 Run `48321028626` 三个 Job 仍 QUEUED；Backend main merge SHA `e5fdc50bf2c4c8b5888ac77b458077d052c02592` 的 main CI Run `48322860200` 仍 QUEUED。


### 第八轮最终刷新（14:37 UTC）：main 单元测试通过，跨存储测试切换真实 AuthSessionStore
- PR #1590 最新 HEAD `22b2c2317d8a6ac189776d2d44924c834b201cc1`，Run `48325894181` PENDING、Jobs 尚未分配。之前 HEAD Runs 被后续提交取消，不能用作 PASS。
- PR #1590 的 test-scope Auth 依赖已实际用于测试：`RedisAuthSessionStore` 保存完整 session 与 MFA pending session；`AuthVersionProjectionStore` 推进 auth_version；独立的 revoked-session tombstone 不与当前有效 session 冲突。执行 PostgreSQL lease 生命周期后断言全部状态不变；cleanup 删除完整 session/pending session、随机 userId 的 user index、专属 auth_version 与 tombstone，不影响共享 Redis 其他数据。
- PR #1589 最新 HEAD `aa6d639f960e0a08f926cafa1cdf00ced1d02733` / Run `48323730315` 仍 PENDING，无 Jobs。
- Backend main merge SHA `e5fdc50bf2c4c8b5888ac77b458077d052c02592` 的 Run `48322860200`：Unit tests Job `148369864213` 已 COMPLETED / SUCCESS（AI domain boundaries、unit、Model Agent、WAL retention 均完成）；PostgreSQL integration 与 Alert smoke 仍 QUEUED，因此 main 整体 CI 尚未完成。
- Admin #432 Run `48321028626` 三个 Job 仍 QUEUED。


### 第九轮推进（2026-12-09 14:43 UTC）：加强 Redis 测试数据隔离、失败兜底清理与按需启动
- Backend PR #1590 最新 HEAD `3fa01220f5897e67927e67944ea0513e5cf18e6f`，Run `48326917641` PENDING，尚无执行 Job。
- 新增真实 Auth Store 测试的清理兜底：先走 `RedisAuthSessionStore.deleteAllByUserId` 的撤销路径；无论该路径是否因 Pub/Sub 失败，finally 都精确删除本测试的完整 session key、MFA pending key、随机 userId index、auth_version 和三个关联 tombstone；随后逐项断言所有测试 key 已清除。
- Redis 客户端从测试类 `@BeforeAll` 改为仅在 Redis 隔离测试方法内按需初始化，避免该 PostgreSQL 集成测试类其他测试被无谓地强制依赖 Redis。CI integration job 已设置 `ONEVUE_TEST_REDIS_ENABLED=true`、Redis host/port，Compose 项目为每个 run 独立隔离。
- 源码复核确认 Auth Store 的真实 key 规则：`p-` 前缀进入 pending namespace；user index 精确使用 `onevue:auth:user:sessions:{userId}`；auth_version 使用 `onevue:auth:user:auth-version:{userId}`；撤销 tombstone 使用 `WebSocketRevocation.key(sessionId)`。
- Backend main Run `48322860200` Unit Job SUCCESS；PostgreSQL integration 与 Alert smoke 仍 QUEUED。Admin #432 Run `48321028626` 三个 Job 仍 QUEUED。PR #1589 Run `48323730315` 仍 PENDING。
- 当前 workflow 使用 `self-hosted, macOS, ARM64, onevue-mac` Runner；排队任务没有开始步骤/Job 执行记录。此为调度等待，不是测试失败，也不能算 PASS。
- 完整 BFF HTTP/Cookie 登录生命周期和独立 BrowserContext E2E 仍 NOT_RUN。


### 第十轮推进（2026-12-09 14:46 UTC）：将两个专项测试分支清洁地重置到最新 main；Admin #432 已合并

#### Admin 会话过期拦截器测试
- Admin PR #432 已由 GitHub 记录合并，merge commit `6a0fff471cea0ff030a661728e64c6d8a0adc431`，14:43:02 UTC；本轮没有执行合并。
- PR SHA Run `48321028626` 的三个 Job 仍 QUEUED；Admin main 最新 SHA `af9bd1cf7a76ea74babadd772e34ce59ebdf9225` 的 Run `48327260301` PENDING，三个 Job 均 QUEUED。因此 9 场景测试已合入代码，但尚无精确 SHA 执行证据。

#### 事务代理测试
- 原 PR #1589 已由 GitHub 记录合并，merge commit `ca0e35cb13f4c94fe6f201b5927f8a693e93d840`，14:41:53 UTC；本轮没有执行合并。
- 随后把代理测试升级为加载真实生产 `R2dbcMultiDataSourceConfig`，而非在测试配置中手工复制 DatabaseClient/TransactionManager wiring。现在 Spring 测试上下文导入生产配置，只 mock 低层 ConnectionFactory builder；断言 Repository AOP proxy、真实配置创建的 R2dbcTransactionManager 与 RoutingConnectionFactory bean identity，并执行 acquire/consume 事务探针。
- 为避免原测试分支相对新 mainline diverged，创建清洁主线分支并提交 `a3b9d9951f0c4538c9582e995f6f0cf9300ef736`，新 Draft PR #1592：`https://github.com/jake1012wj/onevue-webflux/pull/1592`。
- PR #1592 精确 SHA Run `48327593958` QUEUED；Jobs（Unit、PostgreSQL、Alert）均 QUEUED。测试 NOT_RUN。
- 旧 follow-up PR #1591 已关闭并标记 superseded，未合并。

#### Redis/Auth Store + PostgreSQL 组合隔离测试
- 为跟上 mainline `9a95184591aab3cd7001a8dcc51c80f62839d179`，把 PR #1590 两个变更文件重新应用到新分支，保持测试实现不变；新 Draft PR #1593：`https://github.com/jake1012wj/onevue-webflux/pull/1593`。
- 最新 SHA `f816d9ea805b6f9bdbd421ae828743a71e3bcdb8`；compare mainline ahead 2 / behind 0，mergeable true。
- Run `48327756609` QUEUED，Unit、PostgreSQL、Alert 三个 Job 均 QUEUED。测试 NOT_RUN。
- 旧 PR #1590 已关闭并标记 superseded，未合并。

#### 当前主线 CI
- Backend main HEAD `9a95184591aab3cd7001a8dcc51c80f62839d179`，Run `48327017763` PENDING。
- 更早 Backend main SHA `e5fdc50bf2c4c8b5888ac77b458077d052c02592` Run `48322860200` 仍 QUEUED（Unit 已 SUCCESS，PostgreSQL/Alert 未开始）；它不是最新 main SHA 验收。
- Admin main HEAD `af9bd1cf7a76ea74babadd772e34ce59ebdf9225`，Run `48327260301` PENDING，三个 Job QUEUED。
- 多个自托管 `onevue-mac` Runner 任务目前均排队，尚无测试步骤执行记录；全部如实标记 QUEUED/PENDING，不能报 PASS。

#### 本轮明确边界
- 没有执行任何 PR 合并或部署。
- 完整 Auth BFF HTTP 登录/Cookie 生命周期、独立 BrowserContext/storageState E2E 仍 NOT_RUN；真实浏览器会话未触碰。


## 第十一轮推进（2026-12-09 14:49 UTC）：刷新四条主线/专项 CI，Admin page guard 已通过

### 精确 SHA 与 Run 状态
- Backend PR #1592 HEAD `a3b9d9951f0c4538c9582e995f6f0cf9300ef736`，Run `48327593958`。Alert adapter security smoke Job `148386861156`、Unit Job `148386861744`、PostgreSQL integration Job `148386861885` 均 QUEUED；无 steps/logs，NOT_RUN。
- Backend PR #1593 HEAD `f816d9ea805b6f9bdbd421ae828743a71e3bcdb8`，Run `48327756609`。Unit Job `148387428001`、Alert Job `148387428519`、PostgreSQL Job `148387428637` 均 QUEUED；无 steps/logs，NOT_RUN。
- Backend main HEAD `9a95184591aab3cd7001a8dcc51c80f62839d179`，Run `48327017763` 仍 PENDING；Jobs API 当前返回空列表。不能标记 main CI PASS。
- Admin main HEAD `af9bd1cf7a76ea74babadd772e34ce59ebdf9225`，Run `48327260301`：
  - Changed admin page standard Job `148385677720` COMPLETED / SUCCESS，包含 Enforce changed admin page standard 成功。
  - Admin page standard unit tests Job `148385678154` QUEUED。
  - Typecheck and build Job `148385678306` QUEUED。
  - 因两个关键 Job 仍排队，Admin main CI 整体不能标 PASS；九场景 session-expiry 测试的执行输出尚未确认。
  
### 本轮推进判断
- 新增实质验收证据：Admin changed-page guard 在最新 main SHA 已通过。
- #1592 生产 R2DBC 配置事务代理测试与 #1593 真实 Auth Redis Store + PostgreSQL lease 隔离测试均已接入 workflow，但精确 SHA 的所有 Job 仍 QUEUED，不能称已执行。
- 当前阻塞表现为多个 self-hosted onevue-mac 任务处于 queued/pending；GitHub 记录没有提供 Runner 离线或故障证据，因此只记调度排队，不推断机器状态。
- 未执行重跑、合并、部署或浏览器操作；未触碰用户真实浏览器会话。
- Auth BFF HTTP/Cookie 生命周期组合回归、独立 BrowserContext/storageState E2E：仍 NOT_RUN。



## 第十二轮推进（2026-12-09 15:10 UTC）：Backend main 全量 CI 通过，验收队列瓶颈收敛

### Backend main 精确 merge SHA 完整 CI
- merge commit `e5fdc50bf2c4c8b5888ac77b458077d052c02592` / Run `48322860200` 最终 COMPLETED / SUCCESS，Unit、PostgreSQL integration、Alert adapter 三个 Job 全部 SUCCESS。
- Unit Job `148369864213`：`TOTAL: tests=2499 failures=0 errors=0 skipped=5`。
- PostgreSQL Job `148369864782`：`TOTAL: tests=552 failures=0 errors=0 skipped=1`；AI Dev 专项 `AI_DEV_TOTAL: tests=123 failures=0 errors=0 skipped=1`；`SnapshotCaptureLeaseRepositoryPostgresIT` 本次 16 tests、0 failures、0 errors、0 skipped。
- Alert Job `148369864972`：18/18 smoke 项通过。
- PG、Unit、Alert 的步骤全部成功。Artifact upload 因 GitHub Actions storage quota exceeded 失败，上传步骤为诊断附件且不改变 Job 最终 SUCCESS；日志仍可直接从 Job logs 读取。
- 该结果只证明上述 Backend main merge SHA，不代表 #1592/#1593 新 HEAD 的专项新增测试已执行。

### CI 队列积压证据
- Admin 最近 100 条 Actions runs 中仍有 9 条 queued，包含 main Run `48327260301` 和多个历史 PR；Admin Build Job `148385678306` 没有执行 steps，Typecheck/lint/BFF 9 场景/Vite build 仍 NOT_RUN。
- Backend #1592 Run `48327593958`、#1593 Run `48327756609` 仍 QUEUED；Backend main 最新 SHA `9a95184591aab3cd7001a8dcc51c80f62839d179` / Run `48327017763` 仍 PENDING。
- Workflow 使用 self-hosted macOS ARM64 `onevue-mac` Runner 标签；Backend main #1588 PG Job 在本轮完成后，仍有其他 PR/Main 队列未启动。公开 Jobs API 不足以断言 Runner 离线或具体容量故障，准确状态记录为调度排队/容量瓶颈待维护侧核查。
- Admin concurrency 对同一 ref 为 `cancel-in-progress: true`；Backend concurrency 为 `cancel-in-progress: false`。不擅自取消旧 run，以免丢失仍有价值的验收证据。

### 专项测试源码覆盖更正
- #1593 PostgreSQL IT 已有独立测试覆盖 lease expiry/reacquire、old token release/consume、Worker failure/timeout/cancel、父级 scope invalidation、archived project/session、cross-tenant scope。此前“仍需补这些场景”的描述已更正；目前缺口是新 HEAD 的真实 CI 执行，而不是缺少全部测试源码。
- #1593 Redis + PostgreSQL 用例验证真实 Auth Store session、MFA pending session、user session index、auth_version、revocation tombstone 在 lease 正常生命周期前后不变；真实 BFF HTTP/Cookie/controller 与独立 BrowserContext E2E 仍 NOT_RUN。
- #1592 生产 R2DBC config 事务代理专项测试仍待精确 SHA CI。

### Issue 与安全边界
- Issue #1587 第十八轮评论 ID `7555438397`。
- 未合并、未部署、未取消/重跑工作流；未触碰用户真实浏览器会话。
- 下一步：持续刷新 #1592/#1593/Admin main 精确 SHA Jobs；队列启动后读取失败日志按首个根因修复。并推动 Runner 队列维护与 Artifact quota 清理/降载；独立 BFF HTTP/Cookie BrowserContext E2E 继续列为 NOT_RUN。


## 第十三轮推进（2026-12-09 15:08 UTC）：#1592 Unit Job 启动并完成前置边界检查

### 最新执行状态
- Backend PR #1592 HEAD `a3b9d9951f0c4538c9582e995f6f0cf9300ef736`，Run `48327593958`：
  - Alert adapter security smoke Job `148386861156` COMPLETED / SUCCESS。
  - Unit tests Job `148386861744` 已从 QUEUED 进入 IN_PROGRESS。
  - Unit Job 已完成 Set up、Checkout、Verify AI domain and database boundaries、AI domain boundary regression tests、Verify Maven modules referenced by PostgreSQL suites、Runner diagnostics、Setup Java；当前执行步骤为 `Run unit tests`，后续 OneVue model Agent tests、WAL retention regression、summary 与诊断步骤尚未执行。
  - 日志下载接口返回 BlobNotFound；因此本轮只有 Job/step 状态证据，没有单测数量、失败数或 Maven 最终结果，不能标 PASS。
  - PostgreSQL integration Job `148386861885` 仍 QUEUED。
- Backend PR #1593 HEAD `f816d9ea805b6f9bdbd421ae828743a71e3bcdb8`，Run `48327756609`：Unit `148387428001`、Alert `148387428519`、PostgreSQL `148387428637` 仍全部 QUEUED。
- Admin main SHA `af9bd1cf7a76ea74babadd772e34ce59ebdf9225`，Run `48327260301`：Changed-page guard 与 18/18 guard unit tests 已 SUCCESS；Typecheck and build Job `148385678306` 仍 QUEUED，BFF session-expiry 9 场景与 Vite build 仍无执行证据。
- Backend main SHA `9a95184591aab3cd7001a8dcc51c80f62839d179`，Run `48327017763` 的 Unit/Alert/PG Jobs 仍 QUEUED；此前 merge SHA `e5fdc50...` 的完整 CI PASS 不能替代当前最新 main SHA 验收。

### 本轮新结论
- #1592 Runner 已实际启动，且 AI domain/database boundary 检查与回归测试步骤均 SUCCESS；这是队列开始消化的证据，但 Unit 主测试仍在执行中。
- Job log endpoint 当前返回 BlobNotFound，不能据此推断测试失败，也不能虚构测试摘要；等待 Job 结束后再次取 steps/logs。
- Admin Build、#1592 PG、#1593 三 Job 和最新 Backend main 仍排队；未确认 Runner 离线或容量根因。
- 本轮没有合并、部署、取消/重跑工作流；未触碰真实浏览器会话。独立 Auth BFF HTTP/Cookie + BrowserContext E2E 仍 NOT_RUN。


## 第十四轮推进（2026-12-09 15:12 UTC）：#1592 Unit 主测试步骤失败，日志接口暂不可取

### 新增验收证据
- Backend PR #1592 HEAD `a3b9d9951f0c4538c9582e995f6f0cf9300ef736`，Run `48327593958`：
  - Alert adapter security smoke Job `148386861156` COMPLETED / SUCCESS。
  - Unit tests Job `148386861744`：步骤 `Run unit tests` 已 COMPLETED / FAILURE；OneVue model Agent tests 与 WAL retention regression 因前序失败 SKIPPED；summary/diagnostics 步骤成功。Job 尾部仍显示 Complete job IN_PROGRESS，故整体 Job 最终结论尚未落定。
  - Unit Job 的前置 AI domain/database boundary 检查、AI domain boundary regression tests、Maven module 引用检查均 SUCCESS。
  - PostgreSQL integration Job `148386861885` 仍 QUEUED。
- Unit Job logs 下载接口返回 GitHub BlobNotFound；Run artifact 列表为空。当前只能确认失败发生在 `Run unit tests` 步骤，无法确认 Maven 首个失败原因、测试类、断言或是否为基础设施问题。不得推测失败根因，也不得把它归类为代码测试失败已定位。
- #1593 Run `48327756609` 三个 Job 仍 QUEUED。
- Admin main Run `48327260301` 的 changed-page guard 和 guard unit tests SUCCESS（18/18）；Typecheck/build Job `148385678306` 仍 QUEUED。
- Backend main Run `48327017763` 的 Unit/Alert/PostgreSQL 三 Job 仍 QUEUED。

### 处置与边界
- 当前不自动重跑 #1592 failed unit job：缺少首个失败日志，盲目重跑会掩盖确定性失败与环境偶发失败的区别。待取得日志/诊断摘要后先定位，再决定最小范围修复或仅重跑失败 Job。
- 没有合并、部署、取消工作流或修改产品代码；没有触碰真实浏览器会话。独立 Auth BFF HTTP/Cookie + BrowserContext E2E 仍 NOT_RUN。


## 第十五轮推进（2026-12-09 15:16 UTC）：定位 #1592 Unit 唯一错误为测试连接工厂 metadata 缺失

### 精确失败根因（来自原始 Job 日志）
- Backend PR #1592 HEAD `a3b9d9951f0c4538c9582e995f6f0cf9300ef736`，Run `48327593958`，Unit Job `148386861744` 已 COMPLETED / FAILURE。
- 原始日志可下载，Maven 汇总：`TOTAL: tests=2495 failures=0 errors=1 skipped=5`；失败模块 `onevue-ai-dev`。
- 唯一错误：
  `SnapshotCaptureLeaseRepositoryTransactionalProxyTest.repositoryProxyUsesProductionRoutingFactoryForAcquireAndConsume:45`
  Spring 创建 `postgresqlEntityOperations` 时失败：
  `Cannot invoke "io.r2dbc.spi.ConnectionFactoryMetadata.getName()" because "metadata" is null`。
- 生产 `onevue-common/onevue-common-database/src/main/java/com/onevue/database/config/R2dbcMultiDataSourceConfig.java` 已核对：生产 Bean 用 routing ConnectionFactory 构建 DatabaseClient，再创建 R2dbcEntityTemplate。当前测试用 mock builder 替换底层 ConnectionFactory builder；日志显示测试上下文在解析 R2DBC dialect/metadata 时拿到 null metadata。
- 因此当前证据指向测试替身 ConnectionFactory 未提供有效 `ConnectionFactoryMetadata`，而非业务断言失败；尚不能排除测试上下文其他 wiring 问题。应在测试 fixture 中为 mock ConnectionFactory 提供非空、PostgreSQL 兼容 metadata（getName 返回 PostgreSQL 驱动名），并确保生产 RoutingConnectionFactory/DatabaseClient/EntityTemplate/TransactionManager 的 Bean wiring 仍由真实配置创建；不要 mock 掉需要验证的生产代理/路由链。
- 日志还确认：除这 1 个 Error 外，其余 2,494 个执行/跳过计数均无失败；Auth BFF、RedisAuthSessionStore、AuthVersionFilter、AI Dev Worker/Lease 相关单测均无失败。精确汇总保留原始 Maven TOTAL：2495 tests, 0 failures, 1 error, 5 skipped。

### 其他状态
- #1592 PostgreSQL Job `148386861885` 仍 QUEUED。
- #1593 Run `48327756609` 三 Job 仍 QUEUED。
- Admin main Run `48327260301` Build Job `148385678306` 仍 QUEUED；guard 18/18 SUCCESS。
- 本轮未修改产品代码，未重跑；先记录精确 fixture 根因，待测试源码可读后修复并重验。未合并、部署、取消工作流或触碰真实浏览器。BFF HTTP/Cookie BrowserContext E2E 仍 NOT_RUN。


## 第十六轮推进（2026-12-09）：修复 #1592 测试 fixture 并推送至正确 PR 分支

### 源码修复
- 通过 #1592 的 PR metadata 确认其真实 head 分支为 `test/ai-lease-reactive-transaction-proxy-mainline`（此前同名无 `-mainline` 的分支不是该 PR head）。
- 对照 #1592 精确 diff 和生产 `RoutingConnectionFactory.getMetadata()` 实现，确认路由工厂直接委托 primary factory 的 `getMetadata()`。
- 在 `onevue-ai-dev/src/test/java/com/onevue/ai/dev/workspace/SnapshotCaptureLeaseRepositoryTransactionalProxyTest.java` 测试 fixture 中恢复显式 metadata stub：`ConnectionFactoryMetadata.getName() -> "PostgreSQL"`，并分别为 master/slave ConnectionFactory 的 `getMetadata()` 返回该 metadata。
- 保留真实 `R2dbcMultiDataSourceConfig`、RoutingConnectionFactory、DatabaseClient、EntityTemplate、ReactiveTransactionManager 和 repository AOP proxy；只 mock 底层 builder/connection factory，未削弱被测生产 Bean wiring。
- 正确 PR 分支更新提交：`b3884de59777e9931513ed6ea212e90e77cf6f77`。随后重新读取 PR metadata，确认 #1592 head 已更新为该 SHA；也重新读取分支文件，确认 metadata stub 已落入正确分支。
- 之前误更新了相似但非 PR head 的 sibling 分支 `test/ai-lease-reactive-transaction-proxy`，提交 `4600ca06746911800e547c2ebb86c2fa2c94a157`；该提交不属于 #1592 head，不能作为 PR 验收证据。

### 验证状态
- 新 SHA `b3884de59777e9931513ed6ea212e90e77cf6f77` 的 workflow-run 查询尚未返回任何 Run（pull_request 与 push event 均为空）；因此修复已提交，但 CI 对新 SHA 仍为 NOT_RUN，不能宣称修复通过。
- #1592 旧 Run `48327593958` Unit 仍是失败证据（旧 SHA）；PostgreSQL Job `148386861885` 仍 QUEUED。
- #1593 Run `48327756609` 三 Job 仍 QUEUED；Admin Run `48327260301` Build 仍 QUEUED，page guard 18/18 PASS；Backend main Run `48327017763` 三 Job 仍 QUEUED。
- 未重跑旧 SHA 的失败 Job，避免把旧 SHA 的重跑结果混淆成修复 SHA 验收；未合并、部署、取消工作流，未触碰真实浏览器。BFF HTTP/Cookie BrowserContext E2E 仍 NOT_RUN。


## 第十七轮推进（2026-12-09）：修复 SHA 已触发 workflow，但仍处于 Pending

### #1592 新 SHA CI 状态校正
- PR #1592 最新 head 仍为 `b3884de59777e9931513ed6ea212e90e77cf6f77`，分支 `test/ai-lease-reactive-transaction-proxy-mainline`，OPEN / Draft。
- 重新查询该 SHA workflow，发现已创建 Run `48333764430`，状态 `pending`，conclusion 为空。此前第十六轮写作“workflow 查询没有返回 Run”已被新查询结果更新；准确状态应为 Run 已创建但尚未开始执行。
- 对 Run `48333764430` 查询 Jobs 两次均返回空数组，Commit combined status 也尚无 status entries；当前没有 Unit/PostgreSQL job 执行或通过证据。Artifacts 为空。
- 因此修复代码已经进入 PR HEAD，CI 已排队/待处理，但尚不能标记 PASS，也没有新的失败根因。

### 并行验收最新刷新
- #1593 PR HEAD `f816d9ea805b6f9bdbd421ae828743a71e3bcdb8`，OPEN / Draft；Run `48327756609` 的 Unit、Alert Smoke、PostgreSQL 三个 Job 仍 QUEUED。
- Admin Run `48327260301`：Changed admin page standard SUCCESS；Admin page standard unit tests SUCCESS（18/18）；Typecheck and build 仍 QUEUED。
- Backend main Run `48327017763`：Unit、Alert Smoke、PostgreSQL 三个 Job 仍 QUEUED。
- 对 #1593 patch 做了静态复核：测试通过 test-scope 引入 onevue-auth，使用真实 RedisAuthSessionStore / AuthVersionProjectionStore 建立 full + MFA pending sessions，并核对 user index、auth_version、revocation tombstone 在 lease lifecycle 前后不变；清理使用精确随机测试 key，没有 FLUSHDB/KEYS/通配符清理。静态复核不等于 PostgreSQL/Redis 集成测试执行通过。
- 未合并、部署、取消 workflow，未触碰真实浏览器。独立 BFF HTTP/Cookie BrowserContext E2E 仍 NOT_RUN。


## 第十八轮推进（2026-12-09）：确认 CI 调度持续停滞，转入调度根因排查

### 最新刷新
- #1592 PR head 仍为 `b3884de59777e9931513ed6ea212e90e77cf6f77`，Run `48333764430` 仍为 `pending`，Jobs 为空，pull_request 事件查询仅返回该 pending Run，push 事件无 Run，commit combined status 无条目。
- #1593 head 仍为 `f816d9ea805b6f9bdbd421ae828743a71e3bcdb8`；Unit `148387428001`、Alert Smoke `148387428519`、PostgreSQL `148387428637` 均 QUEUED。
- Admin Run `48327260301`：页面规范检查 SUCCESS、单测 18/18 SUCCESS；Build Job `148385678306` QUEUED。
- Backend main Run `48327017763`：Unit `148401964920`、Alert `148401965829`、PostgreSQL `148401965904` 均 QUEUED。
- #1592/#1593 PR HEAD 未变化；#1592 reviews 当前为空。
- GitHub code search 对 `workflow_dispatch` / workflow trigger 的检索未返回匹配文件，当前不能据此断言 workflow 没有 dispatch；也没有可用的 workflow dispatch 工具。不可猜测工作流文件路径或盲目触发。

### 本轮处理结论
- 现有证据支持“CI 调度/Runner 阶段阻塞”，不支持“新 SHA 测试失败”或“修复通过”。
- 需要仓库管理员/Runner 维护侧检查 Actions pending run 的实际状态、runner 在线/标签匹配、并发组等待/取消、环境审批或 workflow queue；取得 Run 级事件信息后再定根因。
- 不重跑旧 SHA，不制造无意义提交，不调整生产代码来绕过 CI。
- 未合并、部署、取消 workflow、触碰真实浏览器。


## 第十九轮推进（2026-12-09）：补齐验收矩阵缺口审计

### 新发现：#1593 目前只验证 Redis 持久态，不覆盖 BFF HTTP/Cookie 链路
复核 #1593 分支测试文件 SnapshotCaptureLeaseRepositoryPostgresIT.java（blob b65e08bb0df1de89276cd209cd7cc230f246e2ee）：
- 已覆盖真实 RedisAuthSessionStore、完整会话、MFA pending 会话、user session index、auth_version、独立 revocation tombstone，并与 PostgreSQL lease lifecycle 同测。
- 同一测试类未发现 Cookie/Set-Cookie、/auth/me、WebTestClient 或 HTTP client 调用。
- 因而它能证明 lease 生命周期没有直接改变这些 Redis 记录，但不能证明 BFF HTTP 会话在 lease 操作前后仍有效，也不能证明 /auth/me 和受保护 API 可继续访问。
- 这属于验收覆盖缺口，不是当前 CI 测试失败；不得将 Redis backing-state assertion 等同于完整 BFF 登录链路验收。

### 补强要求
在独立测试环境、独立测试用户和隔离 Redis/PostgreSQL fixture 中增加端到端集成断言：
1. 通过真实 BFF 登录流程获取 Cookie（不使用真实用户浏览器 Cookie）。
2. 保存 Cookie 原值及 auth session/index/auth_version/tombstone 快照。
3. 执行 AI lease acquire/heartbeat/consume/release，以及 worker timeout/error/cancel 场景。
4. 使用同一测试 Cookie 调用 /auth/me 和一个受保护 API，确认仍成功；比较 Cookie 与 Redis 会话快照未被意外改变。
5. 只有显式 auth invalidation 才应触发 session expiry；普通 AI 401/403/409/5xx 不应登出。
6. finally 只清理该测试用户与测试会话精确 key，不执行 FLUSHDB/KEYS/通配符清理。

### 本轮状态
- #1592 仍为 Pending 且 Jobs 为空；#1593 三 Job 仍 QUEUED；Admin Build 仍 QUEUED；Backend main 三 Job 仍 QUEUED。
- 未提交产品代码：当前可见 PR 变更面为测试文件，且 CI 尚未启动；没有可靠证据支持修改生产实现。
- 未合并、部署、触碰真实浏览器。此轮将明确的 HTTP/Cookie 验收缺口记录到 Issue #1587，等待后续独立测试补强。

## 第二十轮推进（2026-12-09）：#1592 未验收先合并的状态风险

### 外部状态变化（非本轮执行）
- 刷新 GitHub PR 元数据发现 #1592 已由外部操作合并：merged_at 2026-12-09T15:22:22Z，merge commit `7d33c3534255b2b653cb0132f5b53be90c9f2ea6`；本轮没有执行合并。
- PR head 仍为 `b3884de59777e9931513ed6ea212e90e77cf6f77`。该 PR 描述中的 Validation SHA `a3b9d9951f0c4538c9582e995f6f0cf9300ef736` 与 PR 当前 head SHA 不一致，需在审计时避免混淆。
- 对应 Run `48333764430` 已生成三个 Job：PostgreSQL `148416109111`、Unit `148416109586`、Alert smoke `148416109655`，目前全部 QUEUED；无执行步骤/结论，commit combined status 仍为空，不能标记 PASS。
- 对 merge commit `7d33c3534255b2b653cb0132f5b53be90c9f2ea6` 查询 push / pull_request workflow runs 均未返回记录。

### 处置要求
- 将 #1592 标记为“代码已合并，CI 验收待执行”，不是“验收通过”。
- 需要维护侧明确是否允许在主干合并后执行 Run `48333764430`；如需补充验证，必须在精确合并 SHA `7d33c...` 或可证明包含该提交的 main SHA 上运行，不能拿旧 SHA 或不同 PR 的结果替代。
- 追踪 #1593 三 Job（仍 QUEUED）、Admin Build（仍 QUEUED）、Backend main 三 Job（仍 QUEUED）；BFF HTTP/Cookie 覆盖缺口仍存在。
- 未执行合并、部署、取消 workflow；未访问真实浏览器。


## 第二十一轮推进（2026-12-09）：合并后主干 SHA 与 CI 队列重新对齐

### 主干变化与精确验收对象
- 重新读取 Backend `main` 分支，当前 HEAD 为 `b5abd951eba95f471cbfc6d82c87aa35d4d3307a`。
- 该 main commit 的父提交包含 #1592 merge commit `7d33c3534255b2b653cb0132f5b53be90c9f2ea6`，因此它是目前应优先验收的主干 SHA。
- 精确 main SHA 已创建 backend-ci Run `48335447456`，状态 PENDING；combined commit statuses 为空，尚无 PASS 证据。
- #1592 原 Run `48333764430` 已分配三个 Job（PostgreSQL `148416109111`、Unit `148416109586`、Alert `148416109655`），当前仍全部 QUEUED。不要将 Job 已分配误判为已执行。
- 对 merge commit `7d33c...` 单独查询 push/pull_request workflow 均未返回 Run；当前主干 SHA 的 Run 是更直接的验收目标。

### 并行状态
- #1593 HEAD `f816d9ea805b6f9bdbd421ae828743a71e3bcdb8`：Unit、Alert、PostgreSQL 三 Job 仍 QUEUED。
- Admin main Run `48327260301`：changed-page guard SUCCESS，page-standard unit tests SUCCESS（18/18）；Typecheck/build Job `148385678306` 仍 QUEUED。
- Backend main 前一 SHA `9a95184591aab3cd7001a8dcc51c80f62839d179` 的旧 Run 不替代新 main SHA `b5abd951...` 的验收。

### #1593 静态补充审计
- 当前 PR patch 仅在测试范围引入 `onevue-auth`，并用真实 `RedisAuthSessionStore` / `AuthVersionProjectionStore` 对 Redis 会话状态做前后快照；未发现 BFF HTTP 登录、Cookie/Set-Cookie、`/auth/me` 或受保护 API 请求。
- 因此 Redis backing-state isolation 与 HTTP/Cookie session continuity 必须分开验收；后者仍是未覆盖项，不能由前者推断通过。

### 处置边界
- 当前 GitHub 工具连接可读 workflow、jobs、steps、logs 和 rerun failed jobs，但没有可用的 workflow_dispatch/runner 管理写操作；所有 Job 仍 queued 时也没有可安全重跑的失败 Job。
- 不触碰真实浏览器会话，不合并/部署/取消 workflow，不用旧 SHA 结果冒充新 SHA 通过。
- 当前状态：#1592 已合并但 CI 未通过验收；Backend main 最新 SHA PENDING；#1593 与 Admin build QUEUED；BFF HTTP/Cookie E2E NOT_RUN。


## 第二十二轮推进（2026-12-09）：修复 #1593 Auth JAR classpath 阻塞并校正 CI 接线

### 新证据与阻塞根因
- 刷新 #1593 PR 元数据：状态 CLOSED、merged=false；PR body 明确记录 local acceptance 因 onevue-auth Spring Boot executable JAR 导致 `com.onevue.auth.*` 类无法被 AI Dev 集成测试加载。该 PR 未合并，旧的三 Job QUEUED 结果不能作为当前验收分支。
- 静态读取 main 的 `onevue-auth/pom.xml`：模块声明 `spring-boot-maven-plugin`，没有为测试消费者保留普通 JAR 的配置。
- 静态读取 main 的 `.github/workflows/backend-ci.yml`：AI Dev lease PostgreSQL 专项实际执行 Surefire `-Dtest=SnapshotCaptureLeaseRepositoryPostgresIT,... test`，并未启用 `-Pintegration`。因此只在 Maven integration profile 中覆盖属性，无法修复现有 CI 命令；这一点已在本轮进一步更正。

### 修复提交
- 新 Draft PR #1594：https://github.com/jake1012wj/onevue-webflux/pull/1594
- 最新 HEAD `58379c37b94afac4f492efebbf441bb18710c88f`，分支 `fix/ai-auth-test-reactor-plain-jar`。
- `onevue-auth/pom.xml`：`spring-boot.repackage.skip` 默认 false；仅 `integration` profile 覆盖 true，保持默认生产打包行为。
- `.github/workflows/backend-ci.yml`：AI Dev snapshot lease / parent admission 专项命令显式增加 `-Dspring-boot.repackage.skip=true`，因为该 CI 命令不启用 `-Pintegration`。属性只作用于该 Maven 调用，不改变默认生产构建。
- AI Dev 对 `onevue-auth` 仍是 test scope；未引入生产模块依赖。
- PR 描述已更新，明确精确 SHA 验收要求和 BFF HTTP/Cookie 缺口。

### 最新 SHA 验收状态
- #1594 最新 SHA workflow Run `48337479350` 已创建，状态 PENDING；Jobs 查询为空。之前 HEAD 的 Run `48337276829`（其三个 Job 曾 QUEUED）不能替代当前最新 SHA。
- Backend main SHA `b5abd951eba95f471cbfc6d82c87aa35d4d3307a` Run `48335447456` 仍 PENDING，Jobs 为空，combined status 无条目。
- #1592 原 Run `48333764430` 的三个 Job仍 QUEUED；#1593 已关闭未合并。
- Admin main Run `48327260301` 的 page guard 与 18/18 guard 单测 SUCCESS；Typecheck/build 仍 QUEUED。
- 本轮只完成 GitHub 源码提交与静态审计；没有本地 Maven、真实 Redis/PostgreSQL 或 BFF HTTP 执行证据。不得标记 PASS。

### 后续验收
1. #1594 精确 SHA Job 启动后，核对 AI Dev lease 专项步骤确实执行新增 Maven 属性。
2. 确认 Auth 类可从 reactor test classpath 加载，真实 Redis Auth Store + PostgreSQL lease IT 实际执行并读取测试摘要。
3. 验证默认构建仍执行 Boot repackage；不能以关闭 Auth repackage 作为生产默认行为。
4. 另行增加真实 BFF 登录 Cookie、`/auth/me`、受保护 API 的同 Cookie 连续性测试；Redis 状态快照不替代 HTTP 验收。
5. 继续追踪 Backend main、Admin Build 和 #1594 的真实 Job 结果；不把 PENDING/QUEUED 当 PASS。

- Issue #1587 第二十二轮评论：`7556292544`。
- 未合并、部署、取消工作流或触碰真实浏览器会话。


## 第二十三轮推进（2026-12-09）：审查并纠正 Auth JAR 修复假设

### 新静态证据
- #1594 patch 的 CI 专项 Maven 命令终止于 `test` 生命周期目标，而 Spring Boot Maven Plugin repackage 默认绑定 `package`。因此在该命令中增加 `-Dspring-boot.repackage.skip=true` 可能不产生任何作用；不能将其描述为已经修复 Auth 类加载根因。
- 根 POM modules 明确包含 `onevue-auth`；#1593 为 `onevue-ai-dev` 增加的依赖是 test scope。仍需确认 reactor `-am` 的 test-scope 依赖是否按预期纳入，以及 Surefire runtime classpath 实际解析到哪里。
- #1593 patch 将真实 Auth Store 引用加入 `SnapshotCaptureLeaseRepositoryPostgresIT`；但现有 CI Job 仍无真实执行结果，未获得原始完整失败日志/堆栈。
- #1594 早期 SHA Run `48337276829` 的 Alert Job 一度 IN_PROGRESS，但只有 Set up job step；日志下载 BlobNotFound。最新 SHA Run `48337479350` 仍 PENDING、Jobs 空。

### 纠偏动作
- 已更新 PR #1594 描述：定位为待验证构建诊断修正，不宣称解决根因；明确要求取得原始 Maven 命令和完整异常，区分 compile/testCompile/runtime classpath，再决定是否调整 artifact packaging。
- Issue #1587 第二十三轮评论：`7556384917`。
- 不以无效 skip 参数、跳过测试或 mock Auth Store 代替根因修复。

### 验收状态刷新
- Backend main SHA `b5abd951eba95f471cbfc6d82c87aa35d4d3307a` Run `48335447456` 仍 PENDING、Jobs 空、combined statuses 空。
- #1592 Run `48333764430` 三 Job 仍 QUEUED。
- #1593 CLOSED、未合并。
- #1594 Draft/OPEN，HEAD `58379c37b94afac4f492efebbf441bb18710c88f`；最新 SHA Run PENDING、Jobs 空。
- Admin guard 两个 Job SUCCESS（18/18 单测）；Admin Typecheck/Build 仍 QUEUED。
- BFF HTTP/Cookie、`/auth/me`、受保护 API 同 Cookie 连续性 E2E 仍 NOT_RUN。

### 下一步
1. 取得 #1593 原始失败完整日志/本地命令和异常栈。
2. 在 CI 中输出 reactor project list、Auth test classes 产物存在性、Surefire 实际 classpath；明确是否从 reactor `target/classes` 或本地 Maven artifact 加载。
3. 仅根据证据修复，并在精确 SHA 上执行真实 Redis + PostgreSQL 测试。
4. 独立补齐 BFF HTTP/Cookie 同 Cookie 连续性测试。

本轮完成静态生命周期审计和验收口径纠偏；没有本地 Maven/Redis/PostgreSQL 执行证据，不标 PASS。未合并、部署、取消工作流或触碰真实浏览器。


## 第二十四轮推进（2026-12-09）：把真实 Auth Redis 测试移入有效 PR

### 新发现
- PR #1594 初始 patch 只有 `onevue-auth/pom.xml` 和 workflow 两个文件；#1593 的测试源码与 test-scope Auth 依赖并未随分支带入。由于 #1593 已关闭未合并，#1594 初始 CI 无法运行新 Auth Redis 测试。
- #1593 原始失败描述是本地 `integration verify`；当前 backend-ci 专项命令执行 Maven `test`。test 阶段不会执行 package/repackage，故 workflow 中添加 repackage skip 参数是无效的。

### 已完成代码变更
- #1594 当前 HEAD：`873b3a6294840ff502742bc8bd5f4cf95a6b9eab`。
- 将 #1593 中真实 Redis 隔离测试移植到 #1594 分支的现有 `SnapshotCaptureLeaseRepositoryPostgresIT`，以 main 当前测试文件为底稿保留其他测试，再插入新增 Redis 用例。
- `onevue-ai-dev/pom.xml` 增加 `onevue-auth` test-scope 依赖；不增加生产依赖耦合。
- 新用例使用真实 `RedisAuthSessionStore`、`AuthVersionProjectionStore`，在 PostgreSQL lease acquire/consume/release 前后核对 full session、MFA pending session、用户 session index、auth_version、revocation tombstone，并只清理本测试精确 key。
- 删除 CI `test` 命令中的无效 repackage skip 参数。Auth POM integration profile 仍用于显式 `integration verify`，默认生产 repackage 保持。
- PR #1594 描述已改写，明确测试覆盖与 HTTP E2E 的边界。

### 验收状态
- PR #1594 Draft/OPEN，HEAD `873b3a6294840ff502742bc8bd5f4cf95a6b9eab`。
- 最新 SHA workflow Run `48338960936` PENDING、Jobs 空；无 Surefire/Redis/PostgreSQL 执行日志。
- Backend main Run `48335447456` Jobs 空。
- Admin guard 18/18 SUCCESS；Admin Typecheck/Build QUEUED。
- BFF HTTP/Cookie、`/auth/me`、受保护 API 同 Cookie 连续性 E2E 仍 NOT_RUN。

### 下一步
1. 在精确 SHA Run 中确认新增用例被 Surefire 发现并执行，收集测试数量与日志。
2. 验证 `-Pintegration ... verify` 的普通 Auth artifact 和默认 Boot repackage 两种打包路径。
3. 补充真实 BFF HTTP/Cookie 同 Cookie 连续性端到端测试；Redis backing-state 断言不能替代该测试。

本轮为真实测试代码/依赖补齐及生命周期配置纠偏；没有本地或 CI 执行 PASS 证据。未合并、部署或访问真实浏览器。


## 第二十五轮推进（2026-12-09）：修复 Redis fixture 字段遗漏

### 静态编译缺陷
- 复核 #1594 移植后的 `SnapshotCaptureLeaseRepositoryPostgresIT` 时发现，新测试引用 `redis` 与 `redisFactory`，但移植过程中漏掉两个静态字段声明；这会在 Java 编译阶段导致 cannot find symbol。
- 已在该测试类声明 `private static LettuceConnectionFactory redisFactory` 与 `private static ReactiveStringRedisTemplate redis`，沿用已有 Redis 初始化和 `@AfterAll` 关闭生命周期。
- backend-ci 的 PostgreSQL integration job 静态配置包含 `ONEVUE_REDIS_TEST=true`、Redis host/动态 port，并在 AI Dev lease 专项测试前完成端口导出；Redis endpoint 有 workflow 配置依据。

### 当前精确状态
- #1594 HEAD：`8d8202ebe324c960d4ec673cfa73f3210a55cec1`，Draft/OPEN、未合并。
- 精确 SHA workflow runs 查询为空；combined status 无新证据。
- Backend main combined status 为空。
- 本轮为源码静态修复，未执行本地 Maven 编译，未取得 CI PASS。
- BFF HTTP/Cookie、`/auth/me`、受保护 API 同 Cookie E2E 仍 NOT_RUN。

### 下一步
1. 取得精确 SHA CI，先确认 testCompile 通过。
2. 核对 Surefire 是否发现并执行新增 Redis + PostgreSQL 用例，审阅实际报告与日志。
3. 单独补齐 BFF HTTP/Cookie 连续性 E2E，不能用 Redis 状态快照替代。

本轮未合并、部署或访问真实浏览器。


## 第二十六轮推进（2026-12-09）：Reactive Redis 清理 API 修复与 PR 恢复

### 新发现与修复
- 对 #1594 Redis 测试进行 API 级静态审查，发现 `ReactiveStringRedisTemplate.delete(key1, key2, ...)` 使用了不存在的多参数重载；Reactive Redis API 支持单 key 或 Publisher。
- 已改为 `redis.delete(Flux.just(key1, key2, ...)).block()`，继续精确删除本测试创建的 key，不使用 FLUSHDB、KEYS 或通配符。
- 代码提交：`02f0c03bccfaa073b567450fad31ab2aa3c8b8e7`。

### 验收状态
- 旧 SHA `8d8202e...` Run `48339779559` 仍 PENDING、Jobs 为空，不包含本轮修复。
- 新 SHA workflow runs 与 combined status 查询均为空，未获得 testCompile 或测试执行证据。
- #1594 曾被关闭但未合并；已重新打开，Draft/OPEN，head `02f0c03...`，base main `c0e0f4dc077237b862370277c5db0522319808ce`，mergeable=true。
- Redis + PostgreSQL backing-state 测试仍待 CI；BFF HTTP/Cookie、`/auth/session/me`、Gateway protected API 同 Cookie E2E 仍 NOT_RUN。
- 未合并、部署或访问真实浏览器。


## 第二十七轮推进（2026-12-09）：BFF Controller 同 Cookie 连续请求回归

### 新增测试
- 在 `onevue-auth/src/test/java/com/onevue/auth/controller/BffSessionControllerTest.java` 新增 `loginCookieRemainsUsableAcrossMeAndRefreshRequests`。
- 使用 WebTestClient 走真实 BffSessionController HTTP 路由，登录响应断言 `onevue_session=s1` 且 HttpOnly，随后使用同一 Cookie 连续调用 `GET /auth/session/me`、`POST /auth/session/refresh`、再次 `GET /auth/session/me`。
- BffSessionService 在该测试中为 mock；只验证 Controller HTTP/Cookie 编排，不代表真实 Redis、PostgreSQL、Gateway protected API 或真实登录链路通过。
- 提交：`3ffdc31bd40a5ccd7b0fd0065fba8a39e4eab6e3`。PR #1594 描述已更新。

### 验收状态
- PR #1594 Draft/OPEN、未合并，HEAD `3ffdc31...`。
- Run `48340517674` 对应前一 SHA `02f0c03...`，PENDING、Jobs 为空；不包含新增 Controller 测试。
- 最新 HEAD workflow runs / combined status 暂无新证据；新增 Controller 测试与 Redis + PostgreSQL 用例均待 CI 实际执行。
- 下一步需补真实 Redis session store + BFF HTTP + Gateway protected API 同 Cookie 集成链路；不得以 mock Controller 测试替代。
- 未合并、部署或访问真实浏览器。
