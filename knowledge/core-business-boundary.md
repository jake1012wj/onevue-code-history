# OneVue 核心业务边界治理与模块扩展规范

- 状态：PROPOSED_BASELINE（本次基于仓库 README、Backend README、租户设计和 Ops 验收规则做静态分析；尚未完成所有源码逐文件核验）
- 日期：2026-12-07
- 适用仓库：`onevue-webflux`、`onevue-admin`、`onevue-admin-vben`、`onevue-ops`
- 目标：新模块开发、拆分、迁移、整合不再反复改写核心登录/认证/授权业务，也不再无条件重跑核心 E2E。

## 1. 结论

OneVue 必须采用“核心稳定、模块自治、契约集成”的边界。核心认证和平台安全能力只提供稳定契约；业务模块通过既有认证上下文、权限资源注册、菜单/路由注册和服务 API 接入。新增模块不得复制或修改登录、会话、Token、CSRF、MFA、租户上下文、RBAC 执行引擎。

本规范不意味着核心代码永远不能修改。只有核心业务需求、安全缺陷、已批准的契约演进或兼容性修复才能修改核心；必须先提交影响分析，并执行相应核心验收。

## 2. 固定核心业务（默认冻结）

### 2.1 身份与认证域（最高保护级）

归属：Backend `onevue-auth`，配合 `onevue-gateway` 与 `onevue-framework`。

固定职责：
- 用户身份验证、密码哈希校验、登录失败限制与账户安全策略；
- 租户发现、租户选择、用户-租户成员资格验证；
- BFF 不透明会话创建、读取、刷新、轮换、登出、撤销与过期；
- JWT 签发/校验、JWKS、内部身份上下文转换；
- MFA/TOTP 绑定、验证、恢复码、step-up 与管理员重置安全流程；
- CSRF 双提交校验、可信代理来源识别、认证速率限制；
- 认证安全审计、敏感数据脱敏和会话标识摘要化。

冻结对象是这些业务语义和公开接口，不是禁止新增认证方式。任何新模块不得自行实现登录、刷新 Token、Cookie、MFA 或绕过 Gateway 直接信任客户端身份字段。

### 2.2 安全执行与租户边界域

归属：Backend `onevue-gateway`、`onevue-framework`、`onevue-system` 中的公共授权基础设施。

固定职责：
- Gateway 统一入口、认证提取、内部身份传递、CSRF/MFA 门禁、统一错误出口；
- Spring Security WebFlux 安全链与资源服务器校验；
- Reactor Tenant Context 的建立、传播、缺失时 fail-closed；
- 平台管理员与租户成员边界、GLOBAL/TENANT 数据规则；
- RBAC 角色、权限码、菜单授权的统一判定；
- 统一异常、响应 envelope、traceId 和安全审计约定。

模块只能消费可信的 User/Tenant/Role/Permission Context。不得自行解析不可信的 tenant header 作为最终租户，不得复制一套 RBAC，不得通过宽松的路由白名单绕过安全过滤器。

### 2.3 平台身份目录与授权元数据域

归属：Backend `onevue-system` 的用户/租户/角色/权限/菜单公共模型。

固定职责：
- 用户全局身份与用户-租户成员关系；
- 角色、权限码、菜单资源、角色授权和作用域模型；
- 平台级模块/功能资源目录的统一注册约定；
- 全局与租户数据的隔离规则。

允许模块增加自己的权限码、菜单记录、模块目录记录和 seed/migration，但必须采用现有模型和追加式迁移。不得为单个模块重写角色表、菜单授权服务、用户表或租户模型。新增菜单/权限数据是扩展元数据，不等于修改核心授权引擎。

### 2.4 管理端核心壳

归属：正式 React 管理端的登录/会话启动、应用壳、全局请求层、导航/权限装载。

固定职责：
- 登录页及租户选择；
- 会话启动恢复、MFA 门禁、登出和会话失效处理；
- Axios/API client 的认证凭据、CSRF、刷新协调、统一错误处理；
- 主应用布局、动态菜单装载、权限过滤、路由守卫和未知路由出口；
- 全局主题、语言、通知/错误提示的基础机制。

新模块通过新增页面组件、canonical route、菜单映射和权限码接入。不得在模块页面中复制登录态管理、独立刷新 Token、重复创建全局拦截器或修改核心路由守卫来绕过权限。

## 3. 明确不属于冻结核心的模块业务

以下属于可独立开发/迁移的业务模块；它们可以新增自己的 Controller、Service、DTO、表、迁移、前端页面、菜单和权限资源，但不能改写第 2 节的核心业务：
- AI Chat、AI Studio、AI Dev；
- File、BPM、CMS、消息、作业、数据监控、代码生成；
- 新增的业务工作台、媒体生成、Provider 管理、MCP/插件/向量库等功能。

