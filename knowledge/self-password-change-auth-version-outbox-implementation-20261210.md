# 本人主动改密 PASSWORD_CHANGE Outbox 首轮实现（2026-12-10）

## 变更

Backend 分支：`fix/self-password-change-auth-version-outbox-20261210`

基线：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`

提交：`2ad9e4dfce5faf2fbfdfe47e30dd363d2110d4e3`

文件：`onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`

本轮仅做一个窄范围变更：
1. 为 `changeOwnPassword` 增加 `@Transactional(transactionManager = "transactionManager")`。
2. 密码保存和密码历史写入之后，调用 `authVersionOutboxProducer.recordUserChanges(List.of(userId), null, "PASSWORD_CHANGE", "self-password-change:" + userId)`。
3. 该服务已有 `AuthVersionOutboxProducer` 注入，且字段注释声明其与当前主 PostgreSQL 事务共享 transactionManager；本次不增加第二套生产者。

Compare main：ahead 1 / behind 0；仅修改 AdminServiceImpl 一个文件，4 additions / 1 deletion。

## 重要边界与尚未解决项

- 当前代码仍在数据库事务内、密码持久化之前调用远程 `sessionRevoker.revokeAll`。远程副作用无法与 PostgreSQL 原子提交；如果随后 DB/Outbox 失败，可能发生会话已撤销但密码未变更。此处本轮未重构，后续需改为提交后清理 + 持久重试/Outbox消费。
- 当前 Outbox 事件 tenant_id 传 null：本人改密是 user-global 事件，不绑定某一个租户；聚合键是 `self-password-change:{userId}`。
- 需要确认 `recordPasswordHistory`、UserRepository 和 producer 使用的连接都参与同一个 R2DBC transactionManager。注解与已有注入关系提供设计依据，但尚未由 PostgreSQL 回滚测试证明。
- 现有 `AdminServiceRoleIsolationIT` 的 TestConfig 把 `AuthVersionOutboxProducer` mock 成 `Mono.empty()`。因此该 IT 不能证明真实 auth_version/Outbox 写入；必须增加真实 Producer/PG 测试，或新增独立 PG IT。
- 本轮没有新增测试，也没有执行编译或测试。

## 后续验收任务

1. 在专用 PG IT 中配置真实 producer 和真实迁移，验证密码、历史、auth_version、Outbox 同时提交。
2. 注入 Outbox INSERT 约束失败，断言密码和密码历史回滚、auth_version 不递增、无 Outbox 行。
3. 验证旧密码错误/密码策略错误时不产生 Outbox，SessionRevoker 不被调用。
4. 设计并实现提交后 Session 撤销的可靠补偿，避免把远程 HTTP 当作数据库事务的一部分。
5. 再推进 updateUser 状态/成员角色与 deleteUser 的 Outbox 事务化；不把本次本人改密修复误报为覆盖所有用户状态入口。

## 验收状态

- 代码变更：已提交到独立分支
- 静态 diff：已复核
- Compare：ahead 1 / behind 0
- workflow：无该 SHA 的 pull_request workflow run
- Maven compile / JUnit / PostgreSQL / Redis / Gateway：NOT_RUN
- PR / merge / deploy：未执行


## 2026-12-10 后续测试契约补充

Backend 同一分支新增测试提交：
- `52d3b02956d2f441f6666f25d4aa1f0c7a8df614`：将 AuthVersionOutboxProducer mock 注入既有 `AdminServiceRoleIsolationIT`，成功改密用例验证精确调用 `recordUserChanges(List.of(userId), null, "PASSWORD_CHANGE", "self-password-change:" + userId)`。
- `251bbad0a91a51586c055afaef55dafc89f3fa00`：在测试前清理 SessionRevoker 和 Producer mock 的历史交互，避免同一测试上下文中其他测试调用污染次数断言。

该测试只证明 AdminService 到 Producer 的调用契约，不证明 Producer 真正写入 PostgreSQL。TestConfig 仍将 Producer mock 为 `Mono.empty()`，真实 auth_version/Outbox 原子提交及失败回滚仍需专用 PostgreSQL IT。
