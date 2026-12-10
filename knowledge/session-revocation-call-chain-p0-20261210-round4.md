# 2026-12-10 Session 撤权调用链第三轮：MFA 恢复与自助改密新增 P0

## 基线

- Backend main：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- 本轮通过 main Git tree 精确枚举相关文件，再读取关键源码。
- 仅静态源码顺序审查；未执行并发复现或运行时测试。

## P0-A：recoverMfa 在全量删除后重新保存旧 sessionId

文件：`onevue-auth/src/main/java/com/onevue/auth/bff/BffSessionService.java`
blob：`60133acfcee5e444c7c6ea35198713092c2007f0`

源码顺序：
1. `recoverMfa(sessionId, recoveryCode)` 先 `requireSession(sessionId)` 读取旧会话。
2. 消费恢复码后调用 `sessionStore.deleteAllByUserId(session.userId())`。
3. 删除完成后调用 `upgradeSession(session, AuthLevel.RECOVERY, MfaState.RECOVERY, ...)`。
4. `upgradeSession` 再次调用 `refreshAuthorizationSnapshot(session)`，其构造新 AuthSession 时保留原 `session.sessionId()`。
5. 随后 `sessionStore.save(...)` 把同一旧 sessionId 写回 Redis。

因此“先撤销用户所有会话”之后，恢复码流程又以相同 sessionId 写入一个降级会话。若撤权语义是所有旧会话都必须失效，则这不是完整撤权；且与并发登录/全量撤权竞态叠加时，没有 generation fencing 保护。不能把此行为直接描述为“旧会话不会复活”。

建议协议：恢复码成功后推进用户级权威 generation；当前恢复流程如需保留一个受限会话，必须生成全新 sessionId，并在原子协议中绑定新 generation；不能先 deleteAll 再普通 save 旧 sessionId。

## P0-B：自助密码重置没有在服务内推进 authVersion/写 Outbox

文件：
- `onevue-auth/src/main/java/com/onevue/auth/password/PasswordResetService.java`（本轮读取）
- `onevue-auth/src/main/java/com/onevue/auth/controller/PasswordResetController.java` blob `654111ad4ecd1c7395b290839b9f4f3273c30fda`
- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/AuthVersionOutboxProducer.java` blob `26a3c87c4d3db0090d472eba979ad958bafc563c`

当前 PasswordResetService.reset 顺序：
1. 更新 `onevue_user.password` / 密码修改时间；
2. 写入密码历史；
3. `sessionStore.deleteAllByUserId(user.id())`；
4. 未见调用 `AuthVersionOutboxProducer.recordUserChanges(..., "PASSWORD_CHANGE", ...)`；
5. 未见调用 `UserService.bumpAuthVersion`。

而 V290 Outbox 白名单包含 `PASSWORD_CHANGE`，AuthVersionOutboxProducer 的设计是同一 PostgreSQL 事务内递增 `onevue_user.auth_version` 并插入 Outbox。故该自助改密路径需要核实是否由其他 DB trigger/外层事务负责；在当前读取的 Service/Controller 路径中没有这样的证据。若无其他机制，旧 JWT 的 authVersion 不会因自助改密而失效。不能仅靠删除 BFF Session 解决所有 JWT/其他认证上下文撤权。

实施前需检查调用方事务边界、数据库 trigger、UserService 其他密码变更入口；然后将 password 更新、password history、auth_version increment、PASSWORD_CHANGE Outbox 纳入同一 PostgreSQL 事务。Redis 投影由 Outbox worker 异步单调推进；不能声称 DB 与 Redis 是同一个 ACID 事务。

## 已确认的相关协议

- BffSessionService 登录和外部登录：先将认证上下文 authVersion 单调投影 Redis，再创建 Session；但创建没有 generation 校验 + Session key + user index 原子化。
- refresh：find → refreshAuthorizationSnapshot → 生成 JWT → 普通 save；无 session version CAS，也无 generation CAS。
- logoutAll：requireSession → deleteAllByUserId；其语义依赖 Redis 索引清理，没有先推进 generation。
- InternalSessionController.delete / admin AuthSessionRevoker：最终都调用 deleteAllByUserId，没有 generation API。
- MFA admin reset 已先 bump DB authVersion 并 Redis 投影，再 deleteAll；但 DB bump 与 Redis 投影是两个边界，仍需明确 Outbox 事件/恢复语义。
- MFA confirm/verify rotate 路径会先 save 新 Session 再 delete 旧 Session；需在 generation fencing 设计中定义安全原子顺序。

## 实施门禁

1. 先确认恢复码降级会话是否产品上必须保留；如需保留，采用新 sessionId + 新 generation，禁止复用旧 sessionId。
2. 查明 PasswordResetService 的事务边界及所有密码变更路径；补 PASSWORD_CHANGE Outbox 同事务写入。
3. 建立 Session generation 权威协议；不能将 Session.version 当作 generation 或 CAS。
4. create/refresh/upgrade 全部使用 generation + session version 条件写。
5. 全量撤权先推进 generation，再异步清理 Session 索引/Redis key；清理失败不能使旧 Session 重新有效。
6. 新增差异化并发测试：recoverMfa deleteAll 后旧 sessionId 写回；password reset 后旧 JWT 仍可否决/接受的真实 authVersion 测试；refresh 与撤权竞争；恢复码使用并发。
7. 复用现有 RedisAuthSessionStoreIT / AuthVersionOutboxWorkerRedisPostgresIT，不重复做基础 happy path。

## 验收状态

- recoverMfa 删除后重写旧 sessionId：`CONFIRMED_BY_CODE_ORDER`
- PasswordResetService 本路径缺少显式 authVersion/Outbox 调用：`CONFIRMED_BY_SOURCE_PATH`
- 数据库 trigger/外层调用是否另有版本递增：`NOT_VERIFIED`
- 并发运行时复现：`NOT_RUN`
- generation fencing：`NOT_IMPLEMENTED`
- Maven/Redis/PostgreSQL/Gateway：`NOT_RUN`
- 未修改产品运行时代码、未创建 PR、未合并、未部署。
