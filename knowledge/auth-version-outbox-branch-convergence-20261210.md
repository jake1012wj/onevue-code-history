# AuthVersion Outbox 分支收敛与接口调用位置复核（2026-12-10）

## 复核范围与基线

- Backend 仓库：`jake1012wj/onevue-webflux`
- 本轮复核的 Backend main：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- 权限业务分支：`fix/user-status-auth-version-outbox-20261210`
- Worker 候选分支：`fix/auth-version-outbox-empty-renewal-fail-closed`
- 本记录仅包含 GitHub SHA 比较与源码静态审查；未执行本地 Maven、PostgreSQL、Redis 或可信 Runner。

## 一、28 个 auth-version 分支的收敛结论

本轮对 28 个相关分支相对上述 main 做 compare。重点结果：

| 分支 | ahead/behind | 变更文件数 | 结论 |
|---|---:|---:|---|
| `fix/auth-version-outbox-empty-renewal-fail-closed` | 43/0 | 10 | Worker 安全改进的优先审查候选 |
| `fix/auth-version-outbox-projection-deadline` | 38/0 | 10 | 相对 empty-renewal 祖先分支，落后 5 个提交 |
| `fix/auth-version-outbox-single-claim-safety` | 35/0 | 10 | 相对 empty-renewal 祖先分支，落后 8 个提交 |
| `fix/user-status-auth-version-outbox-20261210` | 17/0 | 8 | 用户、角色、数据范围等授权写路径增量 |
| `fix/password-reset-auth-version-outbox` | 8/0 | 3 | 修改 PasswordResetService、AdminServiceImpl，并含 Producer PostgreSQL IT |
| `fix/password-reset-auth-version-outbox-20261210` | 2/0 | 2 | 与另一个密码重置分支修改同一服务，须方法级比较 |
| `fix/self-password-change-auth-version-outbox-20261210` | 3/0 | 2 | 修改 AdminServiceImpl 与 AdminServiceRoleIsolationIT |

Worker 三个分支的祖先关系由 compare 直接确认：projection-deadline 相对 empty-renewal 落后 5 个提交；single-claim-safety 相对 empty-renewal 落后 8 个提交。因此应优先审查 empty-renewal 分支，停止并行维护较早 Worker 变体。此判断仅是分支谱系结论，不等于 Worker 已验收或可合并。

其他旧 A3、Gateway、Schema、R2DBC、测试分支中，存在大量 behind 数百提交或与 main 分叉的分支。不可直接合并旧分支；确有独有逻辑时只做定点移植。

## 二、集成冲突面

以下文件存在跨分支重叠，集成时必须方法级核对：

- `AdminServiceImpl.java`：user-status、password-reset（8提交分支）、self-password-change 均有修改。
- `AdminServiceRoleIsolationIT.java`：user-status 与 self-password-change 均有修改。
- `AuthVersionOutboxWorkerRedisPostgresIT.java`：user-status 与 Worker 分支均有修改。
- `PasswordResetService.java`：两个密码重置分支均有修改，且测试文件布局不同。

迁移依赖需按顺序验证：

1. V290：创建 Outbox 基础表。
2. V291：补齐 Producer 事件类型约束。
3. V292：增加业务失败与租约过期独立计数。
4. V293：增加计数状态转换数据库约束。

必须验证空库迁移、现网升级、已有数据兼容及回滚策略；不能只依赖各分支静态文件存在。

## 三、Worker 静态审查记录

在 `fix/auth-version-outbox-single-claim-safety` 分支检查到：

- Worker 将 batch-size 限制为 1，避免批量认领后串行等待期间租约提前耗尽。
- 投影期间按租约周期续租。
- 续租失败时中止投影处理，不使用失效 claim token 执行 ACK、RETRY 或 DEAD。
- V292 将 Redis 投影/ACK 失败次数与 Worker 租约过期次数分开计数。
- V293 约束计数单调递增，并限制仅在对应合法状态转换中递增。

这些是源码静态审查结论。真实 PostgreSQL Trigger、并发租约、Redis 投影与 ACK 故障恢复仍为 NOT_RUN。

## 四、UserController Endpoint 调用位置统计纠正

对权限分支的 `UserController.java` 按 Spring Mapping 注解重新扫描，确认对外 Endpoint 共 **20 个**，此前报告的 21 个是扫描口径误计，现以本次实际 Mapping 统计为准。

- 调用位置字段：20/20。
- 已核实真实调用链：1/20，`detail()` -> `onevue-admin/src/api/auth.ts#fetchUserInfo`。
- 待核实：19/20。
- 未标注：0/20。

本轮对 Admin 仓库若干常见 API 文件路径和 API 导出函数进行了检索，但没有取得其余 19 个 Endpoint 的真实调用方证据。不能将搜索无结果解释为调用不存在，也不能猜测页面/组件。

## 五、后续执行顺序

1. 以 empty-renewal 分支作为 Worker 安全增量优先审查候选，复核 V292/V293 与 V290/V291 的组合。
2. 规划单一集成分支，按方法与测试逐项整合 user-status、密码重置、本人改密；优先处理上文重叠文件。
3. 核实 Producer 与 Worker 是否访问同一 Outbox 表、同一主 PostgreSQL，以及事务管理器是否一致。
4. 继续追踪 UserController 19 个待核实接口，并盘点 Role/Permission Controller。
5. 获取可信本地 Runner 的真实执行证据后再更新验收状态。

## 六、验收状态与边界

- 本轮 compare 与源码审查：已完成。
- 本地 Maven / JUnit：NOT_RUN。
- PostgreSQL 空库/升级/事务 IT：NOT_RUN。
- Redis / Gateway / BFF E2E：NOT_RUN。
- GitHub Actions：目标提交未取得可确认的 workflow run 记录，不能记为 PASS。
- 未创建 PR、未合并、未部署。

任何后续验收报告都必须记录精确 40 位 commit SHA、实际执行命令、退出码、测试数、失败摘要与日志路径；没有执行证据一律保持 NOT_RUN / NOT_VERIFIED。
