# AI Dev 部署环境自动发现诊断（Backend PR #1341）

日期：2026-12-04

## 目标

为 AI 配置菜单提供 AI Dev 当前部署环境的安全只读状态。配置从 Spring Environment 读取，覆盖 YAML、环境变量以及已加载的 Nacos 合并结果；接口只返回布尔状态，不暴露原始配置。

## 功能实现

- 新增 `GET /ai-dev/v1/runtime/diagnostics`。
- 只读报告模型服务地址和 Planner Model Route 是否配置。
- 只读报告 Worker 签名、可信 Worker 注册表、Patch Apply 状态。
- 只读报告 Test Execution Dispatch / Trust / Grant 状态。
- 只读报告 Worker HMAC Secret、Key ID、Test Execution Secret Ref / Key ID 是否存在。
- 不返回地址、模型路由值、租户/Worker/Runner/项目/工作区标识、工作目录、命令参数、Secret Ref 或 Secret 明文。
- 权限兼容 `ai:dev:workbench:read`、`ai:config:provider:read`、`ai:dev:model-provider:read`、`ai:model-provider:read`。
- 新增测试覆盖缺省配置、配置存在性、能力开关、敏感信息不出现在 JSON、路由和权限契约。

## 安全边界

诊断信息只表示配置存在或开关状态，不代表 Worker / Shell / 网络 / Git 写入能力通过验收。MCP 执行仍关闭；Worker 执行仍需沙箱、审批、网络策略和审计。

## 文件

- `onevue-ai-dev/src/main/java/com/onevue/ai/dev/controller/AiDevRuntimeDiagnosticsController.java`
- `onevue-ai-dev/src/test/java/com/onevue/ai/dev/controller/AiDevRuntimeDiagnosticsControllerTest.java`
- `doc/acceptance/AI_DEV_RUNTIME_DIAGNOSTICS_20261204.md`

## 提交记录

- `0ebbf05028238a9dc28db1c21a99b9257c070ce8`：Controller 初始实现。
- `b14d419b00398c71e04e8be78de7b81b1d407ca6`：测试。
- `aea613c074dca23eb75c5610ccd951801d6e9ab7`：修正测试 Map 集合构造。
- `486d259f9dfbcab0bf74b4dd38a1971ca3741248`：修正授权配置键。
- `c4bdb5ea538e341dc8778db70dd079fcf71008aa`：补充 Key ID 状态。
- `fa5fb844d578993765dd1719dad65f64fe641e2d`：开放 AI 配置读取权限。
- `373d007d9ce01be2320e9545e8a9aa3a2e24c095`：权限测试更新。
- `aee404583d91b03177d1e863b6f6f1d57fa03974`：兼容旧模型供应商读取权限。
- `e6f037c9f846dafa4ebce1521991e1d44ccfc3e5`：权限测试最终更新。
- 验收文档提交：`9a366446bdbab053782c218d080c374434ff4836`。

## PR / 验收

- Backend PR #1341：OPEN / DRAFT / 未合并。
- 最新业务 HEAD：`e6f037c9f846dafa4ebce1521991e1d44ccfc3e5`。
- CI Run #8281（`47351747705`）发生于前一 HEAD，状态 pending，Jobs API 暂无 Job 记录。
- 最新业务 HEAD 的 exact-HEAD CI 待触发/复核。
- Maven 编译、单测、权限联调：NOT_RUN。


## Latest exact-HEAD CI

- Backend PR #1341 exact-head run #8284：`47352093059`，状态 PENDING，Jobs API 当前 0 jobs；无测试执行证据。
- 记录状态的验收文档提交：`c71b4d2ac79ee9e193a2b08e13f8537846510528`。
- Maven 编译、单元测试和权限联调仍 NOT_RUN。
- PR 保持 OPEN / DRAFT / 未合并。


## Exact-HEAD CI #8285 复核

- 最新 Backend PR #1341 HEAD：`c71b4d2ac79ee9e193a2b08e13f8537846510528`。
- Run #8285：`47352267063`，PENDING；Jobs API 返回 0 jobs，暂无测试步骤。
- 不标 PASS；Maven 编译、单测和权限联调仍 NOT_RUN。


## 2026-12-04 联合验收状态更新

- 前端 PR #370 已消费本诊断接口，后端 PR #1341 仍 OPEN / DRAFT / 未合并。
- 后端 exact-HEAD Run #8285（`47352267063`）为 PENDING，Jobs API 返回 0 jobs；Maven / 单测 / JWT 权限联调没有执行证据。
- 诊断接口仅返回布尔状态，MCP 执行和 Worker 写入能力仍未开放。


## 后续 CI 观测补充

- 后端验收文档更新后，PR #1341 当前业务 HEAD 为 `268d209fe5a94056363a3a24a19ffea577bccf8c`。
- exact-HEAD Backend CI Run #8286：`47352878398`，PENDING，Jobs API 0 jobs。
- 没有 Maven / 单测 / 权限测试执行证据，PR #1341 保持 Draft。


## Backend CI #8287 最新复核

- 后端 PR #1341 exact HEAD：`0f0f6a30a170d6663fa8ab97592c6d4514a9130e`。
- Run #8287 `47353178217` 持续 PENDING，Jobs API 返回 0 jobs，没有 Maven / 单测 / 权限联调执行记录。
- 本地 Maven / 单测 / JWT 权限联调：NOT_RUN。此状态按 CI 调度 / Job 初始化阻塞记录，不视为 PASS 或源码失败。
- 诊断接口继续仅返回只读布尔状态，不开放 Worker / MCP 实际执行。
- 验收文档提交：`049f7ccc27bf583273c24f828f2da18385559d7c`。


## PR 关闭及未合并状态记录（2026-12-04）

- PR #1341 于 `2026-12-04T14:31:58Z` 由仓库所有者关闭，GitHub 返回 `merged=false`；状态为 CLOSED / NOT MERGED，不代表功能验收通过或进入 main。
- 关闭前最后记录 HEAD：`049f7ccc27bf583273c24f828f2da18385559d7c`。
- Exact-HEAD Backend CI Run #8288 `47354714676` 为 PENDING，Jobs API 返回 0 jobs；push 事件未发现后续 workflow run。
- Maven 编译 / 单测 / JWT 权限联调均 NOT_RUN；不把 pending 或空 Job 列表记为 PASS。
- 本轮仅补充中文验收状态，没有修改业务源码，也没有擅自重开 PR。
- 对应验收文档：`doc/acceptance/AI_DEV_RUNTIME_DIAGNOSTICS_20261204.md`。


## 后续主分支提交链核对（2026-12-04）

- 后续核对发现，尽管 GitHub PR #1341 元数据仍显示 CLOSED / `merged=false`，仓库 Git 提交图中存在合并提交 `f601a972bbcfb5c64bfbd3273d8cc0354dcc0e81`，其父提交分别为基线 `0ca7b929631ada752f284cc9843854f655771a55` 和 PR Head `049f7ccc27bf583273c24f828f2da18385559d7c`。
- 当前后端 main 提交 `cadaf069fb10b7cdbdc7a2ddea6744f14c125dc6` 的文件树已包含 `AiDevRuntimeDiagnosticsController`、对应测试和验收文档。
- 因此当前源码基线应以 main 文件树 / 提交祖先关系为准：AI Dev Runtime Diagnostics 已进入当前 main；PR 页面状态字段与 Git 提交图存在不一致，保留记录，不再将该功能描述为尚未进入 main。
- main exact push CI Run #8289（`47354933191`）当前 PENDING，Jobs API 返回 0 jobs；Maven / 单测 / JWT 权限联调仍无实际执行证据。
