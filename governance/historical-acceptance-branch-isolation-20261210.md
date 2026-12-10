# 历史验收分支隔离与框架开发基线治理（2026-12-10）

## 1. 目的与强制原则

框架整体调整期间，历史验收分支不得继续充当当前开发基线。当前功能开发必须以目标仓库最新主干、当前有效功能文档、架构决策记录和接口契约为依据。历史验收分支只作为缺陷证据、回归用例来源和历史修复参考。

本规则适用于 onevue-webflux、onevue-admin、onevue-ops，以及后续拆分的模块仓库。

## 2. 分支分类与处置

| 分类 | 识别条件 | 允许用途 | 禁止事项 | 状态 |
|---|---|---|---|---|
| 当前主干 | 仓库默认开发主干 | 唯一集成基线、创建新功能分支 | 不得用旧验收分支替代 | ACTIVE |
| 当前功能分支 | 从最新主干创建，绑定功能文档/任务 | 当前功能开发、代码评审 | 不得混入无关历史验收提交 | ACTIVE |
| 历史验收分支 | 名称含 acceptance、acceptance-、验收轮次、旧 PR/旧 SHA 验收标识，或已完成历史验收任务 | 追溯问题、提取测试场景/修复证据 | 不得作为新功能分支起点；不得直接合并回当前主干 | QUARANTINED_REFERENCE_ONLY |
| 过期开发分支 | 相对当前主干 behind 且没有独有有效提交，或其基线已被整体架构替代 | 只读核查是否遗漏有效修复 | 不得继续开发、不得作为验收基线 | STALE_REVIEW |
| 待提取修复分支 | 有独有修复且可能仍适用于当前架构 | 方法级审查，按当前架构重写/移植 | 不得整支合并 | EXTRACT_ONLY |
| 已完成/无价值分支 | 已并入主干、无独有提交、已被替代或无可复用内容 | 保留审计记录 | 不再用于日常开发 | ARCHIVE_CANDIDATE |

## 3. 当前仓库初步隔离清单

本清单是 2026-12-10 的远程 GitHub 分支搜索快照，不代表本地工作区状态。GitHub 远程 refs 无法显示开发者本机未提交、暂存或未推送的改动。

### onevue-webflux

远程搜索到大量历史验收/验收文档分支（首批返回 100 条，结果带分页游标，故不能将本次首批结果视为完整分支总数）。代表性分支：

- `acceptance/ai-studio-upscale-v211-video-probe-stack-20261127`
- `acceptance/769-classpath-limit`
- `acceptance/772-frame-handoff`
- `acceptance/773-frame-loader`
- `acceptance/774-ambiguous-stage-output`
- `acceptance/779-frame-handoff-order`
- `docs/acceptance-59x`、`docs/acceptance-238b`、`docs/acceptance-238c`、`docs/acceptance-238d`
- `docs/acceptance-batch3` 至 `docs/acceptance-batch8`
- 多个 `docs/acceptance-refresh-*`、`docs/acceptance-round*`、`docs/acceptance-ops*` 分支

处置：统一列入 QUARANTINED_REFERENCE_ONLY；分页清点完成前，不声称已完成全量归档。只允许提取仍适用当前架构的缺陷和测试证据。

### onevue-admin

本次搜索返回 22 条相关分支，代表性分支：

- `ci/frontend-acceptance-e2e-node22-latest-main-20261203`
- `docs/acceptance-ci-failures-and-lm-studio-main-20261203`
- `docs/ai-acceptance-refresh-20261203`
- `docs/ai-studio-image-acceptance-20261122`
- `docs/ai-studio-image-acceptance-correction-20261122`
- `docs/ai-studio-video-playback-acceptance-refresh-20261125`
- `docs/ai-studio-wan-e2e-postmerge-acceptance-20261202`
- `fix/ai-dev-proposal-race-acceptance-20261201`
- `fix/ai-studio-version-race-acceptance-20261201`
- `test/ai-dev-real-scroll-acceptance-20261206`
- `test/ci-video-range-acceptance`

