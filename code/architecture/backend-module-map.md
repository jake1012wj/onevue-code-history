# OneVue 后端模块职责与依赖地图

日期：2026-12-04
Backend main：964229da7c01119952fe0f4b7b44790997cbb01d

## Maven 模块结构

根 POM 当前包含：onevue-common、onevue-auth、onevue-gateway、onevue-framework、onevue-system、onevue-file、onevue-ai-core、onevue-ai-config、onevue-ai-test-support、onevue-ai-chat、onevue-ai-studio、onevue-ai-dev、onevue-bpm、onevue-fencing。

onevue-common 聚合模块下包含 onevue-common-core、onevue-common-database、onevue-common-file。

## 模块代码历史入口

| 模块 | 代码历史 | 主要职责 |
|---|---|---|
| onevue-common | code/backend/common-module.md | 公共模块聚合边界 |
| onevue-common-core | code/backend/common-core.md | DTO、统一响应、异常、上下文、签名和 WebSocket 协议 |
| onevue-common-database | code/backend/common-database.md | R2DBC 多数据源、转换器、历史实体/Repository |
| onevue-common-file | code/backend/common-file.md | 文件存储 Provider 抽象 |
| onevue-auth | code/backend/auth.md | 认证、BFF 会话、MFA、OAuth、审计 |
| onevue-gateway | code/backend/gateway.md | 路由、JWT/Cookie、CSRF、签名和上下文过滤器 |
| onevue-framework | code/backend/framework.md | Reactor 租户上下文、响应、缓存、锁、Nacos、Vault |
| onevue-system | code/backend/system.md | 用户、租户、角色、菜单、权限、配置和数据范围 |
| onevue-file | code/backend/file.md | 文件管理、存储、完整性、隔离审核和清理 |
| onevue-bpm | code/backend/bpm.md | Flowable 模型、定义、实例、任务和业务流程 |
| onevue-ai-core | features/ai-core/overview.md | LLM 协议与共享运行时基础 |
| onevue-ai-config | features/ai-configuration/overview.md、code/backend/ai-config-provider-migration.md | Provider 配置与共享 AI 资源配置 |
| onevue-ai-test-support | code/backend/ai-test-support.md | AI 集成测试环境与 fail-closed 数据库校验 |
| onevue-ai-chat | features/ai-chat/overview.md | 对话、会话模型偏好和 SSE |
| onevue-ai-studio | features/ai-studio/overview.md | 图片/视频、ComfyUI、工作流和媒体资产 |
| onevue-ai-dev | features/ai-dev/overview.md | 软件开发工作台、Agent、Worker、验收和交付 |
| onevue-fencing | code/backend/fencing.md | Fencing Token、租约、CAS 和 outbox |

## 产品与基础设施分层

- 公共基础模块只放跨服务稳定契约和基础设施适配，不得将业务规则或业务 Repository 持续塞入 common。
- Auth/Gateway/Framework 构成身份、入口和响应/租户运行时基础；安全身份必须由可信认证链注入。
- System/File/BPM 是平台业务模块；每个 feature_key 需继续补齐 Controller/API/DTO/表/迁移/权限/状态机映射。
- AI Core 提供稳定协议；AI Config 实现 Provider Port；AI Test Support 仅用于测试。
- AI Chat、AI Studio、AI Dev 分别拥有对话、媒体创作、软件开发业务，不互相依赖业务实现。
- Fencing 提供并发写保护能力；租约协调不能代替数据库 fencing token/CAS 正确性校验。

## AI 模块依赖方向

- ai-chat、ai-studio、ai-dev → ai-core 稳定契约。
- ai-config → 实现 ai-core Provider 配置 Port；ai-core 不反向依赖 ai-config。
- ai-test-support 只能作为 test scope 依赖，禁止生产运行时模块依赖。
- ai-studio 拥有 ComfyUI 媒体执行；ai-dev 拥有 Worker/代码执行；二者不得共用业务数据库实体。
- MCP/Plugin/Vector 当前仍有实现留在 ai-dev，迁出前必须先提取中立契约并同步更新本图。

## 待完成源码盘点

- System/File/BPM 的页面契约已存在，模块级源码说明已建立；逐 API/数据/运行时授权矩阵仍需补齐。
- Common/Auth/Gateway/Framework/Fencing/AI Test Support 已建立源码级模块说明，但 Maven、PostgreSQL、安全集成和压力验收尚未执行。
- Frontend React 页面需继续将所有 feature_key 映射到当前 route/component/API，并为暂停的 frontend-vben 单独标记 PAUSED。
- onevue-ops 的命令和证据职责见 code/ops/agentctl.md；它是验收工具/证据仓库，不是产品运行时模块。

本文是模块地图，不代替逐项功能契约或验收。
