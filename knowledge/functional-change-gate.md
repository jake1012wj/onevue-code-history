# OneVue 功能菜单与功能修改门禁

> 本文是所有仓库（onevue-admin、onevue-webflux、onevue-ops 及后续正式客户端）的强制开发流程。功能契约以 `knowledge/function-catalog.md` 为总索引，以 `knowledge/menu-inventory.md` 和 `knowledge/system-menu-seed-inventory.md` 为菜单来源索引，以 `features/<module>/<feature-key>.md` 为单项功能规格。

## 1. 核心原则

- 所有可见功能菜单必须有唯一且稳定的 `feature_key`，并链接到一份功能规格；菜单目录节点、按钮权限、兼容路由、隐藏/退役节点分别标识，不混为可见业务菜单。
- 功能规格是开发、修复、重构、验收和回归的共同依据。代码与规格冲突时，先记录差异和影响，再明确修订规格或代码，不得静默偏离。
- 不能只根据前端路由推断运行时菜单完整；必须核对后端菜单迁移/种子、权限、角色授权和运行时数据库。不可访问的运行时数据明确标记 `NOT_VERIFIED`。
- AI Studio 与 AI Dev 是并列且隔离的产品模块；媒体生成/资产/ComfyUI 不得混入 AI Dev，开发项目/Agent/测试验收不得混入 AI Studio。

## 2. 每项功能规格必填字段

| 类别 | 必填信息 |
|---|---|
| 身份 | feature_key、菜单名称、父菜单、模块、状态、责任仓库 |
| 导航 | menu ID/编码、路由、组件、i18n key、可见/隐藏/兼容状态 |
| 目标 | 用户角色、业务目标、典型流程、边界与非目标 |
| 页面 | 页面区块、表格分页/滚动、表单校验、筛选排序、加载/空/错误态、交互与权限态 |
| API | HTTP 方法/路径、DTO、响应、错误码、幂等、版本兼容、调用权限 |
| 数据 | 表/字段/关系/索引、租户归属、Flyway 迁移、回滚和历史数据兼容 |
| 安全 | 菜单权限、按钮权限、API 权限、角色授权、租户/数据范围、审计和密钥边界 |
| 依赖 | Provider、模型、MCP、插件、向量库、文件/媒体服务及不可用时行为 |
| 状态 | PLANNED / IMPLEMENTED / PARTIAL / DEPRECATED / REMOVED；验收状态独立记录 |
| 验收 | feature_key + suite_key、前置环境、精确 SHA、命令、原始证据、PASS/FAIL/NOT_RUN |
| 历史 | 日期、仓库、分支、PR、base SHA、head SHA、变更文件、原因、影响、复验结论 |

## 3. 新功能开发流程

1. 在菜单总目录分配 feature_key，检查是否已有同义能力，禁止重复菜单/重复实现。
2. 创建或补齐详细规格：目标、边界、导航、页面、API、数据、权限、依赖和验收矩阵。
3. 明确跨仓库契约与菜单归属；数据库菜单、前端路由、权限码、国际化和 API 一次性纳入变更范围。
4. 实施开发，并在每次代码提交后更新 `changes/<repo>/` 与当日 `history/`。
5. 验收前先检查既有验收问题和最新结果；相同功能/相同 suite 的重复结果汇总到知识库，不重复建设测试。
6. 更新功能规格的实现状态、精确 source SHA、证据路径和剩余差异。未运行写 NOT_RUN，证据不完整写 NOT_VERIFIED。
7. 新增功能只有在菜单/路由/API/权限/数据/关键业务链路核对完成后，才可标记 IMPLEMENTED；验收 PASS 另行判定。

## 4. 修改、重构和删除流程

- 修改前必须读取对应 feature contract、历史变更和重复问题条目。
- 变更需列明兼容性：旧路由、旧菜单 ID、权限码、已有数据、API 客户端、国际化和用户书签。
- 合并/隐藏菜单时记录源菜单、目标菜单、数据/授权保留策略、旧入口迁移和回滚办法。
- 删除页面/API/数据前先做全仓引用与运行时数据核对；菜单隐藏不代表可删除底层 API、数据或审计记录。
- 跨前后端变更要建立配对 PR/精确 SHA 关系，不能只合并一侧。

## 5. 验收和证据规则

