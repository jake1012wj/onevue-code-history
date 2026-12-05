# System、File、BPM 模块功能历史复核（2026-12-04）

## 1. 复核范围与证据等级

本记录复核 code-history PR #3 中的三份模块说明：`code/backend/system.md`、`code/backend/file.md`、`code/backend/bpm.md`。本轮通过 GitHub 文件读取核对文档内容、文档 Blob SHA、PR 文件清单和源仓库最近提交。

源仓库提交核对：

| 仓库 | 本轮可见最新提交 | 对应文档登记版本 | 结论 |
|---|---|---|---|
| onevue-webflux | `964229da7c01119952fe0f4b7b44790997cbb01d` | `964229da7c01119952fe0f4b7b44790997cbb01d` | 一致 |
| onevue-admin | `35ac8ff8c4dcee98c6dd2ebe46859e58fbf14312` | `35ac8ff8c4dcee98c6dd2ebe46859e58fbf14312` | 一致 |
| onevue-ops | `036a99e2d81d7934b0d396855d65e529f571fb2a` | `036a99e2d81d7934b0d396855d65e529f571fb2a` | 一致 |

注意：仓库最新提交列表核对不等同于逐个源码文件重新读取。以下复核结论分为“文档内部一致性”和“源码逐项验收”；没有直接读取源码的项目不得升级为源码已验证。

## 2. System 模块

文档：`code/backend/system.md`  
本轮读取的文档 Blob SHA：`6a9351bd08eb3cc7c28c3953b6360ab93c481a64`

### 已记录的功能域

- 用户、租户和用户租户关系；
- 组织、公司、岗位、区域；
- 角色、权限码、角色授权、菜单树；
- 字典类型与字典数据；
- 平台配置、密钥引用/版本和安全审计；
- 国际化资源；
- 数据范围策略；
- 站内消息与收件箱；
- 会话、操作审计、菜单审计、用户审计和内部指标；
- 数据库元数据管理入口；
- 菜单与权限迁移。

### 已知边界

- AI Configuration 菜单迁移到 System 菜单体系，不意味着 MCP、Plugin、Vector 的业务服务已经迁出 AI Dev。
- System 历史迁移中包含其他领域的表，不代表 System 是这些领域的永久数据 Owner。
- 前端路由键不构成后端权限；授权以 Controller 和服务端菜单/权限数据为准。
- 密钥只允许传递引用与版本，禁止明文进入普通响应和审计日志。

### 仍需补齐

| 待补项 | 需要的直接证据 | 当前状态 |
|---|---|---|
| Controller → HTTP 方法/路径 → DTO | 当前 Backend main 对应 Controller 源码 | NOT_RUN |
| 每个 API 的权限码矩阵 | Controller 注解与服务端授权配置 | NOT_RUN |
| 用户/租户/组织数据表归属 | Entity、Repository、Flyway DDL | NOT_RUN |
| 数据范围策略的查询注入点 | DataPolicy 服务及业务查询调用点 | NOT_RUN |
| Secret 轮换与审计脱敏 | Secret 服务实现和日志路径 | NOT_RUN |
| 消息收件箱越权边界 | 查询条件与权限测试 | NOT_RUN |

## 3. File 模块

文档：`code/backend/file.md`  
本轮读取的文档 Blob SHA：`48e7185427e8a6475325c97730cc7c80524cb088`

### 已记录的功能域

- 文件列表与分页；
- 上传、读取/下载、删除、复制、分享、标签和文件夹；
- UEditor 兼容上传；
- 多种 Storage Provider 及能力协商；
- 对象清单、checksum、完整性复核、孤儿候选；
- 隔离与人工审核；
- 库存扫描、一致性扫描和清理 Worker；
- AI Studio 内部输入资产统计与内部指标。

### 已知边界

- 文件 API 根路径登记为 `/file`，列表权限示例为 `system:file:list`，对象隔离审核权限示例为 `system:file:object:review`；完整权限矩阵尚未逐接口复核。
- 文件元数据可见性需要同时考虑租户、上传者、共享范围、用户授权和父业务对象。
- Range 必须走存储 Provider 的有界读取能力；不支持时拒绝，不能退化为全量读取后跳过字节。
- 文档指出 onevue-file 自身未发现独立 Flyway 目录；文件元数据表历史上来自共享 schema，不能误记为 File 已有独立迁移历史。

### 仍需补齐

| 待补项 | 需要的直接证据 | 当前状态 |
|---|---|---|
| 上传/下载/删除/分享 API 完整矩阵 | File Controller 源码 | NOT_RUN |
| 文件元数据表及索引 | Entity/Repository/平台 Flyway DDL | NOT_RUN |
| Storage Provider 注册与 fallback | Registry 和各 Provider 源码 | NOT_RUN |
| staging 与元数据事务补偿 | 上传服务实现和故障测试 | NOT_RUN |
| Range 内存上限 | Provider 接口、实现和大文件测试 | NOT_RUN |
| 孤儿清理幂等与并发锁 | Worker/Repository/锁实现 | NOT_RUN |
| Quarantine 审批权限和审计 | Controller/Service/测试 | NOT_RUN |
| CSP 与下载响应头 | WebFilter/Controller 响应实现 | NOT_RUN |

