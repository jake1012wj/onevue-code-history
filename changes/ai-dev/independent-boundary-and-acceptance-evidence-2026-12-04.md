# AI Dev 独立服务、配置接口边界与验收证据核验（2026-12-04）

## 1. 核验范围与仓库证据

- 源仓库：`jake1012wj/onevue-webflux`
- 分支：`main`
- 模块：`onevue-ai-dev`、`onevue-ai-studio`、`onevue-system`
- 方式：Backend main 递归 Git Tree + 直接读取 raw Java、POM、YAML、SQL 和测试源码。
- Tree 中 `onevue-ai-dev/src/` 共 299 个文件：170 个 main Java 文件、125 个 test 文件及其余资源。
- AI Dev 源码按 acceptance、agent、config、mcp、plugin、project、provider、runtime、session、task、vector、worker、workflow、workspace 等包组织。

重要说明：文件数量和源码读取不代表所有 125 个测试已运行。运行验收仍为 NOT_RUN。

## 2. AI Dev 与 AI Studio 的模块物理边界

Backend 主线存在独立 Maven 模块：
- `onevue-ai-dev`：独立开发工作台服务，POM artifactId 为 `onevue-ai-dev`，依赖 `onevue-ai-core`、WebFlux、安全、common database、framework；没有依赖 `onevue-ai-studio`。
- `onevue-ai-studio`：独立 AI 图片/视频创作服务，POM artifactId 为 `onevue-ai-studio`，描述为图片/视频创作、模型管理、ComfyUI 与工作流执行；依赖 File 和 common file 等媒体能力。

`AiDevApplication`：
- 组件扫描限定 `com.onevue.ai.dev`。
- 排除 Boot 默认 R2DBC DataSource 和 JDBC DataSource 自动配置。
- 注释明确避免把 AI 创作中心 ComfyUI/生成任务组件装配进 AI Dev。
- 应用配置服务名 `onevue-ai-dev`、默认端口 8086，独立注册 Nacos。

`AiDevSecurityConfiguration`：
- 独立 WebFlux Security Chain。
- 仅 `/actuator/health`、`/actuator/info` permitAll，其余请求必须认证。
- 启用 Reactive Method Security。

结论：服务入口、Maven 模块和组件扫描边界已形成源码级分离证据；这不等于所有数据库迁移、菜单、配置 API、共享依赖均已彻底解耦。

## 3. AI Dev 租户上下文与安全边界

源码：`onevue-ai-dev/src/main/java/com/onevue/ai/dev/config/AiDevTenantContextWebFilter.java`

直接核验：
1. 从 Reactive Security Context 读取 Authentication，只处理已认证且 principal 为 LoginUser 的请求。
2. JWT tenantId 和 userId 缺失/无效时拒绝；tenantId=0 仅允许 platformAdmin。
3. 普通用户不能通过 `X-Tenant-Id` 切换租户。
4. Platform Admin 指定目标租户时，服务端查询租户记录并要求 status=1。
5. 将 tenantId、userId、platformAdmin、memberRole 写入 Reactor TenantContext。
6. 将 Authorization header 以请求上下文属性方式传递给后续服务。

待验收：需执行 WebFlux 集成测试，验证 Filter 顺序、JWT principal、平台管理员切租户、失效租户、并发请求上下文隔离；静态源码读取不能证明运行时传播通过。

## 4. AI Dev 任务 API 与工作流阶段

Controller：`onevue-ai-dev/src/main/java/com/onevue/ai/dev/task/TaskController.java`
根路径：`/ai-dev/v1`

| 方法 | 路径 | 权限 |
|---|---|---|
| GET | `/projects/{projectId}/sessions/{sessionId}/tasks` | `ai:dev:task:read` |
| POST | `/projects/{projectId}/sessions/{sessionId}/tasks` | `ai:dev:task:write` |
| POST | `/tasks/{taskId}/plan` | `ai:dev:task:write` |
| POST | `/tasks/{taskId}/requirements/analyze` | `ai:dev:task:write` |
| GET | `/tasks/{taskId}/requirements/analyses` | `ai:dev:task:read` |
| POST | `/tasks/{taskId}/requirements/analyses/{analysisId}/review` | `ai:dev:task:write` |
| POST | `/tasks/{taskId}/tests/design` | `ai:dev:task:write` |
| GET | `/tasks/{taskId}/tests/designs` | `ai:dev:task:read` |
| POST | `/tasks/{taskId}/tests/designs/{designId}/review` | `ai:dev:task:write` |
| POST | `/tasks/{taskId}/pause` | `ai:dev:task:write` |
| POST | `/tasks/{taskId}/cancel` | `ai:dev:task:write` |

任务域已经区分需求分析、测试设计、评审、暂停和取消，不是单一聊天接口。

## 5. AI Configuration / AI Dev 配置接口边界：发现一处耦合点

### MCP Server

Controller：`McpServerController`

同一个 Controller 同时映射：
- `/ai-dev/v1/mcp-servers`
- `/ai/v1/config/mcp-servers`

