# 2026-12-10：授权撤权主线与 Gateway 验收状态刷新

## Backend 主线精确证据

- Backend main SHA：`1e88afce2bf2a07de9635efe1ac30df1092af968`。
- Push workflow Run #9750：`48488693608`，head SHA 与 main 精确匹配，最终 `completed / success`。
- Unit tests Job `148953915301`：SUCCESS；日志汇总 420 tests，0 failures，0 errors，0 skipped。
- PostgreSQL integration Job `148953915648`：SUCCESS；日志汇总 576 tests，0 failures，0 errors，1 skipped。真实 run-scoped disposable PostgreSQL + Redis 启动、迁移、清理步骤均成功。
- Alert adapter security smoke Job `148953915818`：SUCCESS。
- 新增 `AuthVersionFilterSignedJwtRedisIT`：4 tests，0 failures，0 errors，0 skipped。它覆盖真实签名 JWT、Nimbus decoder、AuthVersionFilter 与 Redis；不等同完整 Gateway SecurityWebFilterChain / route forwarding E2E。
- 以上三个 Job 现已全部 SUCCESS；纠正此前“Alert Job 仍 QUEUED”的中间状态。已通过的 4 项 Filter+Redis IT 与共享基础检查不重复执行，除非相关逻辑变更。

## PR #1607 与后续 OAuth 白名单复核

- PR #1607：CLOSED / NOT MERGED，head `be6f695a230951d8e70a7d944dbec8ac386239ed`。不重开、不修改关闭分支、不合并、不部署。
- 关闭前 Run #9749 的 Unit Job 曾在新增 IT 的 testCompile 阶段失败（cookie 参数类型及 AssertJ overload ambiguity）；该旧 SHA 失败保留为历史，不覆盖主线 Run #9750 已通过的修正结果。
- 后续 OAuth BFF 会话端点审计发现 `/auth/oauth2/authorize` 与 `/auth/oauth2/consent` 需要 BFF Session，不应被当作无会话公开白名单。PR #1609 当前 OPEN / Draft，head `672963e4cbbdc5aa4d2cf0ea058644b344249d04`，base main `1e88afce2bf2a07de9635efe1ac30df1092af968`。
- PR #1609 对应 Run #9753 / `48491248464`：Alert adapter security smoke Job `148962405451` SUCCESS；Unit Job `148962405776` QUEUED；PostgreSQL integration Job `148962405842` QUEUED。新增 OAuth 路由测试仍 NOT_RUN / NOT_VERIFIED；不得从主线 Run #9750 继承 PASS。
- PR #1609 是后续白名单审计变更，必须独立按 exact-head 验收；不将其当作 PR #1607 的重开或替代验收，也不自动合并。

## 尚未完成的授权传播工作

- Issue #1559 仍 OPEN。用户角色分配、用户数据范围变更与 JWT authVersion/会话撤销传播仍是主线待完成问题；既有场景 A 的真实 PostgreSQL Outbox 原子性 PASS 和场景 C 的 Gateway Filter+Redis PASS 只覆盖各自明确边界，不代表全部撤权入口、BFF/JWT 跨层行为完成。
- 仍需补齐授权变更入口到持久化 auth_version/outbox、Redis 投影、Gateway 旧 JWT 拒绝的端到端调用链；同时核实失败补偿、重试幂等、Redis 重建与跨租户版本语义。
- Issue #1600 的 Mobile Refresh Controller 接入、客户端 Idempotency-Key 契约和响应丢失恢复仍未完成；Store 级 16 项 Redis 测试不能代替 HTTP Controller 全链路。

## 执行边界

本次只刷新 GitHub Issue/PR/Actions Job 元数据并归档；没有本地 checkout、Maven 执行或连接 CI Redis/PostgreSQL。任何未在 exact-head Job 中实际执行的测试均保持 NOT_RUN / NOT_VERIFIED。


## 二、2026-12-10：授权入口主干源码复核（纠正历史待办状态）

