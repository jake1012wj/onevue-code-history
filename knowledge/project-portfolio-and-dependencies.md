# OneVue 项目组合与依赖关系清单

- 更新日期：2026-12-24
- 状态：ACTIVE_WORKING_REGISTER
- 维护规则：每次“继续推进”刷新仓库 main SHA、开放 PR、CI、未完成 issue 和真实依赖；本文件是项目组合索引，不替代各仓库的 feature contract 与验收证据。

## 1. 项目范围与状态

| 项目/仓库 | 主要职责 | 当前状态 | 可独立推进的工作 |
|---|---|---|---|
| `jake1012wj/onevue-webflux` | Backend、Auth、System、Gateway、RBAC、AI/公共服务 | ACTIVE | RBAC/权限实现、Schema/Flyway、模块边界、服务端测试、Java 25 CI |
| `jake1012wj/onevue-admin` | 正式 React 管理端 | ACTIVE | 页面/组件、路由/菜单、前端权限表达、AST 审计、TypeScript/build/E2E |
| `jake1012wj/uniapp-master` | OneVue uni-app 移动端 | ACTIVE | 移动端页面、跨端构建、类型检查、Gateway/BFF 契约适配 |
| `jake1012wj/onevue-ops` | Ops、agentctl、Runner、开发环境、验收工具与证据 | ACTIVE | Runner 协议、suite planner、CI diagnostics、证据归档、开发环境自动化 |
| `jake1012wj/onevue-code-history` | 功能契约、架构/依赖知识、验收规则和项目索引 | ACTIVE | 契约整理、项目组合地图、重复问题归档、文档同步 |
| `jake1012wj/onevue-admin-vben` | 历史 Vben 管理端候选 | PAUSED | 未收到明确恢复指令前不安排开发、验收或 CI 修复 |

本清单仅包含当前已确认的 OneVue 项目组合。其他 GitHub 仓库如无法确认与 OneVue 的业务/代码关系，不自动纳入本项目调度范围；确认归属后再登记。当前可访问的 `GPT_API_free` 暂列为组合外独立仓库，不因同一 GitHub owner 自动纳入 OneVue 调度。

## 2. 依赖图与最小阻塞边界

### 2.1 Backend 与前端

- React Admin 和 uni-app Mobile 都消费 Backend 暴露的认证、租户、菜单、权限、业务 API 契约。
- Admin 与 Mobile 之间没有直接代码依赖，必须并行开发、构建和测试。
- 前端页面、状态管理、类型定义、组件测试、静态权限扫描和 mock/contract tests 不依赖 Backend 真实服务是否可用；可以用契约草案、Stub 或 Mock 先行推进。
- 只有真实 API 集成、登录/租户/菜单授权 E2E、数据库状态断言依赖对应 Backend 契约和开发服务。依赖未完成时只阻塞该集成验收切片，不阻塞前端其他工作。

### 2.2 Ops 与产品仓库

- Ops 的 Runner、agentctl、suite planner、workflow 和证据目录独立演进；产品代码无需等待 Ops 全部工具完成。
- Ops 需要读取 Backend/Admin/Mobile 的精确 SHA 与受影响 suite，形成验收计划；产品 PR 仍可独立开发和提交。
- 本地 Runner 不可用或远程 CI 排队时，只标记对应验收轨道 NOT_RUN/NOT_VERIFIED/QUEUED；不阻塞无依赖代码开发，也不允许把未执行标记为 PASS。
- CI steps/logs 缺失本身是诊断缺口，必须与代码测试失败分开记录；不能把无日志失败直接归因于代码，也不能直接归因于 Runner。

### 2.3 Code History 与功能契约

- Code History 维护公共架构边界、功能契约、项目组合地图和验收知识。
- 契约与实现同步，但文档整理、历史记录和规则更新可与各产品仓库开发并行。
- 如功能实现依赖尚未定稿的跨仓 API/Schema，先定义最小契约版本；契约之外的独立工作继续并行。

### 2.4 AI 子系统

- AI Dev、AI Chat、AI Studio 按各自模块边界独立推进；只有真实共享 Provider/Model/Resource/权限契约形成依赖时，才阻塞对应集成切片。
- AI Studio 不因 AI Dev 任务失败而停止；AI Dev 不调用/依赖 AI Chat 运行时；AI Chat 的模型来源按 Provider/Model 配置契约处理。
- 任何模块都不得因权限主线的优先级而停止无依赖工作；权限安全相关集成验收仍按风险优先处理。

## 3. 当前已识别的并行工作流快照

以下是 2026-12-24 的调度快照，不是永久状态；每轮必须刷新。SHA、Run ID 和测试统计仅适用于所列 exact head。

| 工作流 | 仓库 | 当前记录 | 依赖/阻塞边界 |
|---|---|---|---|
| 新 RBAC PostgreSQL suite coverage | onevue-webflux | PR #2554 已于 2026-12-23 合并，merge commit 与 head 均为 `e34b9fafd4b818f55f79154b91309751cdc16e3d`；Run #15199 attempt 2（ID `51402257903`）。PostgreSQL Job SUCCESS：1307 tests/0 failures/0 errors/1 skipped；AI Dev：123/0/0/1；三个新增 RBAC IT 类均执行通过。Unit tests SUCCESS：4098/0/0/5；Java 25 compile、Alert smoke SUCCESS。Architecture Guard FAILURE（Job `158844593606`），重试后仍 `steps=[]`、`logs_url=null`、日志 BlobNotFound；根因 NOT_VERIFIED。Artifacts 上传另因 GitHub storage quota 失败，不影响测试本身。 | 仅阻塞 Backend 对应 CI 验收，不阻塞其他仓库开发 |
| Backend continuation rules update | onevue-webflux | PR #2555 已合并，Backend main `e9b83fe3f5672392e6541662b8671bb8c0617e69`。Run #15201 Unit Job `158849179260` SUCCESS：`TOTAL: tests=4098 failures=0 errors=0 skipped=5`。Run #15202：Unit 与 Alert smoke SUCCESS；PostgreSQL Job `158848703779` 由 runner 22 执行，Job SUCCESS，完整日志最终汇总 `1307 tests / 0 failures / 0 errors / 1 skipped`（runner 22）；Linux Java25 Job 在 Docker Hub token EOF 失败（非编译错误）；Architecture Guard runner_id=0/steps=[]。Draft PR #2556 新增 Docker pull 有界重试与 fake-Docker 回归测试，head `78db70406a54efcb571b142bb27eb1b10940adc3`，Run #15204（ID `51412561854`）：PostgreSQL Job `158860249631` 已终态 SUCCESS，由 `onevue-mac-webflux-2`（runner 22）执行。完整日志已恢复；checkout merge SHA `a05d99702612da654bf7ff3f02530e91ed33bfde`（PR head 合入 Backend main `e9b83fe3f5672392e6541662b8671bb8c0617e69`）。PostgreSQL 汇总 `TOTAL: tests=1307 failures=0 errors=0 skipped=1`；AI Dev 子集 `AI_DEV_TOTAL: tests=123 failures=0 errors=0 skipped=1`（已包含于总数，不重复累加）。Coverage gate：820 Java test classes、116 PostgreSQL test classes、152 CI explicit classes，`SUITE_COVERAGE=COMPLETE`；8 个 coverage gate 单测与 10 个 AI Dev XML gate 单测通过。Artifact upload 因 GitHub Actions storage quota hit 失败，属于报告上传后置步骤，不改变 Job SUCCESS。Alert smoke `158860249985` 已 SUCCESS，完整日志确认 `18/18 项通过`；Linux Java25 compile `158860250279` 已终态 SUCCESS，真实 Runner `onevue-mac-webflux-2`，ARM64 Docker 容器内 compile/architecture checks 输出 `[INFO] BUILD SUCCESS`；exact-head retry 回归证实两次瞬时 EOF 后第 3 次 pull 成功、确定性拒绝第 1 次即失败，随后真实镜像 pull 成功。Artifact upload 因 Actions storage quota hit 失败，不影响 Job SUCCESS。Unit `158860250427` 已由真实 Runner 完整执行并 SUCCESS；15 个步骤均已结束，`Run unit tests`、OneVue model Agent tests、WAL retention regression、summary 与 diagnostics 步骤均 SUCCESS。完整日志最终汇总 `TOTAL: tests=4098 failures=0 errors=0 skipped=5`，Maven 输出 `BUILD SUCCESS`；行政区划导入回归与 Maven suite 模块校验也 SUCCESS。Artifact upload 因 GitHub Actions storage quota hit 失败，属于后置证据上传限制，不改变 Unit Job SUCCESS。Architecture Guard `158860250477` completed/failure，但 `runner_id=0`、`steps=null`、`logs_url=null`，没有源码执行证据，NOT_VERIFIED。独立 scratch 的 fake-Docker helper 回归 exit 0（EOF 两次后第三次成功；access denied 一次即失败），但不等于仓库本地或 exact-head Linux Java25 compile 验收。Backend main Run #15203（ID `51409774199`）的 Alert/PostgreSQL/Linux Java25/Unit jobs 仍 QUEUED，Architecture Guard 同样无执行步骤。Admin main Run #4054、Ops main Run #1563 的失败 Jobs 均 `steps=null`/`logs_url=null`，无源码执行证据，NOT_VERIFIED；Mobile 与 Code History main SHA 未发现 push workflow run。五仓 main SHA 本轮仍为 Backend `e9b83fe3f5672392e6541662b8671bb8c0617e69`、Admin `eeb394a7570711a706bfefb32c42166d7877da96`、Mobile `ee35b924b5fe4a81a657618eb195369614233787`、Ops `c79f9790a2edf76ad056f008d64380ea800ade4e`、Code History `7629e79d703c246e23adbad30da1de49693edf71`。本地验收 LOCAL_NOT_RUN。 | 等待 PostgreSQL 完成、PR #2556 exact-head Runner 分配与 Guard 验收 |
| Backend AI Dev snapshot diagnosis | onevue-webflux / onevue-admin | Backend PR #2554 Run #15199 PostgreSQL Job 实际应用 V214；`TaskAgentProfileSnapshotDriftPostgresIT` 2/2 通过，覆盖 TaskService.create → TaskRuntimeConfigSnapshotService.find 冻结快照路径。Admin E2E 两个 HTTP 500 的实际后端部署 SHA、V214 状态和失败 task row/JSON 仍 NOT_VERIFIED；不得据此放宽 snapshot validator。 | 需要集成环境只读部署/DB/异常日志证据；不阻塞其他 AI Studio/Admin 任务 |
| 全项目继续推进规则 v1.5 | onevue-webflux | PR #2555 已合并至 main `e9b83fe3f5672392e6541662b8671bb8c0617e69`；Unit Job 4098/0/0/5 SUCCESS；Architecture Guard NOT_VERIFIED（runner_id=0/steps=[]）；PostgreSQL、Java25 compile、Alert smoke QUEUED；本地检查 LOCAL_NOT_RUN。 | 文档规则独立，不依赖业务代码 |
| Admin 菜单/按钮审计 | onevue-admin | Issue #544：已从 Backend main `e9b83fe3f5672392e6541662b8671bb8c0617e69` 的真实 Controller/DTO/Service 与 Admin main `eeb394a7570711a706bfefb32c42166d7877da96` 的 API 类型确认契约：`GET /system/audit/menu-catalog/snapshot`，权限 `system:audit:menu`；响应 `{tenantId:string, revision:string, tenantContextSource:'TenantContext.requireTenantId', nodes:[{id:string,parentId:string|null,name,path,component,type,permission,status,scopeType,tenantId,hidden}]}`，nodes 是扁平节点数组，`parentId` 是直接父节点，节点类型 1/2/3 分别为 DIR/MENU/BUTTON。后端租户 ID 由 `TenantContext.requireTenantId()` 生成，revision 为菜单节点内容 SHA-256；不包含角色授权或数据策略。前端 `fetchMenuCatalogAuditSnapshot()` 已对应此 endpoint，scanner 要求 tenantId/revision/contextSource 完整且精确绑定；缺失/不一致 fail-closed。Admin PR #651 Run #4048 `npm run test:unit:admin-page-standard` 313/313 pass。**契约已确认，但真实认证 HTTP 快照、当前开发租户节点内容、MENU/BUTTON 真实挂载仍 NOT_VERIFIED**；静态测试 fixture 不等于运行时证据。 | 静态审计与契约核对可独立；真实快照/后端授权核验依赖可用开发服务与可信租户登录态 |
| Admin AI Dev/Studio E2E | onevue-admin | 当前 main `eeb394a7570711a706bfefb32c42166d7877da96`；PR #651/#652/#653 均已合并。Run #4048 常规 typecheck/build、changed-page standard、admin-page unit SUCCESS，313/313 tests pass。AI Dev E2E 日志已恢复：旧 selector 测试在隐藏 `.ant-select-content` 上超时，已由 PR #653 改用可见 dropdown option 并合并；requirement analysis 模型阶段仍返回 HTTP 500 `MESSAGE-SYS-ERROR`、`traceId=null`，根因未确定；proposal/request race 专项 15 passed / 0 failed。AI Studio/video E2E Job `158847394072` 已终态：主套件、quick T2I/I2I sampler、image editor round-trip FAILURE；Wan scheduler/precision、video live refresh recovery、RUNNING 状态下 segment retry SUCCESS。日志 API BlobNotFound，具体失败原因 NOT_VERIFIED。Admin main Run #4054（ID `51410642060`）三个基础 Hosted Jobs 均 completed/failure、runner_id=0/steps=[]，两个 E2E skipped；没有源码执行证据。真实 backend target SHA、Flyway V214、task snapshot row 与服务端异常堆栈仍缺失；本地 Playwright LOCAL_NOT_RUN。 | 先取得 E2E backend 部署 SHA 和关联服务端日志；继续完成 AI Studio 剩余 E2E 与 main CI 分配诊断 |
| Ops core-impact 与 signer | onevue-ops | Ops main `c79f9790a2edf76ad056f008d64380ea800ade4e`：core_impact 已接入 agentctl；APPLIED signer 的 commit/tree equality 校验和测试已存在；Run #1563 四个 Hosted jobs 均 `runner_id=0`/steps=[]；最新 main Run `51410482220` 的 Bash/JSON/Python compile/unit 四个 Jobs 同样 completed/failure、runner_id=0/steps=[]，本地 compile/full unittest/schema/temp-Git CAS LOCAL_NOT_RUN。 | Python 单测独立；live Runner 验收依赖 Ops Runner 可用 |
| Ops 双轨验收策略 | onevue-ops | Draft PR #138；最新 head `c79f9790a2edf76ad056f008d64380ea800ade4e`。README 已两次修订：本地 Runner/在线 CI 双轨互不替代，并更正在线 CI 的实际检查范围；`.github/workflows/ci.yml` 注释也已对齐。最新 SHA 对应 Run #1562（ID `51407844476`）重试后，Python 单测、JSON Schema、Bash 回归、Python 编译 4 个 Job 均 FAILURE，且均无执行步骤或可用日志；未获得任何源码检查步骤，根因 NOT_VERIFIED；本地 docs-sync/tests LOCAL_NOT_RUN。 | 规则与工作流注释已对齐；CI 初始化/诊断仍需独立恢复 |
| 公共验收规则与项目地图 | onevue-code-history | PR #77 已合并，当前 main `7629e79d703c246e23adbad30da1de49693edf71`；后续状态同步由 Draft PR #79 承载，暂无可用 workflow run。 | 文档独立，与产品代码并行 |
| Mobile typecheck + H5 CI | uniapp-master | Draft PR #1；head `9513c870eb7d30c1af27289801c5b88d53e6a61a`；Run #1（ID `51405356075`）失败 Job 重试后，TypeScript Job `158844630445` 与 H5 build Job `158844631694` 仍 FAILURE，`steps=[]`、`logs_url=null`、日志不可取；不能归因于 TS/H5 源码。根因 NOT_VERIFIED；本地 pnpm 验收 LOCAL_NOT_RUN。2026-12-24 重查 Run #1 仍为两个 Job completed/failure、runner_id=0/steps=[]，没有源码执行证据。 | 不依赖 Backend，可独立恢复 CI 诊断并推进移动端开发 |

## 4. 强制调度规则

1. 每轮列出全部项目和仓库的最新 main SHA、开放 PR、开放 issue、最近 CI 与阻塞状态。
2. 为任务建立依赖 DAG，依赖边必须写明具体契约/文件/服务/数据条件；“同属 OneVue”“同一优先级”不是依赖理由。
3. 无依赖任务必须并行分析、设计、实现、测试和验收；不要把多个项目排成串行队列。
4. 存在依赖时通过版本化 DTO/OpenAPI/event/schema、Stub、Mock、Contract Test 先推进可独立部分。
5. 一项失败只阻塞该项及真实下游依赖；不取消其他仓库、其他 suite 或其他无依赖项目的执行。
6. 独立仓库使用独立分支/PR/证据；跨仓契约由 Code History 记录统一版本和消费方。
7. 不得为了“并行”让多个工作流同时覆盖同一个共享文件、Schema 或配置；共享资源通过 owner、锁或协调提交避免竞争。
8. Vben 明确暂停；未收到恢复指令前不将其纳入活动队列。
9. 每次“继续推进”必须同时刷新并推进所有可独立执行的工作流；CI 失败、排队、缺日志或单一项目依赖不得成为全项目串行化理由。

## 5. 环境和数据边界

- 所有项目按全新开发环境处理，不考虑生产环境，也不为旧生产/测试/开发环境保留兼容要求。
- 项目自有数据库、Schema、测试数据、字典、文件、API、配置和模块均可按目标架构修改、迁移、清空或重建。
- 仍须验证数据转换、事务一致性、租户隔离、幂等、安全权限和密钥保护；不允许将项目外部真实账户、第三方数据或共享凭证视为可任意删除的项目数据。
- 只维护本地、开发、集成和 CI 环境的启动/重建/验收流程，不建立生产发布或生产回滚工作流。

## 6. 本文件的验收状态

本文件是调度与依赖索引，不是代码测试报告。更新本文件不表示各仓库代码已通过验收。每个工作流的 PASS/FAIL/NOT_RUN/NOT_VERIFIED 必须引用其仓库、完整 SHA、命令、退出码、测试数和原始日志/证据。


## 7. 2026-12-24 03:26 刷新记录

### 7.1 五仓 main 与开放 PR

| 仓库 | main SHA | 开放 PR |
|---|---|---|
| onevue-webflux | `e9b83fe3f5672392e6541662b8671bb8c0617e69` | #2556 Draft，head `78db70406a54efcb571b142bb27eb1b10940adc3` |
| onevue-admin | `eeb394a7570711a706bfefb32c42166d7877da96` | 无 |
| uniapp-master | `ee35b924b5fe4a81a657618eb195369614233787` | #1 Draft，head `9513c870eb7d30c1af27289801c5b88d53e6a61a` |
| onevue-ops | `c79f9790a2edf76ad056f008d64380ea800ade4e` | 无 |
| onevue-code-history | `7629e79d703c246e23adbad30da1de49693edf71` | #79 Draft，head `a16c6da024800a97bc71dcaec59db88b41928c06` |

### 7.2 Backend PR #2556 exact-head CI 终态

