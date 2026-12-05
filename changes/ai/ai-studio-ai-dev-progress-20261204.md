# AI Studio 与 AI Dev 进度复核（2026-12-04）

## 本轮范围

本记录只汇总 AI Studio、AI Dev 与共享 AI Configuration 的代码/验收状态，不把菜单合并、静态源码检查或被跳过的 E2E 当作运行验收。AI Studio 与 AI Dev 继续独立推进；公共配置集中在 AI Configuration，LLM Core 不持有业务域数据。

## 当前主线基线

- Backend main：`a08c1ed1087b2a1d34a95d417755c7a065b17be9`（GitHub compare main...main 返回值）。
- Frontend main：`56e0a356e2677940711abd7a275ee07ed405a30b`。
- Frontend exact-main push CI：Run #2695 / `47364789587`，结论 FAILURE。
  - Typecheck and build：FAILURE。
  - Authenticated AI Studio and video E2E：SKIPPED。
  - Authenticated AI Development Workbench isolation E2E：SKIPPED。
  - Job steps API 未返回可用步骤明细，失败具体原因尚未确认。

## AI Studio

### 已进入前端主线的改动

- PR #366：恢复 AI 助手顶部导航，已合入。
- PR #367：增加全权限 AI 顶部导航回归保护，已合入。
- PR #364：AI Configuration 与 AI Studio 同级菜单层级保护，已合入。
- PR #370：共享 AI 环境配置归一，已合入；其 exact-head Run #2690 / `47355653741` 的 Typecheck and build FAILURE，AI Studio/video E2E 与 AI Dev isolation E2E 均 SKIPPED。
- 既有 AI Studio 前端工作流历史恢复、版本 lineage 展开请求去重等改动已进入主线（PR #342、#344）。

### 仍未验收 / 待推进

- P0 菜单页面 500：Issue #1192 仍 OPEN。真实部署 Gateway readiness、七个菜单页面/API 逐项回归、AI Chat 与 AI Dev 菜单/权限隔离均无当前精确部署证据，状态 NOT RUN。
- ComfyUI 输入图片 staging：Issue #982 仍 OPEN。历史 exact-tree 单测与 PostgreSQL 授权 IT 有通过记录，但真实 ComfyUI 上传、I2I/Inpaint/IP-Adapter workflow readback、半成品清理/idempotency 与 live provider 故障恢复仍未验收。
- ComfyUI 运行时配置 API：Issue #1284 OPEN。当前 UI 仅展示有效状态和部署配置来源；后端 PR #1282 已关闭但未合并。不可先开放任意 endpoint 编辑能力；需要平台级权限、审计、版本并发控制、Secret Vault 引用、SSRF/egress 限制、last-known-good 与执行 affinity 保持。
- 图像真实推理：Issue #858 OPEN。单测/合同测试不等于 SD1.5/SDXL T2I、I2I、Inpaint、Upscale、ControlNet、IPAdapter 真实推理验收。
- 视频真实闭环：Issue #856 OPEN。Range 服务端测试有历史通过证据，但 Chromium seek/HAR/decode、Wan T2V/I2V 真实生成、MP4 ingest/ffprobe/playback、GPU/VRAM 仍 NOT RUN。
- Upscale 模型倍率绑定：Issue #863 OPEN；需将实际部署模型能力纳入可信 registry，未知模型 fail-closed。
- Upscale execution capability snapshot 与 Hybrid stage admission：Issue #901、#899 OPEN；已有实现/测试存在，但精确本地 PostgreSQL 并发、撤销/重审/version drift 和生产路径验收仍需补齐。

## AI Dev

### 已有实现与进入主线的能力

- 七阶段模型路由 CRUD 与任务创建时不可变路由快照已有实现。
- PLAN_DESIGN 已连接规划推理。
- CODE_IMPLEMENTATION 已有补丁提案切片，但不直接写工作区。
- CODE_REVIEW 已有独立审查推理，结果为 advisory evidence，不改变人工审批状态。
- REQUIREMENT_ANALYSIS 首个运行时切片与 V223 已在主线，但完整 PostgreSQL/API tenant isolation、快照不变性和并发验收未完成。
- TEST_DESIGN V225 与 ACCEPTANCE_ANALYSIS V226 的部分能力已合入；证据评估器按 exact SHA 和证据摘要执行 fail-closed 规则。仍不能将模型文本当作执行结果。
- 前端 PR #357（需求分析评审流程）与 #358（Git 连接元数据状态）显示已合入。

### 仍未完成 / 待推进

- Issue #975 OPEN：阶段模型路由运行时剩余阶段、可信 TEST_EXECUTION Runner 与 ACCEPTANCE_ANALYSIS 持久化证据适配仍未形成完整闭环。测试执行必须由可信 Runner 提供退出码、日志和报告；LLM 不能生成 PASS。
- Issue #1193 OPEN：Worker v2 Stage Outbox Claim/Lease/Retry Dispatcher 与可信进程环境仍需完成；不得提前启用自动写入/自动晋升。
- Issue #971 OPEN：MCP Server 动态注册、作用域、受控工具权限。
- Issue #972 OPEN：功能插件 Registry、版本化能力声明与授权策略。
- Issue #973 OPEN：向量库连接、Embedding 配置与项目隔离检索。
- Issue #1055 OPEN：项目 Git 仓库只读集成与交付查询 API。
- Issue #853 OPEN：WorkspaceSnapshotProvider TOCTOU 防护与 PostgreSQL/R2DBC 集成验收。
- Issue #1290 安全日志：当前 main 的 TaskPlanningService 源码已不包含 PLAN_RAW/System.out 原始模型输出打印；TaskPlanningServiceTest 已有唯一哨兵文本不进入标准输出的回归断言。本轮已在 Issue 留言记录源码复核，但 exact-main 测试执行仍 NOT RUN，Issue 保持 OPEN，不标记 PASS。

## 共享 AI Configuration 与领域隔离

- 前端 PR #370 已合并共享环境配置归一；仍需结合失败的 exact-head CI 修复 Typecheck/build。
- Backend Issue #1303 仍 OPEN：AI Configuration、Chat、Studio、Dev 独立 schema/Flyway history、数据库权限和跨域访问拒绝验收尚未完成。
- 架构文档 PR #1302、ComfyUI V270 PR #1301 当前均为 closed / unmerged；不能视为领域拆分或运行时配置实现已进入主线。
- 通用环境变量/公共 Provider 配置集中在 AI Configuration；ComfyUI 媒体运行时配置与 LLM Provider 配置仍应分开归属。

## 本轮实际操作

1. 对 main 的 TaskPlanningService 做源码复核，确认原始模型输出打印语句已不存在。
2. 对 AI Dev Issue #1290 添加源码复核评论；Issue 保持 OPEN，测试状态 NOT RUN。
3. 对 AI Studio Issue #1192 添加前端导航变更与 CI/E2E 失败状态评论；Issue 保持 OPEN。
4. 复核前端 main exact SHA 与 CI Run #2695：构建失败，两个认证 E2E 被跳过。
5. 新增本中文 code-history 记录，作为后续接续工作的状态基线。

## 验收状态总表

| 项目 | 状态 |
|---|---|
| AI 助手顶部导航代码 | 已合入；目标环境回归 NOT RUN |
| AI Configuration 共享环境配置 | 已合入；exact-head CI FAILURE |
| AI Studio 七菜单真实部署回归 | NOT RUN |
| ComfyUI live staging / workflow readback | NOT RUN |
| 图像真实推理 | NOT RUN |
| Wan T2V/I2V 真实生成与播放 | NOT RUN |
| AI Dev 多阶段模型路由完整运行闭环 | 部分实现；NOT ACCEPTED |
| AI Dev 可信 TEST_EXECUTION Runner | NOT RUN / 未完成 |
| MCP / 插件 / 向量库 | 规划与部分接口/配置基础；未形成完整验收 |
| AI Dev 计划原始输出日志安全回归 | 源码已无打印语句；exact-main 测试 NOT RUN |
| 领域独立 schema/Flyway/权限隔离 | NOT RUN |

## 后续执行顺序

1. 先修复 Frontend main Typecheck/build FAILURE，恢复认证 AI Studio / AI Dev E2E 执行。
2. 独立处理 AI Studio 七菜单 500，完成 Gateway 与真实部署逐页证据。
3. 并行推进 ComfyUI staging live provider 与图像/视频真实推理验收，不等待 AI Dev。
4. AI Dev 并行完成可信 Runner、Worker v2、证据持久化和阶段运行路由。
5. MCP、插件、向量库先完成配置/权限/审计契约；Worker 沙箱、审批、网络策略验收前不开放实际工具执行。
6. 推进 AI Configuration / Chat / Studio / Dev 数据域拆分，保持 V269 等已发布 migration 不可变。
7. 所有验收绑定 exact SHA，失败、跳过、未执行分别记录；不以 PR 合入替代验收。


## 最新复核补充（2026-12-04 15:48）

### Frontend exact-main CI 深入诊断

- Run #2695（`47364789587`）仍为 FAILURE，精确 SHA 为 `56e0a356e2677940711abd7a275ee07ed405a30b`。
- Typecheck/build Job `145151528790`：创建于 15:26:10，完成于 15:26:12；GitHub Jobs API 返回 `steps=[]`、`runner_id=0`、无 runner_name。
- 两个认证 E2E Job 均因 `needs: build` 前置失败而 SKIPPED。
- Job 日志下载返回 BlobNotFound，Run Artifacts 列表为空；workflow 虽配置 always 上传诊断日志，但本次没有 Artifact 可供分析。
- 因此当前根因只能归类为 **Runner/Job 初始化或调度阶段失败（证据不足）**，不能归因于 TypeScript、ESLint 或 Vite 源码。Typecheck/build 本身没有可核验执行记录。
- 下一步：修复/确认 GitHub Actions Runner 初始化与日志产物可观测性，再对相同代码 SHA 触发可诊断构建；在获得真实步骤日志前，不做猜测性业务代码改动。

### PostgreSQL 基础设施主线状态更正

- Phase 1 PR #1345 已 merged，main 包含共享 `onevue-test-support` 基础模块；其 Maven、单测、PostgreSQL IT、生产依赖树验收仍 NOT_RUN。
- Phase 2 兼容适配与 namespace 相关代码通过 main 提交 `86997f57e67d67b7c638bf5004035a22fd4deb33` 进入主线；PR #1346 后续关闭/重开并改为 main base 后，当前差异只剩 Suite 覆盖审计器三文件，不能再把它描述为 Phase 2 实现 PR。
- Suite 审计器复核发现 Failsafe selector 正则转义错误：原实现不能正确识别 `-Dit.test` 及空格分隔形式。本轮已修正正则并补充空格分隔 Failsafe 测试；当前 8 项 unittest、全仓扫描、Maven/PostgreSQL 验收均 NOT_RUN。
- PR #1346 重新对齐 main，当前保持 Draft；不因代码已进入 main 而补记验收 PASS。


### Suite selector 修复回归补充

- 修复后的 Surefire/Failsafe selector 逻辑在临时目录做 8 个用例的隔离重放，8/8 PASS。
- 该隔离结果不等于仓库 exact-HEAD unittest；后者仍 NOT_RUN。Backend PR #1346 的新 CI Run 仍需等待并核对 Job。


## 最新主线复核（2026-12-04 15:53）

### 前端 AI Studio / AI Dev
- Frontend main 当前 HEAD：`eedbecce132814cd990202e964f75a42efd9d0e0`。
- 新增 AI Dev 七个页面标题、阶段路由新增按钮和模型任务资源画像页面的中英文国际化，变更已在 main。
- exact-SHA Run #2696（`47369115365`）FAILURE。Typecheck/build Job `145166902577` 创建与结束间隔约 2 秒，`steps=[]`、`runner_id=0`、无 runner_name；两个认证 E2E SKIPPED。未得到源码执行日志，不能归因于 TypeScript/ESLint/Vite。
- 当前结论：Runner/Job 初始化或调度失败，根因未明；源码 lint/build 与 E2E 均不可判 PASS。下一步需恢复 runner 可观测性和执行环境，再对精确 SHA 执行本地 TypeScript、ESLint、Build、认证 Playwright。

### 后端共享 PostgreSQL 测试
- PR #1346 已合并，merge commit `903ed4746d52442869f2968b57367b1d3b1ad7b8`；主线 HEAD 后续为 `6a8a317751f25c6729e39bdb2cd14a98e42c27e5`。
- 合并不等于验收：exact-HEAD unittest、全仓 Suite 扫描、Maven 编译、PostgreSQL IT、生产依赖树均 NOT_RUN。PR #1346 的 CI Run #8320 仍没有可用 Job 结果。
- 合并后的验收文档发现一个 Markdown 表格行包含字面量 `\\n`，已创建文档修复 Draft PR #1347，head `87ea9b73ee7743b8f3e5f061b000606088ece854`。该 PR 只修表格换行，不改变验收状态。
- AI Studio #1192 的七菜单部署 HTTP 500、ComfyUI staging #982 的 OneVue 租户上传与真实工作流消费仍未闭环；AI Dev #975/#1193 的可信 Runner、Worker v2 outbox claim/lease/retry 仍未完成。两条产品线继续独立推进。


## 本轮新增工作（2026-12-04 15:56）

- 后端 PR #1346 已 merged；发现并单独修复其审计报告表格换行错误，PR #1347 Draft，head `87ea9b73ee7743b8f3e5f061b000606088ece854`。
- 为避免“源码已登记但 CI 实际未执行”继续成为盲区，新增 PostgreSQL Surefire/Failsafe XML 报告核验器 PR #1348，head `a8215a2326138f6ba061410c5847a92710ee353c`。
- 核验器按真实 testcase classname 与源码 PostgreSQL IT 集合对照，并将失败、错误、跳过、缺类、空报告视为非完整执行；不输出失败正文和测试日志。
- 独立临时 harness 9/9 PASS；仓库 exact-HEAD unittest、真实 XML 报告对照、Maven/PostgreSQL IT 仍 NOT_RUN。PR #1348 保持 Draft，不接入阻断型 CI。
- Frontend exact-main Run #2696 仍 FAILURE 且无执行步骤；AI Studio / AI Dev 认证 E2E SKIPPED。AI Studio #1192/#982 与 AI Dev #975/#1193 按各自产品边界继续推进，不相互等待。


## AI Dev 工作台表格体验改进（2026-12-04 15:58）

- 新建前端 PR #372：`https://github.com/jake1012wj/onevue-admin/pull/372`，当前 HEAD `121712cd0bfe46628109c343c7f89dd9ab38c9d1`。
- 将工作台表格的横向/纵向滚动配置统一为共享 `AI_DEV_TABLE_SCROLL`，限制长表格视口高度；保留已有服务端分页回调。
- 需求追踪明细表此前关闭分页，本轮改为统一分页，避免明细量增加时无限拉长页面。
- 已静态确认六个工作台 section 容器本身具备纵向滚动布局；未叠加重复全局 CSS。
- TypeScript、ESLint、Build、组件测试、认证 Playwright 均 NOT_RUN；PR 保持 Draft。Frontend main Run #2696 仍因 Runner/Job 初始化阶段失败，不能替代本 PR exact-head 验收。


### AI Dev 工作台表格分页/滚动 exact-head 更新（2026-12-04）

- PR #372 增加中文验收记录，最新 HEAD：`a08e72a4b4bd65f27d7c663446e17291075945ca`。
- 静态扫描 16 个 Table：pagination 缺失 0、pagination=false 0、scroll 缺失 0；四个 section 页面容器具备纵向滚动。
- 旧代码 HEAD `121712cd0bfe46628109c343c7f89dd9ab38c9d1` 的 Run #2697（`47370762940`）FAILURE：Typecheck/build 无 steps，AI Dev 与 AI Studio 认证 E2E SKIPPED。
- 验收文档提交后最新 HEAD 尚无 check-run；TypeScript/ESLint/Build/Playwright 均 NOT_RUN。PR 保持 Draft。


## 最新精确 SHA 复核（2026-12-05）

### PR 与 CI 状态刷新

| 仓库/PR | 精确 HEAD | 当前状态 | 本轮核验 |
|---|---|---|---|
| Frontend #372 AI Dev 表格分页/滚动 | `a08e72a4b4bd65f27d7c663446e17291075945ca` | OPEN / Draft | Run #2698（`47371018847`）FAILURE；Typecheck/build Job `145173632538` 无执行步骤（steps=[]）；AI Studio/video 与 AI Dev isolation E2E 均 SKIPPED |
| Backend #1347 PostgreSQL 审计报告排版修复 | `87ea9b73ee7743b8f3e5f061b000606088ece854` | OPEN / Draft | Run #8322（`47369758318`）仍 QUEUED；Unit、Alert security smoke、PostgreSQL IT 三个 Job 均 QUEUED |
| Backend #1348 XML 执行报告核验器 | `a8215a2326138f6ba061410c5847a92710ee353c` | OPEN / Draft | Run #8323（`47370340899`）仍 QUEUED；PostgreSQL IT、Unit、Alert security smoke 三个 Job 均 QUEUED |
| Code-history #7 | `bcad0c127083fde29935164ac9998ea2e2b3f4fc` | OPEN / Draft | 当前 HEAD 无 workflow run |
| Code-history #8 | `8d5c0ee88ac2503f4afa0f229f23bff800c6ab8c` | OPEN / Draft | 当前 HEAD 无 workflow run |

### 结论与验收边界

