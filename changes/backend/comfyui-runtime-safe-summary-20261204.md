# ComfyUI 脱敏运行环境摘要接口

日期：2026-12-04

## 背景与目标

ComfyUI 版本化运行配置已有只读管理 API。版本详情会返回 endpoint URL、连接参数及凭据是否配置等实例级信息，不适合作为通用环境卡片的查询来源。本次新增独立摘要接口，供管理页面展示活动版本与资源概况，避免概览场景读取实例连接信息。

## 变更范围

- 后端分支：`feat/comfyui-runtime-safe-summary-20261204`
- 基线：`onevue-webflux/main`，提交 `cadaf069fb10b7cdbdc7a2ddea6744f14c125dc6`
- 新增 `GET /ai/v1/studio/comfyui/runtime-config/summary`。
- 复用 `ai:config:comfyui:runtime:read` 权限，不新增权限或扩大现有授权。
- Repository 通过 R2DBC 聚合查询活动版本的实例总数、启用实例数和已配置凭据引用数量。
- 响应仅包含活动版本 ID / 版本号、generation、实例统计和更新时间。
- SQL 不查询 endpoint_url、secret_ref 原文、secret_version 或 runtime_options。
- DTO 不包含 endpoint、Secret 引用、运行参数字段；版本详情 API 保持原有管理读取语义。

## 测试设计

新增 `ComfyUiRuntimeConfigurationControllerTest.returnsEnvironmentSummaryWithoutEndpointOrSecretReferenceFields`：
- 验证摘要响应映射。
- 反射断言摘要 DTO 不含 endpointUrl、secretRef、runtimeOptions、secretVersion 字段。
- 验证摘要接口使用 `ai:config:comfyui:runtime:read` 权限。

## 验收状态

| 检查项 | 状态 | 说明 |
|---|---|---|
| Controller / Repository 静态回读 | PASS（静态审阅） | 核对接口、SQL 查询列、DTO 与权限 |
| Maven 编译 | NOT_RUN | 当前会话无本地仓库 checkout / Maven 执行环境 |
| Controller 单测 | NOT_RUN | 已新增测试，未执行 |
| PostgreSQL / R2DBC 集成 | NOT_RUN | 未连接专用测试数据库 |
| JWT 权限联调 | NOT_RUN | 未连接认证运行环境 |
| CI | PENDING / 待 PR 触发 | 尚未创建 PR 前不宣称执行通过 |
| 前端接入 | NOT_RUN | 本次只提供后端安全摘要接口，后续单独接入 |

## 安全与后续边界

- 该摘要是环境概览接口，不替代受限的版本详情和审计接口。
- 本次不开放配置写入、候选验证、发布、回滚或 ComfyUI 网络探测。
- endpoint URL 数据格式校验不等同 SSRF 防护；未来发布/探测服务仍必须完成 DNS 全答案校验、连接目标 pinning、DNS rebinding 防护和重定向策略。
- 未执行的测试继续标记 NOT_RUN；PR 保持 Draft，等待 exact-HEAD CI 与本地验收。


## Exact-HEAD CI 触发记录（2026-12-04）

- PR #1342 当前 HEAD：`697a033aff86f6e2e11c139d0191767bda708361`。
- Backend CI Run #8290：`47356885036`，状态 QUEUED。
- Alert adapter security smoke Job `145123686663`、PostgreSQL integration tests Job `145123686895`、Unit tests Job `145123687117` 均 QUEUED，尚未出现执行步骤和测试结果。
- 本地 Maven / 单测 / PostgreSQL / JWT 权限联调：NOT_RUN；PR 保持 Draft。


## 验收文档同步后的最新分支状态（2026-12-04）

