# 管理员用户状态、租户成员角色与删除撤权缺口（2026-12-10）

## 证据基线

静态读取默认分支文件，以下为文件 blob SHA（非 commit SHA）：

- `AdminServiceImpl.java`: `29a64b6fa72987fd4ca611b3b08226b681b1476b`
- `AuthVersionOutboxProducer.java`: `26a3c87c4d3db0090d472eba979ad958bafc563c`
- `UserServiceImpl.java`: `c427d2fd398e4ee2a3d419cf432cb2014af486fe`
- `RoleServiceImpl.java`: `359b87de56f66cf471202054466d5901ddcdc04f`

## 新确认的 P0 缺口

### 1. updateUser 同时写用户状态和租户 member_role，但没有认证版本 Outbox

`AdminServiceImpl.updateUser(id, request)` 当前：
- 更新 `onevue_user.status`；
- 如果请求包含 `memberRole`，更新 `onevue_user_tenant.member_role`；
- status=0 时先调用远程 `sessionRevoker.revokeAll(id)`；
- 随后依次执行用户 UPDATE、员工档案 upsert、成员角色 UPDATE、用户扩展资料更新。

该方法没有 `@Transactional`，没有调用 `AuthVersionOutboxProducer`。因此：
- 用户停用虽清理 BFF Session，但没有在该路径递增 DB auth_version 并写 `USER_STATUS` Outbox；已签发 Bearer JWT 的撤销链缺失。
- 用户启用也没有事件；状态变化应按授权语义明确处理。
- 租户成员角色变更没有 `TENANT_MEMBERSHIP` 或等效授权事件；当前 JWT auth_version 是 user-global，不能因 tenant_id 审计字段就假设租户隔离版本。
- 远程 Session 撤销先于数据库更新，后续数据库写入失败时会出现会话已撤销但状态未更新；后续多条 DB 写入又没有单一事务边界，存在部分更新风险。

### 2. deleteUser 删除租户成员关系/最后一个用户时没有 Outbox

`AdminServiceImpl.deleteUser(id)` 当前先远程撤销所有 BFF Session，然后：
- 删除当前租户员工记录；
- 删除当前租户 `onevue_user_tenant` 成员关系；
- 查询剩余成员数量；
- 若无剩余成员，删除密码历史并删除用户主记录。

该方法没有 `@Transactional`，也没有调用 `AuthVersionOutboxProducer`。这意味着：
- 租户成员移除没有 `TENANT_MEMBERSHIP` 事件和 auth_version 递增；
- 删除最后一个成员导致用户主记录删除时，没有可证明已提交的 `USER_DELETION` 事件；
- 由于 Outbox producer 通过 UPDATE 用户行递增 auth_version，删除场景不能简单在 DELETE 后调用；必须设计删除前事务内写入、Outbox 外键/保留策略和 tombstone 语义，保证事件不会随用户删除一起级联丢失。
- 远程撤销先于 DB 删除，且没有 DB 事务，可能发生部分删除或撤销与删除状态不一致。

### 3. 事件类型白名单已包含所需类型，但白名单不代表调用路径已接入

`AuthVersionOutboxProducer.EVENT_TYPES` 包含 `USER_STATUS`、`TENANT_MEMBERSHIP`、`USER_DELETION`、`PASSWORD_CHANGE` 等。仅有白名单不能证明业务入口实际写入事件。本轮已确认上述 updateUser/deleteUser 入口缺少调用。

### 4. RoleService 当前授权关系事件路径存在，需保留为已覆盖范围

`RoleServiceImpl` 的角色属性、菜单、权限、数据范围和角色成员变更路径均可见 Outbox 记录调用；本轮不再把这些路径笼统标成“完全未接入”。但仍需通过 PostgreSQL IT 验证事务代理与实际调用语义。

## 建议修复边界

1. `updateUser` 增加明确的差异判断：仅状态真实变化时写 `USER_STATUS`；仅 member_role 真实变化时写 `TENANT_MEMBERSHIP`；同一请求两项都变化时需明确是否产生两个事件或一个组合事件。所有 DB 变更与 Outbox 必须同一主库事务。
2. 先确认 `AuthVersionOutboxProducer` 的事务嵌套语义，确保调用方事务与内部 `TransactionalOperator` 共享同一 R2DBC Connection；增加真实事务集成测试证明授权关系、auth_version、Outbox 同提交/同回滚。
3. `deleteUser` 拆分“移除当前租户成员”和“删除全局用户”语义。前者只影响目标用户授权快照，事务内写 `TENANT_MEMBERSHIP`；最后一个成员删除须在同一事务内写可持久保留的 `USER_DELETION` tombstone/outbox，再按外键约束安全删除或软删除主记录。
4. BFF Session 远程撤销不能纳入 PostgreSQL ACID 事务。建议 DB 事务先提交撤权事件，再通过可靠异步消费者完成 Session 清理；如需同步 fail-closed，需单独定义失败/补偿/重试语义，不能把远程 HTTP 当成事务原子操作。
5. 对租户成员角色变更，必须考虑 user-global auth_version 会使该用户其他租户令牌也失效；这是当前模型语义，不应误称 tenant-scoped。

## 验收状态

- 源码静态复核：REVIEWED（仅上述文件与方法）
- Maven compile / JUnit / PostgreSQL IT：NOT_RUN
- Redis / Gateway / Bearer JWT / Cookie Session 联调：NOT_RUN
- PR / merge / deploy：NOT_CREATED / NOT_MERGED / NOT_DEPLOYED
