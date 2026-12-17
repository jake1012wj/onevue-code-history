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


## 第73轮：定位并核实租户 MENU/BUTTON 快照真实后端链路

日期：2026-12-17

### 1. 快照 Controller 路径纠正

通过 GitHub 仓库目录索引确认后端真实文件位置：
`onevue-system/src/main/java/com/onevue/system/controller/audit/MenuAuditController.java`
此前猜测的 `controller/audit/MenuCatalogAuditController.java` 不存在；此前 404 是路径猜测错误，不代表接口缺失。

真实接口：
- `GET /system/audit/menu-catalog/snapshot`
- `@PreAuthorize("hasAuthority('system:audit:menu')")`
- `MenuAuditController.menuCatalogSnapshot()` 委托 `MenuAuditService.menuCatalogSnapshot()`。
- Controller Swagger 描述明确调用方为权限治理扫描器；不接受客户端 tenantId。

### 2. 后端快照服务核验

文件：`onevue-system/src/main/java/com/onevue/system/service/audit/MenuAuditService.java`
- `menuCatalogSnapshot()` 通过 `TenantContext.requireTenantId()` 获取可信租户。
- 调用 `onevueMenuService.findAllForTenant(tenantId)`。
- 按菜单 ID 稳定排序，投影 id、parentId、name、path、component、type、permission、status、scopeType、tenantId、hidden。
- 快照包含租户与 GLOBAL 作用域的未删除节点；DTO 返回 tenantId、revision、tenantSource、nodes。
- revision 为确定性 SHA-256。
- 不包含角色授权关系或数据权限策略正文。
- 当前证据证明服务端实现链路存在；本轮未执行真实租户 HTTP 请求，因此生产数据结果仍 NOT_VERIFIED。

### 3. 菜单树与数据权限摘要聚合链路

文件：`onevue-system/src/main/java/com/onevue/system/controller/MenuController.java`
- 管理端 `GET /system/menu/list`、`/findAllList`、分页树及按父节点查询会通过 `attachPolicySummaries()` 附加数据策略摘要。
- 摘要通过当前可信 tenantId 与 menuIds 批量查询，按最多 100 个 ID 分批，不是 N+1。
- 当前用户导航 `/findListByUserId` 不附加租户级策略摘要，源码明确说明没有 Subject/Role 策略授权投影，避免把租户策略摘要误当作用户授权。
- 数据策略摘要独立只读 Controller `GET /system/menu/data-policy/summaries` 仍存在；MenuPage 的聚合展示路径与独立策略编辑/摘要 API 的用途需要区分，不能仅凭后端存在独立 API 就断言前端重复请求。

### 4. BUTTON 挂载维护链路

文件：`onevue-system/src/main/java/com/onevue/system/controller/MenuPermissionMountController.java`
- `POST /system/menu/permissions/attach`
- 需要角色 ADMIN/TENANT_OWNER/TENANT_ADMIN、`system:menu:edit` 与 `system:permission:list`。
- 请求显式携带 permissionId 与目标 menuId；服务层负责锁定历史权限、校验 MENU 与作用域、创建 BUTTON 子节点。
- 幂等、冲突及原权限/角色授权关系保留语义已写入 Controller 描述。
- 不推断 menuId，不执行挂载写操作。

### 5. 前端验收复查

- PR #560 workflow `50005713584` 三个 Jobs `154142608982`、`154142609377`、`154142609427` 仍 QUEUED。
- main push workflow `50005595027` 三个 Jobs `154142205499`、`154142206142`、`154142206144` 仍 QUEUED。
- 未重复 dispatch。
- PR #560 仍 OPEN、DRAFT、未合并；HEAD `c158227dc723d3d6a612cd6b40553bf8d1354f3f`。
- PR #2012 仍 OPEN、DRAFT、未合并；HEAD `e1f3b2de4f77f3cb21cd1c16676e13ace445a77d`；三个后端 Jobs 仍 SUCCESS。

### 6. 未关闭事项

- 尚未以具备 `system:audit:menu` 的真实租户凭证调用 snapshot endpoint；未取得真实 tenantId/revision/node 数据。
- 页面操作 → MENU/BUTTON 与 MENU/BUTTON → 页面操作/API 的生产双向对账仍 NOT_VERIFIED。
- 快照不包含 role grants / data policies；角色权限关系需要独立审计证据，不能从节点目录推断。
- 后续先通过授权调用获取只读快照，再将 revision 与扫描结果绑定；每个写操作需保留显式 menuId、permissionId、API 源码证据；歧义项 REVIEW。


