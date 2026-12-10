# AuthVersion Outbox Flyway 版本冲突与失败预算补强（2026-12-10）

## 发现的迁移冲突

对 Backend 的 `fix/auth-version-outbox-empty-renewal-fail-closed` 与 `fix/user-status-auth-version-outbox-20261210` 进行文件级核对，发现两条分支都包含：

- `V291__auth_version_outbox_mfa_reset_event.sql`
- 用户状态分支额外包含 `V291__align_auth_version_outbox_event_types.sql`

两个不同文件使用相同 Flyway 版本号 V291。若直接合并，Flyway 会遇到重复版本迁移，不能视为可部署状态。

## 修复分支

- 分支：`fix/auth-version-outbox-flyway-v294-alignment-20261210`
- 基线：`fix/user-status-auth-version-outbox-20261210`
- 当前相对基线：ahead 5 / behind 0
- 最新提交：`60395ff8787c8d0380cc624d952b45852093fdd1`

### 迁移版本处理

1. 保留已存在的 `V291__auth_version_outbox_mfa_reset_event.sql`。
2. 将重复版本的完整事件白名单迁移从 V291 调整为 `V294__align_auth_version_outbox_event_types.sql`。
3. V294 同时兼容删除旧的自动命名约束 `onevue_auth_version_outbox_event_type_check` 和此前分支命名的 `ck_auth_version_outbox_event_type`，然后建立唯一的完整事件白名单约束。
4. V294 包含 Producer 使用的 10 种事件类型。
5. 不修改 V290、V291 等已存在迁移。

V292/V293 来自 Worker 安全分支，最终集成的目标迁移顺序应为 V290、V291、V292、V293、V294、V295。当前修复分支从用户状态分支派生，尚未包含 V292/V293；不可单独把此分支作为完整迁移链验收。

## 追加发现：失败预算可被状态转换绕过

V293 已限制计数器只能单调增加，并且增加时必须符合 CLAIMED 失败或租约回收语义；但它没有反向强制每一次 `CLAIMED -> RETRY/DEAD` 都必须增加一种计数器。数据库写入者若绕过 Worker，理论上可只变更状态和错误码而不消耗失败预算。

### V295 补强

新增 `V295__require_outbox_failure_counter_on_claim_failure.sql`：

- 每次 `CLAIMED -> RETRY/DEAD` 必须且只能选择一种：
  - `failure_count` 增加 1，`lease_expiration_count` 不变，错误码不是 `LEASE_EXPIRED`；
  - `lease_expiration_count` 增加 1，`failure_count` 不变，错误码为 `LEASE_EXPIRED`。
- 不重复创建 V293 已创建的 `ck_auth_version_outbox_attempt_counters` 约束。
- 使用 `CREATE OR REPLACE FUNCTION` 更新 V290 创建、V293 替换的同一触发器函数；现有触发器仍调用该函数。
- 静态迁移测试增加 V294/V295 契约断言。

## 静态复核

- V290/V291 文件存在。
- Worker 安全分支提供 V292/V293。
- 修复分支提供 V294/V295。
- V294 事件白名单与 Producer 的 10 种事件类型静态一致。
- 重复的 V291 align 文件已从修复分支移除，compare 识别为重命名到 V294。
- V295 未重复添加 V293 的 attempt counter constraint。
- V294/V295 静态测试方法已加入。

## 验收边界

- GitHub 文件和 compare 静态复核：完成。
- Maven/JUnit：NOT_RUN。
- Flyway 空库迁移：NOT_RUN。
- 从旧版本升级迁移：NOT_RUN。
- PostgreSQL Trigger 正反向状态转换测试：NOT_RUN。
- 未创建 PR、未合并、未部署。

后续真实 PostgreSQL IT 必须覆盖：缺少计数器的 CLAIMED->RETRY/DEAD 被拒绝；合法业务失败只增加 failure_count；合法租约过期只增加 lease_expiration_count；两种计数同时增加、均不增加、错误码与计数不匹配均被拒绝；DELIVERED 不可修改。


## 后续双向分支比较补充

- Worker 分支 `fix/auth-version-outbox-empty-renewal-fail-closed` 与 Flyway 修复分支 `fix/auth-version-outbox-flyway-v294-alignment-20261210` 的 merge-base 均为共同 main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`，两条分支完全分叉。
- Worker 分支相对共同 main ahead 43；Flyway 修复分支相对共同 main ahead 22。
- `AuthVersionOutboxMigrationTest.java` 是明确的跨分支冲突文件；此外 Worker 相关实现/IT 与权限业务实现/IT 也有独立修改，必须专门集成分支逐文件处理。
- Flyway 修复分支最新已知提交：`60395ff8787c8d0380cc624d952b45852093fdd1`；其相对用户状态分支 ahead 5 / behind 0。
- Backend #1559 已追加双向 compare 结果，评论 ID：7588841788。