- Frontend #372 的最新精确 HEAD 已有 CI Run，但失败 Job 没有任何步骤记录；不能将其归因为 TypeScript、ESLint、Vite 或表格实现错误，也不能记为构建通过。两个认证 E2E 因构建前置失败而跳过。
- Backend #1347/#1348 的 CI 仍排队，没有开始执行；不将 QUEUED 写成 PASS 或 FAIL。#1348 的 9/9 仅是此前隔离 harness 结果，不是仓库 exact-HEAD 测试结果。
- 五个 PR 均保持 Draft；本轮未合并任何尚未取得本地验收证据的变更。
- Code-history #7/#8 仍是开放草稿；其最新提交没有 CI 运行记录，不代表文档内容已通过验收。

### AI Studio / AI Dev 阻塞项再确认

- Backend #1192、#982、#1284、#975、#1193、#1303 均仍 OPEN。
- #1192 的七菜单真实目标环境 HTTP 回归与 Gateway readiness 仍 NOT RUN；不得把前端导航变更或模拟 E2E 当成修复证据。
- #982 的真实 ComfyUI staging 上传、租户资产关联/清理幂等和 I2I/Inpaint workflow readback 仍未验收；稳定错误分类的历史实现不代表真实 provider 闭环通过。
- #1284 的运行时 ComfyUI 配置仍必须保持只读展示，直到平台级授权、审计、版本并发、Secret Vault、SSRF/egress、last-known-good 和执行 affinity 保护具备真实验收。
- #975/#1193 的可信 Runner、持久化证据适配和 Worker v2 claim/lease/retry 仍未完成；不开放 MCP 任意工具执行、工作区自动写入或自动晋升。
- #1303 的 AI Configuration、Chat、Studio、Dev 独立 schema/Flyway/权限隔离仍未完成。通用环境变量与公共配置继续集中到 AI Configuration，Studio 媒体配置与 Dev 执行配置不得混域。

### 本轮执行记录

1. 刷新 Frontend #372、Backend #1347/#1348、Code-history #7/#8 的 PR 元数据与精确 HEAD。
2. 按每个 PR 当前 HEAD 查询 workflow runs，并展开最新失败/排队 Job。
3. 对 Frontend #372 失败 Job 再次读取步骤摘要，确认返回空数组；当前没有可用构建步骤证据。
4. 刷新 AI Studio / AI Dev 六项关键 Issue，确认均保持 OPEN，验收边界未改变。
5. 以上均为 GitHub 元数据与源码/流程状态复核；未执行本地 Maven、PostgreSQL、ComfyUI、浏览器或前端构建，相关项目保持 NOT RUN。


## 最新精确提交验收复核（2026-12-05 00:xx +0800）

### Frontend AI Dev PR #372 — exact HEAD Runner 复核

- PR #372 当前 HEAD：`a08e72a4b4bd65f27d7c663446e17291075945ca`。
- exact-HEAD Run #2698（`47371018847`）已完成，结论 FAILURE。
- Typecheck/build Job `145173632538`：创建后约 2 秒结束，GitHub Jobs API 显示 `steps=[]`、`runner_id=0`、`runner_name=""`；该 Job 使用 `ubuntu-latest`。没有 TypeScript、ESLint 或 Vite 实际执行证据。
- AI Studio/video E2E 与 AI Dev isolation E2E 均 SKIPPED，因 build 前置 Job 失败；不得记为 E2E FAIL，也不得记为 PASS。
- 当前分类：CI Runner/Job 初始化或调度异常（根因未明）；源码构建、组件测试、认证 E2E 均 NOT_RUN。PR #372 保持 Draft。
- Workflow 配置复核：build Job 使用 GitHub-hosted `ubuntu-latest`；两个 E2E Job 使用自托管标签 `self-hosted, macOS, ARM64, onevue-mac`。证据不足以归因于业务源码或确认具体平台根因。

### Backend PostgreSQL PR #1347 / #1348 — exact HEAD 调度状态

- PR #1347 HEAD `87ea9b73ee7743b8f3e5f061b000606088ece854`，Run #8322（`47369758318`）：Unit、Alert adapter security smoke、PostgreSQL integration 三个 Job 均 QUEUED，runner_id=0，尚未分配 Runner。
- PR #1348 HEAD `a8215a2326138f6ba061410c5847a92710ee353c`，Run #8323（`47370340899`）：Unit、Alert adapter security smoke、PostgreSQL integration 三个 Job 均 QUEUED，runner_id=0，尚未分配 Runner。
- 两个 PR 的隔离 harness 分别 8/8、9/9 PASS；仓库 exact-HEAD unittest、真实 XML 报告、Maven 编译、PostgreSQL IT 和生产依赖树仍 NOT_RUN。排队状态不是测试通过。

### 本轮验收结论

- 前端 #372 最新 HEAD 再次出现无步骤、无 Runner ID 的快速失败；后端 #1347/#1348 仍停留在 Runner 分配前。
- 优先恢复可执行验收环境：本地 exact-SHA TypeScript/ESLint/Build/Playwright 与 Maven/PostgreSQL 验收；远程 Actions 仅作辅助证据。
- AI Studio #1192（七菜单目标部署 HTTP 回归）与 #982（OneVue 租户 staging、I2I/Inpaint workflow 消费）仍分别 OPEN；AI Dev #975/#1193 的可信 Runner/Worker v2 仍分别 OPEN。两条产品线继续独立推进。


### Frontend CI workflow 配置级诊断补充（2026-12-05）

- 读取 PR #372 对应 Run #2698 的完整 run 元数据：workflow 为 `.github/workflows/frontend-ci.yml`，触发事件 `pull_request`，run 只持续约 4 秒（16:00:06 至 16:00:10 UTC），目标 SHA 与 PR HEAD 完全一致。
- 读取该 workflow 当前 main 版本：Typecheck/build Job 使用 GitHub 托管的 `ubuntu-latest`；两个认证 E2E Job 才使用私有 macOS self-hosted runner（labels: `self-hosted, macOS, ARM64, onevue-mac`）。因此本次构建 Job 在分配 runner 前失败，不能把原因归咎于私有 macOS runner，也不能将 E2E skipped 误判为 E2E 自身失败。
- workflow 已配置 Runner diagnostics、各阶段 tee 日志，以及 `if: always()` 的诊断 Artifact 上传；但 Run #2698 的 Artifact API 返回 `total_count=0`，Jobs API 返回空 steps。因为没有任何 step 启动，现有 step 级日志和 Artifact 上传步骤也没有机会执行。
- Workflow 本身状态为 active。当前可证实的范围是：**GitHub 托管 ubuntu-latest 构建 Job 在 runner/Job 初始化或调度阶段失败，根因未知**。无法从现有权限/证据确认 GitHub 平台侧原因；不做猜测性 workflow 或业务源码变更。
- 处置：保留 PR #372 Draft；改以可用本地环境对 exact SHA 执行 `npm ci`、`npx tsc -b --pretty false`、受影响文件 ESLint、`npx vite build` 和认证 Playwright。当前会话没有该仓库 checkout 与本地依赖/认证环境，因此这些命令均记为 NOT RUN，需在项目本机执行后回填 exact-SHA 证据。


## ComfyUI staging 源码闭环复核（2026-12-05，Backend main `6a8a317751f25c6729e39bdb2cd14a98e42c27e5`）

本轮重新检查 #982 对应当前 main 的 Controller、Provider Client 和测试源码，修正“尚未实现”与“已有实现但未验收”的混淆：

- `ComfyUiInputImageController` 已在 provider 上传前验证当前 tenant/user 对 assetId 的访问权；检查资产 size 与 SHA-256 元数据，并对上传字节做相同摘要校验。
- provider 文件名按 tenant/user/assetId/内容 SHA-256 派生稳定 UUID；同一输入重试覆盖同一文件名，具备 provider 文件级幂等基础。
- provider 上传 ACK 后，Controller 已调用 `view(filename, "", "input")` 回读，并校验长度与 SHA-256；不把单纯上传 ACK 当成 staging 成功。
- provider 错误分类与安全日志已有实现，避免回显 endpoint、响应正文和敏感数据。
- Controller 测试源码包含租户越权、摘要不匹配、幂等重试、provider readback 缺失/超时/内容不一致、MIME/大小限制等覆盖；Provider Client 测试源码包含文件名/目录校验、覆盖重试、HTTP/JSON/timeout/连接错误分类。

### 当前准确状态

| 能力 | 源码状态 | 当前精确 SHA 运行验收 |
|---|---|---|
| 租户资产授权与内容摘要绑定 | 已实现 | NOT RUN |
| 同一输入稳定 provider filename / overwrite 幂等 | 已实现 | NOT RUN |
| provider 上传后回读及字节摘要校验 | 已实现 | NOT RUN |
| 稳定 provider 错误映射 | 已实现 | NOT RUN |
| Ops 通用 ComfyUI upload/readback + LoadImage→SaveImage | 已有 2026-12-02 live smoke 证据 | 历史该 smoke lane PASS；不代表 OneVue authenticated endpoint |
| OneVue authenticated staging → I2I/Inpaint/IP-Adapter graph 保存/真实推理 | 未取得端到端证据 | NOT RUN |
| ComfyUI 输入文件自动清理 | BLOCKED | 无已验证 input delete API / provider janitor / 共享卷所有权契约 |

Backend main exact SHA 本轮只做源码检查；未运行 Maven/JUnit/PostgreSQL。历史 2026-11-29 测试 PASS 不自动外推到当前 SHA。清理能力继续禁止猜测文件路径或直接删除 provider 输入文件。

已将同样的源码状态更正和验收边界评论到 Backend Issue #982（评论 ID `7417436946`），Issue 继续 OPEN。下一步优先在真实部署环境用一次性 tenant asset 调用 OneVue authenticated staging endpoint，记录 assetId/provider filename/SHA，再执行同一 filename 的 I2I 与 Inpaint workflow readback；清理作为独立 provider contract 决策，不阻塞这条可验证链路。


## AI Dev Worker v2 状态机源码与文档一致性修复（2026-12-05）

本轮复核 Backend main `6a8a317751f25c6729e39bdb2cd14a98e42c27e5` 中的：
- `AiDevWorkerStageOutboxDispatcher`
- `AiDevWorkerStageOutboxDispatcherTest`
- `AiDevWorkerStageOutboxDispatcherPostgresIT`

确认已存在的状态机能力：原子 `SKIP LOCKED` claim、owner/token/expiry/attempt_count、owner+token+未过期 fencing、lease renew、retry release、确定性执行前拒绝、expired lease quarantine、unknown outcome receipt reconciliation、verified STAGED receipt 与失败回滚。PostgreSQL IT 源码包含 9 个测试场景。

发现两份 AI Dev 文档与当前实现漂移：旧文档把 expired lease 描述为自动 RETRY，并误称 PostgreSQL IT 不存在/缺少 receipt 测试。已按源码修订：
- `doc/ai-dev/WORKER_V2_STAGE_OUTBOX_DISPATCHER.md` -> commit `b5dcd7981fd2ff2df8557a3dd51f67856abd023a`
- `doc/ai-dev/WORKER_V2_STAGE_OUTBOX_POSTGRES_IT.md` -> commit `66ac73d184c839a8e0f483526e4ba0a8ec3e053f`

**关键安全语义：** expired lease 当前进入 outbox DEAD / intent OUTCOME_UNKNOWN，不自动 RETRY。这避免 Worker 已产生副作用但 ACK 丢失时重复投递。需要 verified receipt reconciliation，不得擅自恢复为自动重试。

Backend Issue #1193 已添加复核评论（ID `7417591730`）。这只是源码/文档一致性修复；exact-main Maven、隔离 PostgreSQL IT、真实 Backend↔Ops stdio 联合运行仍 NOT RUN。IT 会清空专用库的 stage outbox/intent，必须使用独立 `onevue_it_worker_stage`，不可复用开发/生产库或与其他 IT 并行共享。Worker 自动派发、active workspace 写入、自动应用/晋升继续 BLOCKED。


## AI Dev TEST_EXECUTION 当前主线双仓对账（2026-12-05）

本轮发现旧 acceptance 文档仍停留在 2026-11-28 的 V227/V229 早期阶段，称尚无 Grant issuer、审批 API、dispatch 和服务端结果持久化。该描述已不符合当前主线，已重新核对并追加纠正记录。

### 精确源码基线
- Backend main：`4672506fd9f26ec36447e2f4bd7d8027814649d2`
- Ops main：`ea76eff9b76df5111b4d8213d4e067765e0e581c`
- Ops Runner 源码 blob：`efc9d9ef10ceb6572a0a88bde5437fab50eb6b55`
- Ops Runner 测试 blob：`89c8a6f414240226fffc667dae7bae956a639776`

### 当前已实现源码
- Backend immutable Runner registry、服务端 Grant issuer、权限化 issue/approve/expire/revoke API。
- Grant 基于 tenant/task/runtime snapshot/project/workspace/唯一 APPLIED patch attempt 派生；expected HEAD 由服务端读取，不接受客户端伪造。
- 独立 dispatch API 和 service：多重部署配置门禁、独立权限、持久化 claim、Linux-only bounded stdio、allowlist 子进程环境、签名结果验证、grant 单次消费和结果证据持久化。
- Backend/Ops 结果协议已对齐 V2：`ONEVUE_AI_DEV_TEST_EXECUTION_RESULT_V2\\n`，逐条 testCases 签名；整体 PASS 必须有真实 PASS case、无 FAIL、exit code 0。
- Ops Runner 固定 python-unittest profile、DISPOSABLE workspace、exact clean HEAD、一次性 grant、bubblewrap/no-network、资源/输出限制；缺少 sandbox fail closed。

### 本轮文档修正
- Backend `doc/acceptance/AI_DEV_TRUSTED_TEST_EXECUTION_EVIDENCE_V227_LOCAL_ACCEPTANCE_20261128.md` 追加当前实现和缺口，commit `412dbc41b8e280d909b09613059b4606a0aa76da`。
- Ops `docs/acceptance/TEST_EXECUTION_RUNNER_V1_LOCAL_ACCEPTANCE_20261128.md` 追加当前 V2 协议状态，commit `4a9d1f7ab2227998c421a8a5db2e53914c35ae2c`。
- Backend Issue #975 已添加当前主线对账评论（ID `7417773759`）。

### 仍未完成的真实验收
- Backend exact-main Maven/JUnit、Grant issuer/lifecycle PostgreSQL IT：NOT RUN。
- Ops exact-main py_compile / unittest：NOT RUN。
- Linux bubblewrap 真实 PASS/FAIL、timeout/process-tree、resource-limit、恶意 workspace：NOT RUN。
- Backend↔Ops V2 HMAC + grant replay + signed result + evidence persistence 联合运行：NOT RUN。
- 当前源码树没有独立 `AiDevTestExecutionDispatchServiceTest`；应补服务层组合测试，覆盖 claim → process → verify → consume/persist 的成功、非零退出、超时、无效签名和持久化失败。
- ACCEPTANCE_ANALYSIS 读取 TEST_EXECUTION 持久化证据的适配器，以及 TEST_DESIGN case ID 到 Runner test ID 的审核映射尚未完成。
- TEST_EXECUTION 仍关闭，不能因为 dispatch 源码存在就开放生产执行。

本轮只做双仓源码/文档对账，不代表任何测试 PASS。AI Studio #982 的 authenticated staging → I2I/Inpaint 真实 workflow 仍为独立验收任务，不被 AI Dev 进展替代。


### 当前 exact-main Actions 结果补充（2026-12-05）

- Backend main `4672506fd9f26ec36447e2f4bd7d8027814649d2` push workflow run `47377848963`：结论 CANCELLED；Jobs API 返回空数组，没有可证明测试步骤启动的记录。Maven/JUnit 仍 NOT RUN。
- Ops main `ea76eff9b76df5111b4d8213d4e067765e0e581c` push workflow run `47369122306`：Python unit tests、Bash deployment regression、Python compile、JSON schema 四个 Job 均 FAILURE；Jobs API 的 steps 为 null，逐 Job steps 查询也为空。没有 Python 命令实际执行证据，不能把它记成代码测试 FAIL。
- 该证据只能归类为 Actions job/runner 初始化或调度阶段失败/取消，具体根因 UNKNOWN。Ops py_compile、unittest、Linux bubblewrap 和 Backend/Ops 联调均仍 NOT RUN。
- 不以空步骤的失败/取消触发代码回滚或修改业务实现；保持生产 Runner 禁用，转本地 Linux + PostgreSQL 精确 SHA 验收。


## AI Dev ACCEPTANCE_ANALYSIS / TEST_EXECUTION 再核对与历史结论纠偏（2026-12-05 00:55 +0800）

本轮沿 Backend 当前 main 的代码提交父节点核对真实实现。Backend main 当前 HEAD 为 `412dbc41b8e280d909b09613059b4606a0aa76da`，其代码父提交为 `9d8bdfe10dc2d37b955c74e18957fd7b893b5bcb`；本轮读取的业务源码与测试均来自该父提交，main 最新提交本身是验收文档更新。

### 重要纠偏：ACCEPTANCE_ANALYSIS 持久化适配器已经存在

此前记录“ACCEPTANCE_ANALYSIS 读取 TEST_EXECUTION 持久化证据的适配器尚未完成”不准确，现更正为**已实现源码，尚待精确 SHA 本地验收**：