## 第74轮：菜单策略摘要与历史权限挂载服务端约束复核

日期：2026-12-17

### 1. 菜单树策略摘要的真实调用链

文件：`onevue-system/src/main/java/com/onevue/system/controller/MenuController.java`
- 管理端 `GET /system/menu/list` 直接执行 `getAllList()` → `attachPolicySummaries(tenantId, menus)`。
- 管理端 `GET /system/menu/findAllList`、`/findAllList/page`、`/findListByParentId` 执行 `apply()` → `attachPolicySummaries()`。
- 摘要按菜单 ID 收集后每批最多 100 个调用 `menuDataPolicyService.summaries(tenantId, batch)`，汇总后附加到 MenuVO，避免逐节点 N+1。
- `findListByUserId` 和分页用户导航明确不附加租户级策略摘要，因为当前未建立 Subject/Role 策略授权投影；这条边界是正确的，不能将配置摘要当成当前用户授权。
- 前端已合并 PR #557 使用聚合接口获取菜单树与摘要；独立策略编辑流程保留，不应被误删。

### 2. 历史权限挂载服务端约束复核

文件：
- `onevue-system/src/main/java/com/onevue/system/controller/MenuPermissionMountController.java`
- `onevue-system/src/main/java/com/onevue/system/admin/service/MenuPermissionMountService.java`
- `onevue-system/src/main/java/com/onevue/system/admin/dto/MenuPermissionMountRequest.java`

源码确认：
- 请求必须显式传入 permissionId 与 menuId；缺失/非正数/租户上下文缺失拒绝。
- 使用菜单树事务锁后锁定权限行；菜单树写入遵循统一锁顺序。
- 历史权限必须未删除、启用、code/name 有效，且权限作用域必须与可信租户或平台管理员身份匹配。
- 目标节点必须是启用、未删除的 MENU(type=2)，作用域必须与历史权限完全一致；GLOBAL 只能由平台管理员维护。
- 按同一作用域 + permission code 查找既有挂载；同一 BUTTON、同一 parentMenuId 幂等返回；挂载到其他父节点、重复映射或同权限非 BUTTON 映射拒绝。
- 创建节点使用 type=3、parentId=目标 MENU id、permission=原权限 code，复用 OnevueMenuService.save。
- Controller 还要求角色 ADMIN/TENANT_OWNER/TENANT_ADMIN、`system:menu:edit` 与 `system:permission:list`，并记录操作审计。
- 本轮仅源码核查，没有执行 POST 写入，也没有改动任何生产权限数据。

### 3. 本轮 CI 与 PR 状态复查

- 前端 PR #560：OPEN、DRAFT、未合并；HEAD `c158227dc723d3d6a612cd6b40553bf8d1354f3f`。Workflow `50005713584` 的 Jobs `154142608982`、`154142609377`、`154142609427` 仍 QUEUED。
- 前端 main push Workflow `50005595027` 的 Jobs `154142205499`、`154142206142`、`154142206144` 仍 QUEUED。
- 后端 PR #2012：OPEN、DRAFT、未合并；HEAD `e1f3b2de4f77f3cb21cd1c16676e13ace445a77d`。上轮核实的 3 个 Jobs SUCCESS；本轮未取得新的 workflow run 证据，不重复宣称本轮重验。
- 未重复触发任何 Workflow。

### 4. 当前结论与下一步

- 管理端菜单树数据策略摘要是后端聚合返回；用户导航不误附加租户级摘要。
- BUTTON 挂载服务端具备显式目标、租户作用域、父级类型、锁顺序、幂等和审计约束。
- 仍缺真实租户快照响应、生产菜单节点与页面操作双向审计、真实历史权限候选列表的核验。
- 继续维持所有无法以明确 menuId / permissionId / endpoint 证据闭环的项目为 REVIEW；不进行自动挂载。


## 第75轮：AI Studio fixture 顺序修复变更范围复核与 CI 状态刷新

日期：2026-12-17

### 1. PR #560 最新元数据