- PR head：`78db70406a54efcb571b142bb27eb1b10940adc3`；Run #15204，ID `51412561854`；PR 保持 Draft。
- Unit Job `158860250427`：SUCCESS；真实 Runner 已执行全部步骤；日志汇总 `TOTAL: tests=4098 failures=0 errors=0 skipped=5`；Maven `BUILD SUCCESS`。行政区划导入回归、Maven suite 模块校验、OneVue model Agent tests、WAL retention regression 均 SUCCESS。
- PostgreSQL Job `158860249631`：SUCCESS；`1307 tests / 0 failures / 0 errors / 1 skipped`；AI Dev 子集 `123 / 0 / 0 / 1`（包含于 PostgreSQL 总数，不重复累计）；suite coverage `COMPLETE`（820 Java test classes、116 PostgreSQL test classes、152 CI explicit classes）。
- Alert smoke Job `158860249985`：SUCCESS，`18/18`。
- Linux Java 25 Job `158860250279`：SUCCESS；ARM64 Docker 容器编译/架构检查 `BUILD SUCCESS`；Docker pull retry regression SUCCESS（两次 transient EOF 后第 3 次成功；确定性拒绝第一次即失败）。
- Architecture Guard Job `158860250477`：GitHub 标记 completed/failure，但 `runner_id=0`、`steps=null`、`logs_url=null`，日志下载 BlobNotFound；没有源码执行证据，结论 `NOT_VERIFIED`，不得归因源码，也不得视为 PASS。
- Unit、PostgreSQL、Linux Java25 与 Alert 的 Artifact upload 受 GitHub Actions storage quota 限制失败；这些是后置归档步骤，不改变上述 Job SUCCESS。
- 本地仓库工作区不可用：`LOCAL_NOT_RUN`。PR 不合并、不部署；PEP 保持 OFF。

### 7.3 其他仓库 CI 刷新

- Admin main Run #4054（ID `51410642060`）：基础 Hosted Jobs completed/failure，但 runner/steps/logs 无执行证据；AI Dev 与 AI Studio E2E 仍按已有记录分别标记失败或 `NOT_VERIFIED`，不得推断失败根因。真实租户菜单快照与 MENU/BUTTON 挂载仍 `NOT_VERIFIED`。
- Ops main Run #1563（ID `51410482220`）：Bash、JSON、Python compile/unit jobs 均无源码执行步骤/日志，`NOT_VERIFIED`；本地编译与完整单测 `LOCAL_NOT_RUN`。
- Mobile Run #1（ID `51405356075`）：TypeScript 与 H5 build jobs 均 completed/failure，`steps=null`、`logs_url=null`，无源码执行证据，`NOT_VERIFIED`；本地 pnpm 验收 `LOCAL_NOT_RUN`。
- Code History PR #79 仍 Draft；本轮将本刷新记录写入其工作分支。Code History main 无新 push workflow run。

### 7.4 本轮执行边界

没有可用的本地工作区或真实 Admin 开发服务登录态，因此不声称本地测试、真实菜单快照或浏览器 E2E 已通过。下一步优先查明 Architecture Guard 的调度/无 Runner 证据问题，并保持 Admin、Mobile、Ops 的独立工作流继续推进；不因 Backend 单个 Guard 的 NOT_VERIFIED 阻塞其他仓库。

## 8. 2026-12-24 继续推进：撤权链路与 BUTTON 来源生命周期复核

### 8.1 Backend 当前 main 的 auth_version + Outbox 撤权事实

复核基线：Backend main `e9b83fe3f5672392e6541662b8671bb8c0617e69`。本节纠正 #1559 中早期源码观察，不再把 12 月 8 日的旧缺口当作当前状态。

- `AuthVersionOutboxProducer.recordUserChanges()`：对用户 ID 去重并升序处理，在主 PostgreSQL 事务内递增 `onevue_user.auth_version` 并插入 `onevue_auth_version_outbox`；任一事件写入失败回滚事务。
- `AdminServiceImpl.assignRoles()` -> `replaceRolesAndRecord()`：真实角色集合变化后替换关联、递增受影响角色 `authorization_revision`，并写 `USER_ROLE_ASSIGNMENT`。
- `AdminServiceImpl.saveUserDataPermissionsV2()`：校验四维 revision/CAS 与 delegation ceiling 后写入用户数据范围，再写 `USER_DATA_SCOPE`；代码路径由同一响应式事务管理器包裹。
- `AdminServiceImpl.assignRolePermissions()` 委托 `RoleService.assignPermissionsAndReportChange()`；角色菜单/权限/机构授权、菜单 DATA_POLICY 绑定、角色 dataScope/fieldPermissions/status 等路径已看到对应的角色成员 Outbox 处理。
- `AuthVersionFilter`：受管 JWT 必须包含有效 userId/authVersion；读取 Auth 服务的 PostgreSQL 权威版本。版本不匹配拒绝；验证服务不可用返回 503，不回退 Redis。
- `AuthVersionFilterTest` 当前含无 userId、无 authVersion、过期版本、空版本响应、服务异常 503 与有效版本继续执行等单测。

### 8.2 撤权验收仍未闭环

- 上述是 main 静态源码与测试源码证据，不代表所有入口、跨租户并发、Outbox Worker 重试/死信、BFF session 版本围栏和 Gateway 多实例时序已完成联合 PostgreSQL 验收。
- `auth_version` 目前是 user-global：单租户授权变化会使同一用户其他租户已签发 JWT 也失效。是否接受此全局撤权语义仍需明确决策；不能把它描述成 tenant-scoped。
- 需要继续枚举全部授权事实写入口与事件类型，证明每个写入路径在同一主事务内更新 auth_version + Outbox，并验证失败回滚、并发更新、Redis 丢失/重建、Worker 重复投递和 BFF 会话旧版本围栏。

### 8.3 BUTTON 来源生命周期的具体 SQL 风险（Backend #2067）

- `MenuPermissionSyncService.sync()` 在菜单保存后先停用该菜单旧来源，再按 BUTTON 类型确保权限目录并登记当前来源；非 BUTTON/空权限码/停用菜单只保留非活动来源，不删除权限目录及历史来源。
- `PermissionRepositoty.getPermissionsByUserId()` 当前 SQL 通过有效用户、租户成员、角色、角色权限关联与 `onevue_permission.status/is_deleted` 装载权限；SQL 未关联 `onevue_permission_source`，也没有过滤 `source_status`。
- 因此不能从“菜单 BUTTON 来源已停用”推导“角色权限码已撤销”。当权限目录仍 status=1 且角色关联仍在时，来源停用不自动阻止权限码进入登录权限集合。是否需要立即撤权取决于 BUTTON 来源生命周期的业务定义，但当前 API/SQL 行为必须先有明确决定。
- `PermissionServiceImpl` 对独立权限目录改码/删除使用菜单树写锁，检查角色引用数及 BUTTON 引用；菜单 BUTTON 更新的同步链与此有不同写入入口。需要核查并统一并发锁、引用完整性与 Outbox 失效语义。
- 本轮未修改授权源码、未运行本地测试（`LOCAL_NOT_RUN`），未启用 PEP；后续按 #2067 先定义拒绝变更/事务迁移/orphan revocation 策略，再实现及增加 PostgreSQL 并发验收。

### 8.4 当前工程边界

- Backend PR #2556 保持 Draft；Unit 4098/0/0/5、PostgreSQL 1307/0/0/1、Alert 18/18、Linux Java25 编译 SUCCESS；Architecture Guard 仍因 runner_id=0、steps/logs 缺失为 NOT_VERIFIED。
- Admin、Mobile、Ops Hosted Jobs 的无 Runner/无 steps 结果仍 NOT_VERIFIED；真实 Admin 租户菜单快照与 MENU/BUTTON 挂载仍未验证。
- 不合并 Draft PR、不部署；PEP OFF；Vben PAUSED。

## 9. 2026-12-24 继续推进：BUTTON 目标权限复用修复已合并，来源生命周期仍待定

### 9.1 五仓主线与开放 PR 刷新

本轮再次通过 GitHub 查询最近提交与开放 PR，五仓 main SHA 与上一节记录一致：

| 仓库 | main SHA | 开放 PR |
|---|---|---|
| onevue-webflux | `e9b83fe3f5672392e6541662b8671bb8c0617e69` | #2556 Draft |
| onevue-admin | `eeb394a7570711a706bfefb32c42166d7877da96` | 无 |
| uniapp-master | `ee35b924b5fe4a81a657618eb195369614233787` | #1 Draft |
| onevue-ops | `c79f9790a2edf76ad056f008d64380ea800ade4e` | 无 |
| onevue-code-history | `7629e79d703c246e23adbad30da1de49693edf71` | #79 Draft |

### 9.2 Issue #2067 的实现边界更新

- PR #2337（`fix(authz): prevent implicit reuse of granted MENU BUTTON permissions`）当前已 CLOSED 且 merged，合并时间为 2026-12-20。该修复已经把普通菜单编辑器与历史权限显式挂载流程区分开：
  - 普通菜单保存新建 BUTTON、非 BUTTON 转 BUTTON、BUTTON 改码时，拒绝同 scope 已映射到其他 BUTTON 的 permission code。
  - 普通菜单编辑器拒绝隐式复用已有 role grants 的目标 permission code。
  - 旧 permission code 仍有角色引用时拒绝改码，并规范化旧 code 后再查引用。
  - 检查位于菜单树事务/advisory lock 内，与角色授权写入共用锁边界。
  - 历史权限显式挂载走专用 `savePermissionMountedButton()`，先由挂载服务校验 permissionId、状态、scope 与目标 MENU；不能把该受控流程误伤为普通编辑器隐式复用。
- 因此后续不应重复实现 PR #2337 的目标 code 保护。#2067 仍需继续解决的是更广义的来源生命周期：一个 permission code 多个 MENU_BUTTON/MANUAL/API_ONLY 来源的聚合规则、最后一个有效来源停用后的角色授权语义、权限目录 status 与来源状态的关系，以及这些变更是否需要 auth_version + Outbox。
- 现有用户权限装载 SQL 未关联 `onevue_permission_source`，也未过滤 `source_status`。这说明 source inactive 目前不是运行时 authority 的撤销条件；不能只添加 source_status SQL 过滤，因为那会在多来源共享或 MANUAL/API_ONLY 来源仍有效时错误撤销权限。
- 当前可执行的安全结论：保留既有 role grants 与 permission 目录；在来源生命周期业务语义、跨来源聚合和授权失效机制定稿前，不自动删除、停用或迁移权限记录。对未来来源变更需先明确“有效来源集合”及其 scope 规则，并在统一事务/锁边界中处理引用、revision、auth_version 和 Outbox。

### 9.3 Backend main Run #15203 进行中状态

- Run #15203，ID `51409774199`，绑定 Backend main SHA `e9b83fe3f5672392e6541662b8671bb8c0617e69`，本轮刷新时仍在运行。
- PostgreSQL Job `158863647944` 为 IN_PROGRESS；菜单/授权相关步骤已真实执行并完成，包括 RBAC 用户授权、角色授权与 auth-version Outbox 同事务、AdminService 授权写入原子性、历史权限挂载事务、菜单 Controller 保存入口事务、BUTTON 审计快照租户隔离与 JWT/租户 HTTP 集成、菜单树双连接事务锁、菜单与数据适配器、Outbox Worker PostgreSQL+Redis 故障恢复、权限仓储行锁并发等。AI Studio convergence/probe fencing 步骤仍在执行，其后多个 AI Dev/文件/配置 suite 尚 pending；因此此时没有 PostgreSQL 总测试数或最终 PASS 结论。
- Architecture/source guard Job `158863648069` 已被 GitHub 标记 completed/failure，但无 steps/logs，日志下载返回 BlobNotFound；无源码执行证据，仍为 `NOT_VERIFIED`，不能归因源码失败或视为通过。
- Alert smoke、Linux Java 25 compile 与 Unit Jobs 在本轮刷新时仍 queued；必须等待真实执行和最终日志，不得把 queued 视为通过。
- Admin main Run #4054、Ops main Run #1563 的 Hosted Jobs 仍无 Runner/steps/logs 执行证据，均为 `NOT_VERIFIED`；Mobile Run #1 同样无源码执行证据。各仓库本地验收仍 `LOCAL_NOT_RUN`。

### 9.4 本轮执行边界

本轮完成了五仓主线/PR/CI 刷新、PR #2337 合并状态确认和 #2067 后续范围校准；未修改产品授权代码，未运行本地测试。下一步等待 Backend Run #15203 完成并读取 PostgreSQL 总结，继续追踪来源表 schema、MANUAL/API_ONLY 语义及来源最后有效状态的写入路径。PEP OFF；不合并 Draft PR、不部署；Vben PAUSED。


## 10. 2026-12-24 继续推进：Backend main Run #15203 终态与 Linux Java 25 clean 编译诊断

### 10.1 Backend main Run #15203 最终状态

基线 SHA：`e9b83fe3f5672392e6541662b8671bb8c0617e69`；Run #15203 / ID `51409774199`。

- Unit Job `158863648406`：SUCCESS，真实 Runner 执行完整 15 steps；日志 `TOTAL: tests=4098 failures=0 errors=0 skipped=5`，Maven `BUILD SUCCESS`。
- PostgreSQL Job `158863647944`：SUCCESS，真实 Runner 执行 67 steps；最终 `1307 tests / 0 failures / 0 errors / 1 skipped`。
- Alert adapter security smoke `158863647455`：SUCCESS，9 steps。
- Linux Java 25 Job `158863647980`：真实 ARM64 Docker 容器内执行，Docker/容器启动成功；Maven `test-compile` 失败，exit code 1。日志显示 `onevue-common-tool` 报 `Nothing to compile - all classes are up to date`，随后 `onevue-system` 的 `com.onevue.common.tool` import 找不到。不能把该项归咎 Docker Hub 网络问题。
- Architecture/source guard `158863648069`：completed/failure，但 runner_id=0、steps/logs 不可用，日志 BlobNotFound；没有源码执行证据，结论 `NOT_VERIFIED`。
- Unit/PostgreSQL/Alert 成功不能覆盖 Linux compile 失败；Architecture Guard 也不能当作 PASS。

### 10.2 Linux Java 25 同源编译差异与防御性修复

- PR #2556（现已合并，main head `78db70406a54efcb571b142bb27eb1b10940adc3`）Run #15204 的 Linux Job `158860250279`，同一 ARM64 容器中 common-tool 真实编译 4 个生产源文件和 4 个测试源文件，system 编译成功，最终 Maven `BUILD SUCCESS`。
- 对照 Run #15203：源码基线为 #2556 的 base SHA `e9b83fe3...`，但 common-tool 编译被跳过且后续 system package 缺失。当前日志不能证明根因是 Maven incremental status、持久化 target 或 Docker bind mount 可见性；不得将其说成源码文件未提交。
- 已创建 Backend Draft PR #2557，head `7b2019b83073c216b68958d56cc98ddc407f7544`，仅改 CI 脚本和代码历史文档：
  - 容器内打印 checkout SHA；
  - 显式检查 `CollectionSnapshotUtils.java` 存在且非空；
  - 打印 common-tool Java 源文件清单；
  - Linux 编译改为先执行 Maven `clean`，再执行 `test-compile`，避免持久 Runner 的 stale target/compiler 状态影响结果。
- 该修改是诊断+防御性清理，不代表已证明根因或已修复；必须等待 PR #2557 exact-head Linux Java25 Job 实际执行。

### 10.3 其他仓库与工程边界

- Admin main `eeb394a7570711a706bfefb32c42166d7877da96`、Ops main `c79f9790a2edf76ad056f008d64380ea800ade4e` 的 Run #4054/#1563 Hosted Jobs 仍无 steps/logs Runner 证据，NOT_VERIFIED。
- Mobile main `ee35b924b5fe4a81a657618eb195369614233787` 的 Run #1 两个 Hosted Jobs 仍无执行证据，NOT_VERIFIED；PR #1 Draft。
- Code History main `7629e79d703c246e23adbad30da1de49693edf71`，PR #79 Draft。
- Backend #2556 已合并；新 PR #2557 Draft。PR #2557 尚无 exact-head 验收。
- 本地仓库工作区不可用，LOCAL_NOT_RUN；PEP OFF；不合并 Draft PR、不部署；Vben PAUSED。


## 11. 2026-12-24 权限来源注册表语义与 MANUAL 来源退役修复

Backend main 基线：`78db70406a54efcb571b142bb27eb1b10940adc3`。

### 11.1 V304/V305 来源注册表语义（以 Schema 为准）

- V304 `onevue_permission_source` 的来源类型 CHECK 只允许 `MENU_BUTTON`、`MANUAL`、`LEGACY_UNRESOLVED`；当前 Schema 不存在 `API_ONLY` 类型，不能将其当作现有来源。
- V304 表注释明确：来源用于判断权限所有权，不直接授予或撤销角色权限。
- V304 为所有历史权限创建 `LEGACY_UNRESOLVED/UNRESOLVED` 保守保护记录；V305 仅补齐历史 NULL 删除标记遗漏的 MENU_BUTTON 来源，不自动推断来源。
- MENU_BUTTON 以 menu ID 为 source_key；同一 permission 可有多个独立菜单来源。现有 PostgreSQL IT `deactivatingMenuSourcePreservesOtherOwners` 已验证停用一个菜单来源不会影响其他 MENU_BUTTON、MANUAL、LEGACY_UNRESOLVED。
- MANUAL 以 `permission-directory:<permissionId>` 为稳定 source_key；新增/编辑权限时由 PermissionServiceImpl.save() 登记或恢复。
- 运行时 `getPermissionsByUserId` 仍由 role_permission + permission status/deleted + user/tenant/role 状态决定；source_status 不参与角色权限授予。

### 11.2 本轮发现与修复

PermissionServiceImpl.softDelete() 原先只软删除 onevue_permission，没有停用对应 MANUAL 来源，导致来源所有权登记在目录记录退役后仍显示 ACTIVE。

已创建 Backend Draft PR #2558（`fix/authz: retire manual permission source on soft delete`），latest head `363ffa7a827743c2185323079650f32bcb99451e`：
- PermissionRepositoty 增加按 permissionId + tenantId + source_type=MANUAL 精确停用来源的更新方法。
- PermissionServiceImpl.softDelete() 保存 is_deleted=1 后执行来源停用；单条与批量删除共用此方法，原有响应式事务保证原子性。
- 单元测试覆盖单条删除顺序与批量删除调用。
- PostgreSQL Repository IT 覆盖来源类型隔离与租户隔离，验证 MANUAL 被停用而其他租户 MANUAL、MENU_BUTTON、LEGACY_UNRESOLVED 保持不变。
- 不删除来源行，不改 getPermissionsByUserId，不自动撤销 role_permission，不新增 API_ONLY，不触碰 PEP。

### 11.3 #2067 当前收敛边界

- 普通菜单编辑器隐式复用已有角色授权 BUTTON code 的保护已由合并 PR #2337 完成。
- 最后一个 MENU_BUTTON 来源停用不等于角色授权撤销；来源注册表是所有权/来源元数据，不是授权授予源。
- LEGACY_UNRESOLVED 必须保守保留，直到有明确证据和治理流程完成来源解析；不得自动归类或自动删除。
- #2067 已追加以上 Schema 语义与 MANUAL 退役缺口；PR #2558 等待 exact-head CI。

### 11.4 验收状态

