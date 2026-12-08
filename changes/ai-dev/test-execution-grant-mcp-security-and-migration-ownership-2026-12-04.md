# AI Dev 测试执行授权、MCP 工具授权与迁移责任深度核验（2026-12-04）

## 1. 核验基线

- Backend：`jake1012wj/onevue-webflux`
- 分支：`main`
- 本轮 Git Tree SHA：`964229da7c01119952fe0f4b7b44790997cbb01d`
- AI Dev 模块：`onevue-ai-dev`
- AI Dev 业务迁移当前路径：`onevue-system/src/main/resources/db/migration/`
- 本文只记录源码静态核验和测试源码断言，不代表本地运行通过。

## 2. TEST_EXECUTION Grant 生命周期已形成一次性派发闭环

### 2.1 V228：Grant 基础生命周期

`V228__ai_dev_test_execution_grant_lifecycle.sql` 创建：
- `ai_dev_test_execution_grant`
- `ai_dev_test_execution_grant_event`

Grant 行绑定 tenant、grant/request UUID、task、snapshot_version、target_commit_sha、profile、runner、operation、签名 payload/digest、签发人、过期时间。
状态包含 PENDING_APPROVAL、APPROVED、REVOKED、CONSUMED、EXPIRED。
约束覆盖：
- 有效期必须大于签发时间且不超过 30 分钟。
- APPROVED/CONSUMED 必须具备审批人和审批时间。
- REVOKED 必须具备撤销人和撤销时间。
- CONSUMED 必须具备 runner/request/consumed_at。
- 审批人不能与签发人相同。
- tenant/task 外键、request 唯一性、tenant/grant 唯一性。
- Grant 关键绑定字段更新不可变。
- 生命周期只允许定义的单向状态迁移。
- grant_event append-only，禁止 UPDATE/DELETE/TRUNCATE。

### 2.2 V229：修复为精确 snapshot_version 外键

V228 初始 snapshot 外键只关联 tenant_id/task_id，不能在数据库层强制指定 snapshot_version。
V229 增加 `UNIQUE (tenant_id, task_id, snapshot_version)`，并将：
- `ai_dev_test_execution_grant`
- `ai_dev_task_test_execution_evidence`

的外键都改为 `(tenant_id, task_id, snapshot_version)` 精确引用 runtime snapshot 版本。

结论：V229 已把“同一个任务的某个具体快照版本”落实为数据库约束，不再只是 payload 中的字符串绑定。

### 2.3 V231：先持久化 DISPATCHED claim，再启动外部 Runner

V231 增加 `dispatched_at` 和 DISPATCHED 状态，并更新状态机：
- APPROVED -> DISPATCHED
- DISPATCHED -> CONSUMED
- DISPATCHED 不能被撤销或自动回退成 APPROVED
- DISPATCHED 必须存在 dispatched_at
- 事件类型新增 DISPATCHED

`AiDevTestExecutionGrantLifecycleService.claimForDispatch`：
- 使用单条条件 UPDATE，谓词要求 tenant_id、grant_id、status=APPROVED、expires_at > CURRENT_TIMESTAMP。
- UPDATE 返回绑定字段后追加 DISPATCHED 事件。
- 方法使用事务，派发 claim 和事件先提交。

`AiDevTestExecutionDispatchService.dispatch`：
- 先调用 claimForDispatch。
- 再核对 runner 注册、payload digest、grant/task/project/workspace/proposal/patchApplyAttempt/expectedHead/profile 绑定。
- 使用已持久化 claim 派发外部进程。
- 认证回包必须与 grant/request/runner 对应。
- 派发发生异常或响应不确定时记录 UNKNOWN，不释放 DISPATCHED 状态、不自动重放。

### 2.4 consumeAndPersist：消费和证据入库在同一事务

`AiDevTestExecutionGrantLifecycleService.consumeAndPersist`：
- 只接受已验证的 VerifiedEnvelope。
- 重新校验 canonical report payload 长度和 SHA-256。
- 用 tenant/grant/request/runner/task/project/workspace/expectedHead/profile 和 DISPATCHED 状态作为条件 UPDATE 谓词。
- 只允许 DISPATCHED -> CONSUMED。
- 从数据库 grant 行读取 task/snapshot/project/workspace/proposal/patchAttempt/commit/profile/runner 等可信绑定，不采信客户端提交的 tenant/task/snapshot。
- 在同一事务中写入 `ai_dev_task_test_execution_evidence`，然后追加 CONSUMED 事件。
- PostgreSQL IT 覆盖证据插入失败时回滚 grant 消费和事件，防止出现“已消费但无证据”的半状态。