- `AcceptanceAnalysisReceiptService` 直接从 tenant-scoped task、TEST_DESIGN stage analysis、`ai_dev_task_test_execution_evidence` 读取持久化记录；不是读取 LLM 自报文本。
- 通过 `AiDevTestExecutionResultVerifier` 验证 Runner 签名，并交叉绑定 tenant/task/project/workspace/target SHA/profile、runnerId、grantId、requestId、exitCode、testsRun、status、report SHA。
- `AcceptanceDesignCoverageResolver` 将 TEST_DESIGN 的 requirement/testCase/executionSelector 映射到 Runner `testCases[].testId`；映射不完整时返回 NOT_RUN，不猜测测试覆盖。
- `AcceptanceEvidenceEvaluator.evaluateRunnerTestCases` 依据映射与已验证 Runner case 结果评估 PASS/FAIL/NOT_RUN。
- 回执保存 evaluatorVersion、design/evidence IDs、target SHA、plan/design/report SHA、逐需求 lineage、verdict 和回执 SHA-256；采用事务、任务 advisory lock、唯一键幂等和冲突时原回执摘要校验。
- `latest` 查询按 tenant/task 隔离；Controller 分别要求 task:write 与 task:read 权限。失败回执的 rework 另有服务路径，不把 PASS/NOT_RUN 当作失败重做。

### 已存在测试源码（不代表已运行）

- `AcceptanceAnalysisReceiptServicePostgresIT` 覆盖签名 PASS、签名 FAIL、未签名/不可验证报告 NOT_RUN、最新回执 tenant scope、相同输入幂等、计划变更冲突、并发相同输入收敛、失败回执重做幂等，以及 PASS/NOT_RUN 不可创建重做任务。
- `AcceptanceAnalysisReceiptLineageTest` 覆盖需求 → TEST_DESIGN case → Runner selector 的 lineage，以及设计缺失/过期时不虚构覆盖。
- `AcceptanceAnalysisReceiptPostgresIT` 覆盖数据库唯一键、append-only trigger 和跨租户外键约束；注意该类的固定 evaluatorVersion=1 fixture 与当前服务 evaluatorVersion=2 不完全等价，不能把它当作当前服务完整验收。
- 以上 PostgreSQL IT 均未在本轮执行；其源码存在只说明测试已编写。

### TEST_EXECUTION 剩余真实缺口收敛

- `AiDevTestExecutionDispatchService` 已实现 claim → 子进程执行 → V2 签名/绑定验证 → consumeAndPersist；异常进入 OUTCOME_UNKNOWN 记录路径。
- Backend 测试树中仍没有独立 `AiDevTestExecutionDispatchServiceTest`。现有 ProcessTransport、RequestSigner、ResultVerifier 单测和 Grant Lifecycle PostgreSQL IT 不能代替 DispatchService 的组合编排测试。
- 下一项测试应注入 lifecycle、signer、transport、verifier、registry、secret provider，覆盖：成功结果完整消费并持久化；Runner 非零退出；超时/进程异常；伪造/错误签名；request/grant/runner 关联不一致；consume/persist 失败后的 UNKNOWN 与审计；tenant context 缺失；开关关闭时 Bean/API 不可用。测试断言不得泄漏 secret 或 stderr。
- 需要先检查实际 lifecycle API 与 fixture，再按项目 Mockito/Reactor 测试规范实现；本轮不凭空创建测试桩。

### 当前状态与处置

| 工作项 | 源码状态 | 本轮验收 |
|---|---|---|
| ACCEPTANCE_ANALYSIS 持久化读取与回执 API | 已实现 | NOT RUN |
| Runner V2 签名、目标绑定和逐 case 映射 | 已实现 | NOT RUN |
| 回执 tenant scope / 幂等 / append-only / rework IT | 测试源码存在 | NOT RUN |
| DispatchService 组合编排测试 | 缺失 | NOT RUN |
| Backend exact-SHA Maven/JUnit/PostgreSQL | 未执行 | NOT RUN |
| Backend ↔ Ops Linux Runner 联合验收 | 未执行 | NOT RUN |
| TEST_EXECUTION 生产执行开关 | 保持关闭 | BLOCKED |

**后续执行顺序：**先新增并运行 DispatchService 组合单测；再在专用 PostgreSQL IT DB 上运行 Grant Lifecycle 与 Acceptance Receipt IT；随后执行 Ops Linux bubblewrap Runner；最后做 Backend↔Ops V2 联合验收。ACCEPTANCE_ANALYSIS 的既有实现不再作为“未实现”重复开发，转为精确 SHA 验收与必要缺陷修复。AI Studio #982 的 authenticated staging → I2I/Inpaint 仍独立推进，不等待 AI Dev。

本轮仅完成源码/测试静态复核与文档纠偏；未运行 Maven、JUnit、PostgreSQL、Ops Runner 或真实 ComfyUI。所有对应验收继续为 NOT RUN，PR #8 保持 Draft。


### 文档更新后的 exact-commit CI 状态（2026-12-05 00:55 +0800）

- Backend main 文档提交 `412dbc41b8e280d909b09613059b4606a0aa76da` 对应 Run #8328 / `47378438382`：当前 pending；Jobs API 返回空数组。Maven/JUnit/PostgreSQL 尚无执行证据，继续 NOT RUN。
- Ops main 文档提交 `4a9d1f7ab2227998c421a8a5db2e53914c35ae2c` 对应 Run #1185 / `47378447435`：结论 FAILURE；Python unit tests、Bash deployment regression、JSON schema、Python compile 四个 Job 均无 steps（steps=null）。仍按 Runner/Job 初始化或调度阶段失败归类，根因 UNKNOWN；不能归因于源码测试断言。
- 本轮新增 Code-history #8 提交 `d280b680bcfe67a10a784d3dc2d0f601b8ee2d90`；PR #8 保持 OPEN / Draft，未合并。
- 以上是 GitHub workflow 调度元数据复核，不是本地验收。后端本地 Maven/PG 与 Ops 本地 Linux unittest/py_compile 仍 NOT RUN。


## 最新主线复核与 TEST_EXECUTION Dispatch 缺口（2026-12-05 01:00 +0800）

### 精确主线与 CI 状态

- Backend main HEAD：`412dbc41b8e280d909b09613059b4606a0aa76da`；该提交为可信 TEST_EXECUTION 主线实现对账文档提交。
- Ops main HEAD：`4a9d1f7ab2227998c421a8a5db2e53914c35ae2c`；本轮检查的 Runner 文件为根目录 `ai_dev_test_runner.py`，测试为 `tests/test_ai_dev_test_runner.py`。
- Ops exact-HEAD Run `47378447435`（push，HEAD 与 main 完全一致）FAILURE。Python unit tests、Bash deployment script regression、JSON schema validation、Python compile 四个 Job 均 FAILURE；Jobs API 的 steps 均为空数组，runner/job 初始化细节不可见。当前只能标记为 CI Job/Runner 初始化或调度失败、根因 UNKNOWN；不能据此认定 Python 断言或源码编译失败。Ops Runner 本地 py_compile、unittest、Linux bubblewrap/no-network 均 NOT RUN。
- Backend 最新 main Run `47378438382` 对应 HEAD `412dbc41b8e280d909b09613059b4606a0aa76da`，当前 PENDING，Jobs API 暂无 Job。较新的 Backend Run `47381129363` 对应 SHA `33558a4ee60ce1ad96dac279a5267ddec9e36e1d`，状态 QUEUED；不代表当前 HEAD 已验收。

### Dispatch 服务源码审查

- 主线存在 `AiDevTestExecutionDispatchService`，其执行顺序为：tenant context → 持久化 grant claim → boundedElastic 子进程执行 → 结果验证 → consume/persist；执行/校验异常会尝试记录 UNKNOWN，不自动重试执行。
- 服务会核对持久化 Grant SHA-256、grantId/requestId、tenant/project/workspace/profile、已应用 Patch provenance、Runner registry 绑定和 V2 签名结果相关性；Runner 环境仅从部署侧 SecretRef/注册信息构建。
- 当前测试树存在 `AiDevTestExecutionProcessTransportTest` 与 `AiDevTestExecutionGrantLifecyclePostgresIT`，但未发现独立的 `AiDevTestExecutionDispatchServiceTest`。因此 claim → 子进程 → HMAC 验证 → consume/persist 的服务层组合链尚无专门单元测试证据。
- 下一开发切片应先补 DispatchServiceTest，至少覆盖：成功签名结果、Runner 非零退出/结构化失败、超时、错误 HMAC/错误 requestId-grantId-runnerId、Grant digest/payload 绑定不一致、持久化成功、consume/persist 失败后 UNKNOWN 记录，以及 UNKNOWN 记录自身失败时的异常保留。测试必须 mock lifecycle/transport/secret provider/registry，不启动真实 Runner；真实进程和 PostgreSQL 仍分别由 transport test 与专用 IT 覆盖。
- 本轮仅完成源码静态审查，未新增或执行上述测试；不得将测试缺口写成已修复。

### 安全与验收边界

- TEST_EXECUTION dispatch/grants/trust 配置门禁保持关闭；不启用自动执行，不将模型文本当作测试结果，不开放 Worker 自动写工作区或自动晋升。
- Backend Maven/JUnit/PostgreSQL、Ops Linux Runner、Backend↔Ops V2 双端签名联合验收均 NOT RUN；AI Studio ComfyUI authenticated staging → I2I/Inpaint live workflow 仍 NOT RUN，保持与 AI Dev 独立并行。
- Code-history 只记录源码事实、测试缺口和精确 SHA；本 PR 继续 Draft，未合并。


## 2026-12-05 08:15 +0800：Dispatch fail-closed 测试切片与 Studio staging 入口复核

### AI Dev — 新增服务层安全边界测试 PR

- Backend 最新 main 基线：`3a5bb2d94a795ee6113fe2460b3abf630f430535`（grant lifecycle ownership 文档提交）。
- 新建 Draft PR #1350：`https://github.com/jake1012wj/onevue-webflux/pull/1350`，HEAD `4df9e02cad26a8d5a1792a664a84e8944d10e2a6`。
- 新增 `AiDevTestExecutionDispatchServiceTest`，4 项测试覆盖：缺失租户上下文不得 claim；空 Grant ID 在 tenant context 前拒绝；Runner registry tenant 不匹配必须记录 OUTCOME_UNKNOWN 且不得 consume；持久化 Grant SHA-256 不匹配时不得解析任何 Secret 或消费结果。
- 测试刻意在启动外部 Runner 前终止，覆盖 fail-closed 前置边界；不冒充成功执行、真实 Linux/bubblewrap、HMAC 完整响应或 PostgreSQL 持久化验收。
- PR 创建后尚无 workflow run；Maven/JUnit exact-HEAD 为 NOT RUN，PR 保持 Draft。后续仍需扩展成功签名结果→consume/persist、Runner 非零退出/超时、无效 HMAC/关联 ID、consume/persist 失败及 UNKNOWN 审计失败。

### AI Studio — ComfyUI staging 入口与回读契约复核

- Backend main 的上传入口为 `POST /ai/v1/studio/providers/comfyui/input-images`，要求 multipart 字段 `file`、租户素材 `assetId`，认证用户上下文和 `ai:studio:workflow:write` 权限；单图上限 20 MiB，仅 PNG/JPEG/WebP。
- 上传前从素材服务按 tenantId/userId/assetId 校验 staging 存在、size 和 SHA-256；重新计算上传 bytes 摘要，内容不匹配返回冲突，不向 ComfyUI 上传。
- Provider 文件名由 tenant/user/asset/content SHA 派生的稳定 UUID 生成，同一素材同一内容重试覆盖同一输入对象；上传成功后再通过 Provider `view(filename, subfolder="", type="input")` 回读并核对字节长度与 SHA-256，不能只把上传 ACK 当作成功。
- 当前 `ComfyUiInputImageControllerTest` 源码已覆盖 MIME/signature、20 MiB 边界、幂等文件名、素材租户授权、缺失/异常元数据、内容校验和 provider view 回读路径；这些是源码测试，不等于 exact-main JUnit 已运行，也不等于目标 ComfyUI 的真实 workflow 消费通过。
- Issue #982 继续 OPEN；OneVue 认证上传→真实 I2I/Inpaint/IP-Adapter workflow 消费、provider readback、错误恢复和 staging 清理仍 NOT RUN。未确认 ComfyUI 原生删除/生命周期接口前不执行猜测性文件删除。

### 当前验收纪律

- AI Dev PR #1350 与 Code-history PR #8 均保持 Draft；未合并。
- Backend exact-HEAD Maven/JUnit/PostgreSQL、Ops Linux Runner 和双端 V2 联合验收仍 NOT RUN；CI 若没有步骤/Runner 证据，只记录调度异常，不归因业务源码。
- AI Studio live provider / workflow 继续与 AI Dev 独立并行，不因 TEST_EXECUTION 阻塞而停工。


## 2026-12-05 08:45 +0800：PR #1350 CI 首次启动与测试源码复核

- PR #1350 HEAD 仍为 `4df9e02cad26a8d5a1792a664a84e8944d10e2a6`，base main 精确 SHA `3a5bb2d94a795ee6113fe2460b3abf630f430535`，PR Draft、未合并。
- 对新增 `AiDevTestExecutionDispatchServiceTest` 与主线 DispatchService / GrantLifecycle / RunnerRegistry / Properties 逐项核对：DispatchClaim 构造字段顺序与类型匹配；RunnerRegistration 以 runnerId 为注册索引，测试 claim 与 registry 均使用 `onevue-bwrap-v1`；租户上下文缺失时使用框架 `TENANT-CONTEXT-MISSING` 错误路径；Grant digest 校验发生在 Secret resolve 和 transport 之前。当前测试用例的断言与服务实现顺序一致。
- 精确 PR workflow Run `47453189537` 已启动。PostgreSQL integration tests Job `145459932956` 正在执行，Job 步骤已进入 Auth persistence/MFA concurrency IT；Flyway empty/upgrade IT 与 Ollama model lifecycle PostgreSQL IT 已显示成功。Unit tests Job `145459933382` 与 Alert adapter security smoke Job `145459933358` 仍 QUEUED，尚无步骤。
- 因 Unit tests Job 尚未运行，新增 DispatchServiceTest 尚未取得编译/执行结果；不能因同一 workflow 的 PostgreSQL 其他套件通过而标记该单测 PASS。PostgreSQL 当前套件也不是 TEST_EXECUTION Grant Lifecycle IT 的替代证据。
- 下一步等 exact-HEAD Unit tests Job 实际开始并检查 DispatchServiceTest 结果；如编译/测试失败，按真实日志修复并更新 PR。PR 继续 Draft。


## 2026-12-05 09:05 +0800：AI Studio 实际执行链与素材上传入口差异审查

### 关键发现：Editor staging API 与 Hybrid 执行器不是同一条上传路径

- Editor/API 路径：`ComfyUiInputImageController.upload` 接收 `assetId + file`，校验租户/用户素材归属、元数据 size/SHA-256、图片签名和 20 MiB 限额；以 tenant/user/asset/content digest 派生稳定文件名；调用 Provider upload（overwrite=true），随后通过 `view(filename, subfolder="", type="input")` 回读并校验字节长度与 SHA-256。`ComfyUiInputImageControllerTest` 已有同内容重试复用文件名、租户素材授权、摘要不匹配、readback mismatch/empty/timeout 等源码测试。
- 实际 Hybrid workflow 执行路径：`HybridComfyUiSubgraphWorker.resolveInputAssets` 从 `AiStudioInputAssetClient.download(executionId, assetId)` 重新获取执行期固定素材，执行图像签名/尺寸/预算校验；随后用随机 UUID 文件名调用 `uploadProvider.uploadInputImage(filename, mediaType, bytes)`，将返回的 provider filename 写入 `comfyui.load_image` 节点参数；后续 `ComfyUiWorkflowCompiler.compileSubgraph` 编译 prompt，`ComfyUiProviderClientImpl.submitPrompt` 调用 ComfyUI `/prompt`。
- 重要差异：Hybrid 执行路径当前没有复用 Editor staging 的稳定文件名/overwrite 语义，也没有在 `/prompt` 提交前对刚上传的 input 文件执行 `/view` 回读校验。因此 Editor staging API 的 readback 测试不能代表实际 Hybrid I2I/Inpaint workflow 的 provider 输入可读性验收。
- 不将此差异误判为已发生的数据损坏：当前是执行路径缺少同等回读证据/幂等补偿的验收缺口。不得仅凭上传 ACK 推断 workflow 已消费输入。

### 下一步实施与验收切片

1. 为 Hybrid worker 增加 Provider input readback 校验：上传后、编译/提交 `/prompt` 前，按 `filename + type=input` 读取回 Provider 字节流，限制 20 MiB、释放所有 DataBuffer，并核对长度和 SHA-256；失败时 fail closed，不提交 prompt。
2. 文件命名策略需要与 execution/stage attempt 稳定身份绑定，支持重试复用；不能跨租户/执行混用，也不能仅依赖随机 UUID 声称幂等。
3. 新增 worker 单测：回读匹配后才允许编译/提交；回读空流/超限/摘要不匹配/timeout 时不得调用 `submitPrompt`；验证 DataBuffer release；重复 stage attempt 的重试文件身份稳定。
4. 继续遵守 staged submission fence：回读完成后仍必须经过 `beginHybridComfyUiStageSubmission` 最终提交栅栏；回读通过不等于允许绕过租约/资源准入。
5. 真实验收：OneVue tenant asset → execution download → ComfyUI upload → `/view?type=input` readback → `/prompt` → I2I/Inpaint/IP-Adapter 输出持久化；记录 executionId、stageAttemptId、promptId、输入 SHA、输出 assetId。无真实环境时 NOT_RUN。
6. 暂不做 Provider orphan cleanup；需先验证 ComfyUI 删除接口/共享 volume 所有权和生命周期契约。

### AI Dev CI 状态复核

- PR #1350 HEAD `4df9e02cad26a8d5a1792a664a84e8944d10e2a6` 仍 Draft。Run `47453189537` PostgreSQL integration Job 继续执行；Unit tests Job `145459933382` 仍 QUEUED，DispatchServiceTest exact-HEAD 编译与执行仍 NOT_RUN。
- 本轮只做源码路径审查与验收缺口分解，没有把静态检查标记为 Maven/JUnit 或真实 Provider PASS。