模块自己的会话、执行账本、工作流状态不是平台登录会话。不得混用命名或生命周期；模块业务会话必须绑定平台可信身份和 tenant context。

## 4. 唯一允许的集成扩展点

| 扩展点 | 模块允许的动作 | 禁止动作 |
|---|---|---|
| Gateway 路由 | 追加模块路径路由、服务发现目标、限流配置；按既有安全链运行 | 改写通用认证过滤器、扩大匿名白名单、跳过 CSRF/MFA |
| Backend API | 新建模块 Controller/Service/DTO；消费可信身份与租户上下文 | 自建登录/Token 校验；信任客户端 tenantId/role |
| 权限资源 | 追加模块 permission code、菜单与角色授权迁移 | 改写 RBAC 判定语义、修改既有核心角色含义 |
| 前端路由 | 追加 canonical route、页面组件、模块导航映射 | 改写 login/session bootstrap、全局 auth interceptor、核心 guard |
| 数据库 | 新模块独立表与新 Flyway migration；只引用稳定核心键 | 修改/重编号/移动历史 migration；无必要改用户/租户/角色/会话表 |
| 公共契约 | 向后兼容地追加 DTO 字段/API/事件版本 | 静默改变已有 API、JWT claims、Cookie、错误码或会话语义 |
| 平台 Provider | 注册 Provider 类型/适配器并使用统一凭证接口 | 在业务模块复制供应商凭证、密钥存储或刷新机制 |

Gateway 路由、菜单/权限和模块 API 接入应优先通过配置/注册/追加迁移完成。若当前代码缺少扩展 SPI，先在平台边界设计一次稳定 SPI，再由所有模块复用；不要让每个模块都改核心服务。

## 5. 变更分类与验收矩阵

每个 PR 必须先按文件与依赖图归类，并写出 `core_impact`：`NONE`、`METADATA_ONLY`、`SHARED_CONTRACT`、`CORE_SECURITY`。

| 分类 | 示例 | 必需验收 | 核心登录 E2E |
|---|---|---|---|
| MODULE_ONLY | 模块页面/业务 Service/模块私有表/模块工作流 | 受影响模块编译、单测、API/状态/权限、模块 E2E | REUSE，不重跑 |
| METADATA_ONLY | 新增模块菜单、权限码、Gateway route 声明，不改核心执行代码 | 菜单/权限注册一致性、租户/角色映射、模块 API smoke、前端 route-menu-authz | REUSE；只做模块登录后导航 smoke |
| SHARED_CONTRACT | 修改公共 DTO、统一错误 envelope、分页契约、公共 Provider/文件/事件接口 | 受影响消费者 contract tests + 依赖模块 focused tests；必要时跨模块 smoke | 仅当认证/会话/授权契约被影响才重跑 |
| CORE_SECURITY | 登录、JWT、BFF session、Cookie/CSRF、MFA、Gateway security chain、TenantContext、RBAC evaluator、权限守卫/全局 auth client | 核心单测 + API security + 租户隔离 + 核心登录/MFA E2E + 受影响模块冒烟 | FULL，必须执行 |

### 5.1 额外触发条件

- 变更 `onevue-auth`：按具体变更触发 auth persistence/Redis limiter/PostgreSQL auth、session lifecycle、MFA 和核心登录 E2E。
- 变更 Gateway / Security filter / TenantContext：增加匿名与已认证路径、Cookie/Bearer、CSRF、MFA gate、跨租户 403/缺上下文 fail-closed。
- 变更 RBAC evaluator / role assignment / menu visibility：增加 GLOBAL/TENANT、平台管理员/租户管理员/MEMBER、菜单与 API 权限一致性。
- 仅新增模块表：只跑模块 migration 空库/升级兼容和模块 Repository/IT；不得无理由重跑 Auth 全量 PostgreSQL。
- 仅新增菜单/权限行：跑 seed/migration 幂等、菜单父子/permission code/route 对照和模块登录后访问；不重跑登录流程内部 E2E。
- 只改模块 UI：跑前端 build/type/lint 与模块 Playwright spec；不得触发通用登录 E2E，除非改动 login/session 依赖或登录 fixture。
- 只改模块 Gateway route：跑路由匹配、认证透传、模块端点授权和拒绝路径，不重测 Token 签发/MFA 生命周期。

## 6. 核心代码保护规则