- PR #2558 为 Draft；历史 Run #15207（head `1609cd2...`）与 Run #15208（head `fb7232d...`）均非当前 head 验收。曾在 head `1a6803c...` 触发 Run #15210（pending）。复核 PostgreSQL IT 后发现临时表缺少 Repository UPDATE 所需的 `update_time`，已按 V304 补列；当前最新 head `363ffa7a827743c2185323079650f32bcb99451e` 对应 exact-head Run #15211 / ID `51423324299`，状态 `pending`、尚未生成 Jobs。PR #2557 Run #15206 四个测试 Jobs仍 QUEUED，Architecture Guard 无 Runner/steps/logs，NOT_VERIFIED。本地测试 `LOCAL_NOT_RUN`。
- PEP OFF；不合并 Draft PR、不部署；Vben PAUSED。


## 12. 2026-12-24 BUTTON 改码事务原子性 PostgreSQL 验收

### 12.1 #2067 并发保护源码核验

以 Backend main `78db70406a54efcb571b142bb27eb1b10940adc3` 为基线，复核 `OnevueMenuServiceImpl`、`PermissionServiceImpl`、`RoleServiceImpl`、`RoleRepositoty`、`OnevueMenuRepository` 与 System Controller：

- 菜单树写入、权限目录改码/删除、角色权限替换均先调用同一个 `pg_advisory_xact_lock(7319472051842)` 事务级锁。
- 锁顺序统一为菜单树锁 -> 角色行 -> 权限行；RoleServiceImpl 的角色权限替换也在锁定角色前取得菜单树锁。
- `countPermissionCodeReferences` 不按角色 status 或 is_deleted 过滤，防止停用/软删除角色恢复后重新获得旧权限码。
- GLOBAL 菜单来源检查覆盖 GLOBAL 角色与所有 TENANT 角色；TENANT 菜单来源检查只覆盖所属租户 TENANT 角色。
- 普通 BUTTON 新增/改码拒绝复用其他 BUTTON 已映射权限码或已有角色授权权限码；改码/改父级/改类型时检查旧编码角色引用。
- `MenuController.save` 有响应式事务，菜单更新、旧 MENU_BUTTON 来源停用、新权限目录创建、新来源登记在同一事务内。
- 管理端 `MenuPage.tsx` 仍提供 permission 输入字段，故最终拒绝规则必须由 Backend 可靠执行；当前服务端已做引用保护。

### 12.2 新增回归测试

Backend Draft PR #2559：
- Branch `test/authz-button-code-change-atomicity-20261224`
- Head `7311f7a26aaa379b71ee9cb9b26fab6bc226643e`
- 在真实 PostgreSQL `MenuControllerSavePostgresIT` 中先创建 BUTTON 和旧 ACTIVE 来源，再注入仅对新权限码来源登记失败的 PostgreSQL trigger。
- 通过真实 Controller 更新 BUTTON 权限编码，验证失败后事务回滚：旧菜单编码不变、旧来源仍 ACTIVE、新权限目录不存在、新来源不存在。
- 使用真实 R2DBC Repository、菜单业务服务、权限同步适配器和 Controller 事务代理；仅将角色引用计数隔离为 0，聚焦事务原子性。

### 12.3 CI / 验收

- PR #2559 exact-head Run #15212 / ID `51423955204`，head `7311f7a26aaa379b71ee9cb9b26fab6bc226643e`。
- Unit、Alert smoke、PostgreSQL、Linux Java 25 四个 Jobs 当前 QUEUED。
- Architecture/source guard Job `158899375558` completed/failure，但 steps 无法读取、logs 返回 BlobNotFound，标记 `NOT_VERIFIED`，不是源码失败证据。
- 本地 `LOCAL_NOT_RUN`；PR #2559 Draft，不合并、不部署，PEP OFF。
- PR #2558 后续已合并，merge commit `0adc035f5c30c969aef7d478393c9cc3c3ce9a29`；因此本节此前将其标记为 Draft/pending 的描述仅代表当时快照，不再是当前状态。其分支在合并后另有一个未进入 main 的测试提交 `62077b94c4f1d4427fa54d99b0b9dc90e4c47cff`，该测试已从当前 main 单独迁移到 Draft PR #2560。
- PR #2557 Run #15206 的真实 Linux Job 已执行：Docker pull retry 检查成功；ARM64 容器内 Linux Java 25 compile/check 步骤失败。Job steps 可读取，但完整 logs 返回 BlobNotFound，故确认该步骤失败、根因 `NOT_VERIFIED`；不能归因为源码或 Docker pull。其他 Unit/PostgreSQL/Alert jobs 仍 QUEUED。
- PR #2559 Run #15212 的 Unit/PostgreSQL/Alert/Linux Java 25 jobs 仍 QUEUED，Architecture/source guard 无可读 steps/logs，`NOT_VERIFIED`。
- 新建 PR #2560（head `09b2399460128fa8df895a32c2dc50518cc272cc`），补充已软删除权限目录不得重新激活 MANUAL 来源的事务回滚测试；exact-head CI 尚未返回 Run。


### 12.4 PR #2560 exact-head CI

- Backend Draft PR #2560 head `09b2399460128fa8df895a32c2dc50518cc272cc`，Run #15215 / ID `51424680277`。
- Linux Java 25 Job `158901849692` 已分配 Runner：checkout、Docker Desktop preparation、bounded image-pull retry 均 SUCCESS；ARM64 容器内 compile/check 正在执行。
- Unit、PostgreSQL、Alert Jobs QUEUED；Architecture/source guard Job `158901850634` completed/failure，但无可读 steps/logs，标记 NOT_VERIFIED。
- 该 Run 仍在进行，当前不能宣称 PR #2560 测试通过。


### 12.5 PR #2560 Linux Job 根因确认与 PR #2561 修复

Backend PR #2560 exact-head Run #15215 / `51424680277`，Linux Job `158901849692`：
- 真实 Runner：`onevue-mac-webflux-2`，macOS ARM64 host；Docker Linux container architecture `aarch64`。
- Java：Eclipse Temurin `25.0.5.1`。
- Docker pull retry regression：瞬态匿名 token EOF 两次后第三次成功；确定性权限错误一次失败；测试 PASS。
- Authorization source inventory：40 tests，40 pass，0 fail。
- Auth-version Outbox guard：5 tests，5 pass，0 fail；architecture guard扫描 1453 个生产 Java 文件 / 13 个 module roots，源码检查 PASS。
- 随后诊断脚本执行 `git rev-parse HEAD`，容器镜像未安装 Git，shell 输出 `git: command not found`，退出码 127。Maven clean test-compile 尚未执行。因此该 Run 不构成 Maven 编译失败证据，真实失败根因是验收脚本容器依赖错误。
- 诊断附件上传又遇到 GitHub Actions artifact storage quota exhausted；工作流已有 `continue-on-error: true`，附件失败不会覆盖 compile step 结果，但当前没有 artifact 可下载。

修复 Draft PR #2561：
- Head `a9353d8d1e577af5cfb6b8c791250869becab64c`，base main `0adc035f5c30c969aef7d478393c9cc3c3ce9a29`。
- 在 macOS host 执行 `git rev-parse HEAD`，通过 Docker `ONEVUE_CHECKOUT_SHA` 环境变量传入容器；容器只校验并打印 SHA，不再依赖 Git。
- 保留 common-tool 源文件存在性检查、Java 文件清单和 `./mvnw -B -ntp clean -DskipTests test-compile`。
- Exact-head Run #15216 / `51425142873` 已创建，当前 QUEUED；Jobs：PostgreSQL、Unit、Linux Java 25、Alert security smoke 均 QUEUED；Architecture/source guard completed/failure 但尚无可读执行证据（NOT_VERIFIED）。
- 本地 LOCAL_NOT_RUN；PR #2561 Draft，不合并、不部署，PEP OFF。


### 12.6 PR #2559 base 对齐

- PR #2559 的 base 已从历史 SHA `78db70406a54efcb571b142bb27eb1b10940adc3` 更新到最新 main `0adc035f5c30c969aef7d478393c9cc3c3ce9a29`。
- 比较确认仅保留 `MenuControllerSavePostgresIT.java` 中新增的 75 行 BUTTON 改码失败事务回滚测试，没有携带旧分支其他改动。
- GitHub 重新计算后 mergeable=true；Run #15212 `51423955204` 仍 QUEUED，未获得真实测试结果。


### 12.7 PR #2557 合并状态纠正及本轮 CI 刷新（2026-12-24）

- 重新读取 GitHub Pull Request API 后确认：Backend PR #2557 已于 2026-12-23 合并，`merged_at=2026-12-23T19:54:10Z`，merge commit `7b2019b83073c216b68958d56cc98ddc407f7544`。因此本节及历史章节中“PR #2557 Draft / 尚待合并”的描述均为历史状态，不代表当前状态；后续应以 GitHub merged 状态为准。
- Backend main 当前 SHA `0adc035f5c30c969aef7d478393c9cc3c3ce9a29`；Admin `eeb394a7570711a706bfefb32c42166d7877da96`；Mobile `ee35b924b5fe4a81a657618eb195369614233787`；Ops `c79f9790a2edf76ad056f008d64380ea800ade4e`；Code History `89d82713c51d85f36213307988fe4e0d77d2cfeb`。
- PR #2561 exact-head Run #15216 / `51425142873` 当前 QUEUED。Linux Java 25、Unit、PostgreSQL、Alert Jobs 均 QUEUED；Architecture/source guard 已显示 completed/failure，但 Steps=[]、logs BlobNotFound，故 NOT_VERIFIED。没有可确认的 Maven test-compile 结果。
- PR #2559 Run #15212 / `51423955204` 的 Unit、PostgreSQL、Alert、Linux Java 25 Jobs 仍 QUEUED；Architecture/source guard 无可读 Steps/logs，NOT_VERIFIED。
- PR #2560 Run #15215 的 Linux Job 真实根因仍为容器缺 Git 导致诊断命令 exit 127；PR #2561 已修复此脚本依赖，等待 exact-head CI。
- 本地验收仍 LOCAL_NOT_RUN。PR #2559/#2560/#2561 保持 Draft；不合并、不部署；PEP OFF。


### 12.8 GitHub Actions Runner 分配状态精确核验

通过 GitHub Actions REST jobs 原始响应再次检查 Run #15216（#2561）、#15212（#2559）、#15215（#2560）和 #15206（#2557）：
- #2561 Run #15216：Linux Java 25、Unit、PostgreSQL、Alert 四个 Job 均 `runner_id=0`、`runner_name=""`、`steps=[]`、QUEUED；Architecture/source guard 虽显示 completed/failure，但同样 `runner_id=0`、`steps=[]`，logs BlobNotFound。该 failure 不构成 guard 脚本执行失败证据。
- #2559 Run #15212：四个测试 Job 均 `runner_id=0`、`steps=[]`、QUEUED；Architecture/source guard completed/failure但 `runner_id=0`、`steps=[]`。
- #2560 Run #15215：Linux Job 确实分配 Runner ID 22（`onevue-mac-webflux-2`）并执行 8 steps，故其容器内缺Git、exit 127 是真实脚本执行故障；Unit/PostgreSQL/Alert仍 `runner_id=0`、`steps=[]`；Architecture/source guard同样未分配Runner。
- #2557 Run #15206：Linux Job真实Runner ID 22执行8 steps；Unit/PostgreSQL/Alert仍 `runner_id=0`、`steps=[]`；Architecture/source guard未分配Runner。
- 因此不能概括为“所有Runner离线”；当前可证事实是部分 Job 被真实Runner执行，其他 Job 没有分配Runner。Architecture/source guard的completed/failure是无Runner/无steps状态，不得记为源码guard失败。


### 12.12 Backend main 前进、权限回归测试落主线与 CI 修复 PR 基线更新

- Backend main 最新 SHA：`bdbd414619814a8f35126ed2302c2f1588e3a3d3`。main 相对 `0adc035f5c30c969aef7d478393c9cc3c3ce9a29` 增加 5 个祖先提交，当前树实际包含两项回归测试：
  - `MenuControllerSavePostgresIT.controllerButtonPermissionChangeRollsBackWhenNewSourceRegistrationFails()`：真实 Controller + PostgreSQL trigger 注入来源登记失败，验证 BUTTON 改码、旧来源、新目录/新来源处于同一事务并回滚。
  - `PermissionServiceImplTransactionalProxyTest.permissionEditDoesNotReactivateManualSourceForSoftDeletedDirectory()`：软删除目录编辑不能重新激活 MANUAL 来源，验证事务 rollback、不 commit。
- PR #2559 GitHub 元数据是 closed、merged=false；不能将其 PR 状态记为 merged。但其测试提交 `698fa7938c3f7e13271269ac897033a26a659b05` 与 DTO 修正 `7311f7a26aaa379b71ee9cb9b26fab6bc226643e` 位于 main 祖先链，且目标测试确实存在于 main 文件中。PR #2560 于 `2026-12-23T20:08:34Z` merged，merge commit 为 Backend main `bdbd414...`。
- PR #2561 已 retarget base 到 Backend main `bdbd414...`，head `a9353d8d1e577af5cfb6b8c791250869becab64c`，Draft；raw PR API mergeable=true/mergeable_state=unstable。Exact-head Run #15216 `51425142873` 的 PostgreSQL、Unit、Linux Java25、Alert Jobs 仍 runner_id=0/steps=[]/QUEUED；Architecture guard runner_id=0/steps=[]/logs不可读，NOT_VERIFIED。Maven clean test-compile 尚无真实执行证据，LOCAL_NOT_RUN。
- Admin PR #654 仍 Draft，head `375a8548b8144c22037ebcfdda2528f10de07bd5`。Run #51426791910 的 Admin unit、changed-page、typecheck/build Jobs completed/failure，但全部 runner_id=0/steps=[]；不能标记源码失败或通过。菜单审计 CLI 的本地验收 LOCAL_NOT_RUN。
- Admin Issue #544 已记录：MenuPage 的 10 个 BUTTON→MENU 映射 menuId 仍为 null；需要有 `system:audit:menu` 权限的当前开发环境会话导出真实快照，再人工核对 route→MENU.component。没有自动猜测或写入权限数据。
- Code History PR #80 已由 GitHub 标记 merged，merge commit `0763585b147f0ca123cdfcf59803e38206271652`；本节通过新 PR 继续记录，不重开已合并 PR。


### 12.13 Backend PR #2562：角色并发测试改用真实共享 advisory lock

- 静态复核生产路径：`OnevueMenuServiceImpl.saveInternal/delete` 与 `RoleServiceImpl` 角色授权/成员变更入口都调用真实 `OnevueMenuRepository.acquireMenuTreeWriteLock()`，SQL 为 `pg_advisory_xact_lock(7319472051842)`。
- 发现 `RolePermissionMembershipRacePostgresIT` 中三个 RoleService 并发场景此前使用 `menuRepositoryMock()`，把该锁直接短路为 `Mono.just(true)`；这些测试虽真实覆盖角色行锁、revision 和 Outbox，但没有覆盖角色入口实际取得共享 advisory lock。
- 新 Draft PR #2562：`https://github.com/jake1012wj/onevue-webflux/pull/2562`，head `4f71a843f38232ea03c42e8965fc9925583ae581`，base Backend main `bdbd414619814a8f35126ed2302c2f1588e3a3d3`。三个并发场景改用真实 R2DBC `OnevueMenuRepository`；新增等待器精确观察 `pg_stat_activity.wait_event_type='Lock' AND wait_event='advisory'`，避免把普通行锁等待误判为菜单树 advisory lock。其他需要模拟菜单可见性查询的测试继续使用 mock。
- PR 创建后暂未发现 exact-head workflow run；本地 LOCAL_NOT_RUN，PostgreSQL IT 未执行，不得标记通过。Draft，不合并、不部署，PEP OFF。


### 12.15 2026-12-24 最新复核：PR #2561 / #2562 exact-head 验收状态与测试断言校正

- 五仓最新提交复核：Backend `dbe8ac4edd65917d8fb3b566a676e50f409e76a5`；Admin `eeb394a7570711a706bfefb32c42166d7877da96`；Mobile `ee35b924b5fe4a81a657618eb195369614233787`；Ops `c79f9790a2edf76ad056f008d64380ea800ade4e`；Code History `0763585b147f0ca123cdfcf59803e38206271652`。Backend main 的最新提交仍为 `bdbd414...`。
- PR #2561 head `64d2357b2ce1d92b7aabff4c372f6c3d594a7dc0` 的 Run #15220 / `51428339101` 仍为 pending；再次读取 Jobs 返回空数组，尚无 Runner 分配或 Java25/Maven test-compile 执行证据，NOT_VERIFIED。
- PR #2562 初始 Run #15218 / `51427918518`：PostgreSQL、Unit、Alert、Linux Java25 Jobs 均 queued，runner_id=0、steps=null；Architecture/source guard 显示 completed/failure，但无 steps/logs，NOT_VERIFIED。不能将其解释为源码失败。
- 对 PR #2562 的源码做了额外精确复核并提交断言语义修正：真实菜单仓储会在角色行锁前获取 advisory lock，因此使用真实仓储的角色竞争用例必须断言 `wait_event='advisory'`，不能将其写成“角色行锁等待”。已修正真实锁等待用例的描述，并将最后一个真实菜单仓储角色授权竞争场景从宽泛的 `awaitDatabaseLock` 改为精确的 `awaitAdvisoryLock`；仍使用菜单仓储 mock 的测试保留普通角色行锁等待断言。
- PR #2562 最新 head 为 `b665eac8891d9e961216fc94300395b3f2be7509`，新增提交 `test(authz): describe advisory lock waits precisely`。GitHub 未返回该新提交对应的 pull_request workflow run；本地 LOCAL_NOT_RUN，故所有测试仍 NOT_VERIFIED。PR 保持 Draft，不合并、不部署；PEP OFF。
- 本轮没有改变五仓 main，也没有合并任何 Draft PR。

### 12.14 Backend PR #2561 基线重建与宿主 SHA 校验

- PR #2561 先将 base retarget 到 Backend main `bdbd414619814a8f35126ed2302c2f1588e3a3d3`，随后发现 head 分支仍落后 main 5 个提交。为避免保留旧基线，已基于当前 main tree 重建该分支为单提交；compare main...branch 为 ahead 1 / behind 0，仅修改 `scripts/acceptance/run-linux-java25-container.sh`。
- 新提交 `360dd913859f9001bc8be759fbcec4ba9e4783e4`：宿主读取 `git rev-parse HEAD` 后校验必须为 40 位小写十六进制 SHA，再通过 `ONEVUE_CHECKOUT_SHA` 传入 Temurin 容器；容器只校验非空并打印，不调用 Git。
- 新 exact-head Run #15220 / `51428339101` 当前 pending，Jobs 尚未生成；旧 head `1654d6a4021942c9b22cbdd3c9722fa06159b6bb` 的 Run `51428218369` 已 cancelled，不作为验收。仍 LOCAL_NOT_RUN，Draft，不合并、不部署。


### 12.16 Backend main 前进后的分支重建与 CI PR 重新创建

