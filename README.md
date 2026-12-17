# OneVue 代码历史知识库

记录 OneVue 后端、前端、运维仓库的**代码修改历史**，重点沉淀重复问题、根因、修复方式和可复核的验收证据。

## 目录

- `knowledge/auth-version-outbox-branch-convergence-20261210.md`：AuthVersion Outbox 28 个分支的 SHA 级收敛、Worker 安全分支谱系、跨分支集成冲突面及 UserController 调用位置统计纠正。
- `knowledge/auth-version-outbox-flyway-v294-v295-hardening-20261210.md`：AuthVersion Outbox 的重复 V291 Flyway 版本冲突、V294 事件白名单统一及 V295 失败预算状态转换补强。
- `knowledge/rbac-api-call-chain-inventory-20261210.md`：权限模块用户、角色、权限目录、统一授权资源与菜单 Controller 的 69 个接口调用位置追踪及待核实清单。

- `knowledge/onevue-framework-development-lifecycle.md`：**OneVue 框架全流程开发手册**；覆盖架构边界、登录与请求链路、授权与租户、数据迁移、前后端开发、AI 子系统、Swagger、测试验收、发布运维和文档治理。

- `knowledge/github-chinese-localization-batch3-20261208.md`：GitHub 中文化第三至第五批记录，包含活跃 Issue 标题中文化、四仓库分支盘点与备注、工作流标签引用初筛、RBAC 撤权及 E2E 隔离任务复核。


- `knowledge/github-chinese-localization-batch2-20261208.md`：GitHub 中文化第二批盘点、活跃 Issue 标题翻译、分支中文备注格式、标签迁移安全策略与 NOT_VERIFIED 清单。


- `knowledge/chinese-github-collaboration-standard.md`：**全仓中文协作与 GitHub 内容规范**；统一提交说明、分支备注、Issue/PR、代码注释、仓库文档及渐进式存量翻译规则。所有仓库的新建和修改内容必须遵循。


- `knowledge/function-catalog.md`：**全系统功能目录与功能契约权威文档**；所有菜单必须登记稳定 feature_key，并链接详细功能契约。当前先建立基线，逐项核对前后端路由、运行时菜单、权限/API/数据；未核实不得宣称完整。
- `knowledge/menu-inventory.md`：正式 React 路由和 AI Studio/AI Dev 数据库导航盘点；当前已核实 83 个 route keys（78 canonical + 5 legacy aliases），运行时数据库菜单/角色授权仍待核对。
- `knowledge/system-menu-seed-inventory.md`：系统管理、内容消息、文件、BPM、移动端菜单种子路径/组件/分组/隐藏项盘点；仍需运行时 DB 交叉核验。
- `knowledge/ai-dev-ui-acceptance.md`：AI Dev 八个页面统一的表格分页和内容滚动规范，新增页面/表格必须遵守。
- `knowledge/unified-acceptance-rules.md`：**全仓统一验收规则与公共 suite 目录**；定义 feature_key/suite_key、REUSE/TARGETED/FULL、公共验收去重、证据格式、Agent 执行规则。所有仓库/分支/会话必须先读取。
- `knowledge/core-business-boundary.md`：**核心业务边界治理与模块扩展规范**；定义固定核心业务、允许的模块扩展点、core_impact 分类和核心 E2E 复验触发条件。新模块开发前必须读取。
- `knowledge/authorization-rbac-to-abac-migration-plan.md`：**RBAC → ABAC 渐进式迁移专项计划**；定义目标架构、分阶段路线图、安全不变式、验收证据和回滚门禁。所有授权改造任务必须遵循。
- `knowledge/authorization-priority-execution-plan-20261210.md`：**权限模块优先推进计划**；刷新 Backend/Admin/Ops 精确 SHA，明确资源树现状、Phase 0/1/2 门禁、撤权闭环与 Admin 交付顺序。当前权限主线优先于 Swagger。
- `governance/historical-acceptance-branch-isolation-20261210.md`：**历史验收分支隔离与框架开发基线治理**；规定历史验收分支只作证据来源，当前开发必须从最新主干按功能文档重建，并记录 Backend/Admin/Ops 分支分页清点和 compare 结果。
- `knowledge/authorization-current-state-20261208.md`：**授权现状初步盘点**；记录精确 main SHA、RBAC 表/字段、租户上下文、菜单数据策略的真实执行边界及 Phase 0 未核实项。
- `knowledge/authorization-execution-chain-audit-20261208.md`：**授权执行链第二轮核查**；记录 Gateway/Auth/System 安全职责、Controller 权限点、用户目录真实数据过滤链和多角色/空值兼容语义。
- `knowledge/authorization-tenant-role-revocation-audit-20261208.md`：**租户、角色分配与撤权第三轮核查**；记录用户租户关系、GLOBAL/TENANT 角色边界、事务化授权分配、authVersion 撤权线索和待核实风险。
- `knowledge/engineering-rules.md`：**统一工程代码规则**；定义分层、命名、注释、测试数据和验收证据要求。所有新代码必须遵守。
- `knowledge/rules/authentication-authorization-revocation.md`：**认证、授权与会话撤权安全边界规则**；强制撤销 fail-closed、Outbox 最终一致撤销、提交后 API 语义、authVersion/MFA revision/Session generation 分离、Refresh 原子轮换和验收门禁。所有相关开发必须遵守。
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
8. 所有新代码遵守 `knowledge/engineering-rules.md` 和对应专项规则；新发现的代码/功能约束必须在同一变更中沉淀为规则并提供验证方法。


