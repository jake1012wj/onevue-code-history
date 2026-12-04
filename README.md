# OneVue code history knowledge base

记录 OneVue 后端、前端、Ops 的**代码修改历史**，重点沉淀重复出现的问题、根因、修复方式和验证证据。

## 目录

- `knowledge/function-catalog.md`：**全系统功能目录与功能契约权威文档**；所有菜单必须登记稳定 feature_key，并链接详细功能契约。当前先建立基线，逐项核对前后端路由、运行时菜单、权限/API/数据；未核实不得宣称完整。
- `knowledge/menu-inventory.md`：正式 React 路由和 AI Studio/AI Dev 数据库导航盘点；当前已核实 83 个 route keys（78 canonical + 5 legacy aliases），运行时数据库菜单/角色授权仍待核对。
- `knowledge/system-menu-seed-inventory.md`：系统管理、内容消息、文件、BPM、移动端菜单种子路径/组件/分组/隐藏项盘点；仍需运行时 DB 交叉核验。
- `knowledge/ai-dev-ui-acceptance.md`：AI Dev 八个页面统一的表格分页和内容滚动规范，新增页面/表格必须遵守。
- `knowledge/unified-acceptance-rules.md`：**全仓统一验收规则与公共 suite 目录**；定义 feature_key/suite_key、REUSE/TARGETED/FULL、公共验收去重、证据格式、Agent 执行规则。所有仓库/分支/会话必须先读取。
- `features/<module>/<feature-key>.md`：逐项功能契约；新增/修改功能前必须先查阅并同步更新。当前已建立 80 项功能契约，覆盖 74 个 canonical 页面能力；AI 助手、AI Studio/AI Dev 的 17 个页面菜单已逐项映射。

- `history/YYYY-MM/YYYY-MM-DD.md`：按日期追加的修改流水
- `changes/<repo>/<pr>-<sha8>.md`：单个变更的详细记录（diff 摘要、文件、验证）
- `knowledge/repeated-issues.md`：重复问题知识库（最重要）
- `knowledge/ai-dev-acceptance-lifecycle.md`：AI Dev 验收需求目录、TEST_DESIGN 人工审核、ACCEPTANCE_ANALYSIS 的统一功能历史与复验边界
- `knowledge/ai-studio-creative-version-workspace.md`：创作版本管理页面、历史验收与当前竞态复验边界
- `templates/change-record.md`：新变更模板
- `scripts/append-change.sh`：快速创建当日记录

## 强制规则

1. 每次代码修改（backend/frontend/ops）都要新增一条记录。
2. 同一问题第二次出现时，必须更新 `knowledge/repeated-issues.md`，写清根因与固定修复方式。
3. 记录必须包含：仓库、分支、精确 HEAD、PR、修改文件、问题、修复、验证命令/结果、证据链接。
4. 只记录事实，不写“应该/可能”；未验证标 `NOT VERIFIED`。
5. 重复验收按 feature_key + suite_key 汇总到 knowledge/repeated-issues.md 和功能历史页；不按 PR/会话重复建知识条目。
6. 历史 PASS 可复用为历史证据，但不同 SHA 不得标记为当前 HEAD PASS；按 REUSE/TARGETED/FULL 选择复验范围。
7. 公共验收必须按 `knowledge/unified-acceptance-rules.md` 的 `suite_key` 去重执行；相同 suite 在多个 PR 中只运行一次，结果关联所有受影响 feature/PR。Agent 不得自行新增重复验收套件。


## AI 产品模块功能契约（2026-12-04）

- `features/ai-core/overview.md`：共享 LLM 协议、Provider 适配和运行时基础设施。
- `features/ai-chat/overview.md`：对话 API、SSE、会话模型偏好与租户隔离。
- `features/ai-configuration/`：AI 配置目录及六个子菜单的独立功能契约。
- `features/ai-studio/overview.md`：图片/视频创作、ComfyUI、工作流、执行、版本与媒体资产。
- `features/ai-dev/overview.md`：软件开发工作台、Agent、任务、受控 Worker、验收和代码交付。
- `code/architecture/ai-module-boundaries.md`：五个 AI 产品/基础模块的依赖方向和禁止耦合。
- `code/backend/ai-config-provider-migration.md`：Provider 独立配置数据库、迁移账本和当前恢复能力边界。
- `code/frontend/ai-configuration-navigation.md`：AI 配置六个独立 route、菜单、组件和权限映射。

维护要求：功能契约记录“功能是什么、归属哪个模块、当前实现到哪里、哪些能力尚未实现”；变更流水记录某次 SHA/PR 改了什么；每日 history 汇总跨仓库推进。三个层次不可互相替代。


## AI 产品模块功能契约（2026-12-04）

- features/ai-core/overview.md：共享 LLM 协议、Provider 适配和运行时基础设施。
- features/ai-chat/overview.md：对话 API、SSE、会话模型偏好与租户隔离。
- features/ai-configuration/：AI 配置目录及六个子菜单的独立功能契约。
- features/ai-studio/overview.md：图片/视频创作、ComfyUI、工作流、执行、版本与媒体资产。
- features/ai-dev/overview.md：软件开发工作台、Agent、任务、受控 Worker、验收和代码交付。
- code/architecture/ai-module-boundaries.md：五个 AI 产品/基础模块的依赖方向和禁止耦合。
- code/backend/ai-config-provider-migration.md：Provider 独立配置数据库、迁移账本和当前恢复能力边界。
- code/frontend/ai-configuration-navigation.md：AI 配置六个独立 route、菜单、组件和权限映射。

维护要求：功能契约记录功能定义、模块归属、实现状态和未完成项；变更流水记录某次 SHA/PR 改了什么；每日 history 汇总跨仓库推进。三个层次不可互相替代。

- `knowledge/module-inventory.md`：Backend Maven、Frontend、Ops 模块总清单和功能契约完整度门禁。
- `code/architecture/backend-module-map.md`：后端 Maven 模块分层与依赖地图。

- `code/backend/common-module.md`、`common-core.md`、`common-database.md`、`common-file.md`：公共基础模块代码历史。
- `code/backend/auth.md`、`gateway.md`、`framework.md`、`fencing.md`、`ai-test-support.md`：认证、网关、框架、fencing 与 AI 测试支撑模块代码历史。

- `code/backend/system.md`、`file.md`、`bpm.md`：平台系统、文件和 BPM 模块代码历史。

- `code/ops/agentctl.md`：onevue-ops 本地验收、受控交付、DSH 派发和证据中心功能说明。
