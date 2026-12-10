# OneVue 框架全流程开发手册

- 文档状态：架构与研发流程基线（持续按源码和运行环境校准）
- 更新日期：2026-12-10
- 权威边界：本手册描述跨仓库流程；具体模块实现以各仓库精确提交、源码、数据库迁移和运行时配置为准。
- 适用仓库：`onevue-webflux`、`onevue-admin`、`onevue-ops`、`onevue-code-history`；候选前端单独标记，不混入正式运行链路。

## 1. 系统全景与职责边界

OneVue 采用“前端呈现、网关统一入口、认证建立可信身份、业务模块执行授权与业务规则、数据层持久化、运维仓库负责部署和验收、Code History 保存契约与证据”的协作结构。

| 层次 | 仓库/模块 | 主要职责 | 禁止越界 |
|---|---|---|---|
| 管理端 | `onevue-admin` | 登录交互、动态菜单、路由、页面、表单表格、国际化、API 调用 | 前端隐藏按钮不等于后端授权；业务页不得自建登录/Token 生命周期 |
| 统一入口 | `onevue-gateway` | 路由、认证凭据提取、内部身份透传、CSRF/MFA 门禁、统一错误出口 | 业务模块不得绕过网关信任客户端身份 |
| 身份认证 | `onevue-auth` | 登录、租户选择、JWT/BFF 会话、MFA、OAuth、限流、审计、会话撤销 | 模块会话不得混同平台登录会话 |
| 运行时基础 | `onevue-framework`、`onevue-common-*` | WebFlux/R2DBC、可信上下文、统一响应/异常、数据库与文件基础契约 | 不把业务规则和业务 Repository 堆入公共模块 |
| 平台目录 | `onevue-system` | 用户、租户、成员关系、角色、权限、菜单、配置、数据范围等 | 新模块追加资源，不复制或改写核心授权引擎 |
| 业务模块 | File、BPM、CMS、消息、AI 等 | 独立业务 API、数据模型、状态机和页面 | 只能消费可信身份与租户上下文 |
| AI 平台 | `ai-core/config/chat/studio/dev` | 共享模型协议与 Provider，分别承载配置、对话、媒体创作、软件开发 | Chat、Studio、Dev 业务隔离；Studio 不依赖 Dev 业务实现 |
| 运维与验收 | `onevue-ops` | 本地 Runner、环境编排、证据采集、受控交付 | 远端 CI 不替代本地验收；不伪造执行结果 |
| 工程知识 | `onevue-code-history` | 功能契约、架构规则、变更流水、重复问题和验收证据 | 文档不能覆盖当前源码事实 |

模块清单和已知依赖详见 [后端模块地图](../code/architecture/backend-module-map.md) 与 [模块功能总清单](module-inventory.md)。模块盘点状态不等于全部功能已经验收。

## 2. 一次请求的端到端生命周期

### 2.1 浏览器启动与登录

1. 浏览器加载管理端应用壳，读取产品主题和语言设置。
2. 登录页先获取可选租户；用户选择租户后提交认证请求。
3. Auth 校验账号凭据、租户状态和用户-租户成员关系。
4. 根据认证模式建立会话：传统 Bearer 模式由客户端按现有契约携带访问令牌；BFF 模式使用 HttpOnly Cookie，写请求按 CSRF 契约携带令牌。
5. MFA 未完成时进入验证门禁；不得提前开放受保护业务页面。
6. 前端恢复会话并请求当前用户、租户、角色、权限和菜单。

注意：不同环境/分支的端口、profile 和认证模式可能不同，必须读取当前仓库配置和部署环境，不得把历史端口或演示账号当成生产配置。

### 2.2 菜单、路由与按钮

1. 服务端菜单与授权结果是导航来源；前端 route registry 负责将稳定 route key 映射到页面组件。
2. 菜单、route key、i18n key、组件、permission code 是不同概念，变更时分别核对。
3. 页面/按钮权限只控制交互可见性和体验，不能构成安全边界。
4. 用户直接输入 URL、修改 hash 或构造请求时，后端仍须独立执行 API 授权。
5. 新功能应登记稳定 `feature_key`，并在功能目录中关联菜单、页面、API、数据对象、权限动作和验收套件。

### 2.3 API 请求与可信上下文