- 最新 Backend main 已前进至 `dbe8ac4edd65917d8fb3b566a676e50f409e76a5`；该提交包含 BUTTON 改码事务回滚与软删除 MANUAL source 不复活测试。之前以 `bdbd414...` 为基线的 #2561/#2562 分支分别落后 main 2 个提交。
- #2562 分支已基于最新 main 重建为单提交，最新 head `4f71a843f38232ea03c42e8965fc9925583ae581`；compare main...branch 为 ahead 1 / behind 0。PR #2562 保持 Open/Draft/mergeable=true。新 exact-head Run #15223 / `51429229424` 当前 pending，Jobs 尚未生成；LOCAL_NOT_RUN，NOT_VERIFIED。
- 原 #2561 在分支 force-recreate 后 GitHub 拒绝 reopen（API 422：branch was force-pushed or recreated），因此原 PR #2561 维持 Closed/merged=false；没有把它标成 merged。修复分支已基于最新 main 重建为单提交 `64d2357b2ce1d92b7aabff4c372f6c3d594a7dc0`，compare ahead 1 / behind 0，并以新 Draft PR #2563 重新提交：`https://github.com/jake1012wj/onevue-webflux/pull/2563`。PR #2563 Open/Draft/mergeable=true，exact-head pull_request workflow run 尚未返回，NOT_VERIFIED。
- #2561/#2562 的旧 base 和旧 head 的 Run 不可作为重建后 head 的验收证据。两条 PR 均未合并、未部署；PEP OFF。

### 12.17 Backend PR #2562 跨菜单/角色写入口 PostgreSQL 并发测试补充（2026-12-24）

- Backend PR #2562 最新 head：`68a8da66670b5f917cc0baa8d98ec48267b8ef3e`；compare main...branch 当前 ahead 3 / behind 0，单一变更文件为 `RolePermissionMembershipRacePostgresIT.java`。PR 保持 Open/Draft/mergeable=true。
- 新增 `menuDeletionAndRoleMembershipAssignmentWaitOnTheSameAdvisoryLock()`：真实 `OnevueMenuServiceImpl.delete` 在 PostgreSQL DELETE trigger 内暂停并持有事务级菜单树 advisory lock；另一个事务通过真实 `RoleServiceImpl.assignUsers` 进入角色成员授权；测试精确观察后者在 `pg_stat_activity` 中等待 `wait_event_type='Lock' AND wait_event='advisory'`。释放菜单删除事务后，验证菜单删除、成员关系新增、用户 auth_version 递增及真实 Outbox 事件均完成。
- 测试使用同一真实 R2DBC ConnectionPool、真实 `OnevueMenuRepository`、真实 `RoleRepositoty`、真实服务实现及 TransactionInterceptor；仅权限可见性仓储保留 mock。Fixture 增加对应菜单表并显式使用测试 schema。
- 最新 exact-head Run #15226 / `51429791304` 已创建，状态 pending，Jobs 尚未生成。旧 Run #15223 / `51429229424` 属于前一 head，Jobs 为空，不作为新 head 验收。LOCAL_NOT_RUN，新增 PostgreSQL IT 尚未执行，NOT_VERIFIED。
- 同时刷新 PR #2563 Run #15224 / `51429328641`：Unit Job 已真实分配 Runner 并进入 `Run unit tests` step；Administrative division import regression tests、Maven module verification、Runner diagnostics、Java setup steps 已完成成功。PostgreSQL、Alert、Linux Java25 Jobs 仍 queued 且 steps=null。Architecture/source guards 显示 completed/failure，但没有 steps/logs，不能归因源码失败。Unit Job 尚未结束，不能提前统计测试通过数或宣称通过。
- PR #2563 当前仍 Open/Draft/mergeable=true，head `64d2357b2ce1d92b7aabff4c372f6c3d594a7dc0`；本地 LOCAL_NOT_RUN。PR #2562/#2563 均不合并、不部署，PEP OFF。


### 12.18 五仓 main 与 Admin 审计快照工具合并状态复核（2026-12-24）

- 五仓 main 通过 GitHub branches API 刷新：Backend `dbe8ac4edd65917d8fb3b566a676e50f409e76a5`；Admin `375a8548b8144c22037ebcfdda2528f10de07bd5`；Mobile `ee35b924b5fe4a81a657618eb195369614233787`；Ops `c79f9790a2edf76ad056f008d64380ea800ade4e`；Code History `0763585b147f0ca123cdfcf59803e38206271652`。
- Admin PR #654 已于 `2026-12-23T20:19:32Z` 合并，merge commit 即 Admin main `375a8548...`。合并内容包括安全导出菜单审计快照 CLI、Node 单测、0600 文件权限与拒绝覆盖测试。此前“PR #654 Draft/待合并”均为历史状态，不代表当前状态。
- Admin PR #654 exact-head Run #4056 / `51426791910` 与 Ollama probe Run #280 / `51426791825` 均显示 Jobs completed/failure，但所有 Jobs steps=null、logs_url=null；NOT_VERIFIED，不能据此判定源码失败或通过。当前菜单快照仍需要开发环境中具备 `system:audit:menu` 权限的会话导出，MenuPage 的 10 个 BUTTON→MENU 真实归属尚未核验，不猜测 menuId。
- Mobile PR #1 仍 Open/Draft，head `9513c870eb7d30c1af27289801c5b88d53e6a61a`；Run #1 / `51405356075` 的 TypeScript 与 H5 build Jobs completed/failure，但 steps/logs 不可读，NOT_VERIFIED。Ops PR #138 已合并，merge commit 为 Ops main `c79f9790...`；其 Run #1562 / `51407844476` 的四个 Jobs completed/failure，steps/logs 不可读，NOT_VERIFIED。
- Backend PR #2562 最新 head `68a8da66670b5f917cc0baa8d98ec48267b8ef3e` 已新增真实菜单删除入口与角色成员授权入口的 PostgreSQL advisory-lock 跨入口并发测试；exact-head Run #15226 / `51429791304` pending，Jobs 尚未生成。PR #2563 exact-head Run #15224 / `51429328641` 的 Unit Job 已真实进入执行，其他 PostgreSQL/Alert/Linux Java25 Jobs 仍 queued；Architecture guard 无 steps/logs，NOT_VERIFIED。
- Code History PR #81 当前 head `70ec01aedb9ed557126d60f1d90605a3f61cdec0`，Open/Draft/mergeable=true。本地测试均 LOCAL_NOT_RUN；未合并任何 Draft PR、未部署；PEP OFF、Vben PAUSED。


### 12.19 Backend PR #2563 Unit Job 真实执行结果（2026-12-24）

- Run #15224 / `51429328641`，head `64d2357b2ce1d92b7aabff4c372f6c3d594a7dc0`，Unit Job ID `158917803306`，真实 Runner `onevue-mac-webflux-2`（机器 `Daveys-Mac-mini`），Temurin Java `25.0.5`。
- workflow 命令：`set -o pipefail; ./mvnw -B -ntp test 2>&1 | tee unit-tests.log`。Job conclusion success，Maven 日志有 `BUILD SUCCESS`；单测汇总 `TOTAL: tests=4101 failures=0 errors=0 skipped=5`。OneVue model Agent tests 与 WAL retention regression 也各自完成成功。该证据仅覆盖 Unit Job，不代表 PR 全部 CI 通过。
- `unit-test-diagnostics` artifact 上传因 GitHub Actions artifact storage quota exhausted 失败；上传步骤的失败不覆盖已成功的 Unit Job，但没有 artifact 可供下载，当前直接 Job log 已保留完整汇总。
- 同一 Run 的 PostgreSQL integration、Alert smoke、Linux Java25 Jobs仍 queued/steps=null；Architecture/source guard 显示 completed/failure，但 steps/logs 均 null，NOT_VERIFIED。PR #2563 仍 Open/Draft，不合并、不部署。
- PR #2562 新增跨入口测试的 exact-head Run #15226 / `51429791304` 当前 pending，Jobs 尚未生成；本地 LOCAL_NOT_RUN，新增跨入口 PostgreSQL IT 尚未验收。PEP OFF。


### 12.20 RoleServiceImpl.assignUsers 缺少共享 advisory lock 的生产缺陷修复

- 在为 #2562 添加跨入口真实 PostgreSQL 测试时，重新逐行核对生产代码发现：`RoleServiceImpl.assignUsers()` 虽在 `assignPermissionsAndReportChange()` 的注释中被说明为共享同一菜单树锁，但实际实现直接进入 `requireManagedRoleForUpdate()`，没有先调用 `menuRepository.acquireMenuTreeWriteLock()`。这会使角色成员授权入口绕过菜单树写锁，并与既定锁顺序不一致。
- 已在 Backend PR #2562 中修复：`assignUsers()` 现在先获取真实事务级菜单树 advisory lock，再锁角色行并继续成员替换、revision 递增和 Outbox 写入。没有放宽或移除测试断言。
- 同 PR 新增真实跨入口 PostgreSQL 测试：真实 `OnevueMenuServiceImpl.delete` 通过 DELETE trigger 暂停，真实 `RoleServiceImpl.assignUsers` 从另一事务进入；观察角色授权会话实际等待 `wait_event='advisory'`，并在菜单删除提交后验证成员关系、auth_version 和 Outbox。
- PR #2562 最新 head `ceabf40eff60cdf54d790ffa20e9ea39343a7838`，compare main...branch ahead 4 / behind 0；exact-head Run #15227 / `51430398576` pending，Jobs 尚未生成。新增生产修复和 PostgreSQL IT 尚无执行证据，LOCAL_NOT_RUN / NOT_VERIFIED。
- PR #2563 Run #15224 Unit Job 已由真实 Runner `onevue-mac-webflux-2` 执行成功：命令 `./mvnw -B -ntp test`，Java 25.0.5，Maven BUILD SUCCESS，Surefire 4101 tests / 0 failures / 0 errors / 5 skipped；Agent tests 和 WAL retention regression 成功。该结果不覆盖 PostgreSQL、Alert、Linux Java25 Jobs；artifact 上传因 storage quota exhausted 失败。
- 两个 Backend PR 继续保持 Draft，不合并、不部署；PEP OFF。


### 12.21 跨入口测试 Outbox 断言按实际受影响成员修正（2026-12-24）

- 对 PR #2562 的跨入口场景进行事务后置状态复核：成员替换从原成员 101 改为成员 102，`changed` 集合包含被移除与新增的两个用户，因此真实 Outbox 应写入 2 条记录，而不是 1 条。
- 已修正测试：分别断言 user 101 与 user 102 的 `auth_version` 均从 1 递增至 2，并断言 `ROLE_MEMBERSHIP / role:51` Outbox 行数为 2；没有改变生产行为或弱化断言。
- PR #2562 最新 head `1dcd8b19b377b6bc232de57effb6a80bc4893a62`，compare main...branch ahead 5 / behind 0。exact-head Run #15228 / `51430587037` queued，Jobs 尚未生成。前一 head Run #15227 pending、Run #15226 cancelled，均不能作为当前 head 验收。
- PR #2563 Run #15224 Unit Job 的独立证据仍有效（其自身 head 未变）：`./mvnw -B -ntp test`，Java 25.0.5，4101 tests / 0 failures / 0 errors / 5 skipped，BUILD SUCCESS；其他 PostgreSQL/Alert/Linux Java25 Jobs仍 queued，整个 Run 尚未通过。
- LOCAL_NOT_RUN；PR #2562/#2563 继续 Draft，不合并、不部署；PEP OFF。


### 12.22 用户侧角色分配入口也必须获取菜单树共享锁（2026-12-24）

- 在 PR #2562 修复 `RoleServiceImpl.assignUsers()` 后，进一步沿 Admin API 调用链审查 `AdminServiceImpl.assignRoles()`（`PUT /system/user/{id}/roles`），发现其直接查询/锁定角色并修改 `onevue_user_role`，原实现同样没有先获取菜单树 advisory lock。这是另一条真实角色成员关系写入路径，若不修复会绕过角色侧锁治理。
- 已在 Backend PR #2562 修复：`AdminServiceImpl` 注入必需的 `OnevueMenuRepository`，`assignRoles()` 在读取租户/成员和角色集合之前先获取同一事务级 `pg_advisory_xact_lock(7319472051842)`；仓储未装配时应用启动失败，不能静默跳过锁。普通 AdminService 隔离测试提供显式 mock；真实 Outbox 集成测试配置提供真实 R2DBC repository。
- 新增 `AdminServiceRealOutboxAtomicPostgresIT.userRoleAssignmentWaitsForSharedMenuAuthorizationAdvisoryLock()`：一个真实 PostgreSQL 事务持有 advisory lock，另一个真实 AdminService.assignRoles 事务必须在 `pg_stat_activity` 中显示 `wait_event_type='Lock' AND wait_event='advisory'`；释放锁后再验证用户角色关联、auth_version 与 USER_ROLE_ASSIGNMENT Outbox。
- PR #2562 同时保留角色侧真实菜单删除与角色成员分配竞争测试；现在两种方向的成员写入口都必须使用同一锁。PR head `e63381531564725fd8650b5ca7bc3aa672316b7f`，compare main...branch ahead 9 / behind 0；Run #15232 / `51431475420` pending，Jobs 尚未生成。新增 PostgreSQL IT 均 LOCAL_NOT_RUN / NOT_VERIFIED。
- PR #2562 保持 Open/Draft，不合并、不部署；PEP OFF。Code History PR #81 仍 Draft。


### 12.23 AdminService.assignRoles 共享锁顺序与真实 PostgreSQL 等待测试完善

- 对用户侧角色分配入口的锁顺序再次复核：`AdminServiceImpl.assignRoles()` 先验证当前租户成员和目标用户，再获取菜单树 advisory lock，之后才读取 `onevue_user_role` 快照并锁定角色。这样既避免未通过用户/租户校验的请求无谓争抢全局授权锁，也保证所有角色关系读取/写入都发生在共享锁之后。
- AdminServiceImpl 的 `OnevueMenuRepository` 为必需依赖；未装配时 Spring 启动失败。隔离测试配置提供显式 mock，真实 Outbox PostgreSQL IT 使用基于 appConnectionFactory 的真实 R2DBC repository。
- 新增真实等待验收 `AdminServiceRealOutboxAtomicPostgresIT.userRoleAssignmentWaitsForSharedMenuAuthorizationAdvisoryLock()`：持锁事务设置唯一 application_name 并持有 `pg_advisory_xact_lock(7319472051842)`；另一个事务执行真实 `AdminService.assignRoles`，测试轮询 `pg_stat_activity` 精确检查 `wait_event_type='Lock' AND wait_event='advisory'`，释放后核验用户角色关系、auth_version 与 Outbox。
- Backend PR #2562 最新 head `c90f74e85f2390e6fa95100d729f2b98f0add403`，compare main...branch ahead 10 / behind 0。Run #15233 / `51431881172` pending，Jobs 尚未生成；新测试和生产修改 LOCAL_NOT_RUN / NOT_VERIFIED。PR 仍 Open/Draft，不合并、不部署；PEP OFF。


### 12.24 Backend PR #2562 当前 head 与验收触发状态（2026-12-24）

- Backend PR #2562 当前 head 更新为 `fd7c2f0adeef3936edec51227aadaf0760105fab`，compare main...branch ahead 11 / behind 0；改动仍集中于 RoleServiceImpl、AdminServiceImpl 和两组真实 PostgreSQL 并发验收测试。
- `AdminServiceImpl.assignRoles()` 的锁顺序已最终调整为：先校验当前租户成员和目标用户，再获取必需的菜单树 advisory lock，然后才读取 `onevue_user_role` 快照并锁定角色。方法 Javadoc 补齐作者和 since 日期。未验证的请求不会先争抢全局授权锁。
- 新增用户侧真实 PostgreSQL IT 使用 holder transaction 先持有 `pg_advisory_xact_lock(7319472051842)`，waiter transaction 执行真实 `AdminService.assignRoles`，精确观察 `pg_stat_activity.wait_event_type='Lock' AND wait_event='advisory'`，释放后验证关联、auth_version 和 Outbox。
- 前一 head `c90f74e85f2390e6fa95100d729f2b98f0add403` 的 Run #15233 / `51431881172` 仍 pending 且 jobs 为空；当前 head `fd7c2f0...` 尚未出现 exact-head workflow run。所有新增 PostgreSQL IT LOCAL_NOT_RUN / NOT_VERIFIED。PR 保持 Draft，不合并、不部署；PEP OFF。


### 12.25 Backend PR #2562 exact-head CI 排队更新（2026-12-24）

- Backend PR #2562 当前 head `fd7c2f0adeef3936edec51227aadaf0760105fab`，exact-head Run #15234 / `51432071175` 已创建，状态 pending，但 GitHub Jobs API 返回空数组；没有 Runner 分配、步骤、测试数量或退出码证据。
- Run #15233 / `51431881172` 属于前一 head `c90f74e85f2390e6fa95100d729f2b98f0add403`，已 cancelled，不可用作当前 head 验收。PR 当前仍 Open/Draft/mergeable=true。
- 本轮最终涉及两个生产写入口：`RoleServiceImpl.assignUsers()` 与 `AdminServiceImpl.assignRoles()` 均先获取相同事务级菜单树 advisory lock，再读取/锁定角色并写成员关系及撤权 Outbox；新增角色侧真实菜单删除竞争 IT 与用户侧真实 AdminService advisory-wait IT。两者均 LOCAL_NOT_RUN / NOT_VERIFIED。
- 五仓 main 刷新仍为 Backend `dbe8ac4edd65917d8fb3b566a676e50f409e76a5`、Admin `375a8548b8144c22037ebcfdda2528f10de07bd5`、Mobile `ee35b924b5fe4a81a657618eb195369614233787`、Ops `c79f9790a2edf76ad056f008d64380ea800ade4e`、Code History `0763585b147f0ca123cdfcf59803e38206271652`。
- 不合并 Draft，不部署；PEP OFF、Vben PAUSED。


### 12.26 角色成员关系写入口全量静态盘点（2026-12-24）

- 对 Backend main 的相关生产实现进行静态调用链盘点，范围包括 `AdminServiceImpl`、`RoleServiceImpl`、`RoleRepositoty`、`UserServiceImpl`、`PermissionServiceImpl`、`OnevueMenuServiceImpl`、`AuthServiceImpl` 和 `AuthVersionOutboxProducer`。
- 发现的 legacy `onevue_user_role` 生产写入口收敛为两处：
  1. `AdminServiceImpl.replaceRoles()` 的 DELETE/INSERT helper，仅由 `AdminServiceImpl.assignRoles()` 调用；该入口已在 Backend PR #2562 中改为先校验租户成员/目标用户，再取得菜单树 advisory lock，之后才读取旧关联、锁角色和替换关联。
  2. `RoleRepositoty.deleteRoleUsers()/insertRoleUser()` 仅由 `RoleServiceImpl.assignUsers()` 调用；该入口已在 Backend PR #2562 中先取得同一 advisory lock，再锁角色并替换成员。
- `AdminServiceImpl.assignRoleUsers()` 不直接写表，而是委托 `RoleService.assignUsers()`；已由角色侧真实 PostgreSQL 并发测试覆盖。相关 UserServiceImpl、PermissionServiceImpl、OnevueMenuServiceImpl、AuthServiceImpl 未发现额外直接写入 `onevue_user_role` 的路径。
- 该结果是对当前仓库可见 Java 服务调用链的静态盘点，不等于数据库触发器、脚本、未来新写入口或所有运行时路径的动态证明。新增两组 PostgreSQL advisory-wait IT 仍 LOCAL_NOT_RUN / NOT_VERIFIED，必须等待 CI 的真实 PostgreSQL Job。
- Backend PR #2562 head `fd7c2f0adeef3936edec51227aadaf0760105fab`；Run #15234 / `51432071175` pending，Jobs API 空数组。PR Draft，不合并、不部署；PEP OFF。