- PR：`https://github.com/jake1012wj/onevue-admin/pull/560`
- 状态：OPEN、DRAFT、未合并；mergeable=true。
- Base：`main`，Base SHA `7c036e7d33b1c4b30e39c07d3552c7ddab34259e`。
- Head：`fix/ai-studio-e2e-fixture-order-20261217`，SHA `c158227dc723d3d6d612cd6b40553bf8d1354f3f`。
- 仅修改 `.github/workflows/frontend-ci.yml` 一个文件，11 additions / 11 deletions。
- Diff 明确把 `Prepare AI Studio image editor upload fixtures` 从 quick T2I/I2I sampler 之后移动到之前；生成 `/tmp/e2e_ref.png`、`/tmp/e2e_inpaint.png`、`/tmp/e2e_inpaint_mask.png` 的脚本保持原样；sampler 的 env、命令、项目、worker 数和 reporter 不变；image editor round-trip 仍在 fixture preparation 之后。
- 本轮确认这是最小化顺序修复，没有改测试断言、模型配置或认证配置。
- 本轮没有运行本地 E2E，也没有新增代码变更；修复是否消除失败必须等待 PR HEAD 的真实 workflow 运行。

### 2. CI 最新状态

- PR #560 workflow `50005713584`：
  - Job `154142608982` Changed admin page standard：QUEUED。
  - Job `154142609377` Typecheck and build：QUEUED。
  - Job `154142609427` Admin page standard unit tests：QUEUED。
- main push workflow `50005595027`：
  - Job `154142205499` Typecheck and build：QUEUED。
  - Job `154142206142` Changed admin page standard：QUEUED。
  - Job `154142206144` Admin page standard unit tests：QUEUED。
- 未重复 dispatch，所有 Job 均非 PASS，也没有失败日志可供分析。
- PR #2012 仍 OPEN/DRAFT/未合并；本轮未取得新的后端 workflow run 证据，不将上轮 3 Job SUCCESS 作为本轮重新验收。

### 3. 权限模块治理边界

- 第74轮源码复核继续有效：管理端菜单树服务端批量附加策略摘要；BUTTON 挂载服务端要求显式 permissionId/menuId、MENU type=2、BUTTON type=3、作用域一致和幂等保护。
- 本轮未取得真实租户 snapshot，不执行任何生产权限挂载。
- 全站页面操作 ↔ MENU/BUTTON 生产双向映射仍 NOT_VERIFIED；未证实绑定继续 REVIEW。

### 4. 本轮结论

PR #560 的差异范围符合已知 ENOENT 根因，顺序修复本身没有引入测试参数变更；但所有相关 CI 仍排队，故修复验收仍 QUEUED。下一步需等 workflow 真正启动后检查该 SHA 的所有 Job/step 和 E2E 日志，尤其确认 fixture prepare step 成功且早于两个依赖用例。


## 第76轮：后端 PR #2012 合并后主线验收追踪

日期：2026-12-17

### 1. 后端 PR 合并事实

- PR：`https://github.com/jake1012wj/onevue-webflux/pull/2012`
- 最新状态：CLOSED、MERGED；合并时间 `2026-12-17T08:33:08Z`。
- 合并提交：`1fac80114c94034d29b085ba4c91eb175dbf7a80`。
- 合并提交信息：`修复 AI Dev Agent Profile 路由丢失 Provider 快照 (#2012)`。
- 本轮直接检查合并提交 diff，确认改动落在 `onevue-ai-dev` 模块：
  - `TaskAgentProfileBinding` 恢复 Provider ID/version，旧快照仅在路由一致且阶段快照身份完整时兼容；不一致或元数据不完整返回 409。
  - `TaskRuntimeConfigSnapshotService` 校验 Provider ID/version 成对及数值范围。
  - 创建任务的快照 SQL 调用迁移函数 `ai_provider_runtime_id` / `ai_provider_runtime_version` 固化身份和版本。
  - 增加 profile route 覆盖、旧快照回退和不完整 Provider 元数据测试。
- 注意：PR diff 证明代码已合并；它并不证明历史需求分析 HTTP 500 已由此修复，仍需真实失败 taskId、响应和服务端 trace/log 关联验证。

### 2. 后端验收分层

- PR HEAD workflow `50007702957`：3 Jobs SUCCESS：
  - Alert adapter security smoke `154149195040`
  - Unit tests `154149195531`
  - PostgreSQL integration tests `154149195704`
- 合并提交 push workflow `50011202005` 已出现：
  - Unit tests `154161016121`：IN_PROGRESS；当前 `Run unit tests` step IN_PROGRESS。
  - PostgreSQL integration tests `154161016650`：QUEUED。
  - Alert adapter security smoke `154161016720`：QUEUED。