处置：先与当前 Admin main 比较 ahead/behind 和变更文件；已并入或无独有提交的标为 ARCHIVE_CANDIDATE；有独有修复的标为 EXTRACT_ONLY；所有分支均不得成为新框架功能开发起点。

### onevue-ops

本次搜索返回 43 条相关分支，代表性分支：

- `acceptance/ai-dev-promotion-apply-20261206`
- `ci/test-execution-runner-visible-acceptance`
- `docs/acceptance-cross-session-rules-20261201`
- `docs/acceptance-evidence-refresh-*`
- `docs/model-assisted-local-acceptance-20261208`
- `feat/local-acceptance-runner-20261130`
- `feat/dsh-local-acceptance-dispatch-20261130`
- 多个 `fix/acceptance-*`、`test/acceptance-*` 分支

已知过期分支 `feat/local-acceptance-runner-20261130` 相对当前 Ops main 曾核对为 behind 1373、ahead 0。处置为 STALE_REVIEW / ARCHIVE_CANDIDATE；以当前 Ops main 的验收规范和 Runner 实现为唯一依据，不再从该旧分支继续修复。

## 4. 历史分支提取流程

对每个历史分支按以下步骤处理：

1. 记录仓库、分支名、HEAD SHA、创建/最近提交时间、base、ahead/behind、是否有 PR、是否已合并。
2. 与当前主干做 compare；不得仅凭分支名称判断有效性。
3. 逐文件、逐方法识别独有差异，区分产品代码、测试、验收脚本、文档和临时产物。
4. 对每个独有修复判断是否仍符合当前架构、接口契约、权限模型、数据模型和安全边界。
5. 仍有效的内容转换成当前功能文档/缺陷任务/测试用例；产品修复从最新主干重新实现，不 cherry-pick 整支历史提交。
6. 记录来源 SHA、原始问题、迁移后的当前实现 SHA、验证命令和结果。
7. 无独有价值或已被替代的分支标为 ARCHIVE_CANDIDATE；在确认前不删除远程 refs。

## 5. 新框架开发入口门禁

每个新功能分支创建前必须具备：

- 当前主干名称和精确 HEAD SHA；
- 对应模块功能文档路径及版本/更新时间；
- 架构决策或接口契约（如适用）；
- 功能范围、非目标、安全边界和依赖模块；
- 验收场景及本地 Runner 命令；
- 新增/修改后端接口的真实调用位置说明：前端 API 文件/导出函数、页面/组件处理函数、后端内部调用方；未确认时标记待核实，不得猜测。

分支命名建议：`feat/<module>-<feature>-<date>`、`fix/<module>-<issue>-<date>`。禁止从 `acceptance/*`、`docs/acceptance-*`、旧轮次测试分支创建新功能分支。

## 6. 验收分支的正确价值

历史验收分支不是全部废弃。可保留的价值仅包括：

- 曾经真实出现的缺陷和复现条件；
- 稳定、可重复的回归测试；
- Runner 环境、超时、依赖、数据准备等已证实经验；
- 有明确 SHA 和执行记录的验收证据；
- 当前架构仍适用的安全与兼容性约束。

旧分支的 PASS、CI 绿灯或历史测试结果不得直接证明当前主干/新框架通过验收。迁移后的测试必须在当前主干或其功能分支重新执行。

## 7. 执行边界与当前状态

- 本文建立治理规则并记录初步远程分支清单；不代表已完成全部分支的逐一 compare。
- 本次未删除或强制改写任何远程分支，避免误删仍有价值的历史证据。
- 本会话未连接项目本地工作区和本地 Runner，无法检查本机未提交文件，也未执行编译、单元测试、集成测试或 E2E。
- 未执行的检查必须标记 NOT_RUN；证据不足标记 NOT_VERIFIED。
- 未创建 PR、未合并、未部署。

## 8. 下一批治理顺序

