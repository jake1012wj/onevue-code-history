# 2026-12-17 权限治理与本地 E2E 配置继续推进（第 14 轮）

## 1. 本轮确认的 E2E 真实状态

### 前端 PR #552 的最终可核验结果

- PR #552：已关闭，未合并。
- HEAD：`2e203a5ddf4eeec8d167df475f484e251a5f3c1f`
- Workflow：`49914488429`（frontend-ci #3464）。
- Typecheck and build：SUCCESS。
- Admin page standard unit tests：SUCCESS。
- Changed admin page standard：SUCCESS。
- Authenticated AI Development Workbench isolation E2E：FAILURE。
  - `Load local runner E2E configuration)：SUCCESS。
  - `Verify AI Dev E2E proxy configuration)：FAILURE。
  - 认证凭据校验、依赖安装、Playwright、登录预检和全部业务 E2E：SKIPPED。
- Authenticated AI Studio and video E2E：FAILURE。
  - 配置加载：SUCCESS。
  - `Verify E2E proxy configuration)：FAILURE。
  - 凭据校验、Playwright、前端启动、业务 E2E：SKIPPED。

结论：加载脚本执行成功，但代理地址没有解析出来。业务 E2E 没有运行，不能记为业务 PASS，也不能记为业务用例 FAIL。真实阻断是 onevue-mac Runner 没有通过服务环境把本地私有配置文件入口交给 Job，或该入口未指向有效文件。

### 前端 PR #555：Runner 配置入口诊断

- URL：https://github.com/jake1012wj/onevue-admin/pull/555
- Branch：`fix/e2e-runner-config-pointer-diagnostics-20261217`
- HEAD：`c90e57b2f8b32b779d47269981b168fe5806f746`
- Base：`166d25d2cbd2315a9624aa67db211ea94cd389ba`
- 只修改 `.github/workflows/frontend-ci.yml`。
- 两组 E2E resolver 已统一：
  - 均支持 `ONEVUE_E2E_ENV_FILE` 或 `ONEVUE_OPS_ROOT`。
  - 均支持 `ONEVUE_E2E_GATEWAY` → `E2E_PROXY_ORIGIN`。
  - 均支持 tenantAdmin 字段映射。
  - GitHub 非空覆盖优先，其次 Runner 环境，再到本地私有文件。
- 新增脱敏来源诊断：只输出 GITHUB_VARIABLE / RUNNER_ENVIRONMENT / LOCAL_ENV_FILE / MISSING、入口是否设置和解析到的键名；不输出路径或值。
- 缺代理时明确区分 Runner 服务没有配置文件入口，还是入口存在但文件缺少网关键。
- Workflow `49915633305`（frontend-ci #3469）：
  - Typecheck and build：SUCCESS。
  - Admin page standard unit tests：QUEUED。
  - Changed admin page standard：QUEUED。
  - AI Dev isolation E2E：QUEUED。
  - AI Studio/video E2E：QUEUED。
- PR 保持 Draft，未合并。

剩余本机接入动作：onevue-mac Runner 服务环境需设置 `ONEVUE_OPS_ROOT` 指向现有 onevue-ops 根目录，或 `ONEVUE_E2E_ENV_FILE` 指向本机私有文件。真实路径和凭据不需要发送到聊天或写入仓库。仓库代码不能远程替用户修改本机 launchd Runner 服务环境。

## 2. 前端菜单 BUTTON 双向对账

### MenuPage 源码操作清单

复核 `tools/fixtures/menu-page-action-classification.example.json` 与 AST 扫描器：

10 个 MENU_BUTTON 写操作：
1. `menu.inline-sort-change`
2. `menu.row-edit`
3. `menu.row-disable`
4. `menu.row-enable`
5. `menu.row-delete`
6. `menu.create-child`
7. `menu.create-button-node`
8. `menu.save-sort`
9. `menu.toolbar-create`
10. `menu.form-submit`

8 个 NOT_MENU_BUTTON 操作：
- toolbar refresh / expand / collapse / query toggle / columns
- data-policy navigation
- dialog cancel
- form cancel

10 个写操作当前 manifest 的 `menuId` 全部为 null。这代表已识别源码操作与权限证据，但尚未通过可信菜单快照确认其所属 MENU。不得根据 route=menus 或 permission code 自动猜测 MENU id，也不得自动创建重复 BUTTON 记录。多个 UI 操作共用 `system:menu:edit` 可能对应同一 BUTTON 节点，需结合真实快照核验。

### 前端 PR #554：快照身份 fail-closed

- URL：https://github.com/jake1012wj/onevue-admin/pull/554
- Branch：`fix/authz-menu-snapshot-identity-mainline-20261217`
- HEAD：`491e022ff893688b57800713df65c9a0664c47c1`
- Base：`166d25d2cbd2315a9624aa67db211ea94cd389ba`
- 4 files changed。
- 对账核心要求非空 tenantId + revision；缺少任一项返回 `NOT_VERIFIED / SNAPSHOT_IDENTITY_INCOMPLETE)。
- 报告 schemaVersion 升为 3，明确身份字段完整不等于签名或来源已验证。
- CLI 缺快照/身份不全退出 2；存在任何 finding 退出 1；仅零 finding 退出 0。
- 修复扁平菜单快照识别：直接子 BUTTON 根据 parentId 检索，不依赖嵌套 children。
- 增加快照缺 tenantId、扁平节点权限码不匹配等回归测试。
- Workflow `49915254023`（frontend-ci #3468）：Typecheck/build、标准单测、页面标准检查当前 QUEUED。
- PR 保持 Draft，未合并。