### 当前 main 精确源码证据

- Backend main：`1e88afce2bf2a07de9635efe1ac30df1092af968`。
- `AdminServiceImpl.java` blob：`29a64b6fa72987fd4ca611b3b08226b681b1476b`。
- `AuthVersionOutboxProducer.java` blob：`26a3c87c4d3db0090d472eba979ad958bafc563c`。
- `AuthVersionFilter.java` blob：`5e9dd861d06e4ad8c53f6b6ff1ade3d07dff89e6`。

### 已经进入 main 的修复（不得重复按旧问题描述）

1. `saveUserDataPermissions` 已在事务中锁定用户行、比较规范化前后数据范围；只有发生实际变化时，替换范围记录后调用 `authVersionOutboxProducer.recordUserChanges(..., "USER_DATA_SCOPE", ...)`。
2. `assignRoles` 通过 `replaceRolesAndRecord` 锁定用户行，比较旧/新角色列表；实际变化时先替换关系，再调用 `recordUserChanges(..., "USER_ROLE_ASSIGNMENT", ...)`。入口带 `@Transactional`。
3. Producer 对 userIds 去重，逐用户执行 `UPDATE onevue_user SET auth_version = auth_version + 1 ... RETURNING auth_version`，再插入 PENDING Outbox 事件；注释明确要求授权变更、DB 版本递增和事件写入在主 PostgreSQL transactionManager 下原子回滚。
4. `AuthVersionFilter` 当前对受管理的 JWT 缺失 userId/authVersion fail-closed；Redis key 缺失拒绝放行，Redis 故障返回 503；当前 key 仍是 user-global `onevue:auth:user:auth-version:<userId>`。

### 仍存在的真实缺口

- `AdminServiceImpl.assignRolePermissions` 当前实现仍为：查询受影响用户 → `roleService.assignPermissions` → 对用户逐个 `sessionRevoker.revokeAll`。没有看到该入口调用 `authVersionOutboxProducer.recordUserChanges(..., "ROLE_PERMISSION", ...)`，而 Producer 白名单已经包含 `ROLE_PERMISSION`。
- 因此角色权限码变更目前仍依赖 BFF session revoke；不能据此宣称普通 Bearer JWT 立即失效。并且当前入口未见显式 `@Transactional`，权限关系更新与逐用户 revoke 的失败窗口仍需收敛。
- 建议修复应在同一主 PostgreSQL 事务内完成角色权限关系变更 + 所有受影响用户 auth_version bump + Outbox 插入；Redis 投影由 Outbox worker 异步、幂等推进。BFF session revoke 可作为补充，不能替代 JWT 版本失效。
- Producer 虽然支持 tenantId 作为事件审计字段，但 DB auth_version 和 Redis key 仍是 user-global。跨租户版本隔离/全局撤销策略仍需产品语义决策，不得把 tenantId 字段误认为 tenant-scoped authVersion。

### PR #1609 实时状态

- PR #1609 head：`672963e4cbbdc5aa4d2cf0ea058644b344249d04`，OPEN / Draft。
- Run #9753：`48491248464`。
- Alert adapter security smoke Job `148962405451`：SUCCESS。
- Unit tests Job `148962405776`：本次复核时 IN_PROGRESS，尚无结论。
- PostgreSQL integration Job `148962405842`：QUEUED。
- 新增 OAuth BFF 路由测试未独立确认完成前仍 NOT_VERIFIED；不继承 main Run #9750 的 PASS。

### 本轮执行边界

本轮读取远程 main 源码、Outbox Producer、Issue/PR 和 Actions Job 元数据；没有修改产品代码，没有本地 Maven/Playwright/Redis/PostgreSQL 执行。历史文档旧版中“assignRoles/saveUserDataPermissions 尚无 outbox”的表述已被本节纠正：它们已在当前 main 有实现；下一步集中解决角色权限码变更路径。

## 三、2026-12-10：角色权限 Outbox 入口复核纠错（以 main 源码为准）