1. 浏览器通过同源代理或部署入口请求 Gateway。
2. Gateway 根据路由规则识别目标服务，校验 Cookie/Bearer、签名、CSRF/MFA 等适用策略。
3. Gateway 从可信凭据构造内部身份上下文；客户端传入的 tenant、role、user 等字段不得直接作为可信身份。
4. WebFlux 运行链建立 Reactor Context/Tenant Context，并沿响应式链传播。
5. Controller 执行输入校验、权限校验和业务编排；Service 执行业务规则；Repository 访问数据库。
6. 数据查询必须同时考虑租户边界、用户数据范围、业务归属和字段权限。缺少可信上下文时按安全策略拒绝，不得静默放宽。
7. 统一响应与异常层返回标准 envelope、错误码和 traceId；敏感数据不得进入普通日志。

### 2.4 持久化、事务与异步任务

- 数据库结构通过版本化迁移演进；禁止修改已发布历史迁移来掩盖差异。
- 同一业务事务中的状态变更、授权版本、Outbox 事件等必须证明原子边界；仅存在 Outbox 表或启用 Worker 不代表端到端可靠。
- 幂等、唯一约束、锁、CAS、租约和 fencing token 各自有不同职责，不能用 Redis 租约替代数据库最终写入校验。
- 异步 Worker 必须具备租户/身份快照边界、任务状态机、重试上限、幂等键、超时/取消、审计和失败恢复。
- 文件、AI 媒体和代码执行等长任务必须隔离存储与执行环境，不允许阻塞普通 CRUD 请求线程。

## 3. 认证、授权与租户安全流程

### 3.1 认证链

认证责任归属 Auth，入口安全责任归属 Gateway，可信上下文与响应式传播责任归属 Framework。登录、刷新、登出、会话撤销、MFA 和 CSRF 是核心安全流程；业务模块不得自行复制这些流程。

### 3.2 授权链

目标执行链为：

`用户/租户身份 → 角色与授权关系 → 资源/动作 → API 执行点 → 数据对象范围 → 字段级约束 → 审计`

- 菜单是导航资源；页面/按钮是交互资源；API/Service 是服务端执行点；数据对象策略负责行级范围；字段策略负责字段可见/可写约束。
- 现有 RBAC 语义必须兼容；向 ABAC/策略模型演进采用影子决策、差异审计、灰度切换和回滚，不得直接替换线上授权结果。
- 多角色合并、GLOBAL/TENANT 角色、用户级数据范围、业务范围、字段权限和 Tenant 硬隔离必须分别定义语义并有参数化测试。
- AuthVersion、Outbox、Redis 版本缓存和 Gateway 校验必须构成可证明的撤权传播链；缓存缺失/不一致和 Redis 故障按既定 fail-closed/可用性契约处理。
- BFF 重新签发凭据前必须加载新鲜授权上下文，不能把旧缓存权限与新版本号拼接。

### 3.3 高风险变更门禁

登录、JWT、BFF 会话、Cookie/CSRF、MFA、Gateway Security Filter、TenantContext、RBAC evaluator 和全局前端认证客户端属于高保护核心。任何改动先声明 `core_impact`，再决定核心 E2E 是否 FULL；模块纯业务变更不得顺手重构登录链。

## 4. 数据模型与数据库演进

每个功能至少建立以下映射：业务对象 → 表/视图 → 主键与租户键 → 关联关系 → 唯一约束/索引 → 迁移脚本 → Repository → API DTO → 权限资源 → 数据范围。

迁移流程：

1. 明确新旧版本兼容窗口、数据规模和锁表风险。
2. 新增向后兼容迁移；必要时采用 expand-migrate-contract。
3. 在空库执行完整迁移，在代表性旧库执行升级。
4. 验证唯一约束、外键、租户复合约束、索引、默认值和历史数据。
5. 验证应用新旧版本在滚动期间的读写兼容。
6. 制定备份、回滚或前向修复方案；不可逆迁移必须显式审批。

业务表、Flowable 引擎表、Redis 状态、对象存储和向量数据库分别管理生命周期，不能因都属于“数据”而共用迁移策略。

## 5. 前后端功能开发流程

### 5.1 需求到功能契约

开发前先查功能目录、现有契约、重复问题和历史验收。新增/修改功能先补齐：

- 业务目标、角色与使用场景；
- 菜单、route key、页面和按钮；
- API 方法/路径/请求响应/错误码；
- 表结构、租户键、关联、索引和迁移；
- permission code、资源动作、数据范围和字段约束；
- 状态机、并发/幂等、异步任务和审计；
- 兼容性、回滚、验收 suite 与可复用历史证据。

### 5.2 后端实现