### 2.5 相关 PostgreSQL IT 断言

`AiDevTestExecutionGrantLifecyclePostgresIT` 中可见的用例包括：
- 审批和撤销按租户隔离并追加审计事件。
- 签发人不能自我审批。
- 跨租户审批拒绝。
- 审计事件写入失败时回滚 grant 状态。
- 证据插入失败时回滚消费和证据事务。
- pending/approved grant 过期。
- DISPATCHED grant 不可过期或重放。
- 数据库拒绝直接伪造消费/派发状态。
- Runner 结果未知时保持 DISPATCHED，不释放或重放。
- UNKNOWN 不能覆盖已 CONSUMED 的 grant。
- 不同租户不能写入 UNKNOWN 事件。
- 并发 UNKNOWN 回调只持久化一个稳定审计摘要。
- 派发 claim 是一次性的，且外部执行前已审计。
- 审批窗口过期后，已派发且合法的 Runner 回包仍可完成消费。
- 审计失败时回滚一次性消费和证据插入。

`AiDevTestExecutionGrantIssuerPostgresIT` 还覆盖：
- 签发 grant 绑定 snapshot_version、proposal、patch attempt、commit、runner、profile。
- grant payload 不包含 secret_ref、secret URI 或 secret 明文。
- 签名 payload digest 正确。
- 未应用的 patch attempt 不得创建可执行 grant。
- 前一 grant 仍 DISPATCHED 时，禁止为同一任务签发新 grant。
- 外租户和未经确认的请求不能创建 grant 行。

### 2.6 结论

TEST_EXECUTION 授权从“审批后执行”升级为有数据库状态机、精确快照 FK、一次性 dispatch claim、不可自动重放、可信 Runner 回包、原子证据持久化的闭环。源码设计证据较完整，但 PostgreSQL IT 仍需本地实际运行后才能标记运行验收 PASS。

## 3. MCP 工具授权：租户/项目/任务快照绑定已实现，执行仍明确关闭

### 3.1 V233：授权记录与审计

`V233__ai_dev_mcp_tool_grants_and_audit.sql`：
- 创建 `ai_dev_mcp_tool_grant` 和 `ai_dev_mcp_tool_grant_event`。
- grant 绑定 tenant、project、server、manifest、read/write 权限和授权人。
- 复合外键约束 tenant/server、tenant/server/manifest、tenant/project。
- 同一租户/项目/服务器/manifest 只允许一个 active grant。
- grant 绑定字段不可变，只允许单向撤销。
- 审计事件 append-only。
- 插入时校验 server/project scope 一致。
- 只允许给 enabled manifest 授权。
- READ 工具不能获得 WRITE grant；WRITE 工具必须明确授权 write。
- SQL 注释明确说明：执行保持 disabled。

### 3.2 V234：任务时快照不可原地修改

`V234__ai_dev_mcp_task_grant_snapshot_immutability.sql` 为 `ai_dev_task_runtime_config_snapshot` 增加 UPDATE 拒绝触发器，避免任务创建时记录的 MCP 授权集合被原地修改。

### 3.3 Runtime authorization fence

`McpToolRuntimeAuthorizationService.authorize` 每次运行时同时检查：
- tenant/task/project 关联。
- 当前 server 仍 enabled。
- 当前 grant 仍 enabled。
- 当前 manifest 仍 enabled 且 execution_enabled。
- task snapshot 中包含相同 server、server version、secret version。
- snapshot 中包含相同 grant ID、manifest ID、grant version。
- snapshot 中 manifest version 与当前 manifest 版本相同。
- snapshot 授权读写位与当前操作匹配。
- 当前 grant 的 live read/write 位仍匹配。

任何缺失都会返回 FORBIDDEN。

### 3.4 MCP PostgreSQL IT

