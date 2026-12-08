# AI Studio / AI Dev 共享环境配置集中化（Frontend PR #370）

日期：2026-12-04

## 背景与验收基线

- 先核对 AI 配置菜单拆分记录 `doc/acceptance/AI_CONFIGURATION_MENU_SPLIT_20261204.md` 和 AI 配置 / AI Studio 同级菜单记录。
- 现有统一菜单已经把 Provider、MCP Server、Plugin、Vector Store、Tool Manifest 和 ComfyUI 配置放在 AI 配置目录。
- `AiDevConfigurationPage.tsx` 只是指向统一 `AiConfigurationPage` 的兼容别名；`aiDevConfiguration.ts` 只是把 `aiConfiguration.ts` 全量再导出，已无实际调用方。
- AI Studio 引擎页曾重复显示 Ollama 服务地址、默认模型类型和默认模型；AI 配置 Provider 页已是共享 LLM Provider 的管理入口。

## 本轮代码改动

- 删除 `src/pages/admin/AiDevConfigurationPage.tsx`，避免 AI Dev 再保留重复配置页面入口。
- 删除 `src/api/aiDevConfiguration.ts`，统一使用 `src/api/aiConfiguration.ts`。
- `AiConfigurationPage.tsx` 在 Provider 页面调用既有 `GET /ai/v1/models`，只读显示服务端当前返回的 Ollama Base URL、默认模型类型、默认模型、连通状态和模型数。
- AI Studio 引擎页仍保留 Ollama 在线状态和模型数量，但不再展示重复的 Base URL / 默认模型，统一指向 AI 配置 → AI 供应商。
- E2E 增加集中展示与不重复展示断言。
- 新增详细验收记录 `doc/acceptance/AI_SHARED_ENVIRONMENT_CONFIG_CONSOLIDATION_20261204.md`。

## 配置归属约束

- 全局 LLM Provider、API 地址、模型、适配器和 Secret 引用归 AI 配置。
- AI Dev 的 Agent 角色、阶段模型路由、任务快照、研发工作流属于 AI Dev 业务配置，保留在 AI Dev。
- AI Studio 的工作流、采样器、图像/视频生成参数、媒体资产属于 AI Studio 业务配置，保留在 AI Studio。
- ComfyUI 是 AI Studio 媒体基础设施，不混入 LLM Provider。
- 不暴露 Secret 明文、Worker 命令参数、HMAC Secret 或任意 Spring Environment 属性。

## 变更提交

- `267d4691d4393e451efd5ccf1190437b3003d51c` 删除旧配置页面别名。
- `df3f15357726b4239f2fbc14f8af0a91d61a79e6` 删除旧配置 API 转发层。
- `473d7e2f6cb6ad7ac3f62ad310e7d425aea74972` 统一配置页展示自动发现环境。
- `0eef970624ef878bdce20490e956f2a25d443a12` 移除 Studio 重复 Ollama 配置展示。
- `594d34fcee641b00722fe148a6f1dcd369206931` 增加 E2E。
- `cf88a57cd21b0f3ebd0b49e70f6dad0e6d1c8263` 补齐 Descriptions 组件导入。
- 验收文档提交：`117c64ca4a051dbd3befebb216e0af4a006ccaec`。

## PR / 验收状态

- Frontend PR #370：OPEN / DRAFT / 未合并。
- PR HEAD：`117c64ca4a051dbd3befebb216e0af4a006ccaec`。
- TypeScript、ESLint、Vite Build、Playwright：NOT_RUN。
- Backend API / permission integration：NOT_RUN。
- CI 需按 exact HEAD 复核，未有执行证据前不标 PASS。
- AI Dev 运行时部署配置的安全只读诊断 API 尚未实现；ComfyUI 版本化运行配置也尚未接入统一环境视图。


## Exact-HEAD CI 更新

