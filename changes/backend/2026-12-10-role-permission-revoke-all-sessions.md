# 角色权限变更后完整尝试所有 BFF Session 撤销

日期：2026-12-10

## 风险

`AdminServiceImpl.assignRolePermissions` 在 RoleService 成功提交角色权限关系、auth_version 与 Outbox 后，按受影响用户列表依次调用 `SessionRevoker.revokeAll`。

原实现使用 Reactor `concatMap`。若第一个用户远程撤销失败，Flux 立即终止，后续用户不会被尝试；Bearer JWT 已通过 Outbox 路径处理，但后续用户的 Cookie Session 可能继续有效。

## 修复

仓库：`jake1012wj/onevue-webflux`

分支：`fix/role-permission-revoke-all-sessions-on-error`

HEAD：`c4f50a42846a2b1778b78fad06d4abd840e6b344`

- 将 `concatMap(sessionRevoker::revokeAll)` 改为 `concatMapDelayError(sessionRevoker::revokeAll, true)`。
- 仍然顺序调用远程撤销，避免引入并发请求压力。
- 单个撤销失败时继续处理后续用户；所有撤销尝试结束后再传播错误，调用方仍能感知撤销不完整。
- 新增 `revokeFailureDoesNotPreventRemainingAffectedSessionsFromBeingAttempted`：第一个用户撤销返回错误、第二个成功，断言整体仍报错且两个用户均被调用。
- 新增 `multipleRevokeFailuresAreAggregatedAfterEveryUserIsAttempted`：两个用户分别返回不同异常，第三个成功，断言三个用户均被调用，且最终 CompositeException 中保留 `revoke-11` 与 `revoke-12` 两个原始异常。

## 验收

- Compare Backend main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`：ahead 2 / behind 0。
- 修改文件：AdminServiceImpl.java、AdminServicePermissionRevocationTest.java。
- Maven 编译与单测：NOT_RUN。
- exact-head Push workflow：未检索到。
- 未创建 PR、未合并、未部署。

## 后续

- 运行 `AdminServicePermissionRevocationTest`。
- 对多个 revoke 同时失败的场景验证 Reactor 延迟错误聚合行为。
- 评估将 Cookie Session revoke 从同步请求升级为持久化补偿队列；当前实现仅保证本次请求中尽可能尝试全部用户，进程中断仍可能造成未完成撤销。
