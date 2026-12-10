# 角色权限码变更接入事务化 AuthVersion Outbox

日期：2026-12-10

## 复核发现

Backend main 已将用户角色分配（`assignRoles`）和用户级数据范围变更（`saveUserDataPermissions`）接入 `AuthVersionOutboxProducer.recordUserChanges`，使 DB auth_version 递增与 Outbox 事件写入成为持久化撤权链的一部分。

但 `assignRolePermissions` 仍使用：
1. 查询受影响用户；
2. 更新角色权限关系；
3. 逐用户调用 `sessionRevoker.revokeAll`。

这只覆盖 BFF Session 撤销，不能替代 Bearer JWT 的 auth_version 失效；且权限写入与逐个远程撤销存在部分失败窗口。

## 本轮代码修复

在独立分支 `fix/authz-role-permission-outbox-atomic` 中：
- 为 `assignRolePermissions` 增加主 PostgreSQL `@Transactional(transactionManager = "transactionManager")`。
- 角色权限关系更新后，调用 `authVersionOutboxProducer.recordUserChanges(userIds, tenantId, "ROLE_PERMISSION", "role:" + id)`。
- 复用 producer 对每个受影响用户递增 DB auth_version 并插入 Outbox 的机制。
- 权限关系写入、版本递增和 Outbox 插入在同一主 PG 事务中；任一步失败应整体回滚。
- 不再把逐个 BFF Session revoke 当作 JWT 撤权的替代品。

## 代码基线

- 仓库：`jake1012wj/onevue-webflux`
- 分支：`fix/authz-role-permission-outbox-atomic`
- HEAD：`b450b81baea38d7d53044235c4976c5443e848c7`
- Backend main：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- Compare：ahead 1 / behind 0。
- 变更文件：`onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`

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