### 12.27 Backend PR #2562 关闭后的恢复与主线状态校正（2026-12-24）

- Backend main 前进到 `e19b4fdece06275734523ecc25bae267b587ad15`。原 PR #2562 已 closed 且 `merged=false`，原分支相对当前 main ahead 10 / behind 2；原 Run #15234 仍 pending 且 Jobs API 为空，不作为验收证据。
- Backend main commit `44a80a47b739ff0e0c669f95bd6d7597cb64882b` 已独立吸收 `RoleServiceImpl.assignUsers()` 的菜单树 advisory lock 修复；不重复提交该生产修改。
- 已从最新 Backend main 新建 Draft PR #2564：`https://github.com/jake1012wj/onevue-webflux/pull/2564`，head `344b2a896e0f60d22aae731d4065bd348c57098b`，base `e19b4fdece06275734523ecc25bae267b587ad15`，ahead 4 / behind 0。内容恢复尚未进入 main 的 `AdminServiceImpl.assignRoles()` 共享锁修复、用户侧真实 PostgreSQL advisory-wait IT、角色菜单删除竞争 IT及隔离测试配置。
- PR #2564 exact-head Run #15236 / `51433610055` 已创建，Linux Java25、PostgreSQL integration、Unit、Architecture/authz guards、Alert smoke 五个Jobs均 queued；没有 Runner、steps、测试数量或退出码证据。本地 LOCAL_NOT_RUN，新增 PostgreSQL IT NOT_VERIFIED。
- Backend Issue #2067 与 Ops Issue #132 已同步 PR #2564 恢复情况。Code History PR #81 已合并，当前 Code History main `a5120451524a624af6b5c88555d53c412c63f476`。
- 五仓 main：Backend `e19b4fdece06275734523ecc25bae267b587ad15`；Admin `375a8548b8144c22037ebcfdda2528f10de07bd5`；Mobile `ee35b924b5fe4a81a657618eb195369614233787`；Ops `c79f9790a2edf76ad056f008d64380ea800ade4e`；Code History `a5120451524a624af6b5c88555d53c412c63f476`。
- 不合并 Draft PR，不部署；PEP OFF；Vben PAUSED。


### 12.28 Backend 恢复 PR 再次跟随 main 前进（2026-12-24）

- Backend main 从 `e19b4fdece06275734523ecc25bae267b587ad15` 前进到 `e08bc781a7f168e2b4106aa9e2379a3f6fb0d534`。main commit `e08bc781` 含 `RolePermissionMembershipRacePostgresIT` 的真实 `OnevueMenuRepository`、`awaitAdvisoryLock` 测试基础设施及相关用例修正。
- 旧恢复 PR #2564 因基线落后 2 个提交而被关闭（merged=false），明确由 PR #2565 替代，不合并旧 PR。
- 新建 Draft PR #2565：`https://github.com/jake1012wj/onevue-webflux/pull/2565`；base `e08bc781a7f168e2b4106aa9e2379a3f6fb0d534`，head `b6ce4eb02eb9f09b8946e321c3cb60850759f666`，ahead 7 / behind 0，4 个文件。保留 main 的真实菜单仓储/advisory wait helper，在此基础上补充菜单删除与角色成员授权跨入口并发测试，并恢复 `AdminServiceImpl.assignRoles()` 必需共享锁、用户侧真实 PostgreSQL 测试及测试隔离配置。
- PR #2565 exact-head Run #15238 / `51434669893` 已创建；Linux Java25、Architecture/Authz guards、Alert smoke、Unit、PostgreSQL integration 五个Jobs均 queued，均无 Runner/steps/logs。新增测试 NOT_VERIFIED；本地 LOCAL_NOT_RUN。
- PR #2564 已 closed / merged=false；PR #2565 是唯一当前恢复审查入口。PR #2562 仍 closed / merged=false。
- 五仓 main 最新：Backend `e08bc781a7f168e2b4106aa9e2379a3f6fb0d534`；Admin `375a8548b8144c22037ebcfdda2528f10de07bd5`；Mobile `ee35b924b5fe4a81a657618eb195369614233787`；Ops `c79f9790a2edf76ad056f008d64380ea800ade4e`；Code History `a5120451524a624af6b5c88555d53c412c63f476`。
- 不合并 Draft PR，不部署；PEP OFF；Vben PAUSED。


- PR #2565 Run #15238 的 Architecture/Authz guard Job（ID `158936262115`）显示 completed/failure，但 steps API 返回空数组，下载 Job logs 返回 `BlobNotFound`；因此只能标记 NOT_VERIFIED，不能归因源码失败。Linux Java25、PostgreSQL、Unit、Alert smoke 仍 queued。

### 12.29 New RBAC USER subject 生命周期审计纠正（2026-12-24）

- Backend main `e08bc781a7f168e2b4106aa9e2379a3f6fb0d534` 的当前实现已不再符合旧审计中“createUser 未初始化主体 revision”的结论。
- `AdminServiceImpl.createUser()` 在主 PostgreSQL 事务中完成用户创建、成员 INSERT 行数校验、USER_CREATED subject revision + V313 Outbox、员工档案、资料和密码历史；`R2dbcNewRbacSubjectRevisionWriter` 要求加入既有事务，revision UPSERT 与 outbox insert 同事务。
- `AdminServiceRealOutboxAtomicPostgresIT` 已包含创建成功、Outbox 写入失败整体回滚、成员 INSERT 被抑制整体回滚三个真实 PostgreSQL 测试。
- `updateUser` 用户全局状态变化覆盖其全部租户 USER 主体；成员角色变化覆盖当前租户主体。`deleteUser` 删除当前租户成员后递增主体 revision、撤销当前租户 New RBAC assignment 并写旧 auth_version Outbox。`saveTenant` 租户状态变化覆盖全部成员（含停用成员）。`AdminServiceTenantLifecyclePostgresIT` 有对应失败回滚和停用租户测试。
- `addMembership` 仅用于 createUser，仍为 `ON CONFLICT DO NOTHING`，不是通用的跨租户加入/停用成员恢复写端口。该通用生命周期能力仍未证明存在。
- `NewRbacSubjectRevisionBackfill` 提供按租户、用户游标分批补齐缺失 revision 的显式服务；文档要求完整扫描结束后再从0核对一次。工具存在及回填 IT 存在不等于全部主体已回填，完成证明仍 NOT_VERIFIED。
- V313 publisher/consumer 尚未接通，PEP OFF。
- Backend Draft 文档校正 PR #2566：`https://github.com/jake1012wj/onevue-webflux/pull/2566`，head `ef17c0b3d6e9a43690f7df82482cae966eb45981`。仅文档，LOCAL_NOT_RUN，不合并。
- PR #2565 Run #15238 / `51434669893` 仍 queued；Linux Java25、PostgreSQL、Unit、Alert smoke queued；Architecture/Authz Job显示 failure但无 steps/logs，NOT_VERIFIED，不归因源码。

- 新建 Backend Issue #2567 跟踪通用用户租户成员关系写端口、停用成员恢复、`OnevueUserTenantRepository` 通用 CRUD 写边界盘点、全量 backfill 完成证明及真实 PostgreSQL 验收；当前没有把尚未证实的旁路调用写成已确认缺陷。


### 12.30 User tenant membership API surface review（2026-12-24）

- Backend main `e08bc781a7f168e2b4106aa9e2379a3f6fb0d534` 的 `UserController` 当前写端点包含 create/import/update/delete/batch-delete/roles/employee-relations 等；未发现已存在用户加入当前租户或恢复停用 membership 的独立 API。
- `AdminServiceImpl.importUsers()` 每行调用 `createUser()`，属于新建用户导入；重复账号只记录行错误，不补加 membership。
- `updateUser()` 只在请求带 memberRole 时更新 `onevue_user_tenant.member_role`，不更改 membership.status；`deleteUser()` 物理删除当前租户 membership。已知在线写矩阵是 create INSERT status=1、update member_role、delete membership。
- 因此跨租户加入和停用成员恢复缺的是业务 API/写路径，不只是测试；Issue #2567 应先定义基于可信 TenantContext 的 API 和权限边界，不接受请求体 tenantId 作为授权范围。
- `OnevueUserTenantRepository` 继承 `ReactiveCrudRepository`，接口边界允许通用 CRUD；具体其他调用方尚未完成全仓盘点，不能误报已发现旁路。
- Backfill `NewRbacSubjectRevisionBackfill` 已有 `AdminServiceTenantLifecyclePostgresIT` 覆盖分页、停用成员/全局停用用户、已有 revision 保留、重复扫描 no-op、REQUIRES_NEW、Outbox 失败回滚、与真实 update/delete 20轮并发；但测试执行证据仍须按 exact SHA 核验。回填没有自动调度/HTTP入口，且无持久化全租户扫描进度/最终完成证明；不能据代码和测试存在推断全部主体已回填。
- Backend 文档 PR #2566 head 更新为 `f51c8bbbd1d98d4406da58e2697cc16d54d0771a`，Draft，仅文档，LOCAL_NOT_RUN。


### 12.31 Exact-head CI refresh（2026-12-24）

- Backend PR #2565 exact-head `b6ce4eb02eb9f09b8946e321c3cb60850759f666` Run #15238 / `51434669893` 仍 queued：Linux Java25、PostgreSQL、Unit、Alert smoke queued；Architecture/Authz guard completed/failure 但 steps/logs 为空，NOT_VERIFIED。未重复触发同一提交重跑。
- Backend PR #2566 文档最新 head `f51c8bbbd1d98d4406da58e2697cc16d54d0771a` Run #15241 / `51436601002` pending，Jobs API 返回空数组；前一 head `6ace144a…` 的 Run #15240 cancelled。文档 PR 本地 LOCAL_NOT_RUN。
- Backend PR #2566 已补 UserController/AdminService 成员写入口矩阵：当前无已存在用户跨租户加入/停用成员恢复 API；CSV import 调用 createUser；updateUser 更新 member_role、不更新 membership.status；deleteUser 物理删除当前租户成员。
- Issue #2567 增补 backfill 证据：已有真实 PG IT 覆盖分页、幂等、REQUIRES_NEW、Outbox失败回滚、update/delete各20轮并发；但无全租户持久化游标/最终完成证明，未执行。


### 12.32 Backend 用户租户成员生命周期 API 实现（2026-12-24）

- Backend Draft PR #2568：`https://github.com/jake1012wj/onevue-webflux/pull/2568`，head `7ef02c03349e6aa62095646efa55d8f177018ab4`，base `9ef1a29979b2165616b60f515a3c7db61f0858cc`，ahead 8 / behind 0，7 files。
- 新增 `POST /system/user/{id}/membership`，tenantId 只来自 TenantContext；不接受请求体 tenantId/memberRole/roleIds；返回 ADDED/REACTIVATED/UNCHANGED。
- 新成员默认为 MEMBER。恢复停用成员时也重置为 MEMBER，清理 legacy `onevue_user_role`，撤销 New RBAC USER 主体下全部 ACTIVE assignment，避免历史授权自动复活。
- 成员关系、旧 auth_version + TENANT_MEMBERSHIP Outbox、New RBAC USER subject revision 和 V313 Outbox 同一主 PostgreSQL 事务。
- 新增真实 PG IT：跨租户加入/重复 no-op、legacy role 清理、New RBAC ACTIVE assignment 撤销、旧 auth Outbox 失败回滚。
- Exact-head Run #15246 / `51439042901` pending，Jobs API 空数组，尚无 Runner/steps/退出码；新增 PG IT NOT_VERIFIED；本地 LOCAL_NOT_RUN。
- Backend PR #2566 已合并并进入 main；Backend PR #2565 closed/merged=false，不称已合并。PEP OFF、不部署、不合并 Draft。

- 后续测试补充了 New RBAC ACTIVE USER role assignment 的真实 fixture，断言成员恢复后 assignment 被撤销为 REVOKED；fixture 清理顺序也覆盖 assignment/grant/definition。最新 Backend PR #2568 head `f2b3112d85ab19d72111f15336a0fe29206d732e`。前一 head `7ef02c...` 的 Run #15246 仍 pending、Jobs API 空；当前 head Check Runs=0、commit status pending，无 exact-head workflow run。不得把旧 head CI 状态视为当前验收。

- Backend PR #2568 进一步新增 `GET /system/user/membership-candidates`，只按完整 username/email 精确匹配，最多20条；排除全局停用/软删除/平台管理员/当前租户 ACTIVE membership，重复 membership 与未知状态 fail-closed。候选 ID 与 mutation response 的 Long ID 以十进制字符串 JSON 序列化。
- Admin Draft PR #655：`https://github.com/jake1012wj/onevue-admin/pull/655`，head `ec8288d725a6b2243e028246822c63b8363c0948`，4 files；新增用户管理页“加入已有用户”弹窗、精确账号/邮箱搜索、候选状态、恢复历史角色撤销确认提示和中英文文案。Run #4058 / `51440571823`：Changed admin page standard、Typecheck/build queued；Unit Job runner_id=0、steps=0、logs_url=null failure，NOT_VERIFIED；本地 LOCAL_NOT_RUN。
- Backend PR #2568 当前 head `f1af58b114d0bb859ad63762abb55bb1d601a63c`；前一 head Run #15256 pending且Jobs API空，当前head Check Runs=0，无exact-head workflow run；PG IT NOT_VERIFIED，本地 LOCAL_NOT_RUN。Backend/Admin PR均Draft，接口联调尚未验收。

- CI 状态再次刷新：Backend #2568 当前 head `f1af58b114d0bb859ad63762abb55bb1d601a63c`，前一 head Run #15256 已 cancelled、Jobs API空；当前head Check Runs=0，无exact-head run。Admin #655 Run #4058 已completed/failure，但三个主Jobs均runner_id=0、steps=0、logs_url=null，NOT_VERIFIED，不归因源码；两个E2E skipped。前后端均LOCAL_NOT_RUN，联调未验收。



### 12.33 成员生命周期 HTTP 安全与 Admin 搜索竞态补齐（2026-12-24）

- Backend PR #2568 最新 head：`b1f65837723757ec823136649005ab75e5e6c942`，base Backend main `9ef1a29979b2165616b60f515a3c7db61f0858cc`，Draft/Open。
- 新增 `UserControllerMembershipHttpSecurityTest`：使用真实 WebFlux HTTP 路由、WebTestClient 与响应式方法安全，覆盖成员候选 GET 和成员加入/恢复 POST 的匿名 401、角色/权限缺失 403、正确角色+权限可达业务服务；拒绝用例断言 AdminService 零交互。
- HTTP 测试使用仅在测试上下文注册的 `X-Test-Authorities` Authentication 注入过滤器，不验证生产 JWT 签名、issuer/audience 或 OAuth 认证链；真实认证链仍待独立验收。
- Backend 生命周期审计文档新增 8.3 节。exact-head Run #51443715332 pending，Jobs API 空数组；本地 LOCAL_NOT_RUN，不能声称测试通过。
- Admin PR #655 最新 head：`b19b3827f2daf9e242b0923f1cff5b64c5d625bf`，Draft/Open。修复成员候选搜索乱序响应覆盖：递增 request id，只允许当前请求更新候选/错误/loading；修改查询条件或关闭弹窗会使旧请求失效。
- Admin 新增 `tools/user-membership-search-race.test.mjs`，并接入 `test:unit:admin-page-standard`；该回归测试源码尚未执行，LOCAL_NOT_RUN。新 head 当前未发现 exact-head workflow run；旧 head Run #4058 Jobs runner_id=0、steps/logs 为空，NOT_VERIFIED。
- Backend/Admin 前后端接口联调仍未验收；Backend/ Admin PR 均保持 Draft，不合并、不部署；PEP OFF，Vben PAUSED。
- 下一步：真实生产 JWT/OAuth HTTP 集成验收；成员恢复与 legacy/New RBAC role assignment 的两种锁竞争顺序 PostgreSQL IT；Backfill 持久化运行记录与全租户完成证明；Admin竞态单测和typecheck/build执行证据。



### 12.34 恢复后显式授权边界补充（2026-12-24）

- Backend PR #2568 新增 PostgreSQL IT `reactivatedMemberCanReceiveANewExplicitRbacAssignmentAfterRestoreCommits`：恢复成员事务提交后，使用 New RBAC assignment application service 显式创建新指派，并断言 assignment revision=1、USER subject revision=2、subject outbox=2。源码已提交，LOCAL_NOT_RUN。
- 审计文档 8.4 澄清状态前提：inactive membership 下 New RBAC `lockActiveSubject` 必须 fail-closed；membership 原本 active 时加入接口是 UNCHANGED，不应误称恢复。有效语义应区分恢复事务撤销旧授权与恢复提交后重新授予的新授权。
- 本测试为恢复后新授权顺序验收，不是并发竞争证据；真实并发窗口和 legacy `assignRoles` 锁序仍需专项 PostgreSQL IT。
- Backend 最新 head `2a58d144ad2e861b077b076f835271fc88094b79`，ahead 34 / behind 0，Draft/Open/mergeable；当前 exact-head workflow runs 未发现，本地 LOCAL_NOT_RUN。
- Admin 最新 head `b19b3827f2daf9e242b0923f1cff5b64c5d625bf`，成员搜索过期响应防护和 source-contract test 已提交；当前 exact-head workflow runs 未发现，本地 LOCAL_NOT_RUN。



### 12.35 2026-12-24 最新 exact-head 验收刷新

- 五仓 main SHA 本轮刷新未变化：Backend `9ef1a29979b2165616b60f515a3c7db61f0858cc`；Admin `375a8548b8144c22037ebcfdda2528f10de07bd5`；Mobile `ee35b924b5fe4a81a657618eb195369614233787`；Ops `c79f9790a2edf76ad056f008d64380ea800ade4e`；Code History `cc7af62c18a33351a2a3e4d3938884f1dce978bd`。
- Backend #2568 head `2a58d144ad2e861b077b076f835271fc88094b79`，Run #51444778619 pending，Jobs API 空数组；没有 Runner/steps/退出码/测试数/日志证据，NOT_VERIFIED。
- Admin #655 head `b19b3827f2daf9e242b0923f1cff5b64c5d625bf`，exact-head Run #51444468761 三个主 Jobs completed/failure，但 runner_id=0、steps=[]、logs_url=null；另有 probe-self-test Run #51444468740 runner_id=0、steps=[]。均为 NOT_VERIFIED，不归因源码；两个 E2E skipped。
- Mobile #1 head `9513c870eb7d30c1af27289801c5b88d53e6a61a`，Run #51405356075 的 TypeScript typecheck/H5 build completed/failure，但 runner_id=0、steps=[]、logs_url=null，NOT_VERIFIED。
- Code History #83 head `9ead5fb5ad88f87b525a8d1fbb4c55cbc251151f`，未发现 exact-head workflow run。
- 所有本地测试均 LOCAL_NOT_RUN；不得把空 Runner 或空 Jobs 归因源码失败，也不得宣称通过。Backend/Admin/Code History PR 均保持 Draft，不合并不部署；PEP OFF，Vben PAUSED。


