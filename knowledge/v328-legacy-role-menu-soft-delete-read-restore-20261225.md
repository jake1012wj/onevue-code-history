# V328 legacy role-menu 软删除读取与恢复风险审计（2026-12-25）

## 核查基线
- Backend main：`206ee09e2074959259cb019ae7029725b1639bee`
- 约束分支：`docs/v328-navigation-lock-order-gate-20261225`
- 权威文档新增：A.29.4.12
- 本记录为源码静态审计，不包含真实数据库数据或执行验收。

## 已确认的读取差异

1. 当前用户导航 SQL：`OnevueMenuRepository.findListByUserId` 的 `authorized_menus`、`authorized_buttons` 都过滤 `status = 1` 和 `is_deleted = 0`。MENU/DIR 通过有效角色的 `onevue_role_menu` 关联授权，BUTTON 通过已授权父 MENU 与有效 `onevue_role_permission.permission_code` 计算。
2. 角色管理读取：`RoleServiceImpl.findRoleMenuSnapshot` 和 `findMenuIds` 调用 `RoleRepositoty.findMenuIdsByRoleId`；SQL 只读 `onevue_role_menu`，不 JOIN 菜单、不检查菜单状态/软删除/租户作用域。软删除保留关联后，管理端仍会收到失效 menu_id。
3. 角色授权写入：`RoleServiceImpl.validateMenuIds` 使用 `findVisibleForUpdateByIds`，SQL 要求菜单启用且未软删除；服务层还要求目标类型为 DIR/MENU 并校验角色作用域。因此历史 ID 的读取与写入合同不对称：能读到不代表可重新提交。
4. 菜单数据策略读取与授权检查均过滤软删除菜单：`MenuDataPolicyRepository.findSummaries/find/menuVisible/save`；`RoleMenuDataPolicyBindingRepository.isGrantedMenuPolicy` 还要求 MENU 启用且未软删除。
5. 恢复风险：如果 restore 将菜单重新设为有效，保留的 legacy `onevue_role_menu` 关联可能再次参与旧用户导航 SQL。恢复不能默认等于恢复旧授权；不得把 legacy 关联转换成新 RBAC Grant。PEP 保持 OFF，旧 RBAC 不作为 PEP fallback。

## 事务边界核查
- `MenuController.delete` 与 `OnevueMenuServiceImpl.delete` 均标注 `@Transactional(transactionManager = "transactionManager")`。
- Controller 响应式链路顺序为菜单删除 → `MenuPermissionSyncService.detach` → 审计。
- 注解与调用顺序不证明 Controller、Repository、`MenuPermissionSyncDataAdapter` 使用同一 R2DBC 事务连接，也不证明 detach 失败可回滚菜单删除。
- 必须通过真实 PostgreSQL 故障注入验证删除与来源停用的原子性；现有事务代理测试不足以证明。

## 对 V328 / 软删除迁移的约束
- 同时处理运行时导航投影、角色授权快照的历史 ID 呈现、角色编辑提交校验和 restore 授权语义。
- 明确 MENU/BUTTON 软删除时关联保留/停用策略；明确恢复是否恢复 legacy 导航授权。
- 失效历史 ID 不得被普通角色编辑界面误认为有效授权。
- 真实目标数据库需只读统计关联记录数、失效菜单关联数及角色/菜单作用域差异。
- 新 RBAC Navigation Resource/Binding/Grant 必须独立建立，不得从 legacy role-menu 复制。

## 交付
- Backend 文档分支：`docs/v328-navigation-lock-order-gate-20261225`
- Backend commit：`82b1e916439602ff742109fe11b9b69ef479c593`
- Backend 文档 Blob：`0a99cdc3e5bdf77981c15691e7f020f9b7e821f5`
- 新增章节：A.29.4.12

## 验收状态
- 源码静态读取路径审计：完成。
- 目标数据库记录数量：NOT_VERIFIED。
- 删除与 detach 同事务/回滚：NOT_VERIFIED。
- SQL/Java 25 编译/单测/PostgreSQL IT：NOT_RUN。
- 业务代码改动：无。
- V328/N2/软删除/restore：NOT_IMPLEMENTED。
- PEP：OFF；Outbox Worker：OFF。
