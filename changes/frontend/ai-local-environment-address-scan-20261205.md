# AI 配置本地环境地址与扫描需求（2026-12-05）

## 现状复核
- AI 配置页面：`src/pages/admin/AiConfigurationPage.tsx` 已有“运行环境自动发现”只读区块，读取统一模型服务端当前 Ollama 信息；另有 AI Dev 只读部署诊断。
- 页面目前没有本地服务地址 CRUD，也没有按用户填写地址执行扫描的交互。
- 前端 API：`src/api/aiConfiguration.ts` 当前有 Provider、MCP、Plugin、Vector Store、AI Dev Diagnostics API，没有本地环境地址保存/读取/扫描接口。
- 前端共享环境配置 PR #370 已合并（merge commit `abd6c1deb31fc6cce906441d6290b0194476fe5a`）；合并前后 TypeScript / ESLint / Vite / Playwright 均无有效执行证据，不能把合并视为验收通过。

## 本次需求确认
AI 配置页需要新增“本地环境地址”管理：用户先配置地址、保存，再显式发起扫描。不得默认扫描固定地址，也不得把服务端的 localhost 与浏览器用户电脑的 localhost 混为一谈。

## 建议实现边界
1. 通用 AI 配置层维护本地服务地址与扫描状态，至少覆盖 Ollama、ComfyUI；端口只作为可编辑建议值，不覆盖已有配置。
2. UI 提供地址输入、保存、测试连接/扫描、刷新；状态区分未配置、未扫描、在线、不可达、超时、地址非法，并展示最近扫描时间。
3. 地址变更后旧扫描状态失效；扫描失败不破坏已保存地址。
4. 共享层只提供连接状态和安全摘要；AI Studio、AI Dev 各自独立消费，模块菜单与媒体/研发业务参数不合并。
5. 必须明确执行位置：后端扫描时目标必须是后端可达地址；用户桌面 localhost 若不在后端主机上，必须通过受控本地 Agent/桌面桥接，不能伪称扫描成功。

## 安全要求
- 只允许 HTTP(S)，拒绝 userinfo、query、fragment 和任意自定义 path。
- 后端 DNS 解析后校验目标 IP，限制 loopback / RFC1918 私网或明确授权的内网；阻止公网 SSRF 与 DNS rebinding。
- 固定健康检查端点、短超时、小响应体、有限重定向；禁止跨主机重定向。
- 不回显 Secret、API Key、环境变量、命令、工作目录或 Worker 标识。
- 按用户/租户授权隔离配置和扫描操作。

## 验收矩阵
- Ollama / ComfyUI：在线、关闭、超时、非法 scheme、userinfo/query/fragment、公网 DNS、DNS rebinding、跨主机重定向、超大响应。
- 配置回读、刷新持久化、地址修改后状态过期、失败扫描不丢失配置。
- 多租户隔离和权限拒绝。
- AI Studio / AI Dev 同时消费共享状态时互不阻断。
- 前端单测/E2E、后端单测、真实本地服务集成测试均需有执行证据；未执行标记 NOT_RUN。

## 当前状态
- 需求与安全边界已记录。
- 页面/后端 CRUD 与扫描实现：NOT_RUN（本轮未修改产品代码）。
- TypeScript / ESLint / Vite / Playwright / Maven / 真实 Ollama、ComfyUI 联调：NOT_RUN。
- 后续按独立前后端 PR 实现；不得将此文档或 issue 误报为功能完成。


## Issue 跟踪
- 前端页面与交互：onevue-admin#373（OPEN）：https://github.com/jake1012wj/onevue-admin/issues/373
- 后端持久化与安全扫描 API：onevue-webflux#1361（OPEN）：https://github.com/jake1012wj/onevue-webflux/issues/1361
- 两项需求分别跟踪，前端和后端可并行推进；接口联调阶段再按统一契约对齐。


## 前端第一阶段实现（Admin PR #374）
- 分支：`feat/ai-local-environment-address-scan`
- PR：https://github.com/jake1012wj/onevue-admin/pull/374（OPEN / Draft）
- HEAD：`70071c5b8c1c23b85e7573b67fbf4cddc882e278`
- 新增 `src/pages/admin/AiLocalEnvironmentPanel.tsx`：Ollama / ComfyUI 地址输入、保存、显式扫描、状态/时间展示；未保存地址变更时显示 STALE 并禁止扫描。
- `src/api/aiConfiguration.ts` 增加本地环境 targets CRUD/scan API 类型与方法；`AiConfigurationPage.tsx` 在 Provider 配置区挂载面板。
- 前端地址校验仅是交互层保护，后端必须再次校验并实施 DNS/IP SSRF 防护。
- 面板提示扫描执行位置为 OneVue 服务端，明确 localhost 不代表浏览器用户桌面本机。

## PR #374 验收结果（精确 HEAD）
- Workflow Run #2702（ID `47466817670`）：FAILURE。
- Typecheck and build Job #145505557754：FAILURE，但 Jobs API 的 steps 为空，无法判断具体失败阶段或归因于源码；认证 AI Dev / AI Studio E2E 均 SKIPPED。
- 本地 TypeScript / ESLint / Vite / Playwright：NOT_RUN。
- 后端 API、租户隔离、SSRF、真实 Ollama / ComfyUI 扫描：NOT_RUN，依赖 onevue-webflux#1361。
- PR 保持 Draft，不合并。CI 的失败状态已记录，不能作为通过证据。


## 现有后端配置源复核
在 onevue-webflux main `7cdcb50d027f568379731d9ccde8bdc4fe09b682` 确认：
- Ollama 相关服务地址可存在于共享 LLM Provider 注册表 `/ai/v1/config/providers` 的 `baseUrl`。
- ComfyUI 已有版本化运行时配置 `/ai/v1/studio/comfyui/runtime-config`，当前 Controller 提供只读 summary/active/versions/audit；ProviderClientImpl 使用 ComfyUiProperties.baseUrl 调用固定健康端点 `/system_stats`。
- 因此新增本地扫描目标不得悄悄成为第二套运行时生效地址；扫描目标与运行时地址必须区分。若未来需要更新生效地址，应走现有 Provider 版本更新或 ComfyUI Runtime Config 发布流程。
- 已将此架构约束补充到 onevue-webflux#1361 issue 评论。

## PR #374 最新验收
- 最新 HEAD：`c08e1b09a022713e50486247a37d04ffc9f666f5`。
- exact-HEAD Run #2704（ID `47467042527`）：FAILURE；Typecheck/build Job #145506291579 FAILURE，steps 为空，下载日志返回 BlobNotFound 404；AI Dev 与 AI Studio 认证 E2E 均 SKIPPED。
- 因日志不可获取，不能判断源码错误还是 CI 日志基础设施故障；本地 TypeScript / ESLint / Vite / Playwright 仍 NOT_RUN。
- PR #374 保持 OPEN / Draft / mergeable true，不合并。Run #2702 是更早 HEAD 的失败，不能替代最新 Run #2704。


## 权限隔离补充
- Admin 面板已从复用 Provider / AI Dev 权限改为独立权限 `ai:config:local-environment:read` 与 `ai:config:local-environment:write`。
- 已在 onevue-webflux#1361 评论要求同步新增后端授权点/角色授权种子与 Controller `@PreAuthorize`，防止 AI Dev Provider-only 权限意外获得共享环境扫描能力。

## PR #374 最新 HEAD 验收（2026-12-05）
- HEAD：`c4c7200794e24e5b83ac6bfab5f0b0799997727c`。
- exact-HEAD Run #2705（ID `47467175429`）：FAILURE；Typecheck/build Job #145506729507 FAILURE，steps 为空；AI Dev / AI Studio 认证 E2E SKIPPED。
- 更早 Run #2704 的日志下载返回 BlobNotFound 404；Run #2705 目前没有可用 steps/logs，不能断言失败由源码或 CI 基础设施导致。
- 本地 TypeScript / ESLint / Vite / Playwright 仍 NOT_RUN；后端 API / SSRF / 租户隔离 / 本地服务 E2E 仍 NOT_RUN。
- PR #374 OPEN / Draft / mergeable true；保持不合并。


## CI 日志二次核查（2026-12-05 02:27 UTC）
- 对 exact-HEAD Run #2705 的 Typecheck and build Job #145506729507 再次调用 GitHub Job Logs 下载接口，返回 HTTP 404 / Azure BlobNotFound。
- Jobs API 仍只返回 Job 状态 FAILURE，steps 为 null；没有日志正文或失败步骤可供定位。
- 因此当前结论仍是“CI 失败但根因不可观测”，不得推断为代码错误，也不得推断为 CI 基础设施错误。
- 处理要求：保留 PR Draft；后续需通过可用的本地前端工作区执行 TypeScript、ESLint、Vite build，并修复/恢复 CI 日志可观测性。所有本地命令未真实执行前继续标记 NOT_RUN。