## 4. BPM 模块

文档：`code/backend/bpm.md`  
本轮读取的文档 Blob SHA：`be3ebf30cbd0868c16c542fe3ae0e682629f1563`

### 已记录的功能域

- 流程模型、BPMN XML 校验、分类、部署和重试；
- 流程定义、版本、挂起和激活；
- 流程实例、运行态和历史；
- 待办/已办任务、任务详情和办理；
- 表单关联；
- 请假示例流程；
- 流程脚本及受控测试执行；
- 流程分类树；
- 移动应用配置；
- 引擎健康和内部指标。

### 已知边界

- Flowable 查询必须显式使用租户上下文，不能只依赖前端租户过滤。
- 自定义业务表和 Flowable 引擎表应分别记录，不能将引擎数据表误写成 onevue-bpm 自有业务表。
- Flowable 与 JdbcTemplate 的组合事务必须验证事务管理器、补偿和重复提交行为，不能默认原子。
- 脚本执行需要沙箱、权限、超时和资源上限。

### 仍需补齐

| 待补项 | 需要的直接证据 | 当前状态 |
|---|---|---|
| 模型/定义/实例/任务 API 完整矩阵 | BPM Controller 源码 | NOT_RUN |
| 每个接口的 PreAuthorize 权限码 | Controller 注解 | NOT_RUN |
| Flowable tenantId 注入与查询范围 | BpmTenantContext 和 Repository/Runtime/Task/History 调用 | NOT_RUN |
| 自定义表 DDL 与 V1–V8 迁移映射 | onevue-bpm Flyway 文件 | NOT_RUN |
| 模型部署重试幂等 | 部署服务和重试测试 | NOT_RUN |
| 任务并发完成与重复提交 | Task Service 与并发测试 | NOT_RUN |
| 脚本沙箱与超时 | 脚本执行器和安全测试 | NOT_RUN |
| Flowable/业务表事务一致性 | TransactionManager 配置和故障注入测试 | NOT_RUN |

## 5. 前端模块地图复核

文档：`code/frontend/admin-module-map.md`  
本轮读取的文档 Blob SHA：`6ef791a3760dd9cda7a055787fe8a910bf9d07f6`

- 文档登记的 Frontend main SHA 与本轮仓库最新提交列表一致：`35ac8ff8c4dcee98c6dd2ebe46859e58fbf14312`。
- 文档记录 89 个 route key；该数量属于登记时路由表统计，仍需对当前 main 的 `src/pages/admin/routes.ts` 直接复核，当前状态 NOT_RUN。
- AI Assistant、AI Configuration、AI Studio、AI Dev 分域记录符合模块隔离原则；页面共用组件不改变业务归属。
- 文档列出 API 客户端、路由容器和 Blob SHA，但本轮未重新读取这些源码文件，因此不将其升级为当前源码验收通过。

## 6. 本轮结论

| 模块 | 文档读取 | 源码版本登记一致性 | API/权限/数据逐项复核 | 运行验收 |
|---|---|---|---|---|
| System | PASS | PASS（版本字符串与仓库最新提交一致） | NOT_RUN | NOT_RUN |
| File | PASS | PASS（版本字符串与仓库最新提交一致） | NOT_RUN | NOT_RUN |
| BPM | PASS | PASS（版本字符串与仓库最新提交一致） | NOT_RUN | NOT_RUN |
| Frontend 路由地图 | PASS | PASS（版本字符串与仓库最新提交一致） | NOT_RUN | NOT_RUN |

## 7. 下一轮执行计划

1. 直接读取 Backend main 的 UserController、MenuController、FileManagerController、BpmController 等源码，不再只依赖 code-history 文档。
2. 以 Controller 为入口，提取每个 API 的 HTTP 方法、路径、DTO、权限注解和租户边界。
3. 逐个追踪 Service、Repository、Entity 和 Flyway DDL，补齐数据归属和事务说明。
4. 为每个模块建立 feature_key 与 suite_key，记录命令、环境、测试结果和证据 SHA。
5. 对尚未运行的测试继续保持 NOT_RUN；未实际执行的接口、SQL 和测试不得标记 PASS。
6. 代码和 SQL 注释按项目约定使用中文，Java/TypeScript 标识符和 API 路径保持原样。

## 8. 状态声明

本文件是模块文档复核记录，不是 System、File、BPM 功能验收报告。文档读取和版本字符串核对完成；源码逐项检查、权限矩阵、数据库核验和本地运行验收仍待执行。
