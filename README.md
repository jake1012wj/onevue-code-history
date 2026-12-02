# OneVue code history knowledge base

记录 OneVue 后端、前端、Ops 的**代码修改历史**，重点沉淀重复出现的问题、根因、修复方式和验证证据。

## 目录

## 分类知识体系

- `agents/`：所有开发/验收/审查 Agent 的统一规则，包含 operating rules、workflow、roles、security、verification、handoff。
- `features/`：产品功能规格，定义系统应该实现什么。
- `code/`：架构、后端、前端、数据库、集成和实现模式，解释代码为什么这样设计。
- `changes/<repo>/`：每个 PR/代码变更的精确 SHA 记录。
- `history/YYYY-MM/`：按日期记录项目演进。
- `knowledge/`：跨模块功能目录、重复问题和统一门禁。
- `onevue-ops/docs/acceptance/`：本地验收原始证据的唯一权威存放处；code-history 只引用并归档结论。

Agent 开始任何开发任务前必须读取 `agents/README.md` 及对应规则；功能修改必须同时查阅 `features/`、`code/`、`changes/` 和 `history/` 中的相关依据。

- `knowledge/function-catalog.md`：**全系统功能目录与功能契约权威文档**；所有菜单必须登记稳定 feature_key，并链接详细功能契约。
- `knowledge/functional-change-gate.md`：**所有新功能/功能修改的强制门禁**；开发前先查规格，开发中同步更新，验收后绑定精确 SHA 和证据。
- `knowledge/menu-inventory.md`：正式 React 路由和 AI Studio/AI Dev 数据库导航盘点；当前已核实 83 个 route keys（78 canonical + 5 legacy aliases），运行时数据库菜单/角色授权仍待核对。
- `knowledge/system-menu-seed-inventory.md`：系统管理、内容消息、文件、BPM、移动端菜单种子路径/组件/分组/隐藏项盘点；仍需运行时 DB 交叉核验。
- `knowledge/ai-dev-ui-acceptance.md`：AI Dev 八个页面统一的表格分页和内容滚动规范，新增页面/表格必须遵守。
- `knowledge/active-pr-status-2026-12-02.md`：活动 PR 的精确 HEAD、集成状态、验收状态和阻塞项快照；每次行动前必须刷新。
- `features/<module>/<feature-key>.md`：逐项功能契约；新增/修改功能前必须先查阅并同步更新。当前已建立 79 项功能契约，覆盖 74 个 canonical 页面能力；AI 助手、AI Studio/AI Dev 的 17 个页面菜单已逐项映射。

- `history/YYYY-MM/YYYY-MM-DD.md`：按日期追加的修改流水
- `changes/<repo>/<pr>-<sha8>.md`：单个变更的详细记录（diff 摘要、文件、验证）
- `knowledge/repeated-issues.md`：重复问题知识库（最重要）
- `knowledge/ai-dev-acceptance-lifecycle.md`：AI Dev 验收需求目录、TEST_DESIGN 人工审核、ACCEPTANCE_ANALYSIS 的统一功能历史与复验边界
- `knowledge/ai-studio-creative-version-workspace.md`：创作版本管理页面、历史验收与当前竞态复验边界
- `templates/change-record.md`：新变更模板
- `templates/feature-contract.md`、`templates/code-note.md`、`templates/agent-rule.md`：功能、代码知识和 Agent 规则模板
- `changes/code-history/`：code-history 自身文档变更记录
- `scripts/append-change.sh`：快速创建当日记录

## 强制规则

1. 每次代码修改（backend/frontend/ops）都要新增一条记录。
2. 同一问题第二次出现时，必须更新 `knowledge/repeated-issues.md`，写清根因与固定修复方式。
3. 记录必须包含：仓库、分支、精确 HEAD、PR、修改文件、问题、修复、验证命令/结果、证据链接。
4. 只记录事实，不写“应该/可能”；未验证标 `NOT VERIFIED`。
5. 重复验收按 feature_key + suite_key 汇总到 knowledge/repeated-issues.md 和功能历史页；不按 PR/会话重复建知识条目。
6. 历史 PASS 可复用为历史证据，但不同 SHA 不得标记为当前 HEAD PASS；按 REUSE/TARGETED/FULL 选择复验范围。