此前“AdminServiceImpl.assignRolePermissions 没有写入 ROLE_PERMISSION Outbox”的结论不完整，现已基于 RoleServiceImpl 与真实 PostgreSQL 集成测试纠正，避免重复修复：

- AdminServiceImpl.assignRolePermissions 调用 roleService.assignPermissions(...)；不能只在 AdminService 方法体内搜索 Producer 调用就判定缺失。
- RoleServiceImpl.assignPermissions（blob 359b87de56f66cf471202054466d5901ddcdc04f）具有 @Transactional(transactionManager = "transactionManager")。当角色权限码集合确实发生变化时，在删除/插入角色权限关系后调用 recordRoleAuthorizationMemberChanges(role, tenantId, "ROLE_PERMISSION")；清空权限集合的变更路径也调用同一事件生产方法。无变化时不产生 Outbox。
- recordRoleAuthorizationMemberChanges 对租户角色查询该租户内角色成员，对 GLOBAL 角色查询全部成员，再调用 AuthVersionOutboxProducer.recordUserChanges(..., "ROLE_PERMISSION", "role:" + roleId)。因此角色权限关系、受影响用户 DB auth_version bump 与 Outbox 插入位于 RoleService 响应式事务中。
- 专项真实 PostgreSQL 测试 RoleServiceAuthVersionOutboxPostgresIT（blob 17f9431320f2394eb615f28cc8eeda3837603815）覆盖：权限关系变更、用户 auth_version 递增、PENDING Outbox 事件同事务提交；以及 Outbox 插入失败时，角色权限关系与 auth_version 一起回滚，且不留下事件。
- PR #1609 的 Run #9753 / 48491248464 PostgreSQL Job 148962405842 中，步骤“RBAC 角色授权与认证版本 Outbox 同事务 PostgreSQL 集成测试”已报告 SUCCESS。该步骤级结果仅说明该专项测试通过；整个 PostgreSQL Job 当时仍 IN_PROGRESS，不能将整组 Run 提前标为 PASS。

### 修正后的剩余风险（不是重复修复项）

- AdminServiceImpl.assignRolePermissions 在 RoleService 事务完成后仍串行执行 BFF sessionRevoker.revokeAll。JWT 的持久化版本失效已有 Outbox 路径；但 BFF Session revoke 仍是事务外补充动作，必须明确失败时的重试/补偿语义，不能把 JWT Outbox 等同于 BFF Session 已撤销。
- RoleServiceImpl.findUserIds(roleId, tenantId, platformAdmin) 按当前 tenant 查询；而 GLOBAL 角色的 Outbox helper 使用全局成员查询。需确认 BFF session revoke 是否有意只撤销当前租户上下文，还是应覆盖 GLOBAL 角色全部成员的会话。
- auth_version / Redis key 仍为 user-global。即使租户角色变更只选取本租户角色成员，具有同一 userId 的其他租户会话也可能因版本递增而被一并撤销。跨租户语义仍待明确。
- 本轮没有修改产品代码；以上是基于 main 精确源码与 PR #1609 CI 步骤的静态/远端证据纠错。
## 四、2026-12-10：PR #1609 / Run #9753 最终验收结果