- 验收文档更新提交：`564aa7ed5d3180972b810d2e22f044a767978dc5`。
- Frontend PR #370 当前 OPEN / DRAFT / 未合并；HEAD `564aa7ed5d3180972b810d2e22f044a767978dc5`；compare 7 commits ahead / 0 behind。
- Exact-HEAD frontend-ci Run #2664：`47350248545`，结论 FAILURE。
- Build Job `145100454898` 创建后约两秒结束，Jobs API `steps=[]`，日志下载返回 BlobNotFound；没有可见步骤或命令输出。
- AI Dev isolation E2E Job `145100476662` 与 AI Studio/video E2E Job `145100477338` 均 SKIPPED。
- 当前归类为 CI job 初始化 / 日志可观测性阻塞；不能证明 TypeScript、ESLint、Vite 或 Playwright 执行，也不能作为源代码失败诊断。
- 本地 TypeScript、ESLint、Vite Build、Playwright 均 NOT_RUN；PR 保持 Draft。


## 统一模型环境来源命名校正

- 复核 `GET /ai/v1/models` 的后端实现后，确认其 Controller 位于 `onevue-ai-chat`，不是 AI Studio 专属服务。
- 前端运行环境卡片和 E2E 文案已从“AI Studio 服务端”校正为“统一模型服务端”，避免误导配置来源。
- 代码提交：`86f92735bdaac29239a27c3f9795dbe94d2ec333`、`e87bf19aa751c4d9e617e5d4fd1e19bcbb823f10`、验收文档提交 `3bf6a65641d1656fdbc6aa36c65c7db365234516`。
- 最新 PR #370 HEAD：`3bf6a65641d1656fdbc6aa36c65c7db365234516`；该 exact HEAD 尚无可见 workflow run。
- 前一 HEAD `117c64ca4a051dbd3befebb216e0af4a006ccaec` 的 CI #2664 仍是无步骤初始化失败（steps=[]、BlobNotFound），不能作为最新 HEAD 的测试结果。
- 本地 TypeScript / ESLint / Vite / Playwright 仍 NOT_RUN；PR 保持 Draft。


## Latest exact-HEAD CI #2668

- Frontend PR #370 latest head after acceptance update: `a1f55a5d790c87e2efb6d449ca4fc0d4a2811a23`。
- Exact-head frontend-ci Run #2668：`47350604633`，conclusion=FAILURE。
- Typecheck/build Job `145101705559`：steps=[]；下载日志返回 BlobNotFound；无命令输出或诊断 artifact。
- AI Studio/video E2E Job `145101726623` 和 AI Dev isolation E2E Job `145101726670` 均 SKIPPED。
- 不能证明 npm install / TypeScript / ESLint / Vite / Playwright 已执行；归类为 CI 初始化 / 日志可观测性阻塞，不是源代码失败诊断。
- 本地 TypeScript / ESLint / Vite / Playwright 均 NOT_RUN；PR #370 保持 OPEN / DRAFT / 未合并。
- 最新中文验收文档记录在 Frontend 分支 `doc/acceptance/AI_SHARED_ENVIRONMENT_CONFIG_CONSOLIDATION_20261204.md`。


## 最终代码头与最新 CI 记录

- 业务代码头 `a1f55a5d790c87e2efb6d449ca4fc0d4a2811a23` exact-head Run #2669：`47350740159`，结论 FAILURE。
- Build Job `145102181900` 的 steps=[]；AI Dev / AI Studio 认证 E2E Job `145102213025` / `145102213601` 均 SKIPPED；无编译或测试执行证据。
- 为记录 #2669 结果，前端验收文档追加提交 `9dd14df4c29f662faab787b7cf378348db8dc67d`；此提交只更新验收记录，不改变业务代码。该文档提交目前尚无可见 workflow run。
- 因此业务代码 CI #2669 仍是初始化阻塞；TypeScript、ESLint、Vite、Playwright 本地和可见 CI 执行结果均 NOT_RUN。
- Frontend PR #370 当前保持 OPEN / DRAFT / 未合并。


## AI Dev 部署环境自动发现

