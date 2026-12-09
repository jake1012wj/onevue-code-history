# assignRoles 撤权事务与锁序审查（2026-12-09）

## 1. 审查基线

- Backend 仓库：`jake1012wj/onevue-webflux`
- Backend main：`be5bc6a3871a3629e3e66956bc00e12dd73d8808`
- 审查范围：`AdminServiceImpl.assignRoles/replaceRoles`、V290 Outbox、V1 基线表结构、R2DBC 事务管理器、角色权限/成员变更入口。
- 本文是实施前审查记录，不代表已修改运行时行为。

## 2. 已核实的数据库结构

来源：`onevue-system/src/main/resources/db/migration/V1__baseline_schema.sql`、V26、V290。

### 2.1 用户与租户成员

- `onevue_user.id` 为 BIGINT 主键；`onevue_user.auth_version` 由 V26 增加，BIGINT NOT NULL DEFAULT 1。
- V1 中 `onevue_user.tenant_id` 也是 BIGINT NOT NULL，但它是旧用户主表字段；不能将它误认为多租户成员关系的唯一来源。
- `onevue_user_tenant.id` 为 BIGINT 主键。
- `onevue_user_tenant.user_id`、`tenant_id` 均为 BIGINT NOT NULL，`status` 为 INTEGER NOT NULL DEFAULT 1。
- V1 有 `UNIQUE(user_id, tenant_id)`，约束名 `uk_user_tenant`；用户和租户均有外键。
- 成员锁应定位到 `user_id + tenant_id` 对应的成员行，并检查 `status=1`。不能把成员表的 `id` 当成用户 ID。

### 2.2 用户角色关系

- `onevue_user_role` 的 `user_id`、`role_id`、`tenant_id` 均为 BIGINT NOT NULL。
- 当前 `replaceRoles` 先按 `user_id + tenant_id` DELETE，再串行 INSERT。
- V1 有 `(tenant_id, user_id)` 辅助索引；该表主键是独立 BIGINT id。
- 替换过程必须与 auth_version 更新和 Outbox INSERT 共用同一 PostgreSQL 事务。

### 2.3 V290 Outbox

- `event_id` UUID 主键。
- `user_id`、`auth_version` BIGINT NOT NULL。
- `tenant_id` BIGINT 可空，仅记录触发变更的租户上下文。
- `event_type` allowlist 包含 `USER_ROLE_ASSIGNMENT`。
- `aggregate_key` VARCHAR(200) NOT NULL。
- 新事件必须以 PENDING / attempt_count=0 / 无 claim lease / 无 delivered_at / 无 last_error_code 状态创建。
- 唯一约束 `UNIQUE(user_id, auth_version)`。
- 版本语义第一阶段为 user-global；不得在本批次擅自变成 tenant-scoped。

## 3. 当前实现事实

### 3.1 assignRoles

- 当前方法有 `@Transactional`，但未显式指定 `transactionManager`。
- 当前执行顺序是先查成员、再查目标用户、再查目标角色，最后调用 `replaceRoles`。
- 角色范围查询没有 `FOR UPDATE`。
- 空角色集合会直接调用 `replaceRoles`。
- `replaceRoles` 只有 DELETE + INSERT；未锁定用户/成员行，未更新 `onevue_user.auth_version`，未插入 V290 Outbox。

### 3.2 角色权限与成员变更

- `assignRolePermissions` 当前先取 `findUserIds` 成员快照，再调用 `assignPermissions`，最后逐用户执行远程 Session revoke。
- 该快照与权限变更之间有 TOCTOU 窗口；Session revoke 不等价于 JWT auth_version 撤权。
- `RoleServiceImpl.assignPermissions`、`assignUsers`、`assignDataDepts` 有响应式事务，但不能据此认定已为全部受影响用户递增版本并写 Outbox。

## 4. 事务管理器审查

`R2dbcMultiDataSourceConfig.transactionManager` 创建 `R2dbcTransactionManager(routingConnectionFactory)`。

正式改动前必须再确认：
1. `AdminServiceImpl` 注入的 `DatabaseClient` 确实使用同一个 routingConnectionFactory；
2. 该服务的 Spring 响应式事务代理生效；
3. SQL 调用沿同一 Reactor Context 执行，没有在事务链外订阅或切换到独立连接；
4. PostgreSQL IT 使用与应用相同的事务管理器/连接工厂配置。

不得仅凭 `@Transactional` 注解就声称 SQL 已处于同一事务。

## 5. 锁序风险：当前不能直接按“用户行 -> 角色行”编码

存在两个并发写入方向：
- 用户角色分配：需要序列化同一用户的版本递增，并修改用户-角色关系；
- 角色权限变更：需要序列化角色定义变更，并覆盖该角色当前全部成员的认证版本。