## 本轮代码审查补充
- 复核 PR #374 完整 diff：前端面板对 Ollama / ComfyUI 提供地址编辑、保存、显式扫描和 STALE 保护；扫描按钮同时要求具备独立 write 权限，读取权限不足时不请求目标列表。
- API 调用路径与后端 issue #1361 的 GET/PUT/POST 契约一致，但后端接口尚未实现，当前只能视为前端契约依赖，不能作为可用功能交付。
- 当前面板扫描行为仍是服务端探测；桌面本机 localhost 方案未实现，后续必须由受控本地 Agent / Desktop Bridge 单独设计和授权。
- Backend issue #1361 仍 OPEN，未发现已提交的后端实现 PR；本轮未修改后端产品代码。
- 本轮没有执行本地前端构建、后端 Maven、PostgreSQL IT 或真实 Ollama / ComfyUI 扫描，均保持 NOT_RUN。


## 后端 SSRF 实施细节补充（Issue #1361）
- 已在后端 issue 评论补充 DNS rebinding 防护要求：必须确保实际连接使用已校验的解析结果，避免校验后由 HTTP 客户端二次解析。
- 明确纳入 IPv4-mapped IPv6、IPv4/IPv6 link-local、unspecified、multicast、broadcast 与云元数据地址策略。
- serviceKey 对应固定健康端点：Ollama `/api/tags`、ComfyUI `/system_stats`；调用方不得提交 path。
- 优先禁用重定向；若支持逐跳重定向，每一跳必须重新做主机/IP 校验，禁止跨主机。
- 超时与响应体限制必须由底层 HTTP 客户端强制执行，不能只在 Controller 层做表面限制。
- Issue 评论记录：https://github.com/jake1012wj/onevue-webflux/issues/1361#issuecomment-7430282752


## 后端模块落点复核与 AI Dev 状态纠正（2026-12-05）
### #1361 后端模块结构
- 复核 onevue-ai-config：该模块已有独立 database configuration、Flyway configuration 与 migration ledger；现有 AI Config migration 已到 V6。
- 后端实现应优先落在 onevue-ai-config 的现有数据库生命周期和迁移体系中，新增版本化迁移（下一版本顺延），不要另建第二套 DataSource/Flyway 或把扫描状态塞进 AI Studio / AI Dev 业务表。
- 当前 onevue-ai-config/src/main/java 的模块包主要承载数据库配置/Provider Migration，Web Controller/授权入口需要沿用应用现有 AI Config API 层，不应为本需求新建绕过现有安全链的独立服务入口。
- Issue #1361 仍 OPEN；尚未发现后端实现 PR。数据库实体、Repository、Service、Controller、权限种子、迁移和测试均未落地。

### AI Dev Dispatch PR #1360 关闭原因复核
- 读取 #1360 issue timeline：关闭事件由仓库所有者账号 jake1012wj 在 2026-12-05T02:22:29Z 发起；GitHub event 未提供 state_reason/intent。
- PR 没有 issue comments、review submissions；没有可见的文字关闭说明。不能据此推断关闭是因为测试失败或内容被替代。
- PR 仍 CLOSED / merged=false；exact-HEAD Run #8392（ID 47465461800）持续 PENDING，Jobs API 尚为空；本地 Maven/JUnit 与真实 Runner 联合验收 NOT_RUN。
- 未擅自重开 PR；待确认是否恢复该安全测试增量后再决定。该 PR 的关闭是明确的人工关闭事件，但动机未知。

### 本轮验收状态
- Admin #374 exact HEAD Run #2705 仍 FAILURE，steps 为空；Job 日志下载仍返回 BlobNotFound 404；认证 E2E SKIPPED。
- 后端 #1361：设计/架构复核完成，产品代码未修改。
- AI Studio 真实 ComfyUI E2E、PostgreSQL 真实集成、前端本地 TypeScript/ESLint/Vite/Playwright、后端 Maven/JUnit 均 NOT_RUN。


## 后端落点复核补充（2026-12-05 13:xx +0800）
### 模块边界与双迁移体系
- 复核 `onevue-ai-config/pom.xml`：模块已经包含 WebFlux、R2DBC、Flyway 与 PostgreSQL 驱动，具备承载配置 API 与持久化服务的基础依赖。
- `AiConfigDatabaseConfiguration` 提供专属 `aiConfigDatabaseClient`；`AiConfigFlywayConfiguration` 固定使用 `classpath:db/ai-config-migration`、`ai_config` schema 和 `flyway_schema_history_ai_config`。该独立迁移链当前到 V6，扫描目标与扫描执行记录的业务表应顺延 V7。
- 重要更正：平台授权表 `onevue_permission` / `onevue_role_permission` 不属于 ai_config 专属库。新增 `ai:config:local-environment:read/write` 必须在 `onevue-system` 的平台 Flyway 迁移链另行注册并按平台角色策略授权，不能把权限 SQL 塞入 ai_config V7。
- 现有共享 AI Config API 路由模式由 onevue-ai-dev 的 MCP / Plugin / Vector Controller 提供，并由 `AiConfigControllerRouteContractTest` 守护双路径和权限兼容；本需求的数据所有权仍应归 onevue-ai-config，需确认组件扫描/模块装配边界后再选择 Controller 放置位置，不能把共享扫描数据写进 AI Dev 或 AI Studio 业务表。
- ComfyUI 运行时版本配置由 onevue-system V270 建立，当前 `ComfyUiRuntimeConfigurationController` 是只读查询；Ollama Provider 有现存配置注册表。新扫描目标只作为显式探测目标，不得覆盖运行时地址或发布配置。

### #1361 Issue 更新
- 已追加后端结构核查评论，明确 AI Config V7 与平台权限迁移分属两套 Flyway；并要求 tenant 上下文从公共安全契约获取、扫描结果按 targetVersion 失效、DNS 解析结果 pin 到实际连接、底层强制超时/响应体上限和禁重定向。
- 评论链接：https://github.com/jake1012wj/onevue-webflux/issues/1361#issuecomment-7430370628
- #1361 仍 OPEN；本轮没有提交后端产品代码，也没有声称 API 已实现。

### 最新状态复核
- Admin #374 HEAD 仍为 `c4c7200794e24e5b83ac6bfab5f0b0799997727c`，exact-HEAD Run #2705 FAILURE；认证 AI Dev / AI Studio E2E SKIPPED；本地 TypeScript / ESLint / Vite / Playwright NOT_RUN。
- Backend #1360 仍 CLOSED / unmerged；exact-HEAD Run #8392 PENDING，未发现新验收结果；不擅自重开。
- 后端 #1361 的实体、Repository、Service、Controller、权限迁移和安全测试仍 NOT_RUN；真实 PostgreSQL、DNS rebinding / SSRF 集成测试仍 NOT_RUN。


## 后端持久化第一阶段实现（2026-12-05）
### PR #1362（Draft）
- PR：https://github.com/jake1012wj/onevue-webflux/pull/1362
- 分支：`feat/ai-local-environment-scan-persistence`
- 最新 HEAD：`8d0916ee2490bf6291fe50fd1db28f06021a58ee`
- 已新增 AI Config 独立迁移 V7：`ai_config.ai_local_environment_target` 保存 tenant/serviceKey/targetOrigin/version/审计操作者与时间；`ai_config.ai_local_environment_scan` 保存 targetVersion、状态、白名单错误码、耗时与操作者。
- 扫描记录使用 `(tenant_id, target_id)` 复合外键，数据库层拒绝跨租户目标引用；扫描结果绑定目标版本，地址变更后旧结果不应被当作当前状态。
- 结果表不保存响应体、请求头、Secret 或异常原文；serviceKey 限定 ollama/comfyui；状态与安全错误码由 CHECK 白名单约束。
- 新增 AI Config 模块 schema 契约测试。
- 新增平台迁移 V272：注册 `ai:config:local-environment:read/write`，只向有效全局内置管理员默认授权，并清理其他角色对这两个平台权限的残留授权。
- 平台权限迁移测试已放在 `onevue-system` 测试模块，避免错误地从 `onevue-ai-config` 模块读取平台资源。
- PR 明确保持 Draft：Repository/Service/Controller、GET/PUT/POST、DNS/IP pinning SSRF 探测器、API 租户/权限测试和真实 PostgreSQL 验收尚未实现。

### PR #1362 当前验收
- exact-HEAD Run #8395（ID `47468781450`）状态 QUEUED；Jobs API 当前为空。不能作为通过证据。
- 本地 Maven/JUnit、Flyway migration、真实 PostgreSQL IT 均 NOT_RUN。
- PR 当前 OPEN / Draft / mergeable=true / merged=false；未合并。
- Issue #1361 已追加 PR 进展与未完成范围说明：https://github.com/jake1012wj/onevue-webflux/issues/1361#issuecomment-7430436090

### 本轮实现边界
- 复核 `TenantContext.requireTenantId()` 与现有 `DatabaseProviderConfigurationManagement`：后续 Repository 必须从 Reactor Context 获取 tenantId，禁止从请求参数或任意 Header 自行决定租户。
- 两套迁移保持隔离：AI Config V7 仅在独立 `ai_config` schema；平台权限 V272 仅在 `onevue-system` Flyway。
- 扫描目标仍不是 Provider/ComfyUI Runtime 生效地址；服务端 localhost 不等同于浏览器桌面 localhost。


## 后端 PR #1362 增量复核（2026-12-05 10:41 +0800）
### 当前状态
- PR #1362：https://github.com/jake1012wj/onevue-webflux/pull/1362，OPEN / Draft / mergeable=true / merged=false。
- HEAD：`8d0916ee2490bf6291fe50fd1db28f06021a58ee`；exact-HEAD Run #8395（ID `47468781450`）当前 pending，Jobs API 返回空数组；不能作为通过证据。
- PR 当前 4 个文件、214 additions：AI Config V7 两张表及索引、System V272 权限迁移、两份迁移文本契约测试。
- 本地 Maven/JUnit、Flyway migration、真实 PostgreSQL IT 均 NOT_RUN。