`McpServerRegistryPostgresIT` 覆盖：
- server key 的租户/项目唯一范围。
- 默认 server disabled。
- 跨租户项目引用拒绝。
- secret_ref 与 secret_version 成对校验和清空。
- disabled server 必须保持 DISABLED connection status。
- grant/revoke 自动追加审计事件，审计行不可修改。
- READ manifest 不能获得 WRITE grant。
- grant project 必须匹配 server project scope。
- grant 被撤销后 runtime authorization 失败。
- secret rotation 后旧 snapshot 授权失败。
- manifest version 变化后旧 snapshot 授权失败。
- manifest execution_enabled=false 时 runtime authorization fail closed。

当前 `McpToolRuntimeAuthorizationServiceTest` 单元测试只覆盖非正数 ID 的输入拒绝；主要运行授权分支依赖 PostgreSQL IT 覆盖。

### 3.5 重要产品状态

当前 MCP Connector 是可选注入。未启用可信 Worker connector 时，test-connection 返回 SERVICE_UNAVAILABLE，并明确保持 NOT_TESTED。
MCP manifest 的 `execution_enabled` 默认关闭；数据库 IT 明确验证关闭时拒绝执行。
因此：
- MCP 配置管理/授权管理有实现证据。
- 运行时授权 fence 有实现证据。
- 真正的 MCP 工具执行调度仍未开放，不能把 MCP 工具调用描述为已完成。

## 4. Flyway 迁移责任：已找到明确执行入口

`onevue-system/src/main/java/com/onevue/system/config/FlywayMigrationConfig.java`：
- 仅在 `migration` profile 启用。
- 使用 PGSimpleDataSource 独立 JDBC 连接。
- migration location 固定为 `classpath:db/migration`。
- baselineOnMigrate=true，baselineVersion=1。
- validateOnMigrate=true。
- Bean 初始化时执行 flyway.migrate()。
- 注释给出执行方式：`java -jar onevue-system.jar --spring.profiles.active=local,migration`。

因此 V201+ AI Dev DDL 当前确实由 onevue-system 的 migration profile 统一执行，而不是由 onevue-ai-dev 独立执行。

对比 AI Configuration：
`onevue-ai-config/src/main/java/com/onevue/ai/config/database/AiConfigFlywayConfiguration.java` 已经有独立 Flyway：
- 独立 JDBC URL/username/password。
- migration location 为 `classpath:db/ai-config-migration`。
- schema 为 `ai_config`。
- history table 为 `flyway_schema_history_ai_config`。
- createSchemas=false。

这说明仓库已有“独立模块 + 独立 schema + 独立 Flyway history”的实现先例。AI Dev 可参考该模式，但迁移前必须先核对现有部署流水线、schema/table 归属、已有 Flyway history 和版本冲突；不可简单移动 V201+ 历史迁移文件，否则会导致已有环境迁移校验失败。

## 5. 本轮明确的解耦建议

### P0：先明确数据域 owner，不直接搬历史迁移

1. 保留历史 V201+ 文件和校验顺序。
2. 设计后续增量迁移的 owner 转移策略，明确 AI Dev 独立 schema 是否为最终目标。
3. 盘点现有部署环境 Flyway history、DB role、schema 权限、备份恢复与回滚窗口。
4. 建立 migration ownership 文档与部署脚本验收；过渡期不双重执行迁移。
5. AI Dev 业务运行账号仅获得所需 schema 表权限，不应继承全库 DDL 权限。

### P1：MCP/Plugin/Vector API 拆分

当前 MCP/Plugin/Vector Controller 同时暴露：
- `/ai-dev/v1/...`
- `/ai/v1/config/...`

且 method authority 同时接受 `ai:dev:...` 和 `ai:config:...`。建议：
1. AI Configuration 成为配置主数据 owner，提供独立配置 API 和生命周期。
2. AI Dev 通过稳定配置 ID/只读服务端契约引用配置，不直接承担配置管理 CRUD。
3. 旧 AI Dev 配置路由保留明确的 deprecation 窗口，完成前端/客户端迁移后再移除。
4. 配置管理权限与执行权限分开；AI Dev 不能因为有 task 权限就获得管理全局连接凭据的权限。
5. 共享 DTO/协议可以放在独立 contract 模块，不共享 Controller/Service 生命周期。

