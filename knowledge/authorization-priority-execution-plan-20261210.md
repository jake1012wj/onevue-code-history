# OneVue 权限模块优先推进计划（2026-12-10）

- 计划编号：AUTHZ-PRIORITY-2026-12-10
- 主优先级：P0 权限与授权安全
- 次优先级：Swagger API 文档修复（有合适窗口继续，不阻塞权限主线）
- 当前状态：PLAN_REFRESHED / Phase 0 IN_PROGRESS
- 仓库：onevue-webflux、onevue-admin、onevue-ops、onevue-code-history

## 1. 本轮精确基线

| 仓库 | 分支 | HEAD |
|---|---|---|
| onevue-webflux | main | c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde |
| onevue-admin | main | b48bb799e09e4ba4f8a2633bb5197e1ea0057d77 |
| onevue-ops | main | d70d0cc91cdbaff38d3b872c9a673e93627a369a |

本轮仅做 GitHub 源码静态复核。Maven/JUnit、PostgreSQL、Redis、Gateway、API、Playwright 和可信本地 Runner 均未执行；状态保持 NOT_RUN / NOT_VERIFIED。

## 2. 已复核现状与纠偏

### 2.1 资源树 GET 已存在，不重复造接口

Backend AuthorizationResourceTreeService blob：4f03f4a854a8114b3214a7f87bc38d35e00d95e。
- loadCatalog() 一次聚合当前租户菜单、未映射权限、机构目录和菜单策略摘要。
- load(roleId) 一次聚合角色菜单选择、按钮/权限码选择、未映射权限、机构授权和角色范围快照。
- scopeLevels 明确：菜单是 RESOURCE；按钮是 MENU_CHILD_WITH_ROLE_PERMISSION；dataScope/bizScope/fieldPermissions/officeCodes 仍为 ROLE；userDataScope 不包含；menuDataPolicy 是 MENU_CONFIGURATION_ONLY_NOT_ENFORCED。

Admin：
- MenuPage.tsx blob 0669aa68732ef1a0aae965286f24a7d60d1af19f：MenuManagement 已使用 fetchAuthorizationResourceCatalog() 单次读取；根页面仍以 Tabs 分开菜单管理和 PermissionPage。
- admin.ts blob e31f1e3689f84690596a8c826c1eae66aa153ff9：已有管理端 catalog GET 和 role snapshot GET 客户端封装。
- RolePage.tsx blob c135ff1a6c6dfc3484ecc44424e29decc2f33bde：同一角色授权树 GET 已有缓存和并发请求合并；菜单、权限码、机构授权仍由独立弹窗和独立写入命令处理。

纠偏：不再把“MenuPage 重复拉取菜单 API”列为当前缺陷；不重复开发角色授权树 GET。当前差距是目录管理体验、孤儿权限兼容、数据策略语义、授权写入原子性/revision、当前用户有效授权快照和领域执行覆盖。

### 2.2 配置资源树不等于数据授权已经执行

menuDataPolicy 目前是配置摘要，状态 MENU_CONFIGURATION_ONLY_NOT_ENFORCED。角色 dataScope/bizScope/fieldPermissions 与 userDataScope 仍属不同旧模型。前端树只管理配置，不构成 API 鉴权或数据隔离。列表、详情、写入、统计、导出、下载、批量和后台任务仍须服务端执行授权。

### 2.3 租户上下文与 authVersion 是 P0 安全门禁

Backend TenantContextWebFilter blob：d0b05ba4508b8ebb7e3eefcb4a25491698720684。
- JWT tenantId 为默认上下文；普通用户携带 X-Tenant-Id 被拒绝。
- platformAdmin 仅在目标租户启用后可切换；File 路径禁止该头切换。
- JWT tenantId 缺失时过滤器继续下游链；必须追踪 TenantContext.requireTenantId() 覆盖面，不能仅凭过滤器断言全域 fail-closed。

Gateway AuthVersionFilter blob：f87061b4f0855650e3e42a9ed6105c17d353f9f8。
- 普通 API JWT 必须包含 userId/authVersion。
- Redis 缺失版本拒绝放行；Redis 故障返回 503。
- 无认证上下文或非 OnevueAuthenticationToken 时保留下游认证链行为；须核对全部 SecurityWebFilterChain 顺序与内部服务身份边界。

## 3. 主执行队列

### P0-A：Phase 0 全量盘点（当前最高优先级）

1. RBAC 核心表、全部 Flyway、约束/索引/tenant scope/软删除字段矩阵。
2. 每张授权表的 Repository 读写入口、事务边界、Controller→Service→Repository 调用图。
3. 所有 Spring Security、方法权限注解、权限码检查、platformAdmin 判断、Gateway 过滤器与内部服务身份边界。
4. dataScope/bizScope/fieldPermissions/role_dept/user_data_scope/menuDataPolicy 的所有读写和消费点。
5. 列表、详情、创建/更新/删除、统计、导出、下载、批量、异步和后台任务的授权覆盖矩阵。
6. Subject/Resource/Action/Environment 属性字典：类型、可信来源、租户范围、可空规则、刷新时效；客户端属性不得覆盖服务端可信属性。
7. authVersion：递增事件、DB Outbox、Worker 投影 Redis、Gateway 拒绝旧 JWT、缓存刷新、BFF Session 撤销失败补偿闭环。
8. 目标数据库 Flyway schema history/checksum；无数据库证据则 NOT_VERIFIED。
9. 首个低风险真实业务试点候选评估，不预设订单模块。
10. 威胁模型、可重放攻击矩阵和独立安全评审。

退出门禁：关键表、调用链、消费点均有源码证据；未知项明确标记；安全评审完成。本阶段不改变生产授权行为。

### P0-B：RBAC 兼容语义契约（并行）

关联 Backend #1557。固化多角色 dataScope 组合、CUSTOM 机构集合、bizScope 空值、fieldPermissions 空值、user_data_scope 多维 AND、menuDataPolicy 附加谓词和 Tenant 硬约束。明确 as-is/to-be；不得擅自把历史 unrestricted 空值改成 DENY。建立不含真实个人数据的 replay fixtures，覆盖角色排列、重复/禁用角色、GLOBAL/TENANT 混合、空集合、跨租户、缺失/伪造属性。

### P0-C：租户边界与撤权闭环（并行）

关联 Backend #1558/#1559。证明角色/权限/用户/租户成员变更的 DB authVersion 与 Outbox 原子性；证明 Worker Redis 投影可重试、幂等、可重建；证明 Gateway 对旧 JWT 实际拒绝。单独验证授权事务提交后 BFF Session revoke 失败的补偿、告警和重试。覆盖 GLOBAL/TENANT 成员范围、平台管理员切租户和 File 禁止跨租户切换。跨层验收需真实 PostgreSQL + Redis + Gateway，不能用纯 mock 替代。

### P1-D：授权资源目录与 Admin 交互（Backend #1464 / Admin #386）

Backend：
1. 保留既有 catalog GET 和 role snapshot GET，不重复造接口。
2. 明确 Resource Catalog 与 Role Grants Snapshot 的 API scope/DTO revision。
3. 定义菜单、按钮子资源、DATA_POLICY schema/绑定；机构目录不因 UI 形态强行挂入菜单。
4. 定义版本化授权命令，校验租户、父子归属、权限码、资源状态和 expectedRevision。
5. 经事务边界审查后实现单次原子 PUT；任一校验/写入失败整体回滚。旧命令保留并委托同一领域服务，具备幂等、审计和冲突响应。
6. DATA_POLICY 首期仅管理 schema/绑定，不宣称已执行；领域 PEP 单独推进。

Admin：
1. 整合 MenuPage 资源管理体验，逐步收敛菜单 Tab 与 PermissionPage；孤儿权限 CRUD 保留兼容，直到迁移完成。
2. RolePage 复用现有资源树 GET/cache；将分散弹窗改为统一授权快照编辑工作流，使用版本化原子命令保存。
3. 区分管理员资源目录、角色 grants snapshot、当前用户有效授权快照。
4. 用户级 onevue_user_data_scope 不混入角色授权命令；客户端不执行数据范围过滤。
5. E2E 覆盖 ADMIN/普通/只读/无权限、GLOBAL/TENANT、多角色、revision 冲突和失败回滚。

### P0-E：ABAC PDP 最小内核（Phase 1，Phase 0 评审通过后）

定义 Subject/Resource/Action/Environment/AuthorizationRequest/Decision。纯逻辑 PDP 输出 ALLOW/DENY/INDETERMINATE；默认拒绝、DENY 优先、租户硬边界、异常 fail-closed。使用受限 DSL AST + 类型检查 + 属性/运算符白名单，禁止 SpEL、脚本、任意 Java/SQL。覆盖属性伪造、缺失、类型错误、策略冲突和资源耗尽。本阶段不接生产 PEP。

### P0-F：RBAC Adapter + Shadow Decision（Phase 2）

将旧 RBAC 输入映射为标准授权请求；同时计算 RBAC 与 ABAC 结果，只记录差异，不改变真实放行/拒绝。差异按租户、角色、资源、动作、缺失属性和策略版本分类并可重放。代表性场景覆盖、无未解释安全放宽、独立安全评审通过后，才允许试点生产 PEP。

### P1-G：生产 PEP 灰度

按真实试点资源域接入 API/Service PEP；未迁移域继续旧 RBAC。再逐步做行级谓词、字段脱敏、环境与行为策略。任一租户越界、INDETERMINATE 放行或无法解释的权限扩大，立即停止并回滚。

## 4. 不允许的捷径

- 不把登录、OAuth、BFF、MFA、核心 Session 或 Gateway 认证协议重写混入 RBAC 改造。
- 不删除 onevue_permission、onevue_role_permission、role_menu、role_dept、user_role 或角色范围字段。
- 不修改已发布 Flyway；新迁移必须追加，并验证空库安装和现网升级。
- 不把隐藏菜单、按钮显隐或前端过滤当作后端安全。
- 不信任客户端 tenantId/roles/department/MFA/deviceTrust。
- 不把 user/tenant/role/menu 级策略混成一层。
- 高风险授权安全验收必须由独立角色审查，不由实现者自签。

## 5. 验收证据门禁

