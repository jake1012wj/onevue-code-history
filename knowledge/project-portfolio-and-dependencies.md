# OneVue 项目组合与依赖关系清单

- 更新日期：2026-12-24
- 状态：ACTIVE_WORKING_REGISTER
- 维护规则：每次“继续推进”刷新仓库 main SHA、开放 PR、CI、未完成 issue 和真实依赖；本文件是项目组合索引，不替代各仓库的 feature contract 与验收证据。

## 1. 项目范围与状态

| 项目/仓库 | 主要职责 | 当前状态 | 可独立推进的工作 |
|---|---|---|---|
| `jake1012wj/onevue-webflux` | Backend、Auth、System、Gateway、RBAC、AI/公共服务 | ACTIVE | RBAC/权限实现、Schema/Flyway、模块边界、服务端测试、Java 25 CI |
| `jake1012wj/onevue-admin` | 正式 React 管理端 | ACTIVE | 页面/组件、路由/菜单、前端权限表达、AST 审计、TypeScript/build/E2E |
| `jake1012wj/uniapp-master` | OneVue uni-app 移动端 | ACTIVE | 移动端页面、跨端构建、类型检查、Gateway/BFF 契约适配 |
| `jake1012wj/onevue-ops` | Ops、agentctl、Runner、开发环境、验收工具与证据 | ACTIVE | Runner 协议、suite planner、CI diagnostics、证据归档、开发环境自动化 |
| `jake1012wj/onevue-code-history` | 功能契约、架构/依赖知识、验收规则和项目索引 | ACTIVE | 契约整理、项目组合地图、重复问题归档、文档同步 |
| `jake1012wj/onevue-admin-vben` | 历史 Vben 管理端候选 | PAUSED | 未收到明确恢复指令前不安排开发、验收或 CI 修复 |

本清单仅包含当前已确认的 OneVue 项目组合。其他 GitHub 仓库如无法确认与 OneVue 的业务/代码关系，不自动纳入本项目调度范围；确认归属后再登记。

## 2. 依赖图与最小阻塞边界

### 2.1 Backend 与前端

- React Admin 和 uni-app Mobile 都消费 Backend 暴露的认证、租户、菜单、权限、业务 API 契约。
- Admin 与 Mobile 之间没有直接代码依赖，必须并行开发、构建和测试。
- 前端页面、状态管理、类型定义、组件测试、静态权限扫描和 mock/contract tests 不依赖 Backend 真实服务是否可用；可以用契约草案、Stub 或 Mock 先行推进。
- 只有真实 API 集成、登录/租户/菜单授权 E2E、数据库状态断言依赖对应 Backend 契约和开发服务。依赖未完成时只阻塞该集成验收切片，不阻塞前端其他工作。

### 2.2 Ops 与产品仓库

- Ops 的 Runner、agentctl、suite planner、workflow 和证据目录独立演进；产品代码无需等待 Ops 全部工具完成。
- Ops 需要读取 Backend/Admin/Mobile 的精确 SHA 与受影响 suite，形成验收计划；产品 PR 仍可独立开发和提交。
- 本地 Runner 不可用或远程 CI 排队时，只标记对应验收轨道 NOT_RUN/NOT_VERIFIED/QUEUED；不阻塞无依赖代码开发，也不允许把未执行标记为 PASS。

### 2.3 Code History 与功能契约

- Code History 维护公共架构边界、功能契约、项目组合地图和验收知识。
- 契约与实现同步，但文档整理、历史记录和规则更新可与各产品仓库开发并行。
- 如功能实现依赖尚未定稿的跨仓 API/Schema，先定义最小契约版本；契约之外的独立工作继续并行。

### 2.4 AI 子系统

- AI Dev、AI Chat、AI Studio 按各自模块边界独立推进；只有真实共享 Provider/Model/Resource/权限契约形成依赖时，才阻塞对应集成切片。
- AI Studio 不因 AI Dev 任务失败而停止；AI Dev 不调用/依赖 AI Chat 运行时；AI Chat 的模型来源按 Provider/Model 配置契约处理。
- 任何模块都不得因权限主线的优先级而停止无依赖工作；权限安全相关集成验收仍按风险优先处理。