遵循 Controller/API → Application/Service → Domain/Policy → Repository/Adapter 的职责拆分（以模块实际结构为准）。响应式链不得阻塞；输入边界、租户条件、权限动作、事务、错误映射和日志脱敏必须在服务端落实。公共模块只抽取稳定、跨业务复用的契约。

### 5.3 前端实现

页面通过统一 API client 访问后端；菜单由服务端授权驱动，route registry 做映射。列表统一分页、排序白名单、空态/错误态和滚动行为。异步切换页面、模型、项目或会话时使用请求序号/取消/身份守卫，防止旧响应覆盖新状态。长时间推理请求单独设置超时，不放大全局 CRUD 超时。

### 5.4 API 与 Swagger

每个服务/模块应维护可访问的 OpenAPI/Swagger 契约，说明认证方式、请求/响应 Schema、错误码、分页、权限要求和示例。前端提供统一接口参照入口，区分服务地址与网关聚合入口。Swagger 可见不代表接口已授权；敏感环境须限制文档访问并隐藏密钥、内部地址和敏感示例。

## 6. AI 子系统工作流程

- AI Core：统一模型请求/响应/流式协议、Provider Port 和基础运行时。
- AI Config：维护 Provider、凭证、模型目录、MCP、插件、向量库、工具和 ComfyUI 等共享配置；密钥必须安全存储。
- AI Chat：负责对话、消息、会话偏好、工具调用和 SSE。
- AI Studio：负责图片/视频创作、ComfyUI 工作流、执行、版本和媒体资产。
- AI Dev：负责软件项目、需求分析、Agent、计划、代码任务、隔离 Worker、测试验收和交付。
- Provider 配置共享，但业务会话、资产、执行记录、任务状态和数据库边界不得互相耦合。
- 本地模型地址、模型发现、超时、上下文长度和健康检查均应显式配置；不得把某台机器地址硬编码为全局事实。
- Shell、文件写入、网络和 Git 写操作默认受限；开放执行能力必须有隔离、审批、审计和可回滚机制。

## 7. 构建、测试与验收全流程

### 7.1 开工检查

1. 刷新主线、候选分支、PR、Issue 和工作流状态。
2. 记录完整 40 位 base/head SHA、分支、ahead/behind 和文件差异。
3. 查阅功能契约、重复问题、最近同 feature/suite 证据。
4. 按变更文件建立 feature_key → suite_key 影响矩阵。
5. 多 PR 共享 suite 去重；Acceptance 修复与无关产品开发并行推进。

### 7.2 验收级别

- `REUSE`：依赖、契约、fixture、runner、环境均未变化；只能引用历史 SHA 证据，不得标为当前 SHA PASS。
- `TARGETED`：只执行受影响子集和最小复现，列出未执行项。
- `FULL`：认证授权、租户隔离、数据库迁移/事务、并发幂等、共享运行时或跨层链路变化时执行完整必需套件。

### 7.3 证据格式

每条证据至少包含：仓库、分支、完整 HEAD SHA、命令、执行环境/Runner 身份、开始/结束时间、退出码、测试总数/通过/失败/错误/跳过、失败摘要、日志路径和报告路径。

状态必须区分：
- `PASS`：命令真实执行且所有必需断言通过；
- `FAIL`：真实执行且存在失败；
- `NOT_RUN`：没有执行；
- `NOT_VERIFIED`：缺少足够证据；
- `STALE_FOR_CURRENT_HEAD`：证据对应旧 SHA；
- `CI_PENDING/CI_QUEUED`：远端工作流尚未完成。

远端 CI、代码静态审查、人工 Review、本地 Runner、真实数据库/Redis 集成测试分别记录，不能互相替代。失败先做最小复现，再按根因修复；共享 suite 不重复运行。

### 7.4 合并门禁

安全关键变更、数据库迁移、API/权限和跨服务链路未满足必需验收时保持 Draft。禁止因 CI 排队、历史 SHA PASS、代码看起来正确或文档已建立而宣称验收通过。

## 8. 发布、部署与运行维护

1. 从明确的主线 SHA 构建制品，记录版本、依赖和配置来源。
2. 环境变量与密钥由部署平台注入；仓库不提交真实凭证。
3. 先部署兼容性变更，再进行数据迁移和流量切换；滚动部署期间检查新旧版本兼容。
4. 健康检查覆盖服务就绪、数据库、Redis、Nacos/服务发现和关键依赖；健康检查不得泄露敏感信息。
5. 观察错误率、延迟、队列积压、连接池、Token/会话失败、租户拒绝、任务失败和资源消耗。
6. 回滚前确认数据库迁移是否可逆；不可逆时执行已审批的前向修复或备份恢复。
7. 事故处理记录时间线、影响范围、根因、修复 SHA、复验结果和防复发措施。

