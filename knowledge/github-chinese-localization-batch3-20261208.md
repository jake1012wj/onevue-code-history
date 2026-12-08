# GitHub 中文化第三批：活跃 Issue 与分支备注登记（2026-12-08）

## 一、活跃 Issue 标题中文化补充

本轮补齐此前开放 Issue 清单中剩余的英文标题。技术术语、协议名、产品名、类名和 API 保留原文。

### Backend
- #1078：[AI Dev] 实现仅元数据的 Git 连接状态与无网络授权能力
- #901：[AI Studio] 将 Upscale 能力版本固化到执行依赖快照
- #899：[AI Studio] 将已审查的 Upscale DAG 预算接入混合 ComfyUI 阶段 Worker
- #863：[AI Studio] 将 Model Upscale 倍数预算绑定到实际部署模型能力
- #858：[AI Studio] 完成图像生成 T2I/I2I/Inpaint/Upscale/ControlNet/IPAdapter 真实推理验收
- #856：[AI Studio] 完成视频 Range 浏览器验收与 Wan T2V/I2V 端到端生成证据
- #853：[AI Dev] 补齐 WorkspaceSnapshotProvider 的 TOCTOU 防护与 PostgreSQL/R2DBC 集成验收
- #1284：[AI Studio] 为 ComfyUI 配置菜单提供安全的运行时配置管理 API
- #1193：[AI Dev] 实现 Worker v2 阶段 Outbox 认领、租约、重试调度器与可信进程环境
- #975：[AI Dev] 完成剩余阶段模型路由运行时与测试 Runner 分离
- #973：[AI Dev] 实现向量库连接、Embedding 配置与项目隔离检索
- #972：[AI Dev] 实现功能插件 Registry、版本化能力声明与授权策略
- #971：[AI Dev] 实现 MCP Server 动态注册、作用域与受控工具权限

### Admin
- #387：[Admin] 角色授权改为在菜单树内聚合按钮与数据权限
- #363：[CI] 排查前端 Actions 重复发生的步骤前失败及日志缺失
- #304：[修复] 稳定批量关闭标签页 E2E 期间的上下文菜单弹窗
- #278：[测试] 完成动态配置中心合并后的验收
- #269：[功能] 构建八大区域动态配置中心与任务快照视图

### Ops
- #114：[验收] 增加核心影响差异门禁，避免仅模块变更重复执行核心登录 E2E
- #106：[CI] 排查 Worker Apply PR #104 在 Runner 执行前失败的问题
- #105：[AI Dev Apply] 在回执签名器中强制校验候选结果与回读结果一致
- #33：[AI Dev] 集成签名 Worker 快照与独立授权的 TEST_EXECUTION Runner

本轮以上标题修改均由 GitHub Issue 更新接口返回成功。未修改历史提交信息、外部引用和第三方评论。

## 二、分支分页盘点

GitHub branches API 每页 100 条。本轮读取情况：

| 仓库 | 第 1 页 | 第 2 页 | 第 3 页 | 说明 |
| --- | ---: | ---: | ---: | --- |
| Backend | 100 | 100 | 100 | 至少 300 条；尚未读到末页，继续分页 |
| Admin | 100 | 100 | 100 | 至少 300 条；尚未读到末页，继续分页 |
| Ops | 100 | 48 | 0 | 已读到末页，共 148 条 |
| Code History | 24 | 0 | 0 | 已读到末页，共 24 条 |

Backend/Admin 不能将前 300 条当作完整分支清单。对它们仍需继续翻页，直到返回少于 100 条。

## 三、活跃候选分支中文备注登记

以下分支因名称包含近期任务日期或与当前工作主题直接相关，被列为优先核对候选。此处仅记录远程分支 HEAD；没有证据证明它们仍在开发或与某 Issue 对应，因此状态和关联任务保持“待确认”，不能自动视为活跃或已验收。

