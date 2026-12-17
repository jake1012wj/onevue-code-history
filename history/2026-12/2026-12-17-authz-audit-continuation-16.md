# 2026-12-17 权限治理与 CI 最新复核（第 16 轮）

## 1. 前端 main 已包含两组 E2E 配置解析统一改造

PR #555 当前 GitHub PR 元数据为 closed / merged=false，但已核验 main 当前提交：

- main SHA：`067a197a6e70666758eca1030a2691eddb156f86`
- commit message：`ci: 明确 onevue-mac 本地 E2E 配置入口 (#555)`
- main 的 `.github/workflows/frontend-ci.yml` 已包含：
  - 主认证 E2E 和 AI Dev isolation E2E 两组相同 resolver。
  - 支持 `ONEVUE_E2E_ENV_FILE` 与 `ONEVUE_OPS_ROOT)。
  - 映射 `ONEVUE_E2E_GATEWAY` → `E2E_PROXY_ORIGIN)。
  - 映射 tenantAdmin 到 `E2E_NON_ADMIN_*)。
  - GitHub 非空覆盖、Runner 环境、本地私有文件优先级。
  - 代理来源类别和入口存在性脱敏诊断。
  - 缺少配置入口与配置文件缺少网关键的不同错误提示。
- 因此按 main 实际代码和 SHA 判定功能已落地，不以 PR 元数据 merged=false 单独判断。

Main push workflow：`49916817415`（frontend-ci #3472）：
- Changed admin page standard：QUEUED，Job `153844703658)。
- Typecheck and build：QUEUED，Job `153844703814)。
- Admin page standard unit tests：QUEUED，Job `153844703984)。
- Build 完成前认证 E2E 下游尚未派生；新 SHA 验收 NOT_VERIFIED。

## 2. E2E 本机配置仍有一个必要运行时条件

此前 PR #552 workflow #3464 的两组认证 E2E 都在代理预检失败，业务用例全部 SKIPPED。
当前 main 已修复两组 resolver，但 Runner 仍必须提供私有配置文件入口：
- 在 onevue-mac Runner 服务环境设置 `ONEVUE_OPS_ROOT` 指向 onevue-ops 根目录；或
- 设置 `ONEVUE_E2E_ENV_FILE` 指向本机私有 env 文件绝对路径。

不需要发送凭据或路径。新 workflow 会输出代理来源类别和入口存在性，不输出配置值。若本机服务未设置任一入口，下一轮预检会明确报缺失入口，而不是误导为业务 E2E 失败。

## 3. 前端 #554 已合并，字段命名回归修正

- PR #554 merge commit：`491e022ff893688b57800713df65c9a0664c47c1)。
- main 后续提交 `6b2ead16d8a7b39e4172528a053f67a50bb6ce0c) 将 core snapshot 标志从 `identityVerified` 统一为 `identityComplete`，与测试断言一致。
- 当前 main `067a197a6e70666758eca1030a2691eddb156f86` 保留此修正。
- 合并前 workflow #3468 的 Admin page standard unit tests：131 tests / 130 pass / 1 fail；唯一失败是字段名断言不一致。
- main 当前 SHA 尚未取得新的完整单测 PASS；旧 SHA 130/131 不继承为新 SHA PASS。
- 前端对账器仍要求 tenantId + revision；扁平节点根据 parentId 识别直接子 BUTTON；CLI finding 非零退出。

## 4. 后端 PR #2010 PostgreSQL 集成新结果

Workflow `49908549927`（backend-ci #11443）：
- Unit tests：SUCCESS，3122 tests / 0 failures / 0 errors / 5 skipped。
- PostgreSQL integration tests：SUCCESS，758 tests / 0 failures / 0 errors / 1 skipped。
- 关键菜单/授权相关套件包括：
  - `OnevueMenuRepositoryPostgresIT`：14 tests / 0 failures。
  - `MenuPermissionMountServicePostgresIT`：23 tests / 0 failures。
  - `MenuTreeWriteLockPostgresIT`：2 tests / 0 failures。
  - `MenuDataPolicyRepositoryPostgresIT`：3 tests / 0 failures。
- Alert adapter security smoke 仍 QUEUED。
- PostgreSQL 成功只证明对应测试套件通过，不等于生产租户真实菜单快照已完成对账。

## 5. 后端 PR #2011 新增快照接口仍待验收

- URL：https://github.com/jake1012wj/onevue-webflux/pull/2011
- HEAD：`71d66b65b7896397ab47bd2f5531cf81bd261a1b)
- 新增 `GET /system/audit/menu-catalog/snapshot)，要求 `system:audit:menu)。
- tenantId 由服务端 TenantContext 提供；revision 是快照内容 SHA-256；nodes 包含 type、parentId、permission、scopeType、status 等字段及孤儿节点。
- 不接受客户端 tenantId，不返回角色 grants 或数据策略，不执行写操作。
- Workflow `49916127666`（backend-ci #11446）：
  - Alert adapter security smoke：QUEUED。
  - Unit tests：QUEUED。
  - PostgreSQL integration：QUEUED。
