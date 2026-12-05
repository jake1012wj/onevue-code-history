# AI 配置：共享 AI 资源配置中心

- feature_key：ai-configuration.overview
- module：onevue-ai-config
- 菜单：AI（/ai）→ AI 配置（/ai/configuration）
- 状态：PARTIAL（六个独立菜单和前端页面已注册；后端服务/数据仍有跨模块存量，独立数据库部署与完整迁移未验收）
- Backend main：964229da7c01119952fe0f4b7b44790997cbb01d
- Frontend main：35ac8ff8c4dcee98c6dd2ebe46859e58fbf14312

## 产品目标

集中管理跨 AI 产品共用的 LLM Provider、MCP Server、功能插件、向量库、工具 Manifest 和 ComfyUI 配置入口。配置中心是配置域入口，不是 AI Studio 媒体创作工作台，也不是 AI Dev 项目/任务工作台。

## 子功能

| 子功能 | feature_key | 详细契约 |
|---|---|---|
| AI 供应商 | ai-configuration.providers | providers.md |
| MCP Server | ai-configuration.mcp-servers | mcp-servers.md |
| 功能插件 | ai-configuration.plugins | plugins.md |
| AI 向量库 | ai-configuration.vector-stores | vector-stores.md |
| 工具清单 | ai-configuration.tool-catalog | tool-catalog.md |
| ComfyUI 配置 | ai-configuration.comfyui | comfyui-configuration.md |

## 数据与依赖边界

- 配置模块通过 Core 稳定 Provider Port/DTO 对外提供 Provider 管理和运行时描述读取；业务模块不得直接访问配置表、Repository 或 Entity。
- Provider 专属实现位于 onevue-ai-config，独立目标表为 ai_config.ai_model_provider_config。
- 当前 MCP、Plugin、Vector 的 Controller/Service 和表仍可在 onevue-ai-dev 中定位；菜单/API 统一不代表代码和数据库已物理迁出。
- 工具清单是 MCP Server 的子资源；授权由单独 Grant API 管理。Manifest 存在不等于 Worker 已获执行授权。
- ComfyUI 运行时属于 AI Studio。配置目录只提供独立只读管理入口；连接、GPU、节点和资源状态由 Studio 服务提供。
- 禁止 AI Chat、AI Studio、AI Dev 反向依赖 Config 实现包；禁止跨域 FK/JOIN/Repository/Entity 引用。跨域使用稳定 API/Port、事件或稳定 ID。

## 页面共性

- Provider/MCP/Plugin/Vector/Tool 页面复用 AiConfigurationPage 的 section 实现，不复制 CRUD API。
- 每个独立 route 只加载自身配置域；旧聚合 route 仅为兼容。
- 配置表默认每页 10 条，支持 10/20/50/100；空态、错误态和权限拒绝必须明确。
- Provider 模型目录请求使用独立 request ID；过期响应不能覆盖新状态。
- Secret 仅使用引用与版本号；浏览器不得读取或回显 Secret 明文。

## 全局验收矩阵

| suite_key | 内容 | 当前状态 |
|---|---|---|
| frontend.route-menu-authz | V269 菜单层级、六 route、权限映射、旧 hash 兼容 | 源码存在；本地运行 NOT_RUN |
| frontend.type-build-lint | TypeScript、ESLint、Vite build | NOT_RUN |
| frontend.component-contract | 六页面分页、滚动、加载/错误/空状态、请求竞态 | 测试源码存在；本地运行 NOT_RUN |
| frontend.e2e-feature | 菜单、权限、Provider 请求竞态、ComfyUI 页面隔离 | 测试源码存在；本地运行 NOT_RUN |
| backend.compile-unit | Config/Core/Dev/Studio 编译与单测 | 本地 Maven NOT_RUN |
| backend.api-security | 配置权限、租户隔离、Secret redaction、Grant 授权 | NOT_RUN |
| backend.postgres-migration | Config V1–V5 Flyway 升级 | NOT_RUN |
| backend.postgres-transaction | Provider 乐观锁、MCP Grant、冲突审计 | NOT_RUN |
| docs.contract-sync | 菜单目录、子契约、Agent 规则和验收记录同步 | 本 PR 记录 |

## 当前不完整项

1. 配置域物理数据库需要真实部署独立 URL、运行账号、迁移账号和最小权限，并执行 Flyway/PostgreSQL 验收。
2. MCP/Plugin/Vector 服务实现尚未全部从 AI Dev 迁出；必须先提取中立共享契约，再迁移服务/存储。
3. Worker 执行受 Manifest、Grant、可信 Worker 和执行策略控制；不得将配置状态显示成工具已可执行。
4. ComfyUI 页面为只读，写入/发布/回滚需独立的版本化、权限化、审计化事务 API。
5. Provider 迁移执行器仍全量 collectList；V5 schema 已存在不代表 checkpoint/lease/resume 已运行。

## 变更历史

- 2026-12-04：根据 Backend V269、Config README、Provider Port 和 React routes 建立六子功能契约；分别记录菜单拆分完成与物理模块/数据库拆分未完成。


## 2026-12-04 增量指纹主线更新

- Backend main 已推进到 964229da7c01119952fe0f4b7b44790997cbb01d。
- PR #1331 已合并，merge commit 为 520d835e1a28b2d2534647dfed84f554bf36992a；ProviderMigrationFingerprint 已提供 Accumulator 增量接口。
- 当前 ProviderMigrationExecutor 仍调用一次性 sha256(String...)，且仍执行 all().collectList()；增量接口尚未接入分页扫描流程。
- merge commit 对应 push workflow run 47326372710 当前 PENDING，Jobs API 暂无可用 jobs；本地 Maven/JUnit NOT_RUN。