## 模块功能与代码历史索引（2026-12-04）

### AI 产品模块

- features/ai-core/overview.md：共享 LLM 协议、Provider 适配和运行时基础设施。
- features/ai-chat/overview.md、features/ai-assistant/chat.md：对话 API、SSE、会话模型偏好与租户隔离。
- features/ai-configuration/：AI 配置总览及六个子菜单的独立功能契约。
- features/ai-studio/overview.md：图片/视频创作、ComfyUI、工作流、执行、版本与媒体资产。
- features/ai-dev/overview.md：软件开发工作台、Agent、任务、受控 Worker、验收和代码交付。
- code/architecture/ai-module-boundaries.md：AI 模块依赖方向和禁止耦合。
- code/backend/ai-config-provider-migration.md：Provider 独立配置数据库、迁移账本和当前恢复能力边界。
- code/frontend/ai-configuration-navigation.md：AI 配置六个 route、菜单、组件和权限映射。

### Backend 基础与业务模块

- code/architecture/backend-module-map.md、knowledge/module-inventory.md：后端模块分层和全仓模块清单。
- code/backend/common-module.md、common-core.md、common-database.md、common-file.md：公共基础模块。
- code/backend/auth.md、gateway.md、framework.md、fencing.md、ai-test-support.md：认证、网关、框架、并发保护和 AI 测试支撑。
- code/backend/system.md、file.md、bpm.md：平台系统、文件和 BPM。

### Frontend、Ops 与变更流水

- code/ops/agentctl.md：本地验收、受控交付、DSH 派发和证据中心。
- knowledge/menu-inventory.md、knowledge/function-catalog.md：菜单与功能目录。
- changes/<repo>/：精确 SHA/PR 的变更记录；history/YYYY-MM/YYYY-MM-DD.md：每日跨仓库推进记录。
- knowledge/repeated-issues.md：重复问题根因与固定修复方法。

维护要求：功能契约记录功能定义、模块归属、实现状态和未完成项；变更流水记录某次 SHA/PR 改了什么；每日 history 汇总跨仓库推进。三者不可互相替代。

- changes/ops/main-036a99e2.md：onevue-ops 当前主线模块基线与验收证据语义。

- `code/frontend/admin-module-map.md`：React 管理端路由、页面功能域、权限与 API 组织方式。

- changes/backend/pr1326-dcd77c1a.md、pr1328-c2bee8b7.md、pr1330-fa242f0a.md、pr1331-57d1bc93.md：Provider 迁移账本与增量指纹 PR 生命周期记录。

- `knowledge/authorization-revocation-propagation-audit-20261208.md`：**撤权传播第四轮核查**；对照 JWT authVersion、Redis 版本存储、BFF 会话撤销、角色分配/权限码和用户级数据范围变更，记录未覆盖路径与跨模块租户过滤差异。

### 统一授权模型评审（2026-12-09）

- `knowledge/AUTHORIZATION_MODEL_COMPARISON.md`：RBAC、Permission-Based PBAC、ABAC、Policy-Based PBAC 的概念边界与评审问题（DRAFT / REVIEW_REQUIRED）。
- `knowledge/ONEVUE_UNIFIED_AUTHORIZATION_ARCHITECTURE.md`：统一授权架构、Grant/Policy、PDP/PEP/PIP/PAP、数据范围、撤权与审计（DRAFT / REVIEW_REQUIRED）。
- `knowledge/AUTHORIZATION_MIGRATION_PHASES_V2.md`：统一授权迁移路线 V2 候选；未批准前不覆盖旧计划（DRAFT / REVIEW_REQUIRED）。

### 统一授权模型评审补充（2026-12-09）