- PR #1609 head：`672963e4cbbdc5aa4d2cf0ea058644b344249d04`，仍为 OPEN / Draft，未合并。
- Run #9753：`48491248464`，最终状态 `completed / success`，head SHA 与 PR head 一致。
- Alert adapter security smoke Job `148962405451`：SUCCESS。
- Unit tests Job `148962405776`：SUCCESS。
- PostgreSQL integration Job `148962405842`：SUCCESS。
- PostgreSQL Job 的 RBAC 用户授权、角色授权与认证版本 Outbox 同事务、RBAC 机构授权、Outbox 状态机、R2DBC 并发仓储、Outbox Worker + Redis 故障恢复、Gateway 签名 JWT + Redis、AI Dev 生命周期与授权、AI 配置 Provider 双 PostgreSQL 迁移、AI Redis shared-state、文件对象 staging/cleanup、AI Dev Worker Stage Outbox dispatcher 等步骤均 SUCCESS。
- Job 共列出 51 个步骤；`Verify exact source SHA for manual acceptance` 与 `Collect dependency startup diagnostics` 为条件步骤 SKIPPED，不属于测试失败。最终 Job 结论为 SUCCESS。
- 本 PR 的 diff 只修改 Gateway `AuthVersionFilter` 公开路径白名单和 `AuthVersionFilterSignedJwtRedisIT` 测试：移除 `/auth/oauth2/authorize`、`/auth/oauth2/consent` 公开豁免，并新增旧版本签名 JWT 在下游执行前被拒绝的断言，同时保留 Cookie-only BFF Session 场景。
- 新增测试运行于 Gateway Filter + Nimbus signed JWT + run-scoped Redis 集成测试，不应夸大为完整 Gateway SecurityWebFilterChain / OAuth route-forwarding 端到端验收；完整链路仍需单独覆盖。

### 对历史记录的状态纠正

本文第二节记录的 Run #9753 中 Unit `IN_PROGRESS`、PostgreSQL `QUEUED`，以及第三节记录的 PostgreSQL Job `IN_PROGRESS`，均为当时中间态；以本节最终状态为准，三个 Job 均已 SUCCESS。
## 五、2026-12-10：Gateway 完整 SecurityWebFilterChain 覆盖边界

- exact-head `AuthVersionFilter` 是 `@Component @Order(0)` 全局 WebFilter；Gateway `SecurityConfig` 对 `/auth/**` 使用 `permitAll`，同时对 `/auth/mfa/admin/**` 单独要求管理员角色。
- PR #1609 新增用例直接调用 `AuthVersionFilter.filter(...)`，使用 `ReactiveSecurityContextHolder.withAuthentication(...)` 注入已认证 JWT。该测试包含真实 Nimbus 签名 JWT 与 run-scoped Redis，但没有启动完整 `SecurityWebFilterChain`、Resource Server Bearer Token 提取或 Gateway route-forwarding。
- 因此已证明 Filter 在给定旧 JWT 认证上下文时拦截 `/auth/oauth2/authorize` 与 `/auth/oauth2/consent`，不能夸大为完整网关中的 Bearer JWT 提取、SecurityContext 建立、Filter 排序和 OAuth Controller 响应均已通过。
- 后续完整链路集成覆盖建议：旧 Bearer JWT 请求两个 BFF OAuth 路径在 Controller 前拒绝；无 Bearer JWT 的有效 BFF Cookie 路径保持可用；`/auth/mfa/admin/**` 同时验证角色和 authVersion；普通公开登录入口保持可用。
- 该覆盖缺口不影响 Run #9753 当前三个 Job 的 SUCCESS，也不要求重复执行已经通过的 Filter + Redis 集成测试。已在 PR #1609 评论记录（评论 ID `7578445760`）。
## 六、2026-12-10：PR #1609 测试总量与 PR #1608 工件配额专项验收

### PR #1609 / Run #9753 最终统计

- exact head `672963e4cbbdc5aa4d2cf0ea058644b344249d04`，Run `48491248464` completed / success。
- PostgreSQL Job `148962405842` 日志 XML 汇总：`TOTAL: tests=577 failures=0 errors=0 skipped=1`；其中 AI Dev 专项 `AI_DEV_TOTAL: tests=123 failures=0 errors=0 skipped=1`。
- PostgreSQL、Unit、Alert adapter 三个 Job 均 SUCCESS。该统计来自 Job 日志中的测试 XML 汇总，不是按测试类数量估算。

### PR #1608 / Run `48489777741` 分级保留策略验收

