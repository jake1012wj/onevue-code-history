# 全仓代码注释中文化迁移台账

> 规则编号：ENG-RULES-001 / 注释中文化专项
> 建立日期：2026-12-07
> 总体状态：进行中；全仓完成度 NOT VERIFIED
> 原则：本台账记录盘点、翻译、扫描和验证证据；没有精确 SHA 与实际命令结果不得标记完成。

## 1. 迁移批次与验收口径

每个迁移批次只处理一个仓库中的一个明确模块或目录范围，采用纯注释变更，不混入业务逻辑、格式化或依赖升级。

每批必须记录：
- 仓库、模块/目录、基线分支、精确 40 位基线 SHA 和变更 SHA
- 纳入扫描的文件类型、文件数、注释条数、英文自然语言条数
- 翻译文件清单；无法确认语义的注释及原因
- 排除项及理由（第三方生成文件、许可证原文、协议/运行时字符串等）
- 注释语言扫描工具、版本、完整命令、退出码、日志路径
- 格式/编译/受影响测试命令、退出码、测试数、失败明细
- 审查人/审查结论；是否存在行为差异（必须为无）

## 2. 仓库级迁移矩阵

| 仓库 | 首轮范围 | 当前状态 | 备注 |
|---|---|---|---|
| jake1012wj/onevue-webflux | Java/Kotlin、SQL、YAML、XML、Shell、测试源码与构建脚本 | NOT_RUN | 先按 Maven module 建立清单；排除第三方生成目录 |
| jake1012wj/onevue-admin | TypeScript/JavaScript、Vue、CSS/SCSS、JSONC、测试源码、构建脚本 | NOT_RUN | 保留 API/路由/i18n key 等英文标识 |
| jake1012wj/onevue-ops | Shell、Python、YAML、Dockerfile、CI 工作流、运维脚本 | IN_PROGRESS | PR #118 首批六文件已合并；PR #119 第二批四文件、PR #120 第三批三文件已提交；完整扫描与本地验证仍 NOT_RUN |
| jake1012wj/onevue-code-history | Markdown、脚本、模板 | IN_PROGRESS | 已在 Draft PR #14 提交全量中文注释规则；尚未完成全库扫描 |
| jake1012wj/onevue-ai-dev | 待核实仓库/模块清单 | NOT_VERIFIED | 需确认实际仓库和生产代码边界后纳入 |
| jake1012wj/onevue-ai / AI Studio / AI Chat | 待核实实际仓库归属 | NOT_VERIFIED | 不凭模块名称推断仓库；与 AI Dev 独立边界保持一致 |

## 3. 首批执行顺序

1. **Ops 扫描规则与工具链**：先建立可复用扫描器，验证其能识别 Java/TS/Shell 等注释，同时排除字符串、标识符、URL、协议字段和许可证。
2. **Backend 按 Maven 模块分批**：优先公共基础模块与认证/权限相关模块；认证/权限注释翻译仅改注释，不改安全判断和调用顺序。
3. **Admin 按页面/功能域分批**：先公共 API 层与共享组件，再 AI Studio、AI Dev、系统管理等页面域。
4. **Ops 全仓脚本与流水线**：重点审查部署、验收、扫描脚本，确保命令和退出码语义不变。
5. **Code History 与 AI 相关仓库**：核实仓库清单后逐模块补齐。

顺序是迁移计划，不代表已开始执行上述扫描或代码翻译。

## 4. 扫描规则要求

- 识别行注释、块注释、文档注释、Javadoc、Docstring、SQL 注释、Shell 注释、YAML/XML/JSONC 注释和测试说明。
- 识别英文自然语言句子，而非仅按 ASCII 字符判定；例如 API 名、类名、方法名、配置键、HTTP 方法、SQL 关键字和框架术语不作为英文自然语言缺陷。
- 输出文件路径、行号、原文摘要、分类、处理状态；不得输出秘密值或完整敏感上下文。
- 对无法解析的语法、生成文件、模板和嵌入式语言必须列为扫描盲区，不得静默跳过。
- 初期采用“扫描报告 + 人工审查”，误报/漏报评估通过后才允许作为 CI 阻断门禁。
- 扫描器自身的代码注释也必须使用中文。