- PR 保持 Draft，未合并。

## 6. 已合并权限修复

- 后端 PR #2010 已合并；单测和 PostgreSQL 集成均 SUCCESS；Security Smoke 仍 QUEUED。
- 后端 PR #2009 已合并；方法级响应式授权测试不是 HTTP WebTestClient 验收；workflow jobs 仍 QUEUED。
- Ops PR #135 已合并，main `17ec7af38f102e7da58cb8b6911eafc01656e0c0` 包含 E2E 字段别名映射。Ops CI 日志接口不可用，本地 Python tests NOT_RUN。

## 7. MenuPage BUTTON 挂载仍未完成

MenuPage 源码清单仍识别 10 个 MENU_BUTTON 写操作，且其 manifest `menuId=null)；8 个刷新/视图/导航/取消操作分类为 NOT_MENU_BUTTON。

在 #2011 接口和前端 #554 快照契约通过后，需导出真实同租户快照，逐条确认：
- route/page/component 与操作 callback；
- BUTTON `type=3)；
- BUTTON `parentId) 直接指向所属 `type=2 MENU)；
- permission code 与 Controller/Service 授权；
- role grants 是否保留；
- 反向孤儿和页面漏挂载。

共享 `system:menu:edit) 的多个页面操作可以映射同一个 BUTTON，不机械创建重复节点。真实 MENU id 未确认前不自动填充。

## 8. 当前总体状态

| 项目 | 状态 |
|---|---|
| 前端 main E2E resolver 统一 | 已落地，workflow #3472 QUEUED |
| 本机 Runner 配置入口 | 仍需设置 ONEVUE_OPS_ROOT 或 ONEVUE_E2E_ENV_FILE |
| 前端 #554 快照身份门禁 | 已合并，最新 SHA 完整回归 NOT_VERIFIED |
| 后端 #2010 单元测试 | SUCCESS 3122 / 0 / 0 / 5 skipped |
| 后端 #2010 PostgreSQL | SUCCESS 758 / 0 / 0 / 1 skipped |
| 后端 #2010 Security Smoke | QUEUED |
| 后端 #2011 快照接口 | Draft，3 Job QUEUED |
| 后端 #2009 HTTP / PostgreSQL | NOT_VERIFIED |
| Ops #135 | 已合并，本地测试 NOT_RUN |
| MenuPage 10 个写操作真实 menuId 绑定 | NOT_VERIFIED |

## 总体结论

本轮确认前端两组 E2E 配置解析改造已进入 main；下一轮需由 main workflow 验证 Runner 是否读到配置入口。后端 #2010 的单测与 PostgreSQL 集成均通过，菜单仓储和挂载服务相关测试也通过；新快照 API #2011 仍在等待单测、PostgreSQL 和安全 Smoke。真实 MenuPage BUTTON 挂载仍需导出快照后逐条确认，不能以源码扫描或测试通过替代生产数据证据。
