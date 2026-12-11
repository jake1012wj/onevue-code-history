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
- 已读取单元测试 Job 原始日志：Node test runner 共 **18/18 pass、0 fail**。但同一 Job 内的全量页面盘点步骤是 non-blocking diagnostic，执行 `node tools/check-admin-page-standard.mjs --all` 时报告：
  - 候选页面 89；
  - 识别列表页 61；
  - 使用统一 `AdminListPage` 标准入口 5；
  - 特殊例外 1；
  - 其余 55 个列表页未满足当前标准入口/例外说明门禁，清单包含 AdminLevel、AI Configuration、AI Dev、AI Studio、BPM、用户、角色、菜单等页面。
- 因该盘点步骤明确为 non-blocking，Job 仍 success；不得把 18 项单测通过扩大解释为 61 个列表页面已达标。此项是存量页面标准化的开发欠账，需要按功能域分批评估，不应一次性机械改造特殊页面。
- 日志还显示诊断 artifact 上传因 GitHub Actions storage quota 已满而失败；这不改变单测结果，但影响后续诊断附件保留。
- `Typecheck and build` 与 `Changed admin page standard` 仍 queued，整个 Run 不得标记为 PASS。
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
2. Admin 单测 18/18 已通过，但全量页面规范盘点暴露 55 个列表页标准化欠账；先按 AI Dev、AI Studio、系统管理等功能域拆分，评估共用框架适配与特殊交互例外，再分批开发和验收。其他 CI Job queued，继续追踪。
3. Admin 菜单数据策略编辑功能从当前 main 重建，不能绕过 behind 检查。
4. Ops 保留失败状态并等待可用日志或本地 Runner 证据；不猜测根因、不盲目 rerun。
5. 继续以权限模块为优先，先复核 Code History 中的授权执行契约和实际 main 源码。GLOBAL/TENANT 菜单权限目录、事务与撤权核心行为在完整方案评审和批准前不修改。
6. 所有接口新增或修改仍须在 Controller 方法 Javadoc 或 Swagger Operation 上方写明经源码核实的调用位置；未找到调用方时明确写待核实。
7. 本轮只完成 GitHub 主线、分支 compare、CI Job 元数据、Admin Job 原始日志和源码静态核对；没有声称本地 DSH、Maven、Playwright、数据库集成测试或浏览器运行时验收通过。

## 证据链接

- Backend #1651：https://github.com/jake1012wj/onevue-webflux/pull/1651
- Backend 合入提交：https://github.com/jake1012wj/onevue-webflux/commit/cc8cfa7fcbc46610bd57bcebe72bc29e483cc974
- Backend CI：https://github.com/jake1012wj/onevue-webflux/actions/runs/48731670421
- Admin #438：https://github.com/jake1012wj/onevue-admin/pull/438
- Admin CI：https://github.com/jake1012wj/onevue-admin/actions/runs/48726542622
- Ops CI：https://github.com/jake1012wj/onevue-ops/actions/runs/48595849642
- Admin 旧分支 compare：https://github.com/jake1012wj/onevue-admin/compare/ca291947a147a01e90df10a52daf3c0cec810148...feat/menu-data-policy-editor-20261210
- Backend 旧分支 compare：https://github.com/jake1012wj/onevue-webflux/compare/cc8cfa7fcbc46610bd57bcebe72bc29e483cc974...fix/user-status-auth-version-outbox-20261210
