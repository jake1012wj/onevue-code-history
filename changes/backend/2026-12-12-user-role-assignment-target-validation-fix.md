# 2026-12-12 用户角色分配目标角色校验修复

## 代码基线
- Backend main：`4d0bcc9fc8833088fba60c5083d52a6e62500376`
- 修复分支：`fix/rbac-user-role-target-validation-20261212`
- 当前提交：`cfa777c6cc71e0cb931f2196aa4b1043d1e768c5`
- Draft PR：[#1672](https://github.com/jake1012wj/onevue-webflux/pull/1672)
- 关联：Backend #1558、#1556、#1557

## 缺陷
`AdminServiceImpl.assignRoles(userId, roleIds)` 原先只检查角色是否存在、租户字段是否越界和部分 GLOBAL 角色规则，没有验证 `status`、`is_deleted`，也没有拒绝未知 `scope_type` 或错误的 GLOBAL/TENANT 字段组合。

对照 `RoleServiceImpl.validateManagedRole`，角色管理入口会拒绝停用/软删除角色并严格检查 GLOBAL/TENANT 作用域。两个写入口定义不一致。

## 修复
文件：`onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`

- SELECT 增加 `status`、`is_deleted`。
- 要求 `status=1`；`is_deleted` 非空时必须为 0。
- GLOBAL 要求 `tenant_id IS NULL)；TENANT 要求 `tenant_id=current tenant`；其他 scopeType 拒绝。
- 目标角色按 ID 排序并使用 PostgreSQL `FOR SHARE`，在当前事务内锁定角色状态，避免校验与写关联之间被并发停用/软删除。
- 保留原有 GLOBAL/受保护角色分配限制，不扩大 platformAdmin 权限。
- 关联替换和现有 `USER_ROLE_ASSIGNMENT` authVersion/Outbox 逻辑未改变。

## 新增测试
文件：`onevue-system/src/test/java/com/onevue/system/admin/service/impl/AdminServiceRoleIsolationIT.java`

新增四个 PostgreSQL IT：
1. `rejectsDisabledRoleAndDoesNotWriteRevocationEvent`
2. `rejectsSoftDeletedRoleAndDoesNotWriteRevocationEvent`
3. `rejectsUnknownRoleScopeAndDoesNotWriteRevocationEvent`
4. `rejectsGlobalRoleWithTenantIdAndDoesNotWriteRevocationEvent`

每个拒绝用例验证现有用户角色关联保持不变，且 authVersion/Outbox 生产端未被调用。

## 验收状态
- 当前 PR 为 Draft，尚未合并。
- 本轮未运行 Maven/JUnit/PostgreSQL；全部新增测试仍为 NOT_RUN。
- GitHub push workflow 暂无匹配运行记录。
- 本地验收必须在专用 onevue_it 数据库执行，并记录完整 SHA、命令、退出码、测试数、失败数和日志路径。
- 未修改 Runner 配置、未部署。

## 后续验收
- Maven 编译和相关单元测试。
- `AdminServiceRoleIsolationIT` PostgreSQL 集成测试。
- 额外验证角色状态更新与用户角色分配并发时，行锁保证先后顺序正确。
- 确认数据库 schema 的 `is_deleted` 默认值和非空约束；代码对 NULL 采取与现有 RoleService 一致的兼容处理。