1. PR 必须声明 `core_impact`、变更触及的核心域、是否改变公开契约、必需 suite 和可复用证据。
2. 未声明核心影响的模块 PR，若 diff 命中第 2 节核心路径，视为架构违规，先拆分/解释再验收。
3. 核心代码变更必须独立 PR 或独立提交组，不与模块业务功能混在一个大 PR；核心变更先建立稳定契约和回归测试。
4. 新模块不得通过直接修改 Auth/Gateway/Framework/全局 Auth UI 来解决集成问题。先寻找现有扩展点；没有扩展点时，建立一次平台级兼容扩展点。
5. 不允许“顺手重构”核心登录或认证流程。无核心需求的重构不得与模块功能同批提交。
6. 核心接口需具备兼容策略：新增字段默认兼容、错误码不静默改义、JWT claim/Cookie 名称和生命周期不可由模块私自变化。
7. 每次模块开发必须更新 feature contract 和变更记录；若 core_impact=NONE/METADATA_ONLY，必须引用可复用的核心证据，不得触发整套核心 E2E。
8. 如果核心 E2E 因环境/fixture 失败，先判断是核心回归、模块 fixture 耦合还是环境故障；不允许通过修改核心登录逻辑来“修复”一个模块专用 fixture。

## 7. 变更文件初始保护清单（需源码盘点补全）

Backend 高保护路径：
- `onevue-auth/**`
- `onevue-gateway/**`
- `onevue-framework/**` 中 Security、TenantContext、认证过滤器、统一身份上下文与全局异常核心部分
- `onevue-system/**` 中用户、租户、角色、权限、菜单授权 evaluator 与公共安全策略
- 根 `pom.xml`、Spring Security/Gateway 依赖与公共安全配置（按实际 diff 判断影响，不自动等同 CORE_SECURITY）

Frontend 高保护路径（React 正式管理端）：
- 登录页、auth/session store 与 bootstrap；
- 全局 API client/interceptors、token/session/CSRF 刷新；
- App root、auth route guard、permission guard、dynamic menu loader；
- 全局 MFA/step-up gate。

以上是路径模式，不是最终 CODEOWNERS glob。必须在读取实际源码路径后建立完整文件清单，避免把模块目录误判为核心。

## 8. 当前源码事实与待核验项

已从当前 Backend README 确认：
- `onevue-gateway` 承担统一入口、Cookie/Bearer、内部 JWT 注入、CSRF、MFA gate、路由与错误出口；
- `onevue-auth` 承担登录、租户、BFF session、TOTP、恢复码、限流和认证审计；
- `onevue-framework` 承担 WebFlux security、tenant context、异常、国际化和过滤器；
- `onevue-system` 承担用户/角色/权限/菜单等平台目录；
- `onevue-ai-core` 是共享 AI runtime，不是平台登录核心；AI Chat/Studio/Dev 是独立业务模块。

已从 Backend 租户设计确认：
- 登录时校验用户密码、租户启用状态、用户租户成员关系；
- JWT 携带本次登录 tenantId、memberRole、platformAdmin、roles、permissions；
- TenantContext 从可信 JWT 建立，普通租户用户携带跨租户头返回 403；
- tenant context 缺失 fail-closed；租户业务 SQL 必须带 tenant_id。

已从 Ops 验收规则确认：
- 已存在 feature_key + suite_key 的 REUSE/TARGETED/FULL 机制；
- 已有公共能力证据复用与按变更范围选择验收的原则；
- 本规范进一步补充“核心业务冻结”和明确的 core impact 分类，不能替代本地 Runner 精确 SHA 证据要求。

待完成源码核验：
- 精确列出 Backend Security filter/config、TenantContext、RBAC evaluator、Auth Controller/Service 和数据库迁移文件；
- 精确列出 React auth store、session bootstrap、Axios interceptors、router guard、menu loader 的实际路径；
- 对照当前 Vben 候选端，确认是否复用相同平台认证契约；
- 对照 Ops `agentctl` 的路径分类和 suite selector，将本规范落实为自动 diff gate，当前不宣称已自动阻止核心改动。

## 9. 新模块开发模板（必须写入 PR）

```yaml
feature_key: module.example-feature
core_impact: NONE # NONE | METADATA_ONLY | SHARED_CONTRACT | CORE_SECURITY
core_domains_touched: []
public_contract_changed: false
extension_points:
  - backend.module-api
  - platform.permission-resource
required_suites:
  - backend.compile-unit
  - frontend.e2e-feature
reused_core_evidence:
  - feature_key: auth.login
    suite_key: auth.core-session-e2e
    evidence_id: "<exact historical local evidence id>"
    reuse_reason: "认证实现、会话契约、Cookie/CSRF/MFA 与登录 fixture 未变化"
```

没有精确历史证据 ID 时，标记 `NOT_VERIFIED`，不能虚构复用 PASS。

## 10. 落地阶段