每条证据绑定仓库、分支、40 位 SHA、命令、退出码、测试数、失败摘要、日志路径。PASS 只代表可信本地 Runner 对精确 SHA 实际执行且证据完整；FAIL 为真实失败；NOT_RUN 为未执行；NOT_VERIFIED 为证据不足。Hosted CI、静态阅读和提交记录不等于本地 PASS。E2E 使用独立 BrowserContext 和测试账号，不刷新/接管用户当前浏览器。按 core-impact diff gate 选择 suite。

## 6. Swagger 次优先级

Swagger 原子状态修复分支和 E2E 测试代码保留；不占用权限 P0 主线资源。权限主线没有关键阻塞或有独立并行能力时再继续真实运行验收。Swagger 测试及八服务真实联调保持 NOT_RUN / NOT_VERIFIED。

## 7. 当前状态与追踪

- Phase 0：IN_PROGRESS；全量调用图、查询消费点、真实 Flyway history、跨层撤权验收和独立安全评审未完成。
- 资源树：catalog GET / role snapshot GET 已存在；MenuPage 仍有两个 Tabs；RolePage 仍有分散授权弹窗和多个写命令。
- ABAC：只有计划基线，未接生产 PDP/PEP。
- 本轮 Maven/JUnit、PostgreSQL、Redis、Gateway、API、Playwright 均 NOT_RUN。
- Backend #1555 总控；#1556 Phase 0；#1557 兼容语义；#1558 租户/撤权；#1559 撤权传播；#1464 资源树；#1466 聚合保存契约（需复核 PR #1465 merged 后当前实现）；Admin #386；Ops #114。


## 8. 2026-12-10 第二轮 P0 深挖：Cookie Session 撤权 generation fencing

### 8.1 当前 main 精确源码证据

Backend main：c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde。
- `onevue-auth/src/main/java/com/onevue/auth/session/RedisAuthSessionStore.java` blob `9004e30efbe4b8a19a6dfc7fc9915fc1a62a472f`
- `onevue-auth/src/main/java/com/onevue/auth/session/AuthSessionStore.java` blob `8ab6b5c91eb809c83315dc9604c13634ccaa0e6d`
- `onevue-auth/src/main/java/com/onevue/auth/session/AuthSession.java` blob `07eec90e9db6f078fa7f77c41a738de0fb0b73e5`

静态确认：
1. `save` 先对 Session key 执行 Redis SET，再对 user index 执行 SADD，最后 EXPIRE；三步不是原子协议。SET 成功而 SADD 失败可能留下索引不可发现的 Session。
2. `deleteAllByUserId` 先读用户索引 members，再逐个删除 Session 并发布撤销，最后删除整个用户索引。并发创建若发生在 members 快照之后、索引删除之前，可能留下 Session key，却失去用户索引。
3. `find` 只 decode、检查绝对过期并返回 Session；没有与用户当前 generation/epoch 比较。
4. `AuthSession` 有 Session 自身 `version`，没有用户级撤权 generation；二者不可混用。
5. `AuthSessionStore` 抽象仅有 save/find/delete/deleteAllByUserId/findAll，没有 generation-fenced create、refresh CAS 或 advance-generation/revoke API。

这是由当前命令顺序和抽象缺口得出的静态竞态证明，不是 Redis 运行时复现。

### 8.2 P0 修复协议（先设计评审，再编码）

1. 引入持久化用户级 generation/epoch；明确其与 JWT authVersion 的关系及跨租户粒度，不能直接把 user-global authVersion 改成 tenant scoped。
2. Session 保存 generation；所有读取必须比较当前 generation，generation 不可读/缺失/不匹配则 fail-closed。
3. 登录创建采用原子 generation 校验 + Session 写入 + 用户索引登记；不能继续裸 SET/SADD 两阶段写。
4. refresh/upgrade 使用 generation + Session version CAS，旧登录请求和旧刷新请求不得在撤权后复活。
5. 全量撤权首先推进 generation；旧 Session 物理清理改为幂等、可恢复的异步操作。
6. 撤权意图需持久化，Worker 采用 lease/fencing、重试、幂等、死信/告警；进程重启后可恢复。
7. Redis key 多键原子操作必须先验证部署拓扑。现有 IT 使用 RedisStandaloneConfiguration，不能证明 Redis Cluster 兼容；Cluster 下必须设计 hash-tag/slot 或明确部署限制。
8. PostgreSQL 与 Redis 不存在单一 ACID 事务；不得把 DB Outbox commit 和 Redis Session side effect 描述成原子提交。使用 generation/Outbox 协议定义可证明的最终一致性和失败语义。

### 8.3 必须新增的差异化验收（避免重复现有覆盖）

- SET 成功 / SADD 失败的孤儿 Session。
- 撤权已读取索引后，另一实例并发创建 Session，再执行索引清理。
- generation 推进与登录创建并发，旧登录不得创建可用 Session。
- generation 推进与 refresh/upgrade CAS 并发，旧请求不得复活。
- Worker lease 获取后崩溃、lease 过期接管、重复处理、ACK 失败。
- Redis 断连/恢复、PubSub 丢失、tombstone 部分失败后的最终收敛。
- 多实例和真实 Redis 拓扑测试；Cluster 未验证前不得声称支持 Cluster。

已有 Redis IT 的双实例共享、并发撤销幂等、Redis 不可用 fail-closed、恢复后显式重试继续复用，不重复设计。新增测试只补上述缺口。

### 8.4 当前状态

- 源码静态复核：已完成本轮；竞态风险 CONFIRMED_BY_CODE_ORDER。
- 运行时 Redis 竞态复现：NOT_RUN。
- generation fencing 实现：NOT_IMPLEMENTED / NOT_VERIFIED。
- Redis Cluster 拓扑：NOT_VERIFIED。
- Maven/Redis/PostgreSQL/Gateway 联动：NOT_RUN。
- 未创建 PR、未合并、未部署。


## 9. 历史验收分支与当前权限开发基线隔离（2026-12-10）

权限模块后续开发不得从历史验收分支、旧轮次文档分支或旧 PR head 继承功能实现。当前入口固定为：

1. 先读取本仓库 `README.md`、`knowledge/function-catalog.md`、`knowledge/menu-inventory.md`、`knowledge/system-menu-seed-inventory.md`、`knowledge/engineering-rules.md`。
2. 再读取 `features/system/permission-management.md`、`features/system/role-management.md`、`features/system/menu-management.md` 本轮更新后的功能契约。
3. 以 Backend/Admin 最新 main 的精确 SHA 和真实源码为实现事实；新分支从当前 main 创建，并记录 feature_key、base SHA、接口契约、调用位置和验收 suite。
4. 历史验收分支统一按 `governance/historical-acceptance-branch-isolation-20261210.md` 分类。旧代码只允许 EXTRACT_ONLY，必须按方法/文件重新审查，在当前基线重建；旧 PASS 不可沿用。
5. 权限开发和历史分支治理并行执行。分支清点未完成不阻塞权限 Phase 0/1；任何一个旧分支都不得成为权限主线的隐式依赖。

本轮已将权限、角色、菜单三个功能契约补充当前架构边界、开发顺序、验收矩阵和未验证状态；Ops 权威验收规则新增历史分支隔离条款。当前仍未执行本地 Runner、Maven/JUnit、PostgreSQL、Redis、Gateway 或 Playwright，状态继续为 NOT_RUN / NOT_VERIFIED。


## 10. 2026-12-10 第三轮源码复核：Session 存储竞态仍在当前 main

### 10.1 本轮基线刷新

- Backend main：`c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`
- Admin main：`b48bb799e09e4ba4f8a2633bb5197e1ea0057d77`
- Ops main：`8a77c90667ee941af0c4d32c5897270625f62012`
- Code History main：`0d877f1014e5780f34dcddb9d89f42cc698d4c14`

注意：早期 Issue #1556/#1557/#1558/#1559 中记录的 Backend/Admin/Ops 基线已过期。后续引用这些 Issue 时，必须以本节精确 SHA 及本轮重新读取的 blob 为准；旧描述不得自动视为当前事实。

### 10.2 本轮读取的精确源码 blob

| 文件 | 当前 blob SHA | 静态确认 |
|---|---|---|
| `onevue-auth/.../AuthVersionStore.java` | `f509fc5efd25c61bbfb0914bc24f88be583548c0` | 登录读取的 DB 版本通过 projectionStore.advance 单调推进 Redis，防止旧登录请求覆盖更高撤权版本 |
| `onevue-common/.../UserRepository.java` | `d0a143988fc08267931e54135eab108ee258af17` | 提供 DB auth_version 原子递增和主库读取方法 |
| `onevue-auth/.../RedisAuthSessionStore.java` | `9004e30efbe4b8a19a6dfc7fc9915fc1a62a472f` | Session 保存仍是 SET → SADD → EXPIRE 多步；全量撤销仍是读取索引 members → 逐项删除/发布 → 删除索引 |
| `onevue-auth/.../AuthSessionStore.java` | `8ab6b5c91eb809c83315dc9604c13634ccaa0e6d` | 抽象仍没有用户级 generation/epoch、fenced create、refresh CAS 或推进 generation 的接口 |

### 10.3 当前确认的实现边界

1. AuthVersionStore 的 Redis projection 已使用单调 advance；这解决登录旧快照普通 SET 回退版本的一个竞态，不代表 DB Outbox 到 Redis 的全部一致性已验证。
2. UserRepository.bumpAuthVersion 是 DB 层原子递增接口；必须逐个追踪其真实调用者，不能仅凭方法存在认定所有角色/数据范围变更都已 bump。
3. BFF Redis Session 保存依然不是原子写协议。SET 成功、SADD 失败时可能留下不在用户索引中的 Session。
4. deleteAllByUserId 依赖索引快照并在结束时删除索引；并发创建 Session 可能落在快照之后、索引删除之前，造成会话 key 存在但索引丢失。
5. AuthSessionStore 抽象没有 generation fencing；当前 Session.version 不能替代 user-level generation。
6. 上述 3–5 是静态代码顺序分析，不是 Redis 运行时复现；运行时状态 NOT_RUN。

### 10.4 下一批实施任务（不改变生产授权语义，先补证明）