部署编排和实际命令以 Ops 仓库当前版本为准；本手册不把历史容器名、端口和环境变量默认值当成所有环境的保证。

## 9. 文档、GitHub 与代码注释中文规范

代码以外的维护者可读 GitHub 内容统一使用简体中文：仓库说明、Issue/PR 标题正文、评论、评审、分支备注、提交说明、发布说明、开发/架构/运维/验收文档。代码注释和文档注释默认中文。

保留代码标识符、路径、API、配置键、环境变量、命令、日志、标准缩写和第三方原文；引用英文原文时附中文说明。产品界面的英文 i18n 资源继续保留，不与 GitHub 协作语言混淆。

权威规则见 [中文协作规范](chinese-github-collaboration-standard.md)。历史内容按活跃优先、风险优先分批治理，不重写历史提交，不机械改写机器协议或第三方内容。

## 10. 文档体系与维护责任

| 文档 | 记录内容 | 更新时机 |
|---|---|---|
| `knowledge/function-catalog.md` | 全部功能与稳定 feature_key | 新增/删除/重构功能 |
| `features/<模块>/<功能>.md` | 页面、API、数据、权限、状态机和验收契约 | 功能设计/实现变更 |
| `code/architecture/*` | 模块边界、依赖方向和跨模块流程 | 架构/边界变化 |
| `code/backend/*`、`code/frontend/*` | 源码模块地图和关键实现说明 | 源码结构或实现变化 |
| `changes/<仓库>/*` | 精确 SHA、PR、文件、差异和验证证据 | 每次代码变更 |
| `history/YYYY-MM/YYYY-MM-DD.md` | 每日跨仓库推进流水 | 每个工作批次 |
| `knowledge/repeated-issues.md` | 重复问题根因与永久修复策略 | 同类问题再次出现 |
| `knowledge/unified-acceptance-rules.md` | suite 定义、去重、复验与证据规范 | 验收规则变化 |

文档状态采用 `INVENTORIED → CONTRACTED → SOURCE_RECONCILED → ACCEPTANCE_VERIFIED → COMPLETE`。每一步都必须有对应证据；不得因写完文档就将模块标记 COMPLETE。

## 11. 分阶段推进路线

1. **基线校准**：对照最新 main SHA、模块 POM、路由、数据库迁移、运行时菜单和部署配置更新模块地图。
2. **全功能闭环**：逐个 feature_key 补齐菜单/页面/按钮/API/表/权限/数据范围/Swagger 映射。
3. **核心安全链**：认证、授权、租户、AuthVersion、Outbox、BFF 与多实例 Gateway 做端到端验证。
4. **模块自治**：AI Chat/Studio/Dev 与 File/BPM/CMS 等模块按稳定契约独立演进。
5. **自动化验收**：Ops 本地 Runner、公共 suite 去重、真实 PostgreSQL/Redis、浏览器 E2E 和证据归档。
6. **发布治理**：兼容迁移、灰度、观测、回滚和事故复盘制度化。

当前未核实的运行时行为必须保留为待办，不以架构目标替代实现事实。每轮从最新验收状态开始，修复与开发并行推进。


## 12. 关键运行链路图与跨模块协作契约（2026-12-10 补充）

以下图示是代码审查和验收的导航，不替代具体服务的真实配置、源码与运行时证据。

### 12.1 浏览器请求与授权链

```mermaid
flowchart TD
  A[浏览器页面/操作] --> B[前端 API Client]
  B --> C[Gateway 路由与凭据校验]
  C --> D[Auth 身份/会话校验]
  D --> E[可信用户与租户上下文]
  E --> F[Controller 输入/动作校验]
  F --> G[Service 业务规则与授权]
  G --> H[Repository/事务]
  H --> I[(PostgreSQL/Redis/对象存储)]
  G --> J[统一响应/审计/Trace]
  J --> B
```

约束：客户端提交的 userId、tenantId、role、permission 仅是业务输入，不是可信身份；服务端必须从可信凭据/上下文解析身份。页面按钮隐藏不构成 API 授权。数据范围和字段权限必须在服务端执行路径中验证。

### 12.2 菜单、页面、按钮、API、数据权限映射

```mermaid
flowchart LR
  M[菜单/导航资源] --> R[稳定 route_key]
  R --> P[页面/交互资源]
  P --> A[按钮/动作]
  A --> E[API/Service 执行点]
  E --> D[数据对象/行范围]
  D --> F[字段级读写约束]
  E --> L[授权决策与审计]
```