## 2026-12-05 09:25 +0800：AI Studio Hybrid 输入回读校验实现切片

- 新建 Backend Draft PR #1351：https://github.com/jake1012wj/onevue-webflux/pull/1351，分支 `feat/ai-studio-hybrid-input-readback`，当前 HEAD `2973b38c10b5d2f648ba06699911a210658aa220`，base main `3a5bb2d94a795ee6113fe2460b3abf630f430535`。PR 未合并，保持 Draft。
- 修改 `HybridComfyUiSubgraphWorker.resolveInputAssets`：上传前按 tenantId + executionId + nodeId + 内容 SHA-256 派生稳定 UUID 文件名；使用 Provider overwrite=true，确保同一执行节点相同输入在重试时复用同一 provider 对象。该实现身份范围是租户/执行/节点/内容，不跨执行复用；当前 `resolveInputAssets` 不接收 stageAttemptId，因此不声称文件名绑定 stageAttemptId。
- Provider 上传 ACK 后，立即调用 `view(filename, "", "input")`，在 workflow compile 和 `/prompt` 之前执行回读；20 MiB 有界 join、30 秒超时、DataBuffer finally release、长度和 SHA-256 双重校验。空回读、超限、超时、无效 filename 或摘要不匹配均失败，不会将该文件名写入最终执行计划，因此后续不会提交 prompt。
- 更新 `HybridComfyUiSubgraphWorkerTest`：成功回读后替换 `comfyui.load_image` filename；增加 readback 内容不匹配拒绝测试。仍需补齐空流、超限、timeout、DataBuffer release 和重复执行稳定命名等更细粒度测试。
- 当前仅有静态源码核对；PR #1351 exact-HEAD Maven/JUnit 尚未运行（NOT_RUN），真实 ComfyUI upload → `/view` → `/prompt` → I2I/Inpaint/IP-Adapter 输出持久化也仍 NOT_RUN。必须等待 PR CI / 本地验收结果，不能标记 PASS。
- 该改动仍在原有 Hybrid dispatch/资源准入/租约/`beginHybridComfyUiStageSubmission` 提交栅栏之内；readback 不是绕过提交栅栏的授权。真实环境验收前不清理 provider 文件，也不开放生产门禁。
- AI Dev PR #1350：最新复核时 PostgreSQL integration Job `145459932956` 的 Flyway、Ollama、Auth/MFA、tenant role、routing、Redis、AI Studio workflow persistence、AI Dev snapshot/acceptance receipt、AI Configuration migration、AI Redis 等步骤已显示成功；File object staging/cleanup IT 正在执行。Unit tests Job `145459933382` 与 Alert adapter smoke `145459933358` 仍 QUEUED，新增 DispatchServiceTest 仍 NOT_RUN。不得将 PostgreSQL 其他套件成功替代该单测证据。


## 2026-12-05 09:40 +0800：AI Dev 架构守卫失败定位与 Provider 装配归层

- PR #1350 exact PR workflow Run `47453189537` 已完成 PostgreSQL integration Job `145459932956`（conclusion SUCCESS）；Flyway empty/upgrade、Ollama model lifecycle、Auth/MFA、租户隔离、PostgreSQL routing、Redis、AI Studio workflow persistence、AI Dev snapshot/acceptance receipt、AI Configuration migration、AI Redis、File object staging/cleanup 等步骤均成功。
- 同 Run 的 Unit tests Job `145459933382` 为 FAILURE，但失败发生在步骤 `Verify AI domain and database boundaries`，不是 Maven/JUnit。日志：`AiDevProviderConfiguration.java` 被报告为业务领域新增 Provider 数据库实现直接构造；随后 Maven setup、`Run unit tests`、OneVue model Agent tests、WAL retention 均 SKIPPED；报告目录 `target` 不存在，JUnit 总计 0 tests。故 PR #1350 的新增 DispatchServiceTest 仍 NOT_RUN。
- 根因定位：`AiDevApplication` 明确将组件扫描限定为 `com.onevue.ai.dev`，所以 Core 的兼容 Provider 组件不会自动扫描；`AiDevProviderConfiguration` 为补 Bean 手工 `new TenantProviderConfigurationStore(DatabaseClient)` 和 `new TenantProviderRegistry(DatabaseClient)`，违反架构守卫中业务域不得直接构造 Core 数据库实现的规则。不能通过把该文件登记为历史债务或放宽守卫掩盖。
- 新建 Draft PR #1352：https://github.com/jake1012wj/onevue-webflux/pull/1352。移除 AI Dev 直接构造配置，在 AI Core 新增 `LegacyProviderFallbackConfiguration` 集中导入 Store/Registry/Management Adapter；AI Dev 应用显式 Import Core 配置，仍保持窄范围组件扫描，不引入 AI Studio。兼容 Bean 仍受已有 `LegacyProviderFallbackCondition` 各自控制。
- PR #1352 仍需 CI 验证 architecture guard、AI Dev Spring Bean wiring 与 Maven/JUnit；尚未标记 PASS。PR #1350 继续 Draft，待 #1352 修复合并或将等效修复整合到其验收基线后重新运行。PostgreSQL Job 的 SUCCESS 不能替代 Unit Job 的失败门禁。


## 2026-12-05 09:48 +0800：本轮 PR 验收队列复核

- AI Studio PR #1351 exact HEAD `2973b38c10b5d2f648ba06699911a210658aa220` 已触发 backend-ci Run `47453866789`（Run #8332），当前 QUEUED；目前没有编译、单测或真实 provider 结果。PR 继续 Draft。
- AI Dev 架构修复 PR #1352 exact HEAD `dde9eeae96ed63b8bc02cb24feb7179d93b5a0bf` 暂未返回 workflow run；架构守卫和 Bean wiring 均待验收。PR 继续 Draft。
- AI Dev PR #1350 Run `47453189537` PostgreSQL Job SUCCESS，但 Unit tests Job 因架构守卫失败而未运行 Maven/JUnit。已在 PR #1350 留言说明根因和 PR #1352 修复路径；DispatchServiceTest 仍 NOT_RUN。


## 2026-12-05 10:02 +0800：PR #1351 CI 运行中状态

- AI Studio PR #1351 Run `47453866789`：PostgreSQL integration Job `145462255506` 正在执行，Flyway empty/upgrade、Ollama model lifecycle、Auth/MFA、租户隔离、PostgreSQL routing、Redis session/limiter 已成功；当前执行到 AI Studio workflow persistence IT。Unit tests Job `145462255891` 与 Alert adapter security smoke Job `145462255896` 仍 QUEUED。
- PR #1351 的 worker 单测尚未执行；PostgreSQL Job 即使最终成功也不能替代 Worker JUnit。继续等待 Unit Job 实际开始并检查 compile/test 结果。
- AI Dev PR #1352 暂无 workflow run；不得提前判断架构守卫通过。PR #1350 原 Run 的架构守卫失败根因已确认，JUnit 仍 NOT_RUN。


## 2026-12-05 10:20 +0800：AI Studio / AI Dev 回归测试矩阵扩展

### AI Studio PR #1351
- Hybrid readback 测试进一步扩展：成功回读、同一 execution/node/content 重试稳定文件名（同一测试重复执行两次并核对 upload/view 次数）、回读摘要不匹配、空回读、超时、超过 20 MiB、PooledDataBuffer 释放。
- 修正成功测试的 Provider API verify，明确匹配 `uploadInputImage(..., overwrite=true)`，并验证 `view(filename, "", "input")` 被调用；回读失败场景验证 WorkflowCompiler 无交互，避免把 `resolveInputAssets` 测试误写成对 `submitPrompt` 的直接验证。
- 最新 PR HEAD `656fa9fce70b95201a0b529b9e83857d7936c8a5`，PR 仍 Draft。Run `47454529066`（#8341）正在排队，运行提交 SHA `a9d869f8f6e591b83a08d291fc929b2e1add2d61`，早于最新 HEAD；此前多次 push 导致旧 Run 被并发策略取消。最新 HEAD exact check 仍需确认，Maven/JUnit 不可提前标 PASS。
- 上述新增测试源代码尚未在 exact latest HEAD 上运行；真实 ComfyUI upload/readback/prompt/I2I/Inpaint 持久化仍 NOT_RUN。

### AI Dev PR #1352
- Provider fallback 条件测试从临时测试配置改为直接加载生产 `LegacyProviderFallbackConfiguration`，覆盖未配置、仅配置 datasource、仅配置 Flyway、两套连接完整时禁用，以及任一必填凭据为空时回退；同时验证 `ProviderConfigurationManagement` 与 `ProviderRuntimeLookup` 两个 Port 均只有一个 Bean。
- 最新 PR HEAD `e7ab55e6d52d4ff80e074ab8282ecb85da918d44`，Run `47454333943`（#8335）处于 pending；之前 `47454317915` 因后续 push 被取消。架构守卫、Spring Bean、Maven/JUnit 仍待 CI。
- PR #1350 的 DispatchServiceTest 仍 NOT_RUN；只有在 #1352 的架构边界修复通过后，才恢复 #1350 的 Maven/JUnit 精确验收。TEST_EXECUTION 生产门禁继续关闭。

### 本轮执行约束
- 因同一分支连续提交触发 CI concurrency cancellation，本轮停止继续向这两个分支追加小提交，先等待最新稳定 HEAD 的验收结果，避免继续制造被取消的重复 Run。
- 所有 PR 仍 Draft，未合并；AI Studio 与 AI Dev 仍并行推进，真实 provider 与 Runner 环境缺失的验收继续标 NOT_RUN。


## 2026-12-05 10:35 +0800：最新验收复核与测试断言修正

### AI Dev PR #1352
- 复核 Provider fallback 的生产配置与条件：`LegacyProviderFallbackConfiguration` 导入三个带 `LegacyProviderFallbackCondition` 的 Core 组件；条件要求 datasource URL/user/password 与 Flyway URL/user/password 六项全部非空，才关闭旧回退。AI Dev 应用显式 `@Import` 配置，仍维持 `scanBasePackages=com.onevue.ai.dev`。
- Run `47454070500`（#8333）对应事件 SHA `dde9eeae96ed63b8bc02cb24feb7179d93b5a0bf`，架构守卫与 Maven module reference 检查均 SUCCESS；Unit tests Job 已开始执行 `Run unit tests`，结果尚未返回。此事件 SHA 早于当前 PR HEAD `e7ab55e6d52d4ff80e074ab8282ecb85da918d44`，因此只能作为旧提交的局部证据，不能标记最新 PR 验收通过。
- 当前 PR HEAD exact Run `47454333943`（#8335）仍 pending，未取得其 jobs/steps 结果。最新 Provider fallback 测试源码直接导入生产配置，覆盖无配置、仅 datasource、仅 Flyway、六项完整、逐项空白及两个应用 Port 的唯一 Bean。

### AI Studio PR #1351
- 复核 `rehydratesPinnedOneVueImageIntoComfyUiFilenameWithoutChangingAssetMetadata`：该测试调用 `resolveInputAssets` 两次以证明 retry 稳定性，但原 Mockito verify 仍按一次下载/上传/回读断言，存在测试自身必然次数不匹配的缺陷。
- 已修正为下载、上传、回读各验证两次，并用 ArgumentCaptor 验证两次上传得到相同 staged filename；新提交 `13cecbb51ad4511bbe91c76ec4a5c2c493f0fc0b`。这项修正避免把正确的两次 retry 行为误判为失败，也真正验证了稳定命名。
- 最新 HEAD `13cecbb51ad4511bbe91c76ec4a5c2c493f0fc0b` 对应 Run `47454838258`（#8343），当前 pending；此前 HEAD `656fa9f...` 的 Run #8342 queued。最新测试尚未运行，不能标 PASS。
- Worker 生产实现已核对：`DataBufferUtils.join(..., 20 MiB)` 限制聚合大小，30 秒 timeout；成功聚合后 `DataBufferUtils.release`，比较长度和 SHA-256；limit/timeout 映射为明确失败，发生在替换节点输入名之前。仍需 CI 验证 DataBuffer mock 与 Reactor 行为。

### 验收口径
- AI Dev 旧提交 architecture guard PASS；旧提交 Unit tests IN_PROGRESS；最新提交待运行。
- AI Studio 最新提交 CI PENDING；重试次数断言修复后尚无编译/测试证据。
- 真实 ComfyUI workflow、TEST_EXECUTION Runner 联合验收仍 NOT_RUN；相关生产门禁不变。
- 两个功能 PR 继续 Draft，不合并未验收代码。


## 2026-12-05 10:42 +0800：AI Dev 旧提交 CI 阶段性通过证据

- Run `47454070500`（#8333）对应事件 SHA `dde9eeae96ed63b8bc02cb24feb7179d93b5a0bf`：Unit tests Job `145462949608` 已 SUCCESS；步骤 `Verify AI domain and database boundaries`、`Verify Maven modules referenced by PostgreSQL suites`、`Run unit tests`、`OneVue model Agent tests`、`WAL retention regression` 均 SUCCESS。Alert adapter security smoke Job `145462949903` SUCCESS。
- 同 Run 的 PostgreSQL integration Job `145462949996` 仍 IN_PROGRESS，已完成 runner/docker、依赖启动、数据库空库检查，正在 `Initialize schema`；Flyway empty/upgrade、AI Studio/AI Dev/AI Configuration 各 PG IT 仍待执行。
- 上述事件 SHA 仍早于 PR #1352 当前 HEAD `e7ab55e6d52d4ff80e074ab8282ecb85da918d44`，且早于后续 Provider fallback 测试覆盖扩展，因此记录为旧提交 Unit/Guard/Security PASS，PostgreSQL PENDING；不能代替最新 HEAD Run #8335 的验收。
- PR #1352 最新 HEAD Run `47454333943`（#8335）仍 pending，暂未返回 jobs。PR #1351 最新 HEAD `13cecbb51ad4511bbe91c76ec4a5c2c493f0fc0b` Run `47454838258`（#8343）pending。
- PR #1351 retry 稳定性测试断言已修复：两次执行时明确验证两次下载/上传/readback，并断言两个上传文件名相同。该最新改动尚未由 CI 执行。


## 2026-12-05 10:55 +0800：数据库测试环境共享抽象继续收敛

### AI Dev 测试环境去重 PR #1353
- 新建 Draft PR：https://github.com/jake1012wj/onevue-webflux/pull/1353，分支 `test/ai-dev-shared-postgres-environment`，HEAD `50fcc046d9b165568c6613e003630a45949928cb`。
- `onevue-ai-dev/src/test/java/com/onevue/ai/support/IntegrationTestEnvironment.java` 已删除本地重复的 PostgreSQL URL 解析、测试库安全校验、R2DBC 工厂创建和 disposable CI 数据库判定实现，统一委托 `onevue-test-support` 的 `PostgresIntegrationTestEnvironment`。
- Redis host/port/enable 校验和文件存储隔离路径仍留在 AI Dev 测试支持类中；这些是不同资源域，不应为了减少重复代码而强行塞进 PostgreSQL 抽象。
- 当前 PR 仅改测试支持类，不涉及生产代码、DDL/Flyway、AI Studio/AI Dev 功能接口或 TEST_EXECUTION 门禁。CI Run #8344（ID `47455402164`）已创建，当前三个 Job 均 queued；尚未编译/测试。

### 旧提交 PostgreSQL 集成回归进展
- AI Dev PR #1352 旧提交事件 SHA `dde9eeae96ed63b8bc02cb24feb7179d93b5a0bf` 的 Run #8333（ID `47454070500`）仍在执行 PostgreSQL integration Job。
- 已完成并 SUCCESS：空库检查、schema 初始化、剩余 Flyway migrations、管理员角色 seed、Flyway empty/upgrade IT、Ollama model lifecycle PG IT、Auth persistence/MFA concurrency、Tenant role isolation、PostgreSQL routing、Auth Redis session multi-instance、Auth Redis limiter、AI Studio workflow persistence、ComfyUI runtime summary、AI Studio resource estimate、AI Studio convergence/probe fencing、AI Dev snapshot lease/parent admission、AI Dev acceptance receipt、AI Configuration Provider dual-PostgreSQL migration、AI Redis shared-state。
- `File object staging and cleanup IT` 当前 IN_PROGRESS；尚不能把整个 PG integration Job 标记 PASS。
- 同一旧提交的 Unit tests、Model Agent tests、WAL retention regression、Alert adapter security smoke 已 SUCCESS。此证据不代表最新 PR #1352 HEAD `e7ab55e6d52d4ff80e074ab8282ecb85da918d44`；该 HEAD 的 Run #8335 仍 pending，PR #1351 最新 HEAD `13cecbb51ad4511bbe91c76ec4a5c2c493f0fc0b` 的 Run #8343 仍 pending。

### 当前约束
- PR #1351/#1352/#1353 全部 Draft；未合并。
- PR #1353 需要确认 AI Dev 代码对 `databaseName` 的所有调用均传入专用 `onevue_it*` URL；共享实现有意 fail-closed 拒绝非测试库。
- 当前还只完成 AI Dev wrapper 的统一；auth/file/common-database 模块仍有重复实现，需在确认依赖方向、调用语义和测试覆盖后分批迁移，不进行一次性大范围机械替换。


## 2026-12-05 11:02 +0800：AI Dev 旧提交全量 PostgreSQL Job 完成