- A. 逐一确认 `bumpAuthVersion`、Outbox producer、Worker、Gateway filter 的全部调用点和事务边界；特别检查角色分配、用户数据范围保存、角色权限码变更是否在同一数据库事务中写入 authVersion + Outbox。
- B. 评估 BFF Session 是否仍在任何目标环境启用；读取部署配置和运行态证据，不根据 `@ConditionalOnProperty` 推断生产开关。
- C. 先设计 Redis generation fencing 协议和 Redis Cluster key-slot 策略，再改接口；不能以单独补偿 SADD 或简单 Lua 脚本掩盖并发撤权窗口。
- D. 对角色授权写入，明确 expectedRevision、全量目标集合校验、DB 原子提交、Outbox 可靠投影和冲突返回语义。
- E. 在本地 Runner/真实 Redis/PostgreSQL 环境补差异化竞态测试；未执行继续 NOT_RUN。

当前本轮仍未执行 Maven/JUnit、PostgreSQL、Redis、Gateway、Playwright 或本地 Runner；未创建 PR、未合并、未部署。Phase 0 继续 IN_PROGRESS，生产 ABAC PDP/PEP 仍未接入。


## 11. 2026-12-10 第四轮：Worker 与 Gateway 当前实现边界

当前 Backend main 仍为 `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`。本轮继续读取：

| 文件 | blob SHA | 已确认事实 |
|---|---|---|
| `onevue-auth/src/main/java/com/onevue/auth/outbox/AuthVersionOutboxWorker.java` | `86d6452bed4feba0cfe16527cccf631d4440c3b3` | Worker 使用 claim lease、Redis advance 成功后 ACK、失败进入 retry/dead；Bean 仅在 `onevue.auth.version.outbox.worker.enabled=true` 时启用 |
| `onevue-gateway/src/main/java/com/onevue/gateway/filter/AuthVersionFilter.java` | `f87061b4f0855650e3e42a9ed6105c17d353f9f8` | 普通 API JWT 缺 userId/authVersion 时拒绝；Redis key 缺失拒绝；Redis 故障返回 503；公开路径采用明确白名单 |
| `onevue-auth/src/main/java/com/onevue/auth/session/AuthSession.java` | `07eec90e9db6f078fa7f77c41a738de0fb0b73e5` | Session 有自身 version，但无用户级 generation/epoch |
| `onevue-auth/src/main/java/com/onevue/auth/session/RedisAuthSessionStore.java` | `9004e30efbe4b8a19a6dfc7fc9915fc1a62a472f` | BFF Redis Session 存储仅在 `onevue.auth.bff.enabled=true` 时注册 |

### 11.1 风险判断修正

- Gateway 当前 filter 的 claim 缺失、Redis key 缺失、Redis 故障路径已有 fail-closed 行为；不能继续笼统描述为“Gateway 缺少 fail-closed”。
- Outbox Worker 代码具备租约、投影后 ACK、失败重试/Dead 机制；真正未知的是目标环境开关、Worker 实际运行、DB 事件生产覆盖、Redis 投影收敛和运维告警。
- Worker 的默认属性为关闭（只有显式 true 才注册）；必须核实部署配置和运行态，不能由源码 Bean 条件推断生产启用。
- BFF Session Store 同样默认受显式配置控制；是否构成生产风险取决于目标环境是否启用。即使未启用，代码仍应保留明确的安全协议和未来启用门禁。
- 普通 JWT 的 authVersion 与 BFF Session 的 version 是不同版本域；不能用 Session.version 替代 JWT authVersion，也不能据 Gateway filter 已 fail-closed 就推断 BFF Session 已 generation-fenced。

### 11.2 当前证据状态

- Gateway 静态 fail-closed：SOURCE_CONFIRMED。
- Worker 代码具备 lease/retry/dead：SOURCE_CONFIRMED。
- Worker 在目标环境实际启用：NOT_VERIFIED。
- Outbox 生产端覆盖所有权限/角色/数据范围变更：NOT_VERIFIED。
- PostgreSQL Outbox → Redis Worker → Gateway 端到端撤权：NOT_RUN。
- BFF Session 在目标环境启用：NOT_VERIFIED。
- Session generation fencing：NOT_IMPLEMENTED。
- Redis Cluster 兼容：NOT_VERIFIED。

后续工作先补齐目标环境配置与生产端调用图，再决定是补生产者缺口还是只完善 BFF Session 协议；不重复实现已有 Gateway fail-closed 和 Worker retry/lease 能力。


## 12. 2026-12-10 第五轮：授权变更生产端覆盖与 BFF 配置核对

### 12.1 当前 Backend main 精确源码

当前基线仍为 Backend main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`。

| 文件 | blob SHA | 本轮核对结果 |
|---|---|---|
| `onevue-common/.../AuthVersionOutboxProducer.java` | `26a3c87c4d3db0090d472eba979ad958bafc563c` | 先 DB 原子递增 auth_version，再插入 Outbox；Producer 自身也使用同一 transactionManager 的 TransactionalOperator；用户 ID 去重、事件类型白名单 |
| `onevue-common/.../RoleServiceImpl.java` | `359b87de56f66cf471202054466d5901ddcdc04f` | 角色权限、角色菜单/成员授权、角色数据范围和角色成员变化路径均能看到 Outbox 记录调用；GLOBAL 角色通过 findAllUserIdsByRoleId 扩大到全部租户成员 |
| `onevue-common/.../UserServiceImpl.java` | `c427d2fd398e4ee2a3d419cf432cb2014af486fe` | bumpAuthVersion 通过 Producer 写 MFA_RESET 事件；需要继续追踪全部调用方 |
| `onevue-system/.../AdminServiceImpl.java` | `29a64b6fa72987fd4ca611b3b08226b681b1476` | 用户数据范围保存写 USER_DATA_SCOPE；用户角色分配写 USER_ROLE_ASSIGNMENT |

### 12.2 已核实的授权写路径

- `RoleServiceImpl.assignPermissions`：角色权限码变更后按 GLOBAL/TENANT 角色作用域收集成员，记录 ROLE_PERMISSION。
- `RoleServiceImpl` 菜单/授权成员变更路径：调用 `recordRoleAuthorizationMemberChanges`，为受影响用户写入 Outbox。
- `RoleServiceImpl` 角色数据范围变化：按租户收集成员，写 ROLE_DATA_SCOPE。
- `RoleServiceImpl` 角色成员关系变化：写 ROLE_MEMBERSHIP。
- `AdminServiceImpl.saveUserDataPermissions`：用户数据范围保存后写 USER_DATA_SCOPE。
- `AdminServiceImpl.assignRoles`：用户角色关系变化后写 USER_ROLE_ASSIGNMENT。
- `UserServiceImpl.bumpAuthVersion`：MFA reset 场景通过 MFA_RESET 事件写 Outbox。

注意：上述结论是本轮读取文件中可见的静态调用证据；不是“所有可能改变授权的写入口已 100% 覆盖”。下一步仍需全仓扫描直接 SQL 写表、其他 Controller/Service 入口和调用方事务注解，形成闭合清单。

### 12.3 当前已有测试资产（此前报告容易低估）

当前 main 已存在：
- `AuthVersionOutboxProducerTest`：空用户、非法事件、非法 userId、空 aggregateKey 参数边界。
- `RoleServiceAuthVersionOutboxPostgresIT`：真实 PostgreSQL 测试角色权限变更与 auth_version/Outbox 同事务提交；Outbox 插入失败时验证角色权限和 auth_version 一起回滚。
- `AuthVersionOutboxWorkerRedisPostgresIT`：真实 PostgreSQL + Redis，验证 Redis 投影成功而 ACK 故障时进入 RETRY，第二轮幂等投影后 DELIVERED。
- `RedisAuthSessionStoreIT`：双实例共享 Redis、并发撤销幂等、Redis 不可用 fail-closed、故障后恢复重试收敛。

这些测试源码存在不等于本轮已执行；当前执行状态仍 NOT_RUN。后续优先补缺失的竞态场景，而不是重复造已有的 Producer/Worker happy-path 测试。

### 12.4 BFF 默认配置发现不一致

- Auth `application.yml` blob `1b713006e48d98357eb84217499831bae464b809`：`ONEVUE_AUTH_BFF_ENABLED` 默认 false；BffSessionService 与 RedisAuthSessionStore 均依赖该属性为 true 才注册。
- Gateway `application.yml` blob `4212e7333e7336e6864b59a7eeec43289906e0c9`：`ONEVUE_AUTH_BFF_ENABLED` 默认 true。
- Auth `application-local.yml` blob `ebbd3c781289d93b30c7ea03a1dbc96f0a194823`：BFF 仍由同一环境变量控制，默认 false。

这是配置默认值不一致，不代表生产运行态已经错误；Nacos、Compose、环境变量可能覆盖。必须核对目标环境实际生效配置、Auth 与 Gateway 是否使用同一开关值。该项提升为 P0 配置核验，未核实前不能宣称 BFF Session 路径在目标环境已正确启用。

### 12.5 Session 撤销调用路径补充

- `AdminServiceImpl.deleteUser` 当前在删除 DB 记录前调用远程 `sessionRevoker.revokeAll`，该方法未见本方法级 `@Transactional`；其行为是撤销成功后才继续删除。删除后续失败会造成会话已撤销但用户记录仍存在，属于可用性/一致性问题，不是撤权失效。
- `AdminServiceImpl.assignRolePermissions` 调用 RoleService 完成权限写入（RoleService 自身事务）后，再逐用户调用远程 Session revoke。若远程调用失败，权限变更可能已经提交而 API 返回失败；authVersion Outbox 是异步撤权兜底，但必须验证 Worker 运行态和投影时延。
- 不应把远程 Session revoke 移入 DB 事务。应评估返回“授权已提交、会话撤销待处理”的明确状态，并用持久化任务/Outbox 进行幂等补偿；先核对现有 authVersion Outbox 是否足以覆盖 JWT，BFF Session 还需单独 generation/revocation 语义。

### 12.6 本轮优先实施清单

1. 配置核验：确认 Auth/Gateway 的 BFF 开关在 Nacos/Compose/运行态是否一致。
2. 写入口盘点：全仓扫描 `onevue_role_permission`、`onevue_user_role`、用户数据范围表的直接写入 SQL，映射所有调用方与 Outbox 事件。
3. 事务核验：逐一确认调用 Outbox 的外层 Service 是否使用同一个 R2DBC transactionManager，不能只看 Producer 内部 operator。
4. 测试补缺：Session save 与 deleteAllByUserId 并发交错、刷新旧快照与 revoke 交错、BFF 多实例 generation fence；使用真实 Redis，并覆盖 Cluster slot 约束。
5. 执行证据：复用上述现有 IT，增加缺失测试后在本地 Runner 实际执行；不重复创建 Producer/Worker 已有的基础测试。


## 13. 2026-12-10 第六轮：用户停用缺少 USER_STATUS Outbox（P0）

### 13.1 关键缺口已由调用链确认

Backend main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`：