- `knowledge/RBAC_LEGACY_SEMANTICS_TEST_MATRIX_V2.md`：历史 RBAC 多角色/空值/租户语义矩阵与参数化测试设计；源码定位和测试执行状态明确区分。
- `knowledge/AUTHZ_GRANT_POLICY_REVOCATION_CROSSWALK.md`：Grant、Policy、ABAC 属性变化与 JWT/BFF Session/File delegated Token/异步任务撤权交叉矩阵。

- [授权撤权写入入口与事务边界审计（2026-12-09）](knowledge/AUTHZ_REVOCATION_WRITE_ENTRYPOINT_AUDIT_20261209.md)：列出用户授权、角色成员、角色权限、角色机构范围、用户停用和密码变更的已确认写入链及撤权事务契约。
- [授权撤权运行时实施契约与分批落地清单（2026-12-09）](knowledge/AUTHZ_REVOCATION_RUNTIME_IMPLEMENTATION_CONTRACT_20261209.md)：细化 Outbox 幂等键、事务/并发协议、Worker 租约、Redis CAS、Gateway Token 分类和分批验收矩阵。
- [assignRoles 撤权事务与统一锁序审查（2026-12-09）](knowledge/AUTHZ_ASSIGN_ROLES_LOCK_ORDER_REVIEW_20261209.md)：核实 V1/V26/V290 表结构、事务管理器与角色变更并发方向；明确反向锁序死锁风险和 PostgreSQL IT 验收矩阵。
- [授权撤权主线源码复核（2026-12-10）](changes/backend/2026-12-10-authz-mainline-source-recheck.md)：基于当前 Backend main 修正 JWT authVersion Outbox 覆盖状态，区分 Cookie Session 与 Bearer JWT 撤权，并记录事务传播、持久化补偿和部署配置待验收项。

- `features/auth/mobile-refresh-token-legacy-key-migration.md`：移动端 Refresh Token 旧 Redis key 安全迁移、冻结排空、分批搬迁、回滚与验收方案（设计态，未实现）。

- `knowledge/swagger-unmerged-pr-root-cause-20261210.md`：**Swagger 三轮后端 PR 未合并根因分析**；核对 #1595/#1596/#1597 的真实关闭/合并状态、最新 main 分叉差异、旧 CI 覆盖边界，以及 Backend #1610 / Admin #437 的单分支收敛方案。

- `knowledge/swagger-eight-services-static-matrix-20261210.md`：八服务 Swagger 依赖、文档路径、OpenAPI schemes 与全局 security requirement 第一轮静态矩阵。
- `knowledge/session-revocation-call-chain-p0-20261210-round4.md`：MFA 恢复码流程旧 Session ID 重写与自助改密 PASSWORD_CHANGE Outbox 缺口的源码调用链复核。
- `knowledge/auth-revocation-call-chain-20261210-round5.md`：第五轮认证撤权调用链复核，纠正已接入 Outbox 的授权路径，明确自助改密与 MFA 恢复旧 Session ID 的 P0 缺口。
- `knowledge/password-reset-auth-version-outbox-implementation-20261210.md`：Backend #1559 自助密码重置接入 PostgreSQL 事务化 authVersion + PASSWORD_CHANGE Outbox 的分支实现、测试设计与未执行验收证据。
- `knowledge/mfa-recovery-session-id-rotation-20261210.md`：MFA 恢复码全量撤权后的 Session ID 与 HttpOnly Cookie 轮换修复、回归测试及 generation fencing 未完成边界。
- `knowledge/auth-session-generation-reuse-review-20261210.md`：评估现有 onevue-fencing 模块与 Auth Session generation 的差异、Redis Cluster 同槽约束及不可直接复用的原因。