## 5. 批次记录模板

### BATCH-<仓库缩写>-<模块>-001

- 仓库：
- 模块/目录：
- 基线分支：
- 基线 SHA：
- 变更 SHA：
- 文件类型/纳入文件数：
- 注释总数：
- 英文自然语言注释数：
- 已翻译数：
- 待人工核实数：
- 排除数及理由：
- 扫描命令/版本：
- 扫描退出码/日志：
- 编译或格式检查命令/退出码：
- 相关测试命令/测试数/退出码：
- 行为差异审查：
- 结论：NOT_RUN / NOT_VERIFIED / PASS / FAIL
- 遗留问题：

## 6. 首批实际迁移记录

### BATCH-OPS-ACCEPTANCE-SCANNER-001

- 仓库：`jake1012wj/onevue-ops`
- 模块/目录：`scripts/acceptance_branch_scan.py`、`tests/test_acceptance_branch_scan.py`
- 基线分支：`main`
- 基线 SHA：`7ed13c32bcd904c0ad2cc214d332bd7551e1a873`
- 变更分支：`docs/comment-localization-first-inventory-20261207`
- 当前变更 SHA：`a749d745709ed4cb4a90b2a3389a71ecf2ff4b9f`
- 扫描器基线/变更 Blob：`53aabdd82c4f000bbfaa49e7e391a4217e27a727` -> `85424f6ba7464bbe21cc439043abc706880e2c66`
- 扫描器测试基线/变更 Blob：`1d13b069ae3145f3f5fa90c6d4eed85aff9b4bbf` -> `bb1b53e1b0c7de9280c9bdeccc5dac4472ab1285`
- Runner 基线/变更 Blob：`d069cab02eac557346bc39e94b8769b6efbd87ed` -> `b1aa6e8ec53bb3f87a7881a6267b7d1f6a3eb641`
- Dispatch 基线/变更 Blob：`c95b44666e22af635544043ab4690c3b48074c05` -> `bb54fea5866eda5ee4bec2a1d08f86a6ce97ab68`
- Suite Planner 基线/变更 Blob：`ae5d0ac566487244a6d30e1a3c7cce351d3aaa7e` -> `dfee3656cc6f9f837df26c49b03cf6e61b9ca824`
- Suite Planner 测试基线/变更 Blob：`5fc567b70b3d254768b45b9470a493d6c7bf9127` -> `c87bb22a7a1b788651967bc1fb0b64cd57dad37d`
- PR：Ops #118（已合并；merge commit `7ad5ded8740aed83c0c98e7989aa9b1f56f6796d`）
- 处理范围：两文件中的自然语言 docstring/行注释；保留 `@author ai` 元数据、Python 标识符、API 字段、命令、状态值、运行时字符串、测试名称和断言。
- 纳入文件数：6；注释总数/英文自然语言注释总数：未做完整语法级统计，NOT_VERIFIED。
- 已翻译：已观察到的模块/函数 docstring 与自然语言行注释；精确数量未统计。
- 待核实：完整文件语法级扫描及 `@author ai` 元数据是否需要调整（当前保留）。
- 扫描命令/版本/退出码/日志：NOT_RUN。
- Python 定向单测、compile、docs-sync、Local Runner：NOT_RUN。
- 行为差异审查：GitHub diff 仅显示注释/docstring 文本变化；未执行本地行为测试，最终需 Runner 验证。
- 结论：NOT_VERIFIED（六文件注释翻译已合并，不代表批次验收 PASS）。

## 7. 第二批实际迁移记录

### BATCH-OPS-CORE-TOOLS-002