- 为保持仓库验收记录完整，分支追加验收记录提交：`04fb90926b9799c59ad500d53a727b3ed142f5bb`；这是当前 PR #1342 最新 HEAD。
- Run #8290（`47356885036`）对应此前业务代码 HEAD `697a033aff86f6e2e11c139d0191767bda708361`，三个 Job 当时均 QUEUED，不能视为最新 HEAD 的验收结果。
- 对最新 HEAD `04fb90926b9799c59ad500d53a727b3ed142f5bb` 查询 pull_request workflow runs 暂无记录；当前 exact-HEAD CI 状态为未见触发记录，不得沿用旧 HEAD 的排队状态作为新 HEAD 结果。
- Maven / 单测 / PostgreSQL R2DBC / JWT 权限联调仍 NOT_RUN。


## 最新 HEAD CI 与代码审查复核（2026-12-04）

- 当前 PR #1342 HEAD：`04fb90926b9799c59ad500d53a727b3ed142f5bb`。
- 最新 Backend CI Run #8291：`47357205972`，状态 `pending`；Jobs 查询为空，尚无测试步骤或结果。
- 旧 Run #8290 只对应旧业务 HEAD `697a033aff86f6e2e11c139d0191767bda708361`，不可作为最新 HEAD 的验收证据。
- 最新 HEAD combined status 无状态项；不得标记 PASS。
- 与基线比较共 5 个提交，PR 变更只涉及 Controller、Repository、Controller 测试和验收文档，没有修改既有 V270 migration。
- 静态复核确认摘要 SQL 没有读取 endpoint_url、secret_ref 原文、secret_version、runtime_options；权限仍复用 `ai:config:comfyui:runtime:read`。
- 仍需核实基础迁移中的表/列定义并执行专用 PostgreSQL/R2DBC 测试。Maven、单测、PG 集成、JWT 权限联调均 NOT_RUN；PR 保持 Draft。


## PostgreSQL Repository 集成测试补充（2026-12-04）

- 新增 `ComfyUiRuntimeConfigurationRepositoryIT`，通过项目既有 `IntegrationTestEnvironment.r2dbc` 连接专用测试数据库。
- 测试执行 `findSummary()` 并检查摘要计数的非负性、启用数/凭据引用数不超过实例总数，以及无活动版本时的零计数语义。
- 测试只读，不修改 V270 不可变版本/实例数据或全局活动指针。
- 提交：`1297c2b18d68ad0aa5a3a7fd1528f977f974d625`。
- 测试尚未执行，PostgreSQL/R2DBC 仍为 NOT_RUN；必须等待最新 HEAD 的 PostgreSQL integration job 提供执行证据。


## PostgreSQL 集成测试接入修复（2026-12-04）

- 根 POM 默认 Surefire 排除 `*IT.java` 和 `integration` 组；PostgreSQL 集成 workflow 使用显式 `-Dtest` 列表覆盖默认排除。
- 审查发现新增 `ComfyUiRuntimeConfigurationRepositoryIT` 未加入 workflow 显式测试列表，存在“测试文件已提交但 CI 永不执行”的验收缺口。
- 已在 `.github/workflows/backend-ci.yml` 新增独立 `ComfyUI runtime summary PostgreSQL IT` 步骤，显式运行该测试类，并清空 Surefire integration 排除组。
- 修复提交：`bd436952852d8c82e69ea623df87cec15fbc6b06`。
- 旧 Run #8294（`47358352174`）最终状态为 cancelled、Jobs 为空，head 仍是前一提交 `f141c8dab271dddf9fdd915ba9d82cb6589b967d`。
- 最新 workflow 修改 exact-HEAD CI 尚待触发和执行；测试仍 NOT_RUN，不能标记 PASS。


## 接入修复后的最新 CI 状态（2026-12-04）

- 工作流接入修复后当前 PR HEAD 为 `ffb7306d3e8b966c892b784ebdf0e745b8f86ced`。
- 对应 Backend CI Run #8296：`47358926989`，状态 `pending`；Jobs API 当前返回空数组，没有可核验 Job / Step / 测试结果。
- Run #8294 已确认 cancelled，不能记为失败测试或成功测试。
- 最新 HEAD 已包含专用 PostgreSQL IT 执行步骤，但该步骤尚无实际执行证据。
- Maven / Controller 单测 / PostgreSQL Repository IT / JWT 权限联调：NOT_RUN。