- `onevue-system/.../AdminServiceImpl.java` blob `29a64b6fa72987fd4ca611b3b08226b681b1476`，`updateUser`（约 1331 行）直接 UPDATE `onevue_user.status`。
- 用户停用时先调用 `sessionRevoker.revokeAll(id)`，随后才执行 DB 更新。
- 该方法当前未看到 `authVersionOutboxProducer.recordUserChanges(..., "USER_STATUS", ...)`。
- `AuthVersionOutboxProducer.java` blob `26a3c87c4d3db0090d472eba979ad958bafc563c` 已将 `USER_STATUS` 纳入 EVENT_TYPES 白名单。
- `AuthVersionFilter.java` blob `f87061b4f0855650e3e42a9ed6105c17d353f9f8` 普通 API JWT 的放行判断是 JWT `authVersion` 与 Redis `onevue:auth:user:auth-version:{userId}` 完全相等；该 Filter 不直接查询用户 status。
- 因此，用户 status 更新若没有同步递增 DB auth_version 并写 Outbox，单靠 BFF Session revoke 不能证明普通 JWT 被撤销。若用户的旧 JWT 仍在有效期且 Redis 投影版本未变化，该 Filter 本身没有 status 检查可补上此缺口。

### 13.2 优先级与边界

该项定为 P0：所有会停用/启用用户的写入口都必须触发 `USER_STATUS` 认证版本事件。重点核对：
- `AdminServiceImpl.updateUser`；
- `AdminServiceImpl.updateUserStatus`（委托 updateUser）；
- 用户导入/批量更新是否存在直接修改 `onevue_user.status` 的路径；
- 其他用户管理、运维、脚本写入口。

当前 updateUser 还存在外部 Session revoke 在数据库写入前执行的问题。修复不能简单把远程调用放进数据库事务，也不能只在现有链路末尾调用 Producer 而不保证状态更新与版本递增/Outbox 原子提交。

### 13.3 推荐修复协议

1. 把用户状态更新、auth_version 递增、USER_STATUS Outbox 插入放在同一个 PostgreSQL Reactive transactionManager 事务中。
2. 数据库事务提交后，再执行 BFF Session revoke；远程撤销必须具备持久化重试/幂等状态，不能让 API 把已提交的用户停用误报成整体失败。
3. 认证版本 Worker 推进 Redis 后，Gateway AuthVersionFilter 自动拒绝旧 JWT；验证 Redis 故障仍 fail-closed。
4. 对启用用户同样递增 auth_version，防止旧会话或旧快照在状态切换后被意外复用。
5. 对导入、批量、脚本路径做统一 service 边界；禁止直接 SQL 绕过状态事件。

### 13.4 必须补充的测试

- 停用用户时 DB status、auth_version、Outbox 三者原子提交；Outbox 插入失败则三者全部回滚。
- 启用用户也递增版本并产生 USER_STATUS。
- 使用真实 PostgreSQL + Redis + Gateway：旧 JWT 在状态变更后被拒绝；Outbox 投影前后的时序边界有明确预期。
- Worker 延迟、失败、重试、死信时延迟上限与告警可观测。
- BFF Session revoke 在 DB 提交后失败时，状态仍为已停用且存在持久化补偿任务。
- 所有用户状态写入路径静态扫描与测试覆盖清单闭合。

本轮未修改 Backend 产品代码；未执行本地 Runner/PG/Redis 测试，状态 NOT_RUN。该风险由源码和 Gateway 过滤器逻辑共同确认，不是运行态复现。


### 13.5 BFF 配置核验进一步收敛到已提交开发配置

本轮继续核对 Nacos 文件：
- `doc/nacos/onevue-auth-dev.yaml` blob `ef33ed2cdd8ad8dd20380373c76dd926957bac46`：仅设置 Auth 端口和 key 配置，没有设置 `onevue.auth.bff.enabled`。
- `doc/nacos/onevue-gateway-dev.yaml` blob `d2f809310afe5b06d3b72a108cb89180770a0e45`：明确设置 `onevue.auth.bff.enabled: ${ONEVUE_AUTH_BFF_ENABLED:true}`。
- Auth `application.yml` 默认 `ONEVUE_AUTH_BFF_ENABLED:false`；Auth `application-dev.yml` 未覆盖该配置。

因此，按当前仓库提交的开发配置文件推导，Gateway 开发配置默认启用 BFF，而 Auth 侧没有对应 Nacos 覆盖且 application 默认关闭；除非部署环境通过环境变量/额外配置显式覆盖，否则存在 Auth Bean 未注册、Gateway 仍走 BFF 路由的配置不一致风险。此为配置文件静态推导，不是运行态实测；运行态仍 NOT_VERIFIED。应将同一开关显式写入 Auth/Gateway 对应环境配置，并加启动健康检查/配置一致性告警。

### 13.6 Worker 配置证据

`AuthVersionOutboxSchedulingConfiguration` 和 `AuthVersionOutboxWorker` 均仅在 `onevue.auth.version.outbox.worker.enabled=true` 时注册。当前已检查的 `doc/nacos/onevue-auth-dev.yaml` 与 Auth `application-dev.yml` 均未看到该属性。故仓库这两份开发配置不能证明 Worker 已启用；若没有其他环境变量或外部配置，条件 Bean 默认不注册。实际进程是否运行仍需运行态核验。


### 13.7 状态写入口与事务边界继续核对（重要修正）

本轮复读完整 `AdminServiceImpl`，补充精确结论：

- `updateUser(Long, UserSaveRequest)` 是当前已定位的用户状态变更主入口：SQL 直接更新 `onevue_user.status`。
- `updateUserStatus(Long, Integer)` 不自行写 SQL，而是构造请求后委托 `updateUser`，因此同样落入该缺口。
- `importUsers` 通过 `createUser` 创建新用户，不是更新既有用户状态的批量入口；新用户初始状态为 0/1，不存在撤销其历史 JWT 的场景。后续仍需核对其他仓库/脚本。
- `updateUserProfile` 也 UPDATE `onevue_user`，但只更新扩展资料列，不改 status/auth_version。
- 在 `AdminServiceImpl` 类声明和 `updateUser` 方法上均未看到 `@Transactional`；因此当前用户状态 UPDATE、员工资料更新、用户扩展资料更新不是由本方法声明为一个原子事务。不能把 Producer 自己的 TransactionalOperator 误认为能自动把之前已执行的状态 UPDATE 纳入同一事务。
- 当前 `updateUser` 先远程 `sessionRevoker.revokeAll`，再执行 status UPDATE；远程副作用在数据库写入前发生。
- 当前 `updateUserStatus` 的调用链已确认是 `AdminServiceImpl.updateUserStatus -> AdminServiceImpl.updateUser`。
- 现有 `AdminServicePermissionRevocationTest` 只覆盖角色权限变更的 Session revoke，不覆盖用户停用、auth_version 递增、USER_STATUS Outbox 或数据库回滚；未发现专门的 AdminService 用户状态撤权测试。

### 13.8 不能采用的“快速修复”

以下改法不合格：
1. 仅在现有 `updateUser` 最后追加 `recordUserChanges(USER_STATUS)`：若没有统一外层事务，status 与 auth_version/Outbox 仍可能分别提交。
2. 直接给整个 `updateUser` 加 `@Transactional` 并保留远程 `sessionRevoker.revokeAll`：会把远程网络副作用放入数据库事务，违反外部副作用与 DB 事务隔离要求。
3. 只保留 Session revoke、不写 JWT authVersion Outbox：Gateway 当前 Filter 仅比较 JWT claim 与 Redis authVersion，不读取用户 status。
4. 把新用户导入时 status=0 当作旧用户撤权路径：这是创建新主体，不等价于既有主体停用。

### 13.9 推荐落地拆分

- 抽出独立的用户状态变更应用服务/事务边界：在一个 PostgreSQL transactionManager 事务内完成状态 UPDATE、auth_version 递增、USER_STATUS Outbox 插入；只在状态值实际变化时写事件。
- 在 DB 提交后安排 BFF Session revoke 的持久化任务；需要设计独立 Session-revoke Outbox/任务表、worker lease、重试、幂等、DLQ/告警，不得仅用内存回调或 Reactor doOnSuccess 充当持久化保证。
- 如果先实施 JWT 版本事件、Session revoke 持久化任务尚未完成，必须把两者状态分开并显式标记残余风险，不能宣称“所有会话均已撤销”。
- 保持接口向后兼容；给 `updateUser`、`updateUserStatus`、用户导入新增主体路径分别补调用位置注释。
- 先增加单测/真实 PostgreSQL IT，再实现；测试至少验证 status/auth_version/Outbox 原子回滚、状态不变不重复事件、启用/停用均递增版本、Session revoke 任务提交后可重试。


### 13.10 Session revoke 当前只是同步 HTTP 调用，未发现持久化补偿设施

本轮读取：
- `onevue-system/.../AuthSessionRevoker.java` blob（当前 main 源码）：调用 Auth 内部 DELETE `/internal/session/user/{userId}`，3 秒 timeout，失败映射 `ADMIN-SESSION-REVOKE-FAILED`。
- `SessionRevoker.java`：只有 `revokeAll(Long)` 抽象和 noop 测试实现。
- 全仓 main tree 按 Session revoke/outbox/worker 相关文件名检索，只发现上述同步客户端/接口/测试，没有发现独立 Session-revoke Outbox、任务表或 worker 文件。此为路径/命名检索结论，不等价于全仓语义扫描完全证明不存在。
- 现有 AuthVersion Outbox 负责 JWT authVersion Redis 投影，不等价于 BFF Session 逐个删除/用户级 generation fencing；不能把它当作 Session revoke 任务队列。

