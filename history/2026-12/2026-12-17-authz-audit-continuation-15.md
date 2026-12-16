# 2026-12-17 权限治理与验收复核（第 15 轮）

## 1. 前端快照 fail-closed 已合并，发现并修正一处测试断言不一致

### PR #554

- URL：https://github.com/jake1012wj/onevue-admin/pull/554
- 已合并，PR merge commit/head：`491e022ff893688b57800713df65c9a0664c47c1)。
- main 当前 SHA：`6b2ead16d8a7b39e4172528a053f67a50bb6ce0c)。
- main 已包含：
  - 必须同时提供 tenantId + revision；
  - 缺身份时 NOT_VERIFIED / SNAPSHOT_IDENTITY_INCOMPLETE；
  - 扁平菜单节点按 parentId 查直接子 BUTTON；
  - CLI 有 finding 非零退出，缺快照/身份不完整退出 2。

### 合并前 workflow #3468

- Workflow：`49915254023)。
- Admin page standard unit tests：FAILURE。
- 日志统计：131 tests / 130 pass / 1 fail / 0 skipped。
- 唯一失败：`同租户同 revision 快照才允许生成可核验状态`。
- 原因：core 返回 `snapshot.identityVerified=true`，测试期望 `snapshot.identityComplete=true`，是字段命名不一致，不是对账算法断言失败。
- Typecheck/build 与 Changed admin page standard 当时仍 QUEUED，未取得结果。
- Artifact 上传失败另有 GitHub Actions storage quota，不影响已获取的单测日志。

### 当前 main 修正

当前 main SHA `6b2ead16d8a7b39e4172528a053f67a50bb6ce0c` 与合并提交相比有后续提交，将 core 字段统一为 `identityComplete`，与测试断言一致。
- 代码和测试当前字段一致。
- 但 main 最新 SHA 的完整回归没有新的可核验 workflow PASS；main push run #3470 为 CANCELLED / 未完成验收。
- 最新 main 回归仍 NOT_VERIFIED，不把旧 SHA 的 130/131 结果继承为当前 main PASS。

## 2. E2E 本地配置真实阻断

### PR #552 的 workflow #3464 最终结果

- HEAD：`2e203a5ddf4eeec8d167df475f484e251a5f3c1)。
- PR #552 已关闭，未合并。
- Typecheck/build、Admin page standard unit tests、Changed admin page standard：SUCCESS。
- AI Dev isolation E2E：FAILURE，配置加载 SUCCESS，但代理预检 FAILURE；凭据校验和业务用例 SKIPPED。
- AI Studio/video E2E：FAILURE，配置加载 SUCCESS，但代理预检 FAILURE；凭据校验和业务用例 SKIPPED。
- 两组业务 E2E 均未运行，不属于业务测试失败或通过。

### PR #555

- 已关闭，未合并。
- 原设计是统一两组 resolver，并增加脱敏代理来源诊断；没有进入 main。
- main 仍存在第一组和 AI Dev isolation 第二组配置解析逻辑不一致的问题。

### 本机最小配置要求

本地模板的网关字段是 `ONEVUE_E2E_GATEWAY`，值在用户本机私有配置中。
- 当前 main 的两组 E2E 最稳妥的共同运行时入口是由 onevue-mac Runner 服务直接导出 `E2E_PROXY_ORIGIN)，其值应等于私有配置中的 `ONEVUE_E2E_GATEWAY`。
- 另一种方式是让第一组通过 `ONEVUE_OPS_ROOT` / `ONEVUE_E2E_ENV_FILE` 读取私有文件；但 AI Dev isolation 第二组当前 main resolver 仍未统一，不能只依赖文件映射。
- 真实路径与凭据不需要发送到聊天或提交仓库；当前会话不能直接修改本机 launchd Runner 服务环境。

## 3. 后端可信菜单快照接口 PR #2011

- URL：https://github.com/jake1012wj/onevue-webflux/pull/2011
- HEAD：`71d66b65b7896397ab47bd2f5531cf81bd261a1b)
- Base：`65a0101a3fbf39d68130fe948d9d1f7681c71771)
- 新增受 `system:audit:menu` 保护的 `GET /system/audit/menu-catalog/snapshot)。
- tenantId 由 TenantContext 获取，不接受客户端 tenantId。
- revision 为快照核验字段的确定性 SHA-256 内容哈希，不是数据库事务版本号。
- nodes 包含当前租户与 GLOBAL 作用域全部未删除 MENU/BUTTON 节点及 parentId、permission、status、scopeType 等字段，保留孤儿节点。
- 不返回角色 grants / 数据策略，不执行写操作。
- 增加 Controller、Service、DTO、method-security 契约测试。
- Workflow `49916127666`（backend-ci #11446）：
  - Alert adapter security smoke：QUEUED
  - Unit tests：QUEUED
  - PostgreSQL integration：QUEUED
