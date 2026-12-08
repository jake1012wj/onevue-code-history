# AI Configuration 与 AI Dev 配置领域拆分审计（2026-12-04）

## 1. 核验基线

- Backend main：`964229da7c01119952fe0f4b7b44790997cbb01d`
- Frontend main：`35ac8ff8c4dcee98c6dd2ebe46859e58fbf14312`
- 核验方式：GitHub main Tree、指定 Java/SQL/TypeScript/测试/验收文件静态读取。
- 本记录不代表本地编译、数据库迁移或 E2E 已执行。

## 2. 当前结论

AI Configuration 已有独立模块、独立 R2DBC ConnectionFactory、独立 `ai_config` schema 和独立 Flyway history；当前明确迁入该域的是 LLM Provider 配置。

MCP、Plugin、Vector Store 仍未完成同等级拆分：
- Controller 仍位于 `onevue-ai-dev`。
- Service 仍位于 `onevue-ai-dev`，直接访问 AI Dev 表。
- 表仍由 `onevue-system` 主 Flyway 迁移创建，且带有 AI Dev 项目外键。
- Controller 同时映射 AI Dev 与 AI Configuration 两组路径，并同时接受两组权限。
- 前端 `aiConfiguration.ts` 虽作为共享配置 API 门面，但实际请求仍指向 `/ai/v1/config/...`，其类型和实现仍大量沿用 `AiDev*` 名称；`aiDevConfiguration.ts` 只是 deprecated re-export。
因此，当前属于“Provider 先行迁移 + 配置菜单/前端门面已拆 + MCP/Plugin/Vector 后端 owner 尚未迁移”的过渡态，不能标记为完全解耦。

## 3. 后端源码证据

### 3.1 Controller 路径和权限双重承载

- `onevue-ai-dev/src/main/java/com/onevue/ai/dev/mcp/McpServerController.java`（Blob `19f14fa4ebb9bb5568d2401c33bccfbb94afd1bc`）
  - `@RequestMapping({"/ai-dev/v1/mcp-servers", "/ai/v1/config/mcp-servers"})`
  - 读取/写入同时接受 `ai:config:mcp:*` 与 `ai:dev:mcp:*`。
  - Server、Tool Manifest、Tool Grant、Connection Test 全部由此 Controller 暴露。
- `onevue-ai-dev/src/main/java/com/onevue/ai/dev/plugin/PluginRegistryController.java`（Blob `6fa9d476bab7af6dc6c6f1318dcf45a89e56464a`）
  - 双路径 `/ai-dev/v1/plugins`、`/ai/v1/config/plugins`。
  - 同一接口同时接受 `ai:config:plugin:*` 与 `ai:dev:plugin:*`。
- `onevue-ai-dev/src/main/java/com/onevue/ai/dev/vector/VectorStoreController.java`（Blob `03baca20d2ae3112b8badb31676bebfa31ae29c7`）
  - 双路径 `/ai-dev/v1/vector-stores`、`/ai/v1/config/vector-stores`。
  - 同一接口同时接受 `ai:config:vector:*` 与 `ai:dev:vector:*`。

这意味着 AI Dev authority 可以直接管理配置域资源，AI Configuration authority 也由 AI Dev Controller 处理。该行为与菜单分层目标不一致，是明确的边界缺陷；但直接删路径或权限会造成兼容性/授权中断，不能在缺少调用方盘点时直接破坏式修改。

### 3.2 Service 与数据所有权

- `McpServerService`（Blob `4b642078bf9bbbc45cbbc9d9f0adc88756b32641`）通过注入的 R2DBC `DatabaseClient` 直接读写 `ai_dev_mcp_server_config`，租户范围来自 `TenantContext.requireTenantId()`。
- `PluginRegistryService` 与 `VectorStoreService` 同样位于 `onevue-ai-dev`，对应读写 `ai_dev_plugin_registry`、`ai_dev_vector_store_config`。
- V217（Blob `089259902bcb5287b5f7c9daf4cc034b3201b124`）创建 MCP Server 表，并复合引用 `ai_dev_project(tenant_id,id)`。
- V221（Blob `f24a62e7e695e8a57e81fd3b1066ba11f52032a2`）创建 Plugin Registry 表，并复合引用 AI Dev Project。
- V222（Blob `7ef658a84c73709c619d4f775a13b42542722249`）创建 Vector Store 表，并复合引用 AI Dev Project。
- V233/V234 已为 MCP Tool Grant 增加授权审计和不可变任务快照，不能在迁移时丢失授权绑定、历史审计和 fail-closed 语义。

这些表不仅是通用配置，还混合了项目级作用域。迁入 AI Configuration 前必须把“共享配置定义”和“AI Dev 项目绑定/运行时授权”拆开，不能把 `project_id -> ai_dev_project` 外键简单搬到独立配置数据库。

### 3.3 Provider 独立迁移可作为模式参考

- `onevue-ai-config/src/main/resources/db/ai-config-migration/V1__create_ai_config_provider.sql`（Blob `16a26cc77f8ed667a265d5e483dbbada5575f646`）在 `ai_config` schema 创建独立 Provider 与冲突审计表。
- `DatabaseProviderConfigurationManagement` 使用 `ai_config.ai_model_provider_config`，并通过独立 DatabaseClient 访问。
- V267（Blob `98ac842050c0185f4d0de2138a3bd52af8561997`）先创建共享 Provider Registry，保留旧表、记录冲突，不自动覆盖或择优。
- 已存在 Provider migration ledger/executor 方向，但验收记录仍将实际双库迁移、并发/规模验证标记为 NOT_RUN/PENDING。

Provider 的迁移方式证明可以逐域迁移，但 MCP/Plugin/Vector 的项目外键、Grant、Manifest、Task Snapshot 关系更复杂，不能复制 Provider 的简单表搬迁做法。

