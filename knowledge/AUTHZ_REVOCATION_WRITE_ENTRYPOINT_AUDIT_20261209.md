# 授权撤权写入入口与事务边界审计（2026-12-09）

> 状态：源码静态审计 / REVIEW_REQUIRED  
> 仓库：`jake1012wj/onevue-webflux`  
> 基准：Backend `main` = `42d49971297a056982a6da7c131c3042caf4f61f`  
> 本文不是运行时代码修复，也不代表测试通过。

## 1. 审计结论

当前撤权缺口不止此前聚焦的用户角色分配、用户数据范围和角色权限码。至少还需要覆盖：

- 角色成员关系替换（角色授予/撤销用户）。
- 角色自定义机构范围替换（影响该角色全部成员）。
- 用户停用、租户成员删除/退出。
- 密码重置与本人改密。
- 角色权限码变更对所有角色成员的影响。
- 其他角色级数据范围、菜单、字段权限和权限目录写入入口。

本轮只对下列明确源码范围完成定位；没有声称已完成全仓库所有写入口扫描。

## 2. 入口与当前行为矩阵

| 入口 | 当前实现位置 | 当前事务/副作用观察 | 撤权缺口 / 风险 |
|---|---|---|---|
| 用户角色分配 | `AdminServiceImpl.assignRoles`，约 3854 行；Controller `UserController.assignRoles` | 方法标注 `@Transactional`，调用 `replaceRoles`；本轮未见 DB authVersion bump / Outbox | 角色变更提交后旧 JWT 可能继续携带旧 roles/permissions |
| 用户数据范围 | `AdminServiceImpl.saveUserDataPermissions`，约 1507 行；Controller 保存入口约 555 行 | DELETE + 多批 INSERT；方法本身未见 `@Transactional` | 可能部分写入；没有版本递增和可靠撤权事件 |
| 角色权限码 | `AdminServiceImpl.assignRolePermissions`，约 3814 行；`RoleServiceImpl.assignPermissions` 约 356 行 | 先查用户 ID，再调用角色服务事务替换权限，之后逐用户 `sessionRevoker.revokeAll` | 授权写入与远程 Session 撤销不原子；JWT 撤权不应依赖 Session 撤销 |
| 角色成员分配 | `AdminServiceImpl.assignRoleUsers`，约 3789 行；`RoleServiceImpl.assignUsers` 约 475 行 | RoleService 方法有 `@Transactional(transactionManager = "transactionManager")`，先校验租户用户，再删除重建关系 | 角色成员集合变化影响用户有效角色；当前调用链未见受影响用户 authVersion/Outbox |
| 角色自定义机构范围 | `AdminServiceImpl.assignRoleDepts`，约 3766 行；`RoleServiceImpl.assignDataDepts` 约 270 行附近 | RoleService 方法有事务，替换 role_dept | 该角色全体成员的数据范围可能变化；未见用户级撤权事件 |
| 用户停用 | `AdminServiceImpl.updateUser`，约 1328 行 | 停用时先调用远程 `sessionRevoker.revokeAll`，再更新 `onevue_user.status` 和资料；方法未见事务注解 | Session 撤销与用户状态写入不原子；未见 authVersion bump / Outbox |
| 删除租户成员 | `AdminServiceImpl.deleteUser`，约 1400 行附近 | 先远程撤销 Session，再删除员工与租户成员关系；需继续读取方法完整尾部确认用户记录是否保留 | 租户成员关系失效应立即影响该租户凭证；不能只依赖 BFF Session |
| 管理员重置密码 | `AdminServiceImpl.resetPassword`，约 1758 行 | 先校验密码、远程撤销 Session，再保存密码与历史；未见同事务版本递增 | Bearer JWT 是否失效不应依赖 Session revoke；保存成功后必须可靠撤权 |
| 本人修改密码 | `AdminServiceImpl.changeOwnPassword`，约 1820 行 | 先远程撤销 Session，再保存密码与历史；未见同事务版本递增 | 同上，且需要防止并发改密导致旧凭证继续有效 |

> 行号为上述基准版本的定位辅助；实现时应重新定位，避免直接依赖行号。

## 3. 已确认的关键实现细节

### 3.1 用户数据范围不是原子替换

`saveUserDataPermissions` 当前执行：
1. `DELETE FROM onevue_user_data_scope`；
2. 依次插入 OFFICE、COMPANY、USER、ROLE；
3. 方法本身未见事务注解；
4. 未调用 `UserRepository.bumpAuthVersion`；
5. 未写授权撤权 Outbox。

必须验证其调用方/代理层是否存在外层事务；在没有证据前，不应断言实际数据库操作一定非事务，但此方法本身未声明事务边界。

### 3.2 角色权限变更的用户集合存在并发窗口

当前 `assignRolePermissions` 的外层顺序为：
1. `roleService.findUserIds` 读取角色成员；
2. `roleService.assignPermissions` 在自己的事务中替换权限码；
3. 对步骤 1 的用户列表逐个调用远程 `sessionRevoker.revokeAll`。

角色成员集合读取与权限变更不是同一事务快照。并发角色成员增删可能导致受影响用户集合遗漏；逐用户远程撤销也不能替代 DB 授权版本和事务 Outbox。