- `knowledge/auth-session-generation-mainline-callchain-review-20261210.md`：基于 Backend main 精确 SHA 的 Auth Session 全量撤权竞态源码证明、generation 权威源/事务时序/Redis Cluster 同槽协议和实施验收门禁。
- `knowledge/auth-session-generation-protocol-decision-review-20261210.md`：补充 JWT authVersion 与 Cookie Session generation 分离、权威源方案比较、租户粒度、Redis Cluster、迁移及差异化验收矩阵（REVIEW_REQUIRED，未实现）。
- `knowledge/authz-session-mainline-entrypoint-recheck-20261210.md`：补充认证入口 authVersion 校验、UserServiceImpl.bumpAuthVersion 的 MFA_RESET 固定语义、默认分支自助改密仍缺 Outbox，以及 Redis Session Store fail-open/并发索引缺口的源码 blob 级复核。
- `knowledge/admin-user-status-membership-deletion-revocation-gaps-20261210.md`：核实 AdminServiceImpl.updateUser 的用户状态/租户 member_role 更新与 deleteUser 的成员移除/用户删除缺少 AuthVersion Outbox 和事务边界，并记录删除 tombstone、外部 Session 撤销补偿及 PostgreSQL IT 要求。
- `knowledge/auth-version-outbox-deletion-and-password-entry-review-20261210.md`：核实 Outbox producer 依赖用户行 UPDATE 后再写事件，明确用户删除需 tombstone/FK/消费者专项设计；补充默认分支密保自助重置缺 PASSWORD_CHANGE Outbox，并将本人主动改密入口标为 NOT_VERIFIED。
- `knowledge/authz-self-password-change-outbox-and-v290-delete-review-20261210.md`：纠正本人主动改密入口状态为已定位（先撤销 BFF Session、后改密码，但缺 auth_version/Outbox/事务）；读取 V290 证实 outbox.user_id 无用户外键和级联删除，补充删除前事务内事件及 Worker 用户行不存在处理的验证要求，并刷新三条 P0 分支 compare。
- `knowledge/user-status-auth-version-outbox-implementation-20261210.md`：AdminServiceImpl.updateUser 增加事务化 USER_STATUS auth_version + Outbox；TENANT_MEMBERSHIP、提交后 Session 补偿及真实 PG IT 仍未完成。
- `knowledge/user-tenant-membership-role-outbox-implementation-20261210.md`：补充 updateUser 中 member_role 差异更新与 TENANT_MEMBERSHIP Outbox；真实 PostgreSQL 提交/回滚、其他成员写入口和提交后 Session 补偿仍待验收。
- `knowledge/user-tenant-membership-deletion-outbox-implementation-20261210.md`：补充 deleteUser 中租户成员移除 TENANT_MEMBERSHIP、最后一个租户关系删除前 USER_DELETION 事件；Worker tombstone 消费、真实 PG 回滚及提交后 Session 补偿仍待验收。
- `knowledge/user-deletion-outbox-worker-tombstone-test-20261210.md`：静态确认 Worker 不依赖用户行，并新增用户行不存在时 USER_DELETION 的 PG+Redis IT；测试尚未执行，业务删除事务和 Gateway 全链路仍待验证。 本轮再补充旧删除事件不得回退较新 Redis auth_version 的单调性用例（仍未执行）。
- `knowledge/auth-version-outbox-event-constraint-and-real-postgres-it-20261210.md`：记录 Producer 事件白名单与 V290 CHECK 约束漏项，补充 V291 迁移，并将 AdminServiceRoleIsolationIT 改为真实 Producer，增加成功提交和 Outbox INSERT 失败时角色关系/auth_version/事件整体回滚断言；测试仍 ADDED_NOT_RUN。
- `knowledge/authz-outbox-postgres-it-fixture-validity-review-20261210.md`：复核 AdminServiceRoleIsolationIT 的 TestConfig 对 RoleService/Producer 使用 Mockito mock，明确现有 PG IT 不能证明真实 AuthVersion Outbox 与业务写入共用连接事务，并列出独立真实 R2DBC IT 的成功/失败断言。
- `knowledge/authz-revocation-transaction-boundary-review-20261210.md`：补充用户角色分配显式指定主 PostgreSQL `transactionManager` 的修复，以及角色权限更新后 BFF Session 清理、用户删除前远程撤权的事务时序风险和后续验收门禁；测试仍 NOT_RUN。
- `knowledge/authz-permission-entrypoint-outbox-static-review-20261210.md`：静态复核用户角色分配、用户数据范围、角色权限/菜单/数据范围的 Outbox 接入，并记录事务代理和 BFF Session 清理的剩余风险；未执行测试。 本轮新增 RoleService 响应式事务代理测试：模拟菜单关系已修改但 Outbox 写入失败，断言事务回滚；尚未执行。 本轮追加 GLOBAL 角色跨租户撤权用户集合修复（Backend `17d520f`）及回归测试（`46053b5`），测试未执行。
- `knowledge/self-password-change-auth-version-outbox-implementation-20261210.md`：新增独立 Backend 分支，将本人主动改密纳入 PostgreSQL 事务并写入 PASSWORD_CHANGE authVersion Outbox；明确远程 Session 撤销仍在事务内、现有 IT mock producer、真实 PG 验收与提交后补偿尚未完成。 后续增加 IT 对 Producer 调用契约断言，并清理 mock 历史交互；真实 PG 写入/回滚仍未验证。
- `knowledge/api-endpoint-callsite-documentation-standard-20261210.md`：新增强制规则，所有对外 API Endpoint 方法必须在 JavaDoc 或 Swagger @Operation 中列出经源码核实的真实调用位置（前端页面/API函数、内部调用、定时任务、消息消费者或外部系统）；新增接口立即遵守，历史接口按高风险模块分批回填，并统计已标注/已核实/待核实/未标注数量。