### 增量代码审查发现
- V7 数据库 status 白名单为 ONLINE / UNREACHABLE / TIMEOUT / BLOCKED，而 Admin 前端 DTO 另有 INVALID_ADDRESS；后端 API 必须明确映射并补契约测试。
- SQL 的 target_origin 正则只提供基本 Origin 形态约束，不能替代 Service 层 URI/端口规范化和 SSRF DNS/IP 校验；端口边界、非法 IPv6、主机规范化及混合 DNS 需要测试。
- 最新扫描结果必须按 target_id + 当前 target.version 读取；保存目标应使用 expectedVersion 原子 CAS，冲突返回 409；扫描期间目标版本变化时旧结果仅保留审计。
- Controller/Service 必须从 Reactor TenantContext 获取 tenantId/userId，不能信任请求参数或 Header 自行指定租户；需要覆盖 platform admin 显式切租户与跨租户拒绝。
- 迁移文本契约测试不替代真实 Flyway/PostgreSQL 数据库约束和权限数据集成测试。

### 审查记录
- 已在 PR #1362 留下增量审查评论：https://github.com/jake1012wj/onevue-webflux/pull/1362#issuecomment-7430483351
- PR 保持 Draft；尚未将数据库迁移基础误报为完整 API/扫描功能。
- Admin #374 exact-HEAD Run #2705 仍 FAILURE；本轮刷新确认仍是同一 Run，认证 E2E 未提供通过证据；本地前端构建/测试仍 NOT_RUN。


## 2026-12-05 继续推进：AI Studio 主线合并复核、AI Dev 去重、AI Config 迁移序列
### AI Studio #1351
- PR #1351 已 CLOSED / MERGED，merge commit `1e258a9ab717a1d711f79e49d06a5bfdbc704fe0`；当前 main 的 `HybridComfyUiSubgraphWorker` 静态确认包含稳定 staging identity（tenant + execution + node + content digest）和 provider input readback。
- readback 使用 `/view?type=input`、20 MiB 有界聚合、30 秒超时、长度/SHA-256 校验，并在失败时阻断 workflow compile/submit；PooledDataBuffer 释放有单测覆盖。
- PR exact-head workflow run #8363（ID `47458730766`）结论 CANCELLED，Jobs API 空；因此 PR merge 不等于 Maven/JUnit 通过。
- 真实 ComfyUI tenant-authenticated staging→readback→prompt→I2I/Inpaint output persistence 仍 NOT_RUN。已有 Ops provider smoke 的 LoadImage→SaveImage 结果不能替代该路径。
- 已在 Backend Issue #982 留下状态更新：https://github.com/jake1012wj/onevue-webflux/issues/982#issuecomment-7430519045
- ComfyUI input cleanup 继续保持未实现；未发现可验证的 provider 删除契约，不推测删除共享输入目录文件。

### AI Dev Dispatch
- 主线 `AiDevTestExecutionDispatchServiceTest` 已包含 tenant mismatch、persisted digest mismatch、payload binding mismatch、缺失 TenantContext、null grantId 和 request signing secret 解析失败的 fail-closed 测试。
- 因这些测试已存在于 main，不重复恢复关闭的 PR #1360；下一步应在 exact-main SHA 执行 Maven/JUnit 并补充测试覆盖缺口，而非重复提交相同用例。
- 以上为源码静态检查；本轮没有运行 Maven/JUnit。

### AI Config #1362
- 当前 main 平台迁移最高版本为 V271（AI Provider Runtime Pin Functions），所以 #1362 的平台权限 V272 顺延正确；AI Config 独立迁移仍从 V6 顺延 V7。
- PR #1362 保持 OPEN / Draft；exact-head run #8395（ID `47468781450`）仍 PENDING，Jobs API 空。
- #1362 仅包含 V7/V272 迁移及文本契约测试；Repository/Service/Controller、GET/PUT/POST、安全 DNS/IP pinning 探测器、API 租户/权限/并发测试尚未实现。
- 已在 #1361 留下增量复核：https://github.com/jake1012wj/onevue-webflux/issues/1361#issuecomment-7430519471

### 本轮验收汇总
- AI Studio PR #1351：MERGED；exact-head CI CANCELLED；真实 ComfyUI workflow NOT_RUN。
- AI Dev Dispatch：主线源码含安全测试；Maven/JUnit NOT_RUN。
- AI Config PR #1362：OPEN / Draft；CI PENDING；Maven/JUnit、Flyway、PostgreSQL NOT_RUN。
- Admin PR #374：exact-head Run #2705 FAILURE；本地前端 typecheck/build/Playwright NOT_RUN。


## 2026-12-05 继续推进：Admin/Backend API 契约对齐
- 再次刷新 Admin #374：OPEN / Draft，HEAD `c4c7200794e24e5b83ac6bfab5f0b0799997727c`；后端 #1362：OPEN / Draft，HEAD `8d0916ee2490bf6291fe50fd1db28f06021a58ee`。
- #1362 exact-head Run #8395（ID `47468781450`）仍 PENDING，Jobs API 尚无可用执行结果；本地构建和测试未执行。
- 发现并固定 API 契约映射要求：前端 serviceKey 大写 OLLAMA/COMFYUI，数据库白名单小写 ollama/comfyui；PUT 字段 baseUrl/version 映射到 target_origin/version；首次创建无版本，更新必须 expectedVersion CAS；读取响应需 baseUrl/status/errorCode/checkedAt/version，扫描响应需 targetVersion。
- 状态映射要求：NOT_CONFIGURED/NOT_SCANNED/STALE 由查询层派生；INVALID_ADDRESS 在保存阶段返回结构化 400，不落扫描记录；DNS/IP 拒绝映射为 BLOCKED + DNS_REJECTED；ONLINE/UNREACHABLE/TIMEOUT/BLOCKED 才是持久化扫描状态。
- 扫描并发要求：开始扫描时锁定 target version，结束写入前再次验证；目标版本变化时结果标记 TARGET_CHANGED，不能覆盖当前版本状态。
- 已将上述契约审查添加到 Backend Issue #1361：https://github.com/jake1012wj/onevue-webflux/issues/1361#issuecomment-7430552102
- 这轮完成 API 契约审查和需求记录；Repository/Service/Controller/Scanner 仍未实现，API 联调、Maven/JUnit、Flyway/PostgreSQL、前端本地 typecheck/build/E2E 均 NOT_RUN。


## 2026-12-05 模块装配核查：发现 AI Config DB 尚未接入 AI Dev 进程
- 核查主线 SHA `c64e41f737133137743ba7c3ebd26e166ee11fd2` 的 Maven 模块与应用装配。
- `onevue-ai-config` 独立定义 `aiConfigDatabaseClient` 与 `aiConfigFlyway`，但 `onevue-ai-dev/pom.xml` 当前未依赖 `onevue-ai-config`。
- `AiDevApplication` 将扫描范围限制为 `com.onevue.ai.dev`，未 import AI Config 的数据库/Flyway配置，因此迁移即使进入数据库，也不会自动在 AI Dev 应用上下文中提供对应 bean。
- `AiConfigConnectionsReadyCondition` 要求 datasource 与 flyway 六项独立凭据全部存在；API 必须对未配置状态做条件化/受控降级，禁止改注入默认业务 DatabaseClient。
- 已将模块依赖、显式配置导入、六项凭据齐全/缺失的 ApplicationContext 装配测试要求提交到 Issue #1361：https://github.com/jake1012wj/onevue-webflux/issues/1361#issuecomment-7430588159
- 本轮没有擅自改 pom/启动配置：单纯添加依赖不足以解决组件扫描和条件 bean 缺失，必须先设计 API 在 AI Config 数据库未启用时的装配策略。
- 后端 API/Scanner 仍未实现；Maven、应用上下文、Flyway/PostgreSQL、SSRF与前端联调均 NOT_RUN。


## 2026-12-05 实施 AI Config 独立数据库运行时装配（PR #1363）
- 从 main `c64e41f737133137743ba7c3ebd26e166ee11fd2` 创建分支 `feat/ai-config-runtime-module-wiring`。
- 提交 SHA：`43019d4171f039a04e882307318fe59ae9563f90`。
- 新建 Draft PR：https://github.com/jake1012wj/onevue-webflux/pull/1363
- 变更 3 个文件：
  - `onevue-ai-dev/pom.xml` 显式依赖 `onevue-ai-config`。
  - `AiDevApplication` 显式 Import 独立 `AiConfigDatabaseConfiguration` 与 `AiConfigFlywayConfiguration`，保留原有受限组件扫描，不将 AI Studio 组件带入 AI Dev。
  - 新增 `AiConfigModuleWiringTest`，覆盖六项独立凭据全缺失和仅 datasource 三项部分配置时，独立 ConnectionFactory/DatabaseClient/Flyway 均不创建，避免默认业务数据库回退。