- 仓库：`jake1012wj/onevue-ops`
- 模块/目录：`core_impact.py`、`tests/test_core_impact.py`、`scripts/media-probe.sh`、`scripts/local-acceptance.sh`
- 基线分支：`main`
- 基线 SHA：`7ad5ded8740aed83c0c98e7989aa9b1f56f6796d`
- 变更分支：`docs/comment-localization-ops-batch2-20261207`
- 变更 SHA：`86e8122a4b8d3214b9b9a36ab114fd93b0401513`
- PR：Ops #119（Draft，未合并）
- 文件 Blob：`core_impact.py` `49a7da4cbecdd061a3d72b1ddba51429fb1daf6a` -> `a0b42399c875e09df3b11634db587ec95ad0090e`；`tests/test_core_impact.py` `206118e826247fabf6e64f6f8085db54a5c5b5e8` -> `314f956e498e04fc5d7186eb10312cc2e4657c32`；`scripts/media-probe.sh` `90f341c017b15a050099ad1fc71b180da59a3ecf` -> `03a6ef3a83b15dace3214328330fd3c8f4018691`；`scripts/local-acceptance.sh` `2bdce96662554aac95b2855bb3c358ee55bdde82` -> `3547b104a484e8bf68975e353046538bcdd3ddda`。
- 处理范围：模块 docstring、Shell 用途/使用说明、Token 来源和验收权威说明；保留环境变量、命令、路径、运行时字符串及 `@author ai`。
- 注释数量与英文自然语言注释数量：未做语法级统计，NOT_VERIFIED。
- Python 单测、ShellCheck、Shell 语法检查、docs-sync、Local Runner：NOT_RUN。
- 源码 compare 显示本批四个源码文件只涉及注释/docstring 文本；完整行为验证仍未执行。
- 结论：NOT_VERIFIED（变更已提交，不代表批次验收 PASS）。

## 8. 第三批实际迁移记录

### BATCH-OPS-DEPLOY-SECURITY-003

- 仓库：`jake1012wj/onevue-ops`
- 模块/目录：`deploy/scripts/deploy.sh`、`scripts/security-smoke.sh`、`scripts/validate_ai_dev_promotion_apply_schemas.py`
- 基线 SHA：`7ad5ded8740aed83c0c98e7989aa9b1f56f6796d`
- 变更 SHA：`d87e94c73956926cacb889d5d4f698155ab86626`
- PR：Ops #120（Draft，未合并）
- 文件 Blob：`deploy/scripts/deploy.sh` `9e07f0de648b93d5bef5cee32cd7f66ac24ca4d8` -> `4de61e101410c710876361d8f35ec91c0e6420ff`；`scripts/security-smoke.sh` `29d6fbd1e508de331aa2f94107ae3c9694f11d36` -> `4bee4e19919dfad18e09a247d94ee4847e179824`；`scripts/validate_ai_dev_promotion_apply_schemas.py` `640a7057914156c6a9891ac459e79bde98f88b11` -> `7d6194764f03c886730498962adf00740169f4e4`。
- 处理范围：脚本用途/用法、Q-06 安全 smoke 顺序与退出恢复说明、Promotion Apply schema 校验器模块说明；未修改执行逻辑。
- compile、schema 校验、Shell 语法、ShellCheck、Ops 全量测试、docs-sync、Local Runner：NOT_RUN。
- 结论：NOT_VERIFIED。

## 9. 当前已知事实

- 2026-12-07 已将 ENG-RULES-001 第 9 节升级为全仓存量注释中文化强制规则。
- 规则提交：`def438ccf5c610d9bd66c89466a59ba7dbd0a532`。
- 规则所在 PR：onevue-code-history #14，Draft、未合并。
- 本台账为执行治理文件，不代表产品代码已翻译。
- Ops PR #118 已合并六文件首批；PR #119 已提交第二批四文件，但两批均未完成语法级统计和本地测试，结论均为 NOT_VERIFIED。
- Backend、Admin 及 AI 相关产品仓库尚无已验证的存量注释翻译批次；对应状态保持 NOT_RUN / NOT_VERIFIED。