1. **冻结基线**：确认第 2 节核心域和公开契约；禁止模块 PR 顺带修改核心。
2. **源码盘点**：生成 backend/frontend 的精确受保护文件清单和调用依赖图。
3. **扩展点标准化**：Gateway route、Permission/Menu resource、Frontend route registration、Module API context、独立 migration。
4. **自动门禁**：Ops 根据 changed paths 自动计算 core_impact 与 required suites；核心路径命中时要求显式批准与核心验收；MODULE_ONLY 不调度核心 E2E。
5. **证据去重**：为稳定核心建立 suite_key 与 exact evidence baseline；模块 PR 只引用证据并运行增量测试。
6. **逐模块迁移**：AI Studio、AI Dev、AI Chat、BPM、File 等按同一扩展契约接入，不再各自修改登录流程。

完成源码盘点和 Ops 自动门禁前，本规范状态保持 PROPOSED_BASELINE；它是架构决策草案，不代表代码已强制执行。


## 11. 已核对的第一版源码路径（2026-12-07）

以下路径来自 Backend/Admin `main` 的递归 Git tree，并抽查了关键实现文件。Ops 机器可读清单位于 `onevue-ops/config/core-impact-manifest.json`。

### Backend 核心认证与安全
- Auth：`onevue-auth/src/main/**`（包括 `config/SecurityConfig.java`、`controller/AuthController.java`、`controller/BffSessionController.java`、`controller/BffMfaController.java`、`bff/BffSessionService.java`、`session/**`、`mfa/**`、`service/TokenService.java`）。
- Gateway：`onevue-gateway/src/main/java/com/onevue/gateway/authentication/**`、`config/SecurityConfig.java`、`config/OneVueJwtValidators.java`、`context/ContextInitFilter.java`、`filter/AuthVersionFilter.java`、`filter/CsrfWebFilter.java`。
- Framework：`onevue-framework/src/main/java/com/onevue/framework/context/**`、`filter/**`（含 `TenantContext.java`、`SecurityUtils.java`、`SecurityVerifyFilter.java`）。
- System tenant boundary：`onevue-system/src/main/java/com/onevue/system/tenant/**`（含 `TenantContextWebFilter.java`）。
- Shared authorization data/contracts：`onevue-common/onevue-common-database/src/main/java/com/onevue/database/entity/{OnevueUserTenant,OnevueTenant,OnevueUser,OnevueRole,OnevuePermission,OnevueMenu}.java` 及对应 tenant/role/permission repository 与 service。

### Admin 核心壳与认证客户端
- `src/App.tsx`：BFF session bootstrap、refresh、logout、MFA gate 分流和全局认证态。
- `src/api/{auth,authMode,bff,http,session,token}.ts`：认证 API、认证模式、BFF、全局请求客户端、租户会话与 Token。
- `src/components/MfaGate.tsx`、`src/pages/Login/**`。
- `src/pages/admin/AdminApp.tsx`：已登录管理端壳、菜单/页面装载与授权相关流程。

### 必须避免的误判
- `onevue-system` 是混合平台模块，不能把整个模块目录都标为核心；仅身份/租户/角色/权限/菜单授权的实际实现路径属于核心。
- `onevue-ai-core` 是 AI runtime shared contract，不是平台登录核心；它的变化通常归类 SHARED_CONTRACT，而不是 CORE_SECURITY。
- Admin 的 `src/App.tsx` 当前同时包含认证 bootstrap 与主题壳，按文件粒度会有一定误报。后续应拆出稳定的 `AuthSessionProvider` / `PlatformShell`，或通过 diff hunk / suite dependency 降低纯主题变更误报；在此之前宁可保守判定，不得漏掉认证回归。
- 菜单/权限 seed 属于 METADATA_ONLY 的前提是没有同时修改 RBAC evaluator、TenantContext 或全局权限守卫；同一 PR 同时命中核心安全路径时必须提升为 CORE_SECURITY。


## 12. 核心变更方案先行与自动验收规划（2026-12-07）

### 12.1 核心业务允许修改，但必须先完成方案评审

核心业务并非永久冻结。确需修复安全缺陷、满足平台级需求、演进公共契约或解决兼容性问题时，可以修改；但不得先改代码、后补理由。实施前必须提交完整方案，至少包括：

1. 现状问题、业务/安全目标和可观察的目标行为；
2. 精确到仓库、文件、类/函数、API、表结构/迁移和调用链的变更范围；
3. 对 Login/Auth、JWT、BFF Session、Cookie/CSRF、MFA、TenantContext、RBAC、菜单授权和旧客户端兼容性的逐项影响；
4. 至少一个可行替代方案、推荐方案、取舍理由及不采用方案的原因；
5. 数据迁移、向前兼容、灰度/发布顺序、回滚步骤和故障处理；
6. 分层测试矩阵：单元、Repository/数据库、API security、租户隔离、前端认证客户端、登录/MFA E2E、受影响模块消费者；
7. 每项验收的精确命令、环境、退出码、日志/产物位置、证据 SHA、阻塞条件和退出标准。