- PR 保持 Draft，未合并。

## 4. 已合并修复状态

### Backend #2010
- 已合并，merge commit：`71459c455ed5b5e9eaf0174e0cec8946c2cc7272)。
- Workflow #11443 的 Unit tests：SUCCESS，3122 tests / 0 failures / 0 errors / 5 skipped。
- PostgreSQL integration 与 Alert adapter security smoke 仍 QUEUED；双租户隔离、软删除、孤儿节点真实读回、HTTP 授权仍 NOT_VERIFIED。

### Backend #2009
- 已合并，merge commit：`182a1d18806ae6396af486f08366638fdd9a14e9)。
- 方法级响应式授权测试已进入 main，但不是 HTTP WebTestClient 端到端验收。
- Workflow #11442 的单测、PostgreSQL、Security Smoke 仍 QUEUED。

### Ops #135
- 已合并，merge commit：`0d1392fb32f382e2901e15e3fa567f50b96e2013)。
- main 已包含 E2E gateway 与 tenantAdmin 配置别名映射。
- CI 日志接口不可用，未取得可核验 steps/logs；本地 Python 测试 NOT_RUN。

## 5. MenuPage 页面操作与 BUTTON 绑定仍未完成

当前源码分类清单：
- 10 个 MENU_BUTTON 写操作：inline-sort-change、row-edit、row-disable、row-enable、row-delete、create-child、create-button-node、save-sort、toolbar-create、form-submit。
- 8 个 NOT_MENU_BUTTON：刷新、展开、收起、查询面板开关、列显隐、数据权限导航、对话框取消、表单取消。
- 10 个 MENU_BUTTON 项的 menuId 全部 null。

不能根据 route=menus 或 permission code 猜测菜单 ID，也不能为共享 `system:menu:edit` 操作机械创建重复 BUTTON。需先通过 #2011 导出真实快照，再逐条确认 MENU id、BUTTON type=3、parentId 直接关联、permission、scope、status 和反向孤儿。

## 6. 当前状态

| 项目 | 状态 |
|---|---|
| 前端 #554 快照身份门禁 | 已合并 |
| 当前前端 main 回归 | NOT_VERIFIED（最新 SHA 未取得 PASS） |
| 前端 #552 两组认证 E2E | 代理预检失败，业务 E2E SKIPPED |
| 前端 #555 resolver 统一诊断 | 已关闭未合并 |
| 后端 #2011 快照 API | Draft / CI 三 Job QUEUED |
| 后端 #2010 单测 | SUCCESS 3122 / 0 / 0 / 5 skipped |
| 后端 #2010 PostgreSQL / Smoke | QUEUED |
| 后端 #2009 HTTP / PostgreSQL | NOT_VERIFIED |
| Ops #135 | 已合并；CI 执行证据不可用，本地测试 NOT_RUN |
| MenuPage 10 项真实 menuId 绑定 | NOT_VERIFIED |

## 总体结论

前端对账器的快照身份门禁已进入 main；其合并前测试发现一个 identity 字段命名问题，后续 main commit 已统一字段，但最新 SHA 尚无完整 PASS。后端 #2011 正在补齐服务端 tenantId/revision/MENU/BUTTON 快照导出。认证 E2E 的实际阻断已收敛为 onevue-mac Runner 服务没有提供可解析的代理地址；当前 main 的第二组 resolver 仍不支持完整本地文件映射。真实菜单挂载仍待可信快照导出后逐条确认。
