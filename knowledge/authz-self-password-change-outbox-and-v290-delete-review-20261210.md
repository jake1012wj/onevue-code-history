# 权限撤权主线复核：本人改密缺 Outbox、V290 无用户外键（2026-12-10）

## 当前 main 与三条 P0 分支

本轮重新查询 Backend 默认分支最近提交，main HEAD：
`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`

三条既有修复分支重新 compare main，结果未漂移：

| 分支 | HEAD | ahead/behind |
|---|---|---|
| `fix/password-reset-auth-version-outbox-20261210` | `cb9f3839bfb695196a591eefee1dd8b5c3c398b6` | 2 / 0 |
| `fix/mfa-recovery-session-id-rotation-20261210` | `4868280933bb2a1b307c6af52b73430163aeb617` | 6 / 0 |
| `fix/admin-mfa-session-scan-fail-closed-20261210` | `0f80f3db113f1c54666cf4e301b124efac98922e` | 4 / 0 |

三分支没有落后 main；本轮没有新的 workflow/本地 runner 执行证据。不得将 compare ahead 或测试文件存在描述成 PASS。

## 1. V290 DDL 真实约束：Outbox 没有 user_id 外键

文件：
`onevue-system/src/main/resources/db/migration/V290__auth_version_transactional_outbox.sql`

blob SHA：`3722b4514304f70b00c0789058163e8193268d5f`

DDL 创建 `onevue_auth_version_outbox.user_id BIGINT NOT NULL CHECK (user_id > 0)`，但没有 `REFERENCES onevue_user(id)`，也没有 ON DELETE CASCADE。表定义、约束、触发器完整静态复核确认：
- Outbox 行不受用户主表 FK 级联删除影响；
- 事件 identity 含 user_id/auth_version 等字段不可变；
- 事件状态机为 PENDING/CLAIMED/RETRY/DELIVERED/DEAD；
- 不应再把“Outbox 外键级联删除”当作已知风险或既定事实。

但这不等于删除事件链路已完成：通用 producer 先 UPDATE onevue_user 递增 auth_version，再 INSERT Outbox；用户物理删除后再调用 producer 仍会失败。正确方向是删除事务中先递增版本并写 USER_DELETION 事件，再执行删除，或使用明确 tombstone 协议；同时必须确认 Worker 是否只依赖 Outbox 事件本身（当前尚未拿到 Worker 源码完整证据）。

## 2. 找到本人主动改密入口：此前 NOT_VERIFIED 现纠正为已定位

文件：
`onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`

blob SHA：`29a64b6fa72987fd4ca611b3b08226b681b1476b`

`changeOwnPassword(oldPassword, newPassword)` 真实调用顺序：
1. 校验旧密码；
2. 校验新密码复杂度和密码历史；
3. 调用 `sessionRevoker.revokeAll(userId)`；
4. 更新 `onevue_user.password`；
5. 写入密码历史。

该方法没有调用 `AuthVersionOutboxProducer`，未见 DB auth_version 递增，也未见 `PASSWORD_CHANGE` Outbox；在本次读取的方法区间内也未见显式事务边界。

历史提交 `214b0f920e51d4357ef670b8d324f0240d84aa2c` 只为本人改密增加了先撤销 BFF Session 的行为；后续 `e30b0d02a3b3caa246231679489e186bf4d3b920` 补充了旧密码错误/撤销失败的测试。这些改动没有接入 AuthVersion Outbox。因此：
- BFF Cookie Session 可能被撤销；
- 已签发 Bearer JWT 的 auth_version 没有被该改密入口推进；
- 撤销先于密码持久化，写库失败会产生不必要的全端退出；
- 若撤销 HTTP 成功而后续密码写入失败，DB 和 Session 状态并非原子。

## 3. 密保重置修复分支保持未合并

分支 `fix/password-reset-auth-version-outbox-20261210` 当前 compare main ahead 2/behind 0，分支版 `PasswordResetService` 已将密码、历史、auth_version 和 Outbox 纳入 PostgreSQL TransactionalOperator，事务提交后再清理 Session。该修复只覆盖密保自助重置，不覆盖 `AdminServiceImpl.changeOwnPassword`。

## 4. 下一批 P0 具体修复

1. 为 `changeOwnPassword` 增加 `PASSWORD_CHANGE` 事件和 DB auth_version bump；密码、密码历史、版本、Outbox 必须同主库事务提交/回滚。
2. 明确外部 BFF Session 撤销策略：优先使用 Outbox 消费或提交后可靠清理，定义 Redis/HTTP 失败重试；不能将远程 HTTP 包进数据库事务假装原子。
3. 为 `updateUser`、`deleteUser` 增加同事务 Outbox；删除路径因 V290 无 FK，可设计“删除前 bump+insert USER_DELETION，再删除用户”的原子路径，但需验证消费者不要求用户行存在。
4. 给上述路径增加真实 PostgreSQL IT：成功提交、Outbox 插入失败全回滚、用户删除后 Outbox 仍可读取、Worker 投影用户行不存在时仍能处理。
5. 三条既有 P0 分支统一集成验收，尤其处理 `BffSessionServiceTest` 测试文件重叠。

## 验收状态

- Backend main HEAD 与三分支 compare：已查询
- V290 DDL：静态 REVIEWED；未执行真实 PostgreSQL DDL/删除验证
- 本人改密入口：静态 REVIEWED，明确缺 PASSWORD_CHANGE Outbox
- Worker 删除用户后的处理：NOT_VERIFIED
- Maven/JUnit/PostgreSQL/Redis/Gateway：NOT_RUN
- PR/merge/deploy：NOT_CREATED / NOT_MERGED / NOT_DEPLOYED