如果 assignRoles 先锁用户再锁角色，而角色权限变更先锁角色再锁用户，会形成典型的反向锁序和死锁风险。当前两个入口的实现并未建立共同锁序。

因此不能只在 assignRoles 内部临时添加 `FOR UPDATE` 就宣称并发安全。需要先确定并统一授权写入口锁序。

## 6. 推荐的统一锁序协议（待评审）

建议采用“授权对象锁 -> 用户锁 -> 成员锁 -> 授权关系写入 -> 版本/Outbox”的协议：

1. **角色变更入口**：先按 role_id 升序锁定所有相关角色行；再按 user_id 升序锁定完整受影响用户集合；最后按 (user_id, tenant_id) 稳定顺序锁定成员行。
2. **用户角色分配入口**：在取得稳定的当前/目标角色集合后，按 role_id 升序锁定涉及角色；然后锁用户行，再锁目标租户成员行；锁后必须重新读取当前角色集合并校验集合未发生漂移，否则重试/失败，不得使用旧快照继续写入。
3. 对于空角色集合，仍需锁定用户和成员，并在确认关系确实变化后再更新版本与写 Outbox。
4. 所有涉及同一 user-global auth_version 的写入口必须锁定同一 `onevue_user` 行，版本只能通过数据库原子 `UPDATE ... RETURNING auth_version` 产生。
5. Outbox INSERT 必须与关系变更和 auth_version 更新处于同一事务。
6. 事务内禁止 Redis、远程 Session revoke、`.subscribe()`、`.block()`。
7. 若业务入口无法按该顺序取得完整受影响用户集合，则需设计显式的角色授权代际/锁协议，不允许用“先查询成员列表”替代并发一致性。

> 该协议为建议，不是已批准的最终锁序。需由数据库/并发、安全评审确认后实施；必要时使用 PostgreSQL 并发 IT 验证死锁、成员集合漂移和回滚。

## 7. assignRoles 事务写入目标

在统一锁序评审通过后，单事务内依次完成：
1. 锁定并校验用户行、有效成员行、目标角色范围；
2. 读取并比较旧角色集合与新角色集合；
3. 若无实际变化，按明确策略决定不递增版本、不生成事件；
4. 原子替换 `onevue_user_role`；
5. `UPDATE onevue_user SET auth_version = auth_version + 1 WHERE id = :userId RETURNING auth_version`；
6. 使用返回的新版本插入 V290：UUID event_id、user_id、auth_version、tenant_id、event_type=`USER_ROLE_ASSIGNMENT`、aggregate_key=`user:<id>`，其余状态字段使用 DDL 默认值；
7. 任一关系写入、版本更新或 Outbox 插入失败，整个事务回滚。

必须确认第 3 步的“无变化不 bump”策略是否与撤权审计策略一致；如无法可靠比较旧/新集合，宁可安全地额外撤权，但不能漏撤权。

## 8. 必需测试矩阵

| 场景 | 预期 |
|---|---|
| 正常角色替换 | 关系更新、auth_version +1、Outbox 1 条且版本一致 |
| 清空角色 | 删除关系并按策略 bump/Outbox |
| 关系 INSERT 中途失败 | 关系、版本、Outbox 全部回滚 |
| auth_version UPDATE 失败 | 关系与 Outbox 全部回滚 |
| Outbox INSERT 失败 | 关系与 auth_version 全部回滚 |
| 相同用户同租户并发分配 | 不丢更新、不重复版本、不产生版本唯一键冲突 |
| 同一用户跨租户并发授权变更 | user-global 版本串行递增；tenant_id 保留各事件来源 |
| 角色权限变更与用户角色分配并发 | 无死锁；受影响成员集合无遗漏 |
| 租户成员被停用并发角色分配 | 锁后状态校验阻止对失效成员继续授权 |

以上测试必须在真实 PostgreSQL IT 中执行；Mock 单测不能替代锁和事务回滚验收。

## 9. 验收边界

本次审查未修改 Backend 运行时代码，未运行 Maven、PostgreSQL IT 或本地可信 Runner。对应执行状态均为 `NOT_RUN`。本文件不能作为实现完成或验收通过的证据。

## 10. 后续任务

1. 将本文件中的统一锁序协议提交数据库/安全评审，重点确认是否引入授权代际协议。
2. 同步 PR #1564/#1565 到 Backend main `be5bc6a3871a3629e3e66956bc00e12dd73d8808`，再分别复核。
3. 评审通过后创建独立 PR 实施 assignRoles 原子撤权闭环和 PostgreSQL IT。
4. 随后统一角色权限、角色成员、数据范围、停用/删除/改密等写入口，防止仅修一个入口留下绕过路径。