- PR #1363 exact-head Run #8396（ID `47470083436`）当前 QUEUED；不是通过。
- 本地 Maven/JUnit、应用启动、真实独立 PostgreSQL/Flyway：NOT_RUN。测试代码已提交但尚未执行。
- 本 PR 仅完成运行时模块装配，不代表本地环境地址 CRUD API、租户隔离、SSRF Scanner 已实现；相关任务继续跟踪 Issue #1361。


## 2026-12-05 实施租户隔离的本地环境目标仓储（Backend PR #1364）
- 从 Backend main SHA `3d947925703cda0914fb533a66a542cdfca9f85e` 创建分支 `feat/ai-local-environment-target-repository`。
- PR：https://github.com/jake1012wj/onevue-webflux/pull/1364
- exact HEAD：`9fb2816273f85184ed18e27d40875852444e3f28`；Draft，未合并。
- 新增 `AiLocalEnvironmentTargetRepository`：
  - 只使用限定名 `aiConfigDatabaseClient`，并受六项 AI Config 独立连接凭据 Condition 控制。
  - list/find/create/update 均从 Reactor `TenantContext` 取得 tenant/user；不接受 API 调用方传入租户/操作者 ID。
  - 首次创建不覆盖现有目标；更新必须匹配 expectedVersion 并递增版本，版本冲突/跨租户目标统一返回 409。
  - 列表只展示 target_version 与当前 target.version 相同的最新扫描结果，旧版本扫描不能成为当前健康状态。
  - 扫描结果使用 INSERT..SELECT，同时校验 tenant_id、target_id、target_version，防止扫描期间地址更新后旧结果覆盖新版本。
  - Admin 大写 serviceKey 映射数据库小写 allowlist；错误码白名单校验；ONLINE 的 errorCode 使用 SQL NULL。
- 新增 Repository mapping 单测，覆盖 OLLAMA/COMFYUI 大小写映射、未知服务键拒绝和持久化扫描状态枚举。
- exact-head Run #8398（ID `47470480821`）当前 QUEUED；不是通过。
- 本地 Maven/JUnit、PostgreSQL/Flyway、跨租户真实运行时验证：NOT_RUN。
- 尚未实现 Controller/Service/URI 规范化/SSRF Scanner；不能将本 PR 描述为完整 API 或安全扫描已完成。
- PR #1363（独立数据库模块运行时装配）仍 OPEN/Draft；exact-head Run #8396（ID `47470083436`）仍 QUEUED。不能因 PR 元数据出现 merge_commit_sha 就推断已经合并，GitHub PR 状态仍显示 open/merged=false。
- Admin PR #374 exact-head Run #2705 仍 FAILURE；日志步骤不可用，前端本地 TypeScript/ESLint/Build/E2E 仍 NOT_RUN。


### PR #1364 增量：Origin 规范化与地址策略基础
- 在同一 Draft PR #1364 追加 `LocalEnvironmentOrigin`：仅允许 HTTP/HTTPS；拒绝 userinfo、query、fragment、非根路径、非法端口和 IPv6 zone identifier；规范化 scheme/hostname，根路径归一化为 Origin。
- 新增 `LocalEnvironmentAddressPolicy`：允许 loopback、RFC1918 IPv4 与 IPv6 ULA；拒绝公网、link-local、multicast、unspecified、CGNAT、IPv4-mapped IPv6，并对混合 DNS 结果采用全量 fail-closed。
- 新增 origin 和 IP policy 单测，覆盖 IPv4/IPv6、混合 DNS、公网、link-local、CGNAT、multicast、userinfo/path/query/fragment 等边界。
- 更新后的 exact HEAD：`62eff2e52a91491fc8fb05c06d07fc4f3f686d8b`；Run #8404（ID `47470735032`）当前 PENDING，非 PASS。
- 注意：当前只实现纯解析与地址判定策略；DNS A/AAAA 实际解析、将解析结果 pin 到实际 HTTP socket、DNS rebinding 防护、固定健康端点、禁重定向和底层强制超时/响应体限制仍未实现。不可把 IP policy 单测描述为完整 SSRF 防护。


### 状态纠正：PR #1363 已关闭但未合并（最新刷新）
- 最新 GitHub PR 元数据：#1363 state=CLOSED、merged=false、head `43019d4171f039a04e882307318fe59ae9563f90`。此前记录的 OPEN/Draft 状态已过期，按本次刷新更正。
- exact-head Run #8396（ID `47470083436`）仍 QUEUED，三个 Job（Unit tests、PostgreSQL integration tests、Alert adapter security smoke）均 QUEUED；没有验收通过证据。
- 因 PR #1363 未合并，`onevue-ai-dev` 对 `onevue-ai-config` 的 Maven 依赖和 `AiDevApplication` 显式 Import 尚未进入 main。PR #1364 当前仅在 AI Config 模块内增加仓储/解析策略，不能宣称 AI Dev API 已可运行。
- PR #1364 exact-head Run #8404（ID `47470735032`）状态 PENDING，Jobs API 当前返回空数组；本地 Maven/JUnit、PostgreSQL/Flyway 仍 NOT_RUN。


## 2026-12-05 实现本地环境 DNS pinning 探测传输（Backend PR #1365）
- 新建 Draft PR：https://github.com/jake1012wj/onevue-webflux/pull/1365
- 分支 `feat/ai-local-environment-probe-transport`，HEAD `d0afb282157f71f8a91c9787354a14827af3da47`。
- 该 PR 从 #1364 exact head `62eff2e52a91491fc8fb05c06d07fc4f3f686d8b` 创建，完整包含 #1364 的租户隔离仓储、Origin parser、地址策略和单测，再叠加探测传输实现。PR #1364 已 CLOSED/未合并，避免重复重叠验收；#1365 为 superset lane。
- 新增 `LocalEnvironmentAddressResolverGroup`，复用 ai-core 的 `ValidatedProviderAddressResolverGroup`。该共享 resolver 对 DNS 所有解析结果执行策略判断，并返回已解析的 socket 地址供 Reactor Netty 直接连接，避免预检查后再次解析主机名。
- 新增 `LocalEnvironmentProbeClient`：
  - 固定 Ollama `/api/tags`、ComfyUI `/system_stats`，调用方不能指定 path/query。
  - 每次使用新连接，不复用连接池；禁用重定向。
  - connect timeout 3 秒、response timeout 5 秒、总 timeout 8 秒。
  - WebClient 响应聚合上限 256 KiB；只返回状态、白名单错误码和耗时，不返回/保存响应体。
- 新增 Reactor Netty 本地 HTTP server 测试：固定路径、Ollama 成功响应、重定向不跟随、超大响应拒绝。
- exact-head backend-ci Run #8405（ID `47471333954`）状态 QUEUED；三个 Job（Unit tests、PostgreSQL integration tests、Alert adapter security smoke）均 QUEUED，不是 PASS。
- 本地 Maven/JUnit、真实 PostgreSQL/Flyway、真实 Ollama/ComfyUI：NOT_RUN。
- 仍待实现：Controller/Service/API 权限入口、仓储与扫描结果写入的事务/版本闭环、AI Dev 运行时接入（PR #1363 CLOSED/merged=false）。因此不能声称用户页面扫描功能已端到端可用。


### PR #1365 增量修正：错误状态响应体也受大小限制
- 在 HTTP 非 2xx 分支，将原先 drain-only 的 `releaseBody()` 改为 `bodyToMono(byte[].class)`，确保错误响应体同样经过 WebClient 256 KiB codec 限制；超限只返回 `RESPONSE_INVALID`，不保留内容。
- 新增 503 + 300 KiB 错误响应测试，验证错误响应也不能绕过响应体上限。
- PR #1365 最新 exact HEAD：`ccba505cde6a1bd88b2d1d3d05aa7802718137a4`；Run #8407（ID `47471527257`）PENDING，Jobs API 当前无 Job 明细，非 PASS。
- 本地 Maven/JUnit、PostgreSQL/Flyway、真实 Ollama/ComfyUI 仍 NOT_RUN。


## 2026-12-05 AI Dev API 接入独立 AI Config（Backend PR #1366）
- 当前 Backend main 已确认包含此前本地环境基础代码：目标仓储、Origin parser、地址策略、DNS resolver、bounded probe client 及对应测试；PR #1365 后续被关闭/未合并，但这些基础文件已实际出现在 main，不能再按“未进入主线”描述。
- 当前 main SHA：`7c0b7bcad5df0d68ef4c530492fa51fed78e1b45`。
- 新建分支 `feat/ai-local-environment-api`，Draft PR：https://github.com/jake1012wj/onevue-webflux/pull/1366
- HEAD：`0dd32e474a6cae75068ae496d9f5e0d96dc9b9e1`，4 个文件、270 additions、1 deletion。
- `AiDevApplication` 显式导入条件式 `AiLocalEnvironmentTargetRepository` 与 `LocalEnvironmentProbeClient`，保持只扫描 `com.onevue.ai.dev`。
- 新增 `AiLocalEnvironmentConfigurationService`：
  - 独立 AI Config DB 未配置时，GET 返回 Ollama/ComfyUI 两个 NOT_CONFIGURED 占位，不 fallback 到业务数据库。
  - PUT 严格规范化 Origin；首次创建，后续 expectedVersion CAS 更新。
  - 扫描读取目标版本、执行固定探测、仅在目标版本未变化时追加扫描记录；并发修改则返回 STALE/TARGET_CHANGED。
  - 映射 BLOCKED 为前端兼容的 UNREACHABLE + DNS_REJECTED。
