# 自助密码重置认证版本 Outbox 修复（2026-12-10）

## 变更登记

- 仓库：`jake1012wj/onevue-webflux`
- 任务：Backend #1559
- 分支：`fix/password-reset-auth-version-outbox-20261210`
- 基线 SHA：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- 当前分支 HEAD：`cb9f3839bfb695196a591eefee1dd8b5c3c398b6`
- 相对 main：ahead 2 / behind 0（GitHub compare）
- 未创建 PR、未合并、未部署。

## 修改内容

### 生产代码

文件：`onevue-auth/src/main/java/com/onevue/auth/password/PasswordResetService.java`

提交：`de3c4f44cef6a60902e121ebcc322e1c606051fe`

1. 注入主 PostgreSQL `transactionManager`、`AuthVersionOutboxProducer`，使用响应式 `TransactionalOperator`。
2. 将用户查询、密码历史检查、密码更新、历史写入、`PASSWORD_CHANGE` authVersion 递增与 Outbox INSERT 放入同一 PostgreSQL 事务。
3. 用户行使用 `FOR UPDATE OF u`，串行化同一用户的密码历史检查和重置，避免并发自助重置绕过历史策略。
4. UPDATE 必须恰好影响一行，否则事务失败。
5. PostgreSQL 事务提交后才调用 Redis Session store 清理 BFF 会话；Redis 清理不混入 PostgreSQL ACID 事务。
6. Redis Session 清理失败时记录带 userId 的错误日志并向上游传播异常；密码及 Outbox 已提交，不会假装 DB 回滚。后续仍需 generation fencing 和可重试清理闭环。

### 新增 PostgreSQL 集成测试

文件：`onevue-auth/src/test/java/com/onevue/auth/password/PasswordResetServiceAuthVersionPostgresIT.java`

提交：`cb9f3839bfb695196a591eefee1dd8b5c3c398b6`

- 正常场景：验证密码更新、密码历史、authVersion +1、PASSWORD_CHANGE Outbox 一起提交，并在成功后清理 Session。
- 失败场景：通过临时表 CHECK constraint 人为拒绝 PASSWORD_CHANGE Outbox INSERT，验证密码、密码历史、authVersion、Outbox 全部回滚，且不执行 Redis Session 清理。
- 使用 `ONEVUE_IT_DB_URL`、独立应用账号和专用 `onevue_it*` 数据库校验；测试只创建 PostgreSQL TEMP 表，不操作共享业务表。

## 设计边界

- 事务操作使用同一个 R2DBC ConnectionFactory / `transactionManager`；`AuthVersionOutboxProducer` 的内部 TransactionalOperator 应参与外层事务。新增 IT 用同一 manager 验证该传播行为。
- authVersion 是现有 user-global 版本；本变更沿用现有模型，不擅自改成 tenant-scoped。
- 该路径同时做 BFF Session 清理，但 JWT 撤权依赖 Outbox Worker 投影；Worker 的仓库生产 Compose 已显式配置 enabled=true，真实运行状态仍待验证。
- 本变更不解决 Redis Session generation fencing，也不解决 `recoverMfa` 删除后旧 sessionId 被重新写回。

## 验收

- GitHub 分支 compare：`CONFIRMED`，ahead 2 / behind 0。
- 生产代码静态 diff：`REVIEWED`。
- 新增 PostgreSQL IT：`ADDED_NOT_RUN`。
- Maven compile/test：`NOT_RUN`（本轮没有可用的本地工作树/Runner 执行环境）。
- GitHub push workflow：本次提交 SHA 查询结果为空，`NO_RUN_RECORDED`。
- Redis/PostgreSQL/Gateway 联动：`NOT_RUN`。
- PR/merge/deploy：`NOT_CREATED / NOT_MERGED / NOT_DEPLOYED`。

## 后续门禁

1. 在可信本地 Runner 对精确 SHA `cb9f3839bfb695196a591eefee1dd8b5c3c398b6` 执行 Auth 模块编译与该 PostgreSQL IT。
2. 若 IT 失败，修复后重跑同一 suite，不重复创建新测试。
3. 对真实 Gateway signed JWT 做密码重置前后对照，证明旧 JWT 因 authVersion 投影被拒绝。
4. 验证 Redis Session 清理失败后的重试/可观测机制。
5. 独立继续 Session generation fencing 与 recoverMfa 新 sessionId 改造。