- 后端 PR #1341 新增 `GET /ai-dev/v1/runtime/diagnostics`，只返回配置存在性和执行开关状态，不返回任何敏感配置原文。
- 前端 AI 配置 → AI 供应商页新增「AI Dev 部署环境自动发现」区块，展示模型服务 / Planner Route 配置状态、Worker 与 Test Execution 安全开关、Secret Ref / Key ID 是否配置。
- 前端新增 `AiDevRuntimeDiagnostics` 类型和 API 客户端；诊断接口失败或未部署时不阻断其他配置域加载。
- E2E 增加诊断响应 mock、敏感值不显示的相关断言。
- 前端代码提交：`11d841c9ebf55d1f8d54e2f8623dccea6a06a6cf`（API 客户端）、`03df7e068ea2e5f79ac1eab00b4e8a184889d40a`（页面）、`b008cfe2bb27582e929f6e8719d81d30c3658426`（E2E）、`214220afbe56697707b84655c7faa9beb641c0d9`（E2E 断言修正）。
- 前端验收文档提交：`3893bfaacc4d28c96b2e5ad2af4fbe06ade833c1`。
- 后端实现与权限测试见 `changes/backend/ai-dev-runtime-diagnostics-pr1341.md`。
- 前端 PR #370 仍 OPEN / DRAFT；最新 HEAD `3893bfaacc4d28c96b2e5ad2af4fbe06ade833c1`。
- 前端 TypeScript / ESLint / Vite / Playwright：NOT_RUN；后端 Maven / 单测 / 权限联调：NOT_RUN。


## AI Dev 诊断接入 exact-HEAD CI

- 前端 PR #370 latest code HEAD：`3893bfaacc4d28c96b2e5ad2af4fbe06ade833c1`；exact-head Run #2675 `47352136119` FAILURE。
- Build Job `145107030144` steps=[]；AI Studio E2E `145107056541` 和 AI Dev E2E `145107056640` SKIPPED；无 TypeScript / ESLint / Vite / Playwright 执行证据。
- 前端验收文档更新提交：`782b38c6cf40727365618ebf79f392fbcc1351b4`。
- 本地前端验收仍 NOT_RUN；PR 保持 Draft。


## 最新前端 exact-HEAD CI #2676

- 前端 PR #370 最新验收文档 HEAD：`782b38c6cf40727365618ebf79f392fbcc1351b4`。
- Run #2676：`47352294004`，FAILURE；Build Job `145107594450` steps=[]；AI Dev / AI Studio E2E Jobs `145107617910` / `145107618636` 均 SKIPPED。
- 没有 TypeScript / ESLint / Vite / Playwright 执行证据，按 CI 初始化阻塞记录；本地验收 NOT_RUN。


## 2026-12-04 后续推进：AI Dev 诊断接入与 exact-HEAD 状态校正

- 前端 PR #370 增加 AI Dev 诊断 API 客户端、只读状态展示和 E2E mock；最新业务/验收 HEAD 为 `782b38c6cf40727365618ebf79f392fbcc1351b4`。
- 后端 PR #1341 提供 `GET /ai-dev/v1/runtime/diagnostics`，只返回白名单布尔状态，避免输出 URL、路由值、工作目录、命令、Worker 标识和 Secret 原文。
- 修正此前前端验收文档中“AI Dev 诊断 API 尚未实现”的过时表述；API 已实现于独立后端 Draft PR #1341，尚未合并、尚未部署。
- 前端 exact-HEAD Run #2676（`47352294004`）：FAILURE；Build Job `145107594450` steps=[]；AI Dev / AI Studio E2E Jobs `145107617910` / `145107618636` SKIPPED。没有命令执行证据，归类为 CI 初始化 / 可观测性阻塞。
- 后端 exact-HEAD Run #8285（`47352267063`）：PENDING；Jobs API 0 jobs。
- 本地 TypeScript / ESLint / Vite / Playwright / Maven / 单测 / JWT 权限联调均 NOT_RUN。
- 未完成项：ComfyUI 版本化运行配置集中展示、配置来源与刷新元数据契约；PR #370 / #1341 均保持 Draft。


## CI 配置缺陷修复补充