### 12.36 成员加入请求体字段隔离测试（2026-12-24）

- Backend PR #2568 新增 `UserControllerMembershipHttpSecurityTest.membershipMutationDoesNotAcceptClientTenantOrRoleOverrides`：已授权 POST 携带伪造 tenantId、memberRole、roles、roleIds，断言只将路径 userId 传入 `AdminService.addUserToCurrentTenant`。
- 该测试固定 Controller 不接受客户端指定租户/角色，不能替代服务层 TenantContext 与成员状态业务校验。
- Backend 最新 head `61758ff426f5570175c40a65efa2833d1e32f9ec`，PR #2568 Draft/Open；提交后尚未发现 exact-head workflow run，本地 LOCAL_NOT_RUN。测试不得标记通过。
- Admin #655 仍 head `b19b3827f2daf9e242b0923f1cff5b64c5d625bf`；成员候选搜索竞态修复及 source-contract test 已提交，但未执行。PEP OFF、不合并 Draft、不部署。


### 12.37 Backend PR mergeability metadata discrepancy（2026-12-24）

- Backend PR #2568 head `61758ff426f5570175c40a65efa2833d1e32f9ec`；PR API 返回 `mergeable=false`、`mergeable_state=dirty`。
- 同一时点 GitHub compare base `9ef1a29979b2165616b60f515a3c7db61f0858cc` 与 head 返回 `ahead=35`、`behind=0`，并确认最新提交父节点是此前 head `2a58d144...`。这两组元数据表现不一致；当前不推断为真实文件冲突，也不推断可安全合并。
- 维持 Draft，不合并、不部署；后续需刷新 PR mergeability、base/head SHA 和 compare 结果后再判断。


### 12.38 Backend main 误提交回滚与 PR 分支校正（2026-12-24）

- 复核发现提交 `5caefcb438b43f267754325d56cbfe4fd7f1d007` 曾意外直接落到 Backend main（其 parent 是原 main `9ef1a29979b2165616b60f515a3c7db61f0858cc`），而不是 PR 分支。
- 已通过带 expected SHA 的 force-with-lease ref 更新，将 Backend main 精确恢复到 `9ef1a29979b2165616b60f515a3c7db61f0858cc`；刷新确认 main 已恢复，未保留该误提交。
- 随后将同一请求体隔离测试明确提交到 PR 分支，提交 `2beaafe66c7d1c858209d8606af5ac8e4ea8aba7`，其 parent 为此前 PR head `61758ff426f5570175c40a65efa2833d1e32f9ec`；PR #2568 当前 head 为 `2beaafe...`，compare base/main `9ef1a299...` 显示 ahead=36、behind=0，PR API mergeable=true，仍 Draft。
- 当前 head 尚无 exact-head workflow run；本地 LOCAL_NOT_RUN。此次误提交已回滚并纠正，不应作为 main 已合并内容或验收证据。


### 12.39 Backend corrected PR head CI refresh（2026-12-24）

- Backend main 已再次确认恢复为 `9ef1a29979b2165616b60f515a3c7db61f0858cc`；PR branch `feat/authz-user-membership-lifecycle-api-v2-20261224` 与 PR #2568 head 均为 `2beaafe66c7d1c858209d8606af5ac8e4ea8aba7`。
- 已从 PR branch 读取确认 `UserControllerMembershipHttpSecurityTest.membershipMutationDoesNotAcceptClientTenantOrRoleOverrides` 存在；PR base SHA 与 main 相同，Draft/Open/mergeable=true。
- 新 exact-head Run #51445751050 pending，Jobs API 返回空数组；没有 Runner、steps、退出码、测试数量或日志证据，NOT_VERIFIED。新增 HTTP 请求体字段隔离测试尚未执行，LOCAL_NOT_RUN。


### 12.40 主体 revision Backfill 持久化完成证明设计（2026-12-24）

- Backend PR #2568 新增 `docs/authorization/new-rbac-subject-revision-backfill.md` 第 6 节，明确目前 Backfill 仅有调用方传 cursor 的无状态批次接口，尚无持久化 run ledger、lease fencing、失败恢复 checkpoint 或最终全租户 anti-join 完成证明。
- 已核对 Backend Flyway 最高版本 V321；V312 subject revision、V313 authz outbox、V314 outbox lease/dead-letter、V315 inbox，尚无 Backfill run ledger migration。
- 当前 SQL 扫描资格谓词排除 `is_deleted != 0`，但包含全局停用用户、停用成员和停用租户。文档要求先确认软删除用户范围，并统一扫描与最终证明谓词。
- 设计要求批次 revision/Outbox/checkpoint 同一 REQUIRES_NEW 事务，run lease token fencing，首轮后第二轮从 0 核对，最终 anti-join missing=0 才能 COMPLETED。当前只是待实现规范，不宣称代码已完成。
- Backend PR #2568 latest head `cc1c9899bda75127ab6fa9287b3c4b178ad63290`；新增 backfill 设计和生命周期审计文档更新。exact-head Run #51445751050 pending、Jobs API 空；本地 LOCAL_NOT_RUN，NOT_VERIFIED。PEP OFF。


### 12.41 Backend PR branch 与 PR head 引用不一致（2026-12-24）

- Backend branch `feat/authz-user-membership-lifecycle-api-v2-20261224` 的 Git ref 已推进到 `cd035a625a81e756e3e8c7e50cb1f4d4a46ec1ce`，该提交包含 Backfill 持久化运行账本设计和生命周期审计更新；但 GitHub PR #2568 REST head 仍返回 `2beaafe66c7d1c858209d8606af5ac8e4ea8aba7`，PR commits 列表也止于 `2beaafe...`。
- Compare base `9ef1a299...` → branch ref `cd035a...` 显示 ahead=38 并包含 Backfill 两份文档；compare/PR head 不能混用。旧 exact-head Run #51445751050 只对应 `2beaafe...`，不能验收新 branch ref。
- 已用 expected-SHA 检查同一 branch ref 并再次读取，仍观察到 PR head 未跟进；不通过强制改 PR、关闭重建或合并绕过此不一致。保持 Draft，等待 GitHub PR head 同步或单独解决引用问题。
- 当前 Backend main 仍为 `9ef1a29979b2165616b60f515a3c7db61f0858cc`，没有把这些 PR 文档改动带入 main。


### 12.42 Admin 成员候选搜索竞态测试源码复核（2026-12-24）

- 重新按实际测试中的变量名复核 Admin PR #655：`membershipSearchRequestId` 单调递增；过期成功响应在写入 candidates 前 return；错误提示与 loading 清理均仅允许当前 requestId 执行；修改 username/email 与关闭弹窗都会调用 `invalidateMembershipSearch()`；测试文件第四项中文用例确实将 `user-membership-search-race.test.mjs` 纳入 `test:unit:admin-page-standard`。
- 此前一次静态检查使用了不存在的变量名/英文子串，导致检查脚本自身 false；本次纠正后源码结构与四条测试断言相符。该检查只是源码文本核对，不等于 Node 测试实际运行，仍 LOCAL_NOT_RUN。


### 12.43 Backend membership follow-up PR #2570（2026-12-24）

- Backend PR #2568 已确认 Closed 且 `merged=false`；Backend main 已包含至 `b1f658...` 的成员 API/HTTP 方法安全基础提交，并新增候选搜索 active-tenant guard 修复，最新 main `dbf3f3f5ee6caf5306373a38252e58120d5986a4`。
- 原功能分支相对新 main ahead=6/behind=1。为避免重开已由用户关闭的旧 PR、避免把已在 main 的代码重复提交，已从最新 main 新建 `feat/authz-membership-lifecycle-followups-20261224`，只承接四个残余文件的增量。
- 新 Backend PR #2570：`https://github.com/jake1012wj/onevue-webflux/pull/2570`，Draft/Open，head `6565d411ca1459aaa682c60cbad055c549b3147f`，base `dbf3f3f5ee6caf5306373a38252e58120d5986a4`，compare ahead=4/behind=0，GitHub mergeable=true。PR 只含两份审计/设计文档与两份回归测试文件的补充。
- #2570 增加恢复后显式 New RBAC assignment PostgreSQL IT、拒绝客户端租户/角色请求体字段 HTTP 回归；Backfill run ledger 部分仅为设计约束，未实现 migration/service。
- #2570 创建后尚无 exact-head workflow run；本地 LOCAL_NOT_RUN。保持 Draft，不合并不部署，PEP OFF。


### 12.44 Backend PR #2570 exact-head CI 初次刷新（2026-12-24）

- PR #2570 exact head `6565d411ca1459aaa682c60cbad055c549b3147f` 对应 Run #51446889860。
- Unit tests、Linux Java 25 compile/architecture、PostgreSQL integration tests、Alert adapter security smoke 均处于 queued；Architecture and authorization source guards 显示 completed/failure，但其 `runner_id=0`、`steps=[]`，无真实 Runner/步骤/日志证据。
- 因此 source guard Job 记为 NOT_VERIFIED，不能归因源码失败；其余 queued 也没有测试数量、退出码或日志。当前无任何测试通过声明，本地 LOCAL_NOT_RUN。
- PR #2570 继续 Draft，mergeable=true；不合并、不部署，PEP OFF。


### 12.45 Admin PR #655 合并与后续验收状态（2026-12-24）

- Admin PR #655 已确认 `merged=true`，merge commit 与 Admin main 均为 `b19b3827f2daf9e242b0923f1cff5b64c5d625bf`。成员候选搜索竞态保护和 `user-membership-search-race.test.mjs` 已进入 main。
- 合并不等于测试通过：PR exact-head Run #51444468761 的 Typecheck/build、Admin page standard unit tests、Changed admin page standard 均 completed/failure，但每个 Job `runner_id=0`、`steps=[]`、`logs_url=null`；合并后 push Run #51446878566 同样 runner_id=0、steps=[]。标记 NOT_VERIFIED，不归因源码失败；本地 LOCAL_NOT_RUN。
- Code History PR #83 已确认 Closed/merged=false；main 为 `477d772d72146b4bd67f247241cd2a7c6e3d9eca`。已从该 main 新建 Draft PR #84 承接剩余连续性记录，不重开旧 PR。
- Code History PR #84 head `e3cd664e472f5716506e8930bf51909c1bc10275`，base `477d772...`，compare ahead=1/behind=0，mergeable=true；exact-head workflow 暂无 run，本地 LOCAL_NOT_RUN。


### 12.46 Backend 成员写入口与 memberRole 权限边界复核（2026-12-24）

- Backend PR #2570 最新 head 已推进至 `46f0c1c7fb306353251f27f3daa2a8474ef4e916`，在生命周期审计文档新增 8.7 节，源码级梳理 `createUser/importUsers`、`addUserToCurrentTenant`、`updateUser`、`deleteUser/deleteUsers`、`saveTenant/deleteTenant` 对 membership 与 USER subject revision/V313 Outbox 的处理。
- 新发现待核风险：`UserSaveRequest.memberRole` 允许 OWNER/ADMIN/MEMBER，`createUser` 和 `updateUser` 仅使用通用 `system:user:edit` Controller 权限；而新增已有用户加入/恢复接口固定 MEMBER。尚未证明 TENANT_ADMIN 能否借此获得 OWNER 实际管理能力，因此仅登记为待核边界，不称为已确认漏洞。
- Backend Issue #2567 已更新，纠正旧描述（称已有用户加入/恢复 API 不存在），列出已具备路径和未完成项：Repository 通用 CRUD 全调用方、SQL/migration/trigger/script、memberRole 消费点和 actor ceiling、真实 PG 并发、Backfill run ledger、生产 JWT/OAuth HTTP。
- 本轮只做源码审查和文档/Issue 更新，没有修改业务实现，没有执行测试；LOCAL_NOT_RUN。Backend #2570 head `46f0c1c7...` 尚无 exact-head workflow run，旧 Run #51446889860 queued，source guard runner_id=0/steps=[] 为 NOT_VERIFIED。PEP OFF。


### 12.47 Backend #2570 最新 exact-head CI 状态（2026-12-24）

- Backend PR #2570 head `46f0c1c7fb306353251f27f3daa2a8474ef4e916` 已触发 exact-head Run #51447893039，Run 当前 pending；Jobs API 返回空数组。没有 Runner、steps、退出码、测试数量或日志证据，标记 NOT_VERIFIED。
- 之前 Run #51446889860 对旧 PR 同一 head 的 attempt 仍 queued；不能因新 Run 已创建就将其视为执行。Backend PR #2570 保持 Draft，mergeable=true。
- Mobile PR #1 Run #51405356075 的 TypeScript typecheck 与 H5 build 显示 completed/failure，但 Jobs `steps=null`、`logs_url=null`，无执行日志，NOT_VERIFIED，不归因源码。
- Code History PR #84 head `27f65cfe46b6b3962bcbf6ae7359a83a93b3f6fc` 尚无 exact-head workflow run；本地仍 LOCAL_NOT_RUN。


### 12.48 Backend 成员角色越权授予缺陷确认与最小修复（2026-12-24）

- Backend main 已推进到 `b5b309605db20b248159f9642cb57b1284c2ff83`。旧 PR #2570 已 Closed、merged=false；其先前四个成员生命周期跟进提交由 main 后续提交吸收，但不能称旧 PR 已合并。新安全修复在 Draft PR #2571。
- 已确认通用资料接口越权路径：`UserController.createUser/update` 允许 TENANT_ADMIN + `system:user:edit`，而 main 上 `AdminServiceImpl.createUser/updateUser` 原先直接接受 `memberRole=OWNER/ADMIN` 并写入 `onevue_user_tenant.member_role`。该字段还进入可信主体快照和数据库授权属性适配器，不能视作展示字段；PEP OFF 不改变写入口安全要求。
- PR #2571 在 `createUser` / `updateUser` 的数据库访问前统一拒绝 OWNER/ADMIN，大小写/首尾空白不敏感；允许 MEMBER/未指定，允许降权为 MEMBER。DTO/OpenAPI 文档同步，并新增 `AdminServiceMemberRoleRequestGuardTest` 覆盖特权角色、输入绕过、普通角色和空请求。
- PR #2571 head `7f8766f76e27cfeb7d8a3110b0656b7be28ad333`，base main `b5b309605db20b248159f9642cb57b1284c2ff83`，Draft/Open、mergeable=true；无 exact-head workflow run，本地 LOCAL_NOT_RUN。修复未合入 main。
- OWNER/ADMIN 独立授予命令尚未实现；仍需可信 actor ceiling、所有权转让、唯一/最后 OWNER 不变量、并发锁与审计。Backfill run ledger、全仓写入口盘点、真实 PG 并发、生产 JWT/OAuth HTTP 验收均未完成。PEP OFF。


### 12.49 Backend 成员角色修复的最新提交与验收状态（2026-12-24）

- Backend main：`b5b309605db20b248159f9642cb57b1284c2ff83`。新 Draft PR #2571：`https://github.com/jake1012wj/onevue-webflux/pull/2571`，base 为该 main，head `d9d6cfb039788086391ea4c985d3b45882259125`，ahead 6 / behind 0，mergeable=true。
- PR #2571 已确认并修复通用用户资料接口的成员角色越权授予：TENANT_ADMIN + `system:user:edit` 原可通过 create/update 写入 OWNER/ADMIN；现在在 `createUser`/`updateUser` 访问数据库前统一拒绝特权成员角色，更新 DTO/OpenAPI 并新增 guard 单测。
- 上一 head `7f8766f76e27cfeb7d8a3110b0656b7be28ad333` 的 Run #51449131187 pending，Jobs API 空数组，无 Runner/steps/退出码/测试数/logs，NOT_VERIFIED；当前 head `d9d6cfb039788086391ea4c985d3b45882259125` 暂无 exact-head workflow run；本地 LOCAL_NOT_RUN。
- Code History PR #84 已 merged，main `6404fdcfba1c916d7b3a07eedccc1806d1de742b` 已包含 12.48。此记录通过后续 PR 增量维护。
- OWNER/ADMIN 独立授予流程、可信 actor ceiling、所有权转让与唯一/最后 OWNER 不变量仍未实现；Backfill run ledger、全仓写入口盘点、真实 PG 并发、生产 JWT/OAuth HTTP 验收仍待完成。PEP OFF。


### 12.50 Backend 通用成员角色 guard 结构复核与最新 head（2026-12-24）

- Backend PR #2571 最新 head 已更新为 `db6861a0a7025f50bc5165afc530b153da99575b`，base main `b5b309605db20b248159f9642cb57b1284c2ff83`，Draft/Open、mergeable=true。
- 本轮发现并修复 `createUser` 校验链闭合结构问题；当前对 `createUser`、`updateUser`、`validateMemberRoleRequest` 做了括号/花括号配对静态扫描，三个方法均无不平衡。这不是 Java 编译/测试证据。
- 当前 head 无 exact-head workflow run；上一 head `7f8766f76e27cfeb7d8a3110b0656b7be28ad333` 的 Run #51449131187 pending，Jobs API 空数组，NOT_VERIFIED；本地 LOCAL_NOT_RUN。
- PR #2571 修复内容仍是：通用 create/update 写入前拒绝 OWNER/ADMIN，保留 MEMBER/未指定与降权；独立 OWNER/ADMIN 授予工作流尚未实现。PEP OFF。


### 12.51 Backend exact-head CI Run #51449785847（2026-12-24）

- Backend PR #2571 current head `db6861a0a7025f50bc5165afc530b153da99575b` has exact-head Run #51449785847, status pending. Jobs API returns an empty array; no Runner, steps, exit code, test count or logs are available, therefore NOT_VERIFIED.
- The prior Run #51449131187 also remains pending on an older head with empty Jobs API. Do not reuse its status as evidence for the current head.
- Backend local tests remain LOCAL_NOT_RUN. PR #2571 remains Draft/Open, mergeable=true, not merged. PEP OFF.


### 12.52 Backend New RBAC subject revision backfill run ledger（2026-12-24）

- Backend main `b5b309605db20b248159f9642cb57b1284c2ff83`；新 Draft PR #2572：`https://github.com/jake1012wj/onevue-webflux/pull/2572`，head `e5048bb5cfc67a5ac190292d31e043e8d93a2770`，base main，mergeable=true。
- V322 新增 `onevue_authz_subject_revision_backfill_run`，持久化租户活动 run、cursor、资格谓词版本、lease owner/token/until、计数、心跳、完成/失败状态。`NewRbacSubjectRevisionBackfill` 新增 start/resume、fenced batch、VERIFYING + anti-join、缺失时从 cursor=0 重扫、REQUIRES_NEW 失败记录。
- 新增 `NewRbacSubjectRevisionBackfillRunLedgerPostgresIT`，覆盖有效租约拒绝第二 worker、过期租约接管与旧 token 拒绝、空成员租户最终 anti-join 完成、失败历史与新 run 重试。尚未执行测试。
- PR #2572 exact-head Run #51451171803 pending，Jobs API 空数组，无 Runner/steps/logs/退出码/测试数量，NOT_VERIFIED；本地 Java25 编译/单测/PG IT LOCAL_NOT_RUN。
- 未接入正式运维执行器；真实成员批次事务故障原子性、并发在线生命周期写入、非空 anti-join 二轮修复、全仓成员写入口盘点仍未完成。没有任何环境执行回填；PEP OFF。


