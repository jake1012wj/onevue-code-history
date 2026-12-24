# Admin 数据策略目录与角色绑定历史数据消费复核（2026-12-25）

## 核查基线
- Backend main：`70df75abcc066d6157385f46299482169394be9d`
- Admin main：本轮按 `main` 分支源码回读
- Backend 文档工作分支：`docs/v328-admin-policy-history-consumption-20261225`
- 本轮未运行前后端测试，未查询真实数据库历史记录数量。

## 关键结论

### 1. 数据策略目录
- Admin `DataPermissionPage` 调用 `fetchDataPolicyMenuCatalog()`，从同一响应树读取 MENU 的 `dataPolicySummary`，不再单独请求旧摘要接口。
- 菜单目录查询排除 `is_deleted`，但不排除 status=0；页面展示停用状态，并禁用编辑按钮。
- 摘要 resolver 对非 ACTIVE 菜单返回 `UNSUPPORTED_OR_INVALID / MENU_POLICY_RESOURCE_INVALID`，因此停用菜单不会被报告为 ACTIVE。

### 2. 禁用菜单的读取/写入合同不一致
- `MenuDataPolicyRepository.findSummaries` 过滤软删除和租户作用域，但将 menu_status 交给 resolver。
- `menuVisible` 与 `find` 仅检查软删除和租户作用域，不检查 status=1。
- `save` 则同时要求 status=1。
- 因此停用菜单的配置仍可由有读取权限的 GET 获取，但不能更新。当前 API 文档没有明确说明这是否是有意的“保留并可查看”合同。
- 本轮不直接修改业务代码，避免未经 PostgreSQL IT 验证改变配置保留语义。

### 3. 软删除后的角色数据策略绑定
- `RoleRepositoty.findMenuIdsByRoleId` 不 JOIN 菜单，角色菜单快照可能保留软删除菜单 ID。
- `RoleMenuDataPolicyBindingRepository.findByRole` 只 JOIN 有效角色，不 JOIN 菜单/策略，可能返回软删除菜单的历史绑定。
- `AuthorizationResourceTreeService.load` 的菜单树排除软删除菜单；历史绑定被读取和分组，但无法投影到不存在的菜单节点，因此 Admin 角色树不显示该孤立绑定。
- 打开/读取角色页面不会自动清理。
- 后续角色授权保存时，旧 menu_id 若未包含在提交的有效菜单 ID 中，会成为 `revokedMenuIds`；`cleanupRevokedRoleMenuBindings` 随同一授权事务清除对应绑定。这是角色授权保存时的撤权清理，不是菜单软删除即时级联。
- 显式 `dataPolicyBindings=[]` 表示清空；字段缺失/null 保留旧客户端语义，前端不得把“未加载”转换为空数组。

## Backend 文档交付
- 分支：`docs/v328-admin-policy-history-consumption-20261225`
- 最新提交：`1656b01d75650155b2d2f7c1fa62a46c95a5a829`
- 文档 Blob：`0d60232a3a5553513aa5eddbf2bd9a53203ad581`
- 新增章节：A.29.4.15
- 本轮仅提交文档，没有修改业务代码，没有合并 PR。

## 验收状态
- Admin/Backend 源码消费链路回读：完成。
- 测试实际执行：NOT_RUN。
- 生产/开发库历史记录数量：NOT_VERIFIED。
- 禁用菜单 GET 产品语义：NOT_SPECIFIED。
- PEP：OFF；Outbox Worker：OFF。