评审确认方案后再实施。若实施中发现范围、调用链或数据影响超出方案，暂停该核心变更并更新方案；不影响的模块工作继续推进。不能把路径命中直接解释为禁止修改，也不能把“新模块”直接视为不会影响核心。

### 12.2 Ops suite planner 当前实现状态

Ops PR #115 新增 `core_suite_planner.py`，并由 `agentctl verify` 生成 `coreSuitePlan`，纳入验收 receipt/cache key。当前规划策略：

- `NONE`：模块-only 不要求核心登录 E2E；只有调用方提供并独立验证 SHA、suite identity、环境/配置指纹和有效期时才允许标记 REUSED。
- `METADATA_ONLY`：要求菜单/权限元数据验证；若授权语义变化，必须升级影响级别。
- `SHARED_CONTRACT`：按 backend/admin 受影响范围规划契约提供方和消费者验证。
- `CORE_SECURITY`：按 Auth、Gateway、Framework、Tenant/RBAC、Admin auth client 路径规划回归；共享用户/租户/角色/权限实体同时要求 tenant/RBAC suite 与消费者验证。
- 未映射路径或需要人工确认的情况会作为 `REVIEW_REQUIRED / NOT_RUN` 阻止 PASS。
- 规划器只输出 required/reusable/NOT_RUN，不执行测试；尚未建立安全的实际 suite dispatcher。任何 required suite 未执行时不能计为 PASS；有副作用的 security-smoke/MFA workflow 不自动触发。

### 12.3 最新实现提交与验收边界

- Ops 分支：`feat/core-impact-diff-gate-20261207`，相对 Ops main `4e9a68bcb3e12cef02290cc7c2244bedaa809429`，最新已核对 compare 为 18 ahead / 0 behind（以 PR 最新 HEAD 再复核为准）。
- 本轮修复 planner 的 NONE 分支空 `else` 语法问题，并补充 common-database 身份/租户/角色/权限实体的 tenant/RBAC suite 映射。
- 新增测试覆盖 module-only、有效证据复用、metadata-only、shared provider/consumer、Backend Auth、Admin auth E2E 凭据门禁、common permission entity→tenant/RBAC、未知映射和路径安全。
- GitHub Actions exact SHA 曾多次返回四个 Job FAILURE，但 steps/logs 均缺失；归类 `INFRASTRUCTURE_EVIDENCE_MISSING`，不能据此判定源码失败或 PASS。最新修复 SHA 的 CI 尚未有可用结果；本地 compile/unittest/Local Runner 均 NOT_RUN。
- PR #115 和本文档 PR #13 保持 Draft；没有修改产品核心登录源码，没有触发 E2E、MCP Invoke、Worker Apply、TEST_EXECUTION 或 Production Apply。


### 12.4 PR 分支收敛（2026-12-07）

- Ops 原 PR #115 已关闭（未合并）；其核心分类与初版 planner 已在 Ops main 中，剩余 RBAC suite 映射增量迁移到 PR #116，避免继续使用落后分支。
- 当前增量 PR：`onevue-ops#116`，链接：https://github.com/jake1012wj/onevue-ops/pull/116；base `85caa87286b1f440cda156e2539d5cd29b7d3187`，head `0703a69aa8e14406124b65fa78511a00e27218f0`，2 ahead / 0 behind。
- PR #116 exact-HEAD Run #1408 的四个 Job 均缺少 steps/logs，归类 `INFRASTRUCTURE_EVIDENCE_MISSING`；本地 compile/unittest/Local Runner 仍 NOT_RUN。
- 本文档 PR #13 当前分支相对 code-history main：5 ahead / 0 behind；文档新增核心变更方案先行及 suite planner 当前状态。


### 12.5 核心安全套件映射补强（2026-12-07）

Ops PR #116 的最新规划细化：
- Backend Auth：Auth 模块测试、受影响消费者测试、核心认证 E2E。
- Gateway Security：Gateway security 测试、核心认证 E2E。
- Framework TenantContext：上下文测试、tenant-isolation E2E。
- System tenant/RBAC：tenant-RBAC 测试、tenant-isolation E2E。
- common-database 的用户/租户/角色/权限实体及对应 repository/service：共享契约、受影响消费者、tenant-RBAC suites。
- Admin auth client：核心认证 E2E；所有 E2E suite 缺凭据时明确 NOT_RUN。

