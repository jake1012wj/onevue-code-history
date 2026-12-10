# 角色权限码变更接入事务化 AuthVersion Outbox

日期：2026-12-10

## 复核发现

Backend main 已将用户角色分配（`assignRoles`）和用户级数据范围变更（`saveUserDataPermissions`）接入 `AuthVersionOutboxProducer.recordUserChanges`，使 DB auth_version 递增与 Outbox 事件写入成为持久化撤权链的一部分。

但 `assignRolePermissions` 仍使用：
1. 查询受影响用户；
2. 更新角色权限关系；
3. 逐用户调用 `sessionRevoker.revokeAll`。

这只覆盖 BFF Session 撤销，不能替代 Bearer JWT 的 auth_version 失效；且权限写入与逐个远程撤销存在部分失败窗口。

## 复核纠偏与最终实现

最初在 AdminService 层再次调用 `recordUserChanges`，随后深入复核 `RoleServiceImpl.assignPermissions` 发现它本身已经：
- 使用 `@Transactional(transactionManager = "transactionManager")`；
- 在权限码集合确实变化时调用 `recordRoleAuthorizationMemberChanges(..., "ROLE_PERMISSION")`；
- 按角色作用域查询受影响成员，并递增 auth_version + 写 Outbox；全局角色还会跨租户枚举成员。

因此 AdminService 再次调用 producer 会造成每个用户 auth_version 双重递增；把 SessionRevoker 远程调用放入外层 PG 事务也会扩大事务持有时间和失败耦合。已撤销该重复实现。

最终 AdminService 保持原有顺序：先读取受影响用户，调用 RoleService（由其自身事务原子完成权限变更 + auth_version + Outbox），RoleService 完成后再逐个撤销 BFF Cookie Session。这样 Bearer JWT 由 Outbox 投影撤权，Cookie Session 由 SessionRevoker 处理，两条路径各司其职，不重复递增版本，也不把远程调用包入 DB 事务。

同时更新 `AdminServicePermissionRevocationTest`，继续断言成功后撤销每个受影响 BFF Session、权限更新失败时不触发撤销。

## 最终结论

这次排查没有形成新的生产代码修复：Backend main 的 RoleService 已具备角色权限 Outbox 原子链路。独立分支最终净差异仅是 AdminService 注释和测试方法名调整，不应提交 PR 或合并；不要将最初重复写入 Outbox 的中间提交作为可合并成果。

## 代码基线

- 仓库：`jake1012wj/onevue-webflux`
- 分支：`fix/authz-role-permission-outbox-atomic`
- HEAD：`5a69e3dbb843b721a49c5256e7cd2b07cccd0825`（净差异非生产功能修复）
- Backend main：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- Compare：ahead 1 / behind 0。
- 变更文件：`onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`、`onevue-system/src/test/java/com/onevue/system/admin/service/impl/AdminServicePermissionRevocationTest.java`

## 验收

- GitHub compare：已核实。
- Maven 编译、AdminService 授权测试、PG Outbox IT：NOT_RUN。
- exact-head Push workflow：未检索到。
- 未创建 PR、未合并、未部署。

## 后续必验

- 角色权限码发生变化时，所有受影响用户的 DB auth_version 均递增。
- Outbox 事件与权限关系更新同事务提交；注入 Outbox insert 失败时权限关系必须回滚。
- 多用户部分更新失败时不能出现部分授权变更已提交、部分版本未递增。
- Redis 投影成功后 Gateway 旧 JWT 被拒绝；Redis 不可用时保持 fail-closed。
- 对空受影响用户集合保持幂等，不生成无意义事件。
