# 认证版本 Outbox A4：登录 fail-closed、主库路由与 ACK 重试验收边界（2026-12-09）

## 本轮代码基线

- Backend 仓库：`jake1012wj/onevue-webflux`
- PR：[#1582](https://github.com/jake1012wj/onevue-webflux/pull/1582)
- 分支：`fix/auth-version-login-projection-rebased-20261209`
- 当前记录 HEAD：`1dac7dadea12e4cfa721107b2a76cd35f991d2ab`
- Base：`4a9921b755696e21271df192d033cfd169c3128a`
- PR 状态：OPEN / DRAFT；不合并、不部署。

## 已落地的源代码变化

1. `AuthServiceImpl.authenticate` 在密码校验之后拒绝 null、0 或负数 `authVersion`，不再将缺失值补成 1。
2. `authenticateExternal` 先读取用户，再通过 `UserService.findAuthVersion` 重新取得数据库权威版本并覆盖用户对象版本，防止从只读副本取得的旧用户对象版本被签入 JWT。
3. `UserServiceImpl.findByUsername` 和 `findAuthVersion` 显式使用 `DsContext.with("master")`；认证版本查询还拒绝非正数。
4. `AuthVersionStore.set` 对非法 userId/version fail-closed，再调用 Redis Lua 单调投影。
5. `AuthVersionOutboxWorker` 区分 Redis 投影失败、PostgreSQL ACK 失败和租约丢失。Redis 投影成功但 `markDelivered` 失败时按 `OUTBOX_ACK_FAILED` 安排重试。
6. 测试覆盖登录缺失版本、外部登录非法版本、外部登录读取最新版本、投影参数非法、Redis 成功后 ACK 失败重试。

## 测试断言加固经验

最初的主库测试使用 `context.getOrDefault("ds", "master")`。这类断言存在假阳性：即使服务没有显式设置数据源，也会因为默认值而通过。

已改为：
- 在调用链上游主动注入 `ds=slave`；
- 在 Repository 的 `Mono.deferContextual` 中断言 `context.hasKey("ds")`；
- 再断言 `context.get("ds") == "master"`。

这才验证了服务主动覆盖继承的副本上下文，而非只验证缺省行为。后续所有“必须走主库”的响应式数据源测试均应采用此模式。

## 当前精确验收证据

- 最新 HEAD：`1dac7dadea12e4cfa721107b2a76cd35f991d2ab`。
- 对该 SHA 查询 `pull_request` workflow runs：空数组。
- Commit Status：`pending`，`total_count=0`，没有已发布的状态检查。
- Run #9632（ID `48289491262`）属于旧 SHA `b42ba7a7d63056fbe75f1f10af907c1bcf950731`，已取消；不得把它计入当前 HEAD 验收。
- Maven Unit、PostgreSQL Integration、Flyway V291、Auth/Gateway E2E：当前精确 HEAD 均为 NOT_RUN。
- Backend workflow `.github/workflows/backend-ci.yml` 支持 `workflow_dispatch`，输入 `expected_sha` 必填。手动触发时必须核对 Runner checkout 的 SHA 与本记录 HEAD 完全相等。
- GitHub 工作流触发不应被推测为成功；如果当前提交没有关联 Run，保留 NOT_RUN，并使用显式 SHA 的手动验收流程。

## 尚未关闭的安全缺口

### MFA 管理员重置恢复

当前顺序为：校验管理员 step-up → 创建撤权状态记录（若 RevocationStatusStore 可用）→ DB 事务记录 auth_version + Outbox → 主库读回版本 → Redis 即时投影 → 删除目标 Session → 重置 MFA → 发布撤销状态。

仍存在跨系统恢复缺口：如果 Outbox 已提交且 Redis 即时投影成功，但删除 Session 或 MFA reset 随后失败，Outbox Worker 只负责认证版本投影，不能恢复 MFA 重置剩余步骤。若 Redis 即时投影失败，Outbox Worker 恢复投影后也不会自动继续 Session 删除/MFA reset。

需要设计独立持久化 MFA reset operation 状态机，至少包含：
- 稳定的 operation/idempotency key；
- 操作人、目标用户、原因和 step-up 证明关联（不得保存 TOTP 明文）；
- PENDING / AUTH_VERSION_RECORDED / SESSION_REVOKED / MFA_RESET / COMPLETED / FAILED_RETRYABLE / FAILED_TERMINAL 等可审计状态；
- 每一步幂等执行与租约 fencing；
- 恢复 Worker 能从已持久化状态继续执行，而不是重复递增 auth_version；
- 对管理员接口明确返回处理中/可恢复状态；
- 失败注入覆盖 DB commit、Redis projection、Session deletion、MFA reset、状态 ACK 和重复请求。

不要把 RevocationStatusStore 的 WebSocket 发布状态当作 MFA 操作状态机；两者语义不同。

### Outbox PostgreSQL ACK 窗口

已增加单元测试：Redis projection 成功、PostgreSQL `markDelivered` 抛错时安排 `OUTBOX_ACK_FAILED` 重试。仍需 PostgreSQL 集成测试验证：
- Redis 已推进、DB ACK 失败；
- 事件重新认领后 Lua CAS 不回退；
- 第二次 ACK 成功后状态为 DELIVERED；
- claim token 过期/替换后旧 Worker 不得 ACK；
- 多 Worker `FOR UPDATE SKIP LOCKED` 不重复获得同一有效租约。

## 其他并行验收状态（2026-12-09）

### Admin PR #420 合并后的 Run #2947

- Run ID：`48280197524`
- 基础检查：Changed admin page standard、Admin page standard unit tests、Typecheck and build 均 PASS。
- Authenticated AI Dev isolation E2E：仍在执行；Runner 初始化、checkout、Node、凭证检查、依赖安装、Chromium 安装、前端启动和登录预检已 PASS；导航/配置/MCP grant 测试 IN_PROGRESS，需求分析和竞态测试 PENDING。
- Authenticated AI Studio and video E2E：QUEUED。
- 不得把登录预检 PASS 当作整组 E2E PASS；测试必须使用独立 BrowserContext/storageState，不得刷新真实用户浏览器会话。

### Ops PR #131

- HEAD：`769f26ddb18d23f648be4b39a13596757dbac096`
- Run #1522 ID：`48285588596`，attempt 2，四个 Job 均 FAILURE。
- Job logs 返回 `BlobNotFound`，无可审查步骤输出；不能据此归因到 Compose 业务变更。
- 开发/生产 Compose 配置解析、多 Auth 实例租约/重投/死信运维验证仍 NOT_RUN；不部署。

## 下一批执行规则

1. 避免连续逐文件小提交造成每个中间 SHA 的 CI 被取消或排队；先完成一个相关修复批次，再形成可验收 HEAD。
2. 每次验收以 PR 最新 HEAD 精确 SHA 为准；旧 SHA Run 一律不继承。
3. 当前 Backend HEAD 应优先触发显式 expected_sha 验收，再按实际失败修复。
4. MFA reset operation state machine 是下一项独立安全设计，不要在缺少幂等/恢复设计时直接做半成品实现。
5. 所有验收报告写明 branch、40 位 SHA、run/attempt、Job、命令、退出码、测试数、失败摘要和日志位置；缺失证据标 NOT_RUN / NOT_VERIFIED。


## 后续复核补充（2026-12-09 11:30 UTC）

### PostgreSQL Outbox IT 的现有覆盖（纠正范围）

Backend PR #1582 已包含 `AuthVersionOutboxRepositoryPostgresIT`，不能笼统描述为“没有 PostgreSQL Outbox 集成测试”。该测试当前覆盖：
- 两个 Repository/Worker 实例并发 `claimBatch` 时获得不重叠事件（`FOR UPDATE SKIP LOCKED`）。
- RETRY 后旧 claim token 无法 ACK，新 worker 使用新 token 可 ACK。
- 租约过期达到最大尝试次数转 DEAD。
- 租约过期未达上限转 RETRY 并可重新认领。
- 错误 worker、过期租约不能续租或 ACK；有效租约续期保留 claim token。
- 外层事务回滚后，认领状态和 claim token 不泄漏。
- 数据库约束接受 MFA_RESET 事件类型。

仍然缺少的是**跨 Redis + PostgreSQL 的完整 Worker 集成窗口**：真实 Redis projection 成功后，模拟 PostgreSQL `markDelivered` ACK 暂时失败，Worker 进入 RETRY，下一轮重投时 Lua 单调投影保持幂等，最终数据库状态 DELIVERED。现有 `AuthVersionOutboxWorkerTest` 的 ACK 失败用例是单元测试，不应冒充跨组件集成测试。

### PR 基线已落后主干

- PR #1582 HEAD：`1dac7dadea12e4cfa721107b2a76cd35f991d2ab`。
- Backend main：`1fcbd1e12245245e3d11ad0e28d7f14159dfd127`。
- compare(main...PR)：diverged，PR ahead 34 / behind 17；merge base 仍为 `4a9921b755696e21271df192d033cfd169c3128a`；GitHub `mergeable=false`。
- 重叠关键文件包含 BffSessionService、AuthVersionStore、AuthServiceImpl、AuthVersionOutboxWorker、PostgreSQL IT、UserServiceImpl 和 V291 migration。
- 必须做真实三方 rebase/冲突审查；不能用 PR 文件整体覆盖 main，也不能只修改 PR base 字段。新 SHA 必须重新验收，旧 SHA 的 CI 结果不可继承。

### 最新 Admin E2E 状态复核

Run #2947（ID `48280197524`）基础三个 Job 持续 PASS；AI Dev isolation E2E 的导航/配置/MCP grant 步骤仍 IN_PROGRESS，后续需求分析与竞态测试尚未开始；AI Studio/Video E2E 仍 QUEUED。Run 本身长期处于 queued/in_progress 混合状态，不能把局部预检通过记为 E2E 完成。


## 2026-12-09 11:45 UTC 复核与修正

### 旧 Backend PR #1582 的最终核实

- PR #1582 当前为 CLOSED 且 `merged=false`，HEAD `1dac7dadea12e4cfa721107b2a76cd35f991d2ab`，不得描述为该 PR 已合并。
- Backend main 当前为 `a638cfef15b1f7a4c15e3b0131ef6c2705c3d526`。该 SHA 的提交标题包含 `#1582`，但父提交是 `1fcbd1e...` 与 `41b86fb...`；第二父提交实际标题为 `fix(auth): remove duplicate auth version lookup`，并非 PR #1582 HEAD。仅凭提交标题不能证明 PR 合并。
- Main 与旧 PR branch 的关键文件树 SHA 对比显示：
  - `BffSessionService.java` 不同。main 仍先删除会话、重置 MFA，再 bump auth_version/Outbox 与 Redis 投影；旧 PR branch 已调整为先撤权持久化/投影，再清理会话与重置 MFA。
  - `AuthVersionStore.java` 不同。main 仍将 null userId 转为 0、null version 转为 1；旧 PR branch 改为对 null/非正数 fail-closed。
  - `BffSessionServiceTest`、`AuthVersionStoreTest`、`UserServiceImplAuthVersionTest` 也存在测试差异。
- main 与旧 branch 的其余共享变更中，AuthServiceImpl、AuthVersionOutboxWorker、UserServiceImpl、V291 migration 等文件内容已相同。旧 branch 的两个额外提交只涉及 UserServiceImplAuthVersionTest 的上下文测试加固。

### 新 Backend 修复 PR #1583

- PR: https://github.com/jake1012wj/onevue-webflux/pull/1583
- 新分支基于 main `a638cfef15b1f7a4c15e3b0131ef6c2705c3d526` 创建，不再从旧分叉分支 rebase。
- HEAD `85639d7d6de9268929db2709a3c68a31e53bbca3`，单个原子提交，compare ahead 1 / behind 0；5 个文件。
- 修复：BFF MFA reset 先提交 DB auth_version + Outbox 并完成即时单调投影，再删除目标会话和 reset MFA；AuthVersionStore 拒绝 null/非正数；BFF 增加 Outbox 失败保留会话/MFA 的测试及成功顺序断言；AuthVersionStore 参数校验测试；UserServiceImpl username/authVersion master 路由测试注入 `ds=slave` 并严格断言实际 `ds=master`。
- 精确 HEAD 对应 backend-ci Run #9635，ID `48293884813`，当前 QUEUED，三个 Jobs（PostgreSQL integration、Unit tests、Alert adapter security smoke）均 QUEUED；Commit Status pending/0 checks。不能记录 PASS。
- Maven/JUnit/PostgreSQL/Flyway/Auth-Gateway E2E 当前 NOT_RUN。PR 保持 Draft。
- MFA reset 在 DB+Outbox/Redis 成功后若 session deletion 或 MFA reset 失败，仍缺独立持久化操作状态机/恢复 worker；跨 Redis + PostgreSQL ACK 失败重投的真实集成测试也仍缺。

### Ops #131 与 Admin #420

- Ops PR #131 已合并，merge commit `5d965a06942f48f61f618fde1c0ac455cbd380e5`；main 的 `deploy/docker-compose.yml` 与 `deploy/docker-compose.prod.yml` 均已包含 Auth 服务的 `ONEVUE_AUTH_VERSION_OUTBOX_WORKER_ENABLED: "true"`。合并提交无可查询 workflow run；Compose config 和多实例运行验收仍 NOT_RUN。
- Admin PR #420 已合并。Run #2947（ID `48280197524`）对应 main SHA `acd38e9ee7ffc7919cca549dc2d265f8c39784c2`：基础三个 Job PASS；AI Dev 导航/配置/MCP grant 步骤 #9 已 FAILURE；需求分析评审步骤 #10 IN_PROGRESS；proposal/request race #11 PENDING；AI Studio/video Job QUEUED。日志获取返回 BlobNotFound，当前无 artifacts，失败根因 NOT_VERIFIED；不得猜测或将部分步骤计为通过。

### 验收和提交规则

- 任何 GitHub commit title/PR number 不能代替 parent SHA、tree diff、PR merged=true 的核验。
- 对已经关闭且未合并的 PR，不能假定其 head 内容在 main；必须按文件树核验。
- 新 PR 从最新 main 创建，尽量单个原子提交；精确 SHA workflow 及各 job 完成前一律不宣称通过。


## PR #1583 首轮 Runner 失败与修复（2026-12-09 11:50 UTC）

- 首轮精确 SHA `85639d7d6de9268929db2709a3c68a31e53bbca3` 对应 Run #9635（ID `48293884813`）。PostgreSQL Job 在 `onevue-common-database` 的 Maven `testCompile` 阶段失败，具体为 `UserServiceImplAuthVersionTest.java` 两处 `assertThat(context.get("ds"))` 编译歧义：AssertJ 同时匹配 Predicate/IntPredicate overload。Flyway empty/upgrade IT 没有执行，不能归因于 Flyway 迁移。
- 日志还显示 `actions/upload-artifact` 因 GitHub Actions artifact storage quota hit 而失败，诊断报告没有上传；应将测试编译失败与 artifact quota 分开记录。
- 已将两个 Context.get 断言显式 cast 为 String，修复提交 `3a73574e4af5a41f3aeca812d6b2d1c4af115784`。
- 新 HEAD 对应 Run #9636（ID `48295207530`），event=pull_request，SHA 精确匹配；当前 PENDING，Jobs 尚未分配，Commit Status pending/0 checks。未验收完成。


## Admin Run #2947 最终 E2E 诊断（2026-12-09 11:54 UTC）

Run #2947 / ID `48280197524` 对应 Admin main SHA `acd38e9ee7ffc7919cca549dc2d265f8c39784c2`，最终 conclusion=FAILURE。三个基础 Job（changed page standard、unit tests、typecheck/build）均 SUCCESS；两个认证 E2E Job 均 FAILURE。

### AI Dev isolation Job（job ID `148233075548`）

- navigation/configuration/MCP grant step：17 failed、7 passed、2 skipped（26 tests）。
- MCP Tool grant 3 个用例均在等待 `getByRole('button', {name:'授权管理'})` 超时；页面可进入工具清单，但测试没有观察到授权管理按钮。需核实工具清单接口 mock/异步加载/权限注入与实际组件渲染，不应简单延长 timeout。
- task pause/cancel contract 5 个用例均未找到 `Planning transition race task` fixture。
- TEST_DESIGN selector mapping 在等待项目选择项时超时。
- AI Dev API flow 在等待响应时超时。
- workbench menu 失败包括 trusted workspace binding 不可见、无权限直达路由未出现 403、Git metadata fixture 未显示、分页测试 table row=0、proposal/snapshot/audit 操作按钮不可见。
- requirement analysis review step：唯一用例超时 365001ms；日志显示 `dispatched=[]`、`requestFailed=[]`，浏览器没有观察到预期 `POST /requirements/analyze`。这不是模型响应慢的直接证据，应先查点击/按钮状态/API dispatch 路径。
- proposal/request race step：15 个用例全部未通过，初始 task fixtures（如 `Proposal detail race fixture`、`Old project planning task`）均未出现在页面。
- 失败诊断 artifact 上传因 GitHub Actions artifact storage quota hit 而失败；当前 run artifacts 为空。不能依赖 trace 下载。

### AI Studio/Video Job（job ID `148233075491`）

- Preflight login success。
- `ai-chat-per-conversation-model-picker.spec.ts` 唯一用例失败：在选择 `Local Ollama · qwen3.5:latest` 时等待选项 120s 超时；说明动态 Provider 模型选项没有出现在 UI，需检查 mock route 是否命中、provider/model catalog 请求与加载状态。
- 独立视频 segment retry E2E PASS（1 test，3.2s）。
- 其他 Studio/Video E2E 由于 workflow 条件为 false 而 SKIPPED，不计 PASS。
- 该 Job 的诊断 artifact 也因 storage quota hit 未上传。

### E2E 安全边界

- 当前 E2E 通过 Playwright 独立 Job/BrowserContext 使用专用 E2E credentials；不能把这些登录行为当作对真实用户浏览器会话的刷新/登出。
- 不能通过盲目增加 timeout 掩盖 fixture 未渲染、按钮不存在、请求未 dispatch 等确定性失败。下一轮应按共同 fixture/permission/API route root cause 分组修复，再运行精确 SHA E2E。


## 2026-12-09 11:55 UTC — 新替代 PR、Admin E2E 与 Ops 合并状态复核

### Backend：旧 PR #1582 已关闭，转入替代 PR #1583

- PR #1582 当前 CLOSED、merged=false，HEAD `1dac7dadea12e4cfa721107b2a76cd35f991d2ab`；不再沿旧分支继续。
- main 当前 SHA `a638cfef15b1f7a4c15e3b0131ef6c2705c3d526`，该 main commit 标题含 #1582，但它并非旧 PR HEAD 的合并；必须按实际父提交和文件内容判断，不能把标题当成安全修复已落地。
- 替代 PR #1583：`https://github.com/jake1012wj/onevue-webflux/pull/1583`，base `a638cfef15b1f7a4c15e3b0131ef6c2705c3d526`，当前 HEAD `3a73574e4af5a41f3aeca812d6b2d1c4af115784`，OPEN/DRAFT、mergeable=true。
- 当前 HEAD 对应 backend-ci Run #9636（ID `48295207530`，pull_request，精确 SHA 匹配）为 PENDING，3 个 Job 尚未分配。
- 旧 SHA `85639d7d6de9268929db2709a3c68a31e53bbca3` 的 Run #9635 在 testCompile 阶段因两处 AssertJ overload ambiguity 失败；已改为显式 String cast。该失败只属于旧 SHA，不继承到 #9636，也不代表 #9636 PASS。
- 本轮已同步 PR #1583 body 与评论，明确当前 HEAD、Run #9636 PENDING 和旧 SHA 失败边界。

### Admin：Run #2947 已完成但整体 FAILURE

- 精确 main SHA：`acd38e9ee7ffc7919cca549dc2d265f8c39784c2`。
- Run #2947（ID `48280197524`，push/main）最终 FAILURE。
- Changed admin page standard、Admin page standard unit tests、Typecheck and build：PASS。
- AI Dev isolation E2E：FAILURE。日志显示 MCP grant 用例多次等待“授权管理”按钮超时；任务计划/暂停/取消契约用例的固定测试任务未出现在页面；需求分析用例等待“initial requirement analysis”请求 365 秒，日志明确 `dispatched=[]`、`requestFailed=[]`；proposal/request race 套件 15 failed、1 skipped（同一 Job 早期步骤另有 7 passed）。不能把所有失败简单归类为单一 locator 问题，必须检查各测试 fixture 请求是否真正命中、权限是否被注入、页面是否完成初始数据加载，以及模型请求是否实际派发。
- AI Studio/video E2E：AI Chat per-conversation model picker 用例 120 秒超时，定位器等待 `Local Ollama · qwen3.5:latest` 未出现；同 Job 独立 video failed-segment retry 用例 PASS，后续多项用例因前序失败而 SKIPPED。
- 两个 E2E Job 的 Playwright artifact 上传均受到 GitHub Actions artifact storage quota 限制；AI Dev job 无法上传 30 个文件。不得以 artifact 缺失推断测试没有执行；失败日志本身仍可读取。
- AI Chat 当前代码分别异步加载旧模型 inventory 与动态 Provider catalog，测试在打开 Select 后立即查找动态 option，存在等待 catalog 加载完成的时序风险；应增加明确的 Provider/Model catalog 就绪断言后再交互。
- MCP grant 的按钮由权限码 `ai:config:mcp:grant:read` 或 `ai:dev:mcp:grant:read` 决定；测试需要确认 BFF `/auth/session/me` 的 mock 确实注入权限，而非只确认登录成功。任务列表 fixture 应确认项目/会话/任务三个请求均命中且响应已渲染。当前仍是根因定位项，不要在没有 trace 的情况下臆断为 API glob/query 问题。
- E2E artifact 额度问题需要 workflow 增加低体积、脱敏的 Job Summary 诊断输出；不能仅靠延长 artifact retention 或重复上传解决账户存储配额。

### Ops：PR #131 已被合并，但验收仍失败/未完成

- PR #131 当前 CLOSED、merged=true，merge commit `5d965a06942f48f61f618fde1c0ac455cbd380e5`；main 当前 SHA `b2d02b6b4fb8e863dc38bf25f30eb55c3b8ea3f6`。
- 对应 PR Run #1522（ID `48285588596`）attempt 2 的 4 个 Job 仍全部 FAILURE；steps 空、日志 BlobNotFound，根因无法判定。Run #1521 是 main push，不可替代 PR 验收。
- 因 PR 已合并，后续不再以 PR Draft 作为状态；但开发/生产 Compose config、多 Auth Worker 运行行为和实际部署均仍 NOT_RUN/NOT_VERIFIED。合并不等于本地验收或部署成功。
- 未执行部署，未宣称 Outbox Worker 已在运行环境启用。

### 下一批

1. 刷新 Backend #1583 Run #9636，取得 Job 后检查精确 checkout SHA；不将旧 #9635 结果继承。
2. 修复 Admin AI Chat E2E 的动态模型目录加载等待；核实 MCP grant 测试 BFF 权限注入；逐条验证 AI Dev 项目/会话/任务 fixture；追踪 requirement analysis 请求为何没有 dispatch。
3. 统一 E2E 的路由/响应 fixture 辅助工具，但先用 Playwright 请求 URL 证据确认 matcher 根因，不做盲目全局替换。
4. 为 E2E workflow 增加脱敏 Job Summary 诊断，避免 artifact quota 导致失败现场不可复核。
5. 对已合并 Ops #131 执行本地开发/生产 Compose config 和 Worker 部署核验；没有 Runner/主机证据则保持 NOT_RUN。


### PR #1583 旧 SHA Run #9635 补充结果（2026-12-09 12:05 UTC）

- PostgreSQL Job `148268090494` 和 Unit tests Job `148268090881` 均因同一处 `assertThat(context.get("ds"))` overload ambiguity 编译失败；两者都在 testCompile 阶段停止，业务单元/集成测试均未执行。
- Alert adapter security smoke Job `148268091035` 仍 QUEUED，旧 Run #9635 尚未结束。
- 新 HEAD `3a73574e4af5a41f3aeca812d6b2d1c4af115784` 的 Run #9636（ID `48295207530`）仍 PENDING 且未分配 Jobs；不得将旧 SHA 失败算到新 SHA，也不得将新 SHA 尚未运行标成 PASS。


## 2026-12-09 12:06 UTC — Admin AI Chat E2E 修复批次

- 根据 Run #2947（main SHA `acd38e9ee7ffc7919cca549dc2d265f8c39784c2`）日志，AI Chat 模型选择器用例在等待 `Local Ollama · qwen3.5:latest` 时 120 秒超时。
- AiAssistantPage 将旧版 model inventory 与动态 Provider catalog 分别异步加载；原 E2E 在确认 picker 可见后立即打开并点击动态模型，未显式等待 Provider catalog 完成。该测试存在目录加载竞态的可能。
- 已创建 Admin PR #421：`https://github.com/jake1012wj/onevue-admin/pull/421`，HEAD `14f8ef05cdc21f1ee7cce81bb6ddb0f3d19007d7`，base `acd38e9ee7ffc7919cca549dc2d265f8c39784c2`，仅改 `e2e/ai-chat-per-conversation-model-picker.spec.ts`：等待模型目录 mock 响应并断言目标选项可见后再 click。
- PR #421 对应 frontend-ci Run #2948（ID `48298210909`，pull_request，精确 SHA 匹配）当前 QUEUED；未执行 Playwright，不得标记 PASS。保持 Draft。
- 此修复只针对模型目录加载时序，不证明后端 Provider endpoint 已真实联调，也不修复 AI Dev E2E 的其他失败。


### Ops #131 合并后的静态 Compose 复核（2026-12-09 12:10 UTC）

- main `b2d02b6b4fb8e863dc38bf25f30eb55c3b8ea3f6`；merge commit `5d965a06942f48f61f618fde1c0ac455cbd380e5`。
- 已静态读取开发 `deploy/docker-compose.yml` 与生产 `deploy/docker-compose.prod.yml`：两个文件都只在 `auth` service 设置 `ONEVUE_AUTH_VERSION_OUTBOX_WORKER_ENABLED=true`；system/gateway 未发现重复设置。
- 仅为静态文件核对，未执行 `docker compose config`、未验证多 Auth 实例运行、未部署；上述均 NOT_RUN/NOT_VERIFIED。
- PR #131 对应 Run #1522 attempt 2 四个 Job 仍 FAILURE，steps/logs BlobNotFound；合并不等于 CI PASS。


## 2026-12-09 12:18 UTC — 新 Backend/Admin 修复批次

### Backend PR #1583 状态纠正与新 PR #1584

- PR #1583 已 CLOSED、merged=false；不能作为活动 PR 或验收通过项。
- 当前 Backend main `a638cfef15b1f7a4c15e3b0131ef6c2705c3d526` 的 `BffSessionService.adminResetMfa` 仍先删除 session、执行 MFA reset，之后才 bump DB auth_version + 写 Outbox + Redis projection。UserServiceImpl.bumpAuthVersion 实际调用 AuthVersionOutboxProducer.recordUserChanges，说明版本事件有持久化，但原流程顺序仍让 destructive action 先于版本撤销。
- 新 PR #1584：`https://github.com/jake1012wj/onevue-webflux/pull/1584`，HEAD `a78aa21b71217a7acbb3d11dd7ccae30b436cf65`，base `a638cfef15b1f7a4c15e3b0131ef6c2705c3d526`，mergeable=true，Draft。
- 变更：先 DB auth_version + Outbox、再读主库版本并 Redis 单调投影，之后才删除会话和重置 MFA；新增投影失败时保留会话且不执行 MFA reset 的测试；Worker 对 projection empty Mono 增加 fail-closed 防护并新增 empty-result 不 ACK 的单元测试。
- backend-ci Run #9637（ID `48299646661`，pull_request，HEAD 精确匹配）三个 Job 均 QUEUED；新 SHA 尚未取得测试结果。
- 未解决：投影成功后进程崩溃、会话删除或 MFA reset 失败时，缺少持久化 MFA reset operation state machine 和自动恢复 Worker。PR body已明确不声称此项已完成。

### Admin：PR #421 失败与新 PR #422

- PR #421 已 CLOSED、merged=false。其 wait-only 改动被本地 E2E 证伪：从动态 Provider 模型切回 legacy model 后，聊天请求没有发送 `clearProviderSelection=true`。因此仅等待 Provider catalog 不足以修复功能。
- 主线 Run #2947 已失败：基础门禁 TypeScript/build、Admin page standard、单元测试 PASS；AI Dev 和 AI Studio/Video E2E FAILURE。Run #2948 在 PR #421 被关闭后仍在执行，其 AI Dev isolation E2E 步骤持续 IN_PROGRESS，日志 BlobNotFound；不能视为通过。
- 新 PR #422：`https://github.com/jake1012wj/onevue-admin/pull/422`，HEAD `35fbc4c0da694894dec9cd42d8c56d05f5129d08`，base `acd38e9ee7ffc7919cca549dc2d265f8c39784c2`，mergeable=true，Draft。
- 变更：在 AiAssistantPage 用同步 ref 记录当前会话的 Provider 清理意图，避免 Select onChange 与紧接着的 Enter/send 之间 React state 尚未提交时，send() 读取旧 active session 并漏发 clearProviderSelection；切换会话恢复该标记，新建会话重置。
- frontend-ci Run #2949（ID `48300239132`，pull_request，精确 SHA 匹配）当前 QUEUED；新 SHA 的 TypeScript/build/Playwright 尚未 PASS。

### Ops 状态

- Ops PR #131 已合并（merge commit `5d965a06942f48f61f618fde1c0ac455cbd380e5`）；正确 PR Run #1522 attempt 2 四个 Job FAILURE 且日志 BlobNotFound。Compose 解析、Worker 运行、多 Auth 实例、生产部署仍 NOT_RUN/NOT_VERIFIED。


## 2026-12-09 12:20 UTC — 两条新 PR 精确 SHA 与 Ops 配置源核验

- Backend PR #1584 HEAD `a78aa21b71217a7acbb3d11dd7ccae30b436cf65`，Run #9637（ID `48299646661`）QUEUED，三个 Job 尚未开始。
- Admin PR #422 在首个 HEAD `35fbc4c0da694894dec9cd42d8c56d05f5129d08` 基础上又增加同会话旧模型查询失效保护，最新 HEAD `e138d122c33a07f4ae6fe557f1c1429c5a152358`。旧 Run #2949（ID `48300239132`）因 HEAD 更新 CANCELLED；最新 Run #2950（ID `48300884127`）QUEUED。旧 SHA 的结果不可继承。
- Ops main 文件源核验：开发 Compose deploy/docker-compose.yml 的 auth service 在第 120 行设置 `ONEVUE_AUTH_VERSION_OUTBOX_WORKER_ENABLED: "true"`；生产覆盖 deploy/docker-compose.prod.yml 的 auth service 在第 44 行设置同一开关。当前只证明仓库配置文件已包含该设置；未执行 docker compose config、未验证容器环境变量、Worker 活性或部署，均 NOT_RUN。


## 2026-12-09 12:24 UTC — Backend PR #1584 阶段性验收更新

- 精确 HEAD `a78aa21b71217a7acbb3d11dd7ccae30b436cf65` / Run #9637（ID `48299646661`）。
- PostgreSQL integration tests Job `148288204307` IN_PROGRESS。已 PASS：Flyway empty/upgrade、Ollama model lifecycle、Auth persistence/MFA concurrency、tenant role isolation、PostgreSQL routing、RBAC user/department/menu data policy、Auth Version Outbox state machine、Outbox R2DBC repository concurrency、权限仓储行锁、Auth Redis session multi-instance/limiter、AI Studio workflow/resource/convergence、AI Dev snapshot/acceptance/MCP/task/patch 等多组 PostgreSQL IT。
- 最新轮询当前步骤为 File object staging and cleanup IT；随后仍有 Worker Stage Outbox dispatcher PostgreSQL IT、诊断和报告步骤。
- Unit tests Job `148288204710` 与 Alert adapter security smoke Job `148288205679` 仍 QUEUED。Run 顶层状态字段显示 queued，但 PostgreSQL Job 明确 in_progress；应以 Job/Step 级状态报告。
- 当前不能宣称整个 PR PASS。

## 2026-12-09 12:26 UTC — Backend PostgreSQL Job 最终通过

- PR #1584 HEAD `a78aa21b71217a7acbb3d11dd7ccae30b436cf65` 对应 Run #9637（ID `48299646661`）。
- PostgreSQL integration tests Job `148288204307` 已 COMPLETED / SUCCESS，48 steps 完成。包括 Auth Version Outbox 状态机、Outbox R2DBC 并发仓储、AI Dev Worker Stage Outbox dispatcher PostgreSQL IT 等。
- Unit tests Job `148288204710` 与 Alert adapter security smoke Job `148288205679` 仍 QUEUED；Run 顶层仍未完成。只能记 PostgreSQL Job PASS，不可记完整 PR PASS。


## 2026-12-09 12:34 UTC — Merge 后 Backend 与 Admin E2E 追踪

### Backend PR #1584 已合并，但验收尚未闭环

- PR #1584 实际已于 12:25:10Z 合并，merge commit `a78aa21b71217a7acbb3d11dd7ccae30b436cf65`；Backend main 当前为 `06048f39069010dc6837cae4c49b82ba0662b4d4`（merge commit `fix(auth): revoke auth version before destructive MFA reset (#1584)`）。
- PR Run #9637 的 PostgreSQL integration Job PASS；Unit tests 与 Alert adapter security smoke 仍 QUEUED。该 PR merge 不能被表述为完整 CI PASS。
- 合并后的 main push Run #9638（ID `48301381578`，精确 SHA `06048f...`）pending，尚未产生 Jobs。前一个 main Run #9634（SHA `a638cf...`）PostgreSQL 与 Alert smoke PASS，Unit tests IN_PROGRESS；这不是合并后 SHA 的验收。
- 合并 commit 的 GitHub commit status `pending` 且 `total_count=0`，无可引用的 status check。

### Admin AI Chat E2E 的真实失败原因与下一轮

- Admin Run #2947 的基础 Job（页面标准、单元测试、TypeScript/build）均 PASS；AI Studio/Video E2E 失败在 AI Chat picker：等待动态模型选项 `Local Ollama · qwen3.5:latest` 超时 120s。Video segment retry 独立测试 PASS。
- Admin PR #422 生产代码修复 clearProviderSelection 同步意图和迟到模型请求失效；最新 HEAD `880e3e01afc65c664a32d8b24f32baa6612b094e`，base `acd38e9ee7ffc7919cca549dc2d265f8c39784c2`，Draft/mergeable。
- 同批 E2E 测试已加强：在页面导航前监听 Provider model catalog 成功响应；等待目录加载后再断言动态 Qwen 选项可见并点击；第二个会话也显式等待动态 Llama 选项。该变更不放宽超时或跳过测试。
- 新 HEAD 对应 frontend-ci Run #2951（ID `48302674918`，pull_request，SHA 精确匹配）当前 QUEUED；旧 Run #2949、#2950 对应更早 HEAD，结果不可继承。

### AI Dev E2E 失败类别（Run #2947）

- 导航/配置/MCP grant 组出现 `授权管理` 菜单按钮 120s 未出现；另有任务标题未出现、项目下拉选项缺失、等待创建/绑定 API response 超时、403 断言未出现、分页表格期望 10 行但实际 0 行。
- 需求分析流程在 initial requirement analysis 阶段 365s 未观察到请求（dispatched=[]、requestFailed=[]），应先查 AI Dev 容器到 Provider HTTP 路径、模型服务及后端任务派发，不应简单提高 timeout。
- proposal/request race 多个用例均未显示 `Proposal detail race fixture`，更像测试路由/数据加载前置条件失败，不能把 15 个下游断言失败当作 15 个独立生产缺陷。需要先核对导航菜单、API route interception URL、页面初始化网络请求和 fixture 是否被命中，再重跑受影响场景。
- AI Dev E2E Job 最终 15 failed；Artifact upload 另因 GitHub Actions artifact storage quota hit 而失败。Artifacts缺失是独立的存储配额问题，不是测试失败的直接根因。


## 2026-12-09 12:40 UTC — Backend merge 后源码复核与 Runner 队列状态

- Backend main 当前 SHA `06048f39069010dc6837cae4c49b82ba0662b4d4`，已确认 PR #1584 的两个关键改动确实进入 main：`BffSessionService.adminResetMfa` 在 `sessionStore.deleteAllByUserId` 和 `requireMfaService().reset` 前先执行 DB auth_version + Outbox + Redis projection；`AuthVersionOutboxWorker` 对 `projectionStore.advance` 的 empty Mono 使用 `switchIfEmpty(error)`，不允许空完成后误 ACK。
- PR #1584 对应 Run #9637：PostgreSQL IT PASS，但 Unit tests、Alert smoke 仍 QUEUED。
- 合并后 main Run #9638（ID `48301381578`，HEAD `06048f...`）当前三个 Jobs 全部 QUEUED；当前没有任何合并后 SHA 的测试 PASS。
- 旧 main Run #9634（HEAD `a638cf...`，合并前基线）最终 PostgreSQL IT、Alert security smoke、Unit tests 三个 Job 全部 SUCCESS。这只证明合并前基线通过，不替代合并后 SHA 验收。
- Admin PR #422 最新 HEAD `880e3e01afc65c664a32d8b24f32baa6612b094e` 仍 OPEN/DRAFT/mergeable；Run #2951（ID `48302674918`）三个基础 Jobs 全部 QUEUED。未有新 SHA PASS。
- Run #2947 AI Studio/Video E2E 失败的详细根因：动态 Provider model catalog 没有等待成功响应，测试直接查找选项并超时 120s；Video segment retry 单测本身 PASS。
- Run #2947 AI Dev 15 个 proposal race 用例多数在页面初始化后找不到被拦截的 fixture task，另有授权管理菜单不可见、任务/项目选择器/工作区绑定响应未出现、分页表格 0 rows、需求分析 365s 未观察到 model request。应优先核对测试路由是否被页面实际请求命中、登录角色菜单、数据初始化、AI Dev容器到模型Provider HTTP路径；不可单纯提高 timeout。
- AI Dev job artifact 上传另因 GitHub Actions storage quota hit 失败；此为独立证据保存问题。需要清理/控制旧 artifact 或调整 retention，不能将其与产品测试失败混为一类。