最新 Ops PR #116 HEAD：`9873d441203ce4abd04189238d75d28dd2c23f58`，4 ahead / 0 behind，2 files changed。该 HEAD 尚未观察到 CI Run；本地 compile/unittest/Local Runner NOT_RUN。PR 保持 Draft。


最新映射再次补强：common-database 用户/租户/角色/权限实体变更同时要求 tenant-RBAC 与 tenant-isolation E2E；Backend Auth/Gateway 变更要求 core-auth E2E；Framework/System tenant 边界要求 tenant-isolation E2E。缺少 E2E 凭据时必须 NOT_RUN。Ops #116 当前 HEAD：`4b73244ed85059716a21c24ebd0237294ebdf090`，6 ahead / 0 behind，exact-head CI 尚未出现，本地 compile/unittest/Local Runner NOT_RUN。


### 12.6 精确路径映射与混合模块误触发修正（2026-12-07）

复核发现初版 `core_suite_planner.py` 在全局影响级别为 CORE_SECURITY 时，按宽泛目录前缀为同 PR 中所有 Gateway、Framework、System 文件安排核心套件。对于混合模块仓库，这会让无关变更产生不必要的核心验收。

Ops PR #116 已收紧为与 manifest 对齐的路径：
- Gateway：仅 authentication 目录和 manifest 列出的 SecurityConfig、JWT validators、ContextInitFilter、AuthVersionFilter、CsrfWebFilter 触发 gateway security + core-auth E2E。
- Framework：仅 framework/context 与 framework/filter 路径触发 context + tenant-isolation suites。
- System：仅 `onevue-system/.../com/onevue/system/tenant/**` 触发 tenant-RBAC + tenant-isolation suites；同 PR 中 AI Dev 等其他 system 功能路径不触发租户套件。
- 新增混合变更测试：Auth + AI Dev system 路径不误触发 tenant suites；Auth + Gateway health 路径不误触发 Gateway security suite；真实 tenant 路径必须触发租户套件。

Ops PR #116 当前 HEAD：`acd99f5f9bc2d05636f52a12049064aeec272cdb`，8 ahead / 0 behind，2 files changed。exact-HEAD Run #1414 / ID `47767126721` 四个 Job 均 FAILURE，但 steps=null；逐个下载 Job logs 均返回 BlobNotFound。归类 `INFRASTRUCTURE_EVIDENCE_MISSING`，不是可归因的源码失败或 PASS。本地 Python compile/unittest/Local Runner 仍 NOT_RUN。

同时修正文档索引与统一验收规则：核心业务不是永久冻结；模块变更默认使用扩展点，确需改变核心行为时必须完整方案先行并经评审。PR #13 标题更新为“govern core business changes and module boundaries”，当前文档分支 11 ahead / 0 behind。


### 12.7 证据复用字段与 Admin 精确路径映射补强（2026-12-07）

- 核心认证 E2E 的 REUSE 不再只接受 `valid=true + sha`。现在要求调用方显式提供 `verified=true`、`suite_key=core-auth-e2e`、40 位 SHA、`freshness=FRESH`、非空 environment fingerprint 和 config fingerprint；不完整证据不进入 reusable 列表。
- Admin auth suites 仅由 manifest 明确列出的 App/session/auth/BFF/token/MFA/Login/AdminApp 路径触发；普通 AI Studio 页面在同一 PR 另有 Backend Auth 改动时，也不会误触发 Admin core-auth UI suite。
- 新增单测覆盖不完整 REUSE 证据拒绝，以及 Backend Auth + Admin AI Studio 页面混合变更不误触发 Admin core-auth build/E2E。
- Ops PR #116 当前 HEAD：`d526d17cf1f7cf2de0c7590624f0f6bd1f68d21d`，12 ahead / 0 behind，2 files changed；该 exact SHA 尚未观察到 CI run。前一 SHA Run #1414 日志 BlobNotFound，归类 `INFRASTRUCTURE_EVIDENCE_MISSING`。本地 compile/unittest/Local Runner NOT_RUN。


### 12.8 Suite planner 改为消费分类器命中路径（2026-12-07）

发现只按全局 impact + PR 全量 changed_paths 规划仍会误报：混合 PR 中普通 AI Dev 页面会被当成 CORE_SECURITY 未映射路径，即使 Tenant 路径前缀已收紧也会产生 REVIEW_REQUIRED。现已改为：

