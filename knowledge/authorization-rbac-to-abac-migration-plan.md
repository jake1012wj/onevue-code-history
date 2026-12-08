# OneVue RBAC → ABAC 渐进式迁移与改造计划

- 计划编号：AUTHZ-ABAC-2026-01
- 状态：PLAN_BASELINED；实现尚未开始
- 适用仓库：onevue-webflux、onevue-admin、onevue-ops、onevue-code-history
- 用途：后续实现、评审、数据库迁移、验收和回滚的共同依据

## 1. 总体决策

将 OneVue 最终授权决策从 RBAC 单一决策模式渐进升级为 ABAC。RBAC 不立即删除：角色继续作为 Subject 属性、组织管理工具和批量策略分配入口；旧角色/权限数据通过兼容适配器映射到 ABAC。

ABAC 覆盖四层：功能（Resource + Action）、行级数据、字段级、环境与行为。菜单隐藏和按钮显隐只属于 UX，不是安全边界；每个 API、服务命令、Repository 查询和导出入口必须由后端 PEP 强制执行。

非目标：首期不重写登录/OAuth/BFF/MFA/Gateway/TenantContext；不修改历史 Flyway；不删除 onevue_permission、onevue_role_permission 或角色 dataScope/bizScope/fieldPermissions；不允许客户端提交可信主体属性、任意 SQL、任意字段名或可执行表达式。

## 2. 当前基线与现有工作衔接

- Backend #1464：统一菜单、按钮、数据权限资源目录/API 契约与兼容边界。
- Admin #386：管理端统一资源树视图，依赖 Backend #1464。
- Ops #114：按精确 diff 分类核心影响并选择验收套件，避免模块改动重复触发登录 E2E。
- 现有资源目录聚合/数据策略摘要不等于 PDP/PEP 已落地；MENU_CONFIGURATION_ONLY_NOT_ENFORCED 表示配置摘要未执行，不能宣称数据授权已生效。
- 历史检查显示 RolePage 已有统一授权树读取/缓存能力；实施前必须复核最新 main，复用已有能力，避免重复造 GET。
- 上述 issue、代码 SHA、迁移版本和测试结果均须在每阶段开始时刷新；历史记录不能替代当前 HEAD 验收证据。

## 3. Phase 0：现状盘点与安全基线（P0）

交付清单：
1. 盘点 User/Role/Menu/Permission/RoleMenu/RolePermission/Dept/Organization 实体、表、索引、约束和全部 Flyway 历史脚本。
2. 追踪角色级 dataScope、bizScope、fieldPermissions、office/department scope 的存储、读写与实际消费点。
3. 追踪 Spring Security WebFlux、Gateway、内部 JWT、TenantContext、Reactor Context，以及 Controller/Service/Repository 的所有授权检查点。
4. 盘点后台任务、异步任务、批处理、导出/下载、统计、详情和批量写入入口。
5. 盘点 Admin 菜单、按钮、角色授权、当前用户导航快照的 API 消费方。
6. 盘点审计、缓存、撤权刷新、权限码命名、多租户边界和可复用测试 fixture。
7. 建立授权调用图、表/Flyway 清单、属性可信来源矩阵、威胁模型和去重后的验收矩阵。

退出条件：关键表、调用链和消费方均有源码证据；未知项明确标 NOT_VERIFIED；完成安全设计评审。本阶段不改变生产授权行为。

## 4. 目标架构

逻辑组件：
- PAP：策略定义、编辑、绑定、测试、版本、审批、发布和回滚。
- PDP：纯决策核心，输入标准化授权请求，输出 ALLOW / DENY / INDETERMINATE。
- PEP：API、应用服务、Repository/Query、字段序列化等强制执行点。
- PIP：从可信服务端来源解析 Subject、Resource、Action、Environment 属性。
- Audit：记录策略版本、决策结果、原因码、匹配策略、义务及 trace/request 关联。

建议职责：onevue-framework 承载运行时授权契约、PDP、属性解析端口、WebFlux/Reactor 上下文适配和 PEP 基础设施；onevue-system 承载策略管理 API、持久化、资源目录、绑定、测试、发布和审计查询；领域模块提供资源属性与授权查询适配；Admin 仅负责管理体验。最终 Maven 模块/包位置须经 Phase 0 依赖图确认，不机械新增模块。

标准请求属性：
- Subject：userId、tenantId、roles、departmentId、officeIds、position、employmentStatus 和受控业务属性。
- Resource：resourceType、resourceId、tenantId、ownerId、departmentId、region、status、classification。
- Action：READ、CREATE、UPDATE、DELETE、APPROVE、EXPORT、DOWNLOAD、ASSIGN、MANAGE 等白名单动作。
- Environment：requestTime、source、deviceTrusted、networkZone、mfaVerified、requestId、traceId。

