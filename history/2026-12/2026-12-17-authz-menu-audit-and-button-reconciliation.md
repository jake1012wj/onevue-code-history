# 2026-12-17 权限治理继续推进：菜单审计目录与按钮挂载复核

## 本轮范围

- 前端：`jake1012wj/onevue-admin`，PR #548，HEAD `e95aad6587887ff8fa2e34fe5a1b7b48d1022a4d`。
- 后端：`jake1012wj/onevue-webflux`，PR #2008，HEAD `94c040c8b741bcde1bd205306eacb71ecdc92ccd`。
- 权限治理主线：页面操作 ↔ MENU/BUTTON ↔ API ↔ Controller/Service；菜单审计页最小权限初始化。

## 前端验收证据

Workflow Run：`49904603549`（frontend-ci，PR #548 精确 HEAD）。

| Job | 结论 | 证据 |
|---|---|---|
| Typecheck and build | SUCCESS | TypeScript project references、全仓 lint、变更文件 lint、页面 guard syntax、admin page standard guard、菜单资源树契约、BFF session expiry 契约、Vite build 均完成 |
| Changed admin page standard | SUCCESS | changed page enforcement 完成 |
| Admin page standard unit tests | SUCCESS | `npm run test:unit:admin-page-standard`：119 tests、119 pass、0 fail、0 skipped |
| Authenticated AI Studio and video E2E | FAILURE / BLOCKED | `Verify E2E proxy configuration` 失败；凭据、依赖、Playwright、业务 E2E 均 skipped，不能归因为业务用例失败 |
| Authenticated AI Dev isolation E2E | FAILURE / BLOCKED | `Verify AI Dev E2E proxy configuration` 失败；凭据、依赖、业务 E2E 均 skipped，不能归因为业务用例失败 |

注意：单测 Job 的诊断日志上传遇到 GitHub Actions artifact storage quota。该上传故障不改变 119/119 单测结论。全仓页面迁移盘点是非阻断报告，报告候选页面 92、识别列表页 63、标准入口 10、特殊例外 8；不得将盘点报告误读为 PR 单测失败或全部页面迁移完成。

## 后端验收证据

Workflow Run：`49904211193`（backend-ci，PR #2008 精确 HEAD）。

- Alert adapter security smoke：QUEUED（Job `153799392549`）。
- PostgreSQL integration tests：QUEUED（Job `153799393117`）。
- Unit tests：QUEUED（Job `153799393173`）。
- 尚无测试步骤和测试结果；未重复派发同一批任务。
- PR #2008 仍为 Draft。已有契约测试不是 WebTestClient/Spring Security 运行时授权证据，也不是 PostgreSQL 跨租户隔离证据。

## MenuPage 页面操作追踪

核对前端 `src/pages/admin/MenuPage.tsx` 与后端 `MenuController`：

- 新增按钮入口：`createButton` → `openCreate(row.id)` → 设置 `type: 3` → `menuCrud.submit()` → `saveMenu()`。
- 新增子菜单：`createChildMenu` → `openCreate(row.id)` → `saveMenu()`。
- 编辑：`openEdit(row)` → `menuCrud.submit()` → `saveMenu()`。
- 启停：`toggleStatus(row)` → `saveMenu()`。
- 删除：`handleDelete(row)` → `deleteMenu()`。
- 排序：`saveSort()` → 对变更节点逐项调用 `saveMenu()`。
- 刷新、展开/收起、筛选、分页、列显隐是本地交互，不应机械新增后端 BUTTON 权限节点。

源码中的 `parentId=row.id` 和 `type=3` 只证明写入意图；后端保存注释中说明会同步兼容权限目录，删除注释中说明按钮节点解绑时保留权限目录及既有角色授权。以上仍不能证明数据库中每项记录已经正确存在。

真实菜单快照/revision 未提供，故数据库挂载核验状态为 `SNAPSHOT_NOT_PROVIDED / NOT_VERIFIED`。旧快照中 `menuId=null` 的记录不能当作成功挂载证据。没有修改生产菜单、权限目录、角色授权、数据策略开关、OAuth 或核心登录。

已在前端 Issue #544 留下逐项操作链和快照门禁评论（评论 ID `7785931612`）。

## 菜单审计最小目录 PR

- 后端 PR #2008：`GET /system/audit/menu-catalog`，仅 `system:audit:menu`；租户 ID 来自可信 `TenantContext`；返回字段限制为 `id,parentId,name,path,type,hidden`。
- 前端 PR #548：审计页改用专属目录 API，不再依赖要求 `system:menu:list` 的完整菜单目录接口。
- 两个 PR 均保持 Draft；前端依赖后端接口，必须等后端运行时权限与跨租户测试完成后再评审合并。
- 前端 PR #548 的本轮静态/单测/build 已通过；认证 E2E 因代理预检缺失 BLOCKED。
- 后端 PR #2008 的 CI 当前 QUEUED，运行时集成验收 NOT_RUN。

## 下一步门禁

1. 不重跑仍 QUEUED/RUNNING 的相同后端 Job；完成后读取步骤、测试数、失败日志。
2. 先查明当前项目 WebFlux 测试上下文、认证主体注入和租户上下文过滤器的真实测试模式，再实现接口运行时权限测试：只有审计权限 200；无权限 403；只有菜单列表权限 403；客户端 tenantId 不可覆盖可信租户；旧菜单接口仍要求 `system:menu:list`。
3. 用隔离 PostgreSQL 测试库验证租户 A 只能看到 A 的最小菜单目录，不能看到租户 B 数据；不触碰生产数据。
4. 获取同一租户、同一 revision 的真实只读菜单快照，核对每个页面操作对应的 MENU/BUTTON、`type=3`、直接 `parentId`、权限码、角色授权留存和反向孤儿。
5. 对历史字段权限 31 vs 28 的语义差异继续保持 REVIEW，不擅自扩大隐私字段授权。
6. 历史分支只按精确 SHA 和实际差异处理，不盲目合并或删除。

## 总体进度

- 前端 PR #548：静态/单测/build SUCCESS；认证 E2E BLOCKED；Draft。
- 后端 PR #2008：CI QUEUED；WebTestClient 与跨租户数据库验收 NOT_RUN；Draft。
- 按钮数据库挂载：源码链已补充追踪；真实快照 NOT_VERIFIED。
- 生产权限与角色数据：未修改。