- `agentctl verify` 从 Backend/Admin 分类结果的 `all_matches` 提取分级命中路径，按 `CORE_SECURITY`、`SHARED_CONTRACT`、`METADATA_ONLY` 传给 planner。
- planner 仅对分类器命中的路径安排对应 suites；同一 PR 同时命中核心安全和共享契约时，两组测试都会安排；未命中的普通模块文件不会触发核心套件或 REVIEW_REQUIRED。
- 对 impact path 做 changed_paths 子集校验，并校验最高命中等级与 overall core impact 一致；不一致、伪造路径或非 NONE 但没有命中路径均 fail-closed。
- 新增混合变更测试：Auth + AI Dev system path、Auth + Gateway health path、Auth + Admin AI Studio page 不误触发无关 suites；Auth + shared contract 同时规划两类 suites；分类路径不属于 diff 或 overall impact 不一致时拒绝。

Ops PR #116 最新实现涉及 `agentctl`、`core_suite_planner.py`、`tests/test_core_suite_planner.py`。最新 HEAD 以 PR 实时查询为准；该轮新增逻辑的 compile/unit CI 和 Local Runner 尚未取得可用证据。此前 exact-head Run #1418 四个 Job 均缺少 steps，逐个下载日志返回 BlobNotFound，归类 `INFRASTRUCTURE_EVIDENCE_MISSING`。本地 compile/unittest/Local Runner NOT_RUN。


### 12.9 所有规划套件必须显式标记 NOT_RUN（2026-12-07）

复核发现此前 planner 只对缺少凭据的 E2E suite 生成 NOT_RUN；普通单测、构建、共享契约测试虽然列在 required_suites 中，却没有逐项 execution status，容易让消费方把“已规划”误读成“已执行”。

现已调整为：required_suites 中每一个 suite 都必须在 not_run_suites 中有对应记录，状态为 NOT_RUN。若 E2E 凭据缺失，原因明确列出缺失的环境变量；即使凭据齐全，只要 dispatcher 尚未真正执行，仍标记“planned but not executed”。只有未来 dispatcher 返回可审计的实际执行 receipt，才能从 NOT_RUN 转为真实执行状态。

新增单测覆盖：
- 所有 required suites 与 NOT_RUN suites 一一对应；
- E2E 凭据齐全也不会被误判为已执行；
- 尚无 dispatcher 时每项都明确说明未执行。

Ops PR #116 新增提交：`0bc963fde3c79fffc94e61c2e6277fa9d36584f4`、`deea840fe524d2fae9be1e10557d520d12561086`。最新分支比较 19 ahead / 0 behind，3 files changed。新 HEAD 尚未出现可用 CI run；本地 compile/unittest/Local Runner NOT_RUN。此前 CI 多次在 steps 初始化前失败且日志 BlobNotFound，仍归类 `INFRASTRUCTURE_EVIDENCE_MISSING`。


### 12.10 验收摘要不得重复列出同一套件（2026-12-07）

复核 `agentctl verify` 时发现：此前先遍历 `required_suites` 添加 NOT_RUN 摘要，又遍历 `not_run_suites` 再添加一次，导致同一套件在 skipped 输出中重复两次。虽然仍不能误报 PASS，但会污染验收摘要、增加噪声并影响下游消费。

现新增 `core_suite_skip_reasons()`：
- 校验 required/not_run/review 三组字段存在且类型正确；
- 每个 required suite 必须且只能对应一个 NOT_RUN 条目；
- 拒绝重复 NOT_RUN、缺失状态、非 NOT_RUN 状态和空 reason；
- 按 required 顺序只输出一次每个套件的 NOT_RUN，再追加 REVIEW_REQUIRED；
- `agentctl verify` 统一调用该函数，畸形计划 fail-closed。

新增测试验证输出一一对应且不重复，以及缺少/重复 NOT_RUN 时拒绝生成摘要。

Ops PR #116 最新提交序列：`c74378ff5e6fbe7e5737feb59c70522cc0c8fd2c`、`1739c57554126ec875045b913e56ea3231883704`、`1f2d370be302f34c4609cc6485ba7fd64be44709`。最新 compare 22 ahead / 0 behind，3 files changed，规划器测试源码 22 项。

Exact-head Run #1428 / `47769084313` 四个 Job 再次在无 steps/logs 的状态下 FAILURE。对 Compile Python Sources Job 发起单 Job rerun 后，重新查询仍显示四个 Job FAILURE 且 `steps=null`、`logs_url=null`；Python Unit Tests 的单独 rerun 请求因该 run 已处于 running 被 GitHub 403 拒绝。该现象进一步支持 GitHub Actions job evidence unavailable，仍不能定位源码故障。Local compile/unittest/Local Runner NOT_RUN。


### 12.11 修复 suite planner 返回值被函数插入位置截断（2026-12-07）

复核 Ops PR #116 最新源码时发现一次真实的 Python 控制流回归：新增 `core_suite_skip_reasons()` 时，`plan_core_suites()` 原有的最终 `return` 块被放置在新函数定义之后，导致 planner 执行完套件规划后隐式返回 `None`。这会让调用方在读取 `required_suites` 等字段时失败，属于源码缺陷，而不是 CI 日志基础设施问题。

