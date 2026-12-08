# RBAC 菜单级数据权限与原子授权写入方案（Phase 0 评审稿）

## 1. 目标与边界

关联 Backend Issue：[#1464](https://github.com/jake1012wj/onevue-webflux/issues/1464)

本方案把菜单、按钮、菜单级数据策略和角色授权状态放入同一资源树读取；授权保存使用一个 revisioned PUT，在一个 R2DBC 事务中完成全量预校验和原子替换。

本文件是核心授权链路的设计评审稿，不是已批准的生产数据迁移，也不代表已经修改 Security、TenantContext、RBAC evaluator 或业务查询执行端。

## 2. 当前真实模型（已核实源码与迁移）

| 当前模型 | 实际职责 | 不应误认为 |
|---|---|---|
| `onevue_menu` | 菜单目录；type=3 节点承载按钮权限码；parent_id 形成父子关系 | 菜单级数据策略存储 |
| `onevue_permission` | 权限码目录；保留历史/兼容权限 | 菜单树本身 |
| `onevue_role_menu` | 角色菜单授权关系 | 按钮权限完整授权状态 |
| `onevue_role_permission` | 角色权限码授权关系 | 菜单数据策略 |
| `onevue_role.data_scope` | 角色级范围 ALL/DEPT/COMPANY/SELF/CUSTOM | 菜单级策略 |
| `onevue_role.biz_scope` | 角色级公司范围字符串 | 菜单级策略 |
| `onevue_role.field_permissions` | 角色级字段白名单字符串 | 菜单字段资源注册表 |
| `onevue_role_dept` | 角色自定义机构集合，含 tenant_id | 用户级范围 |
| `onevue_user_data_scope`（V50） | 用户级 OFFICE/COMPANY/USER/ROLE 范围 | 角色菜单级策略 |
| `onevue_data_policy`（V54） | 租户级无归属数据可见 DENY/ADMIN/TENANT | 菜单数据范围 |
| V51/V53/V54 SQL 函数与归属字段 | 文件、消息、CMS 等领域的部分真实行级过滤 | 通用菜单可见性控制 |

历史迁移 V1-V54 视为不可改写的已发布迁移；后续变更只能追加迁移。

## 3. 当前授权写入风险（已定位，尚未修改）

源码 `RoleServiceImpl` 的现有行为：

1. `assignMenus`：从请求 menuIds 中筛选可见菜单，之后删除旧关系并插入筛选结果；非法或跨租户 ID 会被静默丢弃。
2. `assignPermissions`：筛选当前可见权限码，再删除旧关系并插入筛选结果；未知/不可见权限码被静默丢弃。
3. `assignDataDepts`：过滤空值、去重、限量并筛除不属于当前租户的机构编码，再删除旧关系并写入筛选结果。

这些实现可能造成“请求看似成功但部分授权未保存”。修复属于核心 RBAC 写路径，必须先评审完整方案并增加回归矩阵；不能只把过滤改成抛异常而不同时解决事务、并发和兼容问题。

## 4. 推荐资源目录结构

资源目录以现有菜单表为基础适配，不复制一份菜单/按钮主数据：

- `DIR`：现有目录节点；
- `MENU`：现有菜单节点；
- `BUTTON`：现有 type=3 子节点，权限码从菜单节点读取，并与 onevue_permission / onevue_role_permission 双向校验；
- `DATA_SCOPE`：由服务端策略注册表根据 MENU 的业务资源类型动态生成的子节点，不允许前端自行定义策略；
- `FIELD_POLICY`：由服务端字段资源注册表提供的可选字段权限定义。

每个节点提供稳定 `resourceKey`、`resourceType`、`parentResourceKey`、`revision` 和服务端可编辑能力。建议菜单键采用不可变主键派生值（例如 `menu:<id>`），不能使用可修改的菜单名称、路由文本或权限码作为唯一身份。

管理端全量目录与角色已选授权快照必须明确区分：
- 不带 roleId：返回目录定义、策略 schema、当前目录 revision；
- 带 roleId：在同一次读取中返回该角色的 menu/button/data/office/field grants 和 role revision；
- 当前用户有效权限：独立快照，只供导航/按钮显隐使用，不代替管理员目录。

## 5. 新增数据模型提案（待评审）

### 5.1 菜单允许使用哪些数据策略

建议追加表 `onevue_menu_data_policy_schema`：

- `id`：主键；
- `tenant_id`：租户范围；平台 GLOBAL 菜单需明确平台级记录所有权，不能用 NULL 与租户记录混淆；
- `menu_id`：真实菜单主键；
- `policy_id`：服务端注册策略 ID；
- `schema_version`：策略参数 schema 版本；
- `status`、`create_time`、`update_time`；
- 唯一约束：作用域 + menu_id + policy_id；
- 索引：tenant_id + menu_id。

此表只声明“这个菜单允许配置哪些服务端策略”，不保存任意 SQL/表达式。

### 5.2 角色在菜单上的数据策略配置

建议追加表 `onevue_role_menu_data_policy`：

- `id`；
- `tenant_id`；
- `role_id`；
- `menu_id`；
- `policy_id`；
- `schema_version`；
- `parameters_json`：通过服务端 JSON Schema 校验的参数；
- `revision`；
- `create_time`、`update_time`；
- 唯一约束：tenant_id + role_id + menu_id + policy_id；
- 外键/复合约束或写入前强校验，确保 role、menu、策略 schema 同属允许作用域。

如果一个菜单只允许一种有效数据策略，可将唯一键收敛为 tenant_id + role_id + menu_id；最终基数必须由业务确认，不能在迁移时假设。

### 5.3 revision 与审计

- 为角色授权聚合建立单调递增 revision（优先评估在 onevue_role 上新增 authorization_revision；若角色通用 revision 会引入不相关冲突，再独立建立授权版本表）。
- 每次聚合写入要求客户端提交 expectedRevision。
- 通过带 revision 条件的 UPDATE 原子占有版本；影响行数为 0 时返回明确 409 / REVISION_CONFLICT。
- 增加授权审计记录：tenant、role、actor、旧/新 revision、变更摘要、请求关联 ID、时间；敏感策略参数按审计规范脱敏或摘要化。
- 如需异步发布授权变更事件，使用同事务 Outbox，避免数据库提交后事件丢失。

## 6. 服务端策略注册表

策略定义由后端代码注册，至少包含：

- `policyId`、`schemaVersion`、支持的 resourceType；
- 参数 JSON Schema / 必填字段 / 枚举范围 / 最大长度；
- 参数规范化与语义校验器；
- 领域查询执行器标识；
- 是否允许 GLOBAL 菜单、是否允许特定角色范围；
- 向后兼容与废弃版本规则。

禁止接受客户端提交的 SQL、表名、列名、JPQL、SpEL、任意脚本或自由表达式。前端只能选择注册策略并提交 schema 参数。

字段资源注册表同样由服务端维护，字段 key 必须是业务稳定标识；不能让前端传数据库列名直接拼接查询。

## 7. 单次 GET / 单次 PUT 契约

### GET 管理目录

`GET /system/authorization/resource-tree`

返回目录节点、按钮节点、策略 schema、字段资源 schema 和目录 revision。此接口不返回某个角色的已选授权状态。

### GET 角色授权快照

`GET /system/authorization/roles/{roleId}/resource-tree`

一次返回：
- role 基础信息与 authorization revision；
- 菜单勾选；
- 按钮权限码勾选；
- 角色机构集合；
- 角色菜单数据策略配置；
- 角色字段权限配置；
- 兼容孤儿权限与迁移状态。

不得继续并行请求菜单、权限码、数据范围、机构四类授权接口拼装页面状态。

### PUT 角色授权聚合

`PUT /system/authorization/roles/{roleId}/resource-tree`

请求至少包含：
- `expectedRevision`；
- `menuIds`；
- `permissionCodes`；
- `officeCodes`；
- `dataPolicies[]`（menuId/resourceKey、policyId、schemaVersion、parameters）；
- 新字段资源模型经批准后的 `fieldGrants[]`。

响应返回新 revision 和规范化后的资源授权摘要。请求不允许客户端指定 tenantId、actorId 或 SQL 片段；租户和操作者从可信上下文取得。

## 8. 全量校验与原子写入顺序

1. 从可信 TenantContext / SecurityContext 取得 tenant、actor、平台管理员状态；不信任请求体中的租户字段。
2. 校验 role 存在、可管理、scopeType、保护角色和租户归属。
3. 校验 expectedRevision，预留并发版本。
4. 校验请求集合非 null 项、唯一性、长度上限和资源数量上限；重复或非法输入明确拒绝，不静默丢弃。
5. 一次性查询所有 menuIds，确认每个都属于当前可见 GLOBAL/TENANT 范围；返回缺失 ID 清单但不泄露其他租户资源信息。
6. 校验 permissionCodes 全部存在且在当前租户可用；按钮节点 permission 必须与目录映射一致；未映射历史权限按显式兼容规则处理。
7. 校验 officeCodes 全部属于当前 tenant。
8. 校验每个 data policy 的 menu、schema、resourceType、policyId、schemaVersion 和 parameters。
9. 以上全部通过后，使用一个 `TransactionalOperator` 在同一 R2DBC 事务中替换 role_menu、role_permission、role_dept、role_menu_data_policy 及批准的字段授权。
10. 写审计/Outbox，递增 revision，事务提交；任一步失败全部回滚。

事务约定：响应式 R2DBC 写路径使用同一事务上下文，不在事务中切换阻断式线程或丢失 Reactor Context；禁止对单条写操作分别提交后再拼成“聚合成功”。

## 9. 迁移与兼容

- 旧 `onevue_role.data_scope/biz_scope/field_permissions`、`onevue_role_dept` 和现有权限关系先保留。
- 不将角色级 ALL/DEPT/COMPANY/SELF/CUSTOM 自动复制到每个菜单：旧字段没有 menu_id，无法推断目标业务资源。旧值继续按原角色级兼容路径生效，并在响应标注 `scopeLevel=ROLE_LEGACY`。
- V50 用户级范围、V54 租户无归属策略保持独立，不迁移为菜单授权。
- 新菜单策略仅对显式配置的菜单/领域执行器生效；未配置时按旧策略兼容，不得默认放宽数据访问。
- 迁移先双读对账，再灰度新写入；设置可回滚窗口。只有所有消费者迁移、历史数据审计和回滚窗口关闭后，才讨论删除旧字段/接口。

## 10. 核心变更影响面与回归矩阵

| 层 | 必测 |
|---|---|
| RoleService | 合法集合、未知 ID、跨租户 ID、重复项、空集合语义、角色保护范围 |
| Transaction | 第 N 项写入故障后全部回滚；revision 不增加；审计不出现成功记录 |
| Concurrency | 两个相同 revision 并发，仅一个成功，另一个 409 |
| Tenant | TENANT 角色/菜单/机构跨租户拒绝；GLOBAL 仅平台主体可修改 |
| Permission | type=3 按钮与 permission code 映射一致；孤儿权限显式兼容 |
| Data policy | 每个注册策略参数 schema 校验；缺省、过期版本、非法字段、任意 SQL 注入输入拒绝 |
| Domain query | 文件、消息、CMS 及后续业务模块用真实 PostgreSQL 数据验证行级范围 |
| Compatibility | 旧菜单、旧授权 API、旧角色范围字段、缓存刷新与旧客户端响应 |
| HTTP | 401/403/404/409/422 的稳定语义与权限矩阵 |
| Admin E2E | 菜单管理首次加载一个 GET；角色授权一次 GET + 一次 PUT；无额外权限/范围请求 |

不重复执行与本次变更无关的登录公共 E2E；但本方案若改变 Security 或 TenantContext，必须提交完整核心影响方案并重新评估相关回归。

## 11. 分阶段实施与审批门槛

- A：完成目录只读 API 和契约测试（当前 PR #1476 是部分基础，不代表完整 Phase A）。
- B：评审并批准本文件的数据模型、GLOBAL/TENANT 资源归属、策略基数和 revision 方案。
- C：先修复现有三个授权写入路径的静默过滤与原子性，单独 PR 和测试。
- D：追加迁移与服务端策略注册表；旧字段继续兼容。
- E：实现聚合角色 GET/PUT 和 WebTestClient/PostgreSQL 测试。
- F：Admin 页面单次 GET/PUT 切换和 Playwright 网络断言。
- G：按领域接入真实数据范围执行器，逐模块验收。
- H：双读一致、审计和回滚窗口结束后再评估旧模型清理。

**本设计尚未获核心变更批准。未经评审，不新增迁移、不改变生产授权写入、不修改登录/Session/TenantContext/RBAC evaluator。**

## 12. 本次核对的源码基线

Backend main 在本次核对时的分支基线：`4a8d804acd70f8c7654de7958e60b6f71a0729be`。

关键文件：
- `OnevueRole.java`
- `OnevueMenu.java`
- `OnevuePermission.java`
- `RoleRepositoty.java`
- `RoleService.java`
- `RoleServiceImpl.java`
- `OnevueMenuRepository.java`
- `RoleMenuSnapshot.java`
- `AdminController.java`
- `V2__field_permissions_and_password_policy.sql`
- `V50__user_data_scope.sql`
- `V51__domain_data_ownership.sql`
- `V53__ownerless_data_visibility.sql`
- `V54__data_policy.sql`

核对结论是代码静态读取，不是数据库现场迁移检查或运行时 PostgreSQL 验收。


## 13. 实现前补充核对：现有事务基础设施与兼容行为

继续读取 main 的实际服务与配置后，补充确认：

- `R2dbcMultiDataSourceConfig` 已提供 `ReactiveTransactionManager` Bean，类型为 `R2dbcTransactionManager`，使用 `routingConnectionFactory`。因此可优先评估在响应式服务写方法上使用 Spring 响应式 `@Transactional`，而不是额外创建第二套事务管理器。
- `RoleServiceImpl` 当前没有事务边界；三个替换方法都先执行 DELETE，再通过 `concatMap` 逐条 INSERT。若中途失败，现有代码没有显式保证回滚。
- `assignPermissions` 存在必须保留的历史兼容：角色首次获得 `ai:studio:workflow:write` 时，会自动补齐当前可见的 `ai:studio:workflow:template:*` 权限；后续编辑保持手工选择。原子化改造必须在“先完整校验”后仍保留这一首次分配规则。
- `assignDataDepts` 当前会 trim、去重、最多 500 条；改造时应明确保留 500 条上限，但重复值与空白值的语义需在 API 兼容评审中明确，不能无声地改变现有客户端行为。
- `assignUsers` 也存在未知用户静默过滤，但本阶段范围限定为菜单、权限码和机构授权三条路径；不要顺带修改用户分配，避免扩大核心变更范围。
- `RoleServiceImplTest` 当前直接实例化服务并使用 Mockito 验证仓储调用；它无法验证 Spring 事务代理或真实数据库回滚。必须另加真实 PostgreSQL 集成测试，不能仅依赖现有单元测试宣称事务原子性。

### 核心实施验收新增项

1. 响应式 `@Transactional` 代理确实覆盖返回的 Publisher 生命周期。
2. 在第 N 个 insert 人为触发唯一键/数据库异常后，验证此前 DELETE 和前 N-1 个 INSERT 全部回滚。
3. `assignPermissions` 首次 workflow editor 自动补齐模板的历史行为保持不变；已有权限角色再次编辑不自动补齐。
4. 输入超过 500 个机构编码整体拒绝；空值/重复值按经批准的明确兼容规则处理。
5. 未知或跨租户 menuId / permissionCode / officeCode 必须在 DELETE 前被发现并整体拒绝，旧授权保持原样。


## 14. Phase C 首批实现进展（Backend Draft PR #1479）

- PR：https://github.com/jake1012wj/onevue-webflux/pull/1479
- 基线 main：`ea784c022e64fd4d833a9aa78fedec8637ee7def`
- 分支：`fix/rbac-atomic-role-grants-20261207-v2`
- 最新 HEAD：`1842d00b0e7d73bfcb4bb37dd3792ce341e281f8`
- 7 commits ahead / 0 behind；4 个文件。

已实现：
- 新增 `RoleRepositoty.findByIdForUpdate`，通过 `SELECT ... FOR UPDATE` 锁定角色行。
- `assignMenus`、`assignPermissions`、`assignDataDepts` 增加响应式 `@Transactional`。
- 三条写路径在 DELETE 前完整校验请求；未知/越租户资源整体拒绝。
- 每条授权 INSERT 必须影响恰好一行。
- 保留 AI Studio 首次 workflow editor 自动补齐模板权限的既有行为。
- 机构授权保留 trim、去重和忽略空白项兼容；超过 500 个不同值整体拒绝。
- 增加单元测试与 `RoleServiceImplTransactionalProxyTest`，验证 Spring 响应式事务代理与 Publisher 失败时 rollback 调用。
- 修改范围没有包含登录、Session、TenantContext、RBAC evaluator、历史迁移和用户角色分配。

验收：
- 源码静态复核已执行。
- 最新 HEAD 暂无 Hosted workflow run。
- 前一 SHA `b95afe6846e2da8897fd68a17b7a878731c1e7e3` 的 Run #9074 / ID `47807962134` 为 pending，Jobs API 0 个，不能作为最新 HEAD 证据。
- 本地 Maven/JUnit、真实 PostgreSQL 中途 INSERT 故障回滚、并发角色锁、Local Runner 均 `NOT_RUN`。
- 事务代理测试仅证明拦截器调用 rollback，不等于真实 PostgreSQL 数据回滚已验收。
- PR #1479 保持 Draft，不自动合并。


## 15. 最新主线基线同步（2026-12-07）

Backend main 在本轮继续推进到 `dc26127f8aa26f6768efc09b536906c9bf731bb0`，合并了菜单节点测试。为遵守“分支必须基于最新 main、验收证据必须精确绑定 SHA”的规则，原 Phase C 分支 PR #1479 已关闭（旧基线 `ea784c022e64fd4d833a9aa78fedec8637ee7def)，落后 3 commits），同一组四文件改动重新落到最新基线：

- 新 PR：https://github.com/jake1012wj/onevue-webflux/pull/1480
- 分支：`fix/rbac-atomic-role-grants-20261207-v3`
- 基线 main：`dc26127f8aa26f6768efc09b536906c9bf731bb0`
- HEAD：`09c9f158e688ecc613c2bd15f902a29308128afe`
- 4 commits ahead / 0 behind；4 个文件。
- 最新 SHA 尚未检索到 Hosted workflow run。
- 本地 Maven/JUnit/真实 PostgreSQL 中途失败回滚/并发锁/Local Runner 仍 `NOT_RUN`。
- PR #1480 保持 Draft，不自动合并。


## 16. Phase C 批量机构校验优化（Backend PR #1480 最新增量）

在 PR #1480 的机构授权全量校验实现中，继续发现原始实现最多会针对 500 个机构编码逐条执行 `countOfficeInTenant`，产生最多 500 次数据库往返。已进一步优化：

- 新增 `RoleRepositoty.findExistingOfficeCodesInTenant(tenantId, officeCodes)`，用一个租户限定的 `IN (:officeCodes)` 查询返回实际存在的编码。
- 服务层先规范化并限制数量，再一次性批量读取；将查询结果与请求集合比对，任意缺失/越租户编码整体拒绝。
- 只有集合完整通过后才执行 DELETE 和 INSERT；空集合仍表示清空授权，但跳过空 IN 查询。
- 测试补充批量查询只调用一次、未知项拒绝、空集合清空且不执行查询。

最新 Backend PR #1480：
- HEAD：`e0c1810737ecafa3f876f81e83f11febc85f8702`
- 基线：`dc26127f8aa26f6768efc09b536906c9bf731bb0`
- 9 commits ahead / 0 behind；4 个文件。
- Run #9083 / ID `47809705680`：pending；Jobs API 暂无 Job 明细。
- 新增测试尚未执行；本地 Maven/JUnit/PostgreSQL/Local Runner 均 `NOT_RUN`。
- 真实 PostgreSQL 必须验证 R2DBC 对 `IN (:officeCodes)` 集合参数的展开行为，以及跨租户编码不会被命中。
- PR #1480 保持 OPEN / Draft，不自动合并。


## 17. 批量机构校验移植到最新主线（Backend PR #1481）

原 PR #1480 的四文件授权事务改造已由主线提交 `ab1c979ca875ab8848eebc5d0fdc4cb4c99d707b`（提交信息 `feat(rbac): atomic role menu/permission/office replacement (#1479)`）覆盖。旧 PR #1480 因分支落后并包含重复实现而关闭；其关闭不影响 main 已有代码。

只将尚未进入 main 的批量机构查询优化从最新 main 独立移植为：

- PR：https://github.com/jake1012wj/onevue-webflux/pull/1481
- 基线 main：`ab1c979ca875ab8848eebc5d0fdc4cb4c99d707b`
- 分支：`perf/rbac-batch-office-grants-20261207`
- HEAD：`0a824bc4e197fc9091b3071f0147a1f031ad0c5f`
- 3 commits ahead / 0 behind；3 个文件。
- 只包含 RoleRepositoty 批量 IN 查询、RoleServiceImpl 批量完整集合校验和 RoleServiceImplTest 对应覆盖。
- Run #9085 / ID `47810610674`：queued；Unit tests（Job `146599731694`）、Alert adapter security smoke（Job `146599732176`）、PostgreSQL integration tests（Job `146599732319`）均 queued。
- 测试代码已编写，尚未执行；本地 Maven/JUnit/PostgreSQL/Local Runner 仍 `NOT_RUN`。
- PR #1481 OPEN / Draft，mergeable=true（CI 未完成）；不自动合并。


### PR #1481 新增真实 PostgreSQL 参数展开测试

最新增量：
- HEAD：`5dea74b0bd4d105b1cc4ac65a4767bb28ed89143`
- 4 commits ahead / 0 behind；4 个文件。
- 新增 `RoleRepositoryOfficeScopePostgresIT`：使用隔离 PostgreSQL 临时表，在单一事务内执行 `IN (:officeCodes)` 集合参数查询，验证 tenant_id=7 只能返回本租户的 A/C，不会混入 tenant_id=8 的 B。
- Run #9086 / ID `47811082234`：pending，Jobs API 暂无明细。
- 单元与 PostgreSQL 集成测试已编写但尚未执行；本地 Maven/JUnit/PG/Local Runner 仍 `NOT_RUN`。
- PR #1481 仍 OPEN / Draft，当前 GitHub 元数据 mergeable=true；等待验收结果。



## 18. Backend 最新主线资源树源码复核（2026-12-07 13:23 UTC）

本节基于本轮直接读取的 Backend `main` 源文件追加；属于静态源码核对，不代表构建、数据库迁移或运行时验收。相关文件 Blob SHA：

- `AuthorizationResourceTree.java`：`3505803b3a69940aec3b0a6688200d47ec9f07ac`
- `AuthorizationResourceTreeService.java`：`608042134d239518a294c9cf696d11d8f2467f93`
- `AuthorizationMenuResource.java`：`acb282710c0ff59f96e1a156e511c0c2bc94a5f6`
- `AuthorizationRoleResource.java`：`b37705d2a1caceb409a90b20de44328d590dc4ed`
- `AuthorizationOfficeResource.java`：`b53528e502d9a49933448ec927abffbedafe663b`
- `AuthorizationResourceCatalogController.java`：`02a1a539ca44fd2bd9b60379c6132ec6d568d754`

### 18.1 已确认进入主线的能力

1. `AuthorizationResourceTree` 使用专用白名单 DTO，不再直接将 OnevueRole、OnevueMenu、OnevuePermission、OnevueOffice 实体作为整棵资源树响应字段。
2. 角色 DTO 明确返回角色基础字段及 `dataScope`、`bizScope`、`fieldPermissions`；机构 DTO 仅返回机构白名单字段和 selected 状态。
3. 菜单 DTO 通过 `parentId` 建立目录/菜单/按钮嵌套关系，返回 menuSelected 与 permissionSelected；按钮关系不再依赖权限码字符串猜测父级。
4. 菜单树构建检查空节点、重复 ID 和父级循环，避免重复节点与循环引用进入递归响应。
5. 角色快照先调用 `adminService.getRoleMenuSnapshot(roleId)`，再聚合当前租户菜单目录、权限目录、角色权限码、角色机构范围和机构目录；没有回退到全量角色目录后再按 ID 过滤的实现。
6. 角色资源树 GET 路由为 `GET /system/authorization/resource-tree/{roleId}`，控制器要求角色、菜单、权限、机构四类 list authority。
7. 同时存在不带角色 ID 的目录读取 `GET /system/authorization/resource-tree`，用于一次读取菜单、按钮权限目录及机构目录。

### 18.2 当前作用域仍然严格分层

当前服务端 `SCOPE_LEVELS` 明确：

- 菜单目录：`RESOURCE`
- 菜单下按钮权限：`MENU_CHILD_WITH_ROLE_PERMISSION`
- `dataScope`、`bizScope`、`fieldPermissions`、`officeCodes`：`ROLE`
- `ownerlessVisibility`：`TENANT_POLICY_NOT_INCLUDED`
- `userDataScope`：`USER_POLICY_NOT_INCLUDED`

这意味着当前 GET 聚合了多类现有授权信息，但**没有建立 menuId 到数据策略配置的持久化关系**。不得把菜单 `scopeType`、角色 `dataScope` 或租户 `onevue_data_policy` 解释成菜单级数据策略。菜单级策略注册表、菜单绑定、角色菜单策略配置、策略 schema/revision 均未由本次源码核对证实为已实现。

### 18.3 仍需验证的菜单树边界

`AuthorizationMenuResource.buildTree` 对 parentId 查找不到当前节点集合中父节点的情况，会将该节点作为根节点返回；当前静态代码没有在此处区分“允许的全局/租户目录边界”与“真实孤儿菜单”。

后续应结合 `findAllForTenant` 的实际查询语义和 GLOBAL/TENANT 菜单归属约束，明确并测试：
- 租户菜单是否允许挂载到 GLOBAL 父菜单；
- 父节点因租户过滤而不在结果集时是否应保留为根；
- 同租户真实孤儿节点是否必须拒绝；
- 子节点跨租户引用父节点时必须拒绝且不能泄露其他租户数据。

在确认查询语义之前，不直接把“缺失父节点提升为根”改成异常，以免破坏合法 GLOBAL/TENANT 继承关系。

### 18.4 后续实现边界与验收门槛

- 先完成菜单 GLOBAL/TENANT 继承与孤儿关系契约，再确定 schema 的复合唯一键、外键/应用层校验和索引。
- 菜单策略 schema 与角色菜单策略绑定必须分开建模：前者定义菜单可用哪些服务端策略，后者保存某角色在该菜单上的配置；不能混为一张含糊的策略表。
- revision 必须明确覆盖范围：目录 schema revision 与角色授权 revision 分离，避免策略定义变更和角色授权修改互相造成无关冲突。
- 聚合 GET 应返回明确策略层级和配置版本；当前 GET 的 scopeLevels 仅是层级说明，不是策略配置。
- 在数据库 migration、实体、Repository、服务、Controller、DTO 和 Admin UI 切换之前，先完成核心方案评审；不得仅新增表后宣称数据权限生效。
- 真实 PostgreSQL 验收覆盖跨租户、GLOBAL/TENANT 继承、非法策略配置、revision 冲突、事务中途失败回滚、并发写入和旧角色兼容。

本节未修改 Backend 生产代码、数据库迁移、登录、Session、TenantContext 或通用 RBAC evaluator。



## 19. 菜单资源树缺失父级引用 fail-closed 修复（Backend PR #1492，2026-12-07）

发现并修复资源树结构完整性问题，独立 Draft PR：
https://github.com/jake1012wj/onevue-webflux/pull/1492

分支：`fix/rbac-menu-tree-orphan-parent-guard-20261207`
最新 HEAD：`8fdb3acef79e95f166f47ffd48ada70935f4b514`
基线：Backend main `69b8e1c639a4d4a64f4b6eb99438cf8227d1336c`
差异：2 commits ahead / 0 behind，2 files，56 additions / 4 deletions。

### 19.1 查询契约已核对

`OnevueMenuRepository.findAllForTenant(tenantId)` 的 SQL：
- 读取 `scope_type = 'GLOBAL'` 或 `tenant_id = :tenantId`；
- 过滤 `is_deleted IS NULL OR is_deleted = 0`；
- 因此合法 GLOBAL 父节点与当前租户子节点会一起进入 DTO 的菜单输入集合。

### 19.2 修改行为

原逻辑把所有“非根 parentId 在当前节点 Map 中找不到”的节点提升为根节点，掩盖真实孤儿、已删除父级以及跨租户父级引用。

现改为：
- 只有 `parentId == null` 或 `parentId == 0` 才能成为根节点；
- 其他父级必须存在于当前租户可见目录（包括 GLOBAL 节点），否则抛出 `MENU_TREE_PARENT_NOT_FOUND`；
- 原有 `MENU_TREE_PARENT_CYCLE` 检查保持不变。

测试覆盖：
- GLOBAL 父节点 + TENANT 子节点正常嵌套；
- 当前租户可见目录外的父级引用拒绝；
- 父级循环拒绝。

### 19.3 验收状态

- 静态源码核对：已执行，确认查询范围与 fail-closed 条件相符。
- PR #1492：OPEN / Draft / mergeable。
- 精确 HEAD Workflow Run #9123（ID `47831215979`）：当前 QUEUED；不能记为 PASS。
- Combined Status：当前无状态项。
- 本地 Maven/JUnit/PostgreSQL：NOT_RUN；当前会话没有本地仓库执行器。
- 后续必须读取 Run #9123 的 jobs、steps 和 logs；若 Hosted Runner 日志不可读，则记录 NOT_VERIFIED，并安排精确 SHA Local Runner 验收。

### 19.4 核心边界

本次只修改菜单树 DTO 构建和现有 Controller 测试类中的菜单树单元用例；不修改菜单 SQL、写入 API、登录、Session、TenantContext、角色可管理性校验或通用 RBAC evaluator；没有数据库迁移。



## 20. Admin 主线合并后持续验收复核（2026-12-07 13:31 UTC）

Admin PR #389 已合并，合并 SHA `8f95f19a9e1d9cd66e72066ec5e20f06ed8cc9aa`。Admin main 当前角色页面源码 Blob SHA `fcee304619c00cbbcf96dc40bf5d302ba1fa1c6f`，确认授权编辑弹窗互斥修复仍在主线。

主线后续提交 `db6d154c5ef195fc93dd1f718c7d63f7eebb1a14` 对应 Run #2785（ID `47829722530`）：
- Typecheck and build：FAILURE，Job ID `146665134635`。
- 两个认证 E2E：SKIPPED，Job IDs `146665160581`、`146665161938`。
- Jobs API 返回的 steps 为 null。
- Build 日志下载返回 BlobNotFound 404。
- 本轮未取得可读构建错误、失败测试或本地精确 SHA 验收结果。

结论：Admin 主线代码已包含修复，但 Run #2785 为 FAILURE / NOT_VERIFIED，认证 E2E SKIPPED；不能宣称主线构建通过，亦不能推断失败由 RolePage 修改造成。后续应修复 artifact/log retention 与 job-step 可观测性，或对精确 SHA 执行 Local Runner build、lint 和目标测试。



## 21. PR #1492 验收前冲突测试清理（2026-12-07）

在检查 Backend main 现有测试后，发现两处旧用例仍把“缺失父级提升为根节点”当作兼容行为：
- `AuthorizationMenuResourceTest.keepsNodeWithMissingParentVisibleAsRoot`
- `AuthorizationResourceTreeServiceTest.keepsMenuWithMissingParentForTreeCompatibility`

若只修改 DTO 实现而不更新这两处旧断言，CI 会因预期行为冲突而失败。因此在 PR #1492 中继续完成：
1. 将 DTO 旧测试改为断言 `MENU_TREE_PARENT_NOT_FOUND`。
2. 在 DTO 测试中增加 GLOBAL 父节点 + TENANT 子节点正常嵌套用例。
3. 增加显式 `parentId == null` 根节点用例，确保根节点契约没有被误伤。
4. 将服务层旧兼容用例改为断言目录 GET 对孤儿父级失败。
5. 增加角色授权快照 GET 对同一异常失败的服务层测试。
6. 移除先前临时加在 Controller 测试类中的重复 DTO 逻辑用例，将结构测试集中在 DTO 测试类。

最新提交：`c362ea516a2e3f1684cf9d19fb3fd3cdad9bdc14`
相对 main：5 commits ahead / 0 behind，3 files。
精确 SHA Workflow Run #9125（ID `47832095823`）：当前 pending，Jobs API 尚无明细；不能宣称通过。
本地 Maven/JUnit/PostgreSQL：NOT_RUN。

该补充避免了测试预期仍保留旧行为而与 fail-closed 实现相互矛盾。

## 22. 孤儿菜单父级错误统一业务异常（Backend PR #1492，2026-12-07）

在进一步检查 API 异常边界后，发现仅抛出 `IllegalArgumentException` 虽可在 DTO/服务层拒绝错误目录，但不符合项目统一业务错误码契约。已核对 `BizException` 定义：继承 `RuntimeException`，携带 `bizCode`，由全局异常处理器转换为统一响应。

因此将缺失父级错误改为 `new BizException("MENU_TREE_PARENT_NOT_FOUND")`，并同步更新 DTO 与服务层测试，断言异常类型和稳定业务码。

最新 Backend HEAD：`ecf83d62c6826d9ac59742af4e0ee155a3555150`；相对 main：8 commits ahead / 0 behind，仍仅 3 个变更文件。精确 SHA Run #9126（ID `47832718238`）当前 pending，Jobs API 尚无明细。本地 Maven/JUnit/PostgreSQL：NOT_RUN。

### Runner 现状的证据边界

Backend workflow `.github/workflows/backend-ci.yml` 指定三个 Job 使用自托管标签 `[self-hosted, macOS, ARM64, onevue-mac]`。Run #9125 仍 pending 且 Jobs API 返回空数组。该证据表明任务尚未获得可见 Job 执行记录；但当前连接器不能读取仓库 Runner 在线/离线状态，不能断言是 Runner 离线、并发锁还是 GitHub 调度故障。需要仓库管理员在 Actions Runner 页面核对标签匹配的在线 Runner 与队列情况。

workflow 已有 `workflow_dispatch` 的 `expected_sha` 精确 SHA 校验入口；可由有权限的仓库管理员在对应分支对最新 SHA 启动手动验收。不可用不同 SHA 的结果代替本 PR HEAD 的验收。


## 23. 菜单孤儿父级业务异常增量独立提交（Backend PR #1493，2026-12-07）

重新检查最新 Backend main 后，发现主线已包含缺失父级 fail-closed 校验，但仍抛出 `IllegalArgumentException`。旧 PR #1492 分支相对最新 main 已落后 2 commits，且存在分叉，因此不继续在旧分支堆叠提交。

处理方式：
- 基于最新 main 创建新分支 `fix/rbac-menu-tree-business-error-20261207`。
- 将 `MENU_TREE_PARENT_NOT_FOUND` 统一改为 `BizException`，由全局业务异常处理器返回稳定业务错误。
- 同步 DTO、服务层、Controller 三处测试断言，均检查 BizException 类型和业务码。
- 新 PR #1493：`https://github.com/jake1012wj/onevue-webflux/pull/1493`，OPEN / Draft。
- HEAD：`fbb2e5659221ce5f3309a584439664c1ea4d4758`，4 commits ahead / 0 behind，4 files。
- 旧 PR #1492 已关闭（未合并），原因是其 fail-closed 结构实现已由主线后续提交覆盖；关闭不代表验收通过。

### 精确 SHA 验收

- Run #9129 / ID `47833457353`，精确匹配 PR #1493 HEAD。
- 当前状态：QUEUED；已可见三个 Job：Unit tests、Alert adapter security smoke、PostgreSQL integration tests，均 queued。
- 这与此前 Run #9125/#9126 pending 且 Jobs API 空数组不同；目前已经观察到 Job 实例，但尚未开始执行。
- 本地 Maven/JUnit/PostgreSQL：NOT_RUN。
- PR #1493 保持 Draft，不自动合并。后续读取三个 Job 的状态、步骤、日志和测试汇总，再更新验收结论。


## 24. 角色授权快照孤儿节点验证与控制器异常透传（Backend PR #1493，2026-12-07）

针对第 23 节的业务异常改造继续补强测试，最新 HEAD 为 `9dc869c02aa6fb00296d80ebd44358bc80286fed`，相对 main 8 commits ahead / 0 behind，仍为 4 个文件。

新增/调整：
- 服务层新增 `load(roleId)` 角色授权快照路径的孤儿菜单测试，验证角色快照、租户菜单目录聚合后仍以 `BizException("MENU_TREE_PARENT_NOT_FOUND")` 失败。
- 保留 `loadCatalog()` 普通目录读取的孤儿菜单测试，并将测试名改为明确的拒绝语义。
- DTO 测试明确覆盖可见 GLOBAL 父菜单承载 TENANT 子菜单的合法继承关系。
- Controller 测试验证服务层业务异常透传，并清理未使用的静态导入。
- 所有本次新增/修改的自然语言测试注释为中文。

验收状态：
- 精确最新 SHA `9dc869c02aa6fb00296d80ebd44358bc80286fed` 的 Workflow 查询未返回运行记录。
- 之前 Run #9129（ID `47833457353`）绑定的是旧 SHA `fbb2e5659221ce5f3309a584439664c1ea4d4758`，三个 Job 仍 QUEUED；不能代替最新 SHA 的验收。
- 最新 SHA 的 Maven/JUnit/PostgreSQL：NOT_RUN。
- PR #1493 继续保持 OPEN / Draft，不合并。

## 25. PR #1493 最新 HEAD 与精确 SHA 验收重新绑定（2026-12-07）

继续核对发现 PR #1493 在第 24 节记录后又产生提交，当前 HEAD 已更新为 `9dc869c02aa6fb00296d80ebd44358bc80286fed`，不能继续沿用旧 SHA 的验收结论。

当前事实：
- PR #1493：OPEN / Draft，未合并；分支 `fix/rbac-menu-tree-business-error-20261207`。
- 当前 HEAD：`9dc869c02aa6fb00296d80ebd44358bc80286fed`。
- 与当前 main 比较：8 commits ahead / 0 behind；4 个变更文件。
- 旧 Run #9129 / ID `47833457353` 绑定旧 SHA `fbb2e5659221ce5f3309a584439664c1ea4d4758`，三个 Job 仍 queued 且无执行步骤；不得作为当前 HEAD 的验收证据。
- 当前 HEAD 对应 Run #9131 / ID `47834005112`，状态 pending，Jobs API 返回空数组；当前没有可核实的测试执行结果。
- 本地 Maven/JUnit/PostgreSQL 与 Local Runner：NOT_RUN。
- 最新 Patch 静态复核：生产代码仅将孤儿菜单父级异常由 IllegalArgumentException 改为 BizException；其余变更为 DTO、Service、Controller 测试。未修改登录、Session、TenantContext、SQL、通用 RBAC evaluator。
- PR #1493 无未解决的 inline review thread；保持 Draft，不自动合并。

验收结论：最新 HEAD 的 CI 为 PENDING / 尚无 Job 明细，不是 PASS；本地测试 NOT_RUN。需继续观察 Run #9131 的 Jobs/Steps/Logs；若仍 pending，应由仓库管理员核对匹配标签的自托管 Runner，并使用 workflow_dispatch 的 expected_sha 对该精确 SHA 执行验收。不得重复触发或用旧 SHA 替代。

## 26. Backend CI 排队状态与精确 SHA 手动验收路径（2026-12-07）

再次核对 PR #1493 两条 workflow run：
- Run #9129 / ID `47833457353`：`queued`，head SHA 为旧提交 `fbb2e5659221ce5f3309a584439664c1ea4d4758`。
- Run #9131 / ID `47834005112`：`pending`，head SHA 为当前 PR HEAD `9dc869c02aa6fb00296d80ebd44358bc80286fed`。
- 两次运行均来自同一 PR 分支、同一 backend-ci workflow；当前 Jobs API 对 #9131 返回空数组，未取得 Job/Step/Log 执行证据。

读取 main 的 `.github/workflows/backend-ci.yml`（Blob `c0a679842adc312b61b9b1539d1a49addc827782`）确认：
- workflow concurrency group 为 `backend-ci-${{ github.ref }}`，`cancel-in-progress: false`；这是同一 ref 的排队控制，不足以单独证明当前卡住的具体根因。
- 三个 Job 均要求自托管标签 `[self-hosted, macOS, ARM64, onevue-mac]`。
- workflow_dispatch 要求 `expected_sha`，并在三个 Job 中分别执行 `git rev-parse HEAD` 精确比对；不匹配会以退出码 3 失败。
- 手动验收应在 GitHub Actions 页面选择 workflow `backend-ci`、选择 PR 分支 `fix/rbac-menu-tree-business-error-20261207`，输入 expected_sha=`9dc869c02aa6fb00296d80ebd44358bc80286fed`，并设置可追踪的 acceptance_batch。只有实际运行完成后，才可记录测试数、退出码、失败详情与日志路径。

当前连接器可读取运行、Job、Patch 与文件，但未发现可触发 workflow_dispatch 的可用 GitHub 操作；因此本轮没有重复触发运行。仓库管理员仍需检查匹配标签 Runner 在线状态及队列。不能把排队状态推断为源码失败或 Runner 离线。

验收结论不变：Run #9131 PENDING；本地 Maven/JUnit/PostgreSQL/Local Runner NOT_RUN；PR #1493 与 Code History PR #18 均保持 OPEN / Draft。

## 27. RBAC 统一资源树现状复核：接口聚合已存在，产品资源模型仍未统一（2026-12-07）

本轮重新读取 Backend main 与 Admin main，确认 Issue #1464 的目标尚未完成，不能因已有 `/system/authorization/resource-tree` 接口而判定完成。

### Admin main 的直接证据
- `src/pages/admin/MenuPage.tsx` 仍通过 Tabs 展示“菜单管理”和独立的 `PermissionPage`。
- `MenuManagement.loadMenus()` 仍以 `Promise.all` 并行请求 `fetchAllMenusPage(...)` 和 `fetchAllMenus()`，同一页面重复拉取菜单数据。
- 菜单管理页按钮新增操作仍以 `type=3` 写入菜单模型；按钮与菜单的结构暂由菜单 parentId 表达。
- `src/api/admin.ts` 的 `MenuItem` 只有单一 `permission` 字段与 `children`，没有显式资源类型联合或数据策略节点。
- 该页面代码仍导入并渲染独立 `PermissionPage`，故当前 UI 不是单次统一资源树交互。

### Backend main 的直接证据
- `AuthorizationResourceTreeService` 当前把 `dataScope`、`bizScope`、`fieldPermissions`、`officeCodes` 标记为 `ROLE` 作用域。
- `ownerlessVisibility` 与 `userDataScope` 明确标为 `TENANT_POLICY_NOT_INCLUDED` / `USER_POLICY_NOT_INCLUDED`。
- `AuthorizationMenuResource` 由 `OnevueMenu` 按 `parentId` 递归构建，菜单 DTO 仍只有一个 `permission` 字段及 `menuSelected/permissionSelected` 状态。
- `AuthorizationResourceCatalog` / `AuthorizationResourceTree` 仍把未关联菜单的权限放在独立 `unmappedPermissions` 列表。
- `AuthorizationResourceCatalogController` 已提供管理端目录与角色快照 GET；这是读取聚合基础，不等于按钮节点、菜单级数据策略节点及用户有效授权快照都已完成。

### 下一阶段的实施约束
1. 先完成 API 消费者盘点：MenuPage、PermissionPage、RolePage、用户导航与路由权限加载；对每个调用标明管理端目录、角色编辑快照或当前用户有效快照，不得混用。
2. 设计显式资源节点类型（目录、菜单、按钮、数据策略定义），按钮仍以真实父子关系挂在菜单下；旧菜单 type=3 和 permission code 通过兼容 Adapter 映射，不猜测父级。
3. 数据策略定义注册表与角色菜单策略绑定分开建模；定义 schema 不等于角色授权，不把角色级 dataScope 伪装成菜单级策略。
4. 管理端目录 GET、角色编辑快照 GET、当前用户有效授权快照职责分离；当前用户快照应聚合菜单可见性、按钮权限码、有效数据策略摘要及 revision，但不得以管理员目录代替用户权限。
5. 写入端在核心授权评审通过前保持现有路径；未来统一命令需具备租户/角色/资源归属校验、全量预校验、revision 乐观锁、单事务、失败回滚与审计。
6. Admin UI 改造后应以网络层测试证明首次加载只发一个资源树 GET；移除独立按钮权限 Tab 及菜单重复请求，角色授权页面不再额外拉取菜单、权限、机构三组数据。
7. 旧接口/权限码/菜单导航保持兼容，先双读比对再灰度；不删除历史表、不修改登录链路或通用 RBAC evaluator。

本节为源码复核与实施约束记录，不代表 Phase 1-4 已实现。相关 Issue：Backend #1464。

## 28. RolePage 授权快照调用链补充：读取已合并，编辑与写入仍分离（2026-12-07）

本轮继续追踪 Admin main 的 `RolePage.tsx` 与 `PermissionPage.tsx`，对第 27 节的结论作精确细化：

### 已经具备的能力（避免重复开发）
- `RolePage` 已调用 `fetchRoleAuthorizationTree(roleId)`，即使用 `GET /system/authorization/resource-tree/{roleId}` 读取菜单、按钮权限、未映射权限和机构目录。
- `RolePage` 有按 roleId 的快照缓存与进行中请求合并；菜单授权、按钮权限授权、机构授权三个弹窗复用同一份资源树快照，不应再重复造一个同用途 GET。
- `applyAuthorizationResourceTree` 从同一快照派生菜单勾选、权限码列表、未映射权限及机构选择。
- 因此“角色授权页分别拉取菜单、权限、机构三组目录”已不是当前准确描述；读取端已做聚合，当前主要差距是编辑交互与写入命令仍分离。

### 仍未完成的部分
- `RolePage` 仍保留菜单、权限、机构三个独立授权弹窗和三条写入 API：`assignRoleMenus`、`assignRolePermissions`、`assignRoleDepts`。
- 角色实体编辑仍直接配置 `dataScope`、`bizScope`、`fieldPermissions`；这些是 ROLE 级字段，不是菜单节点的数据策略绑定。
- `AuthorizationMenuResource` 目前是菜单节点带单一 permission 字段，BUTTON 仍以旧 `OnevueMenu.type=3` 表示，不是稳定的显式资源类型联合。
- `RolePage` 将菜单节点 permission 和 `unmappedPermissions` 合并成权限选择列表；未映射权限仍是兼容独立列表，不应在数据迁移前丢弃。
- `MenuPage` 的“菜单管理/按钮权限”仍是两个 Tabs；菜单管理仍同时调用分页菜单与全量菜单接口。这里属于资源管理 UI 的重复读取/分屏问题，与 RolePage 的角色授权快照读取是两个不同问题。
- `PermissionPage` 本身仍承担权限目录 CRUD，不能在没有把创建/编辑/删除/批量删除能力迁入统一树管理器之前直接删除。

### 调整后的实施优先级
1. 不重做 RolePage 已有的统一 GET、缓存、并发请求合并；先为其增加契约与网络请求回归测试。
2. 先把 MenuPage 的独立 PermissionPage Tab 迁移成统一资源树下的 BUTTON 节点管理视图，同时保留未映射权限的兼容管理入口，直到迁移完成。
3. 设计 DATA_SCOPE 资源定义与 MENU_RESOURCE_DATA_POLICY 角色绑定；明确其和 ROLE.dataScope/bizScope/fieldPermissions 的覆盖/收窄关系，禁止默认继承为扩大权限。
4. RolePage 改为一个资源树授权编辑器，单一状态管理菜单/按钮/数据策略；机构授权是否仍为独立维度，需基于真实授权语义决定，不能为了“一次请求”强行塞入菜单子树。
5. 三类写入是否合并成一个事务命令，需独立评审兼容 API、revision 边界、审计、冲突和失败回滚；不能仅因 UI 合并就直接合并数据库写入。
6. 当前用户有效授权快照仍是独立缺口，先盘点路由、按钮鉴权和数据访问消费方，再决定版本化 endpoint；不得静默改变旧菜单数组 API。

本节纠正了第 27 节中“角色授权页面可能重复分别读取”的过度概括：当前 RolePage 已有一次聚合读取，主要缺口是菜单管理 UI、数据策略节点模型、统一编辑状态/写入及当前用户有效快照。未修改生产代码。

## 29. Phase 0 API/DTO/权限边界盘点：统一目录接口已具备，消费者尚未迁移（2026-12-07）

本轮重新读取 Admin main 的 `MenuPage.tsx`、`RolePage.tsx`、`src/api/admin.ts`，以及 Backend main 的 `AuthorizationResourceTree`、`AuthorizationMenuResource`、`AuthorizationRoleResource`、`AuthorizationResourceTreeService`、`AuthorizationResourceCatalogController`。以下为当前源码事实，不是目标设计推断。

### Admin 管理端菜单目录消费者
- `MenuPage.tsx` 的 `MenuManagement.loadMenus()` 使用 `Promise.all([fetchAllMenusPage(...), fetchAllMenus()])`；前者用于当前页表格，后者用于父级选择器、排序快照和完整树。
- `MenuPage.tsx` 仍导入 `PermissionPage` 并通过 `Tabs` 渲染独立权限 CRUD 页面。
- `src/api/admin.ts` 还保留 `fetchPermissionsPage`、`fetchPermissions`、`savePermission`、`deletePermission`、`batchDeletePermissions`；这些是实际 CRUD 能力，不可在 Tab 移除时丢失。
- `src/api/admin.ts` 已定义 `fetchRoleAuthorizationTree(id)`，但本轮未确认 MenuPage 已消费管理目录 GET `/system/authorization/resource-tree`；需要把管理目录 GET 与角色快照 GET 分别接入，不可互相替代。
- `fetchUserMenus()` 仍请求 `GET /system/menu/findListByUserId`，返回类型为 `MenuItem[]`。它是当前用户导航读取接口，不是管理端全量资源目录。

### RolePage 角色授权消费者
- `fetchRoleAuthorizationTree(id)` 请求 `GET /system/authorization/resource-tree/{id}`。
- 当前读取聚合服务同时读取租户菜单、权限目录、角色权限码、角色机构编码和机构目录。
- RolePage 将响应派生为菜单勾选、按钮权限码、未映射权限和机构勾选；菜单/权限/机构仍有独立弹窗和三条旧写入 API。
- 旧写入路径仍为 `PUT /system/role/{id}/menus`、`PUT /system/role/{id}/permissions`、`PUT /system/role/{id}/depts`。聚合 GET 并不代表这些写入已成为原子命令。

### Backend 现有 DTO / 服务语义
- `AuthorizationResourceTree` 字段为 `role`、`menus`、`unmappedPermissions`、`offices`、`scopeLevels`。
- `AuthorizationMenuResource` 使用菜单实体的 `type`、`permission`、`parentId`、`children`；按钮是旧菜单 type=3 兼容表现，不是独立 BUTTON DTO。
- `AuthorizationRoleResource` 暴露 `dataScope`、`bizScope`、`fieldPermissions`，均直接从 `OnevueRole` 映射。
- `AuthorizationResourceTreeService.SCOPE_LEVELS` 明确把 menus 标为 RESOURCE，把 buttonPermissions 标为 MENU_CHILD_WITH_ROLE_PERMISSION，把 dataScope/bizScope/fieldPermissions/officeCodes 标为 ROLE；ownerlessVisibility 与 userDataScope 标为未包含。
- 管理目录 `GET /system/authorization/resource-tree` 和角色快照 `GET /system/authorization/resource-tree/{roleId}` 已有独立 Controller 方法。
- 两个 GET 的权限门槛不同：目录要求 `system:menu:list`、`system:permission:list`、`system:office:list`；角色快照另要求 `system:role:list`。这两个权限合同需保留并测试，不能因合并 UI 而降低。
- `loadCatalog()` 目前会把没有对应菜单 permission code 的权限返回为 `unmappedPermissions`；角色快照同样保留其授权状态。迁移时需显式决定 unmapped 权限的管理/转换/退役流程。

### 重要边界与实施拆分
1. Phase 1 的最小安全改动应先补管理目录 API 的 Admin 类型与 API 客户端、消费者契约测试；不触碰当前用户导航 API。
2. MenuPage 统一树应使用目录 GET 的一次响应作为菜单/按钮/兼容未映射权限的数据源；菜单分页搜索可由客户端对完整目录分页，或另行设计服务端分页视图，但不得再次请求全量菜单和权限列表拼装。
3. 在迁移 PermissionPage CRUD 前，先把权限新增/修改/删除/批量删除能力映射到 BUTTON 或 UNMAPPED_PERMISSION 资源操作，并保持服务端既有权限码校验。
4. RolePage 继续复用角色快照 GET；统一编辑器可先在前端整合三个旧写入操作的编排，但不能宣称具备原子性。只有 Backend 增加具备 revision 和单事务语义的新命令后，才可将 UI 标记为原子保存。
5. 当前用户 `fetchUserMenus()` 不应直接改成新对象响应。先盘点菜单 Store、路由守卫、按钮 `Can/usePermission`、登录用户资料缓存等消费者，再增加版本化授权快照 API 与适配层。
6. 目录 GET 的 `scopeLevels` 是说明元数据，不是可编辑的数据策略 schema；不能把它渲染成数据策略表单。

### 本轮未执行项
- 未新增生产 DTO、数据库迁移、控制器或写入 API。
- 未执行前端 typecheck/build、后端 Maven/JUnit 或 PostgreSQL IT。
- 未改变任何授权数据或核心登录链路。
- 本节作为 Phase 0 源码盘点及下一步改动准入依据。

## 30. Admin PR #390：菜单管理接入统一授权资源目录（2026-12-07）

### 代码提交
- 仓库：`jake1012wj/onevue-admin`
- PR：`[Draft][RBAC] Load menu management from unified authorization catalog`，#390，OPEN / Draft。
- 分支：`feat/rbac-unified-resource-catalog-20261207`
- 当前 HEAD：`bed34583c88f29d427fc3d7a9bba00228cb057ff`
- 相对 main：12 commits ahead / 0 behind。
- 变更文件：
  - `src/api/admin.ts`：增加 `AuthorizationResourceCatalog` 和 `fetchAuthorizationResourceCatalog()`；保存/删除菜单 ID 支持 string | number。
  - `src/pages/admin/MenuPage.tsx`：菜单管理由 `fetchAllMenusPage + fetchAllMenus` 双读切换为单次目录 GET；本地按根节点筛选分页；排序修改更新完整树状态。
  - `src/pages/admin/menuResourceCatalog.mjs` 与 `.d.mts`：资源树适配、字符串 ID 保留、筛选分页实现和类型声明。
  - `tools/menu-resource-catalog.test.mjs`：4 个单元测试。
- 未修改 `PermissionPage`、当前用户导航 API、Backend、数据库、登录、Session、TenantContext 或通用 RBAC evaluator。

### 行为合同
- 菜单分页仍按根节点分页，当前页每个根节点保留完整子树。
- 名称/路径筛选沿用旧后端语义：命中节点保留完整子树；仅子节点命中时保留祖先链和命中分支。
- AuthorizationMenuResource 的 Long ID 以字符串返回，适配层不执行 Number 转换；保存和删除请求保留字符串主键，避免超过 JS 安全整数范围时精度损失。
- 排序编辑更新完整树，而不是只更新当前页显示数组。
- 当前用户导航 `GET /system/menu/findListByUserId` 保持原有 `MenuItem[]` 合同。
- PermissionPage CRUD 与 Tab 保留，直到 BUTTON / UNMAPPED_PERMISSION CRUD 完整迁移并验收；本 PR 不是最终统一编辑器。

### 验收证据与限制
- Node 22.16.0 下，按 PR 当前 helper 与 test 内容在隔离目录执行 `node --test tools/menu-resource-catalog.test.mjs`：4 tests passed / 0 failed。
- 完整 Admin 仓库 `npm ci`、`npx tsc -b`、ESLint、Vite build：NOT_VERIFIED。
- PR #390 的 GitHub `frontend-ci` Run `47838277518` 在 Typecheck and build Job 失败；Job steps/logs API 返回空，无法判定失败发生于 Runner 初始化、依赖安装、TypeScript 还是构建阶段。重跑后仍为 failure，不能将其当作代码失败根因，也不能宣称通过。
- 初次提交 package.json 测试脚本时曾触发既有 Ollama Probe workflow；日志不可用。将原有 probe 文件按 main 版本在 Node 22.16.0 本地复现：`node --check` 成功，3 项既有测试通过。随后撤销 package.json 改动，最终 PR 不包含 package.json。
- Admin E2E：NOT_RUN；Backend/PostgreSQL：NOT_RUN。
- PR 保持 Draft，不合并。

### 下一阶段
1. 将 PermissionPage 的创建、编辑、删除、批量删除、分页筛选能力迁入统一资源目录管理视图。
2. 迁移时将已映射 BUTTON 和未映射权限分别呈现；未映射权限不得丢弃或凭权限码字符串猜测父菜单。
3. 复核目录 GET 的 `system:menu:list + system:permission:list + system:office:list` 权限门槛与菜单管理页面实际访问角色的匹配情况。
4. 完成迁移后才删除独立 PermissionPage Tab；再补管理目录请求次数、API 权限合同、CRUD 和分页 E2E。


## 31. Backend main 最新源码复核与菜单数据策略 Phase B 准入清单（2026-12-08）

本轮基于 Backend main 精确提交 `c07db294fae916840c90d8cd937a02c6c5756b50` 重新读取：
- `onevue-system/src/main/java/com/onevue/system/admin/service/AuthorizationResourceTreeService.java`
- `onevue-system/src/main/java/com/onevue/system/admin/dto/AuthorizationMenuResource.java`
- `onevue-system/src/main/resources/db/migration/V54__data_policy.sql`

本节仅更新源码事实和实施准入条件，不代表已批准新增迁移或修改生产授权执行逻辑。

### 31.1 已有能力与明确缺口

1. `AuthorizationResourceTreeService.loadCatalog()` 已聚合当前租户可见菜单、权限目录和机构目录，并将未映射权限保留在 `unmappedPermissions`。
2. `load(roleId)` 已聚合角色快照、菜单、权限码、机构授权和机构目录；当前角色快照并未包含菜单级数据策略持久化记录。
3. 当前 `SCOPE_LEVELS` 明确将 `dataScope`、`bizScope`、`fieldPermissions`、`officeCodes` 标记为 ROLE；`ownerlessVisibility` 与 `userDataScope` 分别标记为租户级和用户级策略未纳入。不得将这些字段重新解释为菜单级策略。
4. `AuthorizationMenuResource` 仍由 `OnevueMenu` 映射，按钮以旧菜单 `type=3` 和 `permission` 字段表达；响应中有 `menuSelected`、`permissionSelected`，但没有显式 `resourceType=BUTTON/DATA_POLICY` 联合模型。
5. `V54__data_policy.sql` 的 `onevue_data_policy` 是租户级无归属数据可见策略，不能复用为角色菜单数据策略表；其数据库函数还承载既有用户范围判断，修改它会扩大核心数据访问影响面。

### 31.2 Phase B 设计冻结前必须回答的模型问题

以下问题未全部评审前，不创建 Flyway 迁移：

- **策略定义作用域**：菜单允许使用的策略定义属于平台 GLOBAL、租户 TENANT，还是平台定义 + 租户启停覆盖？必须定义 GLOBAL 菜单和 TENANT 菜单同时可见时的合并规则，禁止用 NULL tenant_id 模糊表示所有权。
- **策略绑定基数**：同一 `tenant + role + menu` 是仅允许一个有效策略，还是允许多个互相收窄的策略？首期建议一个菜单最多一个有效主策略；如需组合，必须定义确定性 AND 语义和参数冲突规则。
- **菜单可配置能力**：按钮节点不能绑定行级数据策略；仅真实业务菜单且存在服务端领域执行器的资源可配置。没有执行器的策略定义不得暴露为可保存选项。
- **数据范围收敛**：菜单策略只能在既有角色范围、用户范围、租户无归属策略的交集上进一步收窄；任何策略不得把旧的 DENY/SELF/DEPT 限制扩大为更宽可见范围。
- **策略版本**：绑定必须保存 `schemaVersion`；服务端提供升级/兼容校验，未知版本 fail closed，不能以默认参数继续执行。
- **角色 revision**：优先单独评估授权聚合 revision，而不是把普通角色资料编辑也纳入同一冲突域。revision 必须由数据库条件更新原子占有，不能依赖先读后写的应用层比较。
- **审计与缓存**：成功审计与授权写入同事务；缓存失效在提交后执行或经 Outbox 可靠投递。事务回滚时不得留下成功审计或提前发布的缓存状态。

### 31.3 推荐的最小首期垂直切片

经评审批准后，先选一个已有明确数据所有权字段、已有 PostgreSQL 行级测试且具有稳定业务资源 key 的领域作为试点，不一次性接入文件、消息、CMS 等全部领域。

首期按以下顺序交付：

1. 只读策略注册表：服务端代码注册 `policyId`、`schemaVersion`、适用 resourceType、参数校验器和领域执行器标识；客户端不能提交 SQL、列名、表名、SpEL 或脚本。
2. 菜单策略 schema 目录：仅返回当前菜单允许配置且有执行器的策略定义；目录 revision 与角色授权 revision 分开。
3. 持久化模型：菜单允许策略定义与角色菜单策略绑定分表；租户/平台归属显式建模，唯一约束、外键或等价强校验、查询索引和软删除语义一并评审。
4. 角色快照只读扩展：在既有角色授权树菜单节点上增加明确的策略定义/绑定视图，不改变旧 `dataScope`、`bizScope`、`fieldPermissions` 字段含义。
5. 单领域执行器：先以真实 PostgreSQL 数据证明策略只能收窄查询结果，并覆盖空值、跨租户、缺失归属、过期 schema、未知策略和恶意参数。
6. 写入命令另行批准：只有 revision、全量预校验、单 R2DBC 事务、回滚、审计和并发冲突测试设计完成后，才实现聚合 PUT；不以 UI 合并代替后端原子性。
7. Admin 适配：复用现有角色资源树 GET 和缓存，不重复造 GET；在服务端聚合 PUT 完成前，UI 不得显示“原子保存”或把多条旧 API 的顺序调用伪装成事务。

### 31.4 本轮结论与验收边界

- 本轮读取 Backend main 源码并完成模型差异核对；没有修改 Backend 生产代码、数据库迁移、Security、Session、TenantContext 或 RBAC evaluator。
- 未执行 Maven、JUnit、PostgreSQL、Admin typecheck/build 或 E2E；这些状态仍为 `NOT_RUN`。
- 当前可交付结论是：统一授权资源目录的读取基础已经存在；菜单级数据策略 schema、角色菜单策略绑定、领域执行器和原子聚合 PUT 仍未实施。
- 下一步先完成本节 31.2 的设计决策记录，再以一个领域垂直切片实施；不得跳过核心授权评审直接创建迁移。


## 32. Backend RBAC Swagger 与租户级数据策略边界复核（2026-12-08）

本轮进一步读取 Backend main 的两个 Controller，补充 API 合同层核对：

- `onevue-system/src/main/java/com/onevue/system/controller/admin/AuthorizationResourceCatalogController.java`
- `onevue-system/src/main/java/com/onevue/system/controller/admin/DataPolicyController.java`

### 32.1 统一授权资源接口 Swagger 合同

`AuthorizationResourceCatalogController` 已具备：

- `GET /system/authorization/resource-tree`：一次读取当前租户菜单/按钮资源、未映射权限兼容目录、机构目录及作用域说明。
- `GET /system/authorization/resource-tree/{roleId}`：一次读取指定角色菜单、按钮权限、角色级数据策略、机构授权和当前选择状态。
- 两个接口均有 `@Operation`、`@ApiResponses`、`@Schema` 响应模型说明；角色路径参数有 `@Parameter` 描述。
- 目录接口的权限合同为 `system:menu:list`、`system:permission:list`、`system:office:list`；角色快照另要求 `system:role:list`。后续 UI 改造必须保持这些权限门槛，不得通过放宽后端鉴权来解决页面可见性问题。
- Controller、Service、DTO 的类注释与主要方法注释已使用中文；接口描述和字段说明也已提供中文 Swagger 元数据。

### 32.2 租户级数据策略与角色菜单策略严格分离

`DataPolicyController` 暴露的是 `/system/data-policy` 租户级无归属数据可见策略：

- GET/PUT 的租户 ID 均从可信 `TenantContext` 取得，请求体不能覆盖租户边界。
- 允许值限定为 `DENY`、`ADMIN`、`TENANT`，未配置时兼容默认值为 `ADMIN`。
- 入口要求租户管理角色；该接口不是角色授权树的子资源，也不是菜单级数据策略绑定 API。
- 请求体和返回 DTO 目前有基础 Swagger 描述；若后续扩展字段，必须同步补充 Schema 字段级说明、约束和示例。

### 32.3 下一步准入与验收补强

1. 不要把现有 `PUT /system/data-policy` 改造成菜单级策略写入接口；两者的主体、作用域、权限门槛和持久化语义不同。
2. 菜单策略若进入实施，必须新增明确命名的策略目录/角色菜单绑定 DTO 与 API，不得复用租户级 `DataPolicy` DTO。
3. Swagger 验收除检查 OpenAPI 文档能生成外，还要核对每个接口的路径参数、请求体字段、响应字段、错误码、权限要求、租户来源和示例；不能只检查 Controller 有无 `@Operation`。
4. 角色授权 GET 的既有字段和租户级数据策略 API 均保持向后兼容；新能力先以独立只读策略目录/快照扩展开始。
5. 需要补充 Controller 层契约测试，覆盖未登录、权限不足、跨租户 roleId、无效 roleId、租户上下文缺失、请求体租户字段伪造及 Swagger Schema 可见性。

### 32.4 本轮验收状态

- 本轮仅做源码复核并更新项目历史文档，没有修改 Backend 生产代码、数据库迁移、登录/Session、TenantContext 或 RBAC evaluator。
- PR #1500 Run #9189 的 RBAC 用户/机构授权 PostgreSQL IT 已成功；整个 PostgreSQL Job 仍在执行，不能判定整体 PASS。
- PR #1501 Run #9190 仍 queued；Lombok 版本对齐尚未得到编译验证。
- 本节为源码事实和下一阶段准入要求，不代表菜单级策略 API 已实施。


## 33. RBAC 授权 PostgreSQL CI 全量通过记录（2026-12-08）

### 33.1 精确验收对象

- 仓库：jake1012wj/onevue-webflux
- PR：#1500（Draft，未合并）
- 分支：fix/ci-register-rbac-office-scope-postgres-it-20261208
- 精确 Head SHA：b6c963295eeeee04137414f4800558d03505e706
- 基线 SHA：c07db294fae916840c90d8cd937a02c6c5756b50
- Workflow Run：9189，Run ID 47880372748
- 结果：Run success；Alert adapter security smoke、Unit tests、PostgreSQL integration tests 三个 Job 均为 success。

### 33.2 原始 Job 日志摘要

- Unit tests Job ID：146843169108；原始日志汇总：TOTAL: tests=2350 failures=0 errors=0 skipped=5。
- PostgreSQL integration tests Job ID：146843169222；原始日志汇总：TOTAL: tests=539 failures=0 errors=0 skipped=1。
- 同一 PostgreSQL 日志另有 AI Dev XML Gate 子集汇总：AI_DEV_TOTAL: tests=123 failures=0 errors=0 skipped=1。这是 PostgreSQL Job 内专项子集统计，不应与 539 重复相加。
- RBAC 机构授权：RoleRepositoryOfficeScopePostgresIT: tests=1 failures=0 errors=0 skipped=0。
- RBAC 用户授权：RoleRepositoryUserScopePostgresIT: tests=4 failures=0 errors=0 skipped=0。
- 最终 PostgreSQL Job 的步骤 41 AI Dev PostgreSQL XML gate regression tests、步骤 42 Verify scheduled AI Dev PostgreSQL suite XML、步骤 43 Preserve PostgreSQL integration diagnostics 均为 success。
- Unit 日志中 AuthorizationMenuResourceTest、AuthorizationResourceTreeSerializationTest、AuthorizationResourceTreeServiceTest 和 AuthorizationResourceCatalogControllerTest 均有通过记录。

### 33.3 归档基础设施异常单独记录

三个 Job 的执行结论均为 success，但 Unit 和 PostgreSQL 日志末尾出现 Failed to CreateArtifact: Artifact storage quota has been hit。这是 GitHub Actions Artifact 存储配额/归档问题，不是 Maven 测试失败；对应 workflow artifact 上传步骤为 continue-on-error: true。Run 的测试 Job 仍以成功结束，但该 Run 没有可下载的 workflow artifacts（artifact 列表为空）。

验收报告应同时保留两个事实：测试执行和最终 Job 结论为成功；原始测试 artifact 未成功归档，后续应恢复归档能力或确保日志/测试摘要有可审计的持久化副本。不能把 artifact 上传失败隐去，也不能将其误报成测试失败。

### 33.4 不可混淆的并行构建

PR #1501 / Run #9190（SHA 1b5360f65a7f7dc16b0992399e8f2ba2d99eb506）在本次核查时仍为 queued，三个 Job 均 queued。因此 Lombok annotation processor 版本对齐尚未获得新 SHA 编译证据，不能以 PR #1500 的成功替代该项验收。

### 33.5 结论范围

本次成功证明 PR #1500 所声明的 PostgreSQL suite registration 和当前工作流覆盖范围在精确 SHA 上通过；不能据此宣称菜单级数据策略模型、聚合原子写入 API 或 UI 已实现。PR 仍保持 Draft，未经用户明确授权不得合并。


## 34. Lombok 对齐 PR 的并行 CI 覆盖缺项与基线漂移（2026-12-08）

### 34.1 精确失败记录

- Backend PR：#1501，分支 fix/maven-lombok-processor-jdk25-alignment-20261208。
- PR Head SHA：1b5360f65a7f7dc16b0992399e8f2ba2d99eb506。
- Run #9190：47880692117。
- PostgreSQL Job：146844276024，结论 failure；但这不是 PostgreSQL 测试失败。
- 首个检查命令：python3 scripts/acceptance/check_postgres_suite_coverage.py --strict。
- 实际输出：测试源码目录 16、Java 测试类 473、PostgreSQL 测试类 27、CI 显式声明 51；缺少 MISSING RoleRepositoryOfficeScopePostgresIT；SUITE_COVERAGE=GAP；退出码 1。
- 检查失败发生在依赖启动/测试执行之前；报告文件数 0，TOTAL: tests=0 failures=0 errors=0 skipped=0。因此 PostgreSQL IT 本轮 NOT_RUN，不得将 Job failure 误报成业务测试失败，也不得报 PASS。

### 34.2 并行 PR 变更依赖

PR #1500 的唯一代码差异是在 .github/workflows/backend-ci.yml 中新增 RoleRepositoryOfficeScopePostgresIT 的独立 Maven 步骤。PR #1501 只修改 pom.xml 的 Lombok annotationProcessorPaths 版本，没有包含 PR #1500 的 workflow 差异。因此 PR #1501 的严格覆盖检查仍按旧 workflow 清单执行并发现该测试未登记。这个失败属于两个并行 PR 之间 CI 清单变更未集成，不是 Lombok 根因证据。

### 34.3 Lombok 验证状态与基线漂移

- PR #1501 的 pom.xml 已核实普通依赖与 annotationProcessorPaths 都是 Lombok 1.18.48；这只是静态配置对齐。
- Run #9190 的 Unit tests Job ID 146844275767 在记录本节时仍 in_progress；Maven 编译结论待该 Job 完成后从原始日志核实。
- PR #1500、#1501 的 base SHA 均为 c07db294fae916840c90d8cd937a02c6c5756b50。
- 当前 main 已推进至 e6dddd008a593a5750ddc10111938187996dd89b；compare 结果 main 相对旧 base ahead 79、behind 0。旧 SHA 上的 Run #9189 成功不能替代最新 main 基线上的验收。

### 34.4 后续处理规则

1. 合并/集成前先统一 PR #1500 的 CI suite registration 与 PR #1501 的 Lombok 版本修改，避免单独分支互相漏掉必要 workflow 改动。
2. 以当前 main 为更新基线，检查并解决分支漂移；对更新后的精确 SHA 重跑 coverage gate、单元测试及必要 PostgreSQL IT。
3. 若 coverage gate 再失败，先确认是否有遗漏的显式 suite registration；不能将未启动的测试统计 0 项解释为通过。
4. Unit Job 最终结束前，Lombok DTO getter/setter 生成与 Maven compile 验证保持 NOT_VERIFIED。
5. PR #1500、#1501 继续 Draft，不未经授权合并。

### 34.5 本节验收范围

本节仅记录 CI 原始日志、PR diff 与分支比较结果；没有修改 Backend 生产代码或数据库迁移。Artifact storage quota exceeded 仍是单独的报告归档问题，不能与本次 coverage gate failure 混淆。


### 34.6 Unit Job 完成后的最终结果（补记）

- Unit tests Job ID：146844275767，最终 conclusion success。
- 原始 Maven 日志包含 BUILD SUCCESS；最终汇总 TOTAL: tests=2350 failures=0 errors=0 skipped=5。
- 因此在 PR #1501 的精确 Head SHA 1b5360f65a7f7dc16b0992399e8f2ba2d99eb506 上，Lombok dependency 与 annotationProcessorPaths 对齐后的 Maven 编译/单元测试 Job 成功；这是构建证据，不是仅凭 POM 文本推断。
- Run #9190 整体仍为 failure，因为 PostgreSQL Job 的 coverage gate 在测试启动前退出；Alert adapter security smoke 成功。PostgreSQL IT 本轮仍为 NOT_RUN。
- Unit Job 也遇到 Artifact storage quota exceeded，测试结果不受其影响，但原始 Artifact 归档未成功。


## 35. 基于最新 main 的 CI/Lombok 合并修复分支（2026-12-08）

### 35.1 新建组合修复 PR

- Backend PR：#1502，Draft，未合并。
- 分支：fix/rbac-ci-lombok-align-main-20261208。
- PR Head SHA：7a434e119f83e28a0dc39ecf2df7934997c8ed6a。
- PR 创建时 base SHA：79dc5d435a9f7903fcdeea8b8d0b1b7d22ad40a9。
- 变更文件仅两项：根 pom.xml 与 .github/workflows/backend-ci.yml。
- pom.xml 将 maven-compiler-plugin annotationProcessorPaths 中 Lombok 版本 1.18.38 调整为 1.18.48，与普通 dependency 一致。
- backend-ci.yml 在原有 RoleRepositoryUserScopePostgresIT 步骤后新增 RoleRepositoryOfficeScopePostgresIT 独立 PostgreSQL 集成测试步骤。
- 不修改生产业务代码、数据库迁移、登录、Session、TenantContext 或 RBAC evaluator。

### 35.2 新分支为何组合两项改动

PR #1501 的 Unit Job 已经在 SHA 1b5360f65a7f7dc16b0992399e8f2ba2d99eb506 上 BUILD SUCCESS，2350 tests / 0 failures / 0 errors / 5 skipped，证明 Lombok 对齐后的单测构建通过。

PR #1501 的 PostgreSQL Job 却在测试启动前因严格 coverage gate 缺少 RoleRepositoryOfficeScopePostgresIT 失败。PR #1500 的 workflow 变更正好补齐该项。为避免两个独立 Draft PR 在合并次序上互相依赖，#1502 将这两项小范围修复组合为一个当前 main 基线的独立候选 PR。

### 35.3 验收边界

- #1502 的新分支只完成提交与 PR 创建；截至本节记录时，尚无可核实的新 Run 结果，所有新分支 CI 项目均为 NOT_RUN / NOT_VERIFIED。
- PR 创建后 main 又向前推进，比较结果显示该分支相对当前 main ahead 2、behind 3；合并前仍需同步最新 main 并重新运行 CI。
- PR #1500 / #1501 保持原状作为历史验收证据，不将旧分支的结果挪用为 #1502 的验收结果。
- Artifact storage quota exceeded 继续单独跟踪。
- PR #1502 保持 Draft，未经用户明确授权不得合并。


### 35.4 PR #1500 合并与组合修复分支重放结果（2026-12-08）

- PR #1500 已 merged；main 当前 SHA：79dc5d435a9f7903fcdeea8b8d0b1b7d22ad40a9；main commit message：ci(rbac): register office scope PostgreSQL integration test (#1500)。main 的 backend-ci.yml 已包含 RoleRepositoryOfficeScopePostgresIT 独立步骤。
- PR #1502 分支已基于该最新 main 重放，Head SHA 更新为 82822e89a71fdf3a0e5327f7eb8fca5166d2cc7b；base SHA 为 79dc5d435a9f7903fcdeea8b8d0b1b7d22ad40a9；compare ahead 1 / behind 0。
- 重放后 PR #1502 的有效 diff 仅剩 pom.xml 的 Lombok annotationProcessorPaths 版本对齐，避免重复修改已经合并的 workflow。
- 新 SHA 对应 Run #9195 / 47883752894 已触发，状态 pending；另有旧重放前 SHA 对应 Run #9194 / 47883536872，不能混用其验收结果。
- PR #1502 保持 Draft、未合并。等待 Run #9195 的当前 Head SHA 完整验收。


### 35.5 旧 Head Run 的 coverage gate 已通过（不替代当前 Head）

- Run #9194 / 47883536872 对应重放前 SHA 7a434e119f83e28a0dc39ecf2df7934997c8ed6a。
- PostgreSQL Job 146854372981 的步骤 3 Verify PostgreSQL suite coverage 已 success；依赖启动、空数据库检查、schema migration、Flyway、Ollama、Auth/MFA 等步骤已成功。
- 当前执行 Tenant role isolation IT，尚未完成全套 PostgreSQL 测试。
- 这证明旧 Head 的 workflow 变更消除了 coverage gap 并实际启动 PostgreSQL suites；但不是当前 PR Head 82822e89a71fdf3a0e5327f7eb8fca5166d2cc7b 的验收结果。
- 当前 Head 的 Run #9195 / 47883752894 仍 pending；继续等待并只以该 SHA 的最终结果作当前 PR 验收。


## 36. CI/Lombok/RBAC 交叉验收收敛与重复 PR 清理（2026-12-08）

### 36.1 主干合并事实

- Backend PR #1500 已合并：机构授权 `RoleRepositoryOfficeScopePostgresIT` 显式加入 PostgreSQL CI suite。
- Backend PR #1501 已合并：提交信息 `build: align Lombok annotation processor with JDK 25 (#1501)`；merge commit `23087b65b271ba2ce86264ff959379a08eb5ce47`，随后 main HEAD 推进至 `469a507ede4e7915c5ee39e6d42263841aca61ec`。
- main 根 POM 已核实普通 Lombok dependency 与 `maven-compiler-plugin.annotationProcessorPaths` 均为 `1.18.48`。
- main workflow 已核实包含 `RoleRepositoryOfficeScopePostgresIT` 独立测试步骤。

### 36.2 当前 PR #1502 精确 SHA 验收结果

PR #1502 的 Head SHA `82822e89a71fdf3a0e5327f7eb8fca5166d2cc7b` 对应 Run #9195 / Run ID `47883752894`，最终结论 success；三个 Job 均 success：

- PostgreSQL integration Job ID `146861149664`：`TOTAL: tests=539 failures=0 errors=0 skipped=1`。
- Unit tests Job ID `146861150040`：`TOTAL: tests=2350 failures=0 errors=0 skipped=5`。
- Alert adapter security smoke Job ID `146861150121`：success。
- PostgreSQL 同一日志另有 `AI_DEV_TOTAL: tests=123 failures=0 errors=0 skipped=1`，为 539 项中的专项子集，不可重复累计。
- `RoleRepositoryOfficeScopePostgresIT`：1 test / 0 failures / 0 errors / 0 skipped。
- `RoleRepositoryUserScopePostgresIT`：4 tests / 0 failures / 0 errors / 0 skipped。
- PostgreSQL suite coverage gate success；机构授权测试实际执行，不再是 NOT_RUN。

### 36.3 Artifact 归档风险

三个 Job 日志均报告 `Failed to CreateArtifact: Artifact storage quota has been hit`。该错误没有改变三个 Job 的 success 结论，但 Run artifacts 未成功上传。测试执行成功与证据归档失败必须分别记录；不能把它归为测试失败，也不能隐去。

### 36.4 PR #1502 重复候选关闭

- PR #1502 原唯一代码差异是 Lombok annotationProcessorPaths 1.18.38 → 1.18.48。
- PR #1501 合并后，该差异已经进入 main；PR #1500 也已把机构授权测试步骤带入 main。
- 因此 PR #1502 变为重复变更，已通过评论说明原因后关闭，state=closed、merged=false。没有执行合并。
- PR #1501 的旧 Run #9190 因旧分支漏带 PR #1500 workflow registration 而整体 failure；其 Unit Job 仍成功。不能把旧 Run failure 解释为 Lombok 编译失败。PR #1502 的 Run #9195 在自身精确 SHA 上全量成功，为合并后主干的组合状态提供独立验收证据。

### 36.5 最新主干漂移与 RBAC 下一阶段边界

- 核查时 main HEAD 为 `469a507ede4e7915c5ee39e6d42263841aca61ec`。
- PR #1502 的 base 仍是 `79dc5d435a9f7903fcdeea8b8d0b1b7d22ad40a9`，此后 main 已前进 3 commits；由于该 PR 已关闭且差异进入 main，不再需要重放。
- 重新核查当前 RBAC 源码：统一资源目录 GET 与角色授权快照 GET 已存在；菜单树中已有旧 type=3 按钮节点；角色级 dataScope/bizScope/fieldPermissions 仍是 ROLE 语义；`/system/data-policy` 仍是租户级无归属数据策略。
- 菜单级策略注册表、策略 schema/绑定持久化、真实领域执行器、角色菜单策略 revision 和聚合原子 PUT 仍未实现。不得把现有 ROLE/TENANT/USER 数据策略字段重解释为菜单级授权。
- 本轮未修改 Backend 生产业务代码、Flyway migration、登录、Session、TenantContext 或 RBAC evaluator。


## 37. 租户级数据策略 Controller 契约测试补强（Backend PR #1503，2026-12-08）

### 37.1 变更对象

- PR：https://github.com/jake1012wj/onevue-webflux/pull/1503（Draft / open / 未合并）。
- 分支：`test/rbac-tenant-data-policy-controller-contract-20261208`。
- Base SHA：`469a507ede4e7915c5ee39e6d42263841aca61ec`。
- Head SHA：`f3833c5ff99b8dfa343aac6e137f81c1b8436093`。
- 仅新增 `onevue-system/src/test/java/com/onevue/system/controller/admin/DataPolicyControllerTest.java`，不改生产代码、Flyway、登录、Session、TenantContext 或 RBAC evaluator。

### 37.2 新增测试合同

1. GET 使用 `TenantContext.requireTenantId()` 返回的可信 tenantId 调用 `DataPolicyService.get`。
2. PUT 保存同样使用可信 tenantId，不接受请求调用方提供的租户边界。
3. 反射核对 `/system/data-policy` 路由、GET/PUT 方法、TENANT_OWNER/TENANT_ADMIN 权限声明、中文 OpenAPI 描述及请求体注解。
4. 新增类与测试方法说明均使用中文。

### 37.3 验收状态

- Run #9197 / ID `47968208252` 对应精确 Head SHA `f3833c5ff99b8dfa343aac6e137f81c1b8436093`。
- 记录时 Alert adapter security smoke 为 in_progress；Unit tests 与 PostgreSQL integration tests 为 queued。
- 当前测试结果 `NOT_VERIFIED`，不得因测试文件已提交或 Run 已创建而标记通过。
- PR 保持 Draft，不合并。

### 37.4 变更意图

该测试保护现有 `/system/data-policy` 租户级无归属数据可见策略与可信租户边界，避免后续菜单级 DATA_SCOPE 功能错误复用租户级 DTO/API。它不代表菜单级策略注册表、菜单策略绑定或聚合授权 PUT 已实现。


### 37.5 Run #9197 中途复核补记（2026-12-08）

- 精确 Head SHA 仍为 `f3833c5ff99b8dfa343aac6e137f81c1b8436093`；PR base SHA `469a507ede4e7915c5ee39e6d42263841aca61ec`，与本轮核实的 Backend main 基线一致。
- Alert adapter security smoke Job `147147265693`：`completed / success`。
- Unit tests Job `147147266096`：`queued`，没有测试数量，仍为 NOT_RUN。
- PostgreSQL integration tests Job `147147266234`：`in_progress`。截至本次步骤快照，Flyway empty/upgrade、Ollama model lifecycle、Auth persistence/MFA concurrency、Tenant role isolation、PostgreSQL routing、RBAC 用户授权、RBAC 机构授权、Auth Redis session/limiter、AI Studio persistence/resource estimate/convergence、AI Dev snapshot lease 与 acceptance receipt 等步骤均 success；当前正在执行 AI Dev MCP、Plugin、Vector registry PostgreSQL IT，后续 suites 仍 pending。
- Run API 返回 `status=queued`、`conclusion=null`；不能将已完成的前置步骤解释为整个 PostgreSQL suite 或整个 Run 通过。
- PostgreSQL Job 在运行中读取日志返回 BlobNotFound；本轮仅使用 GitHub Job Steps 快照作为中途证据，待完成后再获取原始日志、测试汇总与最终 Job 结论。
- Run artifacts 当前为空；运行未结束前不据此断言最终归档失败。
- 已在 Backend PR #1503 追加验收状态评论（评论 ID `7503002647`），明确上述精确 SHA、Job 状态、日志限制与未合并边界。
- 生产代码未改动；PR #1503 继续 Draft / open / unmerged。


### 37.6 PostgreSQL Job 完成后的验收进展（2026-12-08）

- PR #1503 的精确 Head SHA `f3833c5ff99b8dfa343aac6e137f81c1b8436093` 未变化，Base SHA 为 `469a507ede4e7915c5ee39e6d42263841aca61ec`。
- PostgreSQL integration Job `147147266234` 已完成，结论 `success`；步骤 1-43 全部完成，包含 suite coverage、空数据库检查、Flyway、RBAC 用户授权、RBAC 机构授权，以及已登记的其他 PostgreSQL 集成套件步骤。
- Alert adapter security smoke Job `147147265693`：`completed / success`。
- Unit tests Job `147147266096`：本次复核时仍为 `in_progress`；Maven unit tests 正在执行，OneVue model Agent tests、WAL retention regression、summary 和 diagnostics 步骤尚 pending。
- Run #9197 / ID `47968208252` 仍为 `in_progress`、`conclusion=null`，因此整体验收仍 NOT_VERIFIED。
- PostgreSQL Job 日志读取返回 BlobNotFound；不能从原始日志提取 TOTAL 测试数量。步骤快照可证明 Job 成功，但不能据此补造测试数。Run artifacts API 当前返回空列表；在 Unit Job 和 Run 完成前，不判断最终归档状态。
- 已在 PR #1503 追加进展评论（评论 ID `7503093434`），记录 PostgreSQL Job 成功、Unit Job 执行中及日志限制。
- PR #1503 保持 Draft / open / unmerged；本轮未修改生产代码、数据库迁移、登录、Session、TenantContext 或 RBAC evaluator。


### 37.7 权限声明断言差距（待补强）

静态复核 Backend main 的 `DataPolicyController` 后发现，GET 与 PUT 的 `@PreAuthorize` 均为 `hasAnyRole('ADMIN', 'TENANT_OWNER', 'TENANT_ADMIN')`。PR #1503 当前 `DataPolicyControllerTest` 只断言 `TENANT_OWNER` 与 `TENANT_ADMIN`，尚未断言 `ADMIN`；同时只检查 PUT 的 `@Operation` 和请求体注解，GET 的 OpenAPI operation / response 描述尚未被完整核对。

处理约束：
1. 不修改生产 Controller 的既有权限声明。
2. 待当前 Run #9197 Unit Job 完成后，在测试分支补充 ADMIN 权限断言，并分别核对 GET/PUT 的 operationId、中文 summary/description、响应码描述；PUT 继续核对请求体 Schema。
3. 变更后形成新 Head SHA，重新运行完整 CI；旧 SHA 的 Run #9197 结果不能替代新 SHA。
4. 当前差距属于测试覆盖不完整，不是已发现生产权限缺陷；不应据此扩大到 Security 或 RBAC evaluator 改造。
5. 已在 Backend Issue #1464 追加评论（评论 ID `7503102649`），明确当前测试覆盖差距和待补强顺序。


### 37.8 Run #9197 最终完整验收与新 SHA 补强（2026-12-08）

#### 旧 SHA 最终验收事实

- 验收对象：`f3833c5ff99b8dfa343aac6e137f81c1b8436093`，Base `469a507ede4e7915c5ee39e6d42263841aca61ec`。
- Run #9197 / ID `47968208252`：`completed / success`。
- Unit Job `147147266096`：`TOTAL: tests=2353 failures=0 errors=0 skipped=5`；Maven 命令 `./mvnw -B -ntp test`，日志包含 `BUILD SUCCESS`。其中 `DataPolicyControllerTest` 为 3 tests / 0 failures / 0 errors / 0 skipped。
- PostgreSQL Job `147147266234`：`TOTAL: tests=539 failures=0 errors=0 skipped=1`；日志包含 `BUILD SUCCESS`。AI Dev PostgreSQL 子集 `123 / 0 / 0 / 1` 是 539 的子集，不重复累计。RBAC OfficeScope IT 为 1/0/0/0，UserScope IT 为 4/0/0/0。
- Alert adapter security smoke Job `147147265693`：`completed / success`。
- Unit 与 PostgreSQL 两个 Job 的 artifact 上传都因 `Artifact storage quota has been hit` 失败，Artifacts API 返回空列表。测试执行成功与报告归档失败分开记录；不能把归档失败说成测试失败，也不能说日志 artifact 已保存。
- 原始 Job 日志由 GitHub Job Logs API 读取；Unit 日志长度约 1,054,172 字符，PostgreSQL 日志约 1,388,731 字符。具体测试汇总来自日志中的 TOTAL 行，而不是推测。

#### 新 SHA 测试补强

- 在同一 PR #1503 分支新增提交 `30459335ba0beb4e93d51c070c8030f4e57495ef`，仅修改 `DataPolicyControllerTest.java`。
- GET/PUT 权限声明现在都精确断言 `hasAnyRole('ADMIN', 'TENANT_OWNER', 'TENANT_ADMIN')`。
- GET/PUT 分别断言 operationId、中文 summary/description、响应码集合及每项响应描述非空；保留可信 TenantContext 边界与 PUT 请求体注解检查。
- 新 SHA 的 Run #9198 / ID `47969426433` 于 2026-12-08 02:16:14 UTC 创建，当前记录状态为 `queued`、`conclusion=null`。旧 SHA Run #9197 的 PASS 不可替代新 SHA 验收；新 SHA 当前 NOT_VERIFIED。
- 已在 PR #1503 增加完整旧 SHA 验收事实和新 SHA 等待验收说明（评论 ID `7503134018`）。
- PR #1503 保持 Draft / open / unmerged；不修改生产 Controller、Flyway、登录、Session、TenantContext 或 RBAC evaluator。


### 37.9 机构批量校验历史验收纠偏（PR #1481/#1482）

- 旧 PR #1481（HEAD `5dea74b0bd4d105b1cc4ac65a4767bb28ed89143`）已关闭、未合并。其 Run #9086 / `47811082234` 的 Unit Job `146664586005` 成功，Unit TOTAL 为 2329 tests / 0 failures / 0 errors / 5 skipped；PostgreSQL Job `146664586472` 在实际数据库测试启动前，被 `check_postgres_suite_coverage.py --strict` 拦截，输出 `MISSING RoleRepositoryOfficeScopePostgresIT`、`SUITE_COVERAGE=GAP`，exit code 1；该 Job 的 TOTAL=0，不能说 PostgreSQL IT 失败或通过，因为测试根本未运行。
- PR #1481 关闭评论说明该分支落后 main，后续已有重建分支；PR #1482 也已关闭，关闭原因为当前 main 已包含其批量校验改动、无剩余 diff。
- 本轮直接检查 Backend main（SHA `469a507ede4e7915c5ee39e6d42263841aca61ec`）的 `RoleRepositoty.java`、`RoleServiceImpl.java`，确认批量机构查询方法和批量校验流程已存在；真实 PostgreSQL 测试类 `RoleRepositoryOfficeScopePostgresIT.java` 也在 main。
- 更重要的是 Run #9197 / `47968208252` 的当前 main 基线完整验收已通过：PostgreSQL TOTAL 539 tests / 0 failures / 0 errors / 1 skipped；`RoleRepositoryOfficeScopePostgresIT` 明确执行 1/0/0/0，`RoleRepositoryUserScopePostgresIT` 执行 4/0/0/0。该 Run 的 43 个 PostgreSQL Job 步骤均成功。
- 因此旧 PR #1481 的 coverage gap 是旧分支/旧 CI suite 基线不一致导致的早期门禁失败，不是当前 main 的剩余缺陷；不应重开或重复移植已在 main 的改动。后续验收一律以最新 main 精确 SHA 和当前 CI 测试登记为准。
- PR #1481、#1482 均保持 closed / unmerged；当前无需重复开发机构批量查询优化。
- 新 SHA PR #1503 的 Run #9198 / `47969426433`：PostgreSQL Job `147151423583` 已 in_progress（本次复核时执行 Flyway schema migrations）；Unit Job `147151424052` 与 Alert smoke Job `147151424121` queued。新 SHA `30459335ba0beb4e93d51c070c8030f4e57495ef` 仍 NOT_VERIFIED。


### 37.10 新 SHA Run #9198 进行中复核（2026-12-08）

- 当前验收对象：Backend PR #1503，Head SHA `30459335ba0beb4e93d51c070c8030f4e57495ef`，Base SHA `469a507ede4e7915c5ee39e6d42263841aca61ec`；PR 仍为 Draft / open / unmerged。
- 前一 SHA `f3833c5ff99b8dfa343aac6e137f81c1b8436093` 的 Run #9197 / `47968208252` 已最终 completed / success：Unit `2353 / 0 / 0 / 5`，PostgreSQL `539 / 0 / 0 / 1`，Alert security smoke success。该结果仅属于旧 SHA。
- 新 SHA Run #9198 / `47969426433`：PostgreSQL Job `147151423583` 当前 in_progress；Unit Job `147151424052` queued；Alert smoke Job `147151424121` queued。新 SHA 整体验收仍 NOT_VERIFIED。
- 新 SHA PostgreSQL Job 已完成 suite coverage gate、依赖启动、数据库空库检查、schema/Flyway、Ollama 生命周期、Auth/MFA、租户隔离、RBAC 用户授权、RBAC 机构授权、Redis session/limiter、AI Studio 多项集成步骤；当前正在执行 AI Dev task/workspace lifecycle PostgreSQL IT，后续步骤 pending。
- 对 Run #9197 的原始日志复核确认：Unit 执行命令 `./mvnw -B -ntp test`，日志包含 `BUILD SUCCESS` 与 `TOTAL: tests=2353 failures=0 errors=0 skipped=5`；PostgreSQL 日志包含 `BUILD SUCCESS` 与 `TOTAL: tests=539 failures=0 errors=0 skipped=1`。AI_DEV_TOTAL 123 项为 PostgreSQL 539 项的子集，不重复累计。
- Run #9197 的 Unit 与 PostgreSQL Job 均报告 Artifact storage quota exceeded，Artifacts API 返回空数组；不影响测试 Job success，但报告归档未成功。
- Backend main 当前 HEAD 仍为 `469a507ede4e7915c5ee39e6d42263841aca61ec`，与 PR base 一致，未发现需 rebase 的基线漂移。
- 继续等待 Run #9198 三个 Job 的最终状态；只在新 SHA 所有必需 Job 完成成功后，才将 PR #1503 当前版本标记为通过。不得以旧 SHA Run #9197 替代。
- 本轮不改生产 Controller、数据库迁移、登录、Session、TenantContext 或 RBAC evaluator；PR 保持 Draft，不合并。


### 37.11 新 SHA PostgreSQL 集成 Job 完成（2026-12-08）

- 验收对象仍为 Backend PR #1503 Head `30459335ba0beb4e93d51c070c8030f4e57495ef`，Run #9198 / `47969426433`。
- PostgreSQL integration Job `147151423583` 已 completed / success。已读取该 Job 完整日志，汇总为 `TOTAL: tests=539 failures=0 errors=0 skipped=1`；其中 AI Dev 子集 `AI_DEV_TOTAL: tests=123 failures=0 errors=0 skipped=1`，不可重复计数。
- PostgreSQL 执行包含数据库初始化/Flyway、RBAC 用户授权、RBAC 机构授权、AI Dev 生命周期与授权相关集成测试等；日志末尾另有 Artifact storage quota exceeded，报告上传失败不改变测试 Job 的 success 结论。
- Unit Job `147151424052` 当前 in_progress，已进入 Run unit tests 步骤；Alert security smoke Job `147151424121` queued。Unit Job 日志接口暂返回 BlobNotFound，故暂时不能确认单测总数或结果。
- 新 SHA 整体验收继续 NOT_VERIFIED；必须等待 Unit 与 Alert 两项最终结果。旧 SHA 的测试结果不作为当前 SHA 的替代证据。


### 37.12 新 SHA Run #9198 三项必需 Job 全部通过；PR 状态变更单独记录（2026-12-08）

- 验收对象：Backend PR #1503 Head `30459335ba0beb4e93d51c070c8030f4e57495ef`，Base `469a507ede4e7915c5ee39e6d42263841aca61ec`，Run #9198 / `47969426433`。
- PostgreSQL integration Job `147151423583`：completed / success；日志汇总 `TOTAL: tests=539 failures=0 errors=0 skipped=1`；AI Dev 子集 123 / 0 / 0 / 1（已包含，不重复累计）。
- Unit tests Job `147151424052`：completed / success；命令 `./mvnw -B -ntp test`；日志 `BUILD SUCCESS`；`TOTAL: tests=2353 failures=0 errors=0 skipped=5`；`DataPolicyControllerTest: tests=3 failures=0 errors=0 skipped=0`。
- Alert adapter security smoke Job `147151424121`：全部步骤 completed / success，包括 Alert adapter and render smoke 与 diagnostics preservation。
- 因此 Run #9198 的三项必需 Job 均 completed / success；精确 Head SHA 的自动化测试验收通过。两个测试 Job 的 Artifact 上传因 GitHub 存储配额耗尽失败，Artifacts 不可用；这是报告归档问题，不是测试失败。
- 另行发现 PR #1503 在本次复核时 state=closed、merged=false，Head SHA 未变。此前 PR 为 Draft/open；当前无法从 PR 评论确定关闭原因。尊重当前关闭状态，不擅自重开，也不创建重复 PR；该状态不改变 Run #9198 的测试结论，但代码尚未合入 main。
- 本次仅确认既有测试提交的验收结果，不改生产代码、数据库迁移、登录、Session、TenantContext 或 RBAC evaluator。


### 37.13 Admin 统一资源目录 PR 状态复核与前后端实施边界（2026-12-08）

#### 复核事实

- Backend Issue #1464 仍为 OPEN，目标仍是菜单、按钮和数据权限统一资源树。
- Admin PR #390（`jake1012wj/onevue-admin`）当前为 `closed / merged=false / draft=true`，分支 `feat/rbac-unified-resource-catalog-20261207`，未进入 Admin main。
- PR #390 原计划改动：MenuPage 使用一次 `GET /system/authorization/resource-tree`，保留 Long 字符串 ID、根节点分页和完整子树；PermissionPage CRUD 与独立 Tab 仍保留。
- PR #390 只执行了隔离 helper 的 Node 测试 4/4；完整 Admin `npm ci`、TypeScript、ESLint、Vite build、E2E 均未取得 PASS 证据。PR 描述明确记录 frontend-ci 失败但 Job steps/logs 不可读取，不能推断源码根因。
- 因 PR 已关闭且未合并，不能把上述实现视为当前 Admin main 已具备能力；也不能直接将其当作可继续叠加的开放 PR。

#### 前端后续准入

1. 先以当前 Admin main 为基线重新核对 MenuPage、RolePage、PermissionPage、API 类型和调用者，不从已关闭分支直接重放。
2. 以单次管理目录 GET 为唯一菜单/按钮/未映射权限读取源；必须保留现有目录接口的 menu:list、permission:list、office:list 权限门槛。
3. PermissionPage 的分页、筛选、新增、编辑、删除、批量删除在统一资源管理视图具备等价能力前不得删除；未映射权限不能丢弃，也不能按 permission code 猜父菜单。
4. 对 Long ID 全链路保持字符串；覆盖新增、编辑、删除、父级关联、排序、筛选、分页和回显。
5. RolePage 复用现有 `fetchRoleAuthorizationTree(roleId)` 快照与请求合并，不新造重复 GET；在服务端原子聚合写入 API 未实现前，界面不得标注“原子保存”。
6. 先通过 API mock/组件测试验证请求次数和 CRUD 语义，再执行完整 typecheck、lint、build、Playwright；CI logs 不可读取时标记 NOT_VERIFIED，不能以 helper 测试代替完整验收。

#### 后端后续准入

- Backend PR #1503 的当前 SHA 测试验收通过，但 PR closed/unmerged；其测试成果不等于菜单级策略生产功能已实现，也不代表测试代码已进入 main。
- 菜单级策略仍须独立于 V54 租户级 `onevue_data_policy`，并保持 ROLE.dataScope/bizScope/fieldPermissions/officeCodes 原语义。
- 下一批生产改动必须从最新 Backend main 新分支开始，优先交付独立的只读策略注册表/目录 DTO 与服务端 schema 校验；没有领域执行器的策略不返回为可配置项。
- 数据库迁移、角色菜单策略绑定写入、revision 和聚合原子 PUT 暂不与只读目录混在同一批；先以单领域 PostgreSQL 垂直切片证明收窄效果，再单独评审写路径。
- 登录、Session、TenantContext、通用 RBAC evaluator 和旧菜单导航响应继续保持不变；任何确需修改核心授权链路的变更必须单独给出影响面、兼容方案和专项验收。

#### 本轮结论

Admin PR #390 与 Backend PR #1503 均为关闭且未合并；Backend Run #9198 的三项 CI Job 全部通过，只证明精确 SHA 的测试结果。当前跨仓库的统一资源树功能尚不能认定已进入两个 main。下一步必须分别从最新 Admin main 与 Backend main 建立新的、范围清晰的 Draft 变更，不复制已关闭分支的历史基线。


### 37.14 Admin 主线 Long ID 精度缺陷修复 PR #391（2026-12-08）

#### 主线复核与缺陷定位

- 从 Admin 当前 main 直接读取 `src/pages/admin/MenuPage.tsx`（blob `68a33327b3a856512f2ab04516b9d7f18c81d393`）、`src/api/admin.ts`（blob `ab21a11f28302a38107db13a9a6bb1a794c3a09e`）。
- Admin main 当前基线（PR #391 创建时 GitHub 返回）：`9a28e61ccb793103e1da944860134c3982a32b5a`。
- 已确认 main 已有统一目录 GET `fetchAuthorizationResourceCatalog()`，且 `AuthorizationMenuResource`、`MenuSaveRequest`、`deleteMenu` 均允许 `string | number`。
- 但菜单启停仍将 `row.id` 和 `row.parentId` 转成 Number，删除仍执行 `deleteMenu(Number(row.id))`。超过 JavaScript `Number.MAX_SAFE_INTEGER` 的后端 Long ID 会丢失精度，导致保存/删除主键错误。这是当前 main 的真实缺陷，不是旧 PR #390 推测性问题。
- 当前 main 仍保留 MenuPage 中的 PermissionPage 独立 Tab；PermissionPage CRUD 未迁移，不能移除或宣称统一编辑器已完成。

#### 修复提交

- 新建 Admin Draft PR #391：`https://github.com/jake1012wj/onevue-admin/pull/391`。
- 分支：`fix/rbac-menu-long-id-preservation-20261208`。
- Head SHA：`c51a8df72282d627d71913b6491d43961bd1b13c`；Base SHA：`9a28e61ccb793103e1da944860134c3982a32b5a`。
- 仅修改 3 个文件：`MenuPage.tsx`、`menuResourceCatalog.mjs`、`menu-resource-catalog.test.mjs`。
- 新增 `getMenuIdentity`，启停保存和删除直接使用原始字符串 ID/父级 ID，不做 Number 转换。
- 新增超过 JS 安全整数边界的字符串 ID 测试；本地 Node v22.16.0 执行 `node --test tools/menu-resource-catalog.test.mjs`：5 tests passed / 0 failed / 0 skipped。
- Compare main...branch：3 commits ahead / 0 behind；3 个文件，26 additions / 5 deletions。

#### CI 状态与限制

- PR #391 Run `47971754839`，精确 Head SHA `c51a8df72282d627d71913b6491d43961bd1b13c`。
- `Typecheck and build` Job `147159295033`：completed / failure；E2E 两个 Job skipped。
- Jobs Steps API 返回空列表，Job logs API 返回 BlobNotFound；无法确认失败发生在依赖安装、Runner 初始化、TypeScript 还是 Vite 构建阶段。
- 因此隔离 Node 测试通过，但完整 Admin typecheck/build 为 NOT_VERIFIED；不能将 CI failure 归因为本次改动，也不能宣称完整前端验收通过。
- PR #391 保持 Draft / open / unmerged；不触碰 Backend、登录、Session、TenantContext 或 RBAC evaluator。


### 37.15 纠正“只加 package-info、未移动业务代码”的执行偏差；Backend 开始真实分层迁移（2026-12-08）

#### 原因复盘

- 用户要求的是将 Java 业务类真实移动到职责包（controller/service/repository/config/dto 等），并同步 package 声明、import、测试和构建。
- 之前的执行偏差是把包结构治理缩小为添加 `package-info.java` 和包说明，未对 feature-first 混合目录中的业务类执行物理移动；这不符合要求。
- 不能将包说明文件数量当作分层重构完成度。本轮将代码文件路径、package 声明、依赖引用及验收作为完成标准。

#### 当前源码结构盘点

- `onevue-system/src/main/java/com/onevue/system` 下存在 `controller`、`service`、`repository`、`dto`、`config` 等职责包，但同时存在 feature-first 混合目录：`audit`、`bizcategory`、`changelog`、`cms`、`codegen`、`datasource`、`dbmeta`、`entity`、`files`、`io`、`jobs`、`modules`、`monitor`、`sso` 等。
- 这些目录中存在 Controller、Service、DTO、配置/工具类混放的现象；例如 `audit` 同时有 AccessLogController、AccessLogService、AccessLogDtos、WebFilter；`bizcategory`、`changelog`、`datasource`、`dbmeta`、`io`、`modules`、`monitor`、`sso` 均有 Controller/Service/DTO 同目录。
- 后续统一采用按职责分层、按领域建子包：`com.onevue.system.controller.<领域>`、`service.<领域>`、`repository.<领域>`、`dto.<领域>`、`config.<领域>`；Filter、Scheduler、Mapper、Domain、Utility 按实际职责归入相应顶层包，不为追求目录形式而改变运行行为。
- `SystemApplication` 保持根包以维持 Spring Boot 组件扫描根路径。不得把所有业务类塞进单一 controller/service 包而丢失领域边界。

#### 已执行真实移动：数据实体垂直切片

- 新建 Backend Draft PR #1504：`https://github.com/jake1012wj/onevue-webflux/pull/1504`。
- 分支：`refactor/system-entity-layer-packages-20261208`。
- Head SHA：`0ad0ff2e03473a7ff82ec86617603102de52cadc`；Base SHA：`37b4997ca8e06562f1a6ee6ecf7bcee51fdc9cea`。
- 真实迁移三个 Java 文件（不是只新增 package-info）：
  - `com.onevue.system.entity.EntityController` → `com.onevue.system.controller.entity.EntityController`
  - `com.onevue.system.entity.EntityService` → `com.onevue.system.service.entity.EntityService`
  - `com.onevue.system.entity.EntityDtos` → `com.onevue.system.dto.entity.EntityDtos`
- 旧路径删除，package 声明和跨层 import 已同步；Controller 四个 HTTP 操作补充中文 Swagger/OpenAPI 摘要、描述、参数及响应说明；DTO 字段补充中文 Schema。
- 未改变路由、权限表达式、租户隔离、SQL、业务行为、数据库迁移和表结构。
- GitHub PR 文件差异核实：两个旧文件删除、三个新文件创建，Service 文件由 GitHub 识别为路径迁移；新路径可读取、旧 Service 路径返回 404。
- PR #1504 Run `47972939347` 当前中途状态：Unit Job `147163274780` in_progress；PostgreSQL Job `147163274474` queued；Alert smoke Job `147163274895` queued。当前 SHA 尚未验收，不能标记通过。
- 本地 Maven/编译测试未执行，记为 NOT_RUN；以该 SHA 的完整 CI 为准。

#### 后续迁移顺序

1. `audit`（Controller/Service/DTO/Filter/Recorder 分职责迁移）
2. `bizcategory`、`changelog`（Controller/Service/DTO）
3. `datasource`、`dbmeta`、`files`、`io`
4. `modules`、`monitor`、`sso`
5. `cms`、`codegen`、`jobs`（额外区分 sanitizer/renderer/manifest/scheduler/registry 等职责）
6. `admin` 内 DTO/Service/Client/Security 与 controller/admin 统一职责边界
7. 全模块检查 package 声明、import、Spring 扫描、OpenAPI、测试与文档。

每个领域迁移独立 Draft PR；先盘点依赖与测试，再搬移文件和修复引用，最后执行编译、单测、PostgreSQL 集成测试及必要 E2E。核心登录、Session、TenantContext、RBAC evaluator 不作为目录重构的顺手修改对象。


### 37.16 分层迁移第二个领域切片：业务分类（2026-12-08）

- 在同一架构重构 Draft PR #1504 中继续迁移业务分类，避免为同一分层目标拆成多个重复 PR。
- 原路径 `com.onevue.system.bizcategory.BizCategoryController` → `com.onevue.system.controller.bizcategory.BizCategoryController`。
- 原路径 `com.onevue.system.bizcategory.BizCategoryService` → `com.onevue.system.service.bizcategory.BizCategoryService`。
- 原路径 `com.onevue.system.bizcategory.BizCategoryDtos` → `com.onevue.system.dto.bizcategory.BizCategoryDtos`。
- 同步更新 package 声明与 Controller/Service/DTO 引用；为 Service 的 list/count/save/delete 补充中文 Javadoc。已有 Controller OpenAPI 描述与 DTO Schema 保留。
- 第二批提交：`9c21f63597c48a575c3e9f84533836a10e66223f`。PR #1504 当前 Head 为该 SHA，Base `37b4997ca8e06562f1a6ee6ecf7bcee51fdc9cea`，compare main...branch：2 commits ahead / 0 behind。
- 当前 PR 迁移实体和业务分类两个完整垂直切片，共 6 个 Java 类：2 个 Controller、2 个 Service、2 个 DTO；文件均已进入职责包，旧 feature 混合包路径移除。
- 第二个提交触发的 CI Run `47973350696` 当前状态 pending；尚无 Job 结果，不得标记验收通过。首个提交的旧 Run 不再作为最新 Head 的验收证据。


### 37.17 分层迁移第三个领域切片：系统变更记录（2026-12-08）

- 在 Backend Draft PR #1504 同一分支继续迁移只读变更记录领域：
  - `com.onevue.system.changelog.ChangeLogController` → `com.onevue.system.controller.changelog.ChangeLogController`
  - `com.onevue.system.changelog.ChangeLogService` → `com.onevue.system.service.changelog.ChangeLogService`
  - `com.onevue.system.changelog.ChangeLogDtos` → `com.onevue.system.dto.changelog.ChangeLogDtos`
- 同步修改 package 声明和 Controller/Service/DTO import；为 Service 的 list/count 补充中文 Javadoc。原有 Controller 中文 OpenAPI 描述和 DTO Schema 保留。
- 本次提交：`0878c19ded41d2e6f73a6919da07294072d7a54d`。PR #1504 分支累计 3 commits ahead / 0 behind，当前累计迁移 9 个 Java 类（3 Controller、3 Service、3 DTO），覆盖 Entity、BizCategory、ChangeLog 三个领域。
- PR 文件列表中旧 feature-first 源文件路径被删除，新 controller/service/dto 子包路径被创建；Service 文件可能由 GitHub rename detection 合并显示。
- 最新 SHA 的 CI 尚未出现可读取的 workflow run；旧 Head 的 Run `47973350696` 不可用于新 Head 验收。最新 SHA 状态暂为 NOT_VERIFIED，不能标记通过。


### 37.18 Entity 领域中文方法注释补齐与最新 Head 验收重置（2026-12-08）

- EntityService 的 list/count/save/delete 四个公共方法补充中文 Javadoc；EntityController 的应用服务依赖字段补充中文注释。
- 最新 Backend PR #1504 Head 更新为 `df0970924ed592c2291f06a723257415919b3605`，Base `37b4997ca8e06562f1a6ee6ecf7bcee51fdc9cea`。
- 三个领域共 9 个 Java 类已实际迁移；PR Body 已更新为当前完整范围和精确验收状态。
- 最新 CI Run `47973801588`（Head `df0970924ed592c2291f06a723257415919b3605`）当前 pending。此前 Head 的 Run `47973556734`（`0878c19...`）和 Run `47973350696`（`9c21f635...`）均因后续 push 被取消；更早 Run `47972939347` 对应首批 SHA，不能用于当前 Head 验收。
- 当前 Head 的 Maven/CI 仍 NOT_VERIFIED；必须等待 Run #47973801588 的 Unit、PostgreSQL、Alert smoke 三类必需 Job 最终结果。


### 37.19 继续分层迁移：审计模块真实搬迁（2026-12-08）

- 上一轮 Backend PR #1504 当前为 closed / merged=false；不擅自重开。最新 main 基线为 `b14dddaa0995c286e7fac736775abb70853cc241`。
- 当前 main 的 Git tree 已能看到 Entity 三个类位于 controller/service/dto.entity 新包；BizCategory 与 ChangeLog 仍在旧 feature-first 包，审计模块仍在 `com.onevue.system.audit`。
- 新建 Backend Draft PR #1505：`https://github.com/jake1012wj/onevue-webflux/pull/1505`。
- Head：`198e66df40c51093c274b784b3e88e9e67652fa5`；Base：`b14dddaa0995c286e7fac736775abb70853cc241`；1 commit ahead / 0 behind。
- 8 个生产 Java 类真实移动，GitHub compare 识别为 8 个 rename：
  - AccessLogController、MenuAuditController → `controller.audit`
  - AccessLogService、MenuAuditService、AccessLogRecorder → `service.audit`
  - AccessLogDtos、MenuAuditDtos → `dto.audit`
  - AccessLogWebFilter → `filter.audit`
- 旧 `com.onevue.system.audit` 的 8 个生产文件路径删除；同步 Controller/Service/DTO/Filter import；更新 AccessLogControllerAuthzTest 的新包 import；为 MenuAuditService.countUsers 增加中文 Javadoc，作者占位改为中文团队名称。
- 不改变路由、权限、SQL、租户条件、异步队列容量、批量写入行为或数据库结构；Filter 仍在 Spring Boot 根包下，组件扫描根路径不变。
- Run `47974960609` 三个必需 Job（Unit、PostgreSQL、Alert smoke）当前均 queued；尚未验收。本地 Maven NOT_RUN。

### 37.20 继续分层迁移：业务分类与变更记录（2026-12-08）

- 新建独立 Backend Draft PR #1506：`https://github.com/jake1012wj/onevue-webflux/pull/1506`，基于同一最新 main `b14dddaa0995c286e7fac736775abb70853cc241`。
- Head：`4b94dfcd3c3ec7673c0fea114780f7a4b7271901`；Base：`b14dddaa0995c286e7fac736775abb70853cc241`；1 commit ahead / 0 behind。
- 业务分类三个类真实移动：BizCategoryController → `controller.bizcategory`；BizCategoryService → `service.bizcategory`；BizCategoryDtos → `dto.bizcategory`。
- 系统变更记录三个类真实移动：ChangeLogController → `controller.changelog`；ChangeLogService → `service.changelog`；ChangeLogDtos → `dto.changelog`。
- 共 6 个生产 Java 文件；旧 feature-first 文件路径删除，package 声明和跨层 import 同步修改。Service 查询/统计/保存/删除方法补充中文 Javadoc，保留现有 OpenAPI 与 DTO Schema。
- 不改变接口路径、权限、SQL、租户条件、业务行为或数据库结构。
- Run `47975221467` 三个必需 Job（Unit、PostgreSQL、Alert smoke）当前均 queued；尚未验收。本地 Maven NOT_RUN。

### 37.21 当前分层迁移工作准则补充

- PR #1505 和 #1506 均从同一精确 main 基线独立创建，避免相互覆盖；两个分支 compare 均 1 ahead / 0 behind。
- 纯包迁移不应顺带改变 SQL 和数据访问语义。现有 Service 直接使用 DatabaseClient 的场景先保留行为，Repository 抽取单独评审和测试，避免“目录整理”变成未验证的架构重写。
- 每个领域迁移必须有 Git diff 中的 rename/new/delete 证据、引用更新、测试引用更新、CI 精确 SHA 结果。只有 package-info 或新增空目录不算完成。


### 37.22 继续分层迁移：数据源、表元数据、导入导出（2026-12-08）

- 新建 Backend Draft PR #1507：`https://github.com/jake1012wj/onevue-webflux/pull/1507`，从 main SHA `b14dddaa0995c286e7fac736775abb70853cc241` 创建。
- Head：`40b882093b2fdbf0e5389513e9932cb315cfe6f4`；1 commit ahead / 0 behind。
- 数据源领域：DataSourceController → `controller.datasource`；DataSourceService → `service.datasource`；DataSourceDtos → `dto.datasource`。
- 表元数据领域：TableMetaController → `controller.dbmeta`；TableMetaService → `service.dbmeta`；TableMetaDtos → `dto.dbmeta`。
- 导入导出领域：IoSheetController → `controller.io`；IoSheetService → `service.io`；IoSheetDtos → `dto.io`。
- 共 9 个生产 Java 类真实迁移，旧路径删除，跨层 import/package 同步；作者占位注释改为中文团队名称。未改变 API、权限、SQL、租户过滤、文件读写、数据源连接或数据库结构。
- 当前精确 SHA 暂未出现可读取 workflow run；状态 NOT_VERIFIED，本地 Maven NOT_RUN。不得用其他 SHA 的结果替代。

### 37.23 本轮累计分层迁移进度

- PR #1505（Audit）：8 个生产类 + 1 个测试文件，Head `198e66df40c51093c274b784b3e88e9e67652fa5`，Run `47974960609`，三个必需 Job queued。
- PR #1506（BizCategory + ChangeLog）：6 个生产类，Head `4b94dfcd3c3ec7673c0fea114780f7a4b7271901`，Run `47975221467`，三个必需 Job queued。
- PR #1507（DataSource + DBMeta + IO）：9 个生产类，Head `40b882093b2fdbf0e5389513e9932cb315cfe6f4`，尚未取得 workflow run。
- 三批共迁移 23 个生产 Java 类，更新 1 个测试文件；每个 PR 均从同一最新 main 基线独立创建，避免分支互相取消验收或覆盖代码。所有 PR 均 Draft/open/unmerged。


### 37.24 继续分层迁移：模块管理与监控（2026-12-08）

- 新建 Backend Draft PR #1508：`https://github.com/jake1012wj/onevue-webflux/pull/1508`，基于 main `b14dddaa0995c286e7fac736775abb70853cc241`。
- Head：`dfebbc38c0242cb81e3abc4f8e1dc07869b94ac0`；1 commit ahead / 0 behind。
- 模块管理 3 类：ModuleController → `controller.modules`；ModuleService → `service.modules`；ModuleDtos → `dto.modules`。
- 监控 9 类：CacheMonitor、DataMonitor、ServerMonitor 各自 Controller/Service/DTO 分别迁入 `controller.monitor`、`service.monitor`、`dto.monitor`。
- 共 12 个生产 Java 类真实迁移，12 个旧路径删除；同步 package/import，更新 CacheMonitorControllerAuthzTest 和 DataMonitorControllerAuthzTest 两个权限测试。
- 不改变接口、权限、SQL、监控查询或缓存操作。
- Run `47976177849` 当前 queued；本地 Maven NOT_RUN，尚未验收。

### 37.25 四批并行重构当前统计（2026-12-08）

- PR #1505 Audit：8 个生产类，1 个测试更新，Head `198e66df40c51093c274b784b3e88e9e67652fa5`，Run `47974960609`。
- PR #1506 BizCategory + ChangeLog：6 个生产类，Head `4b94dfcd3c3ec7673c0fea114780f7a4b7271901`，Run `47975221467`。
- PR #1507 DataSource + DBMeta + IO：9 个生产类，Head `40b882093b2fdbf0e5389513e9932cb315cfe6f4`，Run `47975732261`。
- PR #1508 Modules + Monitor：12 个生产类，2 个测试更新，Head `dfebbc38c0242cb81e3abc4f8e1dc07869b94ac0`，Run `47976177849`。
- 当前四批共 35 个生产 Java 类真实迁移，更新 3 个测试文件；所有 PR 均 Draft/open/unmerged，从相同最新 main 基线分别建立，避免互相取消 CI。
- 各 CI 目前处于 queued/in_progress，未取得完整必需 Job 的最终结果；当前均不能标记验收 PASS。

### 37.26 主线合并与并行 PR 基线修正（2026-12-08）

- PR #1505 Audit 已由仓库端合并，merge commit/main SHA：`6a7cdbe717c1f330d10e0e2a977f15a167186aa9`。这意味着此前第 37.19 节中“PR #1505 open/unmerged”的状态已经过期；审计 8 个类现已进入 main。
- PR #1506 初次重建时误复用了旧 tree SHA，导致审计旧包路径被带回；已立即发现并纠正，最终 tree `98df6f274e881e995ec730d8914e13f3568934f8`，commit/Head `0966bc52e6712fb83193218e604321c9808611f0`。直接核对最新 commit tree：audit 旧目录不存在，controller/service/dto.audit 新路径存在。Compare 1 ahead / 0 behind，仅 6 个 BizCategory/ChangeLog rename。
- PR #1507 已重新对齐 main，Head `f967b1f930eb415a74024555bc775dbc3d3ae815`，1 ahead / 0 behind；tree 核实 audit 新路径保留，9 个 DataSource/DBMeta/IO 类迁移。
- PR #1508 已重新对齐 main，Head `517cf094d1579bd4fe581eb96361f943e45f5455`，1 ahead / 0 behind；tree 核实 audit 新路径保留，12 个 Modules/Monitor 类迁移并更新 2 个测试。
- 三个 PR 的新 Head 对应 Run：#1506 `47977082807` pending；#1507 `47976567649` pending；#1508 `47976637220` pending。旧 Head 的 CI 不可复用。
- 本次复盘新增规则：分支重建后必须直接检查 commit tree 的关键已合并路径，不能只依据 compare summary 或 create_tree 成功返回；若发现回退必须先修复，再更新 PR 和 Code History。


### 37.27 Audit PR 合并后的 CI 状态（2026-12-08）

- PR #1505 已合并进入 main（merge commit `6a7cdbe717c1f330d10e0e2a977f15a167186aa9`），但其 CI Run `47974960609` 最新读取时仅 Unit tests 与 Alert adapter security smoke completed/success；PostgreSQL integration tests 仍 queued。
- 因此代码合并状态为 merged，但该 SHA 的完整三项验收尚未全部完成；不得把 queued PostgreSQL Job 写成 PASS。
- PR #1506 新 Head Run `47977082807` pending，Jobs 尚不可读取；PR #1507 Run `47976567649` pending，PR #1508 Run `47976637220` pending。三批本地 Maven 均 NOT_RUN。
- 当前进展必须分别报告“是否合并”与“是否完成验收”，不可互相替代。


### 37.28 主线最新合并与三批分层迁移扩展（2026-12-08）

- 最新 main：`7aff40ac8bc328641a7f857c191ec977ea817965`，提交标题 `refactor(system): move datasource/table/import-export into layered packages (#1507)`。main 文件树确认 DataSource、DBMeta、IO 的 9 个类已进入职责包；PR #1507 REST 状态为 closed/merged=true，merge commit `5ee0cb67686eb0f2d3641e1f2fc39ec260992db2`。
- PR #1508 Modules/Monitor 已重新基于最新 main，Head `4c48cba7fda4c5a87eb92e6c305e7c83aa69a4ca`，1 ahead / 0 behind；12 个生产类识别为 rename，2 个权限测试文件修改；Run `47978829340` pending。
- 新建 PR #1509 CMS：`https://github.com/jake1012wj/onevue-webflux/pull/1509`。Head `5387fa4653feae5004dd0db1945dfc19f22255b5`，1 ahead / 0 behind。CmsController → `controller.cms`；CmsService、CmsTemplateRenderer、CmsHtmlSanitizer、CmsTemplateSyntax → `service.cms`；CmsDtos → `dto.cms`。6 个生产类真实迁移、6 个旧路径删除，两个 sanitizer/template syntax 测试调整包声明；保留包级模板语法访问边界。Run `47978844256` pending。
- 新建 PR #1510 SSO/OAuth2：`https://github.com/jake1012wj/onevue-webflux/pull/1510`。Head `480af12574fcdb5e2c04f1045580b45c148c0f89`，1 ahead / 0 behind。OAuth2ClientController、SsoAppController → `controller.sso`；OAuth2ClientService、SsoAppService → `service.sso`；SsoAppDtos → `dto.sso`。5 个生产类真实迁移、5 个旧路径删除，import 同步。Run `47978856733` pending。
- #1508/#1509/#1510 均从 main `7aff40ac8bc328641a7f857c191ec977ea817965` 重建，均 Draft/open/unmerged；旧 SHA CI 不可复用。本地 Maven 均 NOT_RUN，不能标记验收 PASS。
- 当前按已核实主线累计进入职责包的生产类：Audit 8 + BizCategory/ChangeLog 6 + DataSource/DBMeta/IO 9 = 23 个；另有 Modules/Monitor 12、CMS 6、SSO 5 三批待验收 Draft，累计提案迁移 46 个生产类。三批待验收不能计入主线已完成数量。
- 主线对齐规则继续强化：每次 main 前进后，对所有开放 Draft 重新 compare；以最新 main tree 为 base 重建目标分支，逐个检查 rename 与旧路径删除；只用新 Head 的 CI 结果。


### 37.29 Modules/Monitor 已进入主线，CMS/SSO/Codegen 三批再次对齐（2026-12-08）

- 最新 main：`0918753274db1d895bca707a8222726bddfbd09f`，提交标题 `refactor(system): move module management/monitoring into layered packages (#1508)`。直接扫描该 SHA Git Tree，确认主线已包含 35 个职责分层生产类：Audit 8、BizCategory/ChangeLog 6、DataSource/DBMeta/IO 9、Modules/Monitor 12；对应旧 feature-first Java 路径均已删除。
- #1508 已进入 main；其 PR/Run 状态与主线提交需分开核对，当前主线文件树为 35 类的事实已经确认。
- main 从 `7aff40ac8bc328641a7f857c191ec977ea817965` 前进到 `0918753274db1d895bca707a8222726bddfbd09f` 后，重新将 CMS、SSO、Codegen 三个开放分支重建到最新 main，三个分支均 1 ahead / 0 behind：
  - PR #1509 CMS：Head `c2f0713b70fc082e1408e8ba912788669ae8b76f`；6 个生产类真实迁移，2 个测试文件更新；Run `47979599762` pending。
  - PR #1510 SSO/OAuth2：Head `eee957b16fbaad8a33e8ed2688ca9860903e574c`；5 个生产类真实迁移；Run `47979615945` pending。
  - PR #1511 Codegen：Head `7be9091f7b2400b494f4bf0d5f1bfd0263aef506`；5 个生产类真实迁移，2 个测试文件更新；Run `47979632589` pending。
- Codegen 分层：Controller → `controller.codegen`；Apply/Preview Service → `service.codegen`；CodegenManifest → `domain.codegen`；DTO → `dto.codegen`。已移除 Controller 残留旧 DTO import，最新 Head 的 import 核验通过。
- 三个开放 PR 均 Draft/open/unmerged；CI 处于 pending 且 Jobs 暂不可读取；本地 Maven NOT_RUN。当前主线完成 35 类；待验收 16 类，合计提案范围 51 类，不能把待验收批次计入主线完成数。
- 最新分支重建仍遵循：从当前 main tree 作为 base，按原分支 blob 精确移植目标路径，删除旧路径；逐个 compare 1 ahead / 0 behind；仅使用新 Head 的 CI 结果。


### 37.30 文件管理模块真实分层迁移（2026-12-08）

- 新建 Backend Draft PR #1512：`https://github.com/jake1012wj/onevue-webflux/pull/1512`，基于 main `0918753274db1d895bca707a8222726bddfbd09f`。
- Head：`df08939dc20380d6edc66d2404de40cf86026c19`；compare 1 ahead / 0 behind。
- FileManagerController → `controller.files`；FileManagerService → `service.files`；FileStorageProperties → `config.files`；FileDtos → `dto.files`。
- 4 个生产 Java 类真实迁移，4 个旧 feature-first 路径删除；同步 Controller/Service/Config/DTO imports。
- FileStorageProperties 保留原有 `@Component`、`@ConfigurationProperties(prefix = "onevue.file")`、配置字段和默认值；未改变配置键。
- FileManagerServiceTenantIT 改为 service.files 包并更新 DTO/配置引用；FileTenantGuardTest 仅统一中文作者注释，测试行为不变。
- 不改变文件上传/下载、租户边界、权限、存储路径校验、数据库事务、文件清理或数据库结构。
- Run `47980130514` queued；Maven NOT_RUN，尚未验收。

### 37.31 当前主线与待验收批次统计（2026-12-08）

- 当前 main `0918753274db1d895bca707a8222726bddfbd09f` 的 Git Tree 已核实 35 个生产类进入职责包：Audit 8、BizCategory/ChangeLog 6、DataSource/DBMeta/IO 9、Modules/Monitor 12；这些领域旧 feature-first 路径已删除。
- 待验收 Draft：CMS #1509 6 类（Head `c2f0713b70fc082e1408e8ba912788669ae8b76f`，Run `47979599762` pending）；SSO #1510 5 类（Head `eee957b16fbaad8a33e8ed2688ca9860903e574c`，Run `47979615945` pending）；Codegen #1511 5 类（Head `7be9091f7b2400b494f4bf0d5f1bfd0263aef506`，Run `47979632589` pending）；Files #1512 4 类（Head `df08939dc20380d6edc66d2404de40cf86026c19`，Run `47980130514` queued）。
- 四个待验收 PR 均 1 ahead / 0 behind，Draft/open/unmerged；CI Jobs 暂不可读取，本地 Maven NOT_RUN。
- 目前主线完成 35 类；待验收提案 20 类；合计规划范围 55 类。不能将待验收提案计入主线完成数。


### 37.32 CMS 主线合并后继续迁移 Jobs（2026-12-08）

- 最新 main：`a2d18b49915176afaa82544e8fde1ffe0fced2d2`，提交标题 `refactor(system): move CMS into layered packages (#1509)`。CMS 的 6 个生产类已进入主线；main 当前累计职责分层生产类 41 个（Audit 8、BizCategory/ChangeLog 6、DataSource/DBMeta/IO 9、Modules/Monitor 12、CMS 6）。
- 新建 Draft PR #1513 Jobs：`https://github.com/jake1012wj/onevue-webflux/pull/1513`，Head `df5bb5f88f34b66bc23335996d4085ef47f07ceb`，Base `a2d18b49915176afaa82544e8fde1ffe0fced2d2`，compare 1 ahead / 0 behind。
- Jobs 共 13 个生产 Java 类真实迁移，旧路径删除：
  - JobController、JobExecutionController → `controller.jobs`；
  - JobDtos、JobExecutionDtos → `dto.jobs`；
  - JobService、JobExecutionService、JobExecutionRecorder、JobTaskRegistry、ManagedJobSupport、ManagedQuartzConcurrentJob、ManagedQuartzJob、ReactiveTaskAdapter → `service.jobs`；
  - JobMaintenanceScheduler → `config.jobs`。
- 更新 4 个测试文件的 package/import，JobCronParseTest 和 ReactiveTaskAdapterTest 保留在 service.jobs 测试包以覆盖服务包级行为；权限测试显式导入 Controller/DTO。
- 不改变 Cron 解析、Quartz 调度、任务注册、执行记录、响应式任务超时/限流、权限或审计行为；作者占位注释改为中文团队名称。
- #1510 SSO、#1511 Codegen、#1512 Files 已重新基于最新 main，分别 Head `644170d65b4cdefe23cf46bd7c4ae1f6a75ffdf9`、`65bcd3dd51cf97734b13a2a7b350d7533135919e`、`ef5f53c9359f8701d6402d979ecfcb6384f028dd`，均 1 ahead / 0 behind。
- #1513 当前 Head 尚未出现可读取 workflow run；#1510/#1511/#1512 的新 Head Runs 分别 `47980912017`、`47980923745`、`47980939547`，均 pending，Jobs 尚不可读取；本地 Maven NOT_RUN。四个 PR 均 Draft/open/unmerged。
- 主线已完成 41 类；待验收提案 SSO 5 + Codegen 5 + Files 4 + Jobs 13 = 27 类；合计计划范围 68 类，未验收的 27 类不得计入主线完成数。
