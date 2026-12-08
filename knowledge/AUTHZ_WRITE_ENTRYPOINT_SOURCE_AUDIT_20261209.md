# 授权写入口源码复核：角色与用户生命周期（2026-12-09）

## 1. 审计基线与源码证据

Backend main：`f585369b9bd9fbbc5445d4b313637aadabbc8b3d`

本轮直接读取以下主线文件：

| 文件 | Blob SHA | 重点 |
|---|---|---|
| `onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java` | `83ceb3835b87ab023fe4b0fc9cc1d5fea7fef0d1` | assignRoles、assignRolePermissions、assignRoleUsers、assignRoleDepts、用户状态/删除/密码/数据范围 |
| `onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/impl/RoleServiceImpl.java` | `c5834465b981d94148bfddeb8fe50ab00a3a6aa4` | assignPermissions、assignUsers、assignDataDepts、角色保护锁 |
| `onevue-common/onevue-common-database/src/main/java/com/onevue/database/repository/UserRepository.java` | `aa7247f48f9b9a04990569100fcbb8ebcd207c8e` | bumpAuthVersion |

这是针对已读取文件和方法的源码复核，不宣称完成所有模块、SQL 脚本、批处理和运维旁路的全仓库扫描。

## 2. 已证实的授权写入口问题

### 2.1 用户角色替换：assignRoles / replaceRoles

位置：`AdminServiceImpl.assignRoles`、`replaceRoles`

- `assignRoles` 有 `@Transactional`，但当前流程先检查成员、再查询目标角色范围，之后调用 `replaceRoles`。
- 目标角色查询是普通 SELECT，没有对角色集合使用 `FOR UPDATE`。
- `replaceRoles` 直接 DELETE 当前 `(user_id, tenant_id)` 角色关系，再逐条 INSERT 新角色关系。
- 该文件未调用 `UserRepository.bumpAuthVersion`，也未写 `onevue_auth_version_outbox`。
- 当前实现未证明用户行、角色行、租户成员行的统一锁序和锁后集合稳定性。

结论：数据库事务内关系替换不等于撤权闭环；该入口仍为 NOT_IMPLEMENTED。

### 2.2 角色权限替换：assignRolePermissions / assignPermissions

位置：`AdminServiceImpl.assignRolePermissions`、`RoleServiceImpl.assignPermissions`

- AdminService 先调用 `roleService.findUserIds` 取得成员快照。
- 然后才调用 `roleService.assignPermissions`。
- RoleService 的 `assignPermissions` 使用 `@Transactional(transactionManager = "transactionManager")`，并通过 `requireManagedRoleForUpdate` 保护角色行。
- 但成员快照发生在该角色锁之前；角色成员可在快照与权限变更之间变化。
- 当前 AdminService 对快照用户执行 `sessionRevoker.revokeAll`，这是远程会话副作用，不是 JWT auth_version + V290 Outbox 的事务性撤权。

结论：存在成员集合 TOCTOU；旧快照不能覆盖并发新增成员。该入口仍为 NOT_IMPLEMENTED。

### 2.3 角色成员替换：assignRoleUsers / assignUsers

位置：`AdminServiceImpl.assignRoleUsers`、`RoleServiceImpl.assignUsers`

- `assignUsers` 在事务内通过 `requireManagedRoleForUpdate` 锁定角色。
- 校验的是请求中的新用户集合。
- 随后删除该角色在租户下的全部旧成员，再插入请求中的新成员。
- 当前实现没有在角色锁后重读并锁定完整旧成员集合，也没有证明旧成员和新成员均在同一事务中锁定用户行。
- 未对旧成员/新成员执行 auth_version 递增和 V290 Outbox 写入。

结论：只校验新成员不足以保护撤销旧成员；仍为 NOT_IMPLEMENTED。

### 2.4 角色自定义机构范围：assignRoleDepts / assignDataDepts

位置：`AdminServiceImpl.assignRoleDepts`、`RoleServiceImpl.assignDataDepts`

- 角色行通过 `requireManagedRoleForUpdate` 进入更新保护路径。
- 该方法替换角色关联的机构编码集合。
- 尚未读取并锁定该角色完整成员集合，也未为受影响成员递增 auth_version / 写 V290 Outbox。

结论：需要确认数据范围变化实际影响的用户集合，并将其纳入撤权；当前 NOT_IMPLEMENTED。