因此，用户停用的当前语义是：同步调用 Auth，成功后再改数据库；Auth 超时/失败则阻止停用。它具有 fail-closed 特征，但有“Session 已撤销、后续 DB 更新失败”的反向不一致风险，也没有提交后失败的持久化重试能力。后续需明确区分 JWT authVersion 撤销与 BFF Session 撤销两条链路。


### 13.11 响应式事务管理器与现有 Producer 可复用性已核实

当前 Backend main `c2a1a22b22fa35e1ba4566c969fbdb8f02a28fde`：
- `R2dbcMultiDataSourceConfig` blob `785e80ff839d775dc88546524eb87b928c488253` 注册主 `ReactiveTransactionManager` Bean：`transactionManager -> R2dbcTransactionManager(routingConnectionFactory)`；`DatabaseClient` 也基于同一 `routingConnectionFactory`。
- `AuthVersionOutboxProducer` blob `26a3c87c4d3db0090d472eba979ad958bafc563c` 通过 `@Qualifier("transactionManager")` 注入同一响应式事务管理器，并使用 `TransactionalOperator`。
- Producer 的事件类型白名单已包含 `USER_STATUS`；它会逐用户 DB 原子递增 auth_version 并插入 V290 Outbox。
- 因此新增状态变更事务服务应显式使用同一响应式 `transactionManager`，在事务 publisher 内完成 status UPDATE 后调用现有 Producer；相同管理器的 REQUIRED 事务传播应参与同一事务。必须用 PostgreSQL IT 验证实际回滚，不可仅凭代码推定 PASS。
- `AdminServiceImpl.updateUser` 当前没有方法级事务注解；类级没有注解。该类其他方法上的注解不能推导到 updateUser。
- 不要将同步 `AuthSessionRevoker` 包在事务 publisher 内。事务应只写入持久化 Session revoke intent；事务完成后由 worker 执行 HTTP 调用。

### 13.12 Auth 开发 Nacos 配置缺省已修正（静态提交）

Backend main 上的 `doc/nacos/onevue-auth-dev.yaml` 已新增：
- `onevue.auth.bff.enabled: ${ONEVUE_AUTH_BFF_ENABLED:true}`，与 Gateway dev Nacos 相同环境变量/默认值。
- `onevue.auth.version.outbox.worker.enabled: ${ONEVUE_AUTH_VERSION_OUTBOX_WORKER_ENABLED:true}`，明确开发环境启用认证版本 Outbox Worker。

提交：`6603c346ba8dd3b1f282d8a2dcff3d309d06327f`。

这是仓库配置静态修正，不代表 Nacos 服务器已发布/刷新，也不代表 Auth 实例 Bean 已注册或 Worker 正在运行。部署与运行态仍为 `NOT_VERIFIED`。环境变量显式设置为 false 时仍可关闭。


### 13.13 BFF Session 全量撤销存在并发创建窗口，必须先做 generation fencing

本轮静态读取当前 main：
- `RedisAuthSessionStore.save`：依次执行 Session key `SET`、用户索引 `SADD`、索引 `EXPIRE`，不是单条原子操作。
- `deleteAllByUserId`：先读取用户索引 `members`，逐个删除 Session key 并发布撤销 tombstone/PubSub，最后删除用户索引 key。
- `AuthSession` record 的 `version` 是 Session 自身版本；没有独立 user-level auth/session generation 字段。
- `AuthSessionStore` 接口没有 fenced create、generation compare-and-set 或 refresh CAS 契约。

由上述读写顺序可构造并发窗口：撤销操作读取完 members 后，新的 Session 执行 SET/SADD；撤销操作随后删除用户索引 key。新 Session key 可能仍存在但已脱离 user index，后续全量撤销无法从该索引发现它。该结论是源码并发顺序推导，尚未通过并发集成测试复现。

因此，仅增加 Session-revoke Outbox/Worker 并调用现有 `deleteAllByUserId` 仍不足以证明强撤销。必须同时实现 user-level generation fencing：
1. 每个用户维护单调递增的 session generation（权威源及 Redis 投影策略必须明确）。
2. Session 创建/刷新必须原子验证提交时 generation；generation 已变化则拒绝写入。
3. 撤销先推进 generation，再清理旧 generation Session；清理可重试，安全性不依赖一次性扫描完整。
4. Session 读取也必须校验 Session generation 与当前用户 generation 一致。
5. generation 更新与用户状态/auth_version 事务之间要定义一致性和恢复机制，不能把 session.version 当成 user generation。
6. PG+Redis 双实例并发 IT：覆盖 revoke 与 save 交错、索引过期/丢失、worker 重启、Redis 超时、旧 generation refresh。

**修正此前的实施优先级**：先确定 generation fencing 契约和可测试实现，再加 Session-revoke worker；不能先上线一个仅重放现有 deleteAll 的队列并宣称强撤权。


### 13.14 BFF Session generation fencing 已形成独立产品分支（待验证）

Backend 独立分支：`feat/bff-session-generation-fencing-20261210`，从 Backend main `6603c346ba8dd3b1f282d8a2dcff3d309d06327f` 创建；当前实现覆盖：

- `AuthSession.sessionGeneration`：新增用户级 generation 字段；原构造签名保留兼容，新建 Session 用 `-1` 表示由 Redis 原子分配；常规 copy/touch/refresh/rotation 必须保留已绑定 generation。
- `RedisAuthSessionStore.save`：Lua 原子检查 expected generation、写 Session、写 Session metadata、更新用户索引。旧 generation 更新返回冲突，不允许撤销前已读取的请求复活 Session。
- `find`：Lua 原子读取 Session 并比较 Session metadata 的 userId/generation 与用户当前 generation；旧版无 metadata 的会话 fail-closed 并触发 WebSocket tombstone。
- `deleteAllByUserId`：Lua 原子 INCR 用户 generation、删除索引中的正式/ Pending MFA Session、写 tombstone 并发布撤销事件；新 Session 只能在撤销线性化点之后以新 generation 创建。
- `findAll`：改为扫描 key 后逐条走 generation 校验，避免在线会话查询绕过 fencing。
- `BffSessionService.refreshAuthorizationSnapshot` 保留 generation；MFA recovery 是唯一显式使用 `forNewSessionGeneration()` 的重签路径，先全量撤销，再通过外部身份认证重新签发当前恢复会话。

新增/调整测试资产：
- Redis 单测覆盖代次绑定、旧代次保存拒绝、Redis 故障、原子读取返回 generation、copy 方法保留 generation。
- Redis 双实例 IT 覆盖旧代次刷新拒绝、并发 save/revoke 不产生可读孤儿 Session、Pending MFA Session 撤销、旧格式无 metadata fail-closed。

**风险/部署影响**：旧版本 Redis Session 没有 generation metadata，部署此实现后会按 fail-closed 失效，用户需要重新登录；上线前必须公告并验证登录恢复。Generation TTL 9 天，Session TTL 上限当前 7 天，后续若调整 Session TTL 必须同步修改该约束。Redis Lua 多 key 原子性要求部署 Redis 拓扑支持这些 key 同脚本执行；若使用 Redis Cluster，必须补 hash-tag 同槽设计或证明当前 Redis 非 Cluster。

**当前证据状态**：以上为分支源码静态实现；Maven 单测/真实 Redis 双实例 IT 均 `NOT_RUN`，Lua 实际执行、Redis Cluster 兼容性、并发测试结果均 `NOT_VERIFIED`。分支未创建 PR、未合并、未部署。必须先执行本地 Runner 并修复结果，再决定是否进入验收。


### 13.15 Redis Cluster 同槽实现与 generation key 丢失防复活修正

在静态复核框架 Redis 配置后确认：ReactiveRedisConfiguration 明确支持 standalone、sentinel、cluster 三种模式。因此不能让 generation Lua 脚本默认跨 slot。Backend feature 分支已进一步调整：

- Session、Session metadata、user generation、user index key 均使用相同的 userId hash tag（例如 `{42}`），SAVE/FIND Lua 的显式 KEYS 同槽。
- REVOKE Lua 只接收 user index 和 user generation 两个显式同槽 KEYS；原子推进 generation、读取/删除旧索引并发布 Pub/Sub，返回旧 Session IDs。之后由 Java 对每个 Session key、metadata、owner mapping、tombstone 做单 key命令，避免 Lua 从 ARGV 动态构造 Redis Cluster key。
- Session owner mapping（sessionId→userId）与 WebSocket tombstone 是独立单 key 命令，不进入跨槽 Lua。
- WsTicketService 的一次性票据 Lua 现在只访问 ticket key；消费后再独立校验 user-tagged Session key、session generation、user generation。ReactiveWsHandler 在连接注册前后以及周期对账时同样校验 generation。
- generation key 丢失时不能默认回退为 0：FIND/WS 检查一律 fail-closed；新登录在 user generation key 缺失时用新的正随机 epoch 初始化，避免旧 Session generation 0 在 key 被 eviction 后复活。连续存续期间 revoke 使用 INCR；epoch key 缺失时旧 Session 全部失效，后续新登录建立新 epoch。

新增 IT：模拟删除 user generation key 后新登录必须建立不同 epoch，旧 Session 不得复活；新增单测检查同用户 Lua keys 均包含相同 hash tag。

**当前状态**：以上仅为源码和测试静态修改。真实 Redis Cluster Lua 执行、集群节点 SCAN/findAll、故障/eviction 实测仍 `NOT_RUN/NOT_VERIFIED`；本地 Maven 与 standalone Redis IT 也未执行。不能把“静态同槽设计”写成 Cluster 运行验收 PASS。


补充 generation 丢失场景：不仅新登录，在执行全量撤销时若发现 user generation key 缺失，也必须先 SET 一个新的随机正 epoch，再进行后续清理；不得对缺失 key 直接 INCR 得到 1，否则旧 Session generation=1 可能在 key eviction 后重新匹配。分支已增加“generation 与 user index 同时丢失后 revoke 仍不复活旧 Session”的真实 Redis IT，状态仍 NOT_RUN。


### 13.16 generation fencing 分支复核：新登录请求缺少“开始时 generation”栅栏（P0 待修）

