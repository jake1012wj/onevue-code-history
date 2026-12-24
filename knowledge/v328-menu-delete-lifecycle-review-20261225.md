# OneVue V328 菜单删除生命周期与绑定外键兼容性复核

- 日期：2026-12-25
- Backend 仓库：`jake1012wj/onevue-webflux`
- Backend 工作分支：`work/v328-navigation-ddl-contract-20261225`
- Backend 本轮提交：`ae0d29a75724969a1e8dcca6a33396f962bd82ce`
- Backend 文档版本：`1.9.79`
- Backend 文档 Blob：`a3f8320f9c16b558d95faa865b20a1247c25cceb`
- 状态：`DESIGN_GATE_UPDATED_NOT_IMPLEMENTED`
- 本地验收：`LOCAL_NOT_RUN`
- GitHub Actions：未触发；未创建 PR；未合并；未部署。
- 安全状态：PEP OFF；Outbox Worker OFF。

## 1. 本轮复核的源码事实

1. `OnevueMenu` 继承 `TenantEntity`，自身有 `isDeleted` 字段；菜单查询 SQL 会过滤 `is_deleted=1`。
2. `OnevueMenuServiceImpl.delete` 先调用 `acquireMenuTreeWriteLock()`，检查子节点后调用 `onevueMenuRepository.delete(existing)`。
3. `OnevueMenuRepository` 直接继承 Spring Data `ReactiveCrudRepository<OnevueMenu, Long>`，没有在接口中声明软删除 UPDATE；`OnevueMenuService` 也没有 restore 方法。
4. 因此当前源码不能证明 delete 是逻辑删除，也不能证明有可用恢复入口。不能从实体字段或查询过滤推断恢复行为。
5. V328 计划的 `menu_id ... ON DELETE RESTRICT` 与当前继承式 Repository delete 路径存在直接兼容性风险：绑定存在时物理删除将受到外键约束，必须先统一菜单删除生命周期。

## 2. 已写入权威文档的实施门槛

新增 A.29.4.8，要求：
- V328 前先把菜单删除改成事务内逻辑删除，保留菜单行和绑定；导航资源/动作同步 DISABLED。
- 所有菜单目录写入先锁 GLOBAL registry，再锁 menu-tree advisory lock，之后才读取/修改菜单。
- 不将尚不存在的 restore API 当作现有能力。若产品需要恢复，新增显式恢复事务，验证父链/scope/type，只恢复非 RETIRED 资源/动作，并同步 revision/Outbox。
- 迁移只处理当前仍存在的菜单行；历史已物理删除数据不可凭空恢复。
- 增加 PostgreSQL 测试，验证逻辑删除、绑定保留、DISABLED 状态、单次 revision/Outbox、幂等/回滚，以及未来恢复分支。

## 3. 本轮交付与验收边界

- Backend 工作分支新增 A.29.4.8，文档版本 1.9.79。
- 远程源码和文档已读取/回写；这不是本地编译或测试。
- 未修改 Java 服务代码、V328 SQL、触发器或测试源码。
- 未运行 Maven、JUnit、PostgreSQL IT；所有实现与测试状态仍为 `LOCAL_NOT_RUN` / `NOT_VERIFIED`。
- 未创建 PR、未合并、未部署；PEP 与 Outbox Worker 保持关闭。

## 4. 下一步

在本地可执行仓库环境中，先实现并测试菜单逻辑删除与目录事务锁顺序，再实现 V328 migration/trigger/backfill；如需恢复功能，先增加明确的恢复契约和端到端 PostgreSQL 回归。未经本地真实验收，不得提交可合并 PR。