### 2.5 用户级数据范围：saveUserDataPermissions

位置：`AdminServiceImpl.saveUserDataPermissions`

- 已有显式 `@Transactional(transactionManager = "transactionManager")`。
- 事务内删除旧 `onevue_user_data_scope` 并插入新范围。
- 当前方法未调用 `bumpAuthVersion`，未写 V290 Outbox。

结论：PR #1563 解决关系替换事务原子性，但不代表 JWT 撤权完成；该入口仍未闭环。

## 3. 用户身份生命周期入口

### 3.1 停用用户

`updateUser` 在 status=0 时先执行 `sessionRevoker.revokeAll(id)`，再更新 `onevue_user.status`。`updateUserStatus` 复用该入口。

未在该写路径发现 `bumpAuthVersion` 或 V290 Outbox 写入。Session revoke 失败时不更新状态是现有 fail-closed 行为，但无法替代 Token 版本撤销。

### 3.2 删除租户成员/删除用户

`deleteUser` 先调用 `sessionRevoker.revokeAll(id)`，之后删除员工记录和 `onevue_user_tenant` 成员关系；若用户不再属于任何租户，再删除密码历史和用户记录。

该路径未在已读取方法中发现同事务 auth_version + Outbox。由于 V290 当前为 user-global 语义，删除单租户成员与删除全局用户必须明确影响范围，但不得自行改为 tenant-scoped。

### 3.3 管理员重置密码和用户自行修改密码

`resetPassword` 与 `changeOwnPassword` 都先校验密码策略，再执行 `sessionRevoker.revokeAll`，随后保存新密码和密码历史。

在已读取的两个方法中未发现 auth_version bump 或 V290 Outbox。必须把凭证变化纳入全局撤权闭环，并验证事务与远程副作用顺序；不能把远程 Session revoke 当作 JWT 撤权完成。

## 4. UserRepository.bumpAuthVersion 的现状

文件：`UserRepository.java`

当前仓储方法：

```java
@Modifying
@Query("UPDATE onevue_user SET auth_version = auth_version + 1 WHERE id = :id")
Mono<Integer> bumpAuthVersion(Long id);
```

该方法只递增数据库版本，不返回递增后的版本值，也不写 V290 Outbox。当前已审计的 AdminService 写入口未调用该方法。

后续应在评审批准的共享事务组件中提供 DB 原子递增并返回新版本的能力（例如 PostgreSQL `UPDATE ... RETURNING auth_version`），再同事务写入 Outbox。不能直接把当前 `Mono<Integer>` 计数当作 auth_version 值。

## 5. 关键并发问题

1. 角色权限变更：成员快照先于角色锁，存在新增成员漏撤权窗口。
2. 角色成员替换：角色锁保护角色行，但必须确保旧成员集合在锁后稳定读取，并覆盖旧/新成员。
3. 用户角色替换：先查角色范围后删插关联，尚无稳定角色集合与用户行锁。
4. 数据范围变化：需要精确识别受影响用户集合，不能假定仅锁角色行足够。
5. 用户身份变更：密码/状态/成员变化与会话撤销目前分开，未与 DB auth_version + Outbox 同事务。

继续采用待评审的锁序证明：角色保护行升序 -> 用户行升序 -> (user_id, tenant_id) 成员行；锁后重读完整集合，若集合漂移则整事务回滚并在新事务重试。该顺序仍需评审批准，本文不授权直接改变运行时。

## 6. 实施顺序

1. 先批准统一锁序、受影响用户集合定义和重试协议。
2. 建立共享撤权事务组件：锁定、集合重读、授权写入、DB auth_version 原子递增并返回新值、V290 Outbox INSERT。
3. 首批改造 `assignRoles`。
4. 其次改造角色权限、角色成员和角色数据范围变更，覆盖旧/新成员。
5. 再改造用户级数据范围、停用、删除成员、密码重置/改密。
6. 独立实现 V290 Outbox Worker 和 Redis 单调 CAS。
7. 对每一类入口增加 PostgreSQL 并发、故障回滚和事件一致性 IT。

## 7. 当前验收状态

- 本文为源码审查证据，不是运行时修复。
- Backend 运行时代码本轮未修改。
- Maven、PostgreSQL IT、本地可信 Runner：NOT_RUN。
- 全仓库旁路写入扫描：NOT_VERIFIED。
- V290 user-global 语义保持不变；不授权 tenant-scoped 改模。