- 静态审查发现已删除的 `src/api/aiDevConfiguration.ts` 仍残留在 `.github/workflows/frontend-ci.yml` 的 ESLint 目标清单中。
- 已删除该过期 lint 目标，修复提交：`9b339607888d5ce3408bbff181ea11bced99a609`。
- 前端验收文档同步记录；此修复仍待新 exact-HEAD CI 和本地工具链验证。


## ESLint 过期目标修复后的 CI 结果

- 工作流修复提交：`9b339607888d5ce3408bbff181ea11bced99a609`，删除已不存在的 `src/api/aiDevConfiguration.ts` lint 目标。
- 修复后 PR HEAD：`3940d235f872b45f54ab88c0b23923ba335a59d2`；exact-HEAD Run #2679 `47353009621` FAILURE。
- Build Job `145110109174` Steps API 为空数组；两个认证 E2E Job 均 SKIPPED。CI 没有执行步骤，不能验证 ESLint 修复，分类为 Job 初始化阻塞。
- 本地 TypeScript / ESLint / Vite / Playwright：NOT_RUN；PR 保持 Draft。


## 运行环境 URL 凭据脱敏补充（2026-12-04）

- 统一 AI 配置页仅展示 Ollama 服务 URL 的安全 Origin；移除 userinfo、路径、查询参数和 hash，解析失败/非 HTTP(S) 不回显原文。
- E2E 使用包含账号、密码、token 查询参数和片段的恶意样例，检查页面不显示敏感片段。
- 页面修复提交：`7d380ac340f64375efbf90aa00d04a182e845f89`；E2E 提交：`86ad67745ce9c75e97eabe9b01bae64d7042afec`。
- 新增验收文档提交：`7a9f3fc2f0ad29a617a66405a137a81aae5f6d71`。
- TypeScript / ESLint / Playwright 仍 NOT_RUN，待 exact-HEAD CI / 本地验收。


## 最新提交与 CI 状态

- 前端 PR #370 当前 exact HEAD：`7a9f3fc2f0ad29a617a66405a137a81aae5f6d71`，OPEN / DRAFT / 未合并。
- 对 exact HEAD 查询 pull_request workflow runs 返回空列表，当前没有新 CI 执行记录。
- URL 凭据脱敏 E2E 已提交但未执行；TypeScript / ESLint / Vite / Playwright 均 NOT_RUN。
- 最新中文验收文档提交：`b259b6c1bd3d47f1df4b453bff00f03795d091e8`。


## 来源声明与 E2E 语法修复补充

- 移除无来源字段支撑的“环境变量 / Nacos / YAML 生效值”断言，改为如实显示“服务端当前生效值（未提供来源明细）”；AI Dev 说明同步明确接口未返回来源信息。
- 回读发现 E2E 文件中出现字面量 `\\n`，导致测试语法无效；已修复为真实换行。
- 页面提交：`e27b216641b792031bab6c6b3afc0d8ed4645ab9`；E2E 修复：`829a20cf830bd9597001e6d23886c263cee09592`。
- 验收文档提交：`99c9091ffc1f02fd3bbb9481de15a02efb808487`。所有执行类验收仍 NOT_RUN，等待 CI 实际运行。


## CI Job 日志缺失与重跑记录

- PR #370 exact HEAD：`99c9091ffc1f02fd3bbb9481de15a02efb808487`。
- Run #2685 `47354178359` 首次 attempt FAILURE；Build Job `145114178866` 无 step summaries，日志请求返回 BlobNotFound，两个认证 E2E Job SKIPPED。
- 已仅重跑失败 Build Job；attempt 2 当前 QUEUED，新 Job ID `145114466027`，等待执行结果。
- 此重跑尚无构建输出，不将失败或队列状态解释为源码结果。
- 中文验收文档提交：`18c1eff5ef2aa028e95b7ad97766c1cf3816bf1d`。


## Run #2686 重跑后的最新状态

