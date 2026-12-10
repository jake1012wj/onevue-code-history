# AuthVersion Outbox 删除语义与密码入口边界补充（2026-12-10）

## 本轮新增源码证据

默认分支文件：
- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/AuthVersionOutboxProducer.java`
- 文件 blob SHA：`26a3c87c4d3db0090d472eba979ad958bafc563c`

该类的真实行为：
1. `recordUserChanges` 对用户 ID 去重。
2. 每个用户先执行 `UPDATE onevue_user SET auth_version = auth_version + 1 WHERE id = :userId RETURNING auth_version`。
3. 用户行不存在或未返回版本时，Mono 抛出错误，不会继续写事件。
4. 然后 INSERT `onevue_auth_version_outbox`，并由 `TransactionalOperator` 包裹。
5. 注释声明使用主 PostgreSQL `transactionManager`，并要求加入调用方事务；但嵌套事务的实际共享连接/事务传播仍应由 PostgreSQL IT 证明。

## 删除场景的直接约束

当前 producer 的通用方法依赖用户行仍然存在。对用户执行 DELETE 后再调用 `recordUserChanges`，版本 UPDATE 将返回空并报错。因此：
- 删除用户前在同一事务内先调用 producer，可以先递增版本并写事件；但必须进一步确认 outbox 的 user_id 外键、删除级联规则和 Worker 是否要求关联用户行仍存在。
- 更稳妥的全局删除协议可能需要 tombstone：保留用户主记录或独立的稳定 subject/tombstone 表，先提交 USER_DELETION 事件，再异步完成物理清理；不能在没有核实 DDL/FK 与消费者查询条件前决定具体方案。
- 当前已读取的 V290 文件路径尝试未命中，因此本轮没有确认 outbox 外键行为；该项标记 NOT_VERIFIED，不做推断。

## 密码重置入口边界

默认分支 `onevue-auth/.../PasswordResetService.java` blob SHA：
`50ca38b0a810a5276a30545c5333f72fe1382f2b`

该服务的 `reset` 方法当前：
- 查询用户与租户成员关系、校验密保答案；
- 检查密码历史；
- 更新 `onevue_user.password`；
- 写入并裁剪密码历史；
- 调用 `sessionStore.deleteAllByUserId`；
- 未调用 AuthVersionOutboxProducer，未见显式事务边界。

独立分支 `fix/password-reset-auth-version-outbox-20261210` 有事务化实现与 PostgreSQL IT，但尚未合入默认分支。该服务只证明“密保自助重置”入口；本轮 GitHub code search 对 changePassword/updatePassword 返回空结果，搜索索引不足以证明不存在本人改密入口。因此本人主动改密调用链仍为 NOT_VERIFIED，不能与 reset 方法合并下结论。

## 需要补齐的验证

1. 读取 V290 实际迁移 DDL，确认 outbox.user_id 外键、ON DELETE 行为、索引和 Worker 查询是否依赖用户主表。
2. PostgreSQL IT：用户删除事件写入、物理删除/软删除策略、Outbox 保留、Worker 重试及用户行不存在场景。
3. 对 `recordUserChanges` 与外层事务进行真实 PostgreSQL 回滚验证，证明授权关系、auth_version、Outbox 原子提交。
4. 找到本人主动改密入口的实际 Controller/Service 调用链；不要因代码搜索无结果就宣称不存在。
5. 将密码重置分支实现与主干方法完整对照，合并前还需处理 Redis 清理失败后的可靠补偿问题。

## 验收状态

- Outbox producer 静态源码审查：REVIEWED
- 密保自助重置入口静态源码审查：REVIEWED
- Outbox DDL/FK/级联行为：NOT_VERIFIED
- 本人主动改密入口：NOT_VERIFIED
- Maven/JUnit/PostgreSQL/Redis/Gateway：NOT_RUN
- PR/merge/deploy：NOT_CREATED / NOT_MERGED / NOT_DEPLOYED