| 仓库 | 分支 | HEAD SHA | 中文备注/目标 | 关联任务 | 状态 |
| --- | --- | --- | --- | --- | --- |
| Backend | chore/chinese-openapi-layered-docs-20261208 | dea73a25bd984cf30c9d07ca5e908c57e42d0694 | OpenAPI 分层中文文档治理 | 待确认 | 待确认 |
| Backend | architecture/full-domain-framework-decoupling-20261207-v2 | 92fa40306de6128b44ef8c9eb2de85ecccf01414 | 全域模块与框架边界解耦 | 待确认 | 待确认 |
| Admin | chore/enforce-admin-page-standard-20261208 | b4af3cfdb9f8bcbd18715dde5f27971d73175f4b | 管理端页面标准强制检查 | 待确认 | 待确认 |
| Admin | feat/ai-chat-dynamic-provider-picker-20261203 | 4ffb5d0275f80d5ad7aa18ceba0d6ec356b91fea | AI 对话动态模型供应商选择 | 待确认 | 待确认 |
| Ops | docs/acceptance-i18n-rbac-20261208 | 69747abcce8ea92e5b99de6a3d78581b3626d708 | 国际化与 RBAC 验收规则文档 | 待确认 | 待确认 |
| Ops | evidence/rbac-concurrency-revocation-20261208 | 496135c0b2af3ac787cbdd7653d45af20b5c6429 | RBAC 并发与撤权验收证据 | 待确认 | 待确认 |
| Ops | docs/model-assisted-local-acceptance-20261208 | 4dc08364e0ca7c998e8454765af9f1661934f1a5 | 模型辅助本地验收规范 | 待确认 | 待确认 |
| Code History | docs/backend-i18n-resource-files-20261208 | 4ca7d19e7643853a2708b9dd5251fd2ad2760fab | 后端按语言管理国际化资源文件 | 待确认 | 待确认 |

每条分支的基准 SHA、关联 Issue/PR、最近提交时间、风险和验收命令尚未完成核验。GitHub Git ref 不支持通用备注字段，需将完整中文备注写入关联 Issue/PR 或仓库分支登记文档。

## 四、标签迁移结论

当前没有可用的安全标签创建/编辑工具接口。本轮不直接重命名 accessibility、bug、documentation、enhancement、duplicate、good first issue、help wanted、invalid、question、security、wontfix 等现有标签，避免破坏 GitHub Actions、Runner 或查询逻辑。

建议中文显示名映射（仅作为迁移提案，尚未执行）：

| 现有标签 | 建议中文名 |
| --- | --- |
| accessibility | 无障碍 |
| bug | 缺陷 |
| documentation | 文档 |
| enhancement | 功能增强 |
| duplicate | 重复问题 |
| good first issue | 适合新贡献者 |
| help wanted | 需要协助 |
| invalid | 无效问题 |
| question | 问题咨询 |
| security | 安全 |
| wontfix | 不予修复 |

必须先完成 workflow、脚本、Runner、自动化查询和报表引用扫描，再决定是否新增中文标签并迁移现有任务。当前标签引用扫描为 NOT_VERIFIED。

## 五、下一批执行

- [ ] Backend/Admin 分支 API 继续分页，直到末页；记录总数和完整 SHA。
- [ ] 将分支候选与开放 Issue/PR、最近提交和部署引用关联，确认真实活跃状态。
- [ ] 对优先分支补充中文备注，包括基准 SHA、目标、范围、风险、验收证据。
- [ ] 检查 Issue 正文与 PR 描述的英文维护者内容，分批翻译；保留命令、代码和历史引用。
- [ ] 检查标签引用和自动化影响，再执行中文标签迁移。
- [ ] 检查仓库简介、里程碑、Wiki、发布说明及项目看板说明。

## 六、验收状态

- 本轮 GitHub Issue 标题写入：已返回成功。
- 分支分页：Backend/Admin 未完成；Ops/Code History 已读到末页。
- 分支活跃性与基准 SHA：NOT_VERIFIED。
- 标签引用扫描与迁移：NOT_VERIFIED。
- 本地 YAML 校验、构建、单元测试、集成测试、E2E：NOT_RUN。