修复：
- 将完整 plan mapping 的 return 块恢复到 `plan_core_suites()` 函数体内，放在 `core_suite_skip_reasons()` 定义之前。
- 新增 `test_planner_returns_complete_plan_mapping`，明确断言返回值为 dict，包含 core impact、required/not-run suites 和 dispatch status。
- 现有用例已覆盖多种路径映射、NOT_RUN、摘要唯一性和 fail-closed 行为；测试方法源码数量为 23，尚未执行。

修复后 Ops PR #116 HEAD：`3fd8bb9b54ac98d6e8eb0fd43a70f17c038c0dc7`，相对 main 24 ahead / 0 behind，3 files changed。Exact-head Run #1430 / `47770128956` 四个 Job 再次 FAILURE，均无 steps/logs。此结果仍不能说明修复后测试通过，也不能定位其他源码错误；本地 compile/unittest/Local Runner 仍 NOT_RUN。必须取得可读日志或在本地 Runner 对该精确 SHA 执行验证后再判断。


### 12.12 将 planner 返回契约回归测试迁移到 main 基线上的独立 PR（2026-12-07）

后续刷新发现 Ops main 已前进到 `53c48e0f0d4822175e9c1de72ee404a7a5a42b40`，提交信息为 `fix(acceptance): require tenant RBAC suites for identity changes (#116)`。main 已包含 suite planner 与 NOT_RUN 摘要校验实现，planner 返回映射位于 `plan_core_suites()` 函数体内；main 上已有 22 项 planner 测试，但缺少专门断言完整返回对象的回归测试。

因此不再把旧的 24-ahead 分支当作可直接合并目标。新增独立 Draft PR #117，从最新 main 派生，只增加 `test_planner_returns_complete_plan_mapping`，不重复改生产代码：
- PR: https://github.com/jake1012wj/onevue-ops/pull/117
- Base: `53c48e0f0d4822175e9c1de72ee404a7a5a42b40`
- Head: `cfea3a6fa88369472cde88bfaa331f3f3a57527b`
- Compare: 1 ahead / 0 behind；1 file changed；23 项测试方法源码。
- Exact-head CI 尚未出现；本地 compile/unittest/Local Runner NOT_RUN。

Ops #116 的 GitHub PR 状态曾出现 closed/unmerged 与 main 已含对应提交的状态不一致；不要据 PR state 单字段判断是否进入主线，应以 main exact SHA 和文件内容为准。旧分支上的额外 return 修复不再作为新的生产代码变更重复移植；新 PR #117 只补返回值回归测试。PR #117 保持 Draft，未合并。


### 12.13 Backend PostgreSQL suite coverage gate 缺失两项 AI Dev 测试（2026-12-07）

Backend main exact SHA `f039583faf0e33b566a2cb4774c2c142c728b612` 的 Run #9011 / `47765102131` 中，PostgreSQL integration job 日志可读，明确执行：
`python3 scripts/acceptance/check_postgres_suite_coverage.py --strict`

结果：
- Java 测试源码目录 16 个、Java 测试类 465 个、PostgreSQL 测试类 25 个、CI 显式声明测试类 48 个。
- 缺失声明：`McpToolDiscoveryAuthorizationPostgresIT`、`PluginRegistryUpdatePostgresIT`。
- `SUITE_COVERAGE=GAP`，exit code 1；数据库服务启动和后续 PostgreSQL suites 均跳过。
- 这两项源码实际存在于 `onevue-ai-dev/src/test/java/com/onevue/ai/dev/mcp/` 与 `.../plugin/`，均带 `@Tag("integration")`。
- 日志后段的 diagnostics artifact 上传失败属于独立的 GitHub Actions storage quota 问题，不是 coverage gate 失败的原因。

修复：Backend Draft PR #1461 将两个测试类追加到现有 AI Dev MCP/Plugin/Vector registry Maven `-Dtest` 列表；只改 workflow，不改产品代码。
- Base: `f039583faf0e33b566a2cb4774c2c142c728b612`
- Head: `654a22ec56f0e93f33dc07e4f1232f90b6a8c282`
- Compare: 1 ahead / 0 behind；1 file changed。
- Exact-head Run #9012 / `47771148163` 已创建并排队；coverage gate 和 PostgreSQL suites 尚未执行完，当前 NOT_RUN。
- Local Maven / Local Runner NOT_RUN；不得把旧 SHA Run #9011 结果转移到新 SHA。

这类失败应先修复显式 suite 清单与实际 PostgreSQL 测试源码的映射，再执行 DB 集成测试；不要因为 gate 阻断就跳过或删除真实测试。