可信属性必须来自服务端上下文或经过验证的系统。客户端请求体/查询参数中的 tenantId、roles、部门、MFA、设备可信状态不得覆盖服务端属性。WebFlux 全链路响应式，不使用 ThreadLocal，不阻塞 R2DBC/Redis，不丢失 Reactor Context。

## 5. 策略与决策语义

- 默认拒绝；显式 DENY 优先；租户隔离是不可被普通策略覆盖的硬约束。
- 正常不匹配为 DENY；属性解析失败、策略损坏或 PDP 故障为 INDETERMINATE，PEP 必须 fail-closed。
- 决策输出包含 effect、reasonCode、matchedPolicyIds、policyRevision、obligations、evaluationStatus。
- 首期组合算法固定、文档化，不允许不同 PEP 自行解释策略优先级。
- 首期使用结构化、版本化、类型检查的受限 DSL/AST；属性、运算符、类型和函数均白名单化。
- 禁止任意 Java、SpEL、脚本、SQL、表名/列名拼接；拒绝未知属性、非法类型、无限嵌套和超大集合。
- 数据查询约束必须由服务端将策略 AST 编译成白名单谓词和参数绑定，不能将 JSON 原样拼入 SQL。
- 策略发布前必须运行测试用例并通过审批。

## 6. 数据模型与 Flyway 原则

逻辑对象包括 Attribute Definition、Resource Catalog、Action Catalog、Policy、Policy Binding、Policy Version/Publication、Policy Test Case/Result、Decision Audit、Obligation。候选表可包括 onevue_abac_attribute、onevue_abac_policy、onevue_abac_policy_binding、onevue_abac_policy_version、onevue_abac_policy_publish、onevue_abac_policy_test、onevue_abac_decision_audit；是否拆表必须由查询和生命周期需求决定，不能机械建表。

Flyway 只追加新版本，不修改已发布迁移。每次迁移覆盖空库安装、现网升级、约束/索引、数据回填、幂等和回滚/前滚策略。数据迁移先 dry-run、计数核对；生产数据写入单独审批。删除旧字段/表必须在全租户核对、双读一致、消费者迁移、备份和回滚窗口关闭后另开任务审批。

## 7. 分阶段路线图

### Phase 1 — ABAC 契约与 PDP 最小内核（P0）
交付 Subject/Resource/Action/Environment/AuthorizationRequest/Decision 模型；受限 DSL AST 与类型校验；确定性 PDP；默认拒绝、显式拒绝优先、INDETERMINATE fail-closed；属性解析端口和版本化 PolicyProvider。PDP 首期纯逻辑，不接生产 PEP。退出条件：未知/非法输入绝不放行，单测覆盖策略冲突、缺失属性、类型错误和伪造属性。

### Phase 2 — RBAC Compatibility Adapter 与影子决策（P0）
把现有角色、菜单、按钮权限码、组织范围和数据范围映射为兼容授权请求/策略；保留旧 API、表和权限码；同时计算 RBAC 与 ABAC 结果，只记录差异，不改变真实放行/拒绝。差异分类并可重放。退出条件：代表性租户/角色/用户/资源组合覆盖，所有差异有解释，无未解释的安全放宽，独立安全审查通过。

### Phase 3 — 功能授权统一执行（P1）
选一个经 Phase 0 评估的低风险真实业务域试点；API/Service 通过 PEP 调 PDP；菜单/按钮消费统一资源目录和有效授权快照；资源、动作、策略定义和绑定分离。未迁移资源继续由旧 RBAC PEP 执行。退出条件：API 直达、伪造按钮、跨租户、撤权、并发、缓存失效和旧消费者兼容测试通过。

### Phase 4 — 行级数据授权（P1）
按领域定义授权查询接口；策略编译为服务端白名单谓词和参数绑定；租户过滤为硬约束；部门/机构/本人/区域/状态按领域语义组合。列表、详情、更新、删除、统计、导出、下载、批量和后台任务共用约束。退出条件：真实 PostgreSQL 多租户/多组织测试通过，所有入口一致，无仅前端过滤。

### Phase 5 — 字段级、环境与行为策略（P2）
实现字段读/写/脱敏；MFA step-up、可信设备、网络区、审批状态、时间窗等环境属性；obligations 执行器；缓存失效、撤权传播、临时授权、紧急冻结和策略过期。退出条件：字段泄露/写入绕过、属性伪造、缓存陈旧和策略失效测试通过。