## 七、后续分页补充

继续读取 Backend 第 4–12 页，均为每页 100 条，说明 Backend 当前至少有 1,200 条分支，仍未到末页。Admin 第 4 页 100 条、第 5 页 21 条，至此已读到末页，共 421 条分支。Ops 共 148 条，Code History 共 24 条。

| 仓库 | 已确认分支总量/下限 | 分页状态 |
| --- | ---: | --- |
| Backend | 至少 1,200 | 未到末页，仍需继续翻页 |
| Admin | 421 | 已到末页 |
| Ops | 148 | 已到末页 |
| Code History | 24 | 已到末页 |

Backend 分支数量异常庞大，含大量 acceptance、carry、backup、pr、docs 和 feature/fix 历史分支。不能简单删除或翻译分支名。下一步应先按开放 PR、开放 Issue、最近提交、部署引用和是否为临时验收分支分组，优先归档/清理已合并且无引用的历史分支，但必须先检查保护规则与工作流引用。

本轮未取得 GitHub 仓库简介/描述更新能力，也未取得创建/编辑标签、里程碑的工具接口，因此不能声称已更新这些 GitHub 平台元数据。后续需要有相应权限的 GitHub 管理入口执行。仓库简介、标签和里程碑中文化当前仍 NOT_VERIFIED。


## 八、Backend 分支全量分页完成（2026-12-08）

继续读取 Backend 第 13–18 页：第 13–17 页每页 100 条，第 18 页 25 条后结束。结合前序第 1–12 页，Backend 分支总数确认为 1,725 条。四仓库分支分页总量如下：

| 仓库 | 分支总数 | 分页状态 |
| --- | ---: | --- |
| Backend | 1,725 | 已到末页 |
| Admin | 421 | 已到末页 |
| Ops | 148 | 已到末页 |
| Code History | 24 | 已到末页 |
| **合计** | **2,318** | **四仓库分页完成** |

以上只代表 GitHub branches API 当前可见 ref 的数量，不代表活跃分支数量。下一步应将 2,318 条分支按最近提交时间、开放 PR 头分支、关联 Issue、部署引用、保护规则和分支用途分类。优先处理有开放任务关联的分支；历史 acceptance/carry/backup/pr 分支在确认无引用前不得删除。

## 九、本轮 Issue 正文中文摘要补充

在保留原始英文技术描述、命令和证据的前提下，为以下 9 个开放 Issue 正文增加了中文执行摘要：

- Backend：#1411 PostgreSQL 集成测试覆盖、#1377 Worker v2 晋级应用边界、#1284 ComfyUI 运行时配置 API、#1089 规划暂停/取消竞态。
- Admin：#363 Actions Runner 启动前失败诊断、#278 动态配置中心合并后验收。
- Ops：#106 Worker Apply Runner 启动前失败、#105 晋级回执候选/回读一致性、#33 独立授权 TEST_EXECUTION Runner。

本轮更新接口均返回成功。正文中的英文历史证据未删除，避免破坏命令、日志和技术上下文。尚未对其余所有 Issue 正文及评论完成全量语言盘点。


## 十、第四批：开放任务核对与跨仓验收规则补强（2026-12-08）

### 10.1 开放任务状态核对

重新读取四仓库 GitHub API：Backend 当前开放 Issue 30 个，Admin 10 个，Ops 5 个，Code History 0 个；四仓库当前开放 PR 均为 0。开放 PR 为 0 只表示当前没有 open 状态 PR，不代表没有未合并分支、Draft 记录或待处理工作。活跃开发仍需以 Issue、分支 HEAD、最近提交和本地 Runner 证据交叉判断。

### 10.2 RBAC 撤权与资源树依赖补强

已在 Backend #1559 追加中文执行顺序：先保证角色/数据权限变更的授权版本失效与持久化补偿，再确定 DB auth_version 与 Redis 缓存权威关系，明确 user-global/tenant-scoped 粒度；同时要求 #1557 先固化现有多角色/空值兼容语义。Backend #1464 与 Admin #386/#387 必须共享统一资源树契约，不能由前端拼装旧接口。生产 ABAC PEP 切换与旧 RBAC 表删除继续禁止。