并同时接受 `ai:config:mcp:read/write` 和 `ai:dev:mcp:read/write` 两套权限。工具清单、grant、revoke、test-connection 也在该 Controller 下。

### Plugin Registry

Controller：`PluginRegistryController`

同一 Controller 同时映射：
- `/ai-dev/v1/plugins`
- `/ai/v1/config/plugins`

同时接受 `ai:config:plugin:read/write` 和 `ai:dev:plugin:read/write`。

### Vector Store

Controller：`VectorStoreController`

同一 Controller 同时映射：
- `/ai-dev/v1/vector-stores`
- `/ai/v1/config/vector-stores`

同时接受 `ai:config:vector:read/write` 和 `ai:dev:vector:read/write`。

### 当前结论

这是源码确认的 API/权限复用，不应把它误写成 AI Dev 和 AI Configuration 完全独立。它可能是共享配置能力的兼容路由，但从用户要求的边界来看，必须单独评估：
1. AI Configuration 是否应拥有独立 Controller/API owner；
2. AI Dev 是否仅通过稳定配置 ID/服务接口引用 MCP、Plugin、Vector Store；
3. AI Configuration 与 AI Dev 是否需要独立授权和生命周期；
4. 是否保留旧路径作为兼容 API，还是迁移后删除；
5. 两个模块是否分别维护 DTO、Service、测试和变更历史。

本轮不擅自拆 API，以免破坏兼容性；该项记录为架构待处理事项。

## 6. Worker 测试执行和验收证据闭环

Controller：
- `AiDevTestExecutionGrantController`：签发、审批、过期、撤销 grant，分别使用 issue/approve/expire/revoke 权限。
- `AiDevTestExecutionDispatchController`：dispatch 使用独立 `ai:dev:test-execution:grant:dispatch` 权限。
- `TaskAcceptanceEvidenceController`：只读查询任务验收证据，使用 `ai:dev:task:read`。

`AiDevTestExecutionResultVerifier` 源码职责：
- 只接受协议版本 2 和严格字段集合。
- 校验 runner 注册、runner profile、task/project/workspace/commit/profile 绑定。
- 校验 requestId/grantId、输出摘要、测试用例状态。
- 使用 HMAC-SHA256 和常量时间比较验证签名。
- 校验 PASS 必须 exitCode=0、testsRun>0、至少存在 PASS 测试用例且无 FAIL，且输出未截断。
- 校验失败 fail closed，不暴露报告或 secret 诊断。
- 该 verifier 不负责持久化、消费 grant 或更新任务状态；调用方必须完成可信绑定、原子 grant 消费和追加持久化。

`AcceptanceEvidenceEvaluator` 源码职责：
- 只消费调用方提供的可信持久化证据。
- 缺证据、重复证据、commit SHA 不一致、摘要缺失或来源不匹配都不会得到 PASS。
- 整体 verdict：任一 FAIL => FAIL；全部 PASS => PASS；否则 NOT_RUN。
- 需求级 runner test-case 评估要求由可信 verifier 生成 RunnerEvidence，并绑定已接受的当前 TEST_DESIGN。
- CODE_REVIEW 只能作为 advisory，不可自动转换成验收 PASS。

数据库迁移：
- V226：`ai_dev_task_acceptance_evidence` 仅允许 source_kind=CODE_REVIEW，status 固定 ADVISORY；有 tenant/task/review 外键、唯一来源约束、UPDATE/DELETE/TRUNCATE 防篡改触发器。
- V227：`ai_dev_task_test_execution_evidence` 持久化 runner 测试报告、snapshot、commit、grant/request ID、exit code、tests_run、摘要和报告；PASS/FAIL 与 exit_code/tests_run 有数据库 CHECK；UPDATE/DELETE/TRUNCATE 均拒绝。
- 需继续核验 V228/V229 grant 生命周期和 exact snapshot 绑定实现，不能只凭 V227 的外键推断 snapshot_version 已被数据库 FK 精确约束。

## 7. AI Dev 数据库迁移归属待处理

发现 AI Dev 的业务迁移文件目前位于：
`onevue-system/src/main/resources/db/migration/V201__ai_dev_workbench_navigation.sql` 至 V230 等。

同时 Java 服务实现位于独立的 `onevue-ai-dev` 模块，且 AI Dev 自己限定组件扫描并通过 common database/framework 引入连接配置。

这形成一个需要明确的数据库迁移所有权问题：
- AI Dev 业务表由哪个服务/模块负责迁移？
- System 模块是否仅承载平台菜单/权限迁移，还是也承担 AI Dev 业务 schema？
- AI Dev 业务 DDL 是否应迁移到 `onevue-ai-dev/src/main/resources/db/migration` 独立版本序列？
- 若仍由统一迁移服务执行，如何保证 AI Dev schema 的独立 owner、独立连接/权限、独立回滚和发布节奏？

目前只确认文件归属位置，尚未读取实际 Flyway 启动配置与部署迁移命令，故不直接认定迁移执行耦合或数据域违规。

## 8. 测试文件分布与验收状态

