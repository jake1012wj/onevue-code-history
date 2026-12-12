# 2026-12-12 用户角色分配目标角色状态校验缺口

## 基线
Backend main：`4d0bcc9fc8833088fba60c5083d52a6e62500376`

## 代码路径
`onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`

方法：`assignRoles(Long userId, List<Long> roleIds)`

当前实现：
1. 验证用户属于当前租户且目标用户允许管理。
2. 查询目标角色的 `id, role, tenant_id, scope_type, is_protected`。
3. 检查角色存在、tenant_id 不越界、GLOBAL/受保护角色的 platformAdmin 规则。
4. 调用 `replaceRolesAndRecord`，锁定用户行、替换 user_role 关联，并在同一事务写入 `USER_ROLE_ASSIGNMENT` Outbox。

## 静态发现
目标角色查询没有读取或校验 `status`、`is_deleted`，也未完整校验 scopeType 与 tenant_id 的组合。

对照：
`onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/impl/RoleServiceImpl.java`

其中 `validateManagedRole` 明确校验：
- status 必须为 1；
- is_deleted 必须为 0；
- GLOBAL 的 tenant_id 必须为空；
- TENANT 的 tenant_id 必须等于当前租户；
- GLOBAL 或受保护角色要求 platformAdmin。

因此，用户角色分配入口与角色授权入口对“可分配角色”的定义不一致。停用或软删除角色可能被重新关联。最终运行时是否会被其他查询过滤仍需追踪，当前不宣称已证实可利用。

## 修复建议
1. 复用统一 RoleService 领域校验，禁止 AdminServiceImpl 自行复制弱化的 scope 校验。
2. 对目标角色集合执行一致性读取/必要行锁，完整验证 status、is_deleted、scope_type、tenant_id、is_protected。
3. 保留现有用户行锁、关联替换和 authVersion Outbox 的事务原子性。
4. PostgreSQL IT 覆盖停用、软删除、非法 scopeType、GLOBAL tenant_id 非空、跨租户 TENANT 角色拒绝；有效租户角色与合法平台管理员 GLOBAL 角色通过。
5. 所有拒绝路径必须证明 user_role、authVersion、Outbox 均无变化。

## 关联任务
- Backend #1558：租户边界、GLOBAL/TENANT 角色和撤权传播。
- Backend #1556：Phase 0 全量盘点。

## 验收
本轮只做 main 精确 SHA 静态审查；未修改产品代码，未运行 Maven/JUnit/PostgreSQL。状态 NOT_RUN。