- Run #8333（ID `47454070500`，事件 SHA `dde9eeae96ed63b8bc02cb24feb7179d93b5a0bf`）已从 IN_PROGRESS 转为 `completed / success`。
- PostgreSQL integration Job `145462949996` 的全部实质测试步骤均 SUCCESS，包括最后的 `File object staging and cleanup IT`；停止 CI 依赖、发布 per-suite summary、保留诊断也已完成。此前已确认 Unit tests、Alert adapter security smoke 均 SUCCESS，因此该旧提交的 backend-ci workflow 全部 Job 已成功。
- 该成功结果只归属于旧提交 `dde9eeae...`。当前 PR #1352 HEAD `e7ab55e6...` 对应 Run #8335 仍 pending；AI Studio PR #1351 HEAD `13cecbb5...` 对应 Run #8343 仍 pending；不能跨 SHA 移用验收结论。
- 新增数据库环境共享抽象 PR #1353 HEAD `50fcc046d9b165568c6613e003630a45949928cb` 对应 Run #8344（ID `47455402164`）三个 Job 均 queued，尚无编译或测试结果。


## 2026-12-05 11:15 +0800：PostgreSQL IT 连接工厂进一步统一

### PR #1353 第二阶段变更
- 在原有 `IntegrationTestEnvironment` PostgreSQL 逻辑委托基础上，继续将三个高价值 AI Dev PostgreSQL IT 的连接工厂创建迁移到共享入口：
  - `AcceptanceAnalysisReceiptPostgresIT`
  - `AiDevTestExecutionGrantLifecyclePostgresIT`
  - `SnapshotCaptureLeaseRepositoryPostgresIT`
- 三个测试现在统一调用 `IntegrationTestEnvironment.r2dbc("ONEVUE_IT_DB_URL", "ONEVUE_IT_DB_APP_USER", "ONEVUE_IT_DB_APP_PASSWORD", true)`；删除各自重复的 JDBC URL 解析、数据库名正则、ConnectionFactories/ConnectionFactoryOptions 组装和本地必填环境变量读取方法。
- `DatabaseClient`、`R2dbcTransactionManager`、`TransactionalOperator` 和业务 Fixture 仍在各测试内创建，未把不同测试的事务边界、append-only 证据保留、租户隔离或清理策略强行合并。下一阶段再评估抽取公共 DatabaseClient/事务 Fixture 时，需要先覆盖这些语义。
- `onevue-ai-dev/pom.xml` 已有 test scope `onevue-test-support` 依赖，未新增生产依赖。
- 最新 PR #1353 HEAD `3f6c328571113e7393d33a751fdc88e490a91bc0` 对应 Run #8348（ID `47455946148`）pending。中间快速提交产生的 Run #8346/#8347 cancelled，不作为验收；必须以 #8348 exact SHA 结果为准。
- 当前仍未执行本地 Maven/JUnit；共享入口对显式端口的要求比个别旧 IT 更严格，需由 CI 验证其测试环境 URL 均满足要求。

### 双产品线 CI 状态
- AI Studio PR #1351 最新 HEAD `13cecbb51ad4511bbe91c76ec4a5c2c493f0fc0b` Run #8343（47454838258）仍 pending。
- AI Dev Provider PR #1352 最新 HEAD `e7ab55e6d52d4ff80e074ab8282ecb85da918d44` Run #8335（47454333943）仍 queued。
- 旧 SHA `dde9eeae96ed63b8bc02cb24feb7179d93b5a0bf` 的 Run #8333 已全量 PASS，不能替代当前 PR HEAD 验收。


## 2026-12-05 13:10 +0800：AI Dev Provider 修复主线核实、PostgreSQL IT 第二批迁移

### Provider fallback 状态纠正
- PR #1352 已关闭且未合并（`merged=false`），不能继续显示为开放 Draft PR。
- 但代码已经进入 `main`：Core 配置提交 `4faa4add1476a646bbf1560933d5935984c59a1b`；测试文件的最新提交 `e7ab55e6d52d4ff80e074ab8282ecb85da918d44`。主线 `AiDevApplication` 已显式 `@Import(LegacyProviderFallbackConfiguration.class)`，仍保持 `scanBasePackages="com.onevue.ai.dev"`。
- PR #1352 原始最新 SHA 的 Run #8335 仍 QUEUED，未得到该提交 CI 结果；旧 SHA `dde9eeae...` 的全量 CI PASS 只证明旧提交。主线代码已落地，但 Provider 最新条件测试在 main 的独立 CI 证据仍待补齐。

### PR #1353 第二批共享 R2DBC 迁移
- 最新 HEAD `fb59ca99ba2ee45d53b87a903aad6ba925968020`，新增一个批次 commit，一次性迁移三个 registry IT，避免逐文件 push 造成多个 workflow cancellation：
  - `McpServerRegistryPostgresIT`
  - `PluginRegistryPostgresIT`
  - `VectorStoreRegistryPostgresIT`
- 三个测试原本各自解析 JDBC URL、从路径取数据库名、使用 ConnectionFactories/ConnectionFactoryOptions 组装连接并在类内读取环境变量。现统一使用 `IntegrationTestEnvironment.r2dbc(urlVar,userVar,passwordVar,true)`，删除各自重复的解析/工厂/必填变量实现。
- 原实现对缺省端口默认 5432；共享入口要求显式端口。这是有意 fail-closed 收紧，避免测试 URL 不完整时隐式连向默认端口。需 CI 验证工作流 URL 已显式提供端口。
- PR #1353 当前共迁移六个 IT；DatabaseClient、事务管理器、业务 Fixture 和数据清理仍留在各测试，未擅自统一不同事务语义。
- 精确 HEAD Run #8349（ID `47456530984`）状态 PENDING，尚无 Job；本地 Maven/JUnit NOT_RUN。此前 HEAD `3f6c3285...` 的 Run #8348 同样 pending，不能作为测试通过证据。

### AI Dev PostgreSQL IT 剩余迁移盘点
- `onevue-ai-dev/src/test` 当前共 126 个 Java 测试文件，其中识别到 18 个 `*PostgresIT`。
- 已有 `AcceptanceAnalysisReceiptServicePostgresIT` 直接使用共享 `PostgresIntegrationTestEnvironment`；本 PR 迁移的六个之外，仍有 MCP/Plugin/Vector 以外的 GitConnectionStatus、SessionTaskParentAdmission、TaskAgentProfileSnapshotDrift、TaskPlanningPauseCancel、TaskTestDesignReview、PatchApprovalLifecycle、WorkspaceBinding Lookup/Store、PromotionPersistence、GrantIssuer、WorkerStageOutboxDispatcher 等测试保留各自重复连接工厂实现。
- 后续应按相同连接构造形态分组迁移，保留特殊测试的 DDL helper、owner/admin 数据库连接和事务边界；不能机械替换所有 `ConnectionFactory`，尤其 WorkerStageOutboxDispatcher 使用额外 owner 连接。

### 当前 AI Studio / AI Dev CI
- AI Studio PR #1351 HEAD `13cecbb51ad4511bbe91c76ec4a5c2c493f0fc0b` Run #8343 仍 PENDING，无 Job；真实 ComfyUI E2E 仍 NOT_RUN。
- AI Dev Dispatch PR #1350 的旧 Run #8331 因架构守卫失败、JUnit 0 tests；架构边界修复现已在 main，需基于当前 main 重新触发精确 HEAD 验收，不能将旧失败等同于测试用例失败。
- PR #1353 继续 Draft；未合并。TEST_EXECUTION 生产门禁保持关闭。


## 2026-12-05 13:18 +0800：Provider 最新修复提交取得 Unit/Guard/Security PASS

- PR #1352 关闭前最新 HEAD `e7ab55e6d52d4ff80e074ab8282ecb85da918d44` 的 Run #8335（ID `47454333943`）现已完成两个 Job：
  - Unit tests Job `145467989420` SUCCESS：AI domain/database boundaries guard、Maven PostgreSQL module reference guard、Maven unit tests、OneVue model Agent tests、WAL retention regression 均 SUCCESS。
  - Alert adapter security smoke Job `145467989150` SUCCESS。
  - PostgreSQL integration Job `145467989430` 仍 QUEUED，尚无 steps；所以最新 Provider fallback 条件矩阵的 PostgreSQL 集成层仍待执行。
- 该 SHA 的生产配置和测试代码均已核对在 main；PR #1352 本身 closed/unmerged，不能把 PR 状态误报为 merged，也不能将 queued PG IT 标记通过。
- PR #1353 最新 HEAD `fb59ca99ba2ee45d53b87a903aad6ba925968020` Run #8349（ID `47456530984`）仍 PENDING 且无 jobs；第二批三个 Registry IT 迁移未获得 CI 结果。
- AI Studio PR #1351 HEAD `13cecbb51ad4511bbe91c76ec4a5c2c493f0fc0b` Run #8343（ID `47454838258`）状态 PENDING，已出现三个 queued jobs，尚未执行测试步骤。


## 2026-12-05 08:47 +0800：最新主线与双产品线进展续记

### 仓库基线
- Backend `onevue-webflux/main` 当前 HEAD：`96161078f23b1159241c97cea6ec0ba64b7b7a32`（`test(ai-dev): TEST_EXECUTION dispatch boundaries (#1350)`）。前一提交 `13aa5c514aaa1cb4de1ae404b59085658743f9e5` 为 Provider fallback wiring 主线提交；随后 main 又吸收了测试边界提交。
- 本轮通过 GitHub 仓库接口核对 PR、提交和 workflow run；这不是本地构建或运行验收。当前会话没有可访问的本地仓库工作区，因此 Maven/JUnit、浏览器和真实 ComfyUI 均不冒报 PASS。

### AI Dev：共享 PostgreSQL IT 环境
- Backend PR #1353 仍 OPEN / Draft，最新 HEAD 已推进至 `c751fc7ec5fd28692b0f36886579f754cb3b6f5b`，base SHA `3a5bb2d94a795ee6113fe2460b3abf630f430535`。
- 已迁移 9 个 PostgreSQL IT 的连接工厂创建到 `IntegrationTestEnvironment.r2dbc(...)`：AcceptanceAnalysisReceipt、AiDevTestExecutionGrantLifecycle、SnapshotCaptureLeaseRepository、McpServerRegistry、PluginRegistry、VectorStoreRegistry、GitConnectionStatus、SessionTaskParentAdmission、TaskPlanningPauseCancel。
- 保留各测试自己的 DatabaseClient、事务管理器、业务 Fixture、租户隔离和清理流程；不把 owner/admin 辅助连接、特殊 DDL 或 append-only 证据语义机械并入共享抽象。共享入口仅允许 `onevue_it*` 数据库、显式合法端口与独立凭据，拒绝内嵌凭据及非测试库。
- 最新精确 HEAD 对应 Run #8351（ID `47456981282`）目前 `pending`，尚无成功结论；本地 Maven/JUnit NOT_RUN。此前 SHA 的 CI 状态不得移用到此 HEAD。PR 保持 Draft，不合并。
- 后续继续盘点剩余 PostgreSQL IT，按连接构造形态分组迁移；对 WorkerStageOutboxDispatcher 等多连接/特殊权限测试单独设计，不做全仓字符串替换。

### AI Studio：ComfyUI 输入素材回读
- Backend PR #1351 仍 OPEN / Draft，HEAD `13cecbb51ad4511bbe91c76ec4a5c2c493f0fc0b`，Run #8343（ID `47454838258`）仍 `pending`。
- Hybrid I2I / Inpaint 上传后先通过 ComfyUI `/view?type=input` 回读，采用 20 MiB 有界聚合、30 秒超时、DataBuffer 释放，并核对长度与 SHA-256；空回读、超限、超时和内容不匹配均 fail closed。文件名由 tenant + execution + node + 内容 SHA-256 派生，重试复用对象。
- 当前 PR 的 Maven/JUnit exact-HEAD、真实 ComfyUI upload → readback → prompt → I2I/Inpaint 输出持久化均 NOT_RUN；不得把静态测试或旧 workflow 成功当作真实闭环验收。

### AI Dev：Provider fallback 与 dispatch 边界
- Provider fallback wiring 已在 main 提交 `13aa5c514aaa1cb4de1ae404b59085658743f9e5` 落地；相关测试提交 `e7ab55e6d52d4ff80e074ab8282ecb85da918d44` 已在 main 历史中。
- 精确 SHA `e7ab55e6...` 的 Run #8335：Unit/Guard/Maven unit/Agent/WAL 与 Alert adapter security smoke 两个 Job SUCCESS；PostgreSQL integration Job 仍 QUEUED。故只记录已成功的两个 Job，PostgreSQL 集成验收仍 NOT_RUN/待执行。
- 最新 main 包含 PR #1350 的 TEST_EXECUTION dispatch boundary 提交（#1350）；仍须用当前 main 精确 SHA 执行本地/可信 Runner 验收，模型输出不能代替真实退出码、日志和报告。生产 TEST_EXECUTION 门禁继续关闭。

### 本轮统一验收结论与下一批
- PR #1351、#1353：OPEN / Draft；各自最新 exact-HEAD workflow pending；本地 Maven/JUnit NOT_RUN；不合并、不标记完成。
- AI Studio 真实 ComfyUI 工作流和媒体输出持久化仍未验收；AI Dev PostgreSQL 共享入口迁移与 TEST_EXECUTION 可信执行闭环仍未验收。两条产品线继续并行，不互相阻塞。
- 下一批：先追踪 #1351/#1353 精确 SHA 的 workflow Job/steps 与失败日志；同步盘点剩余 PostgreSQL IT 的连接工厂形态并继续安全迁移；补齐 #1350 当前 main 的 dispatch 单测与可信 Runner 证据链；AI Studio 独立推进真实 ComfyUI staging/readback/生成/资产持久化。所有新功能继续登记中文 code-history，逐项写明仓库、分支、SHA、命令、退出码、原始日志及 NOT_RUN/FAIL/PASS。


## 2026-12-05 13:42 +0800：AI Dev 数据库 IT 累计十二项迁移；Dispatch PR 已合并

- PR #1353 第三批迁移：`GitConnectionStatusPostgresIT`、`SessionTaskParentAdmissionPostgresIT`、`TaskPlanningPauseCancelPostgresIT`。
- 第四批迁移：`TaskAgentProfileSnapshotDriftPostgresIT`、`TaskTestDesignReviewPostgresIT`、`AiDevPatchApprovalLifecyclePostgresIT`。
- 当前 PR #1353 最新 HEAD `390ba4ebef348901bceb792de3c56f254e1e4f68`，累计十二个 AI Dev PostgreSQL IT 使用 `IntegrationTestEnvironment.r2dbc(...)`。迁移保留原事务管理器、数据库函数 DDL、静态 ConnectionFactory、DatabaseClient、Fixture、清理和租户隔离。
- 最新 Run #8352（ID `47457129229`）精确匹配该 HEAD，状态 PENDING，无 Job；前序 #8351 因新提交取消，不计验收。本地 Maven/JUnit 未执行。

### TEST_EXECUTION Dispatch PR 状态纠正
- PR #1350 已于 `2026-12-05T00:46:29Z` 合并，merge commit `211d80c622849c374e74aa9ef3ad77caf996a3cb`。此前报告 closed/unmerged 是过期状态，现纠正为 MERGED。
- 该 PR 初始 Run #8331 的 Unit Job 在架构守卫处失败，Maven/JUnit 0 tests；PostgreSQL IT Job 成功。Provider 边界修复随后进入 main，因此旧失败不代表 Dispatch 单测失败或通过。
- 当前 DispatchServiceTest 有四类 fail-closed 测试：缺 TenantContext、空 Grant ID、Runner tenant 不匹配、Grant digest mismatch。成功消费/持久化、runner structured failure、timeout、invalid HMAC、correlation mismatch 和状态持久化故障仍待补充。TEST_EXECUTION 生产门禁继续关闭。

### AI Studio PR #1351 验收阻塞根因
- Run #8342 Unit Job 失败不是 Hybrid ComfyUI 测试断言失败，而是 PR merge checkout 仍包含旧 `AiDevProviderConfiguration.java`，架构守卫报告 Provider 数据库实现直接构造违规；Maven/JUnit 随后跳过，0 tests。
- PR #1351 基于旧 main SHA `3a5bb2d9...`，未同步 Provider fallback 边界修复。需要更新分支基线后重跑 exact-head CI；不能把该失败归因于 Hybrid 业务代码，也不能把 PostgreSQL Job PASS 当作 Unit PASS。
- Run #8343（HEAD `13cecbb5...`）三个 Job queued；真实 ComfyUI E2E 仍 NOT_RUN。


## 2026-12-05：共享测试入口 API 收敛与 AI Studio 回归断言整理

### AI Dev PostgreSQL 测试环境入口
- 在 backend PR #1353 中，将无语义作用的 `fromEnvironment` 布尔参数移除，明确命名 `IntegrationTestEnvironment.r2dbcFromEnvironment(urlVariable, userVariable, passwordVariable)`；保留字面凭据入口 `r2dbc(urlName, user, password)`，避免两种凭据来源混用。
- 12 个 PostgreSQL IT 统一使用显式环境变量入口；保留每个测试原有事务管理器、业务 Fixture、租户隔离、append-only 证据和清理逻辑。
- 最新 PR #1353 HEAD：`2956f8608d0f4cbdd1f39ea8b6755a4473c2b542`；Run #8356（ID `47457329620`）PENDING，尚无 Job 结果。本地 Maven/JUnit NOT_RUN。PR body 已同步更新最新 SHA 和验收状态。
- 共享入口继续要求显式合法端口、专用 `onevue_it*` 数据库和独立凭据；特殊 owner/admin 与 WorkerStageOutbox 多连接场景仍单独处理。