### 10.3 E2E 与 core-impact 联动

已在 Admin #409 和 Ops #114 追加规则：普通业务 E2E 使用 Runner 独立 BrowserContext 和隔离 storageState，单任务复用认证状态；登录/登出/过期/刷新恢复等破坏性测试独立隔离。core-impact 决定需要运行哪些 suite，但无论类别如何都不得接管用户当前浏览器。证据需记录 browser_isolated、user_browser_touched、auth_login_count、full_page_reload_count、login_redirect_count、auth_failure_count、retry_count、auth_state_reused，不记录凭据或 storageState 内容。

### 10.4 本轮修改记录

- Backend #1559：追加撤权优先级和跨仓依赖评论，评论 ID 7521688540。
- Admin #409：追加 E2E 会话保护边界评论，评论 ID 7521689391。
- Ops #114：追加 core-impact 与 E2E 隔离联动评论，评论 ID 7521690498。

### 10.5 仍需执行

- [ ] 将 2,318 条分支与最近提交、开放 Issue、部署引用、保护规则关联，识别真正活跃分支及归档候选。
- [ ] 全量盘点活跃 Issue/PR 正文、评论和评审意见的语言；当前只完成若干批次。
- [ ] 扫描 workflow、Runner、脚本和报表对现有标签的引用后，再决定中文标签迁移。
- [ ] 取得可写平台元数据的授权接口后，再处理仓库简介、标签、里程碑、Wiki 和项目看板说明。
- [ ] YAML 解析、Git 提交模板本地启用、构建、单元、集成、E2E 仍保持 NOT_RUN，除非本地可信 Runner 提供精确 SHA 的执行证据。


## 十一、第五批：实时基线、标签工作流初筛与验收任务复核（2026-12-08）

### 11.1 四仓库实时 main 基线

本轮通过 GitHub Git Ref API 重新读取：

| 仓库 | main SHA |
| --- | --- |
| Backend（onevue-webflux） | `3af2824802e463019daa0d32779a6b497f6859a9` |
| Admin（onevue-admin） | `9023311d29b63bc4846b6f4b04c96008478aa954` |
| Ops（onevue-ops） | `2dd7aa6538c5e50c9f6686eb648d595aa04c8c72` |
| Code History（onevue-code-history） | `80307e85249d9ca24cd55ef1287acbffcd5a3ba9` |

这些 SHA 是本轮读取时的远程 main 基线；任何后续代码验收必须重新读取目标分支 HEAD，不能沿用本表作为未来验收 SHA。

### 11.2 GitHub Actions 工作流标签初筛

读取并检查以下 6 个工作流文件：

- Backend：`.github/workflows/backend-ci.yml`（Blob SHA `33611c479103052296fb2a436427a8cc1fa92e2e`）
- Admin：`.github/workflows/frontend-ci.yml`（Blob SHA `2d6f0d4c36f0d797095b2687c2247054d027cc42`）、`.github/workflows/ollama-probe.yml`（Blob SHA `d00bc2d2ad6c70e477346cf44c0f0c33c5518cec`）
- Ops：`.github/workflows/ci.yml`（Blob SHA `5e4e023fa9be61fad2fbdd55b550e5a7d924fa4d`）、`.github/workflows/deploy-all.yml`（Blob SHA `4ff210eddaf6998c892fed734254e827cf130d8f`）、`.github/workflows/mfa-ci.yml`（Blob SHA `ed7a25755a1c0d86709c9a909aaf3752c4e709d3`）

上述 6 个文件中未发现对默认英文 Issue 标签名的直接引用。这只是工作流文件的静态初筛，不覆盖 Runner、脚本、复合 Action、查询、报表、外部集成及所有维护自动化；因此标签迁移安全性仍为 `NOT_VERIFIED`，本轮没有执行标签重命名。

Code History 仓库当前未发现 `.github/workflows` 目录。