- PR #1608 head `f31fd23011c8d47870169ec5faf674dc7a6ed79d`，Run `48489777741` completed / success；PostgreSQL Job `148957542605`、Alert Job `148957542765`、Unit Job `148957542800` 均 SUCCESS。
- `.github/workflows/backend-ci.yml` 的三个 artifact 上传步骤均 `if: always()`、`continue-on-error: true`，成功 Job 保留 2 天，失败/取消 Job 保留 7 天。exact-head workflow 通过证明配置可执行；并未等待 2/7 天做实际过期实验。
- 对三个 Job 的日志逐一核对，三个 `upload-artifact` 仍都报 `Artifact storage quota has been hit`。由于 `continue-on-error`，测试 Job 仍为 SUCCESS；但该 Run 的诊断附件未能成功上传。
- 因此 PR #1608 已通过 CI 的是未来工件分级保留策略，不是当前配额即时恢复。应等待旧工件到期及 GitHub 6–12 小时配额重算，再用后续正常 Run 验证至少一个 artifact 真正上传成功。
- 不删除历史工件，不把附件上传失败归为产品测试失败，也不把本次工件描述为可下载。
- 已在 PR #1608 评论记录（`7578514083`），并在 PR #1609 评论记录测试统计与附件边界（`7578518235`）。
## 七、2026-12-10：Outbox Worker 运行开关与 BFF Session 端点配置耦合

基线：Backend main `1e88afce2bf2a07de9635efe1ac30df1092af968`。

### Outbox Worker 部署前置条件

- `AuthVersionOutboxWorker` 与 `AuthVersionOutboxSchedulingConfiguration` 均要求 `onevue.auth.version.outbox.worker.enabled=true` 才会创建 Worker / 启用 `@EnableScheduling`；源码默认关闭。
- 检查 `onevue-auth` 的 `application.yml`、`application-dev.yml`、`application-local.yml` 和 `doc/nacos/onevue-auth-dev.yaml`，未找到该开关的显式值。部署外部 Nacos/环境变量可能覆盖，真实运行态仍为 NOT_VERIFIED。
- 因此 Outbox producer + Worker 集成测试 PASS 不等于部署中 Worker 正在消费。部署验收必须检查实际配置、活跃 Worker、PENDING/RETRY/DEAD 队列、最老事件年龄和最后成功投影时间。
- Worker 具备 Redis 投影失败退避重试，达到 maxAttempts 后进入 DEAD；DEAD 不是撤权成功，必须告警并提供人工/自动重放流程。

### BFF Session revoke 的条件配置耦合

- `application.yml` 的 `onevue.auth.bff.enabled` 默认 `${ONEVUE_AUTH_BFF_ENABLED:false}`。
- `InternalSessionController` 仅在 BFF enabled=true 时注册；关闭时 `/internal/session/user/{userId}` 不存在。
- `AuthSessionRevoker` 无条件注册并调用该端点；`AdminServiceImpl.assignRolePermissions` 无条件调用 `revokeAll`。
- 因此 BFF 关闭部署下，角色权限 DB + JWT Outbox 事务可能先提交，随后 BFF DELETE 端点返回非 2xx，调用方得到 `ADMIN-SESSION-REVOKE-FAILED`。这属于部署配置组合风险；未读取实际部署配置，不能宣称生产已复现。
- 应明确 BFF disabled 时是否跳过 BFF revoke（依赖 JWT authVersion 立即失效），BFF enabled 时如何对外部 HTTP 失败持久化补偿，并确保 GLOBAL 角色会话范围符合全局授权影响范围。

### 保留的正向实现

- `AuthVersionOutboxProducer` 使用主 PostgreSQL transactionManager，在事务内递增 DB 权威 auth_version 并插入 PENDING 事件。
- `AuthVersionProjectionStore` 通过 Redis Lua 单调推进，避免旧登录请求覆盖更高撤权版本。
- Gateway 对受管理 JWT 缺少 userId/authVersion、Redis key 缺失时 fail-closed；Redis 故障返回 503。

本节只读源码与仓库配置文档；未修改产品代码、未读取真实 Nacos/生产环境变量、未执行本地测试。Backend Issue #1559 评论 `7578640561`。
## 八、2026-12-10：PR #1608 状态变更复核

