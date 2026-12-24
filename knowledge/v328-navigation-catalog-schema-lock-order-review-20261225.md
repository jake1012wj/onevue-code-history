# OneVue V328 导航资源目录迁移与锁顺序复核（未实现）

- 日期：2026-12-25
- Backend 仓库：`jake1012wj/onevue-webflux`
- Backend 基线 main：`206ee09e2074959259cb019ae7029725b1639bee`
- 工作分支：`work/v328-navigation-ddl-contract-20261225`
- 分支提交：`2458448d166ed81af81f2f2f858110b81e955027`
- 修改文件：`apidoc/统一架构边界与标准验收流程.md`
- 文档版本：`1.9.78`
- 状态：`DESIGN_GATE_UPDATED_NOT_IMPLEMENTED`
- 本地验收：`LOCAL_NOT_RUN`
- GitHub Actions：未触发；未创建 PR；未合并；未部署。
- 安全状态：PEP OFF；Outbox Worker OFF。

## 1. 本轮交付

在 Backend 工作分支的唯一权威架构文档中新增 A.29.4.7，记录 V328 实施前必须遵守的数据库事实、菜单树校验和事务锁顺序要求。分支回读确认：
- 分支 HEAD：`2458448d166ed81af81f2f2f858110b81e955027`
- 文档 Blob：`4aacc08b96e4260706989acd1b611ed067c2fd3c`
- 文档版本：`1.9.78`
- A.29.4.7、锁顺序门槛、软删除恢复门槛和 `LOCAL_NOT_RUN` 状态均存在。
- main 仍为 `206ee09e2074959259cb019ae7029725b1639bee`，本轮未改动主线。

## 2. 已核实的数据库/代码事实

1. V1 baseline 的 `onevue_menu`：`id BIGINT` 主键；`parent_id BIGINT DEFAULT 0`；`type INTEGER NOT NULL`；`status INTEGER DEFAULT 1`；`is_deleted INTEGER DEFAULT 0`；`tenant_id BIGINT`；`scope_type VARCHAR(10) NOT NULL DEFAULT 'TENANT'`。没有 parent_id 自引用外键，也没有 type CHECK。
2. 菜单服务只接受 1=DIR、2=MENU、3=BUTTON；根节点 `parent_id=0)。普通父级只能是 DIR/MENU；BUTTON 必须直接挂 MENU、同 scope，且不能有子节点。GLOBAL 子节点不能挂 TENANT 父级；TENANT 子节点可挂 GLOBAL 或同租户 TENANT 父级。
3. `OnevueMenuRepository.acquireMenuTreeWriteLock()` 使用 `pg_advisory_xact_lock(7319472051842)`；当前菜单 save/delete 在读取和写入前先取得该锁。
4. V316 资源目录只允许 DATA/FUNCTION；导航资源应为 FUNCTION 且 `data_scope_required=FALSE`。资源/动作状态为 ACTIVE/DISABLED/RETIRED。
5. V313 Outbox 在 V316 已扩展 `RESOURCE_CATALOG`；同一 aggregate revision 唯一，payload 为 JSON object。

## 3. 发现的关键实施阻塞

- 现有菜单写路径先取得 menu-tree advisory lock。如果在菜单更新触发器中才取得 GLOBAL registry lock，顺序将与 A.29.2.1 要求的 registry-first 冲突。N2 必须先锁 GLOBAL registry，再锁 menu-tree advisory lock，之后才读取/修改菜单；不能在旧菜单写入之后异步补写新目录。
- V328 对软删除历史菜单的回填策略与后续恢复操作必须闭合：要么为全部历史节点（包括软删除）建立绑定并初始化为 DISABLED；要么只回填非删除节点，并保证恢复操作会原子创建绑定、资源和动作。不得恢复出无绑定菜单。
- 迁移必须对历史菜单全量预检，覆盖未知 type、缺失父级、父级类型错误、BUTTON 非 MENU 父级、BUTTON 子节点、scope 不一致、GLOBAL/TENANT 父子不兼容、父链循环及资源/动作身份冲突；异常必须抛错并回滚。

## 4. 未完成与下一步

本轮没有实现 V328 SQL、触发器、导航仓储或 PostgreSQL IT；没有运行任何 Java/Maven/PostgreSQL 命令。远程源码回读不是测试证据。下一切片应在可执行本地仓库环境中，先闭合软删除恢复语义与锁顺序，再实现 V328 migration 和真实 PostgreSQL 回滚/约束/Outbox exactly-once 测试。未达到本地验收前不得创建可合并 PR。
