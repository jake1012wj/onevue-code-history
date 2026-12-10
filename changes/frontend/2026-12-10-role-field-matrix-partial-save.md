# Admin 角色字段权限矩阵部分成功反馈（2026-12-10）

## 变更范围

- Repository：`jake1012wj/onevue-admin`
- Base：`main@fcc557386d2684c035f3e0ce97d64e392881d99d`
- Branch：`fix/role-field-matrix-partial-save-feedback`
- Exact HEAD：`5408791d12836a9c7fb8daf71e2f78494c9a9146`
- PR：[#434](https://github.com/jake1012wj/onevue-admin/pull/434)，Draft/Open。

## 根因

`src/pages/admin/RolePage.tsx` 的 `handleSaveMatrix` 使用 `Promise.all(changes.map(saveRole))`。这些角色保存是独立 HTTP 请求/服务端提交。任意一个 Promise reject 会让整体进入 catch，但其他请求可能已经成功，UI 却只显示整体失败。重试时可能再次提交已成功的角色。

## 当前修复

1. 使用 `Promise.allSettled` 收集每个角色的结果。
2. 仅对确认成功的角色调用 `invalidateRoleAuthorizationResources`。
3. 刷新角色列表；成功角色回显服务端当前值，失败角色保留未成功状态。
4. 对部分成功显示成功数/总数及失败角色名、具体接口错误；弹窗保持打开。
5. 所有失败时同样保持弹窗，供用户调整/重试。
6. 增加 zh-CN / en-US 文案。

## 一致性与安全边界

- 仍然是每个角色一个独立 API 请求；前端 `allSettled` 不构成跨角色数据库事务。
- 不能把本修复描述为“原子保存”或“全有全无”。
- 后续若要原子批量提交，需要服务端批量命令、expectedRevision、幂等键、同 DB 事务及明确的冲突/部分结果协议。
- 当前 Admin #386 的单一资源树/统一授权编辑契约仍是独立工作项；本 PR 不擅自改变后端 RBAC API 或核心登录链路。

## 验收记录

| suite_key | 当前状态 | 说明 |
|---|---|---|
| admin.role-field-matrix.source-review | SOURCE_REVIEW | 检查了旧 Promise.all 失败行为和新逐角色结果处理 |
| admin.role-field-matrix.typecheck-build | NOT_RUN | 精确 HEAD CI check 已创建但 QUEUED；本地未运行 |
| admin.role-field-matrix.unit | NOT_RUN | 尚无针对本 handler 的独立单测 |
| admin.role-field-matrix.e2e-partial-success | NOT_RUN | 尚未运行 Playwright 部分成功/失败重试场景 |
| admin.role-field-matrix.server-atomicity | NOT_VERIFIED | 本 PR 不包含服务端批量事务实现 |

### 精确 CI 状态（读取时）

- Typecheck and build：QUEUED
- Admin page standard unit tests：QUEUED
- Changed admin page standard：QUEUED

没有任何 check 的 completed conclusion、命令、exit code、测试数或日志路径。因此不记 PASS。远端 CI 与本地验收分开记录。

## 下一步

1. 精确 HEAD 上等待/读取三个 CI check 终态；若失败，只针对对应 suite 修复。
2. 增加一个定向 Playwright 场景：多个角色中一个保存失败、其他成功；断言成功项不重复提交、失败项仍可重试、缓存只对成功项失效。
3. 对真实后端批量原子提交，另行设计 revision + idempotency + transaction；不得把前端 allSettled 当替代。


## 2026-12-10 增量修正与精确 HEAD 刷新

- 最终 PR HEAD：`aad8a067fbecd35dd0437789e43a4eadca8456e6`。
- Compare：main `fcc557386d2684c035f3e0ce97d64e392881d99d` → branch，ahead=6 / behind=0。
- PR #434 状态：OPEN / DRAFT / mergeable=true；未合并。
- 增量修正：移除对 `loadRoles()` 的重复 catch。该函数自身已捕获并展示列表刷新失败，原新增 catch 不可达；删除无用的刷新失败 i18n key。
- 精确 HEAD checks：Typecheck and build、Admin page standard unit tests、Changed admin page standard 均 QUEUED；runner_id=0、steps=[]，尚无实际执行证据。
- 本地 typecheck/build、lint、Playwright：NOT_RUN。服务端批量原子性：NOT_VERIFIED。

### CI 轮次刷新（2026-12-10）

- Workflow：`frontend-ci` Run #2980 / ID `48373662737`，event=`pull_request`，head=`aad8a067fbecd35dd0437789e43a4eadca8456e6`。
- 三个 Jobs：`Typecheck and build`（148552434398）、`Admin page standard unit tests`（148552435124）、`Changed admin page standard`（148552435054），均 QUEUED。
- 每个 Job 当前 `runner_id=0`、无 runner_name、`steps=[]`；不能算本地执行或远端执行 PASS，也没有失败证据。


## 最终合并状态刷新（2026-12-10）

- PR #434 已合并，merge commit：`c25184964625851e4fa1bc157b0e2149bee8a32f`。
- 合并 PR head：`aad8a067fbecd35dd0437789e43a4eadca8456e6`；base：`fcc557386d2684c035f3e0ce97d64e392881d99d`。
- frontend-ci Run #2980 / ID `48373662737` 仍 QUEUED，尚无终态、命令日志或测试计数；不能记 CI PASS。合并事实与验收状态分开记录。
- 该 PR 未提供跨角色后端事务，也没有本轮确认的 Playwright 部分成功 E2E；对应 suite 仍 NOT_RUN / NOT_VERIFIED。