- 本轮末尾再次读取 GitHub PR 元数据，PR #1608 已变为 CLOSED / NOT MERGED，关闭时间 `2026-12-10T07:27:11Z`；head `f31fd23011c8d47870169ec5faf674dc7a6ed79d`。
- PR #1608 的 exact-head Run `48489777741` 仍是 completed / success，三个 Job 均 SUCCESS；但三个 artifact 上传失败且 Run artifacts API 返回 0 个 artifact。
- 因 PR 已关闭，不重开、不向关闭分支推送，也不另建替代 PR 绕过关闭决定。分级保留策略尚未进入 main 的结论需保持；若后续需要恢复该改动，应等待明确授权或由用户指定新工作项。
- 当前 Backend 唯一仍 OPEN 的 PR 为 #1609（Draft / NOT MERGED，head `672963e4cbbdc5aa4d2cf0ea058644b344249d04`）。
## 九、2026-12-10：PR #1608 关闭状态与 main 实际代码的交叉核验纠正

上一节基于 PR REST 元数据记录为 CLOSED / NOT MERGED，并据此写下“分级保留策略尚未进入 main”。随后对 main 历史、tree、workflow 文件做交叉核验，发现该结论不准确，现更正：

- PR #1608 的 REST PR 元数据仍返回 `state=closed`、`merged=false`，关闭时间 `2026-12-10T07:27:11Z`；但 main 历史实际包含提交 `6e3f07fdb439ca1b599a2c73a0c9fc1b7a52e36b`，提交标题 `ci: tiered diagnostic artifact retention (#1608)`，且 `.github/workflows/backend-ci.yml` 已实际包含成功 Job 2 天、失败/取消 Job 7 天的分级保留表达式。
- main 提交父节点包括 `1e88afce2bf2a07de9635efe1ac30df1092af968` 与 `21cad1bf5883045c28e8ac469f68bf8f87b18c58`；历史还包含 merge commit `d67c6582cf6721a151e6be5300875fe20686212a`（将 `f31fd23011c8d47870169ec5faf674dc7a6ed79d` 合入 `1e88afce...`）。因此以 main 实际内容和后续 main CI 为准；PR REST merged 字段与 Git 历史不一致，暂不臆断原因。
- 新 main exact SHA `6e3f07f...` 已触发 push Run #9754 / `48495762836`。复核时 Unit Job `148977522265` SUCCESS，PostgreSQL Job `148977522738` IN_PROGRESS，Alert Job `148977522831` QUEUED；Run API 状态仍 QUEUED，artifacts API 暂时返回 0 个。不得提前判断整组 CI 或 artifact 上传结果。
- 需等待 Run #9754 完成后再检查三个 Job 最终结论、上传步骤日志和实际 artifacts 列表；只有实际 artifacts 数量大于 0 才能证明配额/上传恢复。

### PR #1609 的新基线要求

- PR #1609 head `672963e4cbbdc5aa4d2cf0ea058644b344249d04` 与 main `6e3f07fdb439ca1b599a2c73a0c9fc1b7a52e36b` 比较为 `ahead_by=2 / behind_by=4`，`diverged`，merge base 仍是 `1e88afce...`；只涉及 `AuthVersionFilter` 和 signed-JWT Redis IT 两个文件。
- 旧 Run #9753 对旧 exact head 仍是有效历史 PASS，但不能替代更新后 head 的验收。按验收规则先更新分支，再执行受影响 Gateway 测试及完整 CI；不重复无关共享测试。
- 已在 PR #1609 评论 `7578756321` 记录基线差异；在 Issue #1559 评论 `7578757333` 记录 Worker/Nacos 配置和 main 状态核验。

本节纠正上一节关于“PR #1608 代码未进入 main”的判断。
## 十、2026-12-10：Gateway OAuth BFF 白名单修复 PR #1609 已合并