- 因此 PR HEAD 测试通过可单独记录，但合并后主线验收仍 IN_PROGRESS/QUEUED；不把 PR workflow 成功替代 merge commit 的验收。
- 本轮未 dispatch 新 workflow。

### 3. 前端验收状态

- PR #560 仍 OPEN / DRAFT / 未合并，HEAD `c158227dc723d3d6d612cd6b40553bf8d1354f3f`。
- PR workflow `50005713584` 三 Jobs 仍 QUEUED：`154142608982`、`154142609377`、`154142609427`。
- main push workflow `50005595027` 三 Jobs 仍 QUEUED：`154142205499`、`154142206142`、`154142206144`。
- 未重复 dispatch；fixture 顺序修复尚无执行日志和实际 E2E 验收证据。

### 4. 下一步

- 继续轮询 merge commit workflow `50011202005`，逐 Job / step 检查最终结果。
- 若后端主线验收失败，按失败 Job 的精确日志修复，不回滚或重触发无关作业。
- 继续等待 PR #560 与 main 前端队列，取得执行结果后验证 fixture prepare step 与依赖 E2E 的先后关系。
- AI Dev 真实 HTTP 500 仍单独追踪，避免把 Provider 快照修复的静态链路推断成线上根因已闭环。



## 第77轮：后端合并提交验收继续推进，前端队列状态纠偏

日期：2026-12-17

### 1. 后端 PR #2012 合并提交 workflow

- 仓库：`jake1012wj/onevue-webflux`
- 合并提交：`1fac80114c94034d29b085ba4c91eb175dbf7a80`
- Push workflow：`50011202005`
- Unit tests Job `154161016121`：COMPLETED / SUCCESS；步骤中 Authorization source inventory regression tests、AI domain/database boundaries、AI domain boundary regression tests、Run unit tests、OneVue model Agent tests、WAL retention regression 均 SUCCESS。
- Alert adapter security smoke Job `154161016720`：COMPLETED / SUCCESS。
- PostgreSQL integration Job `154161016650`：本轮持续 IN_PROGRESS。轮询时活动步骤从 RBAC 菜单树双连接事务锁测试推进到「RBAC 机构授权 PostgreSQL 集成测试」，随后推进到「RBAC 菜单与数据适配器 PostgreSQL 集成测试」；不能据此将整个 Job 标记 SUCCESS。
- 读取 Job 原始日志时 GitHub 返回 BlobNotFound / HTTP 404；本轮仅采用 Job/step 元数据，不填写未取得的测试数量、报告路径或日志结论。
- 该 push workflow 的 PostgreSQL Job 尚未完成，故合并提交主线验收仍 IN_PROGRESS。

### 2. 前端 PR #560 与 main push 状态

- PR #560 HEAD：`c158227dc723d3d6d612cd6b40553bf8d1354f3f`。
- PR workflow `50005713584`：Changed admin page standard `154142608982`、Typecheck and build `154142609377`、Admin page standard unit tests `154142609427` 仍 QUEUED。
- main push workflow `50005595027` 的三个基础 Job `154142205499`、`154142206142`、`154142206144`，以及 Authenticated AI Development Workbench isolation E2E `154162238103`、Authenticated AI Studio and video E2E `154162239117`，当前均为 COMPLETED / CANCELLED。
- 对 PR HEAD SHA 查询 pull_request 与 push event workflow runs 均未返回新 runs；不把旧的 QUEUED Job 或已 CANCELLED 的 main workflow 算作通过，也不重复 dispatch。
- PR #560 的 fixture 顺序修复尚无该 SHA 的实际 CI 执行结果，仍未进入 main。

### 3. 权限审计边界

- 本轮未取得真实租户 snapshot HTTP 响应；生产 MENU/BUTTON 节点与页面操作/API 双向映射继续 NOT_VERIFIED。
- PostgreSQL 中相关 RBAC 集成步骤的状态属于自动化测试证据，不等同于生产租户挂载清单。
- 不推断 menuId，不执行生产权限写入；歧义项保持 REVIEW。

### 4. 下一步