### Phase 6 — 全域迁移与旧结构收敛（P2）
剩余资源域接入 PEP；RBAC/ABAC 差异降至可解释且审批范围；所有角色/租户/资源绑定迁移对账；旧 API 弃用周期完成；备份恢复和回滚演练通过。独立安全审查、数据核对 100% 有结果且观察期结束后，才可单独评审删除旧授权表/字段。角色管理仍保留为属性和批量分配工具。

## 8. 首个垂直试点

不得未经盘点假设订单模块存在或适合作试点。Phase 0 按业务模块成熟度、敏感性、测试可重复性、跨租户边界和依赖复杂度选择真实模块。试点至少覆盖一种资源、READ/UPDATE 两种动作、角色属性+资源归属/部门属性+租户硬约束、API PEP、真实 PostgreSQL 行级过滤、一条可重放越权路径、审计与撤权。

## 9. 前端资源树和管理体验

与 Backend #1464 / Admin #386 协同，不另造重复资源树。目标为目录 → MENU/BUSINESS_RESOURCE → BUTTON/ACTION、DATA_POLICY、FIELD_POLICY、ENV_POLICY。策略定义与绑定分离；资源树展示资源和绑定摘要，不把全部策略条件塞进菜单表。Admin 全量资源目录和当前用户有效授权快照属于不同 API scope。复用 RolePage 已有统一读取/缓存能力，先复核最新代码。管理端支持属性、资源、动作、策略校验、绑定、模拟测试、发布审批、版本回滚和决策审计。国际化继续由后端语言资源文件管理，不进入业务数据库。

## 10. 安全威胁与硬性不变式

验收必须覆盖跨租户访问、客户端伪造身份/租户/角色/部门/MFA/设备属性、策略冲突、属性缺失/过期/类型混淆、DSL 注入/资源耗尽、PDP/PIP/缓存/审计故障、Reactor Context 丢失、后台任务越权、详情/批量/统计/导出/下载绕过、字段脱敏、发布竞态、缓存陈旧、撤权延迟和多角色权限扩大。

硬规则：DENY 优先、默认拒绝、INDETERMINATE 不放行；租户边界不可被普通策略覆盖；决策可追溯策略版本和属性来源；管理配置权限与业务运行时授权分离；实现模型不得自审自签高风险安全验收；真实 PostgreSQL 测试不得由 mock 替代。

## 11. 验收与证据标准

每阶段按精确 40 位 SHA、仓库、分支、命令、退出码、测试数、失败详情、日志路径记录证据。PASS 仅表示可信本地 Runner 在目标 SHA 实际执行且证据完整；FAIL 表示实际失败；未执行为 NOT_RUN；证据不完整为 NOT_VERIFIED。Hosted CI、提交记录、静态阅读和模型推理都不能冒充本地 PASS。

验收层级：静态扫描；PDP/DSL 单测；WebFlux/Reactor Context/PEP/缓存/审计集成；Flyway 空库与升级、PostgreSQL 数据授权；API 鉴权/租户隔离/属性伪造/并发/导出；前端资源树和策略发布业务；独立安全审查；性能与可观测性。

E2E 遵守浏览器隔离规则：不得刷新、接管或注销用户当前浏览器会话；使用独立 BrowserContext、测试身份和隔离认证状态。按 core-impact diff gate 选择必要套件，禁止无差别重复核心登录 E2E。

## 12. 变更门禁与执行队列

每个 Phase 独立 issue/PR，明确依赖和退出条件，不将多个高风险阶段捆绑。先更新 code-history 功能契约、架构图、数据字典、威胁模型和变更记录；后端契约先行，前端不得自行模拟授权；影子阶段不改变决策；灰度按资源域开关；租户边界异常、INDETERMINATE 放行或不可解释权限扩大立即停止并回滚。

当前执行顺序：
1. 刷新 Backend/Admin/Ops main、未合并 PR、开放 issue、验收报告和 code-history，记录精确 SHA。
2. 完成 Phase 0 的表/Flyway/API/检查点/消费方/测试盘点。
3. 输出属性字典及 Subject/Resource/Action/Environment 可信来源矩阵。
4. 评审 PDP/PEP/PIP/PAP 模块边界、DSL 和失败语义。
5. 拆分 Phase 1 的契约、纯 PDP、策略校验和测试任务。
6. 并行推进 #1464/#386 现有资源树，但不把目录聚合误判为 ABAC 执行内核。
7. 将 core-impact 验收选择和 E2E 浏览器隔离规则纳入 Ops。
8. Phase 1 通过独立安全审查后，才进入 RBAC Adapter 与影子决策。

本文件是计划基线，不是实现完成声明。任何偏离必须记录源码证据、安全/兼容影响、替代方案、回滚方案、受影响阶段和评审结论。未执行项目必须保持 NOT_RUN/NOT_VERIFIED。