- PR #1609 于 `2026-12-10T07:34:14Z` 合并，merge commit `ade31ffac7ba3d456d221947b749dd81a2d28734`；Backend main 随后为 `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`。
- 合并内容仅改 `AuthVersionFilter.java` 和 `AuthVersionFilterSignedJwtRedisIT.java`：从公开白名单移除 `/auth/oauth2/authorize`、`/auth/oauth2/consent`；新增旧 signed JWT 在两个 BFF OAuth 路由被拒绝且不进入 downstream 的断言。
- PR head `672963e4cbbdc5aa4d2cf0ea058644b344249d04` 的 Run #9753 / `48491248464` 三个 Job SUCCESS，是合并前 exact-head 的历史 PASS；不能替代 merge main 的验收。
- 合并后 main exact SHA `c2a1a22...` 触发 Run `48496768330`，复核时状态 pending，Jobs API 尚无 Job；未通过，未失败，属于待验收。
- 旧 main Run #9754 / `48495762836` head `6e3f07f...` 仍显示 queued，但 Jobs API 同时显示 Unit `148977522265` SUCCESS、PostgreSQL `148977522738` IN_PROGRESS、Alert `148977522831` QUEUED；Run 尚未完成，不能给整体结论。两个 Run artifacts API 当时均为 0 个，因仍在执行不能据此断言上传最终失败。
- 新增 Filter 测试仍直接调用 `AuthVersionFilter.filter`，通过 `ReactiveSecurityContextHolder` 提供认证上下文；完整 `SecurityWebFilterChain`、Resource Server Bearer token 提取、Gateway route forwarding 与 OAuth Controller 联合路径仍未验证。不得夸大为完整 Gateway E2E。
- 已在 Backend Issue #1559 评论 `7578799551` 记录合并状态和后续验收边界。

### 后续

1. 等待 Run `48496768330` 完成，按 exact SHA 检查三 Job、测试总量和实际 artifacts。
2. 追踪旧 Run #9754，避免将旧基线的队列状态与新 main Run 混淆。
3. 对完整 Gateway SecurityWebFilterChain 增强覆盖，优先复用现有 Testcontainers/Redis 集成基础设施。
4. Outbox Worker 运行配置与 BFF Session revoke 条件耦合仍待真实 Nacos/部署态证据；本轮没有读取真实运行配置。

本节记录 GitHub PR merge 与 CI 队列状态；未声称本地执行测试。
## 十一、2026-12-10：跨仓库复核 onevue-ops，纠正 Outbox Worker 配置判断

上一轮仅在 Backend 仓库内搜索 enabled 配置，得出“仓库未配置 Worker enabled”的判断不完整。本轮读取 `jake1012wj/onevue-ops` main `b899cf845478ff2c47280825d5509ed0087c43ff` 后，补齐部署仓库证据：

- `deploy/docker-compose.yml` 的 auth 服务显式配置 `ONEVUE_AUTH_VERSION_OUTBOX_WORKER_ENABLED: "true"`、`ONEVUE_AUTH_BFF_ENABLED: "true"`；gateway 服务显式配置 `ONEVUE_AUTH_BFF_ENABLED: "true"`。
- `deploy/docker-compose.prod.yml` 的 auth 服务也显式配置 `ONEVUE_AUTH_VERSION_OUTBOX_WORKER_ENABLED: "true"`。生产部署 Runbook 使用基础 compose + prod override；基础 compose 的 auth/gateway BFF 环境变量在 Compose 合并语义下应保留，但本轮没有在真实宿主机执行 `docker compose config` 验证最终展开配置。
- `deploy/PRODUCTION-PARAMETERS.md` §4 要求生产 auth 与 gateway 两侧 `ONEVUE_AUTH_BFF_ENABLED` 均为 true。
- 更正结论：当前可见的本地 Compose 与生产 override 模板均明确启用 Auth Version Outbox Worker；不能继续说部署仓库未设置 enabled。真实宿主机文件版本、`.env.prod`、Nacos 实际值、最终容器环境和活跃 Worker 仍 NOT_VERIFIED。仓库模板是配置意图，不是生产运行态证明。