AI Dev Tree 中存在 125 个 test 文件，覆盖 acceptance、agent、config、mcp、plugin、project、provider、runtime、session、task、vector、worker、workflow、workspace 等包。示例：
- `AiDevTenantContextWebFilterTest`
- `McpServerControllerTest`
- `McpServerRegistryPostgresIT`
- `PluginRegistryControllerTest`
- `PluginRegistryPostgresIT`
- `VectorStoreControllerTest`
- `VectorStoreRegistryPostgresIT`
- `TaskPlanningServiceTest`
- `TaskPlanningPauseCancelPostgresIT`
- `TaskTestDesignReviewPostgresIT`
- `AcceptanceEvidenceEvaluatorTest`
- `AcceptanceAnalysisReceiptPostgresIT`

File 测试源码已读取并确认断言范围：
- `FileManagerControllerAuthzTest`：至少覆盖列表/下载/上传/编辑/删除/文件夹/标签权限分离、私有缓存 no-store、Range/If-Range、生成资产 tenant-scoped lookup、委托 token 和 CSP。
- `FileManagerRangeHttpContractTest`：6 类 HTTP 行为，包括 206、If-Range 匹配、416、If-Range 不匹配、HTTP 日期无 Last-Modified、weak ETag。
- `FileManagerServiceRangeTest`：10 类范围解析规则，包括 closed/open/suffix、大小写、超大数字防溢出、多范围/不支持单位、非法数字、空文件、416、强 ETag If-Range。
- `DictControllerTest`：4 个用例，覆盖展示字段、复制、租户类型备注与 protected 处理、重复类型码。
- `DictTreeValidatorTest`：4 个用例，覆盖根/已有父节点、自引用、缺失父节点、循环引用。

注意：上述只代表源码中的测试用例存在且已阅读，不代表测试运行通过。

## 9. 本轮验收矩阵

| 检查项 | 状态 | 证据 |
|---|---|---|
| AI Dev 模块 Tree 盘点 | PASS | 299 文件；170 main Java、125 test 文件 |
| AI Dev / AI Studio Maven 模块边界 | PASS | 两个独立 POM，AI Dev 未依赖 Studio |
| AI Dev 应用组件扫描/安全配置读取 | PASS | AiDevApplication、AiDevSecurityConfiguration |
| AI Dev TenantContext Filter 读取 | PASS | JWT、平台管理员切租户逻辑源码 |
| Task/MCP/Plugin/Vector API 权限提取 | PASS | Controller 注解读取 |
| MCP/Plugin/Vector API 双路径耦合发现 | PASS | 同一 Controller 双 RequestMapping 和双权限表达式 |
| Worker 结果签名与验收 evaluator 读取 | PASS | 直接读取 verifier/evaluator |
| V226/V227 证据 DDL 读取 | PASS | 直接读取 SQL |
| File 测试用例源码映射 | PASS | 逐项读取测试方法名和断言代码 |
| Dict 测试用例源码映射 | PASS | 逐项读取测试方法名 |
| AI Dev 125 个测试执行 | NOT_RUN | 未运行 |
| BPM/File/Dict 完整测试执行 | NOT_RUN | 未运行 |
| PostgreSQL migration 执行/回滚 | NOT_RUN | 未运行 |
| Flyway 启动配置和迁移所有权 | NOT_RUN | 尚未读取部署启动路径 |
| AI Configuration 与 AI Dev API 拆分 | NOT_RUN | 需要先定兼容方案 |
| 前端菜单/路由/API 对照 | NOT_RUN | 尚未读取前端源码 |

## 10. 下一轮执行

1. 读取 V228/V229/V230 以及相关 grant lifecycle service，确认测试 grant 的精确快照绑定、一次性消费、过期/撤销竞态。
2. 读取 AI Dev 的 MCP/Plugin/Vector Service、Controller tests 和 PostgreSQL IT，建立接口→服务→表→测试的闭环。
3. 读取 Flyway 配置、部署脚本，明确 V201+ 迁移由谁执行；提出独立 owner 方案，不直接移动历史 migration。
4. 读取 AI Configuration 独立模块和 AI Dev 当前双路径 API 的调用者，制定兼容迁移计划。
5. 对照 frontend 路由菜单，确认 AI Dev 顶级菜单与 AI Studio/AI Configuration 同级，并确保没有把 AI Dev 子菜单挂到 AI Studio 下。
6. 本地可运行后按用户规则先核验 acceptance，再继续开发；当前所有未执行测试维持 NOT_RUN。

## 11. 结论

本轮证实 AI Dev 已有独立服务入口、独立安全配置和广泛的 Worker/验收证据代码；AI Studio 也有独立 Maven 服务模块。与此同时，发现 MCP/Plugin/Vector Store 配置 API 在 AI Dev Controller 中同时承担 AI Configuration 路径，且 AI Dev 业务 migration 文件位于 onevue-system 资源目录。这两处是下一阶段优先解耦审计点。未执行测试，未修改产品源码，未将静态核验标记为运行通过。
