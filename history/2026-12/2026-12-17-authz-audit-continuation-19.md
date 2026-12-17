# OneVue 权限治理与并行验收推进记录（第70轮）

日期：2026-12-17
主题：PR #2012 PostgreSQL RBAC 全链路阶段性通过，AI Dev 专项继续执行

## 1. 后端 PR #2012 精确 HEAD 验收

仓库：`jake1012wj/onevue-webflux`
PR：[#2012](https://github.com/jake1012wj/onevue-webflux/pull/2012)
分支：`fix/ai-dev-agent-profile-provider-snapshot-20261217`
HEAD：`e1f3b2de4f77f3cb21cd1c16676e13ace445a77d`
Workflow：`50007702957`
PostgreSQL Job：`154149195704`

本轮重新轮询结果：
- Alert adapter security smoke Job `154149195040`：SUCCESS。
- Unit tests Job `154149195531`：SUCCESS；Run unit tests、OneVue model Agent tests、WAL retention regression 步骤均 SUCCESS。
- PostgreSQL integration Job `154149195704`：IN_PROGRESS，尚未结束。

## 2. PostgreSQL 集成套件新增完成项

以下步骤本轮均已完成且 SUCCESS：
- RBAC AdminService 授权写入与 Outbox 原子性 PostgreSQL 集成测试（step 24）。
- RBAC 历史权限挂载服务事务 PostgreSQL 集成测试（step 25）。
- RBAC 菜单树双连接事务锁 PostgreSQL 并发集成测试（step 26）。
- RBAC 机构授权 PostgreSQL 集成测试（step 27）。
- 用户状态 R2DBC PostgreSQL 映射往返集成测试（step 28）。
- RBAC 菜单与数据适配器 PostgreSQL 集成测试（step 29）。
- Scoped 授权策略 Schema 与 R2DBC 绑定仓储 PostgreSQL 集成测试（step 30）。
- 授权版本 Outbox PostgreSQL 状态机集成测试（step 31）。
- 授权版本 Outbox R2DBC 仓储 PostgreSQL 并发集成测试（step 32）。
- 授权版本 Outbox Worker PostgreSQL + Redis 故障恢复集成测试（step 33）。
- 权限仓储行锁 PostgreSQL 并发集成测试（step 34）。
- Auth Redis session multi-instance、Gateway 签名 JWT/Redis 认证版本过滤器、Auth Redis limiter、Mobile Refresh Token rotation Redis IT（steps 35-38）。
- AI Studio workflow persistence、ComfyUI runtime summary、AI Studio model resource estimate review、AI Studio convergence/probe fencing（steps 39-42）。

此前已 SUCCESS 的 Flyway empty/upgrade、Ollama model lifecycle、Auth persistence/MFA、Tenant role isolation、PostgreSQL routing、RBAC 用户授权、RBAC 角色授权与认证版本 Outbox 同事务测试保持 SUCCESS。

## 3. 当前正在执行与待执行

- 当前 step 43：AI Dev snapshot lease and parent admission PostgreSQL IT，IN_PROGRESS。
- 后续待执行：AI Dev acceptance receipt（44）、MCP/Plugin/Vector registry（45）、task/workspace lifecycle（46）、patch approval/grant lifecycle（47）、AI Configuration Provider dual-PostgreSQL migration（48）、AI Redis shared-state（49）、file staging/cleanup（50）、AI Dev Worker Stage Outbox dispatcher（52）等。
- 因 step 43 仍在执行，不能把整个 PostgreSQL Job 或 PR #2012 标记为 PASS。
- 尝试读取 PostgreSQL Job 原始日志时 GitHub 返回 BlobNotFound / HTTP 404；本轮以 Job step 状态为证，不伪造测试数量、报告路径或日志细节。

## 4. 前端队列独立跟踪

仓库：`jake1012wj/onevue-admin`
- PR #560 workflow `50005713584`：Changed admin page standard `154142608982`、Typecheck/build `154142609377`、Admin page standard unit tests `154142609427` 均 QUEUED。
- main push workflow `50005595027`：Typecheck/build `154142205499`、Changed admin page standard `154142206142`、Admin page standard unit tests `154142206144` 均 QUEUED。
- 未重复触发工作流；队列状态不是通过，也没有足够证据认定 Runner 离线。
- PR #560 的 fixture 顺序修复仍未进入 main；主线原有 sampler 先于 fixture preparation 的问题尚未解除。

## 5. 权限审计边界与下一步

- 本轮 PostgreSQL 的 RBAC 历史权限挂载服务事务测试已 SUCCESS，但它不是生产租户 MENU/BUTTON 挂载清单。
- 可信真实租户 snapshot 尚未取得；页面操作 → MENU/BUTTON、MENU/BUTTON → 页面操作/API 的生产双向核验继续 NOT_VERIFIED。
- 严禁根据 route、权限码前缀或名称相似度推断 menuId；本轮没有生产权限写入。
- 下一步继续轮询 step 43 及后续 AI Dev PostgreSQL suites；若失败，读取失败 Job 日志/报告后按准确 SHA 修复。
- 前端两个 workflow 保持独立观察，不重复 dispatch。
- PR #2012、PR #560 不在本轮合并；不把排队、执行中或日志不可读写为 PASS。

状态口径：明确 SUCCESS 的 Job/step 单独记录；整个 PostgreSQL Job 当前 IN_PROGRESS；前端 Jobs 为 QUEUED；真实租户权限审计为 NOT_VERIFIED。

## 第70轮补充：AI Dev PostgreSQL 验收继续推进

再次读取 Job `154149195704` 后，步骤状态已向前推进：
- step 43「AI Dev snapshot lease and parent admission PostgreSQL IT」：SUCCESS。
- step 44「AI Dev acceptance receipt PostgreSQL IT」：SUCCESS。
- step 45「AI Dev MCP, Plugin and Vector registry PostgreSQL IT」：SUCCESS。
- step 46「AI Dev task and workspace lifecycle PostgreSQL IT」：SUCCESS。
- step 47「AI Dev patch approval and grant lifecycle PostgreSQL IT」：IN_PROGRESS。
- step 48-52 仍待执行，包括 Provider 双 PostgreSQL migration、AI Redis shared-state、file staging/cleanup、AI Dev Worker Stage Outbox dispatcher。
- PostgreSQL Job 整体仍 IN_PROGRESS；不得标记 PR 全部验收通过。
- 前端 PR #560 三个 Jobs 仍 QUEUED；未重复触发。


## 第71轮：后端精确 HEAD 全套验收完成

日期：2026-12-17

### 1. 后端 PR #2012 最终结果

- 仓库：`jake1012wj/onevue-webflux`
- PR：[#2012](https://github.com/jake1012wj/onevue-webflux/pull/2012)
- 精确 HEAD：`e1f3b2de4f77f3cb21cd1c16676e13ace445a77d`
- Workflow：`50007702957`（backend-ci，pull_request）
- Alert adapter security smoke Job `154149195040`：SUCCESS。
- Unit tests Job `154149195531`：SUCCESS。
- PostgreSQL integration Job `154149195704`：SUCCESS。
- 同一 SHA 的 push event workflow 查询为空；本次 PASS 证据来自 pull_request workflow，不将其冒充 push 验收。

### 2. PostgreSQL 集成套件完整结果

Job `154149195704` 的 steps 1-57 均已结束；所有执行步骤 SUCCESS，步骤 5、9 为配置性 SKIPPED（不是测试失败）。覆盖包括：
- Flyway 空库/升级、Ollama 生命周期、Auth 持久化/MFA、租户角色隔离、PostgreSQL 路由。
- RBAC 用户/角色/机构授权、AdminService 授权与 Outbox 原子性、历史权限挂载事务、菜单树双连接锁、菜单/数据适配器、Scoped 策略。
- Outbox 状态机、R2DBC 并发仓储、PostgreSQL + Redis Worker 故障恢复、权限仓储行锁。
- Redis 多实例会话、Gateway JWT/认证版本过滤器、限流、移动端 Refresh Token rotation。
- AI Studio workflow、ComfyUI runtime、模型资源估算、convergence/probe fencing。
- AI Dev snapshot lease/parent admission、acceptance receipt、MCP/Plugin/Vector registry、task/workspace lifecycle、patch approval/grant lifecycle、Provider 双 PostgreSQL migration、Redis shared-state、file staging/cleanup、Worker Stage Outbox dispatcher。
- AI Dev PostgreSQL XML gate regression 与 suite XML 校验。
- step 52「AI Dev Worker Stage Outbox dispatcher PostgreSQL IT (last DB suite)」：SUCCESS；step 55-56 XML gate：SUCCESS；step 57 diagnostics preservation：SUCCESS。

### 3. 前端队列状态（重新轮询）

- PR #560 workflow `50005713584`：三个 Job `154142608982`、`154142609377`、`154142609427` 仍 QUEUED。
- main push workflow `50005595027`：三个 Job `154142205499`、`154142206142`、`154142206144` 仍 QUEUED。
- 不重复触发；不能把 QUEUED 解释为通过。

### 4. 未关闭事项与验收边界

- PR #2012 的三个 workflow Jobs 全部 SUCCESS，但这不等于 PR 已合并，也不证明历史 AI Dev HTTP 500 的最终线上根因已经确认。
- PR #560 的 E2E fixture 顺序修复仍未进入 main；相关前端验收未完成。
- 真实租户 MENU/BUTTON snapshot、页面操作 → MENU/BUTTON 以及 MENU/BUTTON → 页面操作/API 双向审计仍 NOT_VERIFIED。
- 不推断 menuId，不执行生产权限写入。
- 本轮没有提供测试数量或原始日志路径，因为当前取证为 Job/step 结论；不编造统计。

### 5. 下一步

- 继续对前端 PR #560 和 main push workflow 独立轮询，不重复触发。
- 继续核实真实租户菜单目录快照的授权调用与数据完整性，完成双向映射证据后再报告审计结论。
- 对 PR #2012 做 PR 状态/Review 核验；不因 CI 成功自动合并。


## 第72轮：复核精确 SHA 验收与前端队列

日期：2026-12-17

### 后端 PR #2012

- PR 状态：OPEN、DRAFT、未合并；HEAD `e1f3b2de4f77f3cb21cd1c16676e13ace445a77d`。
- Workflow `50007702957` 再次读取：Alert adapter security smoke Job `154149195040` SUCCESS；Unit tests Job `154149195531` SUCCESS；PostgreSQL integration Job `154149195704` SUCCESS。
- PostgreSQL Job steps 1-57 全部结束；所有执行步骤 SUCCESS，step 5 和 9 为 SKIPPED。RBAC、Redis/Auth、AI Studio、AI Dev 及 Provider dual-PostgreSQL、Redis shared-state、Worker Stage Outbox suites 均在该 Job 内成功。
- 不将 PR CI 成功等同于合并；不将此结果等同于历史需求分析 HTTP 500 根因已确认。

### 前端 PR #560 与主线 push

- PR #560 仍 OPEN、DRAFT、未合并；HEAD `c158227dc723d3d6a612cd6b40553bf8d1354f3f`。
- PR workflow `50005713584`：Changed admin page standard `154142608982`、Typecheck and build `154142609377`、Admin page standard unit tests `154142609427` 均 QUEUED。
- main push workflow `50005595027`：Typecheck and build `154142205499`、Changed admin page standard `154142206142`、Admin page standard unit tests `154142206144` 均 QUEUED。
- 本轮没有重复 dispatch。PR #560 的 fixture preparation 顺序修复仍未进入 main。

### 真实租户权限审计

- 本轮没有取得真实租户 MENU/BUTTON snapshot；生产菜单/按钮挂载和页面操作双向映射继续 NOT_VERIFIED。
- 尝试按猜测路径读取后端 Controller 源文件返回 404；该路径不作为证据，也不据此推断接口不存在。
- 前端 API 文件 `src/api/admin.ts` 可读取，但本轮未取得可引用的后端 Controller 路径/真实租户响应，因此不宣称端到端授权调用已完成。
- 不推断 menuId，不写生产权限数据。

### 下一步

- 前端队列维持独立轮询；Runner 未开始执行前不重复触发。
- 从后端仓库实际目录索引定位 menu catalog snapshot Controller，再核实调用方、权限拦截器、tenant context 和响应数据。
- 真实租户快照取得后，逐项完成页面操作 → MENU/BUTTON 与 MENU/BUTTON → 页面/API 双向核验；所有歧义项维持 REVIEW。
- PR #2012 保持 Draft，待复核 Review 与后续真实任务回归，不自动合并。