每项能力必须用稳定 `feature_key` 串联：菜单与 route、页面/按钮、API、表/数据对象、权限动作、租户范围、字段约束、OpenAPI 文档、测试 `suite_key`。任一层尚未核实时标记为待核实，不得用菜单存在推断 API 安全已经完成。

### 12.3 认证、撤权与令牌续期

```mermaid
sequenceDiagram
  participant U as 用户端
  participant GW as Gateway
  participant AU as Auth
  participant DB as PostgreSQL
  participant RD as Redis
  U->>GW: 登录/续期请求
  GW->>AU: 校验入口凭据与路由
  AU->>DB: 加载用户、租户成员、角色、权限、authVersion
  AU->>RD: 单调推进授权版本投影
  RD-->>AU: 投影完成/失败
  AU-->>U: 签发访问凭据
  U->>GW: 携带访问凭据访问 API
  GW->>RD: 比较 JWT authVersion 与当前版本
  RD-->>GW: 匹配/缺失/不可用
  GW-->>U: 放行或按 fail-closed 契约拒绝
```

BFF 重签必须重新加载新鲜授权快照；不能把旧 Session roles/permissions 与新 authVersion 拼接。Outbox 事件必须与授权写事务建立可证明的原子关系，Worker 的真实运行、积压和重试也必须有运行证据。

### 12.4 功能从需求到生产的交付状态机

```mermaid
flowchart TD
  A[需求登记] --> B[feature_key 与功能契约]
  B --> C[菜单/API/数据/权限映射]
  C --> D[实现与代码评审]
  D --> E[受影响 suite 选择]
  E --> F{REUSE / TARGETED / FULL}
  F --> G[本地 Runner 与专项集成测试]
  G --> H[证据归档与缺陷修复]
  H --> I{必需门禁满足?}
  I -- 否 --> D
  I -- 是 --> J[合并/发布审批]
  J --> K[灰度/观测/回滚准备]
  K --> L[运行反馈与知识库更新]
```

每个状态转换都必须记录精确 SHA 和证据。文档完成不等于源码实现完成，CI 排队不等于测试通过，合并不等于生产部署完成。

### 12.5 Refresh Token 原子轮换专项边界

```mermaid
sequenceDiagram
  participant C as 移动客户端
  participant A as Auth Controller
  participant R as Redis 状态机
  participant S as AuthService
  participant T as TokenService
  C->>A: 旧 Refresh Token + idempotencyKey
  A->>R: Reserve(owner, fencing, lease)
  R-->>A: RESERVED / REPLAY / CONFLICT
  A->>S: 重新认证并加载当前授权
  S-->>A: 新鲜 AuthContext
  A->>R: 单调推进 authVersion
  A->>T: 签发新 Access/Refresh Token
  A->>R: Commit(新 token、设备索引、密文响应、消费旧 token)
  R-->>A: COMMITTED / FENCED / COLLISION
  A-->>C: 轮换响应
```

以上是目标协议，不代表 Controller 已接入。当前 PR #1601 只完成 Redis 状态机与密文基础；旧 Controller GET+DEL 仍在运行。新旧 Redis key schema 跨 Redis Cluster slot，不能在普通 Lua 脚本中假定可原子迁移。迁移前必须设计停写/排空旧写入者、扫描核验、TTL 保留、NX 写入、值校验、条件删除、残留检查和回滚窗口；不得采用“先读旧值、稍后删除”的无条件懒迁移，以免并发消费后复活旧 token。

## 13. 文档覆盖状态与待核验原则（2026-12-10）

- 本手册已覆盖系统分层、请求生命周期、认证授权、租户与数据权限、数据库演进、前后端开发、Swagger、AI 子系统、验收、发布运维、GitHub 中文规范与文档治理。
- 模块清单、菜单路由和功能目录属于盘点结果；必须逐项与当前 main 源码、Flyway、运行时数据库菜单/权限、API 文档和部署配置交叉核验。
- 状态统一使用：`INVENTORIED`、`CONTRACTED`、`SOURCE_RECONCILED`、`ACCEPTANCE_VERIFIED`、`COMPLETE`。缺少运行时或精确 SHA 证据不得跃迁。
- 后续每批按模块输出“菜单/页面/按钮/API/表/租户/数据范围/字段权限/Swagger/suite_key”覆盖矩阵；不重复运行未受影响且已有可靠证据的公共 suite。