### 11.3 验收任务实时复核

- Backend #1559 仍为 OPEN。本轮追加评论 ID：`7521752597`，要求先建立 DB/Redis/JWT/Gateway authVersion 全链路调用图，再以持久化版本和可靠补偿机制修复角色/数据权限变更撤权，随后运行真实受保护 API 回归；生产 ABAC PEP 仍受 Phase 0 与独立安全审查门禁约束。
- Admin #409 仍为 OPEN。本轮追加评论 ID：`7521753789`，要求先落地独立 auth-setup、隔离 storageState、普通业务用例认证复用和破坏性认证用例隔离；本地 E2E 未执行前保持 `NOT_RUN`。
- Ops #129 本轮追加第五批记录评论 ID：`7521754889`。

以上为 GitHub 任务记录与静态检查更新，不代表产品代码已经修复，也不代表本地构建、单元、集成、API 或 E2E 已通过。

### 11.4 当前门禁

- 四仓库 main SHA：本轮已读取；后续执行前仍须刷新。
- 6 个 Actions 工作流文件标签引用初筛：已完成；全仓 Runner/脚本/复合 Action/查询引用：`NOT_VERIFIED`。
- 默认英文标签迁移：未执行，等待完整依赖扫描和兼容方案。
- 2,318 条分支的活跃性、部署引用、保护规则与归档分类：`NOT_VERIFIED`。
- Issue/PR 全量正文、评论和评审意见中文化：仍未完成。
- 本地 YAML 解析、Git 提交模板启用、构建、单元、集成、API、E2E：`NOT_RUN`。



## 十二、第六批：RBAC 与 E2E 当前源码复核（2026-12-08）

### 12.1 Backend RBAC 静态源码证据

本轮重新读取 Backend `main`：`3af2824802e463019daa0d32779a6b497f6859a9`。

- `AdminServiceImpl.saveUserDataPermissions`（约第 1507 行）替换 `onevue_user_data_scope` 后未见授权版本 bump 或 session revoke。
- `AdminServiceImpl.assignRoles`（约第 3854 行）使用 `@Transactional` 并调用 `replaceRoles`，当前方法体未见授权版本 bump 或 session revoke。
- `AdminServiceImpl.assignRolePermissions`（约第 3814 行）先调用 `roleService.assignPermissions`，再逐用户执行 `sessionRevoker.revokeAll`；需要核实事务传播边界，并补充失败补偿/可靠重试。
- `AuthVersionStore` 使用 Redis user-global key：`onevue:auth:user:auth-version:<userId>`，提供 set/bump。
- `AuthVersionFilter` 对缺少 `authVersion` 或 `userId` claim 的认证 Token 当前返回 true；Redis key 缺失时按 false 处理并返回 401。必须验证所有受保护 JWT 都包含必要 claim，以及 Redis 初始化/重建流程。
- `AuthServiceImpl` 登录上下文从 DB 用户记录读取 `auth_version`（null 默认 1）；`UserRepository.bumpAuthVersion` 已定义 DB 递增查询，但本轮未证明授权变更入口调用它。

已将以上证据追加到 Backend #1559 正文。当前确认两个 P0 授权变更入口缺少可见版本失效调用，但尚未全仓证明其他调用链或事务行为。未修改产品代码，未执行测试。

### 12.2 Admin E2E 静态源码证据与判断纠正

本轮重新读取 Admin `main`：`9023311d29b63bc4846b6f4b04c96008478aa954`。

- `playwright.config.ts` 已有 `ai-config-auth-setup` 与 `ai-config-authenticated` project，后者依赖 setup 并使用 `test-results/.auth/ai-config-user.json`。
- `e2e/ai-config.setup.ts` 已存在，执行登录并生成 storageState。
- `.gitignore` 已忽略 `test-results`，降低认证状态文件被 Git 跟踪的风险。
- `e2e/fixtures/session-aware-test.ts` 中 `user_browser_touched`、`auth_state_secret_persisted` 为固定/空值，不能作为真实检查结果；`auth_state_reused` 只根据 project.use.storageState 是否为字符串推断，证据强度不足。
- 仅检查了 AI Configuration 和会话刷新专项 spec，不能推断所有普通业务 spec 已完成迁移。

