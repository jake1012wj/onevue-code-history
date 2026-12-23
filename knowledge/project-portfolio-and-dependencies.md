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
| Backend continuation rules update | onevue-webflux | PR #2555 已合并，Backend main `e9b83fe3f5672392e6541662b8671bb8c0617e69`。Run #15201 unit Job `158849179260` 在最后刷新时仍 IN_PROGRESS；PostgreSQL、Java25 compile、Alert smoke QUEUED；Architecture Guard `runner_id=0`/steps=[]。合并不等于 CI 验收完成；本地验收 LOCAL_NOT_RUN。 | 继续等待 exact-SHA 的 unit/PostgreSQL/Java25/Alert 真实结果及 Guard Runner 分配 |
| Backend AI Dev snapshot diagnosis | onevue-webflux / onevue-admin | Backend PR #2554 Run #15199 PostgreSQL Job 实际应用 V214；`TaskAgentProfileSnapshotDriftPostgresIT` 2/2 通过，覆盖 TaskService.create → TaskRuntimeConfigSnapshotService.find 冻结快照路径。Admin E2E 两个 HTTP 500 的实际后端部署 SHA、V214 状态和失败 task row/JSON 仍 NOT_VERIFIED；不得据此放宽 snapshot validator。 | 需要集成环境只读部署/DB/异常日志证据；不阻塞其他 AI Studio/Admin 任务 |
| 全项目继续推进规则 v1.5 | onevue-webflux | Draft PR #2555；head `89380cff0a28b334ed355ae9f7a7c243e5bfdb9a`；Run #15201 pending，Jobs 尚未返回；本地检查 LOCAL_NOT_RUN。 | 文档规则独立，不依赖业务代码 |
| Admin 菜单/按钮审计 | onevue-admin | Issue #544：AST/source inventory、菜单 BUTTON 双向对账与 MenuPage 分类已有实现；Admin PR #651 Run #4048 的 `npm run test:unit:admin-page-standard` 313 tests / 313 pass / 0 fail，覆盖 source inventory、reconciliation、menu audit、classification 与 snapshot API contract。真实租户菜单快照和真实 menuId/BUTTON 挂载仍 NOT_VERIFIED。 | 前端静态分析独立；真实快照/后端授权核验依赖 Backend 只读契约 |
| Admin AI Dev/Studio E2E | onevue-admin | main head `6bca82afdbc34c728cb522230686deef69617a20` 的 Run #4046：typecheck/build、页面规范和 guard unit tests SUCCESS；AI Dev E2E 有 runtime config snapshot 与初始 requirement analysis HTTP 500；AI Studio/video E2E 有 10 项失败，涉及独立批次按钮 disabled、版本保存请求超时、错误码差异、URL query 匹配、工作流步骤 UI 和超时。部分视频 scheduler 17 passed/6 skipped，视频分段刷新/重试独立通过。Issue #435 已追加 exact-head 证据。新建 Draft PR #651（head `e7304956620ef2735ed42056bf52d3956bfd4c22`）修复已被日志证实的单项 E2E 误判：先取 URL.pathname 再校验 `/execute` 路径，以允许合法 query 参数。PR Run #4048（ID `51408462786`）：Typecheck/build Job `158845988858` SUCCESS；Changed admin page standard Job `158845989312` SUCCESS；Admin page standard unit Job `158845989416` SUCCESS，`npm run test:unit:admin-page-standard` 为 313/313 pass、0 fail。AI Dev E2E Job `158847394109` 已启动，配置/代理/凭据/依赖/Chromium/前端启动/登录预检全部 SUCCESS；navigation/configuration/MCP grant E2E 与 requirement analysis review 两个步骤已 FAILURE，proposal/request race E2E 仍 IN_PROGRESS。Job logs 下载 BlobNotFound，具体失败根因 NOT_VERIFIED；不能将旧 Run #4046 HTTP 500 直接当成本次原因。AI Studio/video E2E `158847394072` 仍 QUEUED。PR #651 已合并（merge commit `e7304956620ef2735ed42056bf52d3956bfd4c22`）；PR #652 也已合并，当前 Admin main 为 `6b14ff707e73375b0365d90df1d833e28697d8db`。Run #4048 后续日志恢复：AI Dev 导航/MCP/任务 API suite 1 项失败，Playwright 在 `ai-dev-workbench-api-flow.spec.ts:47` 点击隐藏 `.ant-select-content`，120s timeout；requirement analysis 独立返回 HTTP 500 `MESSAGE-SYS-ERROR`，耗时约 87ms；proposal/request race 15 passed / 1 skipped / 0 failed。AI Studio E2E runner setup、菜单资源树 single-load、历史权限 lazy-load、AI Chat per-conversation model picker、Provider model catalog、video last-frame continuation 均 SUCCESS，AI Studio/video 主套件仍 IN_PROGRESS。新建 Draft PR #653（head `eeb394a7570711a706bfefb32c42166d7877da96`）将 session project selector 改为点击可见 `.ant-select-dropdown:visible .ant-select-item-option`。Run #4053 失败的三个 Hosted Job 均 `runner_id=0`、steps=[]，因此 exact-head CI NOT_VERIFIED；本地 Playwright LOCAL_NOT_RUN。PR #653 未合并。另有 Draft PR #652，将三个常规质量 Job（build/TypeScript/Lint/Guard/Vite build、page standard unit、changed page diff guard）全部迁移到 GitHub Hosted `ubuntu-latest`，两个集成 E2E 保留 `onevue-mac`。首次 Run #4049 的 build Job `158847475588` FAILURE 但 steps=[]、logs BlobNotFound；根因 NOT_VERIFIED。现将 page unit 与 diff guard 也迁移后，最新 head `dcb878877c3a8cdf3b01c457a57054cd95e3462e` 触发 Run #4050（ID `51409761927`）：attempt 1 三个 Hosted 常规 Job 均 FAILURE，Jobs API 元数据显示 `runner_id=0`、runner_name 空、steps=0；attempt 2 重试后仍相同（Job IDs `158851108973`、`158851109312`、`158851109373`），尚未执行 workflow step。Ops Run #1562 与 Mobile Run #1 的 attempt 3 同样全部 `runner_id=0`、steps=0。GitHub Status 官方页面未列出 2026-12-23 当日事故；不能据此排除仓库/账户级调度限制，但当前证据不支持源码失败或全站事故结论。PR #652 已合并；PR #653 待验收。Hosted runner 分配故障仍影响 exact-head CI；本地 Playwright/YAML parser LOCAL_NOT_RUN。 | AI Dev 500 需 Backend 运行时日志；Admin UI/fixture/请求触发链可独立定位 |
| Ops core-impact 与 signer | onevue-ops | core_impact 已接入 agentctl；APPLIED signer 的 commit/tree equality 校验和测试已存在；尚需 exact-head 运行验收。 | Python 单测独立；live Runner 验收依赖 Ops Runner 可用 |
| Ops 双轨验收策略 | onevue-ops | Draft PR #138；最新 head `c79f9790a2edf76ad056f008d64380ea800ade4e`。README 已两次修订：本地 Runner/在线 CI 双轨互不替代，并更正在线 CI 的实际检查范围；`.github/workflows/ci.yml` 注释也已对齐。最新 SHA 对应 Run #1562（ID `51407844476`）重试后，Python 单测、JSON Schema、Bash 回归、Python 编译 4 个 Job 均 FAILURE，且均无执行步骤或可用日志；未获得任何源码检查步骤，根因 NOT_VERIFIED；本地 docs-sync/tests LOCAL_NOT_RUN。 | 规则与工作流注释已对齐；CI 初始化/诊断仍需独立恢复 |
| 公共验收规则与项目地图 | onevue-code-history | Draft PR #77；新增本项目组合索引与依赖 DAG；PR commit 暂无 workflow run 返回。 | 文档独立，与产品代码并行 |
| Mobile typecheck + H5 CI | uniapp-master | Draft PR #1；head `9513c870eb7d30c1af27289801c5b88d53e6a61a`；Run #1（ID `51405356075`）失败 Job 重试后，TypeScript Job `158844630445` 与 H5 build Job `158844631694` 仍 FAILURE，`steps=[]`、`logs_url=null`、日志不可取；不能归因于 TS/H5 源码。根因 NOT_VERIFIED；本地 pnpm 验收 LOCAL_NOT_RUN。 | 不依赖 Backend，可独立恢复 CI 诊断并推进移动端开发 |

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