- 状态仅使用 PASS、FAIL、NOT_RUN、NOT_VERIFIED、STALE_FOR_CURRENT_HEAD；代码实现状态与验收状态不可混用。
- PASS 必须绑定实际执行的精确 SHA、分支、Runner、命令、退出码和原始日志/报告；旧 SHA 的 PASS 仅为历史证据。
- 本地 Runner 是项目验收依据；远程 CI 可作辅助诊断，不能替代本地验收。
- 一个功能多次验收按 `feature_key + suite_key` 汇总，保留关键失败根因和最终有效 PASS，不按会话重复复制。
- 验收修复与独立功能开发并行推进；失败分支先更新到最新主线再修复，不能长期基于过期基线。

## 6. 2026-12-02 基线状态

- React 路由注册：83 个 route keys，其中 78 canonical + 5 legacy aliases；这是路由统计，不等同于运行时可见菜单数。
- 功能契约：79 份，覆盖 74 个 canonical 页面能力；AI Assistant 1 + AI Studio 8 + AI Dev 8 的 AI 页面已有逐页规格。
- 系统/内容/文件/BPM/移动端种子菜单已在 `knowledge/system-menu-seed-inventory.md` 盘点。
- 运行时 `onevue_menu`、`onevue_role_menu`、租户覆盖/隐藏/停用状态仍需只读数据库核对；在此之前总菜单清单状态保持 IN_PROGRESS。
- AI Studio 导航合并：Frontend #310 + Backend #1117 配对 Draft；当前最新 HEAD 分别为 `0b42d89f39239577e524e78acff5d783384c65ef`、`15729aa19101e4eb9a99e3e9d3833f4775e24b42`。本地验收 NOT_RUN，不得标记完成或单边合并。
- AI Dev 八页面分页/滚动：Frontend #311 Draft，HEAD `bffeccbce5b5b51d9781370ff51560bc59557fc7`；TypeScript/build 的远端观察为 PASS，AI Dev/AI Studio E2E 仍排队/未完成，本地验收 NOT_RUN。


## 7. Agent 执行规则

所有开发 Agent、验收 Agent、审查 Agent 和文档 Agent 必须遵守 `agents/README.md`，并按任务读取 `operating-rules.md`、`workflow.md`、`roles.md`、`security.md`、`verification.md` 和 `handoff.md`。产品功能规格、Agent 行为规则、代码实现知识和变更历史分别存放于 `features/`、`agents/`、`code/`、`changes/` 与 `history/`，禁止混写。

规则冲突时，安全约束取更严格者；仓库已有的专有约束不得因统一规则而丢失。Agent 规则变更必须更新版本、影响范围和历史记录。


## 8. Latest active implementation queue (2026-12-02 refresh)

- AI Studio navigation pair: Frontend #310 HEAD `ba8bd8826457d8403b330bdffbb64539c2394977`; Backend #1117 HEAD `15729aa19101e4eb9a99e3e9d3833f4775e24b42`. Both Draft/mergeable; paired local acceptance NOT_RUN.
- AI Dev pagination/scroll: Frontend #311 HEAD `f7a5c055c9aa64fed2c2e0693792306f9d36e77a`; Draft/mergeable; local typecheck/build/ESLint/Playwright NOT_RUN.
- AI Dev reviewer selector persistence: Backend #1116 HEAD `842785c61e6f012ae4108efdf9710b004bc8b603`; Draft/mergeable, base `bcde1ca57c94334cb9d7278a689bb96657036809`; Backend main is now `d41e9b9f6969b7b848151b3d5d6d7b8c396df554`, so the branch is behind 5 commits and has diverged. Update/reconcile its base before exact-head acceptance.
- Backend #1114 verifier repair is merged at `d41e9b9f6969b7b848151b3d5d6d7b8c396df554`; local focused JUnit/full Maven evidence remains outstanding from the PR record.


## 9. Code-history PR baseline gate

- PR #1 documentation branch is `docs/full-menu-functional-catalog-20261202`, observed head `7ca94943e7c456f19dc38b79098912eb08c323d7`.
- The latest compare against code-history main reports 36 commits ahead / 9 behind, diverged from merge base `bc0ebe5b37970a69b310e10a7b77937a6856282c`; main is now `004cb1c559c2d5a1dbff12f87d423c1be5a1940c`.
- Do not merge this PR on the stale base. Reconcile latest main first, resolve README/catalog/history conflicts, then re-run directory and link checks. Local Markdown acceptance remains NOT_RUN.