因此修正此前“没有 setup 文件”的不准确描述：当前属于“已有局部认证复用雏形，但证据真实性、凭据/产物隔离和普通 spec 全量迁移未完成”。已向 Admin #409 追加评论，评论 ID：`7521847669`。本轮未执行 Playwright，仍为 `NOT_RUN`。

### 12.3 Ops 总控记录

已向 Ops #129 追加第六批源码复核记录，评论 ID：`7521856535`。所有未执行测试继续标记 `NOT_RUN`；标签全仓依赖、分支活跃性和其余 GitHub 内容语言盘点继续标记 `NOT_VERIFIED`。

### 12.4 下一步实施门禁

1. Backend 先明确 DB auth_version 权威源、Redis 初始化/故障恢复、事务后可靠补偿/outbox 与 user-global/tenant-scoped 语义，再修改授权入口。
2. Admin 修正会话指标，验证专用账号、storageState 文件权限、trace/report/artifact 泄漏边界，并盘点普通 spec 的重复登录和无条件导航。
3. Backend 与 Admin 分开执行本地定向验收；任何一方失败不得阻塞另一方开发。
4. 当前无产品代码提交；本地构建、单元、集成、API、E2E 均为 `NOT_RUN`。


## 十三、第七批：Admin E2E 指标真实性代码改造（2026-12-08）

本轮首次在 Admin 产品代码仓库创建实际修复分支与 Draft PR：

- PR：Admin #410（https://github.com/jake1012wj/onevue-admin/pull/410）
- 分支：`fix/e2e-session-metrics-evidence-20261208`
- HEAD：`5e94dbbc230a929d69d234d40f0604afce476b3f`
- 基准 main SHA：`9023311d29b63bc4846b6f4b04c96008478aa954`
- 变更文件：`e2e/fixtures/session-aware-test.ts`。

实际改造：将页面 fixture 无法证明的凭据泄漏指标由固定 `false` 改为 `null`；将 storageState 路径已配置与认证状态已复用分开判断，仅在认证复用项目中报告复用。保留请求/导航计数，产物泄漏仍需扫描 HTML、JSON、trace 和 artifact。

GitHub compare 确认分支仅修改一个文件；PR 保持 Draft。TypeScript 检查、Playwright 定向运行、产物泄漏扫描均为 `NOT_RUN`，不得宣称通过。

已向 Admin #409 追加 PR 进展评论 ID：`7521936305`；向 Ops #129 追加第七批评论 ID：`7521940889`。

Backend #1559 本轮仍未修改产品代码，DB auth_version/Redis/Gateway 撤权链修复仍是 P0 未完成项。此处必须保持真实状态，不得以 Admin E2E 的代码进展代替 Backend 验收。


## 十四、第八批：E2E 指标口径与 Backend 撤权依赖边界复核（2026-12-08）

### Admin E2E 代码增量

- PR：https://github.com/jake1012wj/onevue-admin/pull/410
- 分支 HEAD：`a07667d3978b3291e2fba189eb5efc47edaa353b`
- 基准 main：`9023311d29b63bc4846b6f4b04c96008478aa954`
- compare：领先 main 3 个提交，变更范围仍为单文件 `e2e/fixtures/session-aware-test.ts`。
- 指标将 `full_page_reload_count` 拆为 `page_reload_api_count` 和 `main_frame_navigation_count`，分别统计显式 `page.reload()` 调用与主框架导航请求，避免漏计 `page.goto()` 等文档导航。
- 不可由页面 fixture 证明的凭据泄漏状态保持 null。
- PR 当前 open、Draft、未合并；commit status pending 且无具体状态项。TypeScript、Playwright、trace/report/artifact 泄漏扫描均为 `NOT_RUN`。

### Backend 授权版本链路的模块边界

