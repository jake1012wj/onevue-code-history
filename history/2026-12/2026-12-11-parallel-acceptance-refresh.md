# 2026-12-11 验收与开发并行复核（第二轮）

## 本轮核对基线

| 仓库 | 当前主线 HEAD | 本轮观察 |
|---|---|---|
| Backend | `cc8cfa7fcbc46610bd57bcebe72bc29e483cc974` | 菜单 API 调用方 PR #1651 已合入 |
| Admin | `ca291947a147a01e90df10a52daf3c0cec810148` | E2E 独立 suite 执行门禁修复 #438 已合入 |
| Ops | `3b5a4eb34c3151fb7a656dbc43cd89242d3bf0fb` | 最近可见主线 CI 仍失败，日志不可取回 |
| Code History | `a0d99f682f3d6d72dae663d95c02eebd62421a8b` | 本记录以此为父提交 |

## Backend

- PR #1651（菜单 API 调用方说明）已合入，合入后的主线提交：`cc8cfa7fcbc46610bd57bcebe72bc29e483cc974`。
- 合入后 Backend CI Run `48731670421` 状态为 `pending`；Jobs API 当前返回空数组，没有可核验的 Job steps 或测试数。
- 因此本轮状态为 **PENDING / NOT_VERIFIED**，不能记为 PASS。
- 本轮读取主线 `MenuController.java`，确认新增的菜单调用方说明已落在主线；本轮未执行 Maven、PostgreSQL、Redis 或本地 DSH 验收。

## Admin

- Admin main：`ca291947a147a01e90df10a52daf3c0cec810148`。
- Main CI Run `48726542622`：
  - `Admin page standard unit tests`：Job `149785306729` completed / success。
  - `Typecheck and build`：queued。
  - `Changed admin page standard`：queued。
- 该结果只证明单元测试 Job 成功；Typecheck/build 与 changed-page Job 尚无执行结果，整个 Run 不得标记为 PASS。
- 旧 Admin 功能分支 `feat/menu-data-policy-editor-20261210` 相对当前 main compare：ahead 6 / behind 2，状态 diverged。由于违反最新基线要求，本轮不直接开 PR、不合并；需从最新 main 重建或完成可审查的 rebase 后再验收。
- 诊断型 PR #439 已关闭，未修复 AI Chat Provider registry 请求观测差异；不得作为产品修复。
- 本轮未执行本地 TypeScript、ESLint、Playwright 或浏览器 trace/HAR 采集。

## Ops

- 最近可见 Ops CI Run `48595849642` completed / failure。
- 四个 Job 均失败：JSON schema、Python compile、Python unit tests、Bash deployment script regression。
- 四个 Job 的日志下载均返回 BlobNotFound；当前没有 steps、测试明细或日志内容可用于定位根因。
- 结论：**FAIL（工作流状态） / NOT_VERIFIED（源码根因）**。不将日志缺失推断为源码问题，也不盲目重复触发 CI。
- 本地 Ops Runner / DSH 本轮未执行。

## 过期分支隔离

- Backend 分支 `fix/user-status-auth-version-outbox-20261210` 相对当前 main：ahead 31 / behind 184，compare 状态 diverged。该分支不得直接作为当前开发或验收基线；其中的改动需要按 Code History 功能契约拆分、从当前 main 重建并逐项复验。
- Admin 菜单数据策略编辑分支同样 behind 2，不得将其旧基线直接提交为最新 PR。
- 历史分支仅作变更证据与经验来源，不作为当前主线状态的替代。

## 本轮推进结论与下一步

1. Backend #1651 已进入主线，但 CI pending；继续等待真实执行结果，不重复创建相同调用方注释 PR。
2. Admin 单元测试 Job 已成功，其他 Job queued；继续追踪 TypeScript/build 与 changed-page 结果。菜单数据策略编辑功能从当前 main 重建，不能绕过 behind 检查。
3. Ops 保留失败状态并等待可用日志或本地 Runner 证据；不猜测根因、不盲目 rerun。
4. 继续以权限模块为优先，先复核 Code History 中的授权执行契约和实际 main 源码。GLOBAL/TENANT 菜单权限目录、事务与撤权核心行为在完整方案评审和批准前不修改。
5. 所有接口新增或修改仍须在 Controller 方法 Javadoc 或 Swagger Operation 上方写明经源码核实的调用位置；未找到调用方时明确写待核实。
6. 本轮只完成 GitHub 主线、分支 compare、CI Job 元数据和源码静态核对；没有声称本地 DSH、Maven、Playwright、数据库集成测试或浏览器运行时验收通过。

## 证据链接

- Backend #1651：https://github.com/jake1012wj/onevue-webflux/pull/1651
- Backend 合入提交：https://github.com/jake1012wj/onevue-webflux/commit/cc8cfa7fcbc46610bd57bcebe72bc29e483cc974
- Backend CI：https://github.com/jake1012wj/onevue-webflux/actions/runs/48731670421
- Admin #438：https://github.com/jake1012wj/onevue-admin/pull/438
- Admin CI：https://github.com/jake1012wj/onevue-admin/actions/runs/48726542622
- Ops CI：https://github.com/jake1012wj/onevue-ops/actions/runs/48595849642
- Admin 旧分支 compare：https://github.com/jake1012wj/onevue-admin/compare/ca291947a147a01e90df10a52daf3c0cec810148...feat/menu-data-policy-editor-20261210
- Backend 旧分支 compare：https://github.com/jake1012wj/onevue-webflux/compare/cc8cfa7fcbc46610bd57bcebe72bc29e483cc974...fix/user-status-auth-version-outbox-20261210