- 继续轮询后端合并提交 workflow `50011202005` 的 PostgreSQL Job，重点检查当前活动步骤及后续 AI Dev/Provider/Redis/Outbox suites，直到 Job 有最终结论。
- 对前端 PR #560 继续等待其既有 workflow；只有 workflow 真正启动后才读取对应 SHA 的步骤与日志，不创建重复 run。
- 继续以只读方式取得真实租户菜单快照及授权调用证据，完成页面操作 ↔ MENU/BUTTON 双向对账前不宣称生产权限验收通过。

状态口径：后端 Unit tests SUCCESS；后端 Alert smoke SUCCESS；后端 PostgreSQL integration IN_PROGRESS；前端 PR #560 Jobs QUEUED；前端 main push Jobs CANCELLED；生产权限双向审计 NOT_VERIFIED。


### 第77轮补充轮询

- 后端 PostgreSQL Job `154161016650` 仍 IN_PROGRESS；活动步骤已继续推进至「授权版本 Outbox Worker PostgreSQL + Redis 故障恢复集成测试」。
- 后端 Unit tests 与 Alert adapter security smoke 仍为 SUCCESS。
- 前端 PR #560 三个 Job 仍 QUEUED。
- 本次只刷新状态，未重复 dispatch；PostgreSQL Job 最终结果仍待定。


## 第78轮：后端 PostgreSQL 套件进入收尾区间，前端 PR #560 开始执行

日期：2026-12-17

### 1. 后端合并提交 workflow `50011202005`

- 合并提交：`1fac80114c94034d29b085ba4c91eb175dbf7a80`。
- Unit tests Job `154161016121`：COMPLETED / SUCCESS。
- Alert adapter security smoke Job `154161016720`：COMPLETED / SUCCESS。
- PostgreSQL integration Job `154161016650`：仍 IN_PROGRESS。
- 已完成 SUCCESS 的步骤包括 Flyway empty/upgrade、Ollama lifecycle、Auth/MFA、tenant isolation、RBAC 用户/角色/机构授权、菜单树并发锁、菜单与数据适配器、Scoped 策略、授权版本 Outbox、Redis/Auth、AI Studio、AI Dev snapshot/receipt/registry/task/workspace/patch approval、Provider dual-PostgreSQL migration、AI Redis shared-state。
- 当前 step 50「File object staging and cleanup IT」IN_PROGRESS；step 51 disposable database gate、step 52 AI Dev Worker Stage Outbox dispatcher、step 53-57 收尾与 XML gate 尚待执行。
- 因 Job 仍运行，不把 PostgreSQL integration 或整个合并提交验收标记为 PASS。

### 2. 前端 PR #560 开始实际运行

