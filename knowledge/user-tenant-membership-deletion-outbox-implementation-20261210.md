# 租户成员移除与用户物理删除接入 AuthVersion Outbox（2026-12-10）

## 变更信息

- Backend：`jake1012wj/onevue-webflux`
- 分支：`fix/user-status-auth-version-outbox-20261210`
- 提交：`1077d7694257fbf2d535089abcacfa8595f5635c`
- 基线：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- Compare：ahead 3 / behind 0
- 文件：`onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`
- 关联：Backend #1559

## 本次实现

`AdminServiceImpl.deleteUser` 增加 `@Transactional(transactionManager = "transactionManager")`。

- 删除当前租户的 `onevue_user_tenant` 关系后，若实际删除行数大于 0，写入 `TENANT_MEMBERSHIP` 事件。
- 删除后查询用户剩余租户成员关系数；若为 0，在物理删除用户前写入 `USER_DELETION` 事件。
- 随后删除密码历史并删除用户。
- Outbox Producer 先递增用户 auth_version 再插入事件；因此必须在物理删除用户之前调用。
- 当前已核实 V290 Outbox 的 user_id 没有指向 onevue_user 的外键约束，事件记录结构上可在用户删除后保留。

## 未解决的关键风险

1. Outbox Worker 对 USER_DELETION 事件是否要求用户行仍存在、能否在用户删除后完成 Redis 投影/ACK，尚未核实。DDL 无 FK 不代表消费者可处理 tombstone。
2. 当前远程 `sessionRevoker.revokeAll` 仍在 PostgreSQL 事务提交前调用；数据库回滚无法恢复已清除的 Redis/远程 Session。
3. 当前每次移除租户关系仍调用全用户 Session revoke，可能影响用户在其他租户中的会话；需要明确 user-global auth_version 与 tenant_id 审计上下文的安全语义。
4. 需确认 Spring Reactive Transactional 与 Producer 内部 TransactionalOperator 共享同一连接/事务。

## 验收状态

- 静态源码检查：REVIEWED。
- PostgreSQL 真实事务提交/回滚：NOT_RUN。
- Outbox INSERT 失败时成员关系/用户删除整体回滚：NOT_RUN。
- Worker 用户行不存在时消费 USER_DELETION：NOT_VERIFIED。
- Maven/JUnit/Redis/Gateway：NOT_RUN。
- 精确提交 SHA push / pull_request workflow：均无运行记录。
- PR/合并/部署：未执行。

## 下一步

- 增加 PostgreSQL IT，验证成员关系删除、用户物理删除、auth_version 与 Outbox 的原子性。
- 对 Outbox INSERT 注入失败，断言成员关系、密码历史、用户行及 auth_version 全部回滚。
- 对真实 Worker 做用户行不存在场景的 Redis 投影、ACK、重试测试。
- 设计事务提交后 Session 清理的持久化补偿流程，并评估按租户会话隔离撤销的必要性。