## 10. 2026-12-07 17:00（UTC+8）验收复核增量

- Ops PR #119 exact HEAD：`86e8122a4b8d3214b9b9a36ab114fd93b0401513`；对应 Hosted Run #1442 / ID `47784749397`，结论 `failure`。
- Ops PR #120 exact HEAD：`d87e94c73956926cacb889d5d4f698155ab86626`；对应 Hosted Run #1443 / ID `47785475442`，结论 `failure`。
- Run #1443 的四个 Job 均已结束并显示 failure：Compile Python sources（Job `146514539714`）、Python unit tests（`146514540250`）、Validate JSON schemas（`146514540287`）、Bash deployment script regression（`146514540698`）。
- 已逐个调用四个 Job 的日志下载接口；均返回 HTTP 404 / `BlobNotFound`。Job steps 字段为 null，无法取得真实执行命令、退出码、测试数或失败堆栈。根因保持 `NOT_VERIFIED`，不得归因于注释翻译。
- PR #119、#120 的变更文件清单已重新读取；逐个读取七份源码 patch，观察到的差异仅为自然语言 docstring/注释翻译，未发现执行语句变化。此项属于静态 diff 复核，不替代编译和测试。
- Backend main 既有 Run #9030 / ID `47780600342` 复核时，Alert adapter security smoke（Job `146498837571`）、PostgreSQL integration tests（`146498838061`）、Unit tests（`146498838495`）仍为 `queued`；没有测试结论。
- Ops #119/#120：Python compile、定向/全量单测、Schema 校验、Shell 语法、ShellCheck、docs-sync、Local Runner 均 `NOT_RUN`；完整注释扫描 `NOT_RUN`，全仓覆盖 `NOT_VERIFIED`。
- PR 状态：Ops #119、#120 均 OPEN / Draft / 未合并；Code History #14 OPEN / Draft / 未合并。Ops #118 已合并，merge commit `7ad5ded8740aed83c0c98e7989aa9b1f56f6796d`。
- 本次复核时间：2026-12-07 17:00（UTC+8）。本节仅记录可核实状态，不把 Hosted failure 或 queued 解释为本地验收结果。


## 11. Ops CI 工作流注释迁移批次

### BATCH-OPS-CI-WORKFLOW-004

- 仓库：`jake1012wj/onevue-ops`
- 文件：`.github/workflows/ci.yml`
- 基线分支：`main`；基线提交：`7ad5ded8740aed83c0c98e7989aa9b1f56f6796d`
- 文件基线 Blob：`a6c528097d787af398eabc7ca594a46e41e8e1fc`
- 变更分支：`docs/comment-localization-ci-workflow-20261207`
- 变更提交：`7d9af30c6803c8ca6d46b773c12c8c2250fa3b94`
- 变更 Blob：`e9c586b044d1d2580f6742644cfbefa0c3dd9cf6`
- PR：Ops #121（Draft，未合并）
- 修改内容：仅将工作流顶部三行自然语言注释翻译为中文；保持工作流名称、触发器、权限、并发策略、Job/Step 标识、命令、依赖版本、路径和 YAML 结构不变。
- 对变更提交查询 Hosted workflow runs：返回空列表，当前未观察到对应 PR workflow run。
- YAML 解析、Actions workflow 校验、docs-sync、Local Runner：`NOT_RUN`。
- 结论：`NOT_VERIFIED`；静态范围为注释变更，不代表工作流验收通过。


## 12. 2026-12-07 状态更正与第四批迁移

### 12.1 Ops 前序 PR 最新状态更正

以本次 GitHub PR 元数据及 main 文件 Blob 复核为准，覆盖第 7、8、10、11 节中较早的 PR 状态描述：