1. 完成 onevue-ops 验收分支全量 compare，先识别当前 Runner/验收规范真正有效的实现。
2. 完成 onevue-admin 历史验收分支全量 compare，提取仍适用的权限、AI Studio、E2E 回归场景。
3. 对 onevue-webflux 分页清点全部验收分支，按模块/缺陷聚类，避免逐分支重复测试。
4. 把提取结果回填各模块功能文档和当前验收规范，再将无独有价值的分支列为归档候选。
5. 权限模块当前功能开发继续以最新主干和权限功能文档为准，不因历史验收分支清理而停滞。


## 9. 第一轮 compare 实证结果（2026-12-10）

以下是逐分支与对应仓库当前 `main` 的 compare 结果，不是按分支命名推断：

| 仓库 | 分支 | ahead | behind | 变更摘要 | 处置 |
|---|---|---:|---:|---|---|
| onevue-ops | `feat/local-acceptance-runner-20261130` | 0 | 1373 | 无独有提交 | STALE_REVIEW / ARCHIVE_CANDIDATE |
| onevue-ops | `fix/acceptance-runner-minimal-env-20261206` | 0 | 316 | 无独有提交 | STALE_REVIEW / ARCHIVE_CANDIDATE |
| onevue-ops | `feat/dsh-local-acceptance-dispatch-20261130` | 27 | 1396 | 12 个主要文件有差异，含 dispatch、runner、branch scan 和测试 | EXTRACT_ONLY |
| onevue-admin | `docs/ai-acceptance-refresh-20261203` | 1 | 869 | 仅有独有验收文档 | EXTRACT_ONLY（只提取有效证据） |
| onevue-admin | `fix/ai-dev-proposal-race-acceptance-20261201` | 3 | 1111 | E2E、API、页面实现均有独有差异 | EXTRACT_ONLY（按当前基线重做） |
| onevue-admin | `fix/ai-studio-version-race-acceptance-20261201` | 4 | 1111 | E2E、版本页、工作流页及快照工具有独有差异 | EXTRACT_ONLY（按当前基线重做） |
| onevue-admin | `feat/menu-data-policy-editor-20261210` | 6 | 0 | 当前新功能分支，API、MenuPage、i18n | ACTIVE |
| onevue-webflux | `docs/acceptance-round7` | 0 | 6898 | 无独有提交 | STALE_REVIEW / ARCHIVE_CANDIDATE |
| onevue-webflux | `acceptance/769-classpath-limit` | 0 | 6054 | 无独有提交 | STALE_REVIEW / ARCHIVE_CANDIDATE |
| onevue-webflux | `acceptance/ai-studio-upscale-v211-video-probe-stack-20261127` | 57 | 5427 | 主要差异为旧验收文档和 worktree 脚本 | EXTRACT_ONLY（文档/脚本逐项审查） |

### 结论

1. 旧验收分支确实造成了基线混乱：部分分支与当前主干相差数千提交，且没有独有提交，继续从其上工作只会放大偏差。
2. 有独有提交也不代表可以整支合并。Ops DSH dispatch 的 27 个提交、Admin 两个 race 修复分支必须按文件和测试场景拆解，确认当前架构仍适用后重写。
3. Admin 菜单数据策略编辑器是当前功能分支示例：从当前 main 创建，ahead 6 / behind 0；后续新功能均采用此模式。
4. 本轮仅完成代表性分支 compare；Backend acceptance 查询首批返回 100 条并带分页游标，尚未全量清点。其他仓库也需继续分页核查。
5. 分支仍保留在远程，未执行删除、重命名或强制移动 refs；归档候选是治理结论，不等于已经完成 GitHub archive 操作。


## 10. Backend 验收分支分页盘点

对 `onevue-webflux` 执行 `acceptance` 分支搜索并连续读取分页结果，三页分别返回 100、100、73 条，共 **273 条匹配分支**（这是名称/查询匹配数，不等于 273 条都需要删除或归档，也不代表仓库全部分支总数）。

