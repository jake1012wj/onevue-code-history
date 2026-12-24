# V328 菜单删除语义与 R2DBC 事务资源边界核查（2026-12-25）

## 范围
- Backend：`jake1012wj/onevue-webflux`
- 核查基线：`206ee09e2074959259cb019ae7029725b1639bee`
- 工程约束文档分支：`docs/v328-navigation-lock-order-gate-20261225`
- 本记录只保存远程源码静态核查结果，不代表业务实现或测试通过。

## 已核实事实
1. `OnevueMenuServiceImpl.delete` 位于 `@Transactional(transactionManager = "transactionManager")` 事务内；当前先获取菜单树 advisory lock，再读取/校验菜单，最后调用 `ReactiveCrudRepository.delete(existing)`，实际是物理删除。
2. `OnevueMenuService` 没有 restore API。普通 update/save 与 delete 都拒绝已软删除菜单；现有单测明确覆盖这两个拒绝分支。
3. V1 baseline 的 `onevue_menu` 有 `is_deleted` 字段；仓储查询过滤软删除节点，结构校验也存在包含软删除后代的查询。不能仅凭当前物理删除路径推断数据库没有历史软删除数据。
4. V328 绑定表若对 `menu_id` 使用 `ON DELETE RESTRICT`，现有物理删除路径会与外键冲突。菜单删除必须迁移为同事务内逻辑停用/软删除，并同步 Resource/Action 状态、registry revision 和 Outbox。
5. 当前 R2DBC 配置中，`DatabaseClient`、`R2dbcEntityTemplate` 与 `R2dbcTransactionManager` 共享同一个 `routingConnectionFactory` Bean。新导航 Adapter 应复用该事务资源边界；静态配置不能代替 PostgreSQL IT 对连接身份、事务传播和回滚的证明。
6. 当前菜单写路径锁序是 menu-tree advisory lock → menu read/write；目标必须是 GLOBAL registry `FOR UPDATE` → menu-tree advisory lock → menu/catalog writes。

## 未决决策
- 软删除历史行的回填方案 A：所有菜单（包括已软删除）均建立绑定，已删除资源/动作初始化为 DISABLED。
- 方案 B：仅有效菜单建立绑定，未来 restore 时原子创建绑定/资源/动作。
- 在隔离 PostgreSQL 对软删除行、父子关系、BUTTON 父级、孤儿关系进行只读预检之前，不选择 A/B，不静默跳过非法记录。
- 如支持恢复，必须提供独立、受权限保护的 restore 命令；不得借普通 save/update 恢复。

## 实施与验收状态
- 本次业务代码变更：无。
- Java 25 编译：NOT_RUN。
- 单元测试：NOT_RUN。
- PostgreSQL IT：NOT_RUN。
- 本地仓库工作区：当前会话不可用。
- N2 Navigation Command Repository/Adapter：NOT_IMPLEMENTED。
- V328 Migration：NOT_IMPLEMENTED。
- 菜单逻辑删除/恢复：NOT_IMPLEMENTED。
- PEP：OFF。
- Outbox Worker：OFF。
- 不创建业务 PR，不合并，不部署。

## Backend 文档交付
- 文件：`apidoc/统一架构边界与标准验收流程.md`
- 新增章节：`A.29.4.10 菜单删除语义与 R2DBC 事务资源边界源码核查`
- 分支：`docs/v328-navigation-lock-order-gate-20261225`
- 文档 commit：`720a68caa2c3d491f70a1e25dc3d56d04585611c`
- 文档 blob（回读确认）：`4fb9b916f4640a0e42d0bee55f8dca92682fa503`

## 结论
当前最直接的实现阻塞不是缺少更多设计说明，而是物理菜单删除与 V328 RESTRICT 绑定关系不兼容，以及 restore/软删除历史回填策略尚未由真实数据库数据预检确定。下一步应先取得隔离 PostgreSQL 只读预检证据，再实现 N2、V328 和菜单生命周期的单事务闭环。