# USER_DELETION Outbox Worker 在用户行不存在时的消费测试（2026-12-10）

## 变更

- Backend 仓库：`jake1012wj/onevue-webflux`
- 分支：`fix/user-status-auth-version-outbox-20261210`
- 提交：`7b48d20eef88d4342aea927806441ec5ae4edb28`
- 对比 main：ahead 4 / behind 0
- 修改文件：`onevue-auth/src/test/java/com/onevue/auth/outbox/AuthVersionOutboxWorkerRedisPostgresIT.java`

## Worker 静态核查结论

检查 main 上的：
- `AuthVersionOutboxWorker`
- `AuthVersionOutboxRepository`
- `AuthVersionProjectionStore`

Worker 处理事件只读取 Outbox 中的 user_id/auth_version，调用 Redis ProjectionStore.advance，再以 event_id/worker_id/claim_token ACK；消费者没有查询 `onevue_user`，也没有通过 UserRepository 加载用户。因此从当前代码路径看，用户物理删除后仍可将已存在的 Outbox 事件投影到 Redis 并 ACK。

ProjectionStore 使用 Redis Lua 单调推进版本，已有相同或更高版本时返回 false；Worker 将 false 视为安全可 ACK 的幂等结果。

## 新增 PostgreSQL + Redis IT

在既有真实 PostgreSQL + Redis Worker 集成测试中新增：
`userDeletionEventMustProjectAndDeliverWithoutUserRow`

测试准备随机 userId，先查询 `onevue_user` 确认用户行不存在，再插入 `USER_DELETION` Outbox 事件，调用真实 Worker，断言：
- 事件状态变为 DELIVERED；
- 没有错误码；
- attempt_count 为 1；
- Redis auth_version 投影键写入预期版本。

原 ACK 故障注入重试幂等测试保留；事件插入 helper 改为显式传入 eventType。

## 验收状态

- Worker / Repository / ProjectionStore 静态审查：REVIEWED。
- 新增真实 PG + Redis IT：ADDED_NOT_RUN。
- Maven/JUnit/PG/Redis：NOT_RUN。
- 真实删除用户事务与事件插入同事务：仍需独立业务 IT 验证。
- PR/合并/部署：未执行。

## 重要边界

该测试验证 Worker 对“用户行不存在但 Outbox 事件存在”的处理能力，不验证业务 deleteUser 在真实事务中是否正确先写事件再删除用户，也不验证生产 Redis 清理/旧 JWT Gateway 拒绝的全链路。Worker 静态代码不查询用户表，但 Redis 投影本身是否被 Gateway 实时读取仍需独立联调。

## 追加覆盖：旧删除事件不得回退较新 Redis 版本

Backend 后续提交：`4ca5a677b9817355f386d9bcf318291afff01caa`

新增 `staleDeletionEventMustNotDowngradeNewerRedisProjection`：
- 预先在 Redis 写入更高版本 29；
- 插入较旧的 USER_DELETION 事件版本 23；
- 执行真实 Worker；
- 断言事件可 DELIVERED，Redis 仍保持 29，不得被旧事件回退。

该用例覆盖多 Worker/重试时旧事件晚到的单调性边界。测试仍 ADDED_NOT_RUN。