### P2：MCP 执行能力单独验收

在可信 Worker connector、工具沙箱、网络访问策略、工具输入/输出 schema、审批和审计完整前，继续保持 execution_enabled=false。不要仅因 grant CRUD 已实现就开启执行。

## 6. 中文注释规范发现

本轮读取的部分 AI Dev Java/YAML 源码仍含英文类注释、方法注释和配置注释，例如：
- `AiDevSecurityConfiguration`
- `AiDevTestExecutionResultVerifier`
- `AcceptanceEvidenceEvaluator`
- `AiDevTestExecutionGrantLifecycleService`
- `AiDevTestExecutionDispatchService`
- `application.yml`

这与“代码注释统一中文”的项目要求不一致。后续源码修改应将新增/修改的注释统一为中文；历史英文注释需按模块逐步整理。Java 类名、方法名、API 路径、SQL 字段、权限码等技术标识保持英文，不做中文化。

## 7. 本轮验收矩阵

| 项目 | 状态 | 依据 |
|---|---|---|
| V228 Grant 生命周期 DDL | PASS（静态核验） | 状态约束、绑定不可变、审计 append-only |
| V229 精确 snapshot_version 外键 | PASS（静态核验） | 三列复合外键 |
| V231 DISPATCHED 一次性 claim | PASS（静态核验） | 条件 UPDATE、状态机和审计事件 |
| Grant claim 先于外部进程执行 | PASS（静态核验） | lifecycle + dispatch service |
| consume + evidence + event 原子事务 | PASS（静态核验） | consumeAndPersist 事务源码 |
| Grant 生命周期 PostgreSQL IT 用例存在 | PASS（源码核验） | 多项状态/并发/回滚断言 |
| MCP grant 租户/项目/manifest 约束 | PASS（静态核验） | V233 复合外键、trigger、索引 |
| MCP 任务快照不可变 | PASS（静态核验） | V234 UPDATE 拒绝触发器 |
| MCP 运行时 live grant + snapshot fence | PASS（静态核验） | RuntimeAuthorizationService |
| MCP 执行能力已开放 | NOT_RUN / 当前关闭 | manifest execution_enabled 默认关闭 |
| AI Dev migration 执行 owner | PASS（静态核验） | system migration profile 执行 classpath:db/migration |
| AI Dev 独立 schema/Flyway 已完成 | NOT_RUN / 尚未实施 | 当前仍由 onevue-system 统一执行 |
| AI Dev PostgreSQL IT 实际运行 | NOT_RUN | 未运行测试 |
| migration profile 本地启动与迁移 | NOT_RUN | 未连接数据库执行 |
| 中文注释全面整改 | NOT_RUN | 本轮只记录发现，未改产品源码 |

## 8. 下一步

1. 读取 V214 runtime snapshot 的完整定义、V233 前置 MCP manifest 迁移，确认所有 JSON 字段和版本列的类型/默认值。
2. 读取 MCP/Plugin/Vector Controller Tests，检查双路径是否在测试中被有意兼容，以及权限组合是否过宽。
3. 检查 AI Configuration 的 Provider Flyway/schema 设计和现有 deployment profile，输出 AI Dev 独立 schema 的分阶段迁移方案。
4. 追踪前端 AI Configuration 页面调用路径，避免拆 API 后前端仍写 AI Dev endpoint。
5. 逐模块整理英文注释为中文，保留技术标识符。
6. 运行本地 PostgreSQL IT 和 migration 验收前，所有测试状态保持 NOT_RUN。

## 9. 结论

AI Dev TEST_EXECUTION grant 的精确快照绑定、一次性派发、不可自动重放、签名结果校验、消费与证据原子持久化已有完整的源码级设计证据；MCP 工具授权也具备租户/项目/任务快照和 live grant 双重授权检查，但实际工具执行仍被明确关闭。

本轮确认 AI Dev V201+ 迁移目前由 onevue-system migration profile 执行；AI Configuration 已有独立 Flyway/schema/history 的实现先例。下一阶段重点应从泛化“加功能”转为迁移 owner、API owner、执行边界和前端调用的真实解耦。未执行测试，不修改产品源码，不提前合并。
