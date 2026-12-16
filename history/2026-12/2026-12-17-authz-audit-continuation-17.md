# 2026-12-17 权限治理与菜单快照继续推进（第 17 轮）

## 1. 前端 main 最新 workflow #3472

- main SHA：`067a197a6e70666758eca1030a2691eddb156f86`。
- commit message：`ci: 明确 onevue-mac 本地 E2E 配置入口 (#555)`。
- 已复核 main `.github/workflows/frontend-ci.yml`：主认证 E2E 与 AI Dev isolation E2E 的 resolver 均支持 `ONEVUE_OPS_ROOT`、`ONEVUE_E2E_ENV_FILE)、onevue-ops 实际键名映射和脱敏来源诊断。
- Workflow `49916817415`（frontend-ci #3472）：
  - Typecheck and build：SUCCESS。
  - Changed admin page standard：SUCCESS。
  - Admin page standard unit tests：QUEUED。
  - Authenticated AI Dev isolation E2E：QUEUED。
  - Authenticated AI Studio and video E2E：QUEUED。
- E2E 下游仍需等待单测/门禁后实际启动，当前 NOT_VERIFIED。

### 本机 E2E 配置入口

main 已支持从本机文件读取，但 self-hosted Runner 服务仍必须设置以下任一变量：
- `ONEVUE_OPS_ROOT)：onevue-ops 本机根目录；或
- `ONEVUE_E2E_ENV_FILE)：私有 env 文件绝对路径。

不需要发送真实路径或凭据。新 workflow 只输出入口是否设置、代理值来源类别及解析到的键名。

此前 PR #552 workflow #3464 的两组 E2E 均在代理预检失败，业务用例全部 SKIPPED；这不属于业务测试失败或通过。

## 2. 前端 #554 快照身份门禁已进入 main

- PR #554 merge commit：`491e022ff893688b57800713df65c9a0664c47c1)。
- main 后续 commit `6b2ead16d8a7b39e4172528a053f67a50bb6ce0c) 将 identity 字段统一为 `identityComplete)，与测试断言一致。
- 当前 main `067a197a6e70666758eca1030a2691eddb156f86` 包含此修正。
- 旧 workflow #3468 的单测 131 项中 130 pass / 1 fail，唯一失败为 identity 字段命名不一致；当前 main SHA 尚未取得新的单测 PASS。
- 对账器要求 tenantId + revision，扁平快照按 parentId 查直接子 BUTTON；CLI finding 非零退出。

## 3. 后端 PR #2011：可信租户菜单快照 API 与 PostgreSQL 回归

- URL：https://github.com/jake1012wj/onevue-webflux/pull/2011
- 最新 HEAD：`60442e57c732590ae7faa34e261c8b738bf35774`
- Base：`65a0101a3fbf39d68130fe948d9d1f7681c71771`
- 新增只读 `GET /system/audit/menu-catalog/snapshot)，仅需 `system:audit:menu)。
- tenantId 从服务端 TenantContext 获取，不接受客户端参数。
- revision 是菜单核验字段的确定性 SHA-256 内容哈希，不是数据库事务版本号。
- nodes 包含当前租户与 GLOBAL 作用域的所有未删除菜单和 BUTTON 节点，字段包含 parentId、type、permission、status、scopeType、tenantId 等；保留孤儿节点。
- 不返回角色 grants 或数据策略，不执行写操作。
- 新增 PostgreSQL 测试 `fullTenantCatalogIncludesOrphansButExcludesForeignTenantAndSoftDeletedRows`：
  - 应包含 GLOBAL 节点；
  - 应包含当前租户正常节点和父级缺失孤儿节点；
  - 应排除其他租户节点；
  - 应排除软删除节点。
- Workflow `49917765452`（backend-ci #11448）已派发，当前 run pending，Jobs API 尚未返回 jobs；新 SHA 验收 NOT_VERIFIED。
- PR 保持 Draft，未合并。

## 4. 后端 PR #2010 PostgreSQL 结果

Workflow `49908549927`（backend-ci #11443）：
- Unit tests：SUCCESS，3122 tests / 0 failures / 0 errors / 5 skipped。
- PostgreSQL integration：SUCCESS，758 tests / 0 failures / 0 errors / 1 skipped。
- OnevueMenuRepositoryPostgresIT：14 tests / 0 failures。
- MenuPermissionMountServicePostgresIT：23 tests / 0 failures。
- MenuTreeWriteLockPostgresIT：2 tests / 0 failures。
- MenuDataPolicyRepositoryPostgresIT：3 tests / 0 failures。
- Alert adapter security smoke 仍 QUEUED。

这些是测试环境结果，不等于生产租户真实菜单快照已完成 BUTTON 对账。

## 5. 其他已合并项

- Backend PR #2009 已合并；方法级响应式授权测试不等于 HTTP WebTestClient 验收，相关旧 workflow jobs 仍 QUEUED。
- Ops PR #135 已合并；main 包含 E2E gateway / tenantAdmin 字段映射。CI 执行日志不可用，本地 Python 测试 NOT_RUN。

## 6. MenuPage 挂载状态

源码清单仍有 10 个 MENU_BUTTON 写操作，manifest 的 menuId 全部 null；8 个刷新、视图、导航、取消操作分类为 NOT_MENU_BUTTON。
后续需在 #2011 新接口通过后导出真实快照，逐条确定 menuId，核验 BUTTON type=3、parentId 直接指向 MENU type=2、permission、scope、status，并做反向孤儿与页面漏挂载检查。多个操作共享 system:menu:edit 可对应同一 BUTTON，不重复造节点。

## 总体结论

前端 main 的两组 E2E resolver 统一改造已落地，Typecheck/build 和页面标准检查已通过；单测与认证 E2E 仍在排队。后端 #2010 的 3122 项单测和 758 项 PostgreSQL 集成均通过；#2011 正在增加真实 tenant-scoped 快照 API 及孤儿/跨租户/软删除 PostgreSQL 回归，最新 SHA 的 CI 仍待执行。MenuPage 10 个写操作的真实 MENU/BUTTON 绑定仍未验证，必须等快照导出后逐条确认。