| PR | 当前状态 | 合并提交 / 核验 |
|---|---|---|
| Ops #118 | 已合并 | `7ad5ded8740aed83c0c98e7989aa9b1f56f6796d` |
| Ops #119 | 已合并 | merge commit `1978ba0cc34a75070a00fb74a7e8baf36998344a` |
| Ops #120 | 已关闭，未合并 | 不计为 PR 合并；但本次从 Ops main 读取到其三个目标文件 Blob 分别为 `4de61e101410c710876361d8f35ec91c0e6420ff`、`4bee4e19919dfad18e09a247d94ee4847e179824`、`7d6194764f03c886730498962adf00740169f4e4`，与该批记录的新 Blob 一致，故这些注释修改当前已存在于 main，具体进入 main 的提交路径不在本次结论范围内 |
| Ops #121 | 已合并 | merge commit `0e0b64e137c847ead8afec07a93ba99636192ef1` |

上述合并状态不改变各批次的验收状态：注释扫描、编译/测试和 Local Runner 未取得证据的仍保持 `NOT_RUN` / `NOT_VERIFIED`。

### 12.2 第四批：AI Dev 执行器注释中文化

- 仓库：`jake1012wj/onevue-ops`
- 模块/目录：根目录 AI Dev TEST_EXECUTION runner、受限本地 worker、Promotion Apply 验收脚本。
- 基线分支：`main`
- 基线 SHA：`8f653af61e5910eccccc17f0fbf3b395719b2094`
- 变更分支：`docs/comment-localization-ops-ai-dev-20261207`
- HEAD：`06e635d66536664aa3e39a6508b4b241c0e054bc`
- PR：Ops #122（OPEN / Draft；本记录生成时 mergeable=true；未合并）。
- 文件 Blob：
  - `ai_dev_test_runner.py`：`70a11bfe61d5201543519a291805f27b086ed103` -> `70cdec946614f22164b0da928440593075908559`
  - `ai_dev_worker.py`：`6b3702e2b34678e36eb2106b8afb037444389f46` -> `8478895aaee5c5d2f14349c68e771392cd214c91`
  - `scripts/accept_ai_dev_promotion_apply_v2.sh`：`b8f2fde4e5c4b5506c06a3532d258d0fad530c8a` -> `90043947f73116513cc9005d2c02de3f5a72ee95`
- 修改范围：两个 Python 模块的顶部 docstring，以及 Shell 验收脚本顶部三行注释；不修改可执行语句、运行时字符串、协议字段、环境变量、命令、退出码和安全策略。
- main...分支 compare：3 个文件、3 个提交、ahead 3 / behind 0；静态差异只显示 docstring/注释文本变化。
- Python compile、AI Dev worker/runner 定向测试、Ops 全量单测、Shell 语法、Local Runner：`NOT_RUN`。
- 语法级注释扫描、全仓英文自然语言注释统计：`NOT_RUN`；Ops 全仓注释覆盖：`NOT_VERIFIED`。
- 结论：源码注释修改已提交，验收状态 `NOT_VERIFIED`，不得标记 PASS。

### 12.3 Backend CI 复核

- Backend main Run #9030 / ID `47780600342`：Alert adapter security smoke、PostgreSQL integration tests、Unit tests 三个 Job 最近复核仍为 `queued`。
- 无完成状态、退出码、测试数或日志；Backend Maven、PostgreSQL、Controller HTTP 和 Local Runner 继续标记 `NOT_RUN`。


## 13. 2026-12-07 新批次与验收复核

### 13.1 Ops #122：AI Dev 执行器注释中文化