## 3. 当前已识别的并行工作流快照

以下是 2026-12-24 的调度快照，不是永久状态；每轮必须刷新。

| 工作流 | 仓库 | 当前记录 | 依赖/阻塞边界 |
|---|---|---|---|
| 新 RBAC PostgreSQL suite coverage | onevue-webflux | Draft PR #2554；新增 3 个测试类到显式 CI selector；PostgreSQL coverage gate 已通过，DB IT 正在执行；Guard failure 尚无可读日志 | 仅阻塞 Backend 对应 CI 验收，不阻塞其他仓库开发 |
| 全项目继续推进规则 v1.5 | onevue-webflux | Draft PR #2555 | 文档规则独立，不依赖业务代码 |
| Admin 菜单/按钮审计 | onevue-admin | scanner、显式绑定、只读菜单快照 reconciliation 已在 main 有实现；需补真实快照和运行验收 | 前端静态分析独立；真实快照/后端授权核验依赖 Backend 只读契约 |
| Admin AI Dev/Studio E2E | onevue-admin | main exact-head CI 有 HTTP 500、页面/菜单 surface、non-admin 401、媒体依赖等失败；build/typecheck/部分 guard tests 成功 | AI Dev 500 需 Backend 日志；Admin UI/fixture 可独立定位 |
| Ops core-impact 与 signer | onevue-ops | core_impact 已接入 agentctl；APPLIED signer 的 commit/tree equality 校验和测试已存在；尚需 exact-head 运行验收 | Python 单测独立；live Runner 验收依赖 Ops Runner 可用 |
| Ops 双轨验收策略 | onevue-ops | Draft PR #138；本地/在线证据规则已对齐；当前 Actions jobs 无 steps/logs | 规则文档独立；Runner/Actions 诊断单独排查 |
| 公共验收规则与项目地图 | onevue-code-history | Draft PR #77 | 文档独立，与产品代码并行 |
| Mobile typecheck + H5 CI | uniapp-master | Draft PR #1；新增两个独立 job；首次 Actions run 未取得 steps/logs，状态 NOT_VERIFIED | 不依赖 Backend，可独立恢复 CI 诊断并推进移动端开发 |

## 4. 强制调度规则

1. 每轮列出全部项目和仓库的最新 main SHA、开放 PR、开放 issue、最近 CI 与阻塞状态。
2. 为任务建立依赖 DAG，依赖边必须写明具体契约/文件/服务/数据条件；“同属 OneVue”“同一优先级”不是依赖理由。
3. 无依赖任务必须并行分析、设计、实现、测试和验收；不要把多个项目排成串行队列。
4. 存在依赖时通过版本化 DTO/OpenAPI/event/schema、Stub、Mock、Contract Test 先推进可独立部分。
5. 一项失败只阻塞该项及真实下游依赖；不取消其他仓库、其他 suite 或其他无依赖项目的执行。
6. 独立仓库使用独立分支/PR/证据；跨仓契约由 Code History 记录统一版本和消费方。
7. 不得为了“并行”让多个工作流同时覆盖同一个共享文件、Schema 或配置；共享资源通过 owner、锁或协调提交避免竞争。
8. Vben 明确暂停；未收到恢复指令前不将其纳入活动队列。

## 5. 环境和数据边界

- 所有项目按全新开发环境处理，不考虑生产环境，也不为旧生产/测试/开发环境保留兼容要求。
- 项目自有数据库、Schema、测试数据、字典、文件、API、配置和模块均可按目标架构修改、迁移、清空或重建。
- 仍须验证数据转换、事务一致性、租户隔离、幂等、安全权限和密钥保护；不允许将项目外部真实账户、第三方数据或共享凭证视为可任意删除的项目数据。
- 只维护本地、开发、集成和 CI 环境的启动/重建/验收流程，不建立生产发布或生产回滚工作流。

## 6. 本文件的验收状态

本文件是调度与依赖索引，不是代码测试报告。更新本文件不表示各仓库代码已通过验收。每个工作流的 PASS/FAIL/NOT_RUN/NOT_VERIFIED 必须引用其仓库、完整 SHA、命令、退出码、测试数和原始日志/证据。