### 前端 PR #553 处置

PR #553 因创建时 main 并发前进，分支基线落后；已关闭未合并，由基于最新 main 的 PR #554 替代。后续只跟踪 #554。

## 3. 后端新增可信租户菜单快照接口

### PR #2011

- URL：https://github.com/jake1012wj/onevue-webflux/pull/2011
- Branch：`feat/authz-menu-catalog-snapshot-20261217`
- HEAD：`71d66b65b7896397ab47bd2f5531cf81bd261a1b`
- Base：`65a0101a3fbf39d68130fe948d9d1f7681c71771`
- 新增 `GET /system/audit/menu-catalog/snapshot)。
- 仅 `system:audit:menu` 可访问；无客户端 tenantId 参数。
- tenantId 由 `TenantContext.requireTenantId()` 获取。
- 复用 `OnevueMenuService.findAllForTenant(tenantId)`，返回当前租户及 GLOBAL 作用域所有未删除节点，保留孤儿和父级缺失节点。
- 返回字段：id、parentId、name、path、component、type、permission、status、scopeType、tenantId、hidden。
- revision 为上述节点核验字段与 tenantId 的确定性 SHA-256；它是内容哈希，不是数据库事务版本号。
- 不返回角色 grants 或数据策略，不执行任何写操作；原 `/menu-catalog` API 保持原契约。
- 增加 Service tenant context、DTO 字段、Controller 无客户端租户参数和响应式 method-security 测试。
- Workflow `49916127666`（backend-ci #11446）：
  - Alert adapter security smoke：QUEUED
  - Unit tests：QUEUED
  - PostgreSQL integration：QUEUED
- PR 保持 Draft，未合并。

该接口与前端 #554 快照契约对接后，可导出真实 tenantId/revision/MENU/BUTTON 快照；仍需用真实调用结果填充 MenuPage 10 个操作的显式 menuId 绑定。

## 4. 已合并权限修复及验收边界

### 后端 PR #2010
- 已合并，merge commit：`71459c455ed5b5e9eaf0174e0cec8946c2cc7272)。
- 当前 main 最新提交：`65a0101a3fbf39d68130fe948d9d1f7681c71771)，提交标题为菜单审计目录保留孤儿节点。
- Workflow `49908549927)：Unit tests SUCCESS，3122 tests / 0 failures / 0 errors / 5 skipped。
- PostgreSQL integration、Alert adapter security smoke 仍 QUEUED。
- PostgreSQL 双租户隔离、软删除、孤儿节点真实读回、HTTP 授权仍 NOT_VERIFIED。