### 12.53 Backfill 运行账本迁移修复与资格谓词版本 fencing（2026-12-24）

- Backend Draft PR #2572 head 更新为 `7fa623980c6c6749e40e240055402810dbfc09ce`，base main `b5b309605db20b248159f9642cb57b1284c2ff83`。
- 源码审查发现初版 V322 迁移文件存在损坏的资格谓词 CHECK 表达式和重复 SQL 片段，已整文件重写为单一完整建表语句；增加资格谓词版本守卫，start/resume、batch 和 final verification 都拒绝与当前代码版本不匹配的 run。
- 新增 PostgreSQL IT：资格谓词版本变更后，过期租约不得被新版本 worker 接管。现有 run ledger IT 共 4 项测试，全部尚未执行。
- Exact-head Run #51451769343 pending，Jobs API 空数组，无 Runner/steps/logs/退出码/测试数，NOT_VERIFIED；Java25 编译/单测/PG IT LOCAL_NOT_RUN。
- 新 run API 仍未接入受控运维执行器；真实成员批次原子性、在线生命周期并发、非空 anti-join 二轮修复和全仓写入口盘点未完成；无环境实际回填，PEP OFF。


### 12.54 Backfill 成员扫描锁升级与真实成员集成测试（2026-12-24）

- Backend main 最新 `31bd2752f8cd8fd6e3366275ada656d06359fc4e`；Draft PR #2572 head `62cd68bdc1d8a1b5aaf450f7fca635c31b298527`，base main，mergeable=true/clean。
- Backfill 批次原先用 `FOR KEY SHARE` 锁用户和 membership；该锁级别不阻止 `onevue_user.is_deleted`、`onevue_user_tenant.status` 等非键列更新。已改为先 `FOR UPDATE OF subject_user`，再 `FOR UPDATE OF membership`，与 AdminServiceImpl 既有 USER→membership 锁顺序一致。
- Backfill PostgreSQL IT 增加真实 tenant/user/membership fixture：ACTIVE 与 INACTIVE membership 都属于 `USER_MEMBERSHIP_NOT_DELETED_V1`，软删除用户排除；核对初始化 revision=1、Outbox 数量与最终 anti-join。测试套件现 5 项，均未执行。
- V322 SQL 已修复，资格谓词版本在接管、批次和核对路径上 fail-closed。PR exact-head 尚无 workflow run/Jobs evidence，NOT_VERIFIED；本地 Java25 编译/单测/PG IT LOCAL_NOT_RUN。
- 新 run API 未接入受控运维执行器；真实成员批次故障原子回滚、在线生命周期并发、非空 anti-join 二轮修复、全仓成员写入口盘点仍待完成。PEP OFF。


### 12.55 Backfill 真实成员测试收尾与分支同步（2026-12-24）

- Backend main 更新为 `31bd2752f8cd8fd6e3366275ada656d06359fc4e`。期间有一次文件更新误落到 main，随即通过后续提交删除该未合并的集成测试文件；main 最终文件树恢复为不含该测试文件。该操作留下两条 add/delete 历史提交，已如实记录，未把 Draft 功能合入 main。
- Backend PR #2572 将最新 main 合入功能分支，当前 head `62cd68bdc1d8a1b5aaf450f7fca635c31b298527`，base main，ahead 25/behind 0，mergeable=true/clean，仍 Draft。
- PR #2572 真实成员测试 fixture 已补 tenant/user/membership 建立和清理，测试链修复为在 lease 获取后再构造批次调用；新增测试总数 5。静态括号扫描通过，未执行 Java 编译或 PostgreSQL IT。
- Exact-head Run #51453071793 pending，Jobs API 空数组，无可验证 Job/steps/logs/退出码/测试数，NOT_VERIFIED；本地 Java25 编译、单测、PG IT LOCAL_NOT_RUN。
- Backfill 批次锁升级为 USER→membership 的 FOR UPDATE；仍待故障注入事务原子性、在线生命周期并发、非空 anti-join 二轮修复、受控运维执行器和全仓写入口审计。PEP OFF。


### 12.56 非空最终核对二轮扫描与成员写入口审计（2026-12-24）

- Backend Draft PR #2572 head `26445722a89920d669252596fbf201735ea0b8d8`，base main `31bd2752f8cd8fd6e3366275ada656d06359fc4e`，ahead 28/behind 0，mergeable=true/clean。
- Backfill PostgreSQL IT 增至 6 项。新增非空 anti-join 场景：预置有效 membership 但无 revision，第一次 verify 断言 missing=1/cursor=0/RUNNING，随后执行真实批次并再次 verify 完成。真实成员 fixture 还覆盖 ACTIVE/INACTIVE membership、软删除排除和 revision/Outbox 对账。
- 文档修订：早期 `FOR KEY SHARE` 锁说明标为历史废弃，当前实现 USER→membership 两阶段 `FOR UPDATE`。AdminServiceImpl 初步审计定位 createUser、addUserToTenant、updateUser、deleteUser、saveTenant 写入口及同事务 revision 路径。
- 未闭环：`OnevueUserTenantRepository` 继承 `ReactiveCrudRepository`，通用写能力仍可绕过生命周期应用服务；GitHub Code Search incomplete，不能宣称全仓无旁路。尚需 repository usage、migration/trigger/job/script/import 全量盘点与收敛。
- Exact-head `26445722...` 无 workflow run，NOT_VERIFIED；Java25编译/单测/PostgreSQL IT LOCAL_NOT_RUN。故障注入原子回滚、在线生命周期并发、受控运维执行器未完成。PEP OFF。


### 12.57 当前 exact-head 验收证据刷新（2026-12-24）

- Backend PR #2572 head `26445722a89920d669252596fbf201735ea0b8d8` 的 Run #51453902733 为 pending，Jobs API 返回空数组，无可验证 Runner/steps/logs/退出码/测试数：NOT_VERIFIED。
- Backend PR #2571 head `db6861a0a7025f50bc5165afc530b153da99575b` 的 Run #51449785847 仍 pending，Jobs API 空数组：NOT_VERIFIED。
- Mobile PR #1 head `9513c870eb7d30c1af27289801c5b88d53e6a61a` 的 Run #51405356075 completed/failure，但两个 Job 的 logs_url=null、steps=null；只能标记 NOT_VERIFIED，不能把它归因为源码失败或验收通过。
- Code History PR #85 新 head 以 PR 实时状态为准；当前无 exact-head workflow run。所有相关本地工作区不可用，Java25/Node/Python/PG 集成测试均按实际范围标 LOCAL_NOT_RUN。


### 12.58 Backfill 批次 Outbox/Revision 不变量与 checkpoint 防护（2026-12-24）

- Backend PR #2572 head `1967f48869d6a9b1c803b1132575da6a63a5bffa`，base main `31bd2752f8cd8fd6e3366275ada656d06359fc4e`，Draft。
- `reconcileTenantRunBatch` 在持久化 checkpoint 前验证 `outbox_count == initialized_count`、`initialized_count <= candidate_count`。计数不变量不满足则抛错，REQUIRES_NEW 整批事务回滚，不推进 cursor。
- 新增 `NewRbacSubjectRevisionBackfillBatchInvariantTest` 3 项单测：候选中含已存在 revision 的正常情况、revision/Outbox 不一致拒绝、初始化数超过候选数拒绝。源码结构静态检查正常；单测未执行。
- 原 `NewRbacSubjectRevisionBackfillRunLedgerPostgresIT` 仍为 6 项；PG IT、Java25编译及单测均 LOCAL_NOT_RUN。Exact-head workflow 尚待刷新，NOT_VERIFIED。真实 PostgreSQL 故障注入原子回滚与在线生命周期并发仍未证明。
- `OnevueUserTenantRepository` 通用 CRUD 写能力尚未收敛；全仓成员写入口审计未完成。PEP OFF。

- 最终刷新：Backend PR #2572 exact-head `1967f48869d6a9b1c803b1132575da6a63a5bffa` Run #51454895215 pending，Jobs API 空数组，无 Runner/steps/logs/退出码/测试数，NOT_VERIFIED。新增 3 项批次不变量单测和 6 项 PostgreSQL IT 均 LOCAL_NOT_RUN；Java25 编译 LOCAL_NOT_RUN。


### 12.59 PostgreSQL Backfill Outbox 冲突原子回滚测试（2026-12-24）

- Backend PR #2572 head `4d888a9703d349393ee2a10117c45e2d9373c445`，base `31bd2752f8cd8fd6e3366275ada656d06359fc4e`，Draft。
- `NewRbacSubjectRevisionBackfillRunLedgerPostgresIT` 增加第 7 项：预置合法但与回填 revision 冲突的 `SUBJECT_AUTHORIZATION` Outbox（同 aggregate/revision），触发 PostgreSQL SQLSTATE `23505`。检查 subject revision 未残留、原 Outbox 记录保留、run cursor/scanned/initialized/outbox 计数不变且状态仍 RUNNING；移除冲突后同一 lease 重试，验证 revision/Outbox/checkpoint 提交并通过最终 anti-join。
- 测试只接受 SQLSTATE `23505` 为预期故障，其他异常直接失败。静态结构检查：该 PG IT 7 项、批次不变量单测 3 项，Java源码括号配对正常；不等于编译或测试通过。
- 最新 exact-head Run `51455667977` pending，Jobs API 空数组，无可验证 Runner/steps/logs/退出码/测试数，NOT_VERIFIED。Java25编译、3项单测、7项PG IT均 LOCAL_NOT_RUN。真实生命周期并发、受控运维执行器、Repository泛型写入口闭环仍待完成。
- `OnevueUserTenantRepository` 代码搜索未得到可用结果，GitHub code search `incomplete_results=true`；不据此推断无调用点。main树中已确认该接口继承 `ReactiveCrudRepository`，其通用写能力风险继续保留为未闭环项。


### 12.60 Mobile CI 路径过滤补齐（2026-12-24）

- Mobile PR #1 head `283cf4c5ada67286237ad352f8b93250b17ad70f`，base main `ee35b924b5fe4a81a657618eb195369614233787`，Draft。
- `.github/workflows/mobile-ci.yml` 的 push/pull_request paths 新增根目录 `index.html` 与 `shims-uni.d.ts`。前者改变 H5 入口构建结果，后者改变 Vue/TypeScript 类型声明；此前这两类修改可能绕过 Mobile CI。
- exact-head Run #51455947439 已结束为 failure，但两个 Jobs 的 `runner_id=0`、`steps=[]`、`logs_url=null`，故 NOT_VERIFIED，不能归因为源码失败或通过。Node 20.13.1 / pnpm 9.15.9 类型检查和 H5 构建尚无可验证日志；本地执行 LOCAL_NOT_RUN。


### 12.61 Backend PR #2571 合并、Backfill 分支基线重建（2026-12-24）

- Backend PR #2571 已合并，merge commit `db6861a0a7025f50bc5165afc530b153da99575b`。当前 Backend main 最新 SHA `522dcb8b1ccc542dd1af5e7ec769cc8a8a0640fb`，由后续 main merge commit `522dcb8...` 指向；以实际 branch ref 为准。
- 原 Backfill PR #2572 base 仍指向旧 main `31bd2752...`；与新 main compare 为 diverged（ahead 36/behind 14）。为避免继续在过期基线开发，旧 PR #2572 已关闭、merged=false（仅 superseded）。
- 将 PR #2572 的五个实际变更文件从旧分支复制到以最新 main `522dcb8...` 创建的新分支 `feat/authz-subject-revision-backfill-mainline-20261224`，没有 cherry-pick 历史中的无关 merge commits。新分支 compare main：ahead 5/behind 0，变更仍严格为 5 个文件（回填设计文档、Backfill service、V322、3项单测、7项PG IT）。新 [Backend PR #2573](https://github.com/jake1012wj/onevue-webflux/pull/2573) Draft/Open，head `0f5c0075d0af7a69df1a3c5cfa697908aa53507c`。
- PR #2573 exact-head Run #51456436057：Architecture and authorization source guards job failure，但 `runner_id=0`、`steps=[]`、无可用日志，NOT_VERIFIED；其余 4 jobs queued（尚无执行证据）。Java25编译、3项单测、7项PG IT均 LOCAL_NOT_RUN。
- PR #2573 不合并不部署；PEP OFF。`OnevueUserTenantRepository` 仍继承 `ReactiveCrudRepository`，通用写入风险未闭环；受控运维执行器与真实成员生命周期并发测试仍待完成。


### 12.62 Backfill VERIFYING 状态崩溃恢复测试（2026-12-24）

- Backend PR #2573 head `92632075ea7cb2ce598aef67429408b4f49e4d39`，base `522dcb8b1ccc542dd1af5e7ec769cc8a8a0640fb`，Draft/Open，ahead 7/behind 0。
- 新增 PostgreSQL IT `expiredVerifyingLeaseIsRecoveredWithNewFencingToken`：模拟 run 处于 VERIFYING 时 worker 中断；租约过期后新 worker 接管同一 run 并生成新 token；旧 token 最终核对被拒绝；新 worker 恢复批次并完成 anti-join。
- Backfill run ledger 当前 8 项 PostgreSQL IT 源码、3 项批次不变量单测源码。新增 exact-head Run `51457045357` pending，Jobs API 返回空数组，NOT_VERIFIED；Java25编译、3项单测、8项PG IT均 LOCAL_NOT_RUN。
- 不得将静态源码提交、CI pending 或空 Jobs API 记为验收通过；Backend PR #2573 保持 Draft，不合并不部署，PEP OFF。


### 12.63 用户-租户成员关系写入边界初步审计（2026-12-24）

- Backend PR #2573 head `d6db669e907a50c7516d9b68b8df3e2d520a2855`，base `522dcb8b1ccc542dd1af5e7ec769cc8a8a0640fb`，Draft/Open，ahead 8/behind 0，6 个变更文件。
- 新增 `docs/authorization/user-tenant-membership-write-boundary.md`：确认 `AdminServiceImpl` 中成员新增/恢复、member_role 更新、成员删除、createUser→addMembership 等写路径；指出 `OnevueUserTenantRepository` 继承 `ReactiveCrudRepository` 暴露通用写方法；记录 USER→Membership 锁顺序和待闭环审计项。
- 这是初步正向证据，不是全仓唯一写入口证明。GitHub code search 未返回可用命中，不能从无结果推断无其他调用点。暂不移除 Repository CRUD。
- PR #2573 新 head 尚无 workflow run。Java25编译、3项批次单测、8项 PostgreSQL IT均 LOCAL_NOT_RUN；不得宣称通过。PEP OFF，不合并不部署。


### 12.64 成员写入边界测试证据分级（2026-12-24）

- Backend PR #2573 head `2f951c26dc1b0ce42cdd1fafe7eb97ca31af363b`，base `522dcb8b1ccc542dd1af5e7ec769cc8a8a0640fb`，Draft/Open，ahead 8/behind 0，6 files。
- 成员写入边界审计文档补充现有 `AdminServiceUserUpdateLockTest`（Mockito验证 USER→Membership 锁顺序）和 `AdminServiceBatchDeleteLockOrderTest`（升序目标规范化）证据；明确这些测试不是 PostgreSQL 并发竞争验收。
- `createUser→addMembership` 仍需真实数据库事务/失败回滚/并发测试。新 exact-head workflow 待刷新；Java25、3项批次单测、8项Backfill PG IT均 LOCAL_NOT_RUN。


### 12.65 Backfill 与成员删除 PostgreSQL 锁竞争测试（2026-12-24）

- Backend 新 PR #2575 Draft/Open，branch `feat/authz-subject-revision-backfill-mainline-20261224c`，head `4aecefb589462ac60b63a2ff28fe44b10f36257a`，base `978e9d5a0c79611a77b8649ac6493c692a18ede2`，ahead 6/behind 0。
- 新增 `membershipDeletionAndBackfillSerializeOnUserThenMembershipLocks`：使用真实 PostgreSQL 两个并发事务，生命周期 SQL 事务先锁 USER 再锁 Membership；Backfill 被阻塞后，生命周期事务删除成员并写入 revision+Outbox；Backfill 接管后必须不重复初始化，最终 anti-join 完成。生命周期侧是 SQL 模拟，不是调用 `AdminServiceImpl.deleteUser` 的端到端测试；该测试未运行。
- 成员写入审计扫描 main 基线 `522dcb8b...` 下 158 个 Service/Repository/Controller 候选 Java 文件；该有限集合内只有 `AdminServiceImpl` 有直接成员关系写 SQL。该结果不是全仓无旁路证明；migration/trigger/脚本/其他 Java 类型仍待盘点。
- 测试源码现为 3 项批次计数单测、9 项 Backfill PostgreSQL IT。Run #51459841032 pending，Jobs API 空数组，NOT_VERIFIED；Java25编译和所有测试 LOCAL_NOT_RUN。
- 分支卫生说明：曾误将成员写入审计文档提交到 Backend main（`b7160ac3...`），随后立即以 `978e9d5a...` 恢复文件内容。main 当前净文档内容已恢复；旧 PR #2573 closed/merged=false，新 PR #2575 从当前 main 重建。没有部署，没有启用 PEP。


### 12.66 Backend PR #2575 exact-head 更新（2026-12-24）

- PR #2575 最新 head `edc6c5df107dc74f1c9bf3abd00797fa2c85d355`，base `978e9d5a0c79611a77b8649ac6493c692a18ede2`，ahead 7/behind 0，6 个变更文件，Draft/Open。
- PostgreSQL IT 类 Javadoc 已澄清新增成员删除锁竞争用例是 SQL 级事务模拟，不是 AdminServiceImpl 端到端验收。
- 最新 exact head 尚无 workflow run；Hosted CI NOT_VERIFIED。Java25编译、3项批次单测、9项 PostgreSQL IT均 LOCAL_NOT_RUN。


### 12.67 Backend Backfill 持久化运行账本与批次计数保护（2026-12-24）

- Backend Draft PR #2575 曾基于 main `978e9d5a0c79611a77b8649ac6493c692a18ede2`，head `42e081bdb52fbdd7739237f7ad5aa04d1e407ff8`；包含 V322 run ledger、lease fencing、REQUIRES_NEW 批次 checkpoint、最终 anti-join、9 项 PG IT 和 3 项单测源码。
- 该分支后续加入非法租户/计数/游标拒绝，批次不变量单测源码增加至 5 项；Java25/单测/PG IT 均无本地执行证据。
- 后续核对发现 main 实际已前进，不能继续以 search_commits 推断 main HEAD；必须读取 refs/heads/main。

### 12.68 Backend mainline 基线校正与 PR 重建（2026-12-24）

- Backend main 当前 ref SHA `28e054f0e43ae3e201249a2fed6ca889ac3cd297`，其提交包含父提交 `68641ae61b7459d6e13ab8acd96661d16abc1ae3` 与 `978e9d5a0c79611a77b8649ac6493c692a18ede2`。
- 旧 Backend PR #2575 相对当前 main compare 为 ahead 17 / behind 25 / diverged，故关闭为 superseded，merged=false；不得称其已合并。
- 新建分支 `feat/authz-subject-revision-backfill-mainline-20261224d`，从当前 main 逐文件移植回填 service、PG IT、批次单测和两份授权文档。V322 migration 已存在于 main，因此新分支不重复添加。
- 新 Draft PR #2576：head `6e2f186b6658b6a114572a834834326118a1efb7`，base `28e054f0e43ae3e201249a2fed6ca889ac3cd297`，ahead 7 / behind 0，5 files，mergeable=true。