第二、三页进一步出现大量 `docs/acceptance-round8` 至 `docs/acceptance-round92`、PR验收记录、AI Dev receipt acceptance、AI Studio acceptance refresh 等历史分支。它们统一先进入 QUARANTINED_REFERENCE_ONLY 视图，之后按 compare 结果细分；禁止把这批分支当作新框架开发候选。

全量逐分支 compare 尚未完成。后续按主干差异分组处理：
- ahead=0：无独有提交，核实是否可列为 ARCHIVE_CANDIDATE；
- ahead>0 且 behind 很大：逐文件提取，不整支合并；
- ahead>0 且接近当前主干：核实是否仍是活跃功能分支；
- 只包含历史验收文档/脚本：提取有效经验后归档候选；
- 产品代码和测试混合：分别审查产品差异和测试场景，按当前功能文档重建。


## 11. 第二轮跨仓库 compare 结果（2026-12-10）

本轮补充复核 Admin 与 Ops 的代表性验收分支。所有数字均为远程 GitHub compare，基准为对应仓库当前 main；不代表本机工作区状态。

### onevue-admin

| 分支 | ahead | behind | 独有文件 | 处置 |
|---|---:|---:|---:|---|
| `docs/ai-acceptance-refresh-20261203` | 1 | 869 | 1（仅验收文档） | EXTRACT_ONLY；仅提取仍有效的验收知识 |
| `fix/ai-dev-proposal-race-acceptance-20261201` | 3 | 1111 | 3（E2E、API、页面） | EXTRACT_ONLY；按当前框架文档重写，不 cherry-pick |
| `fix/ai-studio-version-race-acceptance-20261201` | 4 | 1111 | 4（E2E、版本页、工作流页、快照工具） | EXTRACT_ONLY；按当前框架文档重写 |
| `test/ai-dev-real-scroll-acceptance-20261206` | 0 | 313 | 0 | ARCHIVE_CANDIDATE；无独有提交 |

### onevue-ops

| 分支 | ahead | behind | 独有文件 | 处置 |
|---|---:|---:|---:|---|
| `feat/dsh-local-acceptance-dispatch-20261130` | 27 | 1396 | 13 | EXTRACT_ONLY；只拆取仍有效的 Runner/Dispatcher/Scanner 能力 |
| `fix/acceptance-dispatch-profile-validation-20261206` | 0 | 314 | 0 | ARCHIVE_CANDIDATE |
| `fix/local-acceptance-runner-isolation-20261206` | 0 | 318 | 0 | ARCHIVE_CANDIDATE |
| `docs/acceptance-i18n-rbac-20261208` | 0 | 65 | 0 | ARCHIVE_CANDIDATE |

### 本轮治理结论与约束

1. Admin 的历史 race 分支仍含独有产品代码和 E2E，但落后当前 main 超过 1100 个提交；不能把旧分支当作当前实现，必须从当前功能契约抽取竞态场景，再在新基线上复建。
2. Ops 两个较新的 Runner 修复分支均无独有提交，说明相关内容已被主干吸收或替代；后续以当前 Ops main 的 Runner、Dispatcher、Scanner 和验收证据规则为准。
3. DSH Dispatcher 历史分支虽然有 27 个独有提交、13 个差异文件，但落后 1396 个提交；仅作为源码考古材料，不允许整体合并。
4. Admin/ Ops 的验收分支搜索结果分别为 22 / 43 条匹配；本节只完成代表性 compare，尚未完成逐条 compare。不得将匹配数写成“已归档数量”。
5. 对已确认 ahead=0 的分支，仅标记 ARCHIVE_CANDIDATE；未执行远程删除或 archive 操作。清理 refs 需要逐条确认无 PR、无未保存证据，并保留可追溯 tag 或审计记录。
6. 当前开发继续从最新 main 创建短生命周期功能分支，并在开工前读取 `knowledge/function-catalog.md`、对应 `features/<module>/<feature-key>.md`、架构规则和接口契约。历史分支只作为证据来源。
