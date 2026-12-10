# 全局角色 Cookie Session 撤权覆盖全部租户

日期：2026-12-10

## 问题定位

`RoleServiceImpl.recordRoleAuthorizationMemberChanges` 对全局角色使用 `RoleRepositoty.findAllUserIdsByRoleId`，因此 Bearer JWT 的 auth_version + Outbox 投影会覆盖所有租户成员。

但 AdminService 的角色权限变更流程还会调用 `RoleService.findUserIds` 获取用户列表，再逐个调用 `SessionRevoker.revokeAll` 撤销 BFF Cookie Session。原实现无论角色作用域都使用 `findUserIdsByRoleId(roleId, tenantId)`，因此全局角色只会撤销当前租户用户的 Cookie Session，其他租户成员遗漏。

## 修复

分支：`fix/global-role-cookie-session-revocation`

HEAD：`baae8bae8d092a1088291cce865f2adde7a0ec2d`

- `RoleServiceImpl.findUserIds` 先执行角色可管理性校验。
- GLOBAL 角色改用 `findAllUserIdsByRoleId(roleId)`，覆盖所有租户。
- TENANT 角色仍使用 `findUserIdsByRoleId(roleId, tenantId)`，保持租户隔离。
- 结果执行 `distinct()`，避免跨租户重复成员导致重复撤销。
- 新增 `findUserIdsForGlobalRoleIncludesMembersAcrossAllTenants` 单测，验证跨租户成员完整性、去重及不调用租户局部查询。

## 验收状态

- GitHub compare：Backend main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`，ahead 2 / behind 0。
- 代码和测试静态核对：已完成。
- Maven 单测：NOT_RUN。
- PostgreSQL IT：NOT_RUN。
- exact-head Push workflow：未检索到。
- 未创建 PR、未合并、未部署。

## 后续验证

- 执行 RoleServiceImplTest。
- 执行真实 PG 下全局角色跨租户用户查询。
- 通过 AdminService.assignRolePermissions 验证所有用户均触发 SessionRevoker。
- 验证 RoleService Outbox 投影与 Cookie Session revoke 两条撤权路径对全局角色成员集合一致。