复核 Backend 分支 `feat/bff-session-generation-fencing-20261210` 当前代码（分支 HEAD `eb997d2405ab288e0e15b4fcb2b20025876cf94e`，相对 main `6603c346ba8dd3b1f282d8a2dcff3d309d06327f`：ahead 50、behind 0）：

- `RedisAuthSessionStore.SAVE_SCRIPT` 对 `sessionGeneration=-1` 的新 Session 不要求调用方提供预期 generation；若用户 generation key 不存在则用本次随机值初始化，若已存在则直接绑定当前值。
- `save` 的 owner mapping 在 SAVE Lua 之前单独写入；Session 与 generation/index 的 Lua 原子性并未覆盖 owner mapping。
- `REVOKE_ALL_SCRIPT` 在 generation key 已存在时 INCR；不存在时设置新的随机 epoch，再清除 user index。
- 因而“已通过外部身份认证、但尚未执行 SAVE Lua”的旧登录请求若与 revoke 交错：revoke 先推进/初始化 generation，随后旧请求以 `-1` 执行 SAVE，仍会自动绑定 revoke 后的新 generation 并成功创建 Session。该行为没有区分 revoke 前已开始的登录与 revoke 后新发起的登录。当前测试描述的旧 generation refresh 不能覆盖这个无 expected-generation 的新建会话窗口。
- 这是根据当前脚本参数与调用顺序得到的静态并发推导，尚未运行复现；标记 `NOT_VERIFIED`，不能据此声称已发生运行态攻击。

修复要求：
1. 新登录/外部登录流程在开始身份认证或进入可撤权流程前，读取并持有用户当前 generation（不存在时通过原子初始化接口取得 epoch）；将该 expected generation 贯穿认证、MFA、签发与保存。
2. 新建 Session 的 SAVE 必须要求 expected generation 非空且与当前 generation 相等；不得使用无条件“取当前值”的 `-1` 路径绕过 revoke fencing。若产品确需撤销后重新签发，必须是显式、经过重新身份认证的流程，并明确授权语义。
3. revoke 与 login 交错测试：登录先 capture G、revoke 推进到 G+1、旧登录再 SAVE 必须拒绝；revoke 完成后新登录 capture G+1 才能成功。覆盖 generation key 初始不存在和 key eviction 后重建两种情形。
4. owner mapping 应避免在 fencing 决策前覆盖已存在映射；建议在 Lua 原子校验后建立，或增加不会覆盖既有 owner 的条件写与补偿清理。测试同 sessionId 跨 userId 冲突和 SAVE 被拒绝后的 owner 残留。
5. 修复后补充调用位置注释：登录入口、外部登录、MFA 完成/恢复、刷新与 session save 的真实调用链。不得臆测调用方。

当前分支虽已具备 generation 字段、Lua save/find/revoke、Redis Cluster hash-tag 和 eviction 处理，但本节发现的 in-flight login gap 是进入验收前必须解决的 P0；本地 Runner、真实 Redis standalone/Cluster 测试仍按准确 SHA 记录，未执行不得标 PASS。


### 13.17 generation capture 必须前移到身份认证之前，不能在 BFF 登录服务中事后补读（P0）

进一步核查 feature 分支 `BffSessionService`：
- `login(LoginRequest,...)` 当前调用链为 `guardLogin → doLogin → authService.authenticate(username,password,tenantId) → authVersionStore.set → MFA → generateToken → sessionStore.save`。
- `doLogin` 只有在 `authService.authenticate` 成功返回 `AuthContext` 后才获得 `userId`。若此时才调用 generation capture，密码校验/MFA前置认证已经发生，不能判断这次认证是否在 revoke 之前开始。
- `loginExternal(AuthContext,...)` 接收的是“已完成外部身份校验”的上下文；若在该方法内才 capture，也不能覆盖外部 IdP 认证已经开始、但尚未回调 BFF 的时间窗口。

因此 13.16 中“认证开始前 capture generation”必须明确为跨层协议，而不是在 `doLogin` 中简单插入 Redis 读取：

1. 增加服务端内部的 LoginAttemptFence（不可由客户端自行指定 userId/generation），在凭据校验前通过用户名+租户的只读身份解析，或外部 IdP subject→本地 userId 映射，取得稳定 userId；再原子 capture 当前 generation。外部响应仍统一返回泛化认证失败，不能通过错误码泄露账号存在性。
2. Fence 必须绑定登录尝试、用户、认证渠道、签发时间/短 TTL 和 expectedGeneration；认证成功后只能由服务端把同一 Fence 传到最终 SAVE，不能重新 capture 或自动升级到新 generation。
3. revoke 与认证并发的线性化语义必须明确：capture 在 revoke 前则最终 SAVE 拒绝；capture 在 revoke 后且重新完成认证才允许 SAVE。不得仅以“认证完成时间”或 SAVE 执行时间代替登录开始时的栅栏。
4. 外部登录要把 Fence 建立在发起 IdP 跳转/开始验证之前，并与一次性 state/nonce 绑定；回调时验证 state、用户映射与 Fence，禁止回调时重新 capture。
5. MFA Pending→Full、恢复码恢复等“同一次认证的阶段转换”沿用原 Fence；只有明确完成新的独立身份验证并满足策略的流程才允许获取新 Fence。逐一核对 `confirmMfaEnrollmentRotate`、`verifyMfaRotate`、`verifyMfaSession`、`recoverMfa` 和 admin reset，不得用 `-1` sentinel 隐式绕过。
6. owner mapping 当前在 SAVE Lua 前通过普通 SET 写入。需采用不覆盖既有 owner 的条件写（如 SET NX 后校验同 user），并在 SAVE 被拒绝时以 compare-and-delete 清理本次新建映射；同 sessionId 跨 userId 必须拒绝。由于 Redis Cluster key 不同槽，不能假设 owner key 与 user session key 可由同一 Lua 原子操作。
7. 新增可控并发测试：在身份解析/Fence capture、密码校验、MFA、token生成、SAVE 各阶段注入闸门；分别在每个阶段触发 revoke，验证旧尝试都不能在新 generation 创建会话。外部 IdP state/nonce、MFA rotation 也必须覆盖。

本轮仅完成调用链静态复核和契约补充，尚未修改 Backend 产品代码；测试 `NOT_RUN`，真实并发行为 `NOT_VERIFIED`。不要把在 `doLogin` 认证后 capture 的实现当成修复。


#### 13.17.1 已核实的登录调用位置（Backend feature 分支静态调用链）

以下是当前源码真实调用点，后续接口 JavaDoc/Swagger 注释必须写在方法注释或注解上方，注明这些调用位置；如重构调用链，需同步更新：

- 密码 BFF 登录：`BffSessionController.login`（`POST /auth/session/login`）→ `BffSessionService.login` → `doLogin` → `AuthService.authenticate` → `AuthSessionStore.save`。
- 微信 OAuth：`WeChatOAuthController.authorize`（`GET /auth/wechat/authorize`）创建 state/跳转；`WeChatOAuthController.callback`（`GET /auth/wechat/callback`）通过 `WeChatBindingRepository.findUserId` 映射本地 userId，再 `AuthService.authenticateExternal` → `BffSessionService.loginExternal`。Fence 应在 authorize/state 创建阶段绑定外部登录尝试；callback 只验证并消费原 Fence。
- 支付宝 OAuth：`AlipayOAuthController.authorize`（`GET /auth/oauth2/alipay/authorize`）发起授权；`AlipayOAuthController.callback`（`GET /auth/oauth2/alipay/callback`）映射 provider userId → local userId，再 authenticateExternal → loginExternal。Fence 应绑定 authorize 阶段 state，callback 不得重 capture。
- CAS：`CasLoginController.login`（`GET /auth/cas/login`）生成 state 并跳转；`CasLoginController.callback`（`GET /auth/cas/callback`）校验 state/ticket、通过 `UserService.findByUsername` 取得本地 userId，再 authenticateExternal → loginExternal。Fence 应在 login 发起阶段创建并与 state cookie 绑定；callback 只验证原 Fence。
- 旧 Bearer 登录：`AuthController.login`（`POST /auth/login`）是过渡端点，认证成功后直接签发 JWT，不走 BFF SessionStore；其撤权由 JWT authVersion 链路保障，不能将 BFF sessionGeneration 当作替代。
- OAuth callback 当前先交换外部 code/ticket，再做本地账号映射；若 authorize 时还不能得到本地 userId，需要使用服务端一次性待决 fence/state：回调拿到 provider subject 并映射 userId 后，在调用本地 authenticateExternal 之前 capture generation，并将 capture 与 state 的创建时刻/撤销策略明确关联。此方案无法简单保证“撤销前已发起 OAuth 授权”的旧流程被撤销，必须定义该场景的安全语义（例如 authorize 记录全局登录发起序号/待决attempt，并在回调时对用户撤权事件进行判定）；不能假称 callback 后 capture 等同 authorize 前 capture。


### 13.18 generation 分支当前实现与测试资产的进一步缺口（P0）

以 Backend feature branch HEAD `eb997d2405ab288e0e15b4fcb2b20025876cf94e` 静态读取 `RedisAuthSessionStore` 与 `RedisAuthSessionStoreIT`：

1. `SAVE_SCRIPT` 仍接受 `ARGV[3] == '-1'`，代表新登录不提供 expected generation；脚本会在执行时取当前 generation 或随机初始化。这与 13.16/13.17 的登录开始栅栏要求冲突，当前生产 API 契约尚未实现 expectedGeneration。
2. `save` 在执行 Lua 前通过普通 `SET sessionOwnerKey` 写 owner mapping，未使用 NX/条件校验；同 sessionId 跨 userId 可以先覆盖 owner，再由 user-specific SAVE Lua 操作另一组 key。SAVE 被拒绝时也没有 compare-and-delete 回滚本次 owner 写入。该问题是源码直接可见的写入顺序/命令语义，不依赖并发假设。
3. `concurrentSaveAndRevokeNeverLeavesReadableOrphanSession` 仅循环 40 次并发调度 save/revoke，随后只在 Session 仍可读时检查索引成员；没有阶段闸门、没有捕获 G 的旧登录尝试、没有确定性证明 revoke 与 save 的线性化次序。测试名称不能替代 in-flight login fencing 验收。
4. 当前 `RedisAuthSessionStoreIT` 使用 `RedisStandaloneConfiguration`，只覆盖 Redis standalone 双实例，不覆盖 Redis Cluster slot/脚本部署行为。
5. compare main...feature：ahead 50 / behind 0，变更文件 13 个；差异同时包含 AI Chat WebSocket tenant context、BFF WebSocket ticket 与 Session generation，属于混合范围。当前没有找到该分支关联 PR；不得整体合并。需按功能拆分提交/新分支，仅提取 generation 相关文件和经核验的必要依赖。
6. 查询该 HEAD 的 push workflow runs 返回空列表；这不是测试失败，也不是通过证据，只表示当前未检索到对应 push workflow run。Maven、Redis standalone/Cluster 测试仍 NOT_RUN。