本轮复核 `onevue-system/pom.xml`、`AdminServiceImpl`、`UserRepository`、`AuthVersionStore` 与 Gateway `AuthVersionFilter`：

1. `onevue-system` 依赖 `onevue-common-database` 和 `onevue-framework`，没有直接依赖 `onevue-auth`；`AdminServiceImpl` 已持有 `UserRepository`。
2. 角色分配和用户数据范围变更可以在 R2DBC 数据库事务中递增 DB `auth_version`，但 Gateway 当前仅从 Redis key `onevue:auth:user:auth-version:<userId>` 读取版本。仅递增 DB 不会立即撤销旧 JWT；新签发 Token 与旧 Redis 值不一致还可能导致新 Token 被拒绝。
3. 不应从 system 模块直接依赖 auth 模块的 `AuthVersionStore`，以免形成模块反向依赖。需要共享持久化 Outbox/事件契约，由 auth/gateway 侧可靠消费并同步 Redis，或调整 Gateway 权威校验路径。
4. Redis 清空、重建、超时、事件重复/乱序、多实例并发和消费失败必须有明确策略；不能把 BFF Session revoke 当成 Bearer JWT 撤销。
5. `AuthVersionFilter` 对缺少 `authVersion` 或 `userId` claim 的 Token 目前放行。改为 fail-closed 前必须盘点所有 JWT 签发路径及窄范围 File delegated token 的兼容要求，不能误伤受限授权。

本轮没有修改 Backend 生产代码，没有运行 Backend 测试；#1559 仍为 P0 未完成。已向 Admin #409 追加增量评论（ID `7522020561`），向 Ops #129 追加第八批记录（ID `7522031400`）。


## 十五、第九批：认证复用指标与 JWT 签发路径复核（2026-12-08)

本批 Admin PR #410 最新 HEAD `05dacbe96177aace0037ebc83f1ce16513c5428d`，基于 main `9023311d29b63bc4846b6f4b04c96008478aa954`，领先 4 个提交，仅修改 `e2e/fixtures/session-aware-test.ts`。将 `auth_state_reused` 保持 null，新增 `auth_state_reuse_configured`，只报告 Playwright project 配置，不把配置误判为 BrowserContext 已成功应用；同时识别 storageState 文件路径和内联对象。PR 仍 open/Draft/未合并，TypeScript、Playwright 和 trace/report/artifact 泄漏扫描均为 `NOT_RUN`。

Backend 源码核对确认：`AuthServiceImpl.authenticate` 与 `authenticateExternal` 从 DB 用户记录读取 authVersion（null 默认 1）；常规 `TokenServiceImpl.generateToken(AuthContext, Duration)` 签发 `userId` 和 `authVersion`；`AuthVersionStore` 将 Redis 当前值保存在 `onevue:auth:user:auth-version:<userId>`；`UserRepository.bumpAuthVersion` 有 DB 递增查询，但未找到授权变更入口调用证据。Gateway `AuthVersionFilter` 对缺失 claim 放行，对有 claim 但 Redis key 缺失的 Token 拒绝。TokenServiceImpl 另有 AI Studio 文件用途受限的 delegated token 签发路径，claim 集合不同于常规 JWT；缺失 claim 的处理必须区分 audience/purpose/scope，建立明确 token 类型和最小权限白名单，不能粗暴统一放行或拒绝。

本批仅完成静态源码复核、PR/Issue/报告更新，未修改 Backend 产品代码、未运行 Backend 测试；#1559 仍是 P0 未完成。Admin PR #410 测试仍 `NOT_RUN`。

## 十六、第十批：授权版本事务 Outbox 设计（2026-12-08）

Backend 创建 Draft PR #1560：https://github.com/jake1012wj/onevue-webflux/pull/1560，分支 `docs/auth-version-outbox-design-20261208`，基准 main `3af2824802e463019daa0d32779a6b497f6859a9`，提交 `1741e2953db412d378b53604726a5798ffbedbf4`。新增 `doc/architecture/AUTH_VERSION_TRANSACTIONAL_OUTBOX_DESIGN_20261208.md`，明确 DB `onevue_user.auth_version` 为唯一权威版本、第一阶段保留 user-global；授权关系变更、版本递增和 Outbox 事件必须同事务提交；Redis 作为可重建投影，使用单调 CAS；BFF Session 撤销与 Bearer JWT 撤权分离；常规用户 JWT 与文件 delegated Token 必须显式区分。

