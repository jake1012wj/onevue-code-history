# OneVue 模块功能与代码历史总清单

- 更新日期：2026-12-04
- Backend main：964229da7c01119952fe0f4b7b44790997cbb01d
- Frontend main：35ac8ff8c4dcee98c6dd2ebe46859e58fbf14312
- 本文件用途：逐模块跟踪功能契约、代码实现说明、变更历史和验收证据覆盖率；不以模块名或菜单存在替代实现核对。

## 1. Backend Maven 模块清单

根 POM 当前登记以下模块；onevue-common 下另含三个子模块。模块职责以模块 README、源码和 API 为准，尚未完成核对的项明确标记待盘点。

| Maven 模块 | 功能/代码历史入口 | 当前记录状态 | 下一步要求 |
|---|---|---|---|
| onevue-common | code/backend/common-module.md | SOURCE_RECONCILED | 分别核对 common-core、common-database、common-file 的公共能力、依赖边界和调用方 |
| onevue-common-core | code/backend/common-core.md | SOURCE_RECONCILED | 公共 DTO、工具、错误和基础类型逐项登记 |
| onevue-common-database | code/backend/common-database.md | SOURCE_RECONCILED | 数据库配置、R2DBC/Flyway、租户隔离和事务规范逐项登记 |
| onevue-common-file | code/backend/common-file.md | SOURCE_RECONCILED | 文件协议、存储适配、访问控制和生命周期逐项登记 |
| onevue-auth | code/backend/auth.md、features/auth/、features/security/ | SOURCE_RECONCILED；逐端点权限矩阵待补 | 补齐 OAuth/OIDC、JWT、PKCE、Token、客户端、SSO API/数据/权限映射 |
| onevue-gateway | code/backend/gateway.md | SOURCE_RECONCILED | 路由、过滤器、签名、防重放、限流和服务发现逐项登记 |
| onevue-framework | code/backend/framework.md | SOURCE_RECONCILED | WebFlux/R2DBC 基础设施、租户上下文、统一响应/异常和安全组件逐项登记 |
| onevue-system | code/backend/system.md、features/system/、features/cms/、features/message/、features/mobile/ | SOURCE_RECONCILED；逐接口/数据权限矩阵待补 | 补齐菜单/权限、Controller/API、表结构、迁移和运行时角色授权证据 |
| onevue-file | code/backend/file.md、features/file/ | SOURCE_RECONCILED；对象存储集成验收待补 | 补齐上传/下载/版本/分享/标签 API、存储与权限契约 |
| onevue-ai-core | features/ai-core/ | 本轮已建立模块契约 | 补齐各 Adapter 协议、Port、传输与流式生命周期的代码历史 |
| onevue-ai-config | features/ai-configuration/、code/backend/ai-config-provider-migration.md | 本轮已建立模块与六子功能契约 | 继续将 MCP/Plugin/Vector 服务与数据从 AI Dev 解耦，完成独立数据库验收 |
| onevue-ai-test-support | code/backend/ai-test-support.md | SOURCE_RECONCILED | 记录测试 fixture、容器、共享测试配置，避免生产模块依赖测试模块 |
| onevue-ai-chat | features/ai-chat/、features/ai-assistant/ | 本轮已建立模块契约 | 补齐会话、消息、模型偏好、工具调用和流式 API/数据历史 |
| onevue-ai-studio | features/ai-studio/ | 有功能契约基线并已补模块总览 | 逐项补齐 ComfyUI、工作流、执行账本、批次、版本、资产和模型资源画像的 API/数据契约 |
| onevue-ai-dev | features/ai-dev/ | 有功能契约基线并已补模块总览 | 逐项补齐项目、会话、Agent、任务、Worker、测试证据、验收和 Git 交付 API/数据契约 |
| onevue-bpm | code/backend/bpm.md、features/bpm/ | SOURCE_RECONCILED；Flowable 集成验收待补 | 补齐流程模型/定义/实例/任务/表单/脚本状态机与 Flowable 数据映射 |
| onevue-fencing | code/backend/fencing.md | SOURCE_RECONCILED | 核对租约/fencing token/并发写保护的代码入口与使用边界，不根据模块名推断完整功能 |

## 2. 前端与运维仓库

| 仓库 | 主要职责 | 历史入口 | 当前状态 |
|---|---|---|---|
| onevue-admin | 正式 React 管理端、菜单路由、页面交互、权限显示 | code/frontend/admin-module-map.md、features/*、code/frontend/、changes/frontend/ | SOURCE_RECONCILED（route registry/AdminLayout）；全部页面 API 映射与本地构建验收待补 |
| onevue-ops | Python 本地验收、Runner、证据采集和受控工作流 | code/ops/agentctl.md、changes/ops/ | SOURCE_RECONCILED；Python 单测/本地 Runner 验收待运行 |
| frontend-vben | 暂停的候选前端 | 单独记录，不与正式 React 路由混算 | PAUSED；不得把候选端页面写成正式功能 |

## 3. 当前功能契约数量快照

以下数量是本分支 features/ 目录中的 Markdown 功能契约文件数，不等于运行时菜单数，也不等于全部功能已验收。

| feature 目录 | 契约文件数 | 状态说明 |
|---|---:|---|
| ai-assistant | 1 | AI 对话页面契约 |
| ai-chat | 1 | Chat 模块契约 |
| ai-configuration | 7 | 总览 + 六个独立子菜单 |
| ai-core | 1 | Core 模块契约 |
| ai-dev | 12 | 开发工作台和关键子能力契约 |
| ai-studio | 10 | Studio 总览和媒体子能力契约 |
| auth | 1 | 登录入口基线 |
| bpm | 11 | BPM 页面功能基线 |
| cms | 6 | CMS 页面功能基线 |
| file | 4 | 文件页面功能基线 |
| message | 2 | 消息功能基线 |
| mobile | 2 | 移动端管理功能基线 |
| security | 2 | 安全/OAuth 功能基线 |
| system | 30 | 系统管理页面功能基线 |

## 4. 维护规则

每个有用户可见功能的菜单必须具备稳定 feature_key 和独立功能契约。无菜单的基础模块必须具备 code/architecture 或 code/backend 模块说明。每次代码变更必须同步：

1. 对应 feature contract（功能/API/权限/数据/状态变化）。
2. changes/<repo>/ 变更记录（完整 SHA、PR、文件、问题、修复和验证）。
3. history/YYYY-MM/YYYY-MM-DD.md 日期流水。
4. 如涉及重复问题，更新 knowledge/repeated-issues.md。
5. 如涉及菜单/路由/权限，更新 knowledge/menu-inventory.md 和 knowledge/function-catalog.md。
6. 如涉及模块边界/数据所有权，更新 code/architecture/ai-module-boundaries.md 或对应架构文档。

## 5. 完整度判定

- INVENTORIED：模块/菜单名称和来源已列出。
- CONTRACTED：功能目标、页面/API/权限/数据/依赖/状态/验收已有文档。
- SOURCE_RECONCILED：已按精确 main SHA 核对代码文件与契约。
- ACCEPTANCE_VERIFIED：必需 suite 在精确 SHA 有可复核证据。
- COMPLETE：以上均满足，且没有未解决的边界/功能缺口。

不得因为创建了文档就将模块标记 COMPLETE。system/file/BPM/CMS 等业务模块已有模块级源码说明或页面契约基线，但逐 API/数据/运行时授权矩阵仍需补齐；common/gateway/framework/fencing/test-support 已建立源码级模块说明，运行验收仍待执行。后续按本清单逐模块推进。
