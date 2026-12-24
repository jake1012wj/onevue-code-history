# V328 菜单删除事务 IT 覆盖边界复核（2026-12-25）

## 核查基线
- Backend main：`206ee09e2074959259cb019ae7029725b1639bee`
- 约束分支：`docs/v328-navigation-lock-order-gate-20261225`
- Backend 新增章节：A.29.4.14
- 本记录只核对测试源码和断言范围；本轮没有执行测试。

## 已有局部 PostgreSQL IT 覆盖

1. `MenuPermissionSyncDataAdapterPostgresIT.permissionInsertParticipatesInCallerTransaction`：外层事务回滚后 `onevue_permission` 无残留。
2. `MenuPermissionSyncDataAdapterPostgresIT.menuSourceAttachParticipatesInCallerTransaction`：权限目录和 `onevue_permission_source` 在外层事务回滚后均无残留。
3. `RoleMenuDataPolicyBindingRepositoryPostgresIT.bindingInsertRollsBackWithOuterAuthorizationTransaction`：模拟后续授权 revision/Outbox 写入失败，角色菜单数据策略绑定随外层事务回滚。

这些测试直接证明的是对应 Adapter/Repository 参与各自测试事务管理器的局部能力，不等于生产菜单删除 Controller 的端到端事务证明。

## 尚未覆盖的菜单删除端到端事务

- `MenuController.delete` 标注 `@Transactional(transactionManager = "transactionManager")`。
- 响应式链路：菜单物理 DELETE → `MenuPermissionSyncService.detach` → audit。
- 现有 Adapter IT 使用自身隔离测试连接池创建 `R2dbcTransactionManager(pool)`；不能仅凭该测试推导生产 Controller、菜单 Repository 和 Adapter 使用同一事务连接。
- 需要真实 PostgreSQL Controller/Service 集成测试：detach 成功提交；detach 故障导致 DELETE 回滚；取消/超时回滚；验证事务上下文/连接身份。

## 补充的快照读取行为
- `RoleMenuDataPolicyBindingRepository.findByRole` 不 JOIN 菜单/策略定义，会返回历史绑定。
- `RoleMenuDataPolicyBindingSnapshotService.replace` 把该结果作为当前快照；完整目标集合省略的历史绑定会被 revision CAS 删除。
- 这是显式完整快照替换行为，不是查询已过滤失效绑定。

## 交付
- Backend 分支：`docs/v328-navigation-lock-order-gate-20261225`
- Backend commit：`b80995c0a2571d6ef7c10c6118172a3ed8d74ac6`
- Backend 文档 Blob：`491ec7e45df5f3744f97e832088622e3f6acfcc9`
- 新增章节：A.29.4.14

## 验收状态
- 局部 PostgreSQL IT 测试源码覆盖核对：完成。
- IT 实际执行：NOT_RUN。
- Controller 删除全链路事务原子性：NOT_VERIFIED。
- 目标数据库行数：NOT_VERIFIED。
- 业务代码改动：无；V328/N2/软删除/恢复：NOT_IMPLEMENTED。
- PEP：OFF；Outbox Worker：OFF。


## 主线同步记录
- 本轮复核发现 Backend main 已推进至 `70df75abcc066d6157385f46299482169394be9d`，其中已包含 A.29.4.7–A.29.4.9 的后续约束以及 A.29.4.12–A.29.4.13。
- 为避免原文档分支缺失主线已合入内容，基于该 main SHA 创建新分支：`docs/v328-mainline-sync-and-transaction-it-coverage-20261225`。
- 同步后提交：`3945295507686f2e92b2728a54d329ed37a96cca`；文档 Blob：`d8a5ae936c65246a44eac11ee1a24620baa03a36`。
- 远程回读确认新分支同时包含 A.29.4.7、A.29.4.8、两项不同来源的 A.29.4.9、A.29.4.10–A.29.4.14。旧分支保留，不删除。
- 新分支仍是文档工作分支，未创建/合并 PR；没有运行本地测试。