### Outbox 监控与 DEAD 重放缺口

- `AuthVersionOutboxWorker` 处理 PENDING/RETRY、CLAIMED、DELIVERED/DEAD，回收过期租约并按错误退避；数据库迁移约束允许 DEAD → RETRY 状态迁移。
- `AuthVersionOutboxRepository` 提供 `markDead`、`markRetry` 等内部方法，但本次源码/仓库搜索未发现供运维使用的受控 DEAD 重放 API/命令；不能把 DB 状态迁移能力等同于已具备运维重放工具。
- `InternalMetricsController` 将 `PrometheusMeterRegistry` 暴露在受内部令牌保护的 `/internal/metrics`；但 `AuthMetrics` 当前仅定义登录、短信、SSO、Passwordless、第三方 MFA 指标，未发现 Outbox pending/retry/claimed/dead、最老事件年龄、最后成功投影、最后轮询时间等指标。
- `onevue-ops/deploy/monitoring/prometheus-auth-alerts.yml` 当前只有 SSO 重放、无条件登录、第三方 MFA 绕过、登录失败、移动端失败、短信发送失败规则，没有 Outbox backlog/DEAD 告警。
- 建议后续增加低开销聚合 gauges/计数器：各状态队列数、最老待处理事件年龄、最近成功投影时间、Worker 最近轮询时间/耗时/失败数；对 DEAD 和超过 SLA 的积压告警。若增加 DEAD 重放入口，必须受内部强认证保护，记录审计人/原因/事件范围，支持幂等和批量上限；不建议直接人工 UPDATE 状态。

已在 Backend Issue #1559 评论 `7578910011` 记录本轮跨仓库配置证据与监控缺口。

本节只读 Backend 与 Ops GitHub 源码/部署文件；未运行真实 Compose 合并、未访问宿主机/Nacos/容器、未修改产品代码、未执行本地测试。
## 十二、2026-12-10：Run #9754 旧 main exact-head 最终结果

Run `48495762836` 对应 exact SHA `6e3f07fdb439ca1b599a2c73a0c9fc1b7a52e36b`，最终 `completed / success`，三个 Job 均 SUCCESS：

- Unit tests Job `148977522265`：`TOTAL tests=2530 failures=0 errors=0 skipped=5`。
- PostgreSQL integration Job `148977522738`：`TOTAL tests=576 failures=0 errors=0 skipped=1`；其中 `AI_DEV_TOTAL tests=123 failures=0 errors=0 skipped=1`。
- PostgreSQL 中 Auth Outbox / Gateway 关键测试：`AuthVersionOutboxRepositoryPostgresIT` 7 tests、`AuthVersionOutboxWorkerRedisPostgresIT` 1 test、`RoleServiceAuthVersionOutboxPostgresIT` 2 tests、`AuthVersionOutboxPostgresIT` 1 test、`AuthVersionFilterSignedJwtRedisIT` 4 tests，均 failures=0/errors=0。
- Alert adapter security smoke Job `148977522831`：`18/18` 项通过。

### 附件仍失败

三个 Job 的 `actions/upload-artifact` 都明确报 `Artifact storage quota has been hit`，Run artifacts API 返回 0 个。CI 测试整体 PASS，但诊断附件未成功上传；分级保留策略未使配额立即恢复。不得把 artifact 上传失败描述为产品测试失败，也不能说附件可下载。

### 合并后 main Run 仍待验收

合并后 main exact SHA `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde` 的 Run `48496768330` 复核时仍 queued：Alert smoke Job `148982507539` SUCCESS，Unit Job `148982507965` QUEUED，PostgreSQL Job `148982508148` IN_PROGRESS。旧 Run #9754 不能替代合并后 main 验收。

已在 Backend Issue #1559 评论 `7578934785` 记录上述结果。

本节基于 GitHub Actions Job 原始日志与 artifacts API；没有执行本地测试。