下一步必须先修改契约/API和可确定性测试，再实现代码：
- `save(session, expectedGeneration)` 或不可伪造 LoginAttemptFence 参数；禁止 sentinel -1。
- owner mapping 采用 SET NX；若已存在，只允许相同 userId 继续，否则拒绝；失败回滚必须 compare-and-delete，避免删除并发写入的其他 owner。
- 跨 Redis Cluster slot 的 owner mapping 不应假设可与 session/user generation Lua 原子化；定义独立 owner-key 所有权协议及 crash recovery。
- 增加确定性 latch 测试：capture G 后暂停；revoke 推进 G+1；恢复旧 SAVE(G) 必须拒绝；新 capture G+1 + 独立认证才允许成功。对 owner 冲突、SAVE 拒绝、进程中断、owner TTL 到期分别测试。
- Redis Cluster 测试需使用实际 Cluster 测试环境，不能用 standalone 测试替代。

本节为静态源码/测试审阅；未运行测试，未修改 Backend 产品代码。


### 13.19 BffSessionService 与 AuthSession 默认构造器确认 -1 是真实业务路径（P0）

继续读取 Backend feature branch `feat/bff-session-generation-fencing-20261210`：

- `AuthSession` 的兼容构造器（22参数）明确把 `sessionGeneration` 设为 `-1L`，注释写明“新建会话使用 -1 表示由 Redis 原子分配 generation”。
- `BffSessionService.newSession` 使用该构造器；`doLogin` 与 `loginExternal` 最终都调用 `sessionStore.save(session)`，没有 expectedGeneration 参数。
- 密码登录顺序为 `AuthService.authenticate` → `AuthVersionStore.set`（仅 JWT authVersion Redis 单调投影）→ MFA state → JWT签发 → newSession → save。authVersionStore 不是 BFF sessionGeneration 捕获，不能代替 LoginAttemptFence。
- 外部登录 `loginExternal(AuthContext,...)` 接收已经完成外部身份校验的上下文；其中再读取 generation 不能代表 OAuth authorize 发起时的 generation。
- MFA Pending→Full 的 verify/confirm/rotate 路径先校验当前 Session，再做 MFA 校验、刷新授权快照、签发 JWT，最后 save 新 Session；其 generation 应从原 Session 的已验证 generation 派生，不能变成 -1 或重新自动绑定当前值。
- `recoverMfa` 消耗恢复码后执行 `deleteAllByUserId`，再调用 `session.forNewSessionGeneration()` 创建恢复态 Session。该路径是明确的“撤销后重新建立当前恢复会话”业务例外，但仍需把恢复码消费、generation推进和新会话创建设计成不可被并发撤销绕过的有序协议；不能将通用 -1 作为其替代。
- `refresh` 从 `sessionStore.find` 读取现有 Session，再将同一 Session 保存；必须保留原 expectedGeneration。
- 当前 `AuthSessionStore.save(AuthSession)` 接口无法表达“本次登录开始时捕获的 generation”与“已存在 Session 的原 generation”两种不同授权来源。

实施约束：
1. 移除默认构造器对 -1 的语义授权；不能保留兼容构造器静默生成未栅栏 Session。
2. 引入不可由客户端构造的服务端 LoginAttemptFence/SessionGenerationFence，至少包含 userId、generation、attemptId、channel、issuedAt/expiry，并在服务端校验来源与单次/生命周期。
3. 密码登录需在密码校验前完成 username+tenant 的服务端身份解析并 capture generation；认证错误仍统一返回，不能泄露账号是否存在。
4. OAuth authorize 阶段需使用待决 state fence；callback映射本地 userId 后按明确定义的跨阶段撤权策略消费原 fence，不可在 callback 重捕获后宣称覆盖整个授权流程。
5. MFA验证/升级/刷新沿用现有 Session generation；恢复码流程单独定义原子/幂等恢复协议。
6. 所有 save 调用必须显式携带 expectedGeneration/fence；普通登录、外部登录、MFA、恢复、refresh 分别覆盖测试。

本节为源码静态读取，未执行测试，未修改 Backend 产品代码。


### 13.20 BffSessionService 七处保存调用与 owner 写入副作用审计（P0）

对 feature branch `feat/bff-session-generation-fencing-20261210` 的 `BffSessionService` 全文件逐项枚举，确认以下保存路径：

| 源码位置 | 业务路径 | 代次语义要求 |
|---|---|---|
| doLogin 160-161 | 密码登录 | 登录尝试开始时捕获的 fence |
| loginExternal 184-185 | OAuth/CAS 外部登录 | authorize/state 待决 fence + callback身份绑定策略 |
| confirmMfaEnrollmentRotate 252 | MFA绑定后轮换新 Session ID | 继承原 Session generation |
| verifyMfaRotate 280 | Pending→Full轮换 | 继承原 Session generation |
| verifyMfaSession 310 | MFA验证升级原 Session | 继承原 Session generation |
| refresh 444 | 内部 JWT刷新 | 继承 find 时原 Session generation |
| upgradeSession 697 | MFA/恢复状态升级 | 普通升级继承原代次；恢复重建必须显式使用独立恢复授权 |

另有 `recoverMfa` 在 331-333 先消费恢复码，再 `deleteAllByUserId`，再以 `forNewSessionGeneration()` 调用 `upgradeSession`。此路径的“恢复授权”不能等同普通登录Fence：如果全量撤销后、恢复Session保存前再次发生管理员撤销，通用 -1 会让恢复Session自动绑定后一次代次。必须定义线性化语义：恢复操作在什么时点获得一次性恢复授权、后续撤销是否必须胜出，以及如何确保消费恢复码、generation推进和Session创建幂等且不可重放。

Redis owner 写入的具体副作用：
- `save` 先执行 `SET sessionOwnerKey(sessionId) userId EX ttl`，之后才执行 SAVE Lua。
- Lua 的 expected generation 检查失败返回 -1 时，owner key 不会自动回滚。
- 若相同 sessionId 已映射 user A，user B 的 save 可先覆盖 owner 为 B；之后 B 的 Lua 即使因代次不符失败，A 的原 Session 数据仍留在 A 的 hash-tag key，但 owner 已指向 B，A 的 Session 变为不可定位的 orphan。
- 因 owner key 与 user session keys 使用不同 Cluster hash slot，不能将两组写入想当然地放入同一 Lua 事务；SET NX/同 owner校验只能解决覆盖，仍需设计跨槽崩溃恢复、过期和 orphan 清理。
- 更稳妥的所有权设计需使 sessionId不可被跨用户重用，并将 owner 注册/claim、session commit、失败补偿定义为可恢复协议；不得在补偿时无条件 DEL，避免删除并发成功的 owner。

接口契约问题：
- AuthSessionStore.save(AuthSession) 的注释声称“保存时绑定用户当前 generation”，但接口没有 expectedGeneration/fence 参数。
- Redis实现以 -1 表示自动采用当前 generation，导致接口调用者不能表达“登录开始时的G”。
- 所有七条保存调用必须被逐一迁移并测试；不能只改 doLogin。

建议测试矩阵：
1. user A 的 owner 已存在时，user B 使用相同 sessionId：拒绝且 A 的 owner/session 均保持可读。
2. SAVE expectedGeneration 失败：不得留下新 owner 或改变旧 owner。
3. owner SET NX 成功后进程中断、Lua成功后owner确认丢失、owner TTL过期：重启后可修复或 fail-closed。
4. MFA rotate/refresh 捕获 G 后暂停，revoke 推进 G+1，恢复 save(G) 必须拒绝。
5. recoverMfa消费恢复码后，在 revoke 与 save 间插入第二次 revoke；验证既定的线性化语义。
6. 同样的确定性场景在 Redis Cluster 实际环境执行。

本节为源码静态审阅；没有执行测试，没有修改 Backend 产品代码。


### 13.21 测试替身与Redis IT的代次语义差异（P0）

继续读取同一 feature branch 的 `InMemoryAuthSessionStore` 与 `RedisAuthSessionStoreIT`：

1. `InMemoryAuthSessionStore.save` 仅 `sessions.put(sessionId, session)`，不校验用户 generation、不拒绝旧 generation、不实现 revoke/save 线性化；`deleteAllByUserId` 仅按 userId 删除 Map 条目。
2. `BffSessionServiceTest` 的 setUp 使用 `InMemoryAuthSessionStore`。因此现有 BFF service unit tests 即使通过，也不能证明 Redis generation fencing、撤销竞态或 stale save 拒绝。
3. Redis IT `staleSessionCannotBeSavedAfterGenerationAdvanced` 覆盖的是“已经保存并返回generation的旧 Session，在 revoke 后再次保存”场景；没有覆盖“登录认证开始时 capture G，revoke G+1，再恢复首次 save(G)”。
4. `missingGenerationKeyCannotResurrectOldSessions` 验证 generation key 丢失后普通新候选会建立新 epoch，旧 Session 失效；但该测试仍调用普通 save(-1)，没有保留旧认证尝试的 expected G，因而不覆盖 in-flight login。
5. `concurrentSaveAndRevokeNeverLeavesReadableOrphanSession` 40轮并发只验证可读Session仍在索引中，无法确定旧登录的generation身份和线性化顺序。