## 4. 前端 API 与导航证据

- `src/api/aiConfiguration.ts`（Frontend Blob `78e6a0594ced4c1e0fe468700b98f06620c6fb91`）定义配置 API 门面，但 MCP/Plugin/Vector/Provider 请求都指向 `/ai/v1/config/...`。
- 同一文件的接口类型仍使用 `AiDevMcpServer`、`AiDevPlugin`、`AiDevVectorStore` 等历史命名，随后导出 `AiConfiguration*` 类型别名和函数别名。
- `src/api/aiDevConfiguration.ts`（Blob `3e5193df82cd9e8d71224a7466492d56dced00ef`）只保留 deprecated re-export，表明前端调用方迁移尚在兼容期。
- `src/pages/admin/navI18n.ts`（Blob `f92a199f40f6f8d00c6ac46b1ff647e43fc6ec3f`）已把 `/ai/configuration`、`/ai/studio`、`/ai-dev` 映射为不同顶层导航。
- `src/pages/admin/routes.ts`（Blob `1f5912a01ed19f5fbf4814e58837f7022a1b33df`）已注册 AI Configuration、AI Studio、AI Dev 各自路由。
菜单/路由层级有静态实现证据；真实角色下的菜单树和认证 E2E 仍以独立验收报告为准。

## 5. 测试覆盖缺口

已读取：
- `McpServerControllerTest`（Blob `2daeaa9eef7bbc312238b5bfbbff6a327d3ab833`）
- `PluginRegistryControllerTest`（Blob `48306e720cc75319d0831c40752760d64be9e68a`）
- `VectorStoreControllerTest`（Blob `7f140679b0380eb9b28330384d0e23a3a26d2b3a`）

现有 Controller 单元测试验证 Controller 委托 Service 的行为，但没有验证：
1. 旧 AI Dev 路径和新 AI Configuration 路径的兼容策略。
2. AI Dev 权限不能管理 AI Configuration 配置资源。
3. AI Configuration 权限不应被 AI Dev 业务 API 复用。
4. Controller 迁出后旧路径重定向/弃用窗口和响应契约。
5. 独立 Config DB 与 AI Dev Project 绑定服务之间的跨域 API 契约。
6. 迁移中 Grant/Manifest/Task Snapshot 的 ID 映射和授权连续性。

源码读取不等于测试执行。Maven、PostgreSQL IT、前端 TypeScript、Playwright 本地执行均为 NOT_RUN。

## 6. 推荐拆分顺序（兼容优先）

### 阶段 A：先建立边界，不移动表
1. AI Configuration 成为 MCP Server、Plugin、Vector 配置定义与凭据引用的唯一管理 owner。
2. AI Dev 保留项目绑定、任务快照、执行授权、工具调用策略和运行时审计；不直接拥有共享配置主数据。
3. AI Dev 通过稳定配置 ID/版本调用 AI Configuration 内部 API，任务创建时把必要配置版本/manifest 摘要固化到不可变快照。
4. AI Configuration API 不再由 AI Dev Controller 实现；禁止在一个 Controller 上同时声明两个域的权限。

### 阶段 B：双读兼容与数据模型解耦
1. 新建 AI Configuration 专属 Controller/Service/DTO/Repository，先覆盖只读列表与详情。
2. 旧 `/ai-dev/v1/... ` 路径进入明确的弃用窗口；兼容层只做调用转发，不继续拥有写入逻辑。
3. 共享配置表移入独立 Config DB；AI Dev 仅保存配置 ID、版本、项目绑定与运行时授权，不跨库 FK/JOIN。
4. MCP Grant/Manifest 审计保持独立生命周期；对历史任务保留原快照，不因配置更新而重写历史。

### 阶段 C：写路径切换与回收
1. 先迁移只读流量，再迁移创建/更新/连接测试。
2. 迁移脚本采用双库显式连接、批次账本、稳定 ID 映射、冲突快照、可重试批次；禁止启动自动迁移。
3. 对租户、项目、配置版本、Secret Vault 引用、Manifest、Grant 做完整一致性对账。
4. 旧 API/权限只有在前端、Worker、外部客户端和历史任务调用方完成盘点后才移除。

## 7. 本轮风险与门禁

| 项目 | 状态 | 说明 |
|---|---|---|
| Backend/Frontend 当前 main SHA | PASS（静态读取） | 见第 1 节 |
| MCP/Plugin/Vector 双路径和双权限 | PASS（缺陷已定位） | Controller 源码明确 |
| MCP/Plugin/Vector Service 仍写 AI Dev 表 | PASS（静态读取） | 表和 Service 均已定位 |
| Provider 独立 Config DB 先例 | PASS（静态读取） | V1 与 DatabaseClient 已定位 |
| 前端 API 兼容门面 | PASS（静态读取） | 当前调用路径与别名已定位 |
| Controller 测试覆盖域权限隔离 | NOT_COVERED | 现有测试只验证委托行为 |
| 本地 Maven/JUnit | NOT_RUN | 未在本地执行 |
| PostgreSQL/Flyway 双库迁移 | NOT_RUN | 未执行 |
| 前端 TypeScript/Playwright | NOT_RUN | 未执行 |
| 生产数据迁移与回滚演练 | NOT_RUN | 未执行 |

## 8. 下一项可实施工作

优先在不破坏旧 API 的前提下，新增 AI Configuration Controller/API 的域边界契约测试和 AI Dev 项目绑定契约；随后将配置主数据读写迁至 AI Configuration。先补齐调用方盘点、权限矩阵、双库数据模型和迁移账本，再切换写路径。MCP 工具实际执行仍保持关闭，直到 Worker 沙箱、网络策略、审批和审计全部通过独立验收。