- 新增 `AiLocalEnvironmentController`，提供 Admin 已使用的 GET/PUT/POST 路径，并校验独立 read/write 权限。
- 新增 service 单测：独立数据库缺失时的 GET 占位、写入 fail-closed、非法路径 Origin 拒绝。
- exact-head backend-ci Run #8410（ID `47472451455`）当前 QUEUED；Unit tests、PostgreSQL integration tests、Alert adapter security smoke 三个 Job 均 QUEUED，非 PASS。
- 本地 Maven/JUnit、PostgreSQL/Flyway、认证 API 权限与租户隔离、真实 Ollama/ComfyUI：NOT_RUN。
- PR #1366 保持 Draft。下一步重点是检查实际 Spring ApplicationContext 装配、控制器权限/租户上下文、真实 PostgreSQL 持久化和 Admin 联调。


### PR #1366 增量：Controller 契约测试
- 新增 `AiLocalEnvironmentControllerContractTest`，反射检查 Admin 已使用的 GET/PUT/POST 路径和独立 read/write authority 字符串。
- PR #1366 最新 HEAD：`66f142abcfc541c88e6d54d89a580507330f0154`；5 个文件、308 additions、1 deletion，OPEN/Draft。
- 最新 exact-head workflow 暂无可见 Run；此前 Run #8410 属于旧 HEAD `0dd32e...`，三个 Job 当时 QUEUED，不能当作最新 HEAD 验收。
- 本地 Maven/JUnit、PostgreSQL/Flyway、真实鉴权与租户隔离、真实 Ollama/ComfyUI：NOT_RUN。


## 2026-12-05 补强：AI Dev 扫描 API 版本闭环与 Admin 首次保存修复

### Backend PR #1366
- 最新分支 `feat/ai-local-environment-api`，HEAD `cc504d517f81bcb310e64875570a171a6d7ec065`，OPEN / Draft，5 个文件，415 additions、1 deletion。
- 增加首次创建/后续 CAS 更新测试：首次保存不传 expectedVersion，后续更新必须传当前版本。
- 增加扫描持久化版本测试：扫描结果必须绑定实际探测的 target ID/version。
- 增加并发地址变更测试：旧版本 append 返回 false 后，API 返回 STALE/TARGET_CHANGED，并带回当前新版本。
- 增加 `AiDevSecurityConfiguration` 的 `@EnableReactiveMethodSecurity` 装配契约断言。源码确认该配置处于 `com.onevue.ai.dev` 扫描范围，方法级权限不是仅靠 Controller 注解假设启用。
- exact-head backend-ci Run #8414（ID `47473096662`）状态 PENDING，Jobs API 暂无 Job 明细；不是 PASS。
- 本地 Maven/JUnit、PostgreSQL/Flyway、认证租户隔离、真实 Ollama/ComfyUI：NOT_RUN。

### Admin PR #374
- 最新分支 `feat/ai-local-environment-address-scan`，HEAD `58591c6cee11f4d2f12fae121f21db44e188d750`，OPEN / Draft。
- 修复发现的首次保存 bug：Backend GET 对未配置服务返回 NOT_CONFIGURED 占位记录，version=0；此前 Admin 保存时因 target 对象存在而发送 version=0，触发后端 `@Positive Long version` 拒绝。现在仅当 current.version > 0 才发送 version，首次创建省略版本，更新仍保留 CAS。
- exact-head frontend-ci Run #2706（ID `47473053375`）FAILURE；Typecheck/build job没有 step 详情，下载日志返回 Azure BlobNotFound 404，无法归因源码或CI日志基础设施。AI Dev isolation E2E 与 AI Studio/video E2E 均 SKIPPED。
- 本地 TypeScript、ESLint、Vite build、Playwright：NOT_RUN。


## AI Studio 验收边界复核（Issue #982）
- Ops 主线已有 `scripts/acceptance/comfyui_input_image_provider_smoke.py`，支持真实 ComfyUI 上传、ack 校验、input readback SHA-256，以及可选 API workflow 的 LoadImage → prompt → history → output readback。
- `docs/acceptance/evidence/20261202-comfyui-live-smoke` 有 provider upload/readback 与 LoadImage → SaveImage workflow PASS 记录。
- 该证据仅证明 ComfyUI provider 接口级能力，不证明 OneVue tenant asset 授权、staging controller/Auth HMAC、OneVue workflow submit、I2I/Inpaint 消费、OneVue 输出资产持久化。
- 已在 Issue #982 留言明确上述边界；OneVue authenticated E2E 仍 NOT_RUN，不能把 provider smoke 升级为 AI Studio 端到端 PASS。


## 2026-12-05 AI Dev 租户上下文 fail-closed 测试补强
- Backend PR #1366 最新 HEAD：`a5fd743bbed95c9c41e345707b6fa24a5f057add`，OPEN / Draft，6 files，493 additions、1 deletion。
- 新增 `AiLocalEnvironmentTargetRepositoryContextTest`：
  - list/find/create/update/appendScanResult 在缺少 Reactor TenantContext 时均失败；
  - 验证失败发生在 DatabaseClient 交互之前，不允许无租户上下文退化为全表访问；
  - tenant ID 存在但 authenticated user/actor 缺失时，写入返回 403；
  - 非法扫描元数据在访问数据库前被拒绝。
- 该测试使用 mock DatabaseClient，属于 repository context unit test；不代表真实 PostgreSQL 跨租户 A/B 集成验收。
- PR #1366 body 与 Issue #1361 已同步记录。
- 最新 HEAD 暂无 workflow run；此前 Run #8414 属于旧 SHA，不能计入当前验收。
- 本地 Maven/JUnit、PostgreSQL/Flyway、WebFlux authenticated integration、真实 Ollama/ComfyUI：NOT_RUN。


### Exact-head CI refresh
- PR #1366 HEAD `a5fd743bbed95c9c41e345707b6fa24a5f057add` 已触发 backend-ci Run #8416（ID `47473492982`），状态 PENDING；Jobs API 当前为空，尚无 job 级结果，不能标记 PASS。
- Admin PR #374 HEAD `58591c6cee11f4d2f12fae121f21db44e188d750` 对应 Run #2706（ID `47473053375`）仍 FAILURE；认证 AI Dev / AI Studio E2E SKIPPED，CI 日志 Azure BlobNotFound，尚未执行本地前端验收。
- AI Studio PR #1351 已 MERGED，但 Issue #982 仍 OPEN；OneVue authenticated I2I/Inpaint E2E 仍 NOT_RUN。


## 2026-12-05 AI Dev 写操作身份上下文覆盖扩展
- Backend PR #1366 最新 HEAD：`c8d867efb16e20b37ff98bbd6abf896b383b1c79`，OPEN / Draft。
- 扩展 `AiLocalEnvironmentTargetRepositoryContextTest`：租户 ID 存在但缺少 authenticated user ID 时，分别验证 create、update、appendScanResult 都返回 403。
- 三种写操作均验证在任何 DatabaseClient 交互前拒绝；测试使用 `TenantContext.TENANT_ID_KEY`，避免硬编码上下文键。
- 这属于 mock DatabaseClient 的 repository unit test；没有替代真实 PostgreSQL 双租户隔离验收。
- exact-head backend-ci Run #8417（ID `47473760641`）为 PENDING，Jobs API 当前空数组；非 PASS。
- 本地 Maven/JUnit、PostgreSQL/Flyway、authenticated WebFlux integration、真实 Ollama/ComfyUI：NOT_RUN。
- Admin PR #374 保持 OPEN/Draft；Run #2706 FAILURE 且 CI 日志 BlobNotFound，TypeScript/ESLint/Vite/Playwright 本地验收 NOT_RUN。
- AI Studio PR #1351 已合并；Issue #982 仍 OPEN，OneVue authenticated I2I/Inpaint/output asset E2E NOT_RUN。


## 2026-12-05 最新主线核对与 AI Dev 测试增量 PR #1367
### 主线代码核对
- 复核当前 Backend main 后确认：onevue-ai-dev 的 AiLocalEnvironmentController、AiLocalEnvironmentConfigurationService、AiDevSecurityConfiguration（含 @EnableReactiveMethodSecurity）、Service 测试和 Controller 权限/路由契约测试均已存在于 main。
- onevue-ai-config 的 AiLocalEnvironmentTargetRepository 也已存在于 main，使用限定名 aiConfigDatabaseClient，从 Reactor TenantContext 获取 tenant/user，写入路径 fail closed。
- 但 onevue-ai-dev/src/test/java/com/onevue/ai/dev/config/AiLocalEnvironmentTargetRepositoryContextTest.java 在当前 main 不存在。该测试曾在已关闭且未合并的 PR #1366 中提交，不能把 PR 关闭视为测试进入主线。