### AI Studio ComfyUI 输入回读
- 在 PR #1351 测试文件中删除一处重复的 `verifyNoInteractions(compiler)` 断言，避免冗余验证；其余成功、重试稳定命名、摘要不匹配、空回读、超时、20 MiB 上限和 pooled buffer 释放测试保持。
- 最新 PR #1351 HEAD：`e2dc1d18f068afd0081b94f0fee168f48fe5dd65`；Run #8357（ID `47457371191`）PENDING，尚无 Job 结果。本地 Maven/JUnit NOT_RUN，真实 ComfyUI 端到端 NOT_RUN。PR body 已同步更新最新 SHA 和验收状态。

### 当前验收纪律
- 本轮只进行了 GitHub 源码、PR diff、分支 SHA 与 workflow 元数据核对及小范围源码/测试清理；没有可用的本地仓库执行环境，不能声称 Maven/JUnit 或真实 ComfyUI 已通过。
- #1351、#1353 继续 Draft；不合并、不宣告完成。下一步以 #8356/#8357 精确 SHA 的 Job 和 step 结果为准，再处理实际编译或测试失败；数据库剩余 IT 继续按连接/事务形态分批迁移，不进行机械全仓替换。


## 2026-12-05：AI Studio 提交围栏回归断言纠偏

- 复查 PR #1351 的完整测试源码时发现：部分测试在已调用 compileSubgraph 的路径上被改成 verifyNoInteractions(compiler)，会把正确的“编译完成但禁止提交”流程误判为失败。
- 修正 doesNotSubmitAfterStagedInputUploadLosesSubmissionFence：补齐四参数 uploadInputImage(..., overwrite=true) stub 与 /view?type=input 回读数据；保留对 Compiler 成功编译的验证，并恢复对 Provider submitPrompt 不发生调用的断言。
- 修正 exact task profile admission 与 provider instance admission 测试：允许前置 compile，断言 stage submission 未开始且 Provider prompt 未提交。清除两处重复的 Compiler 无交互断言。
- PR #1351 最新 HEAD：c77e979f5d0efad0710699e26a42bf21fb931f1d。本次提交后尚未观察到 exact-SHA workflow run，CI 暂记 NOT_RUN / 待触发；本地 Maven/JUnit 和真实 ComfyUI E2E 均 NOT_RUN。PR body 已同步。
- 该修正避免将“禁止外部副作用”错误扩大为“禁止前置纯编译”；验收边界明确为：输入回读失败时不得编译/提交；提交围栏失败时允许前置 compile，但不得提交 Provider prompt 或接受 stage submission。


## 2026-12-05：AI Studio 精确 SHA 验收队列刷新

- PR #1351 最新 HEAD c77e979f5d0efad0710699e26a42bf21fb931f1d 已触发 CI Run #8358（ID 47457585113），当前 PENDING，尚无 Job 结果；此前 NOT_RUN 仅指提交后尚未观察到 workflow 的短暂窗口，现更新为 PENDING。
- PR #1353 最新 HEAD 2956f8608d0f4cbdd1f39ea8b6755a4473c2b542 对应 Run #8356（ID 47457329620）仍 PENDING，当前 jobs 列表为空。
- 两条 PR 均 OPEN / Draft，均未合并；本地 Maven/JUnit 仍 NOT_RUN，真实 ComfyUI E2E 仍 NOT_RUN。下一步继续追踪各自精确 SHA 的 Job 启动、步骤、退出码与日志。


## 2026-12-05：AI Dev PostgreSQL IT 第二阶段全量收敛

### 主线审计发现
- Backend main 基线：`9c7bad4d21b5f2ca1783403fc9efad9f5dd27ce2`，主线包含 `test(ai-dev): reuse shared PostgreSQL test environment (#1353)` 提交。
- 对 18 个 AI Dev `*PostgresIT` 逐一检查后发现，虽然第一阶段已把一批连接构造集中到共享 helper，但仍有 11 个 IT 保留直接 JDBC URL 解析/R2DBC 工厂构造；另有 6 个 IT 仍通过无意义的 `r2dbc(..., true)` 布尔参数调用 wrapper。故第一阶段 PR body 中“12 个迁移”的表述不代表 18 个 IT 已全量统一，第二阶段补齐剩余差异。
- 本轮没有把业务 Fixture、事务管理器、特殊 owner 权限、append-only 证据或清理逻辑强行统一；只统一 PostgreSQL 连接安全入口。

### Backend PR #1354
- 新分支：`test/ai-dev-postgres-it-phase2`。
- PR #1354：`test(ai-dev): complete shared PostgreSQL IT environment migration`，Draft。
- 最新 HEAD：`a08984e7cd75fc1b062ab7e4243f6eaaa1b77b42`。
- 迁移 11 个剩余 PostgreSQL IT 的 app 连接：ProjectWorkspaceBindingLookup、ProjectWorkspaceBindingStore、PromotionPersistence、TestExecutionGrantIssuer、WorkerStageOutboxDispatcher、GitConnectionStatus、SessionTaskParentAdmission、TaskAgentProfileSnapshotDrift、TaskPlanningPauseCancel、TaskTestDesignReview、PatchApprovalLifecycle。
- 将 6 个既有 IT 从 `IntegrationTestEnvironment.r2dbc(..., true)` 改为语义明确的 `r2dbcFromEnvironment(urlVariable, userVariable, passwordVariable)`，并删除 AI Dev wrapper 的布尔参数重载。
- WorkerStageOutboxDispatcher 仍保留 app/admin 双连接；app 通过共享环境入口，admin 通过 `r2dbcFromValues` 独立凭据入口。特殊 schema/trigger 权限保持，不降权、不混用。
- 共享 helper 增加空用户名/密码拒绝测试。PR 总计 19 个文件变更（17 个 IT 文件、AI Dev wrapper、shared helper 测试）。
- PR #1354 对应 Run #8360（ID `47458423392`）当前 QUEUED；本地 Maven/JUnit NOT_RUN。Draft，不合并。

### 全量核对
- AI Dev 模块共 18 个 PostgreSQL IT；本分支目标是 18/18 全部通过 shared helper（其中 6 个原有 wrapper 调用已改为显式命名入口，11 个残余原始连接实现迁移，另 1 个已先行使用 shared helper）。
- 必须以 PR #1354 exact HEAD 的编译和 PostgreSQL integration job 实际成功作为验收；当前源码静态盘点不等于编译或数据库行为 PASS。
- 仍需在 CI/本地验收中验证：helper 的专用数据库名/显式端口/独立凭据校验、app/admin 双连接、事务测试和 Worker outbox 特殊清理流程。

### AI Studio / Ops 并行状态
- AI Studio PR #1351 HEAD `c77e979f5d0efad0710699e26a42bf21fb931f1d`，Run #8358（ID `47457585113`）仍 PENDING，jobs 尚未启动；本地 Maven/JUnit、真实 ComfyUI E2E 均 NOT_RUN。
- AI Studio 提交围栏测试已修正：允许前置 compile，但禁止 Provider prompt 提交；输入回读失败时禁止 compile 和提交。
- 本轮未对 Ops 生产行为做代码修改；继续保持 AI Studio、AI Dev、Ops 独立推进，不以仓库元数据或静态代码核对代替运行验收。


## 2026-12-05：PR #1354 最终源码复核与验收状态

- 复核 PR #1354 变更清单为 19 个文件：17 个 AI Dev PostgreSQL IT、AI Dev 测试环境 wrapper、共享 PostgreSQL helper 单测。
- 发现并补回 PatchApprovalLifecyclePostgresIT 仍使用的 ConnectionFactory 类型 import，避免迁移删除连接构造 import 时留下编译错误；修正后的最新 HEAD 为 1002d4784429bf916b230a8458fd12b81b7b4300。
- 18 个 AI Dev PostgreSQL IT 目标均使用 shared helper（既有 wrapper 入口已显式改名；其余 app/admin 工厂经共享入口构造）。WorkerStageOutbox 的 owner/admin 权限保留。
- PR #1354 当前 OPEN / Draft；提交后尚未观察到 exact-SHA workflow run，CI 暂记 NOT_RUN / 待触发；本地 Maven/JUnit NOT_RUN。不得把静态源码盘点记为编译 PASS。
- AI Studio #1351 HEAD c77e979f5d0efad0710699e26a42bf21fb931f1d 对应 Run #8358（47457585113）仍 PENDING 且 jobs 未启动；本地 JUnit、真实 ComfyUI E2E NOT_RUN。
- Ops #101 已 CLOSED / 未合并，旧 Run #1144（47051384947）FAILURE，steps/logs 不可用且本地验收 NOT_RUN；Frontend #372 已合并，但 exact-head Run #2698（47371018847）FAILURE，TypeScript/ESLint/build/Playwright 本地验收仍 NOT_RUN。两者均不可宣告运行验收通过。


## 2026-12-05：AI Studio PR #1351 合入主线后的验收追踪

- Backend PR #1351 已 CLOSED / MERGED；合入提交：`1e258a9ab717a1d711f79e49d06a5bfdbc704fe0`（`fix(ai-studio): verify hybrid ComfyUI input staging readback (#1351)`）。PR head 最终为 `10ddf1147e0818d994c1d6423b62829b7a084982`。
- 合入后 exact-head Run #8363（ID `47458730766`）当前 PENDING；旧 Run #8358（ID `47457585113`）对应更早 SHA，也仍 PENDING。不得将旧 SHA 的状态当作新 SHA 的验收结论。
- 合并状态不等于本地验收完成：Maven/JUnit exact-main SHA、真实 ComfyUI upload/readback/prompt/I2I/Inpaint、资产持久化 E2E 仍 NOT_RUN；需要补齐本地或可审计 Runner 的原始命令、退出码、日志与产物。
- PR #1354 AI Dev 全量 PostgreSQL IT 迁移保持 OPEN / Draft，HEAD `1002d4784429bf916b230a8458fd12b81b7b4300`；提交后尚未观察到 exact-SHA workflow run，Maven/JUnit NOT_RUN。主线已前进到 `1e258a9ab717a1d711f79e49d06a5bfdbc704fe0`，需关注 PR 是否落后/冲突，不得直接合并。


## 2026-12-05：AI Dev PostgreSQL IT 迁移编译风险静态复核

### 发现并修复的源码问题
- 对 PR #1354 的 11 个迁移文件进行逐文件复核时，发现删除旧 `required(...)` 辅助方法时，有 6 个文件残留了方法体尾部的 `return value;` 和右花括号，属于明确的 Java 语法错误风险。
- 已修复文件：GitConnectionStatusPostgresIT、SessionTaskParentAdmissionPostgresIT、TaskAgentProfileSnapshotDriftPostgresIT、TaskPlanningPauseCancelPostgresIT、TaskTestDesignReviewPostgresIT、AiDevPatchApprovalLifecyclePostgresIT、AiDevProjectWorkspaceBindingLookupPostgresIT、AiDevProjectWorkspaceBindingStorePostgresIT、AiDevPromotionPersistencePostgresIT、AiDevTestExecutionGrantIssuerPostgresIT、AiDevWorkerStageOutboxDispatcherPostgresIT。
- 其中 WorkerStageOutboxDispatcher 文件先修复一次，再与其他迁移文件一起复核；总计清理 11 个迁移文件中发现的孤立方法尾部。该问题说明此前“源码迁移完成”不能等价于编译通过。
- 对 11 个迁移文件执行 Java 花括号结构扫描：11/11 平衡；孤立 `return value;` helper 尾部扫描：0；直接 `ConnectionFactories.get` / `ConnectionFactoryOptions.builder` / `URI.create` 连接构造：0。
- 对 AI Dev 全部 18 个 `*PostgresIT` 做全量盘点：18/18 使用共享 PostgreSQL helper，18/18 无直接连接构造。

### PR #1354 当前状态
- 最新 HEAD：`2174db88c3837fefe01c2c6190941486165b75eb`。
- PR 描述已更新静态复核范围和验收边界。
- 旧 SHA Run #8361（ID `47458705519`）为 CANCELLED；最新 HEAD 尚无可见的 PR workflow run。
- 本地 Maven/JUnit NOT_RUN，PostgreSQL integration NOT_RUN。静态括号检查不替代 Java 编译、测试或数据库运行。
- PR 保持 OPEN / Draft，不合并；下一步应获取 exact HEAD 的编译和 PostgreSQL 集成测试结果，再处理实际失败项。


## 2026-12-05：数据库测试环境第三阶段跨模块统一

### AI Dev PR #1354 源码问题修复
- 逐个检查迁移后的 11 个 PostgreSQL IT，发现旧 `required(...)` helper 删除时残留孤立 `return value;` 和右花括号。
- 已修复 11 个迁移文件中的残留方法尾部，避免编译语法错误；随后对 11 个文件执行括号结构平衡检查、孤立尾部扫描及直接 R2DBC 工厂构造扫描。
- 全部 18 个 AI Dev PostgreSQL IT：18/18 引用共享 helper；18/18 不再直接调用 `ConnectionFactories.get`、`ConnectionFactoryOptions.builder` 或 `URI.create`。
- 最新 PR #1354 HEAD：`2174db88c3837fefe01c2c6190941486165b75eb`；Run #8369（`47459357804`）PENDING，jobs 尚未出现；本地 Maven/JUnit 与 PostgreSQL integration NOT_RUN。PR 保持 Draft。

### Backend PR #1355
- 新分支：`test/postgres-it-shared-environment-phase3`；PR #1355 Draft。
- 最新 HEAD：`5322a712da49641b11f1392f186ed72b65b9e83f`。
- common-database 的 `IntegrationTestEnvironment` 将 PostgreSQL URL 解析、专用库校验、required 环境变量及 R2DBC 工厂构造委托给共享 `PostgresIntegrationTestEnvironment`；Redis 和文件存储验证保留在模块包装器中。
- AI Config 的 ProviderMigrationPostgresIT 对 MASTER/SLAVE 两个数据库分别做专用测试库校验，R2DBC source/target 工厂统一经 shared helper 构造；双库、JDBC、Flyway、独立 schema 与清理行为保持不变。
- System 的 OllamaModelLifecyclePostgresIT 使用 shared required 与 URL 数据库名校验，保留 admin 权限、独立 schema 和并发 advisory lock 测试。
- PR #1355 变更 5 个文件；静态括号结构检查通过，未执行本地 Maven/JUnit。
- Run #8370（ID `47459835944`）当前 QUEUED，PostgreSQL integration、Alert adapter security smoke、Unit tests 均 QUEUED；不得视为 PASS。PR 保持 Draft。

### 全仓盘点
- 主线当前 22 个 `*PostgresIT`；AI Dev 的 18 个已由 PR #1354 全量迁移（待运行验收），本 PR #1355 继续统一 common-database、AI Config、System 的 3 个测试环境入口。
- common-database 的 RoutingConnectionFactoryDualPostgresIT 使用自定义双连接路由 Fixture，未机械迁移；保留其专用路由行为，后续单独审查。
- 本轮仍未运行本地 Maven/JUnit，也未连接实际 PostgreSQL 环境。所有 PASS 仅指源码静态结构检查，不代表编译、数据库行为或真实 E2E 通过。


## 2026-12-05：共享 PostgreSQL helper 安全边界补强

### 新增检查与修复
- 复核 PR #1355 的共享 `PostgresIntegrationTestEnvironment`，发现 JDBC URL 的 URI fragment（例如 `#unexpected`）此前未被显式拒绝。虽然 R2DBC 工厂构造不会主动使用 fragment，但将其静默接受会让环境配置含糊，故采用 fail-closed 策略。
- `parseJdbcUrl` 现显式拒绝 `uri.getFragment() != null`。
- 新增单测 `rejectsUrlFragmentsAndBlankCredentials`：覆盖 URL fragment、空白用户名、空白密码；凭据检查在创建 R2DBC 工厂前执行，不需要建立真实数据库连接。
- 既有用例继续覆盖生产库名、内嵌凭据、缺少端口、非法端口、错误 JDBC scheme、多段数据库路径，以及查询参数。
- 以上仅完成源码改动与 diff 复核，未运行 JUnit，不能记为测试 PASS。

### PR 状态
- Backend PR #1355 最新 HEAD：`6f96143f3c9c6c88ca3d1f0933b35887ba7b6ce3`。
- exact-HEAD Run #8371（ID `47460322049`）PENDING，jobs 尚未返回。
- PR #1355 已更新描述并保持 OPEN / Draft。
- Backend PR #1354 HEAD 仍为 `2174db88c3837fefe01c2c6190941486165b75eb`，Run #8369（ID `47459357804`）PENDING，jobs 尚未返回。
- 本地 Maven/JUnit、PostgreSQL 集成环境均 NOT_RUN；两个 PR 均未合并。