- 仓库：`jake1012wj/onevue-admin`
- PR：[#560](https://github.com/jake1012wj/onevue-admin/pull/560)
- HEAD：`c158227dc723d3d6d612cd6b40553bf8d1354f3f`
- Workflow：`50005713584`
- Changed admin page standard Job `154142608982`：IN_PROGRESS；步骤 1 Set up job SUCCESS，步骤 2 checkout IN_PROGRESS。
- Typecheck/build Job `154142609377`：QUEUED。
- Admin page standard unit tests Job `154142609427`：QUEUED。
- 尚未进入 fixture-order 所影响的 AI Studio E2E；本 workflow 的当前三个 Job 是页面规范、类型构建、单元测试，不能将其结果误称为 AI Studio sampler E2E 结果。
- 未重复 dispatch。

### 3. 权限审计状态

- 本轮仍未取得真实租户 snapshot HTTP 响应。
- 生产 MENU/BUTTON 与页面操作/API 双向映射仍 NOT_VERIFIED；不推断 menuId，不执行生产权限写入。
- RBAC PostgreSQL 集成测试 SUCCESS 是代码/数据库集成证据，不等同于生产租户菜单目录审计。

状态口径：后端 Unit tests SUCCESS；后端 Alert smoke SUCCESS；后端 PostgreSQL integration IN_PROGRESS（当前 step 50）；前端 PR #560 页面规范 Job IN_PROGRESS、另两个 Job QUEUED；生产权限双向审计 NOT_VERIFIED。


## 第79轮：后端 PostgreSQL 全部测试步骤通过，前端页面规范检查通过

日期：2026-12-17

### 1. 后端合并提交 workflow `50011202005`

- 合并提交：`1fac80114c94034d29b085ba4c91eb175dbf7a80`。
- Unit tests Job `154161016121`：COMPLETED / SUCCESS。
- Alert adapter security smoke Job `154161016720`：COMPLETED / SUCCESS。
- PostgreSQL integration Job `154161016650`：顶层 Job 在最后一次轮询仍显示 IN_PROGRESS，活动项为 checkout 的 Post Run 清理步骤；不得提前把 Job 顶层状态改写为 COMPLETED。
- 已检查 PostgreSQL Job 步骤 50-57，全部 COMPLETED / SUCCESS：
  - File object staging and cleanup IT；
  - run-scoped disposable database gate；
  - AI Dev Worker Stage Outbox dispatcher PostgreSQL IT（last DB suite）；
  - Stop CI dependencies；
  - Publish per-suite test summaries；
  - AI Dev PostgreSQL XML gate regression tests；
  - Verify scheduled AI Dev PostgreSQL suite XML；
  - Preserve PostgreSQL integration diagnostics。
- 因最后清理步骤仍在运行，PostgreSQL Job 顶层状态暂记 IN_PROGRESS（test suites / XML gate steps all SUCCESS）；待顶层 Job 结束再确认最终结论。
- 原始 job log 下载接口返回 BlobNotFound / HTTP 404；不补写无法取得的测试数量与日志内容。

### 2. 前端 PR #560 workflow `50005713584`

- HEAD：`c158227dc723d3d6d612cd6b40553bf8d1354f3f`。
- Changed admin page standard Job `154142608982`：COMPLETED / SUCCESS。
- Admin page standard unit tests Job `154142609427`：IN_PROGRESS；最近读取到 Set up job 正在执行。
- Typecheck and build Job `154142609377`：QUEUED。
- 页面规范 Job 通过仅证明该 Job 的标准检查通过，不代表整个 PR 或 fixture-order E2E 已验收。
- 未重复 dispatch。

### 3. 权限审计

- 真实租户 snapshot HTTP 响应尚未取得。
- 生产 MENU/BUTTON 与页面操作/API 双向映射仍 NOT_VERIFIED。
- 不推断 menuId，不执行生产权限写入；生产对账与代码/数据库集成测试保持不同验收口径。

状态口径：后端 Unit tests SUCCESS；后端 Alert smoke SUCCESS；后端 PostgreSQL 所有测试套件及 XML gate 步骤 SUCCESS、Job 顶层等待收尾；前端页面规范 Job SUCCESS、单测 IN_PROGRESS、构建 QUEUED；生产权限双向审计 NOT_VERIFIED。


### 第79轮最终轮询补充：后端合并提交 workflow 全部 Job 完成

- 再次轮询 workflow `50011202005` 后，三个 Job 顶层均为 COMPLETED / SUCCESS：
  - Unit tests `154161016121`；
  - PostgreSQL integration tests `154161016650`；
  - Alert adapter security smoke `154161016720`。
- PostgreSQL integration 的测试套件、最后 DB suite、XML gate、诊断保留步骤均 SUCCESS；Job 顶层现已 SUCCESS。
- 前端 PR #560 同一轮刷新：页面规范 Job SUCCESS；单元测试 Job 仍 IN_PROGRESS（checkout step）；Typecheck/build 仍 QUEUED。
- 该后端结果只确认合并提交 workflow `50011202005` 的三个 Job 成功，不等同于生产租户 MENU/BUTTON 对账已通过。


## 第80轮：前端 PR #560 单元测试通过，构建检查开始

日期：2026-12-17

- Workflow：`50005713584`。
- PR HEAD：`c158227dc723d3d6d612cd6b40553bf8d1354f3f`。
- Changed admin page standard Job `154142608982`：COMPLETED / SUCCESS。
- Admin page standard unit tests Job `154142609427`：COMPLETED / SUCCESS。
- Typecheck and build Job `154142609377`：IN_PROGRESS；最近一次 steps 读取仅显示 Set up job 正在执行，尚无 TypeScript/lint/build 的完成结果。
- 后端 workflow `50011202005` 的三个 Job 顶层均已 COMPLETED / SUCCESS（Unit tests、PostgreSQL integration、Alert adapter security smoke）。
- 本轮没有重复 dispatch；PR #560 仍不能记为完整验收通过，fixture-order 相关 AI Studio E2E 尚未观察到执行。
- P0 权限双向对账 Issue #544 的完成定义仍未满足：尚需把页面 action、可信菜单快照、BUTTON parentId、scope/tenant 与后端鉴权证据串成双向报告。当前生产数据结论 NOT_VERIFIED。