### 新增测试 PR
- 从当前 main 创建分支 test/ai-local-environment-repository-context。
- 提交：d7f8a2a5e3460fffbdc7fcfaa6bb6d34039a08a4。
- 新 Draft PR #1367：https://github.com/jake1012wj/onevue-webflux/pull/1367
- 只新增 AiLocalEnvironmentTargetRepositoryContextTest，不重复迁移、Repository、Probe、Controller 或 Service 代码。
- 覆盖 list/find/create/update/appendScanResult 在缺失 TenantContext 时拒绝并且 DatabaseClient 无交互；只有 tenant、缺少 authenticated actor 时三个写入口均 403 且无 DB 交互；非法扫描元数据在 DB 访问前拒绝。
- PR 创建时精确 base SHA 868dddd53d3e7d8050576463d1b5af79a9115def，head SHA d7f8a2a5e3460fffbdc7fcfaa6bb6d34039a08a4。
- 精确 HEAD workflow 暂无可见 Run；Maven/JUnit、PostgreSQL/Flyway 双租户集成均 NOT_RUN。保持 Draft。

### Admin #374 CI 可观测性
- 当前 exact head 58591c6cee11f4d2f12fae121f21db44e188d750 的 Run #2706：Typecheck/build FAILURE，两个认证 E2E SKIPPED。
- 重新触发失败任务后仍 FAILURE；Jobs API 没有 step 明细，日志不可取，Run 没有 artifacts。当前 frontend-ci workflow 定义包含 always() diagnostics artifact 上传，但本次 run 未返回 artifact。
- 已审查 PR 三个 changed files：aiConfiguration.ts、AiConfigurationPage.tsx、AiLocalEnvironmentPanel.tsx；静态 diff 确认首次保存 version=0 已省略，但不能代替真实 typecheck/build。
- 本会话无本地仓库 checkout，TypeScript/ESLint/Vite/Playwright 均 NOT_RUN；未推测 CI 失败根因。

### AI Studio 验收边界
- #1192 的历史归档本地 Docker 七菜单 upstream 5xx=0、page-health E2E、e2e-react、health PASS 继续作为历史证据保留。
- 目标部署精确 Backend/Frontend/Ops SHA、deploy-ai-stack、8087/Gateway smoke、同一目标部署上的未认证 401 / 非管理员 403 / 授权 200 仍 NOT_RUN。
- #982 已有 ComfyUI provider upload/readback + LoadImage→SaveImage smoke PASS；OneVue tenant-authenticated staging、I2I/Inpaint 与输出资产持久化仍 NOT_RUN。

### 本轮 GitHub 记录
- #1361 已更新：明确 #1362 merged；#1363–#1366 closed；#1366 未合并，API/service/controller 已核对存在于 main，缺少的 repository context test 改由 #1367 单独补入。
- Admin #374 已更新：CI workflow 定义、无 step 日志/无 artifacts 和本地 NOT_RUN 状态。
- #1192 已更新：区分历史本地 Docker PASS 与目标部署 NOT_RUN，并保持 #982 独立。


## 2026-12-05 PR #1367 扫描元数据边界测试扩展
- PR #1367 分支 `test/ai-local-environment-repository-context` 最新 HEAD：`7ffd2906145915bda1f244f259a55c948e970592`，仍 OPEN / Draft。
- 在 `AiLocalEnvironmentTargetRepositoryContextTest` 增加扫描元数据拒绝路径：targetVersion=0、负耗时、超过 120 秒、ONLINE 携带 errorCode、TIMEOUT 缺少 errorCode、未知 errorCode；所有场景均验证 DatabaseClient 无交互。
- 已更新 PR body 和评论，明确测试范围和验收状态。
- 精确 HEAD workflow 查询暂无 Run；Run #8419 属于前一 HEAD `d7f8a2a...` 且 QUEUED，不可作为最新提交验收。Maven/JUnit、PostgreSQL/Flyway tenant A/B 仍 NOT_RUN。
- 静态源码审查确认测试构造器与仓储 API 签名匹配：repository 使用 public DatabaseClient 构造器，appendScanResult 接受 `(long,long,ScanStatus,String,long)`，TenantContext keys 与公共常量一致。此项仅为源码签名核对，不代表编译或测试通过。


## 2026-12-05 仓储边界审查：拒绝 null 扫描状态（Backend PR #1368）
- 对当前 main 的 `AiLocalEnvironmentTargetRepository.appendScanResult` 做了额外边界审查，发现 status 为 null 且 safeErrorCode 为已知值（如 TIMEOUT）时，原有 ONLINE/errorCode 一致性判断会将 null 当作非 ONLINE 状态，可能通过前置校验并继续走 actor/SQL 路径。
- 新增 Draft PR #1368：https://github.com/jake1012wj/onevue-webflux/pull/1368
- 分支 `fix/ai-local-environment-null-scan-status`，HEAD `000a9f5e7aa8c26c35a1968e53ff8481d954b582`。
- 修复在元数据入口明确拒绝 `status == null`；新增回归测试，使用已知错误码 TIMEOUT 验证返回 ResponseStatusException 且 DatabaseClient 无交互。
- exact-head workflow 查询暂无 Run；Maven/JUnit、PostgreSQL/Flyway 均 NOT_RUN。PR 保持 Draft。
- 同时刷新 PR #1367 最新 HEAD `7ffd2906145915bda1f244f259a55c948e970592` 的 Run #8420（ID `47474623776`）：仍 PENDING，Jobs API 空数组。不可标记 PASS。
- Admin PR #374 最新已知验收仍为 Run #2706 FAILURE，Typecheck/build 无 steps/log（BlobNotFound），AI Dev / AI Studio E2E SKIPPED；本地前端命令仍 NOT_RUN。


## 2026-12-05 PR #1368 回归断言加强与 CI 刷新
- PR #1368 最新 HEAD 更新为 `33744dce416b6e7f8cfb0c1d493e62e29fe0ec4a`；null ScanStatus 回归测试现在明确断言 HTTP 400，而非仅断言任意 ResponseStatusException，并验证 DatabaseClient 无交互。
- 精确 HEAD workflow 查询暂无 Run；Run #8421 对应前一 HEAD `000a9f5e...`，状态 QUEUED，三个 Job（Unit tests、Alert adapter security smoke、PostgreSQL integration tests）均 QUEUED，不能作为最新提交验收。
- PR #1367 Run #8420 仍 PENDING，Jobs API 返回空数组；本地 Maven/JUnit 与 PostgreSQL/Flyway 双租户集成均 NOT_RUN。
- Admin PR #374 仍记录 Run #2706 FAILURE（无可用步骤日志），AI Dev/AI Studio E2E SKIPPED，本地前端验收 NOT_RUN。
- PR #1368 与 #1367 均保持 Draft，未合并；此轮仅完成静态审查和源码提交，不声称测试通过。

- 后续刷新发现 PR #1368 最新 HEAD 已触发 backend-ci Run #8422（ID `47474967966`），状态 PENDING，Jobs API 暂无 Job 明细；PR 描述已更新该精确提交状态。Run #8421 仍是旧提交的 QUEUED，不能替代 #8422。

## 2026-12-05 PostgreSQL 集成测试清单漏检修复
- 静态审查发现 `scripts/acceptance/check_postgres_suite_coverage.py` 仅发现 `*PostgresIT` / `*PostgresIntegrationTest`，漏掉了真实 PostgreSQL 租户集成测试 `onevue-system/.../FileManagerServiceTenantIT.java`（CI 已显式选择该类）。仓库还存在 `onevue-file/.../FileManagerServiceTenantIT.java` 同名租户 IT。
- 新建 Backend PR #1369：将 `*TenantIT` 纳入 PostgreSQL 测试发现，并增加单元回归用例；HEAD `0eb6c849291b086f6f4138ea3a515245899f3bf2`。
- PR #1369 exact-head backend-ci Run #8423（ID `47475273199`）QUEUED，非 PASS；本地 Python unittest 与 PostgreSQL 全套验收 NOT_RUN。
- 发现现有共享 `onevue-test-support` 已统一 PG URL 安全校验、R2DBC 工厂与 namespace 命名，但尚未统一业务表 Fixture/清理生命周期；当前 IT 仍自行创建和清理业务记录。后续应抽象通用生命周期钩子，同时保持业务 SQL/表结构由各模块显式提供，避免公共模块猜表或整库清理。

## 2026-12-05 PostgreSQL Fixture 生命周期公共化首批改造
- 新建 Backend PR #1370，HEAD `4dd254435aafed0a589ef9695d68c5092cb9cd5f`。
- `onevue-test-support` 新增 `IntegrationTestFixtureScope`：显式注册业务清理回调、逆序清理、单项失败后继续执行并汇总 suppressed errors、close 幂等、关闭后拒绝新注册。
- 新增 3 项生命周期单元测试；将 AI Dev `GitConnectionStatusPostgresIT` 的 fixture 列表与 AfterEach DELETE 循环迁移为共享 scope，每条 SQL 仍按 tenant_id + 主键精准删除。
- 已静态确认 onevue-ai-dev 通过 test scope 引用 onevue-test-support；未执行 Maven/JUnit 或 PostgreSQL 测试（NOT_RUN）。
- exact-head backend-ci Run #8424（ID `47475595328`）QUEUED，尚无 PASS；PR #1370 保持 Draft。
- 该公共抽象只统一生命周期机制，不推断业务表、不生成通用 SQL、不做整库清理。后续将按模块逐步迁移 tenant IT，确保每个清理动作均具备明确数据边界。