### 验收纪律
- URL 边界单测新增不代表执行通过；需要 exact HEAD 上 Unit tests 成功。
- 数据库连接和迁移行为需要 PostgreSQL integration job 实际成功；不能由 helper 单测替代。
- 保持 AI Dev (#1354) 与公共测试基础设施 (#1355) 分支独立，避免互相阻塞。


## 2026-12-05：Provider 双数据库迁移测试隔离性补强

- 复核 `ProviderMigrationPostgresIT.prepareIndependentDatabases` 时发现：虽然 source/target URL 都已校验为专用 `onevue_it*` 数据库，但此前没有显式阻止两个 URL 指向同一 host、port、database。
- 已在创建 source schema 之前比较解析后的 PostgreSQL host（忽略大小写）、port 和 database path；若三者完全相同，测试立即失败，避免误把单库配置当成独立双库迁移。
- 该检查能阻止相同连接身份，但不能识别 DNS 别名、代理或不同 hostname 背后的同一物理数据库实例；不扩大其保证范围。
- 变更提交：`dedd6c3a9b77aaaf09ba74ff8db7283abfbc8a90`，位于 Backend PR #1355。
- exact HEAD CI 尚未返回；本地编译、JUnit、双 PostgreSQL 实际迁移均 NOT_RUN。



## 2026-12-05：双 PostgreSQL 数据库连接身份校验下沉到共享测试组件

### Backend PR #1355
- 将 ProviderMigrationPostgresIT 中内联的 source/target URL 比较下沉到 `onevue-test-support` 的 `PostgresIntegrationTestEnvironment.requireDistinctDatabaseUrls`。
- 共享方法统一解析两个 JDBC URL，并按 host（忽略大小写）、port、database path 比较连接身份；相同则在创建 source schema 前 fail closed。
- Provider IT 不再自行导入/解析 URI，也不再维护专属 assertFalse 判断；调用共享方法，后续双库迁移 IT 可以复用。
- 新增 helper 单测：相同 host/database/port 拒绝；host 大小写不同但身份相同仍拒绝；仅 query 参数不同仍拒绝；database、host 或 port 不同则不抛异常。
- 连接身份检查不推断 DNS alias、代理或负载均衡后的物理 PostgreSQL 实例是否相同，文档与 PR 描述明确保留该边界。
- Backend PR #1355 最新 HEAD：`ebb30cd5350c0e0ac5217f6bf0159eaee51363f9`，OPEN / Draft。此前 Run #8372 对应旧 SHA `dedd6c3a9b77aaaf09ba74ff8db7283abfbc8a90`，不能用于新 HEAD 验收；新 SHA workflow 状态待刷新。
- 本地 Maven/JUnit、PostgreSQL 双库迁移 IT、Ollama lifecycle IT 均 NOT_RUN；本次只完成源码提交与 diff 静态复核，不能记为测试 PASS。

### 本轮静态复核范围
- 共享 helper 已包含 distinct URL 方法；单测已使用 AssertJ `assertThatCode(...).doesNotThrowAnyException()` 验证正常分支，避免对 void 方法做错误的返回值断言。
- ProviderMigrationPostgresIT 删除 `java.net.URI` 与内联比较，改为共享 helper 调用。
- PR #1355 描述已同步最新 HEAD、测试覆盖范围和连接身份保证边界。
- PR 保持 Draft，不合并，等待 exact-HEAD Unit 与 PostgreSQL integration 结果。



## 2026-12-05：AI Dev PostgreSQL IT 迁移已合并，公共测试基础设施需跟进主线

### Backend PR #1354 状态更正
- PR #1354 已于 2026-12-05 01:24:56 UTC CLOSED / MERGED。
- 合并提交：`f2f540b9a137e9c47975052d4046d843be72e0ee`（`test(ai-dev): complete shared PostgreSQL IT migration (#1354)`）。
- 合并后的 PR head：`8fc0dbbdb92e4949998c5eb2770cae5f541965ef`；精确 head 对应 Run #8377（ID `47461185683`）PENDING，Jobs 暂为空。
- 18/18 AI Dev PostgreSQL IT 统一入口改造已进入 main；但 CI 仍未返回成功结论，本地 Maven/JUnit 和真实 PostgreSQL integration 仍 NOT_RUN。合并状态不能替代验收 PASS。
- PR #1354 合并前旧 HEAD `2174db88...` 对应 Run #8369（ID `47459357804`），不再作为合并后代码的验收依据。

### Backend PR #1355 主线同步风险
- PR #1355 仍 OPEN / Draft，HEAD `ebb30cd5350c0e0ac5217f6bf0159eaee51363f9`，对应 Run #8375（ID `47461047690`）PENDING，Jobs 暂为空。
- 对比当前 main 与 PR 分支：`diverged`，PR 分支 ahead 13 commits、behind 23 commits；共同基线为 `1e258a9ab717a1d711f79e49d06a5bfdbc704fe0`，main 已包含 #1354 合并提交。
- 因 #1355 依赖同一 shared test-support，不能忽略 main 的 23 个后续提交。下一步应先将 #1355 分支与当前 main 同步、解决真实冲突并复核最终 diff，再以新 exact HEAD 重跑 Unit 与 PostgreSQL integration。
- 在完成同步和新 SHA 验收前，不合并 #1355；当前 Run #8375 仅对应旧 HEAD，不能作为同步后的验收结果。

### 本轮验收核对
- #1354 合并后精确 head Run #8377：PENDING；Jobs 为空；Combined status 当前未返回可用 status checks。
- #1355 旧 head Run #8375：PENDING；Jobs 为空。
- 本地 Maven/JUnit、PostgreSQL 双库迁移、Ollama lifecycle IT、ComfyUI 真实 E2E 均 NOT_RUN。
- 已确认 #1354 的共享 helper 迁移和 #1355 的 7 个文件变更清单；未宣称实际编译或数据库运行通过。



## 2026-12-05：公共 PostgreSQL 测试改造同步到最新 main

### 原 PR #1355 替代处理
- 复核发现原 Backend PR #1355 分支相对最新 main 已分叉：ahead 13 / behind 23，共同基线仍为 #1354 合并前的 `1e258a9ab717a1d711f79e49d06a5bfdbc704fe0`。
- 为避免旧基线上的 CI 结果被误用，基于最新 main（`f2f540b9a137e9c47975052d4046d843be72e0ee`）新建分支 `test/postgres-it-shared-environment-phase3-main-sync`，重新应用原 #1355 的 7 个文件改动。
- 新分支对比 main：ahead 7 / behind 0，状态 `ahead`，无分叉；变更仍严格限定 7 个文件，没有重复带入 #1354 的 18 个 AI Dev IT 改动。
- 新 Backend PR #1356：`https://github.com/jake1012wj/onevue-webflux/pull/1356`，Draft，HEAD `e4cc52dcbfa6c970e105512ebad65ef61a8c7bfb`。
- 新 PR exact-HEAD Run #8378（ID `47461577994`）QUEUED，Jobs 尚未启动；本地 Maven/JUnit、Provider 双库迁移和 Ollama lifecycle IT NOT_RUN。
- 原 PR #1355 已 CLOSED / 未合并，并在描述中注明由 #1356 替代；关闭旧 PR 不代表测试通过。

### 新分支改动复核
- 7 个文件：AI Config POM 与 ProviderMigrationPostgresIT；common-database POM 与 IntegrationTestEnvironment wrapper；System OllamaModelLifecyclePostgresIT；shared PostgreSQL helper 与单测。
- Provider source/target 双库连接身份检查、URL fragment 拒绝、空凭据拒绝及相应单测均保留。
- 新 PR #1356 已刷新 exact HEAD 与 Run #8378 状态；旧 PR #1355 的 Run #8375 不再作为验收依据。
- PR #1356 初始元数据曾短暂返回 mergeable=false，随后重新 fetch 已返回 mergeable=true；仍保持 Draft，等待 CI。



### Backend PR #1356 后续提交（2026-12-05）
- 复核新增 AssertJ 静态 import 顺序后，将 `assertThatCode` 调整到 `assertThatThrownBy` 之前，避免格式/导入顺序检查风险。
- 新提交：`7c9d95c4a53404eaab00551f26695ba87c8c45e4`；PR #1356 当前 HEAD 已更新为该 SHA。
- 与 main 比较：ahead 8 / behind 0；仍仅 7 个变更文件。
- 上一 HEAD `e4cc52d...` 对应 Run #8378（ID `47461577994`）QUEUED，不适用于当前 HEAD；当前 exact HEAD 尚未观察到 workflow run。
- PR #1356 保持 Draft / mergeable；本地 Maven/JUnit 与 PostgreSQL integration NOT_RUN。



## 2026-12-05：PostgreSQL JDBC URL 查询凭据防护补强与 PR 基线收敛

### 发现与修复
- 对共享 `PostgresIntegrationTestEnvironment.parseJdbcUrl` 做二次安全审查：此前拒绝 URL authority 中的 user-info（如 `user:password@`），但允许 query 参数形式的 `?user=...` / `?password=...`，与“数据库凭据必须通过独立参数传入”的约定不一致。
- 新增私有方法 `hasCredentialQueryParameter(URI)`，检查 URI 解码后的 query 参数名，大小写不敏感地拒绝 `user`、`password`；编码参数名 `%75ser` 也会被识别。
- 保留合法连接参数（如 `sslmode`、`application_name`）。
- 单测新增普通 user/password、编码 user 参数拒绝，以及合法 query 参数仍可解析的覆盖。
- 不记录或输出 URL 查询值、用户名或密码。

### PR #1356 收敛与替代
- 复核当前 main 后，发现原 PR #1356 分支已落后 main 15 个提交；原 7 个变更文件中有 5 个文件内容与当前 main 完全一致，实际只剩共享 helper 和单测的 query 凭据防护增量尚未进入 main。
- 为避免重复提交和过期分支，基于当前 main 新建 `test/postgres-url-query-credentials-guard`，仅提交 2 个文件。
- Backend PR #1357：`https://github.com/jake1012wj/onevue-webflux/pull/1357`，Draft，HEAD `a16dfc690d92b2485892aa3cd0348e9c88817168`，与 main ahead 2 / behind 0，变更文件仅 helper 与单测。
- exact-HEAD Run #8381（ID `47462167349`）QUEUED，Jobs 尚未启动；本地 Maven/JUnit NOT_RUN。
- 原 Backend PR #1356 已 CLOSED / 未合并，明确由 #1357 替代；旧 Run #8379 不适用于 #1357。

### 其他验收状态
- Backend PR #1354 已合并，merge commit `f2f540b9a137e9c47975052d4046d843be72e0ee`；合并后 exact HEAD Run #8377（ID `47461185683`）仍 PENDING，Jobs 为空。
- AI Dev 的 18 个 PostgreSQL IT 共享入口迁移已进入 main；但不能以合并代替 CI、Maven/JUnit 或真实 PostgreSQL 验收。
- AI Studio 的真实 ComfyUI upload/readback/prompt/I2I/Inpaint 持久化 E2E 仍 NOT_RUN。
- 详细状态继续按源码提交、静态复核、CI、Maven/JUnit、真实服务 E2E 分层记录。



### CI 状态刷新（2026-12-05 01:36 UTC）
- Backend PR #1357 exact HEAD `a16dfc690d92b2485892aa3cd0348e9c88817168` 的 Run #8381（ID `47462167349`）已从 QUEUED 开始返回 Job 列表，但三个 Job 均仍 QUEUED：
  - Alert adapter security smoke（ID `145490098743`）
  - Unit tests（ID `145490098977`）
  - PostgreSQL integration tests（ID `145490099063`）
- 当前没有 Job 结论，不能标记通过；等待各 Job 实际运行与日志。
- Backend PR #1354 合并后 Run #8377（ID `47461185683`）现已 COMPLETED / CANCELLED，Jobs 为空；这不是 PASS。
- 原 Backend #1356 的 Run #8379 仍无可用 Job 结果，且该 PR 已关闭，不再作为验收依据。



### 查询参数解析误判防护（2026-12-05）
- 对 query 凭据检测再次复核：不能直接使用 `URI.getQuery()` 后按 `&` 切分，因为该 API 会先解码参数值；合法的 `application_name=app%26user%3Dvalue` 会被误拆成伪造的 user 参数。
- 改为解析 `URI.getRawQuery()`，先按原始 `&` 分隔参数，再只对参数名执行 UTF-8 URL 解码。这样既能拦截 `%75ser`，又不会把参数值中的编码分隔符误认为独立凭据参数。
- 单测补充大写 `PASSWORD` 拒绝、编码参数值不误判；普通 user/password、编码参数名和合法 sslmode/application_name 覆盖保留。
- Backend PR #1357 最新 HEAD 更新为 `79190f84597f79ff50271f0aef478fc0ccb968c1`，与 main ahead 4 / behind 0，仅 2 个文件。
- 旧 HEAD `a16dfc690d92b2485892aa3cd0348e9c88817168` 的 Run #8381 不适用于当前 SHA；当前 exact-HEAD workflow 尚未返回。本地 Maven/JUnit NOT_RUN。



### Backend PR #1357 exact HEAD CI 刷新（2026-12-05 01:37 UTC）
- 最新 HEAD `79190f84597f79ff50271f0aef478fc0ccb968c1` 对应 Run #8382（ID `47462401122`）PENDING，Jobs 暂为空。
- 前一 HEAD `a16dfc690d92b2485892aa3cd0348e9c88817168` 的 Run #8381 不适用于最新提交；其三个 Job 仍 QUEUED，不作为当前验收结论。
- PR #1357 保持 Draft，ahead 4 / behind 0；本地 Maven/JUnit NOT_RUN。



## 2026-12-05：PostgreSQL URL 防护主线再次同步与测试导入清理

### 本轮复核发现
- 检查共享 test-support 最新 main 后，发现测试类中曾出现重复的 `assertThatCode` 静态导入。当前 main 已完成 import 清理；新分支直接基于最新 main，确保不再携带旧分支的重复导入。
- #1357 创建后 main 又推进 10 个提交，旧分支 compare 显示 ahead 5 / behind 10。为避免过期基线，关闭 #1357（未合并），不沿用旧 CI。

### 新 PR #1358
- 从最新 main（base SHA `878d5edb513c6f458e2bd4a2d2c6c60405082bd5`）创建分支 `test/postgres-url-query-credentials-guard-main-sync`。
- Backend PR #1358：`https://github.com/jake1012wj/onevue-webflux/pull/1358`，HEAD `a92a178a8e1b91c6833e386faa4fcd0683512da0`，Draft / mergeable。
- 与 main 比较 ahead 2 / behind 0，仅修改共享 helper 和对应单测两个文件。
- query 检测使用 raw query 先分段，再只解码参数名；覆盖普通/大小写/编码/无等号 user/password 参数，并确保编码参数值不会误判。
- exact-HEAD CI 尚未返回；本地 Maven/JUnit NOT_RUN，真实 PostgreSQL integration NOT_RUN。
- #1357 已关闭并注明由 #1358 替代；关闭不代表验收通过。

### 其他产品线验收边界
- AI Studio 的真实 ComfyUI upload/readback/prompt/I2I/Inpaint E2E 仍 NOT_RUN。
- AI Dev 的共享 PostgreSQL IT 基础设施已进入主线，但本轮新增 URL 凭据安全测试尚未通过 CI / Maven。



### PR #1358 Job 级状态复核（2026-12-05 01:42 UTC）
- Backend PR #1358 exact HEAD `a92a178a8e1b91c6833e386faa4fcd0683512da0` 对应 Run #8385（ID `47462811738`）仍 QUEUED。
- 已返回三个 Job，当前均 QUEUED、无结论：
  - Alert adapter security smoke：`145492217376`
  - PostgreSQL integration tests：`145492217631`
  - Unit tests：`145492217720`
- PR #1358 仍 Draft / mergeable，ahead 2 / behind 0；不合并，直到 exact-HEAD CI 和本地 Maven/JUnit 验收完成。



## 2026-12-05：修正 PostgreSQL 测试类重复导入记录并补齐异常 URL 边界

### 主线复核纠正
- 重新逐行检查 `main` 与 PR #1358 分支的 `PostgresIntegrationTestEnvironmentTest.java`，确认 main 实际仍有两条完全重复的 `assertThatCode` 静态导入。
- 先前记录“main 已完成 import 清理”不准确；该重复导入尚未进入 main。本次将其作为 PR #1358 的真实修复内容，不再宣称主线已修复。
- PR #1358 分支此前也仍保留重复导入；本轮已明确按完整行去重，只保留一条静态导入。

### PR #1358 新增内容
- 删除重复的 `assertThatCode` 静态导入。
- 增加编码后的 password 参数名 `%70assword` 拒绝测试。
- 增加非法百分号编码参数名 `%ZZ` 拒绝测试；解码异常按非法 JDBC URL 拒绝。
- 原有 user/password、大小写、编码 user 参数、无等号 user 参数、合法连接参数和编码参数值不误判的覆盖继续保留。
- 最新 HEAD：`ae2d534927ca5fdd34a8218a03dae852f046e965`；PR #1358 ahead 3 / behind 0，仍 Draft。
- exact-HEAD Run #8386（ID `47463201764`）PENDING，Jobs 暂无返回；前一 HEAD Run #8385 不适用于最新提交。
- 本地 Maven/JUnit 与真实 PostgreSQL integration NOT_RUN，未合并。

### 旧 HEAD 的验收边界
- Run #8385 的 Alert adapter security smoke 曾成功，但它对应旧 HEAD `a92a178a8e1b91c6833e386faa4fcd0683512da0`，不能替代最新 HEAD #8386 的 CI。
- Run #8385 的 PostgreSQL integration tests 与 Unit tests 仍排队时，新提交已触发 #8386；旧 Job 状态不用于当前提交验收。



## 2026-12-05：AI Dev 前端表格主线静态复核与合并后验收纠正

### 主线状态
- Frontend PR #372 已合并，merge commit `7131f6e3b8c0ce6469554c1bd71b5aff7c018b58`。
- 当前 main 的 `AiDevWorkbenchPage.tsx` SHA `6d608f4fdc810c9147a99e3ea2982ce18ea9f4dd` 静态复核：16 个 Table；缺少 pagination 0；`pagination=false` 0；缺少 scroll 0；12 个使用共享滚动配置、4 个使用显式独立配置；4 个页面 section 纵向滚动容器。
- 静态检查按每个 `<Table` 标签到下一个 `<Table` 标签的源码范围检查多行 JSX 属性，避免简单单行正则误判。
- 以上仅是源码静态检查，不代表 TypeScript、ESLint、Vite 或浏览器验收通过。

### 合并后 CI 问题
- 合并提交 push Run #2699（ID `47378253438`）FAILURE。
- Typecheck and build Job（ID `145199034064`）失败但 GitHub Job steps 返回空数组；日志下载返回 BlobNotFound，缺少可诊断的源码执行日志。
- AI Studio/video E2E、AI Dev isolation E2E 均 SKIPPED。
- 本地 TypeScript、ESLint、Build、认证 Playwright NOT_RUN。
- 已在 onevue-admin main 的 `doc/acceptance/AI_DEV_WORKBENCH_TABLE_SCROLL_20261204.md` 追加主线静态复核与合并后验收记录；PR 合并不能代替验收。

### Backend PostgreSQL URL 凭据防护
- Backend PR #1358 最新 HEAD `ae2d534927ca5fdd34a8218a03dae852f046e965`，ahead 3 / behind 0，Draft。
- 删除 main 原有重复 `assertThatCode` 静态导入，并增加编码 password 参数名、非法百分号编码的拒绝测试。
- exact-HEAD Run #8386（ID `47463201764`）PENDING，Jobs 暂无返回；本地 Maven/JUnit 和真实 PostgreSQL IT NOT_RUN。



### Frontend main CI 单 Job 重试结果（2026-12-05）
- 对 PR #372 合并提交 Run #2699 中失败的 Typecheck and build Job `145199034064` 执行单 Job rerun，GitHub 接受重试。
- 重试 Job ID `145495068501` 仍 FAILURE，steps 为空；AI Dev isolation E2E 与 AI Studio/video E2E 仍 SKIPPED。
- 重试日志下载仍返回 BlobNotFound，无法获得源码执行日志。当前继续归类为 Job/Runner 初始化或调度阶段无可观测失败，不能推断 TypeScript/ESLint/Vite 源码根因。
- 已追加至 onevue-admin main 的 `doc/acceptance/AI_DEV_WORKBENCH_TABLE_SCROLL_20261204.md`。
- Backend #1358 exact HEAD Run #8386 仍 PENDING，Jobs 暂无返回；Maven/JUnit 与 PostgreSQL IT NOT_RUN。



## 2026-12-05：PostgreSQL URL 防护 PR 重叠收敛为测试单文件增量

### 最新 main 事实
- Backend main HEAD 已推进到 `ae713017490605e0e550a53e08bbcff56682d439`，提交标题为 `test(database): reject credentials in PostgreSQL URL query (#1357)`。
- 当前 main 的共享 helper 已包含 query 参数 user/password 检测（raw query 拆分、仅解码参数名）；对应测试也已包含普通 user/password、大写 PASSWORD、编码 user 参数、合法连接参数和编码参数值不误判。
- PR #1357 元数据当前为 CLOSED / merged=false，但提交 `ae713017...` 已在 main。记录以实际 main 源码和 SHA 为准，不把 PR 状态推断为合并状态。

### PR #1358 关闭
- 由于 #1358 的 helper 与 main 内容完全重复，且分支比较 main ahead 0? 最新 compare 显示 ahead 3 / behind 6、GitHub mergeable_state=dirty，关闭 #1358（未合并）。
- 关闭说明已记录：不再重复提交生产 helper，只保留尚未进入 main 的单测增量。
- Run #8386（ID `47463201764`）对应旧 HEAD `ae2d534927ca5fdd34a8218a03dae852f046e965`，不用于后续 PR 验收。

### 新 PR #1359
- 从最新 main HEAD `ae713017490605e0e550a53e08bbcff56682d439` 创建分支 `test/postgres-url-query-credential-edge-cases-main-20261205`。
- Backend PR #1359：`https://github.com/jake1012wj/onevue-webflux/pull/1359`，HEAD `7577ca2ced30484d1e463be02b8359b2c2c774c2`，ahead 1 / behind 0，mergeable=true，Draft。
- 仅修改 `PostgresIntegrationTestEnvironmentTest.java` 一个文件；删除重复 `assertThatCode` 静态导入，增加编码 password 参数名 `%70assword`、无等号 `?user` 和非法百分号编码 `%ZZ` 三项拒绝测试。
- exact-HEAD Run #8388（ID `47463909469`）QUEUED，三个 Job 均 QUEUED：Unit tests `145495838952`、Alert adapter security smoke `145495839172`、PostgreSQL integration tests `145495839205`。
- 本地 Maven/JUnit 与真实 PostgreSQL IT NOT_RUN；保持 Draft，不合并。


## 2026-12-05：PostgreSQL URL 边界测试最新验收状态复核

### Backend PR #1359
- PR： https://github.com/jake1012wj/onevue-webflux/pull/1359
- 当前 HEAD：`7577ca2ced30484d1e463be02b8359b2c2c774c2`；仅修改 `PostgresIntegrationTestEnvironmentTest.java`，新增编码 password 参数名 `%70assword`、无等号 `?user`、非法百分号编码 `%ZZ` 的拒绝测试，并清理重复静态导入。
- exact-HEAD Run #8388（ID `47463909469`）状态 QUEUED；Job 级复核确认三个 Job 均 QUEUED、尚未分配执行结果：Unit tests（`145495838952`）、Alert adapter security smoke（`145495839172`）、PostgreSQL integration tests（`145495839205`）。
- 目前没有 PASS/FAIL 结论；PR 继续 Draft，不合并。此前 #1358 已关闭且未合并，旧 SHA 的 Run #8386 不适用于 #1359。
- 本地 Maven/JUnit NOT_RUN；真实 PostgreSQL integration NOT_RUN。后续必须以 exact HEAD 的 Unit 与 PostgreSQL integration 实际完成结果为准。

### 并行产品线边界
- 当前 onevue-admin 没有检索到 OPEN PR；AI Dev 表格分页/滚动 PR #372 已合并，但合并后 Typecheck/build CI 失败且缺少 Job steps，两个认证 E2E 被跳过，本地 TypeScript/ESLint/Build/Playwright 仍 NOT_RUN。
- AI Studio 的 ComfyUI 真实上传回读、I2I/Inpaint 生成及资产持久化 E2E 仍 NOT_RUN；不能因后端 PR #1351 已合并而标记端到端完成。
- AI Dev 的可信 Runner、Worker v2 claim/lease/retry 与可信验收证据闭环仍未完成；数据库测试共享化继续作为基础设施工作，不应阻塞 AI Studio 独立推进。

### 本轮操作与结论
1. 刷新 Backend #1359 PR 元数据、exact-HEAD workflow run 和 Job 列表。
2. 确认 Run #8388 三个 Job 仍 QUEUED，无可用测试执行日志或结论。
3. 检索 onevue-admin 与 code-history 当前开放 PR；onevue-admin 未返回 OPEN PR，code-history #8 仍 OPEN / Draft。
4. 将本次 exact-SHA、Job ID、NOT_RUN 与产品线边界追加到本中文进度文档。
5. 未执行本地 Maven/JUnit、真实 PostgreSQL IT、前端构建/Playwright 或 ComfyUI E2E；以上均明确保持 NOT_RUN。


## 2026-12-05：#1359 代码差异与解析路径复核

### 复核结果
- 重新读取 PR #1359 的完整 patch、main 中的共享 helper 和分支测试源码；确认分支相对 base `ae713017490605e0e550a53e08bbcff56682d439` ahead 1 / behind 0，差异严格限制在单个测试类（9 additions / 1 deletion），没有重复修改生产 helper。
- 生产实现按 raw query 的 `&` 分段，再仅对参数名执行 UTF-8 URL decode；因此参数值中的编码 `%26user%3Dvalue` 不会被错误拆成凭据参数，而编码参数名 `%70assword` 能识别为 password。
- 非法百分号编码由 URL decode 抛出 `IllegalArgumentException`，沿 `parseJdbcUrl` 的非法 URL 路径拒绝；测试明确覆盖 `%ZZ`。
- 现有测试还覆盖普通 user/password、大写 PASSWORD、编码 user、无等号 user、合法 sslmode/application_name、空凭据，以及双库连接身份判断。
- 代码层静态复核未发现需要在本 PR 中追加生产代码的缺陷；该结论不是编译或运行测试结果。

### 最新验收状态
- PR #1359 exact HEAD：`7577ca2ced30484d1e463be02b8359b2c2c774c2`。
- Run #8388（`47463909469`）仍 QUEUED；Unit tests（`145495838952`）、Alert adapter security smoke（`145495839172`）、PostgreSQL integration tests（`145495839205`）仍全部 QUEUED。
- 本地 Maven/JUnit、真实 PostgreSQL IT 仍 NOT_RUN。PR 保持 Draft，不合并。
- 本轮仅完成源码/patch 静态复核与文档同步；未执行或伪报任何测试。


## 2026-12-05：PostgreSQL URL 边界测试主线覆盖核实与旧 PR 关闭纠正

### 最新主线核对
- 重新读取 Backend main 的 `PostgresIntegrationTestEnvironmentTest.java` 与 `PostgresIntegrationTestEnvironment.java`。主线测试文件已包含普通 user/password、大写 PASSWORD、编码 user（`%75ser`）、编码 password（`%70assword`）、非法百分号编码（`%ZZ`）、无等号 `?user`、合法 sslmode/application_name、编码参数值不误判、空凭据及双库身份检查。
- main helper 已使用 `URI.getRawQuery()` 按原始 `&` 分段，并仅解码参数名；对 user/password 参数名大小写不敏感地拒绝。生产 helper 与对应边界测试均已在 main，无需再次开 PR 搬运同一改动。
- main 测试文件当前 SHA：`551369d9dac2564e266afae35cc5e3b43a77126f`；helper 文件 SHA：`902c5f2ea2d86f1068d67d7a12a9a1f10bade2a0`。

### PR #1359 状态纠正
- Backend PR #1359 当前为 CLOSED / merged=false，关闭时间 2026-12-05T01:55:24Z；关闭说明为 superseded / tree identical to main。
- #1359 HEAD `7577ca2ced30484d1e463be02b8359b2c2c774c2` 的 Run #8388（`47463909469`）仍显示 QUEUED，但该分支已关闭且改动已由主线覆盖；旧 Run 不再是当前主线验收结论，不能将其描述为当前待验收 PR。
- 当前 Backend 与 onevue-admin 均未检索到 OPEN PR。Code History PR #8 仍 OPEN / Draft，承载持续中文记录。
- 本次只完成 GitHub 主线源码复核和状态纠正；本地 Maven/JUnit、真实 PostgreSQL integration、前端 TypeScript/ESLint/Build/Playwright、ComfyUI 真实 E2E 均 NOT_RUN。主线代码存在不代表运行验收通过。

### 下一批实质工作
- 继续检查 shared PostgreSQL test-support 的公共生命周期能力：隔离 schema/database 的创建与回收、失败清理、双库身份边界、连接池关闭与并发执行安全；优先复用现有实现，避免重复造轮子。
- AI Dev 继续补齐 Runner/Worker 的授权执行与可信结果证据闭环；AI Studio 单独推进 ComfyUI 上传回读、生成和资产持久化真实 E2E，二者不互相阻塞。
- 所有未实际运行的检查继续明确标注 NOT_RUN，不以静态源码或 PR 关闭/合并替代验收。


## 2026-12-05：AI Dev TEST_EXECUTION Dispatch 服务层安全边界补强

### 主线现状复核
- Backend main 当前 SHA：`7cdcb50d027f568379731d9ccde8bdc4fe09b682`（本轮 main...main compare 返回）。该 SHA 的 push Run #8389（`47464078997`）仍 PENDING，Jobs API 暂无结果。
- 已核对主线 `AiDevTestExecutionDispatchService`：持久化 Grant claim 后在 boundedElastic 执行 Runner；校验 Runner tenant/project/workspace/profile、Grant payload SHA-256 和 payload 字段绑定；签名请求、Runner 结果验签与 request/grant/runner 关联校验；结果消费/持久化失败或外部结果不确定时记录 UNKNOWN。
- PR #1350 已合并，新增的 `AiDevTestExecutionDispatchServiceTest` 当前在 main，覆盖缺失 tenant、空 Grant ID、Runner tenant 不匹配、Grant digest 不匹配四类启动前拒绝。#1350 对应 Run #8331 的 Unit Job 因架构守卫失败，Maven/JUnit 后续 SKIPPED；不能把该 Run 当作新增测试通过。
- PR #1352 已 CLOSED / merged=false，但其等效 Core fallback wiring 已可在当前 main 源码中核实：`LegacyProviderFallbackConfiguration` 位于 AI Core，`AiDevApplication` 显式 Import；PR #1352 对应 Run #8335（`47454333943`）最终三个 Job 均 SUCCESS（Unit、Alert smoke、PostgreSQL integration）。PR 关闭状态不推断为合并，主线源码以当前文件为准。

### 新增服务层测试增量
- 新建 Backend Draft PR #1360： https://github.com/jake1012wj/onevue-webflux/pull/1360 。
- 分支 `test/ai-dev-dispatch-service-payload-failure-guards`，最新 HEAD `6e227f0e8e25276b3dbd3f1898657837d1eafd82`，基于 main `7cdcb50d027f568379731d9ccde8bdc4fe09b682`，ahead 1 / behind 0。
- 仅改 `onevue-ai-dev/src/test/java/com/onevue/ai/dev/worker/AiDevTestExecutionDispatchServiceTest.java`，当前 76 additions / 1 deletion。
- 新增：① Grant JSON 与持久化字段绑定不一致但 payload digest 正确时，必须在解析 Secret/启动 Runner/consume 前拒绝并记录 UNKNOWN；② request signing Secret 解析失败时记录 UNKNOWN，且不消费 Grant。
- exact-HEAD `6e227f0...` 尚未观察到 workflow run；前一 HEAD `7e66131...` 的 Run #8390 不适用于最新提交。PR 保持 Draft / 不合并。
- 本地 Maven/JUnit NOT_RUN；真实 Linux Runner 联合验收 NOT_RUN；TEST_EXECUTION 生产 feature gate 继续关闭。

### 下一步
- 先取得 #1360 exact HEAD 的 Unit Job 结果；如果编译/断言失败，按实际日志修复，不从静态推断 PASS。
- 继续补齐 Dispatch 成功签名结果 → consume/persist 的组合路径，以及非零退出、超时、无效 HMAC/关联字段、持久化失败转 UNKNOWN 的组合覆盖；必要时用真实临时 Linux Runner fixture 做独立 acceptance lane。
- AI Studio 与 AI Dev 独立并行：AI Studio authenticated staging→I2I/Inpaint graph persistence/readback 仍是单独真实验收，不等待 Runner 测试。


### #1360 exact-HEAD CI 刷新
- Backend PR #1360 最新 HEAD `6e227f0e8e25276b3dbd3f1898657837d1eafd82` 对应 Run #8391（ID `47465064796`），状态 PENDING，Jobs API 暂无 Job 记录。
- Run #8390（ID `47465022898`）对应前一 HEAD `7e66131...`，不作为当前提交验收结果。
- 最新 compare：ahead 2 / behind 0，仅 `AiDevTestExecutionDispatchServiceTest.java` 一个文件（76 additions / 1 deletion）。本地 Maven/JUnit、Linux Runner 联合验收 NOT_RUN，PR 保持 Draft。


### #1360 测试 fixture 编译风险修正（2026-12-05）
- 静态复核发现 `validGrantPayload` 中 Java 字符串的 JSON 引号多转义了一层，可能导致 Java 编译失败。已在 Backend #1360 最新 HEAD `7f81d6c6d167854525bc9156a69bcb1210fd8593` 修正为标准单层 Java 转义，并重新读取源码确认。
- 当前分支 ahead 3 / behind 0，仅一个测试文件（76 additions / 1 deletion）。修正后 exact-HEAD 尚未观察到 workflow run；旧 Run #8391 属于旧 SHA，不适用于此提交。
- 本地 Maven/JUnit、真实 Linux Runner 联合验收仍 NOT_RUN，PR 继续 Draft，不合并。


## 2026-12-05：AI Dev Dispatch fixture 修复与 AI Studio 测试基线核查

### AI Dev #1360
- 最新 Backend HEAD `7f81d6c6d167854525bc9156a69bcb1210fd8593`，base `7cdcb50d027f568379731d9ccde8bdc4fe09b682`，ahead 3 / behind 0；仅一个测试文件，76 additions / 1 deletion。
- 静态复核发现 `validGrantPayload` JSON fixture 多转义一层，可能导致 Java 编译失败；已修正为标准单层 Java 字符串转义，并重新 fetch 源码确认生成的 JSON 字面量结构正确。
- 最新 exact-HEAD Run #8392（ID `47465461800`）为 PENDING，Jobs 暂无记录；Run #8391 / #8390 均属旧 SHA，不作为当前验收依据。Maven/JUnit 与真实 Linux Runner 联合验收 NOT_RUN，PR 保持 Draft。

### AI Studio 主线测试基线
- 重新读取 main 的 `HybridComfyUiSubgraphWorker` 和对应测试类；当前该测试类有 32 个测试，已覆盖上传前完整资产下载、上传回读字节一致性、空回读、超时、20 MiB 上限、DataBuffer 释放、计划摘要篡改拒绝、stage retry 输出目录隔离、Ollama 边界输出缺失等。
- 因上述测试已存在，本轮不重复新增相同单测。它们仍是 mock/provider contract 层测试，不等同于真实 ComfyUI 服务端上传→回读→I2I/Inpaint prompt 执行→资产持久化 E2E。
- AI Studio 后续独立验收重点收敛为：真实认证用户/租户的 input asset 下载授权、ComfyUI input upload/readback、I2I/Inpaint graph submit、执行 ledger/asset 输出持久化与回读；provider 不可用/超时/超限时状态可恢复且不泄露跨租户素材。