建议改为单个授权事务内锁定/读取角色与成员集合、修改授权、对受影响用户递增 DB 版本并写 Outbox；远程 Session 撤销通过独立可靠事件完成。

### 3.3 角色用户分配和角色机构范围也属于撤权事件源

`RoleServiceImpl.assignUsers` 与 `assignDataDepts` 本身已有事务，但事务化写入不等于完成撤权。必须在同一事务中记录变更所影响的用户集合，并递增其 user-global authVersion / 写 Outbox。若受影响用户数量过大，需要设计有界批处理协议和可见的未完成状态，不可悄悄漏掉一部分用户。

### 3.4 密码/停用路径不能只撤销 Session

`updateUser`、`resetPassword`、`changeOwnPassword` 当前通过 `sessionRevoker.revokeAll` 处理会话。该副作用不等价于 Bearer JWT 撤权。需要将状态/密码更新、DB authVersion bump、Outbox 事件纳入一致的授权/凭证变更事务；Session revoke 由可靠消费者独立执行。

## 4. 必须采用的目标事务契约

对所有影响有效权限或身份有效性的变更，统一要求：

1. 在事务内校验租户、目标资源和完整受影响用户集合。
2. 锁定需要稳定快照的授权聚合（角色/成员/用户授权记录），定义并发更新冲突策略。
3. 修改授权关系或安全属性。
4. 对每个受影响用户执行 DB 权威 `auth_version = auth_version + 1`，并取得递增后的版本。
5. 在同一 PostgreSQL 事务写入授权版本 Outbox（以及需要时的独立 Session revoke Outbox）。
6. 任一步失败则全部回滚。
7. 事务提交后由消费者进行 Redis 单调 CAS 投影、Session 撤销、审计与指标更新。
8. Gateway 对普通用户 Token 按明确凭证类型校验 DB 权威版本/受控投影；Redis miss 必须有 DB 回源恢复策略。
9. File delegated Token 使用专门 audience/purpose/scope/资源绑定规则，不得落入普通用户 JWT 的“缺少 authVersion 即放行”分支。

## 5. 并发和规模要求

- 角色成员集合读取与角色权限变更必须处于同一锁定/事务边界，避免 TOCTOU。
- 用户同时被多个角色授权变更影响时，DB 版本递增必须单调，事件按用户版本排序投影；消费可乱序，但 Redis 不能回退。
- 批量角色影响大量用户时，明确单事务上限、锁顺序、死锁重试和超大批量方案；不能把“先更新角色、之后异步慢慢撤权”描述为即时撤权。
- 角色成员变更与角色权限变更并发时，必须证明没有新成员拿到旧版本或旧成员保留旧权限。
- 删除用户/退出租户时，区分 user-global token、tenant membership 和其他租户会话语义。
- 事件必须幂等，Session revoke 与 JWT version projection 分开追踪。

## 6. 下一批源码审计清单（未完成）

- [ ] 全仓库所有 `onevue_user_role` 写入点。
- [ ] 全仓库所有 `onevue_role_permission` 写入点。
- [ ] 全仓库所有 `onevue_role_dept` / `data_scope` / `biz_scope` / `field_permissions` 写入点。
- [ ] `onevue_user_tenant` 成员状态/删除/角色字段写入点。
- [ ] 用户锁定、禁用、删除、密码、MFA、安全问题、凭证重置写入点。
- [ ] 所有 `auth_version` 写入、签发、缓存初始化、校验、回源路径。
- [ ] 所有 JWT 签发器、服务身份、任务 Token、File delegated Token 分类。
- [ ] 授权缓存（菜单、权限码、数据范围、租户上下文）写入与失效点。
- [ ] 对每个写入口追踪 Controller → Service → Repository/SQL、事务管理器、Reactor Context 和真实数据消费链。
- [ ] 为每条路径增加成功、回滚、并发、重复事件、Redis/DB 故障测试。

## 7. 验收状态

| 项目 | 状态 |
|---|---|
| 指定源码静态读取与定位 | 已完成（本文件列明范围） |
| 全仓库授权写入入口扫描 | NOT_VERIFIED |
| Outbox 运行时代码 | NOT_RUN / 未实现 |
| Backend 构建 | NOT_RUN |
| 单元测试 | NOT_RUN |
| PostgreSQL 集成与并发测试 | NOT_RUN |
| API / E2E / 独立安全验收 | NOT_RUN |

## 8. 本轮读取的源码 Blob

- `AdminServiceImpl.java`：`e3c431d8db015418126990ab7830c4f496154038`
- `RoleServiceImpl.java`：`c5834465b981d94148bfddeb8fe50ab00a3a6aa4`
- `UserController.java`：`6e75d6f09f0392988926776fb3ed722f17f147a5`
- `AuthVersionStore.java`：`fadc9e8f83d36b7b870e56533dc07dc4b4d3103e`
- `AuthVersionFilter.java`：`9a229a324d80c1d272849e604f28fec072305b05`
- `UserRepository.java`：`aa7247f48f9b9a04990569100fcbb8ebcd207c8e`
- `TokenServiceImpl.java`：`889f9052cedd2bb9fde4a181d511935dfd200719`
- `AuthServiceImpl.java`：`ab8edf551a4c163e5bf9ea540dc7f1de2c51571f`

