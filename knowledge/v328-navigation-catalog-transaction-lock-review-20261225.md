# OneVue V328 导航目录事务锁原语与写入口复核

- 日期：2026-12-25
- Backend 仓库：`jake1012wj/onevue-webflux`
- 工作分支：`work/v328-navigation-ddl-contract-20261225`
- 本轮提交：`2c3be93775cefc26648e6c6da245b8c9575a4173`
- 权威架构文档：`apidoc/统一架构边界与标准验收流程.md`，版本 1.9.80
- 文档 Blob：`4fc8b63c78b53c5a0585d82ee09ebadafb586c24`
- 状态：`TRANSACTION_CONTRACT_REFINED_NOT_IMPLEMENTED`
- 本地验收：`LOCAL_NOT_RUN`
- PEP：OFF；Outbox Worker：OFF。

## 1. 新确认的源码事实

- `OnevueMenuServiceImpl.save()`、`savePermissionMountedButton()`、`delete()` 均使用 `@Transactional(transactionManager = "transactionManager")`。
- save 两入口进入 `saveInternal()`，当前先取得 `pg_advisory_xact_lock(7319472051842)`，再读取/写菜单。
- delete 同样先取得 menu-tree advisory lock，最后调用继承式 `onevueMenuRepository.delete(existing)`，即物理删除路径。
- `R2dbcNewRbacResourceCatalogCommandRepository.lockRegistry()` 是 private，使用 `SELECT revision ... WHERE registry_key='GLOBAL' FOR UPDATE`。
- 现有资源目录的四个写方法分别锁 registry、变更目录、递增 revision、写 Outbox。逐个调用不满足单个菜单命令只递增一次 revision/只写一条 Outbox 的要求。
- 远程工作分支没有发现 `NewRbacNavigationCatalogCommandRepository` 或对应实现。

## 2. 写入协议

N2 应新增导航目录专用事务端口/Adapter，并让菜单 save、历史 BUTTON 挂载、update、逻辑 delete 在一个响应式事务内固定执行：

1. GLOBAL registry 行锁（SELECT FOR UPDATE）。
2. menu-tree advisory transaction lock。
3. 读取并验证菜单、资源、动作、绑定和 Grant 引用。
4. 原子写菜单及目录关联记录。
5. 本次业务命令只递增一次 registry revision。
6. 对应 revision 只写一条 RESOURCE_CATALOG Outbox。

触发器不能反向取得锁；需要 PostgreSQL 并发测试证明没有锁序反转/死锁。不能由 Controller 在旧服务提交后补调同步服务。

## 3. 本轮交付边界

- Backend 工作分支文档新增 A.29.4.9，版本 1.9.80。
- 远程回读用于确认文档，不代表 Java 编译或数据库测试。
- 未修改 Java/SQL/测试源码；未触发 CI；未创建 PR；未合并/部署。
- 锁顺序、事务回滚、并发测试均为 LOCAL_NOT_RUN / NOT_VERIFIED。
- PEP 与 Outbox Worker 继续关闭。

## 4. 后续实施

本地仓库环境恢复后，新增导航事务端口/Adapter，改造菜单写入口与逻辑删除，并增加真实 PostgreSQL 的锁竞争、revision/Outbox 原子性、失败回滚和外键行为测试。未经本地执行验收不得创建可合并 PR。
