# OneVue code history knowledge base

记录 OneVue 后端、前端、Ops 的**代码修改历史**，重点沉淀重复出现的问题、根因、修复方式和验证证据。

## 目录

- `knowledge/engineering-rules.md`：**全仓统一工程代码规则权威文档**；开发前必读，覆盖模块边界、WebFlux/R2DBC 事务、日志/审计、数据库迁移、权限/租户、前端、测试验收和中文注释规则。
- `knowledge/rules/rbac-authorization.md`：**RBAC 授权资源树专项规则**；明确角色级/租户级/用户级策略作用域、多角色合并语义、统一 API 边界、事务和 Session 失效约束。
- `knowledge/function-catalog.md`：**全系统功能目录与功能契约权威文档**；所有菜单必须登记稳定 feature_key，并链接详细功能契约。当前目录逐项核对前后端路由、运行时菜单、权限/API/数据；未核实不得宣称完整。
- `knowledge/menu-inventory.md`：正式 React 路由和 AI Studio/AI Dev 数据库导航盘点；历史基线曾核实 83 个 route keys（78 canonical + 5 legacy aliases），运行时数据库菜单/角色授权仍需独立核对，不能将路由别名计为产品菜单。
- `knowledge/system-menu-seed-inventory.md`：系统管理、内容消息、文件、BPM、移动端菜单种子路径/组件/分组/隐藏项盘点；仍需运行时 DB 交叉核验。
- `knowledge/ai-dev-ui-acceptance.md`：AI Dev 页面统一的表格分页和内容滚动规范；新增页面/表格必须遵守。
- `knowledge/unified-acceptance-rules.md`：**全仓统一验收规则与公共 suite 目录**；定义 feature_key/suite_key、REUSE/TARGETED/FULL、公共验收去重、证据格式、Agent 执行规则。所有仓库/分支/会话必须先读取。
- `features/<module>/<feature-key>.md`：逐项功能契约；历史基线曾建立 80 项功能契约，覆盖 74 个 canonical 页面能力；AI 助手、AI Studio/AI Dev 的 17 个页面菜单曾逐项映射。每次变更需核对并同步维护，不能把历史数量当作当前完整性证明。
- `history/YYYY-MM/YYYY-MM-DD.md`：按日期追加的修改流水。
- `changes/<repo>/<pr>-<sha8>.md`：单个变更的详细记录（diff 摘要、文件、验证）。
- `knowledge/repeated-issues.md`：重复问题知识库。
- `knowledge/ai-dev-acceptance-lifecycle.md`：AI Dev 验收需求目录、TEST_DESIGN 人工审核和 ACCEPTANCE_ANALYSIS 的统一功能历史与复验边界。
- `knowledge/ai-studio-creative-version-workspace.md`：创作版本管理页面、历史验收与当前竞态复验边界。
- `templates/change-record.md`：新变更模板。
- `scripts/append-change.sh`：快速创建当日记录。

## 强制规则

1. 每次代码修改（backend/frontend/ops）都要新增一条记录。
2. 同一问题第二次出现时，必须更新 `knowledge/repeated-issues.md`，写清根因与固定修复方式。
3. 记录必须包含：仓库、分支、精确 HEAD、PR、修改文件、问题、修复、验证命令/结果、证据链接。
4. 只记录事实；未验证标 `NOT VERIFIED`，未执行标 `NOT_RUN`。
5. 重复验收按 feature_key + suite_key 汇总，不按 PR/会话重复建知识条目。
6. 历史 PASS 可复用为历史证据，但不同 SHA 不得标记为当前 HEAD PASS；按 REUSE/TARGETED/FULL 选择复验范围。
7. 公共验收按 `knowledge/unified-acceptance-rules.md` 的 suite_key 去重执行；Agent 不得自行新增重复验收套件。
8. 所有新代码遵守 `knowledge/engineering-rules.md` 和对应专项规则；新发现的代码/功能约束必须在同一变更中沉淀为规则并提供验证方法。