## 2026-12-05 PostgreSQL Fixture Scope 第二个消费者与清理边界收紧
- PR #1370 在原 AI Dev `GitConnectionStatusPostgresIT` 迁移基础上，新增 `PluginRegistryPostgresIT` 使用共享 `IntegrationTestFixtureScope`。
- 对插件 Registry 清理进一步收紧为 `tenant_id + project_id`，父项目清理为 `tenant_id + id`，避免同租户不同项目间的测试数据互相误删。
- 最新提交 HEAD `fa7a8340dd3822416e40b8187dbd568134ad9a55`；PR #1370 保持 Draft。上一 HEAD 的 Run #8426（ID `47475756549`）PENDING 且 Jobs API 空；最新 HEAD workflow 查询尚未返回结果。
- 本地 Maven/JUnit、PostgreSQL 集成测试均 NOT_RUN。此次仅完成源码迁移与静态 patch 审查，未宣称通过。

- PR #1370 最新 HEAD `fa7a8340dd3822416e40b8187dbd568134ad9a55` 的 exact-head backend-ci Run #8427（ID `47475795213`）为 PENDING，Jobs API 暂无明细；上一 Run #8426 不覆盖最新提交。PR 描述已更新准确状态。
- 同步复查 AI Studio #982：2026-12-02 的真实 ComfyUI Provider 上传/回读及 LoadImage→SaveImage 证据 PASS，但 OneVue tenant-authenticated staging、I2I/Inpaint/IP-Adapter 真实工作流和输入文件清理仍 NOT RUN/未验收；#1192 目标 Docker/Gateway 七菜单逐项部署验收仍 NOT RUN。Admin #374 Run #2706 FAILURE，日志缺失，不能推断源代码根因。

## 2026-12-05 PostgreSQL Fixture 生命周期第三个消费者
- Backend PR #1370 新增迁移 `onevue-ai-dev/.../VectorStoreRegistryPostgresIT` 到共享 `IntegrationTestFixtureScope`，最新 HEAD `667879edcd2be63a9864d51db1b9419b2dd0936c`。
- 修复原清理逻辑按 tenant_id 删除该租户全部 vector config 的过宽范围；现改为 `tenant_id + project_id`，父项目按 `tenant_id + id` 删除。测试内 tenant-wide count 仅用于验证跨项目唯一性，不参与删除。
- 静态 patch 检查确认共享 scope 逆序清理与当前迁移的注册/关闭 API 匹配；不代表编译通过。
- Exact-head backend-ci Run #8428（ID `47475964813`）PENDING，Jobs API 返回空；本地 Maven/JUnit 与 PostgreSQL IT 均 NOT_RUN。PR #1370 保持 Draft。

## 2026-12-05 PostgreSQL Fixture 生命周期第四个消费者
- Backend PR #1370 新增迁移 `TaskTestDesignReviewPostgresIT` 到 `IntegrationTestFixtureScope`，清理顺序为 design → task → session → project，所有删除均限定 tenant 与精确主键。
- 最新 HEAD `53a1f29b0cc664c49f02dd66d2d046a9c2fdc8c6`；最新 SHA 暂未出现 workflow run。Run #8428 属于前一 HEAD，不能作为本提交验收证据。
- 静态审查发现并移除了迁移后遗留的未使用 ArrayList import；patch 仅说明源码变更，未执行编译。
- Maven/JUnit 与 PostgreSQL IT 均 NOT_RUN；PR #1370 保持 Draft。

## 2026-12-05 PostgreSQL Fixture 生命周期第五个消费者
- Backend PR #1370 新增迁移 `SnapshotCaptureLeaseRepositoryPostgresIT` 到共享 `IntegrationTestFixtureScope`。Lease 删除按 `tenant_id + task_id`，随后按精确 task/session/project 主键清理。
- 最新 HEAD `bb3316d99c35b4c901e9f76d8011c63bd0a2fd4c`；exact-head backend-ci Run #8433（ID `47476209716`）PENDING，Jobs API 返回空。
- Patch 静态检查确认 List/ArrayList 旧追踪结构和 import 已移除，清理循环替换为 scope.close()；未执行 Java 编译或测试。
- Maven/JUnit、PostgreSQL IT 均 NOT_RUN；PR #1370 保持 Draft。

## 2026-12-05 PostgreSQL Fixture 生命周期第六个消费者
- Backend PR #1370 新增迁移 `AiDevProjectWorkspaceBindingStorePostgresIT`。清理按 `tenant_id + project_id` 删除 workspace binding，再按 `tenant_id + id` 删除 project。
- 最新 HEAD `a7f8142d74473a1f5e57d58f600636a7fdefbf75`；最新 SHA 暂无 workflow run。Run #8433 属于上一个 HEAD，不覆盖本次提交。
- Patch 检查确认旧 List/ArrayList fixture 容器及逐项 cleanup 循环已替换为 scope 注册与 close；Maven/JUnit 和 PostgreSQL IT 均 NOT_RUN。PR #1370 保持 Draft。


## 2026-12-05 PostgreSQL Fixture 生命周期第七个消费者
- Backend PR #1370 新增迁移 `TaskPlanningPauseCancelPostgresIT` 到共享 `IntegrationTestFixtureScope`，移除旧 `List<Fixture>` / `ArrayList` 追踪与手写 AfterEach 删除循环。
- Fixture 注册顺序为 project → session → task → task events，scope 按逆序执行，保证 events → task → session → project；每条删除均限定 `tenant_id` 与精确资源主键。
- 新提交 `c9993da48cf3bb561e5a52cc4b61ed8f237167d0`，PR #1370 当前仍 Draft。
- Exact-head backend-ci Run #8440（ID `47476590358`）PENDING，Jobs API 尚无 Job 明细；不能标记 PASS。Maven/JUnit 与 PostgreSQL IT 均 NOT_RUN。
- 下一项复杂测试 `TaskAgentProfileSnapshotDriftPostgresIT` 仍有 tenant-wide provider / stage route 删除；`McpServerRegistryPostgresIT` 还涉及 trigger 和多张租户级清理，暂不直接迁移，先拆解并收紧数据边界。


## 2026-12-05 PostgreSQL Fixture 生命周期第八个消费者与租户删除范围收紧
- Backend PR #1370 新增迁移 `TaskAgentProfileSnapshotDriftPostgresIT`，使用共享 `IntegrationTestFixtureScope`，移除旧 List/ArrayList fixture 列表和手写 AfterEach 清理循环。
- 修复原清理范围过宽的问题：Provider 删除限定 `tenant_id + provider_key='openai'`；Stage Model Route 限定 `tenant_id + stage_code='CODE_IMPLEMENTATION'`；Agent Profile 按 `tenant_id + profile_id`；Task/Event/Runtime Snapshot 按 tenant 与专属 project/task 子集；Session/Project 按 tenant 与精确主键。
- Fixture 在每个资源创建成功后立即注册清理动作，避免后续资源创建失败时遗漏已创建资源；scope 逆序清理顺序为 runtime snapshots → task events → tasks → stage route → provider → profile → session → project。
- 最新提交 `91739a1486994b3c90127db9af8cbc579abb57f3`；exact-head workflow 查询暂无 Run。此前 Run #8440 对应旧 HEAD，不能覆盖本次提交。
- 静态检查确认两个新增消费者均使用共享 scope、没有旧 List/ArrayList 追踪结构，清理 SQL 已按 tenant 和专属资源收窄；这不代表 Java 编译或数据库测试通过。Maven/JUnit、PostgreSQL IT 均 NOT_RUN，PR #1370 继续 Draft。


## 2026-12-05 PostgreSQL Fixture 生命周期第九个消费者
- Backend PR #1370 分支新增迁移 `AiDevProjectWorkspaceBindingLookupPostgresIT`，提交 `d64306b2a34d53c9f1b31a15e3294c47585e2c0c`。
- 移除 List/ArrayList fixture 列表；Project 创建后立即注册按 `tenant_id + project_id` 删除，Binding 创建成功后注册按 `tenant_id + project_id` 删除；scope 逆序执行 Binding → Project，fixture 中途失败也能清理已成功创建的父资源。
- 静态文件回读确认使用共享 `IntegrationTestFixtureScope`、无旧 List/ArrayList、清理 SQL 有租户与项目边界。此项不是编译或集成测试结果。
- 当前分支 ref 已指向 `d64306b2a34d53c9f1b31a15e3294c47585e2c0c`，PR API 的 head SHA 暂时仍显示前一提交，等待 GitHub PR 元数据同步；新 SHA exact-head workflow 查询暂无 Run。Maven/JUnit 与 PostgreSQL IT NOT_RUN。


## 2026-12-05 PR #1370 状态变更核验
- 刷新 GitHub REST 后确认 Backend PR #1370 已于 2026-12-05T04:05:41Z 关闭，merged=false；不得继续将其描述为 open，也未擅自重新打开。
- 关闭时 PR API head 为 91739a1486994b3c90127db9af8cbc579abb57f3（10 个文件）。其后工作分支 ref 已推进到 d64306b2a34d53c9f1b31a15e3294c47585e2c0c，含第九个消费者 AiDevProjectWorkspaceBindingLookupPostgresIT，但关闭 PR 的 head / changed-files API 尚未包含该提交。
- Run #8441（ID 47476746326）对应关闭前 PR HEAD 91739a...，仍 PENDING 且 Jobs API 空；分支最新 SHA d64306b... 暂无 workflow。所有本地 Maven/JUnit 与 PostgreSQL IT 仍 NOT_RUN。
- 后续应先明确替代 PR 承载方式，再继续扩展，避免在已关闭 PR 上误报验收或擅自重开。