- 当前前端 PR #370 HEAD：`18c1eff5ef2aa028e95b7ad97766c1cf3816bf1d`。
- Exact-HEAD Run #2686 `47354353222` attempt 2 仍 FAILURE；Build Job `145115314755` 无 steps / 无可用日志，两个认证 E2E Job SKIPPED。
- 两次 attempt 均没有实际 npm / tsc / eslint / vite / Playwright 命令证据，归类为 CI Job 初始化 / 日志不可观测阻塞，不认定为源码失败。
- 停止对同一无步骤 Job 连续重跑，等待 CI Runner 恢复或本地验收。
- 验收文档最新提交：`a4c7fdb45bbb4b3293493c55974ca86a3ab8788d`；本地验收仍 NOT_RUN。


## Exact-HEAD Run #2687

- PR #370 HEAD `8e924b1c20ee6e1ccf98f2462d894e66382ae202` 的 Run #2687 `47354612437` FAILURE。
- Build Job `145115707852` 无可见 steps / 日志；AI Dev E2E `145115735187`、AI Studio/video E2E `145115735390` 均 SKIPPED。
- 无任何 npm / tsc / eslint / vite / Playwright 执行证据，归类为 CI 初始化 / 可观测性阻塞，非源码失败诊断。
- 验收文档提交：`f46ba3b8bfd0eec507c94d349940e28d52f18a33`；本地验收 NOT_RUN。


## Run #2688 最新验收记录（2026-12-04）

- 前端 PR #370 当前 HEAD：`f46ba3b8bfd0eec507c94d349940e28d52f18a33`，OPEN / DRAFT / 未合并。
- Exact-HEAD Run #2688 `47354816066` FAILURE；Build Job `145116391625` 的 Steps API 返回空数组，日志下载 BlobNotFound。
- AI Dev isolation E2E Job `145116433457` 与 AI Studio/video E2E Job `145116435029` 均 SKIPPED。
- 没有 npm / TypeScript / ESLint / Vite / Playwright 实际执行证据；归类为 CI 初始化 / 可观测性阻塞，不作为源码失败诊断，也不标 PASS。
- 本地 TypeScript / ESLint / Vite / Playwright：NOT_RUN；停止对同一无步骤 Job 无限重跑。
- 对应验收文档已同步更新：`doc/acceptance/AI_SHARED_ENVIRONMENT_CONFIG_CONSOLIDATION_20261204.md`。


## Run #2690（验收文档更新后 exact HEAD，2026-12-04）

- PR #370 最新 HEAD：`d2b35d7d7242b0bb6cef782530769d352e58316f`。
- Exact-HEAD frontend-ci Run #2690：`47355653741`，结论 FAILURE。
- Typecheck and build Job `145119335137`：Steps API 返回 `steps=null`，日志不可用；两个认证 E2E Job `145119360389`、`145119360534` 均 SKIPPED。
- 仍无 npm / TypeScript / ESLint / Vite / Playwright 命令执行证据；CI 初始化 / 可观测性阻塞，不能作为源码失败诊断或 PASS。
- 本地前端验收：NOT_RUN。PR 保持 OPEN / DRAFT / 未合并。


## PR 合并与 main 验收状态（2026-12-04）

- PR #370 于 `2026-12-04T14:36:30Z` 合并；Merge Commit：`abd6c1deb31fc6cce906441d6290b0194476fe5a`；PR Head：`d2b35d7d7242b0bb6cef782530769d352e58316f`。
- 合并后 Merge Commit push workflow Run #2691：`47355749464`，FAILURE；Build Job `145119670561` 的 Steps API 返回 null，日志不可用；认证 E2E Job `145119696567`、`145119697181` 均 SKIPPED。
- 合并前 Run #2690 和合并后 Run #2691 均没有 npm / TypeScript / ESLint / Vite / Playwright 实际执行证据；不能标记源码验收 PASS。
- 本地 TypeScript / ESLint / Vite / Playwright：NOT_RUN。合并是 Git 状态，不代表验收通过。
- 主分支验收文档已同步：`doc/acceptance/AI_SHARED_ENVIRONMENT_CONFIG_CONSOLIDATION_20261204.md`。