测试策略：
- 保留 InMemory 实现作为轻量测试替身，但不得用它为generation安全行为背书；对涉及撤销安全的 BffSessionService 测试必须注入具有相同 fencing 契约的 fake store，或通过 Redis integration test 验证。
- 增加 LoginAttemptFence 服务测试：在解析身份并捕获 G 后用 Reactor Test Publisher/latch暂停认证；触发 revoke 推进 G+1；恢复认证与 SAVE(G)，必须失败且不签发可用 Session。
- 另测身份解析与撤销交错：身份解析在撤销前开始、在撤销后返回 userId，Fence必须按设计捕获/拒绝，不可回头捕获新 generation。
- 测试认证失败响应仍不泄露账号存在与否。
- 测试必须对真实 Redis实现执行；InMemory单测仅验证业务分支，不替代Redis原子性测试。

本节为源码和测试代码静态审阅；未运行测试，未修改产品代码。


## 2026-12-12 12:50 +08:00：RBAC 菜单/按钮资源树主线刷新

### 最新仓库基线
- Backend main：`14984353d2c73fce78792cce05f00ae087765a49`（包含 #1668 文档修复提交）。
- Admin main：`55680e42dca13284c792244fa4e8fb9797e0d027`。
- Backend #1473 已合并：只完成角色授权快照中按真实 parentId 嵌套 type=3 BUTTON、分离 menuSelected/permissionSelected、保留 unmappedPermissions；不等于完整资源目录、revisioned 写入或 DATA_SCOPE 执行完成。
- Admin #390 CLOSED / 未合并：其单次目录 GET 和树分页 helper 不能算作当前 main 已有能力；须重新从当前 main 实施，或经精确比较后择取安全代码，不以旧 PR 状态代替主干事实。

### 本阶段明确产品决策
- BUTTON 是所属 MENU 的子节点，不再作为与菜单平级的独立管理入口。
- 新建 BUTTON 必须有唯一父 MENU；历史未映射权限进入 UNMAPPED_PERMISSION 治理区，不猜父级、不丢弃。
- onevue_permission / onevue_role_permission 不因 UI 树合并而机械合表；兼容期由统一 Adapter 编排旧存储，完成调用链、FK、Flyway、生产数据与消费者盘点前不删除。
- DATA_SCOPE 节点只暴露服务端注册策略 ID/schema/参数；不能把 ROLE dataScope 或 menuDataPolicy 摘要伪装成菜单级数据授权执行，真实过滤仍由领域 Repository/PEP 执行。
- 管理员资源目录、角色授权快照、当前用户有效授权快照是三个不同 scope；各自一次请求，但不可混成一个无边界 DTO。
- 角色写入下一阶段定义 revisioned command：全量预校验、父子归属/租户/唯一性校验、乐观锁、单个 R2DBC 事务、审计与 Outbox/authVersion 撤权传播。机构授权保持独立业务语义，不强行塞入菜单子树。

### 执行边界
先完成 Phase 0 表/DDL/Flyway/Repository/Service/API/消费方/租户范围盘点和独立安全评审；随后实现目录 DTO/兼容 Adapter/写入契约；再迁移 Admin Permission CRUD 到树内节点；最后迁移当前用户版本化快照。暂不修改登录、Security evaluator、TenantContext、生产授权行为、历史 Flyway 或旧授权表。

### 跟踪
- Backend Issue #1464 最新状态评论：`7644723576`。
- Admin Issue #386 最新状态评论：`7644724049`。
- 本轮未运行 Maven/PostgreSQL/API/Playwright；保持 NOT_RUN / NOT_VERIFIED。


## 2026-12-12 13:00 +08:00：菜单按钮权限统一资源树进入代码实现

### Backend PR #1669
- URL：https://github.com/jake1012wj/onevue-webflux/pull/1669
- head：`eec0f2c55b9376aa09c5acf16cb85871d63bca8f`
- 新增按钮父级规则：BUTTON 必须挂在 type=2 MENU 下；根 BUTTON、DIR 父级和 BUTTON 父级均拒绝。
- 授权目录的 UNMAPPED_PERMISSION 增加 status，支持历史权限状态保真。
- 4 个服务测试和 DTO 序列化断言已加入。
- Run `48933728666` 三 Job QUEUED；未执行本地 Maven。

### Admin PR #450
- URL：https://github.com/jake1012wj/onevue-admin/pull/450
- head：`4ccf0c6937ebf4ec538d596f6118a266680bd5e6`
- 菜单管理页移除独立 BUTTON 权限 Tab，单次资源目录响应驱动菜单树和历史孤儿权限治理。
- 历史孤儿权限保留搜索、状态筛选、分页、编辑、单项/批量删除；不再单独拉取权限分页 API。
- 新 BUTTON 只能在菜单树下创建；由 Backend #1669 服务端强制校验父级。
- Run `48933732115` 三 Job QUEUED；未执行本地 typecheck/lint/Vite/Playwright。

### 未完成边界
- 菜单数据策略当前只返回策略摘要；尚未建立可执行的菜单级数据策略授权/PEP 查询过滤关系。
- 历史 BUTTON 孤儿数据不自动猜测父级，仍需审计与人工映射/废弃流程。
- role scoped resource-tree 已存在，但角色授权多命令仍未统一为 revisioned 原子提交。
- 两个 PR 均为 Draft、尚未合并；CI QUEUED 不能标记 PASS。


## 2026-12-12：RBAC 双仓 PR 当前验收阻断

### Backend PR #1669
- 原 Run #9933 / `48933728666` PostgreSQL Job `150501957446` 被 strict suite coverage gate 拦截。
- 唯一缺失声明 `AdminServiceRealOutboxAtomicPostgresIT`，源码存在于 `onevue-system`。
- 已在 PR 工作流新增 `-pl onevue-system -am -Dtest=AdminServiceRealOutboxAtomicPostgresIT`，修复提交 `0b90f961e44e3b620153804dd7c6bbfdc1f6d1c6`。
- 必须等待新 Run 执行 strict gate + 实际 IT，不能把工作流声明修复视为测试通过。

### Admin PR #450
- 最新 head `fb752318d638ba7d90712b6aba99a9a6530fff06`；页面标准/单测/构建成功，但关联认证 E2E 已发现独立 AI Studio / AI Chat / video 问题，不能以页面标准成功替代验收。
- Admin 主干 E2E Artifact 上传遇到 GitHub Actions storage quota exhausted；不删除旧 Artifact、不修改 Runner 配置。

### 后续 RBAC 重点
- BUTTON 菜单父级规则的 PR #1669 仍 Draft / 未合并。
- Admin #450 仍 Draft / 未合并。
- 新后端 PR run 必须验证 coverage guard 与 PostgreSQL IT。
- 角色授权 revisioned atomic command、DATA_SCOPE 可执行 PEP、历史孤儿按钮治理仍未完成。


## 2026-12-12 最新触发状态

- Backend PR #1669 head `0b90f961e44e3b620153804dd7c6bbfdc1f6d1c6` 已触发 Run #9934 / `48935751444`，PENDING，尚无 Jobs。
- Admin PR #450 head `fb752318d638ba7d90712b6aba99a9a6530fff06` 的 Run #3008 / `48934166868` 已分配 3 个标准检查 Job，全部 QUEUED。
- Admin Run #3004 的 AI Dev isolation Job `150497569393` 已通过 Setup/Checkout/依赖/Chromium/前端启动/Preflight，step 9 `Run AI Dev navigation, configuration and MCP grant E2E` IN_PROGRESS；尚无用例结果。
- Admin Run #3004 的 AI Studio/video Job `150497569400` 为 cancelled，Playwright 多项失败且 Artifact 上传因 GitHub Actions storage quota exhausted 失败。
- Admin Issue #435 最新补充评论 `7645322353`；Backend Issue #1464 `7645321830`；Ops Issue #132 `7645322881`。


## 2026-12-12：RBAC 追加树结构更新约束

除 BUTTON 新建必须挂 MENU、父级必须为 MENU、BUTTON 不能承载子节点外，更新路径也必须防止将已有子节点的 MENU 转为 BUTTON。Backend #1669 已在事务级菜单树写锁内查询子节点并拒绝非法转换；新增回归测试。实现提交 `3c63cfffd976b3d49643be745b3b7ae5156b0ab1`，测试提交 `a77a08175760e1f9812d23879c18669766f7a444`。新 Run #9936 / `48936173181` PENDING，无 Jobs，NOT_VERIFIED。

Admin #450 未关联权限治理面板新增 zh-CN/en-US 国际化，移除硬编码中文标题/空状态；最新 Run #3009 / `48936265663` QUEUED。两个 PR 仍 Draft / 未合并。


## 2026-12-12：Admin RBAC 主线合并，Backend 写入边界继续独立验收

Admin PR #450 已合并，merge commit `f9c8fae911a5eb3ed67e0007ee732fbbdf0d22a5`。合并后静态核验 Backend main 的 `GET /system/authorization/resource-tree`、`AuthorizationPermissionResource.status` 与 Admin 页面字段兼容，故当前前端资源目录读路径无需等待 Backend #1669。

Backend PR #1669 仍 OPEN/Draft，最新 head `c8d64678759d82ae86fad65c9cca5f9b1b3b1abf`，Run #9940 / `48936656631` PENDING、Jobs 0。新增 MENU→BUTTON 更新保护的测试夹具已修正 scopeType，仍须等真实 CI 执行。Admin Run #3009 / `48936265663` 三项 Job QUEUED，不得记 PASS。


## 2026-12-12：资源节点类型白名单

菜单树节点只允许三种类型：1=目录、2=菜单、3=按钮。Backend #1669 的 create/update 已增加最终节点类型校验，拒绝 type=4 等未知类型，避免资源树和授权快照出现未知语义。新增创建、更新回归测试。实现 `196a68b0a36977a67408e6aed94f4af5cd79b8b5`，测试 `9b00df0d513baa51ecc4294294db3894ffac13b5`。Run #9942 / `48937066314` PENDING、Jobs 0，NOT_VERIFIED。

## 2026-12-12：菜单树父节点边界

GLOBAL 子节点必须挂 GLOBAL 父节点，避免全局资源进入租户私有树；所有父节点仅允许目录(1)或菜单(2)，BUTTON(3) 和未知历史类型均不得承载子节点；BUTTON 仍只能直接挂 MENU(2)。实现 `7db287ec72178f2131e8d71c8d96373cfb22d722`，测试 `d7cd56c0034860e61de83ab27524720da2a9f5e9`。Run #9944 `48937304213` PENDING，NOT_VERIFIED。