本轮复核仓库已有 Outbox 模式：AI Dev Worker Outbox 提供 `FOR UPDATE SKIP LOCKED`、租约、重试和状态联动；Fencing Outbox 提供 Redis 版本 CAS。V287 `onevue_data_bus_event` 由普通事件监听器异步订阅持久化，失败只记录告警，不具备授权写入与事件原子提交保证，因此不能代替事务 Outbox。

重要安全结论：异步 Outbox + Redis 投影只能提供最终一致性，不自动等于即时撤权。严格即时撤权需要 Gateway 校验 DB 权威版本或等价强一致路径；有界延迟则必须明示 SLA、队列积压告警和 fail-closed 策略。PR #1560 仅是设计文档，不修改运行时代码；Backend #1559 仍为 P0 OPEN。构建、单元、集成、API、E2E 均 NOT_RUN。已向 #1559 追加评论 ID `7522221421`，向 Ops #129 追加第十批评论 ID `7522239253`。


## 十七、第十一次：delegated Token 与 Redis 投影精确复核（2026-12-08）

Backend Draft PR #1560 已更新设计文档，最新提交 `ad2b26002e73c75a07e083678c4e5f14a29ab8aa`，仍以 main `3af2824802e463019daa0d32779a6b497f6859a9` 为基准，未修改产品运行时代码。

源码复核新增证据：

- 常规用户 JWT 由 `TokenServiceImpl.generateToken(AuthContext, Duration)` 签发 userId/authVersion/tenantId/roles/permissions。
- AI Studio 文件用途 delegated Token 不带 authVersion，但包含 userId/tenantId、精确 purpose/scope、executionId/assetId/jti，audience 为 `onevue-file`，有效期 60 秒。
- File `DelegatedAssetGrantUseWebFilter` 按 purpose 区分上传、输入资产读取、生成资产探测；上传和探测验证资源绑定并原子消费 jti，输入读取限制 GET 资源路径，未知委托用途拒绝。
- `AuthVersionStore.set` 当前直接覆盖 Redis，`bump` 当前独立 INCR；Gateway Redis miss 直接 401，无 DB 回源重建。需改为 DB 权威版本、Outbox 单调 CAS 投影和可审计恢复。

安全设计要求普通 JWT 与 File delegated Token 分离校验。File 例外必须同时满足签名验证、onevue-file audience、精确 purpose allowlist、scope、资源绑定、短 TTL，并保留 File 本地方法/路径/JTI 校验，不能仅凭 audience 放行。

已向 Backend #1559 追加复核评论 ID `7522321195`。PR #1560 仍 Draft，未修改运行时代码；本地测试 NOT_RUN。


## 十八、第十一次并行验收状态刷新（2026-12-08）

- Backend PR #1560：Open/Draft，最新 HEAD `ad2b26002e73c75a07e083678c4e5f14a29ab8aa`，基于 main `3af2824802e463019daa0d32779a6b497f6859a9`，领先 2 个提交、落后 0；仅增加/更新授权撤权设计文档。未修改运行时代码，未运行测试。
- Admin PR #410：Open/Draft，HEAD `05dacbe96177aace0037ebc83f1ce16513c5428d`，基于 main `9023311d29b63bc4846b6f4b04c96008478aa954`，领先 4 个提交、落后 0；仅修改 `e2e/fixtures/session-aware-test.ts`。TypeScript、Playwright、产物泄漏扫描均 NOT_RUN。
- 已向 Admin #409 追加指标证据边界评论 ID `7522341654`；向 Backend #1559 追加 delegated Token/Redis 投影复核评论 ID `7522321195`；向 Ops #129 追加同步记录评论 ID `7522330574`。