## 2026-12-05 PostgreSQL Fixture follow-up PR #1371 与清理回调加固
- 未重开已关闭未合并的 PR #1370；从其最新分支提交 d64306b2a34d53c9f1b31a15e3294c47585e2c0c 创建新分支 feat/shared-postgres-fixture-cleanup-scope-followup 和 Draft PR #1371。
- PR #1371 以当前 main f5ab6843024ef5af1ae4ba6fa2d557b06f3199ee 为基线。公共 Fixture helper 和前 4 个消费者已在基线，因此本 PR 实际差异为 5 个文件；累计公共 Fixture 覆盖 9 个 AI Dev PostgreSQL IT 消费者。
- 最新 HEAD 9846b5f9baa3143eefc0a5da24203bac8de10a2a。进一步将 Workspace Binding Store 清理拆分为 Binding、Project 两个逆序回调；Snapshot Capture Lease 按资源创建顺序立即注册 Project、Session、Task、Task Events、Lease 的独立清理回调，均限制 tenant 与精确资源键。
- 静态回读 5 个 PR 消费者：均使用 IntegrationTestFixtureScope、无 List<Fixture>/ArrayList、AfterEach 调用 close；该结果不代表编译或数据库验收通过。
- 最新 HEAD 暂无 GitHub Actions Run。PR 创建时早期 HEAD Run #8450（ID 47484920920）Jobs 曾 QUEUED，不能覆盖当前 HEAD。Maven/JUnit、PostgreSQL IT NOT_RUN；PR #1371 保持 Draft。


## 2026-12-05 MCP Registry PostgreSQL IT 清理风险复核
- 检查 `McpServerRegistryPostgresIT` 与 V233/V234 migration：`ai_dev_mcp_tool_grant_event` 明确是 append-only，UPDATE/DELETE 由 `trg_ai_dev_mcp_tool_grant_event_immutable` 拒绝，TRUNCATE 也有独立拒绝触发器；grant_event 对 grant 是 ON DELETE RESTRICT，grant 又引用 server/manifest/project。
- 现有测试 `@AfterEach` 使用 `ALTER TABLE ai_dev_mcp_tool_grant_event DISABLE TRIGGER USER` 后按 tenant 删除审计事件，再恢复 trigger；这会临时改变整张表的触发器状态，并绕过业务不可变审计约束，存在并行测试互相影响及测试语义失真的风险。
- 因此本轮明确不迁移该测试、不复制该清理方式。安全方向是将该测试放在一次性隔离的 PostgreSQL database/schema 生命周期中，整个隔离环境销毁来清除 append-only 事件；不能通过业务 DELETE 或全局 disable trigger 清理生产语义数据。
- 另检查 `AiDevTestExecutionGrantIssuerPostgresIT`，其注释已说明 disposable DB + unique tenant，且会 disable/enable patch apply attempt 状态 guard；该类也不适合直接迁移为普通 DELETE callback，需先统一设计隔离 DB 生命周期。
- PR #1371 最新 HEAD `9846b5f9baa3143eefc0a5da24203bac8de10a2a` 的 Run #8450（ID `47485015009`）仍 PENDING，Jobs API 当前空；Maven/JUnit、PostgreSQL IT NOT_RUN。


## AI Studio 本地环境扫描并发版本保护（2026-12-05 17:25 +0800）

- 新建 Admin PR #376：fix(ai-studio): discard stale local environment scan results。
- 修复 AiLocalEnvironmentPanel 扫描竞态：扫描期间若保存或刷新得到更新的 target version/baseUrl，旧扫描响应不得用闭包捕获的旧 target 覆盖当前状态；保留最新 target，并将状态标记为 STALE，要求重新扫描。
- 新增 Playwright E2E：先保存 version 1，挂起其扫描响应，再保存 version 2，最后释放 version 1 的扫描响应；断言页面仍保留 version 2 地址，并提示需重新扫描。
- PR #376 基于 Admin main `7e62cf5993e0361e3d7430a08d7b5ba69b454349` 创建，HEAD `748ad7a96f2e06bdaf777e66b0c65b95121f0a53`，Draft/open，未合并。
- TypeScript、ESLint、Vite、Playwright 本地验收 NOT_RUN；等待 exact-head CI。既有 Admin main 构建失败无 steps/logs/artifacts，不可视为此改动通过或失败。


## PR #376 exact-head CI recheck（2026-12-05 17:27 +0800）

- Exact-head Run #2713 / ID `47498524397` completed FAILURE：Typecheck/build FAILURE；Authenticated AI Studio/video E2E SKIPPED；AI Dev isolation E2E SKIPPED。
- Jobs API 三个 Job 均 steps=null、logs_url=null，Artifacts 0。无法取得 TypeScript 或 Vite 具体错误，也没有 Playwright 执行证据。
- 该状态与当前 Admin main Run #2712 的无 steps/无 artifacts 失败形态一致，暂时归类为 CI execution evidence unavailable，不将其当作本 PR 源码错误，也不标记通过。
- PR #376 保持 Draft；本地 TypeScript/ESLint/Vite/Playwright NOT_RUN。


## PR #376 server-version fence and latest run（2026-12-05 17:30 +0800）

- 进一步补强扫描回执校验：除比较当前 UI target.version/baseUrl 与发起扫描时快照外，也要求 result.targetVersion 与发起扫描版本一致；任何一个版本不匹配都保留最新 target 并标记 STALE。
- 最新 PR #376 HEAD `098e62ce1b07849b7ff5f7bb792f0bc8153c6e03`；Run #2714 / ID `47498644143` completed FAILURE，Typecheck/build FAILURE，AI Dev isolation E2E 与 AI Studio/video E2E SKIPPED。三个 Job 均 steps=null/logs_url=null，Artifacts 0。
- 不能从该 run 推断 TS 错误；本地 TypeScript/ESLint/Vite/Playwright 仍 NOT_RUN。PR #376 保持 Draft。


## PR #376 fixture correction and stale-result feedback（2026-12-05 17:36 +0800）

- 修复 Playwright 竞态测试末尾误引用 `stored` 的 TypeScript 变量错误，统一读取 fixture 的 `state.stored`。
- AiLocalEnvironmentPanel 增加 latest target ref：异步扫描结束时再次检查当前 target version/baseUrl 与请求快照及服务端 `targetVersion`；如果已变化，保留最新配置、标记 STALE，并显示警告，不再显示与页面状态矛盾的 ONLINE 成功 toast。
- 最新 Admin PR #376 HEAD `42eec53cf3c3b0c2605e803738be9760df0a83c7`；Run #2716 / ID `47498900613` completed FAILURE，Typecheck/build FAILURE，两个认证 E2E SKIPPED；Jobs steps/logs_url 均为空，Artifacts 0。不能推断源码具体错误；本地 TS/ESLint/Vite/Playwright NOT_RUN。
- PR #376 继续 Draft，不合并。


## PR #376 closed-state correction（2026-12-05 17:39 +0800）

- GitHub 当前返回 Admin PR #376 `CLOSED`、`merged=false`，closed_at `2026-12-05T08:24:38Z`。不重新打开，也不自动创建重复 PR。
- 相关分支 `fix/ai-local-environment-scan-version-race-20261205` 后续仍有提交，最新 HEAD `235a0c10c588fff4399ea97a892485e2adb8160d`：将 latest target ref 同步封装为事件处理器内的 `updateTargets`，避免在 render 阶段写 ref；扫描返回时比较当前 URL/version 与 server targetVersion，旧结果只标记 STALE 并显示警告。
- 最新分支提交发生在 PR 关闭之后，没有对应的 exact-head CI run。此前 Run #2716 / `47498900613` 对 HEAD `42eec53...` 仍是 Typecheck/build FAILURE、认证 E2E SKIPPED、steps/logs/artifacts 均无；不能代表后续 HEAD。
- Admin main 当前 HEAD `bdb0af858a40d6c31109721f29f8584f7174e342`；本地 TS/ESLint/Vite/Playwright 仍 NOT_RUN。代码分支保留供后续审查，不视为已合并或验收通过。


## PR #377 clean follow-up from latest main（2026-12-05 16:34 +0800）

- PR #376 已 CLOSED 且未合并；未重新打开旧 PR。对比最新 Admin main `bdb0af858a40d6c31109721f29f8584f7174e342` 与后续修复分支，差异仅为 `AiLocalEnvironmentPanel.tsx`，E2E 竞态用例已经存在于 main。
- 新建分支 `fix/ai-local-scan-stale-result-guard-20261205`，基于最新 main 创建 Draft PR #377。
- 仅移植面板修复：使用 `updateTargets` 统一同步 state/ref 写入；不在 render 阶段赋值 ref；扫描完成比较当前 URL/version 和服务端 targetVersion；过期结果保留最新配置、标记 STALE 并提示重新扫描。
- 最新 HEAD `256965b54e3b8e8bd475b56031c4f64a08fc5c0b`。Run #2718 / `47499769697` completed FAILURE：Typecheck/build FAILURE，两个认证 E2E SKIPPED，steps/logs_url 均空、Artifacts 0。无法归因具体编译错误；本地 TypeScript/ESLint/Vite/Playwright NOT_RUN。PR #377 保持 Draft。