### 12.69 Backfill checkpoint 单调性与批次上限约束（2026-12-24）

- `NewRbacSubjectRevisionBackfill.validateBatchResult(batch, previousCursor, batchSize)` 新增：candidateCount 不得超过 batchSize；非空批次 next cursor 必须严格大于 previous cursor；空批次 next cursor 必须等于 previous cursor；并继续校验正租户、非负计数/游标、initialized 不超过 candidate、Outbox 与 initialized 数量一致。
- 新增 2 项单测，批次不变量单测源码现为 7 项；Backfill PostgreSQL IT 源码为 9 项。所有测试仍 LOCAL_NOT_RUN。
- 两份授权文档已同步当前 mainline 基线和旧 PR superseded 状态。

### 12.70 Backend PR #2576 exact-head 验收状态（2026-12-24）

- PR #2576 当前 head `6e2f186b6658b6a114572a834834326118a1efb7`，base `28e054f0e43ae3e201249a2fed6ca889ac3cd297`，Draft/Open，ahead 7 / behind 0，5 个变更文件。
- Exact-head Run #51462616817 状态 pending，但 Jobs API 返回空数组；Hosted CI NOT_VERIFIED。Java25 编译、7 项单测、9 项 PG IT 均 LOCAL_NOT_RUN。
- 真实 AdminServiceImpl 生命周期并发 E2E、成员新增/恢复/角色变更并发矩阵、OnevueUserTenantRepository 通用 CRUD 写入口全仓审计/收敛、受控运维执行器仍未完成。
- PEP OFF，不执行实际回填，不合并 Draft，不部署；Admin PR #655、Ops PR #138 已 merged；Mobile PR #1 仍 Draft/Open；Code History PR #85 已 merged。

### 12.71 Backend PR #2576 持久化回填与真实成员删除服务并发覆盖（2026-12-24）

- Backend PR #2576 当前分支 `feat/authz-subject-revision-backfill-mainline-20261224d`，基于 main `28e054f0e43ae3e201249a2fed6ca889ac3cd297`；本轮新增服务级 PostgreSQL 集成测试后，分支 compare 为 ahead 10 / behind 0，仍为 Draft/Open。
- 复核更正：main 原有 `AdminServiceTenantLifecyclePostgresIT` 已通过真实 `AdminServiceImpl.deleteUser` 与无状态 `reconcileTenantBatch` 并发，也已有真实 `updateUser` 并发测试；不能再笼统称真实服务入口并发测试缺失。
- 本轮新增 `durableBackfillRunAndRealMembershipDeletionSerializeWithoutDeadlock`，把真实 `AdminServiceImpl.deleteUser` 与持久化 `startOrResumeTenantRun` / `reconcileTenantRunBatch` 放入独立 PostgreSQL 事务并发，检查最终 anti-join、run COMPLETED、revision/Outbox 数量一致。单个 JUnit 测试方法执行 20 轮迭代。
- 当前源码数量：批次不变量单测 7 项；Backfill run ledger PostgreSQL IT 9 项；AdminServiceTenantLifecyclePostgresIT 共 20 个 `@Test` 方法（本轮新增 1 项）。数量仅指源码，不是实际执行或通过数量。
- Backend PR #2576 当前 exact head `5a5677492548b6513ace58ff8ab33815b161c38d`；pull_request workflow runs 查询为空，Hosted CI NOT_VERIFIED；Java 25 编译及上述测试 LOCAL_NOT_RUN。
- `OnevueUserTenantRepository` 通用 CRUD 写面与全仓写入口审计仍未闭环；受控运维执行器仍未接入。PEP OFF，不执行回填，不合并 Draft，不部署。
### 12.72 Backend PR #2576 最新 exact-head Runner 状态（2026-12-24）

- Backend PR #2576 exact head `5a5677492548b6513ace58ff8ab33815b161c38d` 对应 Run #51463343062，状态 pending；Jobs API 返回空数组，Hosted CI NOT_VERIFIED。该状态不证明测试已启动或通过，也不能归因源码失败。
- Mobile PR #1 exact head `283cf4c5ada67286237ad352f8b93250b17ad70f` 的 Run #51455947439 为 completed/failure，但 TypeScript typecheck 与 H5 build 两个 Job 均无 steps/logs（runner_id=0），NOT_VERIFIED。
- Code History PR #86 当前 exact head `9c8c77e2f6d527276c266b51b027b8b901ecf991` 没有关联 pull_request workflow run，Hosted CI NOT_VERIFIED。
- Backend Java25 编译及批次单测、Backfill PG IT、AdminServiceTenantLifecyclePostgresIT 均 LOCAL_NOT_RUN。PEP OFF，不执行回填、不部署、不合并 Draft。
### 12.73 Backend PR #2576 持久化回填与成员加入/角色变更并发矩阵扩展（2026-12-24）

- Backend PR #2576 当前 head `713e9a6441eed5b8fb46067bdf8ee21f838728e3`，基于 main `28e054f0e43ae3e201249a2fed6ca889ac3cd297`，ahead 16 / behind 0，Draft/Open。
- 新增两个真实 PostgreSQL IT：`durableBackfillRunAndRealMembershipJoinSerializeWithoutDeadlock` 调用真实 `AdminServiceImpl.addUserToCurrentTenant`，覆盖空成员扫描与成员后加入后 anti-join/cursor=0 重扫；`durableBackfillRunAndRealMembershipRoleUpdateSerializeWithoutDeadlock` 调用真实 `AdminServiceImpl.updateUser`，将成员 ADMIN 降为 MEMBER 并与持久化 run 竞争。
- 持久化 run API × 真实生命周期入口并发测试现有 3 项：deleteUser、addUserToCurrentTenant、updateUser(memberRole)。每个测试方法内部 20 轮竞争迭代，合计仍是 3 个 JUnit 测试方法。
- `AdminServiceTenantLifecyclePostgresIT` 当前 22 个 `@Test` 方法；批次不变量单测 7 项、Backfill run ledger PostgreSQL IT 9 项。所有均是源码数量，未执行，LOCAL_NOT_RUN。
- exact-head Run #51463968160 pending，Jobs API 空数组，Hosted CI NOT_VERIFIED；不得声称测试通过。
- `OnevueUserTenantRepository` 接口仍继承 `ReactiveCrudRepository`，因此暴露 save/delete/deleteAll；本轮有限核对 AdminServiceImpl 显示该类使用 repository 的只读方法 `findByUserIdAndTenantId`、`findAllTenantIdsByUserId`、`findAllUserIdsByTenantId`、`countByTenantId`，成员写操作仍由受事务管理的 SQL 路径完成。其他模块全仓调用点尚未核尽，不能据此移除 CRUD 接口。
- PEP OFF，不执行实际回填，不部署，不合并 Draft。
### 12.74 OnevueUserTenantRepository 有限写入口审计与最新 Backend exact-head（2026-12-24）

- Backend PR #2576 当前 head `ef760989536943b4f2bcffbd371c6d27d87c4ddc`，基于 main `28e054f0e43ae3e201249a2fed6ca889ac3cd297`，ahead 17 / behind 0，Draft/Open；该 exact head 暂无 pull_request workflow run，Hosted CI NOT_VERIFIED。
- 对 `OnevueUserTenantRepository` 接口确认其继承 `ReactiveCrudRepository`，公开 save/delete/deleteAll 通用写能力。
- 对 `AdminServiceImpl` 的有限源码审计只发现仓储读取/计数方法：findByUserIdAndTenantId、findAllTenantIdsByUserId、findAllUserIdsByTenantId、countByTenantId；成员新增、恢复、角色变更、删除由显式 SQL 路径执行。
- 该审计不代表全仓唯一写入口。其他业务模块、后台任务、监听器、迁移/触发器、测试、Ops脚本、导入和外部写入口仍待核尽；全仓审计完成前不移除 ReactiveCrudRepository 继承。
- AdminServiceTenantLifecyclePostgresIT 当前 22 个 @Test 方法；持久化 run × 真实 deleteUser/addUserToCurrentTenant/updateUser(memberRole) 并发测试共 3 项，每项内部 20 轮。均 LOCAL_NOT_RUN。PEP OFF，不回填、不部署、不合并 Draft。
### 12.75 Backend 最新 exact-head Run #51464165617（2026-12-24）

- Backend PR #2576 exact head `ef760989536943b4f2bcffbd371c6d27d87c4ddc` 对应 Run #51464165617 pending；Jobs API 返回空数组，Hosted CI NOT_VERIFIED。该状态不证明 job 已执行或测试通过。
- 本地 Java 25 编译及批次单测、Backfill PG IT、AdminServiceTenantLifecyclePostgresIT 均 LOCAL_NOT_RUN。
- Code History PR #86 exact head `14d371162118e65f8fbba351ecf22a4aa6adc2ec` 暂无 pull_request workflow run，Hosted CI NOT_VERIFIED。
### 12.76 Backend 持久化回填 × 成员恢复并发场景补齐（2026-12-24）

- Backend PR #2576 最新 head `70d42a21516841aa53608e572405e94fad304213`，基于 main `28e054f0e43ae3e201249a2fed6ca889ac3cd297`，ahead21/behind0，Draft/Open。
- 新增 `durableBackfillRunAndRealMembershipReactivationSerializeWithoutDeadlock`，真实调用 `AdminServiceImpl.addUserToCurrentTenant` 恢复 INACTIVE membership，将历史 ADMIN 重置为 MEMBER，并与持久化 run API 在独立 PostgreSQL 事务中竞争。
- 回填资格谓词 `USER_MEMBERSHIP_NOT_DELETED_V1` 包含 ACTIVE/INACTIVE membership；因此两种合法串行结果分别是回填先初始化、恢复后递增 revision 1→2，或恢复先初始化 revision=1、回填跳过。测试断言最终 revision 1..2 且 Outbox 数一致。
- AdminServiceTenantLifecyclePostgresIT 当前 23 个 JUnit @Test 方法；持久化 run × 真实 deleteUser、addUserToCurrentTenant 新增、addUserToCurrentTenant 恢复、updateUser(memberRole) 并发测试共 4 项，每项内部 20 轮。均 LOCAL_NOT_RUN。
- Backend exact-head Run #51464675553 pending，Jobs API 空数组，Hosted CI NOT_VERIFIED。
- PEP OFF，不执行实际回填，不部署，不合并 Draft。
### 12.77 Backend mainline 前进与 PR #2578 重建（2026-12-24）

- Backend main 从 `28e054f0e43ae3e201249a2fed6ca889ac3cd297` 前进至 `237d3b719389303b4272a862bcd2983912cec2f3`。新 main commit 修复 Backfill 服务 `Mono<Void>` 泛型/accessor、RunLedger 测试延迟订阅/lease 顺序等问题；这些修正已进入 main，不能再由旧分支覆盖。
- 旧 PR #2576（head `70d42a21516841aa53608e572405e94fad304213`）和 PR #2577（head `624875acda79646df968e30e563f82ca79eaf62e`）已关闭，均 merged=false。分支基线落后/分叉后，已从新 main 建立 Backend Draft PR #2578。
- Backend PR #2578：branch `feat/authz-subject-revision-backfill-mainline-20261224f`，head `569bd2eba504b3e5bddf0b84c4c51728191f67eb`，base `237d3b719389303b4272a862bcd2983912cec2f3`，ahead3/behind0，3 个文件（两份授权文档 + AdminServiceTenantLifecyclePostgresIT）。
- PR #2578 新增 4 个真实生命周期入口 × 持久化 run 并发 PostgreSQL IT：真实 deleteUser、addUserToCurrentTenant 新增成员、addUserToCurrentTenant 恢复停用成员、updateUser(memberRole)。每项测试方法内部 20 轮，合计 4 个 JUnit @Test 方法。
- `AdminServiceTenantLifecyclePostgresIT` 当前分支 23 个 @Test（main原有19 + 新增4）；`NewRbacSubjectRevisionBackfillBatchInvariantTest` 7 项；`NewRbacSubjectRevisionBackfillRunLedgerPostgresIT` 9 项；`AdminServiceRealOutboxAtomicPostgresIT` 24 项，其中已有 `createUserMembershipInsertSuppressedRollsBackEntireCreation` 和 `createUserNewRbacOutboxFailureRollsBackEntireCreation` 两项整笔回滚测试源码。所有测试均未取得本地执行证据。
- PR #2578 exact head 对应 Run #51465152800：3 个 self-hosted macOS ARM64 jobs 仍 QUEUED、runner_id=null；Architecture and authorization source guards 显示 completed/failure，但 runner_id=0、steps=[]、logs_url=null。因此 Hosted CI NOT_VERIFIED，不能归因源码失败。
- Code History PR #86 当前 head `9cd12196e801626c9d21ff9f4d70e1064df7dc27`，Draft/Open；当前 exact head 暂无 pull_request workflow run，NOT_VERIFIED。
- PEP OFF，不执行实际回填，不部署，不合并 Draft。
### 12.78 Backend PR #2578 与 Code History PR #86 已由 GitHub 记录合并（2026-12-24）

- Backend PR #2578 已关闭且 `merged=true`；GitHub 返回 `merged_at=2026-12-23T23:38:57Z`、`merged_by=jake1012wj`、merge commit `569bd2eba504b3e5bddf0b84c4c51728191f67eb`。Backend main 当前正是该 SHA。此前 PR #2576/#2577 均 closed、merged=false。
- Code History PR #86 已关闭且 `merged=true`；GitHub 返回 `merged_at=2026-12-23T23:39:13Z`、`merged_by=jake1012wj`、merge commit `067e1d6c3929d4b039c47548806cb9ef0f404791`。Code History main 当前正是该 SHA。
- 此合并状态由 GitHub 当前 PR/main refs 观察得到；本轮执行过程中未调用 PR merge 操作，不将合并归因于本助手。
- Backend PR Run #51465152800 仍 QUEUED 的 3 个 self-hosted macOS ARM64 jobs 尚无 runner；Architecture/source guards 为 completed/failure，但 runner_id=0、steps=[]、logs_url=null，NOT_VERIFIED。Backend main push Run #51465385547 pending，Jobs API 空数组，NOT_VERIFIED。
- Backend Java25 编译、批次单测、Backfill PG IT、AdminServiceTenantLifecyclePostgresIT、AdminServiceRealOutboxAtomicPostgresIT 均 LOCAL_NOT_RUN。不能因 PR 合并或 main 更新宣称验收通过。
- PEP OFF，不执行实际回填，不部署；Vben 仍暂停。

### 12.79 OneVue 领域 Record 与数据库持久化解耦规则（2026-12-24）

- 用户新增强制架构方向：现有业务实体从可变 class 统一演进为不可变 Java record，并彻底解耦数据库定义；不得只把带 ORM 注解的旧 class 机械改写成 record。
- Backend PR #2579：Draft/Open，branch `architecture/domain-record-persistence-separation-20261224`，head `3c3eca1701c9f8b0aa4f5748795f51b2250b6e32`，base `569bd2eba504b3e5bddf0b84c4c51728191f67eb`，ahead 4 / behind 0，4 个文档文件。
- 已更新 `docs/development/CONTINUATION-ENGINEERING-RULES.md` 至 1.6、权威架构边界文档至 1.9.38；新增 ADR `docs/architecture/ADR-DOMAIN-RECORD-PERSISTENCE-SEPARATION.md` 与初始盘点 `docs/architecture/ENTITY-RECORD-MIGRATION-INVENTORY.md`。
- 规则区分 Domain Record、Persistence Record、API DTO/Command、Event/Integration Contract；领域层纯 Java，Repository Port 使用领域类型，Persistence Adapter 内部映射；数据库映射、SQL、ORM 生命周期不得泄漏到业务模型。
- 初步 Git Tree 盘点 `onevue-common-database/entity` 下 19 个业务实体源文件及 BaseEntity/TenantEntity 两个基础类。已核验 `OnevueUserTenant`、`OnevueTenant` 为带 Spring Data 注解的可变 class；BaseEntity 混合数据库ID、审计/软删除字段和 JSON/时间格式注解。
- 首批垂直切片建议为 Membership：Domain Membership Record + Persistence Record + Mapper + Repository Port/Adapter。需先完成调用方/写入口盘点，保护 USER/Membership 锁顺序、租户隔离、revision/Outbox 原子性。
- 明确本 PR #2579 目前只完成规则、ADR 和初始清单；尚未迁移 Java 实体、未完成全仓类型/调用方清点、未验证 R2DBC record 生成键/映射行为、未添加 Guard。
- PR #2579 exact head 暂无 pull_request workflow run，Hosted CI `NOT_VERIFIED`；Java25 编译、单测和 PostgreSQL IT `LOCAL_NOT_RUN`。PEP OFF，不回填、不部署，不合并 Draft。


#### 12.79 追加核验：19 个数据库实体均为 class，存在需保留的持久化特殊语义

- 进一步逐文件读取 `onevue-common-database/entity` 下 19 个生产实体声明，确认均为 Java `class`；`BaseEntity`、`TenantEntity` 另为 class 继承基类。
- `OnevueEmployee` 实现 `Persistable<String>` 并使用 `@Transient` 参与新旧记录判定，record 迁移必须显式验证该语义。
- `OnevueUser` 同时含 Jackson `@JsonProperty`、Spring Data `@Transient/@Column` 和集合字段，必须拆分 API/持久化/领域职责。
- `PromptExecutionLog` 与 `PromptVersion` 使用 `JsonNode`，JSON/JSONB 映射应留在 Persistence Adapter。
- `OnevueMenu`、`OnevuePermission`、`OnevueRole`、`OnevueAuthJwtKey` 继承 `TenantEntity`；`OnevueImOfflineMsg` 继承 `BaseEntity`。不得继续将该数据库继承层级当作领域模型基类。
- Backend PR #2579 最新 head 更新为 `0c8990c00f30cf972dfb51d88cd0406599fc2908`，ahead 5 / behind 0，仍 Draft/Open，4 个文档文件；无 pull_request workflow run，NOT_VERIFIED。
- 仍然没有开始 Java entity class→record 代码迁移；R2DBC record 生成键、Persistable、回调/乐观锁映射均未验证；Java25编译、单测、PG IT 为 LOCAL_NOT_RUN。


#### 12.79 框架基线补充

- Backend 根 POM 为 Java 25 / Spring Boot 4.0.9；数据库模块同时引入 R2DBC 与 JDBC starter。
- Persistence Record 不能只按“框架支持 record”推断完成。后续必须在实际解析依赖上验证 canonical constructor、列别名、@Id、生成键回填、insert/update判定、null/default、时间/枚举/JSONB、转换器/回调/乐观锁。
- `OnevueEmployee` 的 `Persistable<String>.isNew()` + `@Transient newEntity` 是明确的特殊生命周期语义；需在 Adapter 中以显式写命令或受控策略替代，不能污染 Domain Record。
- Backend PR #2579 最新 head：`76c778c2985c78c070d189d71221d2550fd52e9a`，Draft/Open，ahead 6 / behind 0，4 个文档文件；exact-head 暂无 pull_request workflow run，NOT_VERIFIED。
- 本轮仍仅为架构规则与静态源码审查，没有 Java 业务代码迁移；Java25构建、单测、PG IT LOCAL_NOT_RUN。