- PR：[Ops #122](https://github.com/jake1012wj/onevue-ops/pull/122)，已于 2026-12-07 合并。
- 分支 HEAD：`06e635d66536664aa3e39a6508b4b241c0e054bc`。
- Merge commit：`a229c32fd8f1c0a03870f9cc4e0e7815b70e5802`。
- 变更 3 个文件，仅中文化 Python docstring 和 Shell 顶部注释，没有修改可执行语句。
- Hosted Run #1448 / ID `47787924021`：结论 `failure`；四个 Job 均 failure。
- 四个 Job 的 steps API 均为空；日志下载均返回 HTTP 404 / `BlobNotFound`，没有取得命令、退出码、测试数和失败堆栈，根因 `NOT_VERIFIED`。
- 本地 Python compile、定向/全量单测、Shell 语法和 Local Runner：`NOT_RUN`。
- PR 已合并不等于 Hosted CI 通过；不得把本批记录为验收 PASS。

### 13.2 Backend #1472：旧分支关闭及前两阶段主线核对

- PR：[Backend #1472](https://github.com/jake1012wj/onevue-webflux/pull/1472)，`CLOSED`、`merged=false`。
- 原分支：`fix/rbac-resource-tree-role-lookup-20261207`；最后记录 HEAD `7b5c70d2ac25272e06eb82ece78346e42878307c`。
- 当前 main：`62bb5a9379fac14d0425a511e9d14d848c480f8a`。
- compare 显示当前 main 与旧分支的 merge-base 为 `e913a357b55c29bea1340b496a648614e3d30122`；当前 main 历史包含该提交。
- 已核对当前 main 包含 `RoleMenuSnapshot`、角色安全快照服务方法及四类资源白名单 DTO。因此第一阶段“按角色 ID 安全读取”和第二阶段“响应 DTO 字段白名单”已进入当前主线，但不是通过 PR #1472 合并。
- 未擅自重开已关闭 PR #1472。

### 13.3 Backend #1473：菜单、按钮和角色数据范围嵌套资源树（已合并）

- PR：[Backend #1473](https://github.com/jake1012wj/onevue-webflux/pull/1473)，已于 2026-12-07 合并。
- 分支：`feat/rbac-nested-menu-resource-tree-20261207`。
- 精确基线：`62bb5a9379fac14d0425a511e9d14d848c480f8a`。
- 合并前 HEAD / merge commit：`8210aa5bce57ccf094c4f423b8e1f1efaa6e91e0`。
- 合并后 main 复核 HEAD：`b391cf87b4a98f196e3c84313d3c709046c7d461`。
- 7 个文件。
- 菜单树仅按真实 `parentId` 构建；type=3 按钮节点作为菜单子节点。
- 菜单节点分别返回 `menuSelected` 和 `permissionSelected`；角色 dataScope、bizScope、fieldPermissions 同次返回；机构节点包含 `selected`。
- 未关联菜单 permission 节点的权限目录项进入 `unmappedPermissions`，保留编码、名称和选择状态，不丢弃、不猜测父级。
- Backend Run #9056 / ID `47792191392`：三个 Job 在最近复核时仍 queued：Alert adapter security smoke（`146536933483`）、Unit tests（`146536934081`）、PostgreSQL integration tests（`146536934087`）。尚无完成结果，queued 不代表 PASS。
- Maven 编译、资源树定向测试、DTO 序列化测试、PostgreSQL、Controller HTTP、Local Runner：`NOT_RUN`。
- 生产数据 type=3 按钮节点覆盖率和未映射权限治理：`NOT_VERIFIED`。

### 13.4 Code History 规则同步

- `changes/backend/1472-720e6882.md`：已重写为记录三阶段实现、PR #1472/#1473 状态、当前 main 与验收边界。
- `changes/backend/rbac-unified-resource-tree-phase0-audit-20261207.md`：新增真实模型、数据所有权、租户隔离、事务风险和字段权限执行边界盘点。
- `knowledge/rules/rbac-authorization.md`：第 11 节记录旧 PR 关闭状态、mainline 祖先关系和新分支边界。
- 本台账已校正 Ops #122 合并状态、Backend #1473 合并状态和 CI queued 证据。

### 13.5 仍未关闭的验收项

- Backend Run #9056 三个 Job 的最终结果、Maven 编译、定向测试、序列化测试和 Local Runner。
- PostgreSQL 多租户隔离、平台管理员与受保护角色访问的运行时验证。
- 生产数据中 type=3 菜单按钮节点的覆盖率、孤立权限码治理和父级完整性。
- #1464 完整统一资源树：不带 roleId 的管理员资源目录 API、稳定 revision/resourceKey/resourceType、数据策略 schema/字段注册表、当前用户统一授权快照。
- RBAC 统一写入的全量预校验、响应式事务回滚、revision 并发冲突和提交后权限缓存/Session 撤销策略。
- Admin MenuPage/RolePage 尚未切换到单次 GET/PUT；#386 保留旧流程。
- Ops Hosted Job 日志 BlobNotFound 的根因；不得在无证据时将 failure 归因于注释变更。
- Ops、Backend、Admin 全仓注释中文化扫描与覆盖率：未完成项保持 `NOT_VERIFIED`。


## 13.6 Backend/Admin #1464/#386 Phase 0 真实模型审计补充

- 新增静态审计文档：`changes/backend/rbac-unified-resource-tree-phase0-audit-20261207.md`。
- Backend 基线：`62bb5a9379fac14d0425a511e9d14d848c480f8a`；Admin 盘点基线：`688e0597b94cd1d70e63d23cae6286f3f3ea41e0`。
- 已记录精确源码 Blob：MenuController `85b9a4b406a100ea53773acdfef18598ad52bdb1`、MenuVO `7fe1aa103e7b05dccfb9428f14f6967d6f7e80d2`、OnevueRole `b1e405656c4edeb933e325ca6dfdf8d6a0b6063d`、RoleRepositoty `008fd9e0f8fb9318b14a5c40d9aa3e8b0a7fad82`、PermissionRepositoty `b017a38c7ae8bc65dc53856c69e4dac789f223b3`、DataPolicyController `eaec4812932df0db89f61aa9e2ce37b031cb7ea0`、AdminServiceImpl `4c3a1a8fbaa02245b766c787ae784b82381cc815`、UserListItem `238a5bc34c7cee1c8cc28b6eed68c87ab91188d3`、OnevueMenuRepository `3f9b9eaa33497dec226583806b2ccf2dc3ca9efe`、OnevueMenuServiceImpl `f38fe00b9e7f7770442488451a7110d8e6d6f2a4`、RoleServiceImpl `a82bdfed914e31eb985a442383f9cab7ce8a5446`、R2dbcMultiDataSourceConfig `785e80ff839d775dc88546524eb87b928c488253`。
- 已确认菜单 type=3 与 `onevue_permission` 由 MenuController 双写/孤儿清理；第一阶段必须保留兼容。
- 已确认 dataScope/bizScope/fieldPermissions 在角色行，officeCodes 在 role_dept；不存在 menuId -> dataScope 绑定。
- 已确认租户级 `ownerless_visibility` 与用户级 `onevue_user_data_scope` 不是角色菜单 grant。
- 已确认角色授权旧写入对非法菜单 ID、权限码和机构编码存在静默过滤后替换旧值的风险；R2dbcTransactionManager 已配置，但旧授权替换方法无可见事务边界证据。
- 字段权限当前可见执行点是 AdminServiceImpl.queryUsers 对 UserListItem 的遮罩；不能推断所有业务域均已执行字段权限。
- Maven、PostgreSQL、Controller HTTP、Playwright、Local Runner：`NOT_RUN`；生产菜单/按钮映射覆盖率：`NOT_VERIFIED`。


## 13.7 Backend #1474 测试夹具复核

- 合并后静态复核发现 #1473 新增的序列化测试夹具曾有一条 JSON 断言位于变量声明之前，且按钮节点缺少 permission 字段。
- 在新分支准备修复后，重新读取当前 main `b391cf87b4a98f196e3c84313d3c709046c7d461`，确认该测试夹具已由主线修正：按钮节点设置 permission，JSON 断言位于序列化之后。
- 临时 PR #1474 因与 main 仅有无意义空行差异，于 2026-12-07 关闭，未合并；不得将其计作独立修复或测试 PASS。
- #1473 的 Hosted Run #9056 仍 queued；Maven/定向测试/Local Runner 仍 `NOT_RUN`。