### 后端 PR #2009
- 已合并，merge commit：`182a1d18806ae6396af486f08366638fdd9a14e9)。
- 方法级响应式授权测试已进入 main；不是 HTTP WebTestClient 端到端验收。
- Workflow `49907873812) 的 Unit tests、PostgreSQL、Security Smoke 仍 QUEUED。
- HTTP 403、客户端 tenantId 覆盖、旧菜单接口授权回归仍 NOT_VERIFIED。

### onevue-ops PR #135
- 已合并，merge commit：`0d1392fb32f382e2901e15e3fa567f50b96e2013)。
- main 已包含 ONEVUE_E2E_GATEWAY → E2E_PROXY_ORIGIN 和 tenantAdmin → 非平台管理员 E2E 变量映射，以及回归测试。
- CI 运行 `49913772235) 与 main push `49914405510) 的 Jobs API 均没有可用 steps/logs（BlobNotFound），不能归因为代码测试失败，也不能记 PASS。
- 本地 Python 测试仍 NOT_RUN。

## 5. 当前门禁矩阵

| 项目 | 当前状态 |
|---|---|
| #555 Typecheck/build | SUCCESS |
| #555 标准单测 / 页面标准 / 两组 E2E | QUEUED |
| #554 全部基础 Job | QUEUED |
| #2011 单测 / PostgreSQL / Security Smoke | QUEUED |
| #2010 单元测试 | SUCCESS（3122/0/0/5 skipped） |
| #2010 PostgreSQL / Security Smoke | QUEUED |
| #2009 全部 Job | QUEUED |
| #135 CI | CI_EXECUTION_UNVERIFIED；本地测试 NOT_RUN |
| MenuPage 10 个写操作的真实 MENU id 绑定 | NOT_VERIFIED |
| 真实同租户同 revision 快照 | 待 #2011 验收与导出 |
| 角色授权及数据权限回归 | NOT_VERIFIED |

## 6. 下一步

1. 跟踪 #555 的基础 Job 与两组 E2E，确认 proxy source diagnostics。
2. onevue-mac Runner 服务配置 ONEVUE_OPS_ROOT 或 ONEVUE_E2E_ENV_FILE 后，重新执行认证 E2E；仅看配置键名和存在性，不打印秘密。
3. 跟踪 #554 快照身份 fail-closed 与扁平快照测试。
4. 跟踪 #2011 单测、HTTP 授权和 PostgreSQL；接口通过后导出真实快照。
5. 对 MenuPage 10 个写操作逐项确定 menuId；把共用 permission code 的多个操作正确关联同一 BUTTON，不制造重复 BUTTON。
6. 完成双向核对：页面操作→MENU/BUTTON，MENU/BUTTON→页面真实引用；核验 type=3、parentId 直接指向 type=2 MENU、permission、scope、status、重复码、孤儿节点。
7. 完成后端双租户隔离、软删除、孤儿节点读回和 HTTP WebTestClient 测试。
8. 所有新 SHA 重新验收；旧 SHA 的 PASS 不继承到新 SHA。

## 总体结论

本轮从 E2E 实际执行记录确认：配置 loader 成功，但两组认证 E2E 都在代理预检失败，业务测试全部跳过；因此必须由本机 onevue-mac Runner 服务显式提供本地私有配置入口。权限治理方面，前端扫描器现在将不完整快照 fail-closed，后端新增可信租户快照 API，为真实 MENU/BUTTON 双向对账补齐数据入口。后端 #2009/#2010 与 Ops #135 已合并，但未完成的 PostgreSQL、HTTP 和本地 Runner 验收仍保持 NOT_VERIFIED/QUEUED。
