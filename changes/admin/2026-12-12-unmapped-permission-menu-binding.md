# 历史未关联权限归入菜单资源树

日期：2026-12-12  
项目：onevue-admin / onevue-webflux  
关联：Backend Issue #1464

## 用户要求

将未关联菜单的历史权限添加到对应菜单下面，继续推进权限模块下一阶段。最终菜单管理以一棵统一资源树维护目录、菜单和按钮权限；BUTTON 必须是 MENU 子节点，不再作为独立页面或平行授权资源。

## 当前主干事实

Admin `src/pages/admin/MenuPage.tsx` 当前通过一次 `fetchAuthorizationResourceCatalog()` 读取：

- `menus`：菜单资源树；
- `unmappedPermissions`：历史上尚未关联菜单按钮节点的权限；
- `menuDataPolicySummaries`：菜单数据策略摘要。

当前 `PermissionPage` 仍作为菜单树外的历史未关联权限治理面板。目录接口中的未关联权限字段只有 `id/code/name/status/selected`，没有菜单归属字段或服务端候选关系。普通 BUTTON 已通过菜单 `type=3` 子节点表达，不能把这两种情况混为一谈。

`MenuSaveRequest` 支持 `parentId/type/permission`，但不能仅凭前端接口形状推断后端 `MenuController.syncPermission()` 对既有权限记录会幂等复用。必须先核实其数据库唯一约束、写入/更新语义及角色授权关系维护行为。

## 目标交互

1. 未关联权限在菜单资源树内部以“待归属”治理分组呈现，不再成为独立平行页面。
2. 每条历史权限提供“归属菜单”操作，管理员明确选择目标 MENU 后，作为该 MENU 下的 BUTTON 子节点呈现。
3. 归属成功后，同一统一资源树响应将其从 `unmappedPermissions` 移入对应 MENU.children。
4. 归属建议可按权限编码、模块名、接口路径生成，但只作为候选，不自动提交；无法判断的记录留在待归属分组。
5. 保留既有三分区角色授权保存语义；归属后按现有 authorization_revision 机制处理并发和快照失效。

## 数据完整性与安全要求

- 精确复用既有 permission ID/code；保留 name、status、租户/GLOBAL 作用域及全部 role_permission 关系。
- 禁止删除重建权限记录、改写 permission code、重置角色授权或把历史授权静默迁移给其他菜单。
- 归属操作必须验证目标菜单存在、类型为 MENU、租户/作用域允许、权限编码唯一、权限当前确属 unmapped。
- 重复提交必须幂等；并发修改必须返回明确 revision conflict；事务失败不得留下半迁移状态。
- 未确认归属的权限不可自动删除或隐藏。
- 该映射只改变资源树归属，不改变后端 API 的实际鉴权规则；每个 API 仍由服务端强制授权。

## 实施顺序

### 阶段 A：后端语义核实

检查 `MenuController.syncPermission()`、菜单保存服务、权限 Repository、`onevue_permission` 唯一约束、`onevue_role_permission` 外键/关系及租户字段。形成“已有权限复用”证据；若现有保存 API 不具备安全幂等语义，新增专用归属命令，不复用普通 CRUD 写入。

### 阶段 B：后端归属命令与统一资源树

实现带 revision/幂等校验的归属操作；事务中完成菜单 BUTTON 子节点创建/关联与资源目录一致性校验，保留历史权限身份和授权关系。统一目录返回中，成功归属的记录只出现在目标 MENU.children，不再出现在 unmapped 集合。

### 阶段 C：Admin 单树交互

移除树外独立历史权限面板，将待归属记录纳入菜单树管理视图；提供目标菜单选择、归属确认、失败提示、刷新与缓存失效。按钮权限的新增/编辑仍在所属菜单节点下完成。

### 阶段 D：验收

- 已归属权限不再出现在待归属分组，且作为正确 MENU 的 BUTTON 子节点返回。
- 原 permission ID/code/name/status 不变。
- 所有角色的 role_permission 关联前后完全一致。
- 归属前后既有 API 权限码行为不变。
- 跨租户、GLOBAL/TENANT、禁用菜单、重复 code、已归属记录、并发 revision 冲突均有正反向测试。
- 失败事务无部分写入；重复命令幂等。
- MenuPage 初次加载只调用一次统一资源树 GET；归属后刷新同一资源树，不额外请求权限目录。
- 本地与在线验收独立记录 exact SHA、命令、退出码、测试数、失败数和日志路径；未执行标记 NOT_RUN/NOT_VERIFIED。

## 当前状态

- Admin 主干源码已静态复核：统一资源目录单次加载已存在，但历史未关联权限仍在树外治理面板。
- Backend Issue #1464 已记录上述下一阶段方案与安全门禁。
- 本文为实施记录/验收标准，不代表产品代码已修改。
- 本地测试：NOT_RUN；在线验收：NOT_RUN（尚未为本文触发验收）。
- 不合并、不部署，不改生产授权数据。


## 2026-12-12 后端真实映射路径与阻断风险复核

本轮读取 Backend main 真实源码，确认现有实现并非完全没有映射能力：

- `AuthorizationResourceTreeService.loadCatalog/load` 从当前可见菜单的 `permission` 字段构造 code 集合，再过滤 `onevue_permission`；菜单 BUTTON 子节点写入历史权限的原 code 后，该 code 会从 `unmappedPermissions` 过滤掉。
- `MenuController.save` 在保存 type=3 菜单后调用 `syncPermission`。该方法按当前 tenantId + code 执行 UPDATE，不存在才 INSERT。对当前租户同 code 记录，UPDATE 保留 permission ID，因此不会直接破坏 `onevue_role_permission.permission_code` 引用。
- `OnevueMenuServiceImpl.validateParent` 已限制 BUTTON 必须挂在 type=2 MENU 下，且不允许根按钮、目录下按钮或 BUTTON 父节点。

### 发现的 P1/P0 风险

1. **GLOBAL/TENANT 作用域不匹配**：`MenuController.syncPermission` 无视 menu.scopeType，始终使用当前租户 ID 查找/插入权限；平台权限目录使用 `tenant_id=0`，GLOBAL 菜单按钮应绑定平台权限。现有逻辑可能在租户下插入同 code 的新记录，导致 GLOBAL 菜单和 GLOBAL 角色无法按平台权限作用域正常关联。
2. **按 code 隐式去重存在歧义**：`AuthorizationResourceTreeService` 的 mapped 判断只比较 permission code；平台权限和租户权限可同时存在同 code。只要菜单节点出现该 code，就会把所有同 code 权限记录从 unmapped 隐藏，未证明其 scope 归属正确。
3. **跨服务调用事务边界不完整**：`OnevueMenuServiceImpl.save` 的事务覆盖菜单树锁和菜单写入；`MenuController.save` 在 service 返回后才执行 `syncPermission`，该同步没有被证明处于同一个 R2DBC 事务。权限同步失败可能留下已创建的菜单按钮。
4. **历史字段被覆盖**：`syncPermission` 对已有 permission 记录会用菜单 name/status 覆盖权限 name/status。归属历史权限应默认保留既有权限记录字段，只建立菜单引用。

### 修复原则

- 不删除/重建权限表记录，不修改原 permission ID/code，不改写 role_permission 关系。
- 新增专用历史权限归属命令，接收 permissionId、targetMenuId 和并发版本/幂等信息。
- 在一个 R2DBC 事务内锁定并验证权限记录和目标菜单，确认目标菜单为 type=2、权限当前确属 unmapped、作用域兼容后创建 type=3 子节点。
- TENANT 菜单绑定当前租户权限；GLOBAL 菜单绑定平台权限 tenant_id=0。作用域错配和同 code 多记录歧义必须显式拒绝，不允许靠插入重复租户权限绕过。
- 映射目录按权限记录身份与作用域解析，不能只凭 code 把不同作用域的权限一起隐藏。
- 历史归属操作不覆盖 permission name/status；菜单状态和权限状态分别治理。
- 菜单节点和权限引用同事务提交，失败整体回滚；重复命令幂等；并发冲突明确返回。
- 角色授权快照仍保留菜单与权限码两个独立分区语义；归属不自动修改角色授权集合。

### 新增 PostgreSQL 验收矩阵

| 场景 | 预期 |
|---|---|
| TENANT 菜单绑定当前租户历史权限 | 创建 BUTTON；permission ID/code/name/status 和所有 role refs 不变 |
| GLOBAL 菜单绑定平台历史权限 | 创建 GLOBAL BUTTON；继续引用 tenant_id=0 原权限 |
| GLOBAL/TENANT 作用域错配 | 拒绝且无任何写入 |
| 同 code 在平台与租户同时存在 | 依据目标作用域精确选择；无法唯一解析时拒绝 |
| 权限/菜单并发修改 | revision 冲突或串行成功，不出现重复节点 |
| 菜单保存或权限校验失败 | 整个事务回滚 |
| 重复提交相同归属 | 幂等返回既有 BUTTON，不重复创建 |
| 角色已分配历史权限 | role_permission 关系不变，用户鉴权结果不变 |

### 当前状态更新

- 后端静态源码复核：已完成；发现作用域、事务原子性、历史字段覆盖三个必须先处理的问题。
- Backend Issue #1464 新评论：`7649105627`。
- 产品代码：本轮未修改。
- 本地/在线测试：NOT_RUN。
- 不合并、不部署、不改生产授权数据。


## 2026-12-12 Backend 实施进展：菜单按钮权限作用域与事务边界

已创建 Backend Draft PR #1680：
https://github.com/jake1012wj/onevue-webflux/pull/1680

Head SHA：`00d609a7743dc4e62292a872ba572cd8073e2f50`

### 已修改内容

- `MenuController.save` 增加响应式 `@Transactional(transactionManager = "transactionManager")`，外层事务覆盖菜单保存、权限同步和操作审计；菜单 Service 原有事务加入该事务上下文。
- `syncPermission` 按菜单 scope 选择权限租户：GLOBAL -> `tenant_id=0`；TENANT -> 当前可信 tenantId。
- 发现同作用域未删除的历史权限时只复用，不再更新 name/status；避免覆盖历史字段并保留 permission ID / role_permission 引用。
- 对软删除记录仍占用唯一编码的情况返回 `PERMISSION-CODE-RESERVED`，不执行重复 INSERT。

### 代码审查边界

- 改动目前集中在 `MenuController.java`，尚未实现 permissionId 显式归属命令，也尚未改造资源目录的跨作用域同 code 解析。
- Admin 菜单页待归属权限仍需后续改为树内治理；不能把当前后端修复说成已完成用户要求的整套迁入。
- 需要在线编译、单测、PostgreSQL 集成测试验证事务代理、GLOBAL/TENANT 查询、软删除唯一键行为。
- 本地 Maven/PostgreSQL：NOT_RUN。
- Workflow `48957857725` 当前 PENDING，Jobs 尚未返回；在线验收未完成。
- Backend Issue #1464 新增实施评论：`7649157970`。
- PR 保持 Draft，不合并、不部署。


## 2026-12-12 本轮实施：历史权限显式挂载前后端 Draft PR

### Backend PR #1683

链接：https://github.com/jake1012wj/onevue-webflux/pull/1683

当前 Head SHA：`251ee6c84f125e81fd97fb4958da1f3d4f0de876`

- 新增 `MenuPermissionMountRequest` / `MenuPermissionMountResult`。
- 新增 `MenuPermissionMountService`，使用统一菜单树事务写锁、`PermissionRepositoty.findByIdForUpdate` 和 `OnevueMenuService.save`。
- 新增 `POST /system/menu/permissions/attach`，从可信 TenantContext 读取 tenantId/platformAdmin。
- 校验原权限未软删除、编码和名称有效、权限作用域与目标菜单作用域一致、目标菜单为 MENU。
- 同一权限已挂载到同一 MENU 时幂等返回；已挂载到其他 MENU 或出现多个映射时拒绝。
- 创建 BUTTON 时沿用原权限 code/name/status，不更新或删除 `onevue_permission`，不写 `onevue_role_permission`。
- 新增服务单元测试：普通租户成功挂载、重复挂载、其他菜单冲突、跨租户拒绝、目录节点拒绝、GLOBAL 权限与同 code TENANT BUTTON 不互相误判。
- 结果中的 Long ID 采用字符串 JSON 序列化，避免 JS 精度损失。

### Admin PR #454

链接：https://github.com/jake1012wj/onevue-admin/pull/454

当前 Head SHA：`d067720705619acf2cbf33572cebfa07b1279c61`

- MenuPage 将当前菜单树传入历史未关联权限治理面板。
- 治理面板增加“挂载到菜单”操作和树形目标选择；目录禁选，只允许 MENU 作为目标。
- 成功后刷新统一授权资源目录。
- 新增中英文文案。
- 本轮进一步将治理面板改为只读：移除单条编辑、单条删除、批量删除及行选择，只保留挂载动作；挂载按钮要求同时具备 `system:menu:edit` 和 `system:permission:list`。

### 当前未完成项与验收边界

- 两个 PR 均为 Draft，未合并、未部署。
- Backend 最新 PR Run `48963830472`：PENDING；Jobs 尚未返回。
- Admin 最新 PR Run `48963766640`：QUEUED。
- 本地 Maven、PostgreSQL 真实事务/并发测试、前端 lint/typecheck/build、前端交互测试均未执行，统一标记 NOT_RUN / NOT_VERIFIED。
- 当前 Admin 仍将未关联权限作为 MenuPage 内的治理面板呈现，尚未将“待归属”记录直接嵌入菜单树的节点层级；挂载完成后才进入目标 MENU 的 BUTTON 子节点。若要求树内待归属分组，需要作为后续 UI 收敛项单独实现。
- 尚需补 PostgreSQL 真实事务验证：挂载失败回滚、同权限并发挂载、GLOBAL/TENANT 同编码、角色权限关联不变。
- 还需核对通用权限编辑/删除服务，确保已挂载权限不能通过其他管理入口被破坏。
- 以上为代码提交记录，不构成验收通过证明。


## 2026-12-12 补充：保护已挂载权限的身份与引用完整性

复核通用权限 CRUD 后发现，原 `PermissionServiceImpl` 删除保护只检查角色权限码引用，没有检查菜单 BUTTON 引用；改码保护也只检查角色引用。若某权限已挂载为 BUTTON、但当前没有角色引用，通用 CRUD 仍可能删除或改写权限编码，导致菜单节点与权限目录身份脱节。

Backend PR #1683 因此继续扩展：

- `OnevueMenuRepository.existsButtonReference(permissionTenantId, code)` 按权限作用域精确检查有效 BUTTON 引用。
- `PermissionServiceImpl.save(id)`、`delete(id)`、`deleteBatch(ids)` 在事务中先取得与菜单写入相同的 advisory transaction lock，再按主键锁权限行，统一锁顺序为“菜单树锁 -> 权限行锁”。
- 已被同作用域 BUTTON 引用的权限禁止改码或删除；批量删除任意一项被菜单引用时整体拒绝。
- 仅按权限身份匹配：GLOBAL 对应 `tenant_id=0 + scope_type=GLOBAL`；TENANT 对应当前租户 ID + `scope_type=TENANT`，相同 code 不跨作用域误判。
- `PermissionServiceImplTest` 新增菜单引用时拒绝删除、拒绝改码测试。
- `OnevueMenuRepositoryPostgresIT` 新增真实 PostgreSQL 查询测试，覆盖 GLOBAL/TENANT 同 code、其他租户隔离和软删除节点过滤。

该保护不阻止对已挂载权限的名称/状态维护；只阻止会破坏菜单按钮引用身份的改码与删除操作。

本地 Maven 与 PostgreSQL 集成测试尚未执行，状态仍为 NOT_RUN；CI 待最新 SHA 工作流执行。


### 最新提交与工作流快照（2026-12-12 10:36 UTC）

- Backend PR #1683 最新已知 Head SHA：`2de1a3c965c16e8c5f71ccd39c9be2a622c9cb95`；Run `48964157598` 为 PENDING，Jobs 尚未返回。
- Admin PR #454 Head SHA：`d067720705619acf2cbf33572cebfa07b1279c61`；Run `48963766640` 为 QUEUED。
- Code History PR #69 Head SHA：`9a0928cbf695acd123388fda4999d4fb21082584`；当前没有对应 PR workflow run。
- 本地编译、Maven、前端检查和真实 PostgreSQL 测试仍未执行。


## 2026-12-12 继续推进：CI 失败定位与修复、批量删除保护

### Admin PR #454

原 Run `48963766640`：
- Changed admin page standard：SUCCESS
- Admin page standard unit tests：SUCCESS
- Typecheck and build：FAILED

失败根因由真实 Runner 日志确认：
- `PermissionPage.tsx` 未使用 `Input`、`Select` 导入（TS6133）。
- TreeSelect 递归构造器 `build` 缺少显式返回类型（TS7023/TS7024）。
- 诊断 artifact 上传同时因 GitHub Actions 存储配额耗尽失败；这是日志归档问题，不是类型检查根因。

修复提交：`2a3b1dc3ef515bd388d88338d32634ddc9adf8ee`
- 删除未使用导入。
- 增加递归节点类型 `MenuTargetOption`，明确 `build(nodes): MenuTargetOption[]`。
- 新 SHA 的 PR Run：`48964503662`，当前 QUEUED；尚无新 SHA 的通过结论。

### Backend PR #1683

最新提交：`1ad8385d0bdc1f96eef46f4f34ed79a3fa2bda8e`

新增 `PermissionServiceImplTest.deleteBatchRejectsWhenAnyPermissionReferencedByMenuButton`：
- 第一条权限没有角色或菜单引用；
- 第二条权限被菜单 BUTTON 引用；
- 批量删除必须整体拒绝，且不调用 deleteAll。

当前 Backend PR 的基线已落后 main 5 个提交，比较结果为 diverged（ahead 14 / behind 5）。不要将旧 SHA 的 Run 视为新 SHA 验收；需在后续基线同步时一并解决。当前新 SHA 尚未出现 PR workflow run；本地 Maven/PostgreSQL 仍 NOT_RUN。


### Backend 分支同步与最新验收状态

- Backend PR #1683 原分支落后 main 5 个提交。比较分叉点到 main 后，主线仅修改 `MenuController.java` 和 `MenuControllerPaginationTest.java`，与本 PR 的 9 个变更文件无重叠。
- 已将 main `090ea79273fc3d5caf386f90aabbbcc449adeb3f` 以双父 merge commit 合入功能分支，未 force push。
- 同步提交：`2c25cd23e1139f1f4a15cdf5c463d95ecf4e7675`。
- 最新比较结果：ahead 16 / behind 0，文件差异仍仅为本 PR 的 9 个文件。
- 最新 Backend Run `48964650664`：PENDING，Jobs 尚未返回。

### Admin 修复后工作流

- Admin PR #454 修复提交：`2a3b1dc3ef515bd388d88338d32634ddc9adf8ee`。
- 新 Run `48964503662`：QUEUED；Unit tests IN_PROGRESS，Changed admin page standard 与 Typecheck/build QUEUED。
- 上一 Run 的 TypeScript 失败根因已修复，但必须等待新 SHA 的 Typecheck/build 结果，不能提前判 PASS。


### 后端接口错误状态契约收敛

复核 `GlobalExceptionHandler.statusOf` 发现：接口 Swagger 已声明 404/409，但新增业务错误码此前均默认映射 HTTP 400，造成文档与运行时不一致。

Backend PR #1683 新增：
- `PERMISSION-ALREADY-MAPPED`、`PERMISSION-MULTIPLE-MAPPED`、`PERMISSION-IN-USE` → 409 Conflict。
- `PERMISSION-NOT-FOUND`、`MENU-NOT-FOUND` → 404 Not Found。
- `PERMISSION-SCOPE-FORBIDDEN`、`MENU-SCOPE-FORBIDDEN` → 403 Forbidden。
- `GlobalExceptionHandlerTest.mapsHistoricalPermissionMountBusinessErrorsToHttpStatus` 参数化测试覆盖以上 7 个错误码。

该调整仅扩展明确的权限/菜单错误码映射，不改变其他业务错误的默认 400 语义。


### 最新错误状态契约补齐（2026-12-12）

Backend PR #1683 最新追加：
- `PERMISSION-DELETED` → HTTP 404。
- `PERMISSION-SCOPE-MISMATCH` → HTTP 409。
- 扩展全局异常处理器参数化测试覆盖以上错误码。
- 其他参数/资源结构不合法错误继续保持 HTTP 400。

前端 PR #454 最新状态：
- 单元测试 SUCCESS。
- 页面标准检查 SUCCESS。
- TypeScript/Build 仍 IN_PROGRESS，不能提前判定整条工作流通过。

后端最新 SHA 仍待拉取最新工作流状态；之前 `48964771100` 对应旧 SHA 且 Jobs API 空数组，不能作为最新提交的验收证据。


### 静态复核新增编译风险修复与最新 SHA

再次检查后端新增代码时发现 `OnevueMenuRepository` 使用了 `Mono<Boolean>` 返回类型，但原文件只导入 `Flux`。已补充 `reactor.core.publisher.Mono` 导入。

- 修复提交：`55c2b6129535de251f18339c0a1d8fe39c2dc34f`
- Backend PR #1683 最新 Head：`55c2b6129535de251f18339c0a1d8fe39c2dc34f`
- 对应 Run：`48965084989`，PENDING，Jobs API 暂无 Job 记录。
- Admin PR #454：单元测试与页面标准检查 SUCCESS；Typecheck/Build 仍 IN_PROGRESS。
- 本地编译和 Maven/PostgreSQL 仍 NOT_RUN。


### 挂载服务边界测试继续扩展

Backend PR #1683 的 `MenuPermissionMountServiceTest` 新增：
- 软删除历史权限拒绝挂载；
- 非平台管理员不能挂载 GLOBAL 权限；
- 权限和目标菜单作用域不匹配时拒绝；
- 同一权限身份已存在多个 BUTTON 时拒绝，不任意挑选。

结合原有成功挂载、同菜单幂等、其他菜单冲突、跨租户拒绝、目录不能作为按钮父级、GLOBAL/TENANT 相同 code 隔离测试，挂载服务的主要输入边界均已有单元测试覆盖。

新增提交：`74429cdff92635775f131259fbf04cdb4f5852c3`。
最新后端 CI 仍受 pending/no jobs 状态影响；这些测试没有本地或在线执行证据，仍 NOT_VERIFIED。


### 最新在线验收快照（2026-12-12）

- Admin PR #454 Run `48964503662`：Admin page standard unit tests SUCCESS；Changed admin page standard SUCCESS；Typecheck and build SUCCESS。随后触发的 Authenticated AI Development Workbench isolation E2E 为 IN_PROGRESS，Authenticated AI Studio and video E2E 为 QUEUED，整条工作流尚未完成。
- Backend PR #1683 最新 Head：`74429cdff92635775f131259fbf04cdb4f5852c3`；Run `48965174309` 状态 PENDING，Jobs API 暂无记录。
- 以上 Admin 三项 SUCCESS 对应 PR #454 的 Head `2a3b1dc3ef515bd388d88338d32634ddc9adf8ee`；它们只证明该 SHA 的对应 Job 通过，不覆盖后续未运行的 E2E，也不代表后端通过。


### 继续补齐挂载输入与资源缺失测试

Backend PR #1683 再新增：
- 权限 code/name 为空白时拒绝挂载，明确断言 `PERMISSION-IDENTITY-INVALID`。
- 目标菜单不存在时拒绝挂载，明确断言 `MENU-NOT-FOUND`。
- 已挂载到其他菜单的冲突测试，改为明确断言 `PERMISSION-ALREADY-MAPPED`，不再只验证异常类型。

提交：`0bf7a11a2ecd541e58216a8f65ce6d2ce4bda164`。


### 本轮最新复核与分支基线状态

- Backend PR #1683 最新 Head：`0bf7a11a2ecd541e58216a8f65ce6d2ce4bda164`；相对 main ahead 23 / behind 0。
- Admin PR #454 相对 main ahead 8 / behind 0。
- Code History PR #69 相对 main ahead 11 / behind 0。
- Backend 最新 CI Run `48965389782` 为 PENDING，Jobs API 暂无 Job 记录；当前不能认定后端编译或测试通过。
- Admin Run `48964503662` 的 Admin page standard unit tests、Changed admin page standard、Typecheck and build 均 SUCCESS；Authenticated AI Development Workbench isolation E2E IN_PROGRESS，Authenticated AI Studio and video E2E QUEUED。
- Backend PR #1683 暂无 review submission 和 inline review thread。
- 本地 Maven、真实 PostgreSQL 挂载事务/并发验收仍 NOT_RUN / NOT_VERIFIED。


## 2026-12-12 再次推进：挂载事务调用链静态复核

### 精确源码复核

针对 Backend PR #1683 当前分支 `feat/rbac-mount-history-permission-20261212`，读取以下实际文件：

- `onevue-system/src/main/java/com/onevue/system/admin/service/MenuPermissionMountService.java`（blob `d31ce220a631956ecb29d6a794f67c1ded8505bf`）
- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/service/impl/OnevueMenuServiceImpl.java`（blob `8a3dd4ff7543995ca26dea8280850b534eb02def`）
- `onevue-common/onevue-common-database/src/main/java/com/onevue/database/repository/OnevueMenuRepository.java`（已读取当前分支文件）
- `onevue-system/src/test/java/com/onevue/system/admin/service/MenuPermissionMountServiceTest.java`（blob `9c890625da966281184b8653cccb267f061d970b`）
- `onevue-common/onevue-common-database/src/test/java/com/onevue/database/repository/OnevueMenuRepositoryPostgresIT.java`（blob `17ac66d5bd969ce4c7608130db23cc9e0cf91b2c`）

### 静态调用链结论

1. `MenuPermissionMountService.mount` 标注 `@Transactional(transactionManager = "transactionManager")`，先调用 `acquireMenuTreeWriteLock()`，再锁定权限行，校验权限和目标 MENU，最后调用 `menuService.save()`。
2. `OnevueMenuServiceImpl.save` 使用相同的 `transactionManager`，并在读取/写入菜单前再次调用相同的事务级 advisory lock。
3. 两个服务通过响应式 `Mono` 链串联，调用方没有在 `save` 之前终止或订阅独立支流；静态结构符合在同一响应式事务上下文内执行的预期。
4. PostgreSQL advisory transaction lock 在同一事务/连接内重复请求同一锁，预期不会与自身形成互斥等待；但当前尚无挂载服务级真实 PostgreSQL 测试，不能把静态判断写成已验证事实。
5. 现有 `OnevueMenuRepositoryPostgresIT` 仅覆盖菜单后代查询与 `existsButtonReference` 的作用域/软删除过滤；它没有验证 `MenuPermissionMountService` 的事务提交、回滚、锁竞争或并发挂载。

### 下一步必须补的真实数据库测试

- 成功挂载：检查新 BUTTON 与原 permission 记录、role_permission 关系在同一事务后均正确。
- 故障回滚：模拟菜单保存后事务内后续步骤失败，断言 BUTTON 和相关写入全部回滚。
- 并发同权限挂载：两个事务分别指定不同 MENU，断言最多一个 BUTTON 成功建立，另一个得到明确冲突/幂等结果。
- 并发权限改码/删除：验证菜单树锁与权限行锁的统一顺序，避免挂载与通用 CRUD 交错破坏引用。
- GLOBAL/TENANT 同 code：用真实 PostgreSQL 数据验证精确作用域选择，不跨域误判。
- 锁重入：在同一事务内分别执行挂载服务与菜单保存服务的锁获取路径，验证不会自锁或异常释放。

### 最新分支与在线验收快照

- Backend PR #1683：相对 main ahead 23 / behind 0；Head `0bf7a11a2ecd541e58216a8f65ce6d2ce4bda164`；Run `48965389782` 为 PENDING，Jobs API 返回空数组。
- Admin PR #454：相对 main ahead 8 / behind 0；Head `2a3b1dc3ef515bd388d88338d32634ddc9adf8ee`；Run `48964503662` 的页面标准单测、变更页面标准、Typecheck/build 均 SUCCESS；AI Dev E2E IN_PROGRESS，AI Studio/video E2E QUEUED。
- Code History PR #69：相对 main ahead 12 / behind 0；本文更新前最新文件 blob 为 `0efc374dfcea01e90fb824867de2b1e753d41b22`。
- 本地 Maven/PostgreSQL/前端专项 E2E：NOT_RUN。
- 未合并、未部署。


## 2026-12-12 新增修复：历史权限编码必须逐字保留

### 问题发现

对 MenuPermissionMountService 逐行复核发现，服务原先在两处调用 trim()：

- 查询是否已挂载时，对权限目录 code 和菜单 BUTTON permission 都执行 trim 后比较。
- 创建 BUTTON 时，把历史 permission code trim 后写入菜单节点。

这会导致历史权限编码若含首尾空格，挂载后的菜单节点权限码与原 onevue_permission.code / onevue_role_permission.permission_code 不再逐字一致。由于角色授权关系按权限码匹配，这种“清洗”可能改变既有鉴权匹配语义，违反挂载不得改写历史身份的原则。

### 修复提交

Backend PR #1683 分支新增两笔提交：

- 服务修复：03c650e2c43bde72f3d6d6be872b95d2aeb2d1a6
- 测试补充：1c56f4b7282809620e8b31bf199f829a29e2f630

变更：
- 已挂载判断改为权限 code 与 BUTTON permission 精确字符串相等，不做 trim。
- 创建 BUTTON 时原样写入 permission code，不做 trim。
- 新增 preservesExactHistoricalPermissionCodeWithoutTrimming 单元测试，使用带首尾空格的历史 code，断言返回结果和创建的 BUTTON 都逐字保留原 code。

### 验收状态

- 静态复核：已重新读取分支文件，确认两处 trim 均已移除，测试方法存在。
- Backend 分支相对 main：ahead 25 / behind 0。
- 新 Head：1c56f4b7282809620e8b31bf199f829a29e2f630。
- 新 Head 查询 PR workflow runs：当前返回空数组；旧 Run 48965389782 仍 PENDING 且 Jobs API 为空，不作为新提交验收证据。
- Maven / JUnit / PostgreSQL：NOT_RUN / NOT_VERIFIED。
- 未合并、未部署。


## 2026-12-12 第二轮专项测试：锁顺序与失败关闭

### 新增测试

Backend PR #1683 新增提交：

- `b7d4e5d0bfa16cc74ebe20de9eef3ce5752ca772`

新增两项单元测试：

1. `acquiresTreeLockBeforePermissionRowLockAndMenuReads`
   - 使用 Mockito InOrder 约束调用顺序：菜单树事务锁 → 权限行 FOR UPDATE → 目标菜单读取 → 已有 BUTTON 查重 → 复用菜单服务写入。
   - 防止后续重构把权限行锁或菜单读取提前，破坏统一锁顺序。
2. `doesNotReadOrWriteWhenTreeLockCannotBeAcquired`
   - 模拟菜单树锁获取失败。
   - 断言不继续读取权限行、不读取菜单、不调用菜单写服务，确保锁失败时失败关闭。

### 当前验收

- 已重新读取 Backend 分支测试文件，确认两个测试方法均存在。
- 最新 Head：`b7d4e5d0bfa16cc74ebe20de9eef3ce5752ca772`。
- Backend CI Run：`48966352523`，状态 PENDING，尚无 Jobs 结果。
- Maven / JUnit / PostgreSQL 实际执行：NOT_RUN / NOT_VERIFIED。
- 当前分支相对 main：ahead 26 / behind 0（以最新 compare 为准）。
- 仍需真实 PostgreSQL 验证事务回滚、锁竞争和并发挂载；上述 Mockito 顺序测试不能替代数据库集成测试。


## 2026-12-12 第三轮验收设计复核：真实事务测试的基础设施边界

### 本轮读取的当前分支源码

- Backend PR #1683 当前 Head：`b7d4e5d0bfa16cc74ebe20de9eef3ce5752ca772`。
- `OnevueMenuRepositoryPostgresIT.java` blob：`17ac66d5bd969ce4c7608130db23cc9e0cf91b2c`。
- `MenuPermissionMountService.java` blob：`4f061971dd9da0ba8c35f4a8997173aaca1d2ce3`。
- `OnevueMenuServiceImpl.java` blob：`8a3dd4ff7543995ca26dea8280850b534eb02def`。
- `OnevueMenuRepository.java` blob：`8ec3e36ce69f56a2ee4712ca097e52456e022471`。
- `PermissionRepositoty.java` blob：`ea5cd3e0dc7944a5fada69eb385f6f54001d4317`。
- `IntegrationTestEnvironment.java` blob：`7b7fa9973f4f02efcb264717fb671e6a1792dceb`。
- `PostgresIntegrationTestEnvironment.java` blob：`902c5f2ea2d86f1068d67d7a12a9a1f10bade2a0`。

### 新确认的测试基础设施约束

1. 当前 `OnevueMenuRepositoryPostgresIT` 使用独立 `ConnectionPool`，`maxSize(1)`，并通过 `CREATE TEMP TABLE onevue_menu ... ON COMMIT PRESERVE ROWS` 建立临时表。它适合仓储 SQL 隔离测试，但临时表属于连接会话，不能直接拿来验证跨连接并发事务。
2. 该 IT 当前只创建 `onevue_menu` 临时表，没有创建 `onevue_permission`、`onevue_role_permission`，也没有把 Spring 响应式事务代理、`MenuPermissionMountService`、真实 `OnevueMenuServiceImpl` 接入测试上下文。因此不能简单在该文件中调用挂载服务并宣称覆盖真实提交/回滚。
3. 根 POM 的 Surefire 默认排除 `integration` 组及 `*IT.java`；集成 profile 另有专用数据库环境校验。后续必须明确运行 integration profile 和专用数据库环境，不能把常规单测结果当作 PostgreSQL IT 结果。
4. `MenuPermissionMountService.mount` 与 `OnevueMenuServiceImpl.save` 均使用名为 `transactionManager` 的事务管理器，并在响应式链内先获取同一 advisory transaction lock；这是静态调用链结论，真实事务上下文是否正确传播仍需 PostgreSQL 端到端测试证明。
5. `OnevueMenuServiceImpl.update` 已阻止 MENU 转 BUTTON 时存在任何后代（包括软删除后代），但这不等于挂载服务的并发、回滚或锁重入已经验收。

### 正确的下一步测试实现边界

- 新增独立的挂载服务 PostgreSQL IT，不复用单连接临时表测试作为事务/并发证明。
- 使用隔离的 `onevue_it` 数据库和真实 schema，测试数据按唯一前缀创建并在 finally 清理；不得连接业务库或复用共享业务数据。
- 测试上下文必须使用与生产同类型的 R2DBC `ConnectionFactory`、`R2dbcTransactionManager` 和 Spring 事务代理，不能只在测试中手动拼接 SQL 后把结果称为服务级事务测试。
- 至少覆盖成功挂载并保持 permission/role_permission 原记录、写入后故障回滚、同一 permission 并发挂载两个 MENU、挂载与权限改码/删除竞争、GLOBAL/TENANT 同 code 隔离、同事务 advisory lock 重入。
- 并发测试必须使用独立连接/独立事务，并设置有界等待；断言最终数据库状态和每个请求的业务结果，不只断言 Mono 完成。
- 若测试基础设施不具备上述真实 Spring/R2DBC 事务环境，先补测试配置/fixture，再加 IT；不得用 Mockito 顺序测试替代。

### 当前 CI 与分支状态

- Backend PR #1683 Head `b7d4e5d0bfa16cc74ebe20de9eef3ce5752ca772` 对应 Run `48966352523`，状态 PENDING；Jobs API 返回空数组。该状态不是成功也不是失败。
- Admin PR #454 Run `48964503662`：Admin page standard unit tests SUCCESS、Changed admin page standard SUCCESS、Typecheck and build SUCCESS；Authenticated AI Development Workbench isolation E2E 仍 IN_PROGRESS，Authenticated AI Studio and video E2E 仍 QUEUED。
- Code History PR #69 分支相对 main ahead 15 / behind 0。
- 本地 Maven、JUnit、真实 PostgreSQL 挂载服务 IT 均 NOT_RUN / NOT_VERIFIED。
- 未合并、未部署。


## 2026-12-12 第四轮：前后端挂载闭环与管理页验收边界

### 本轮前端源码复核

Admin PR #454 当前分支源码：
- `src/pages/admin/MenuPage.tsx` blob `955a506cc4752342fe64365acc4d004ecc1cfd7a`
- `src/pages/admin/PermissionPage.tsx` blob `7b29c90d01ff637c76bc1164e2d2238d87387ef6`
- `src/pages/admin/menuResourceCatalog.mjs` blob `a4e2e43fd862e0b86d49acbe4ea75cec7c19d6fb`
- `src/api/admin.ts` blob `6d4bfc0a0fc5153cf8f08f21ae91d7bb1b653e72`

已确认的实际行为：
1. MenuPage 从统一授权资源目录加载菜单树和未关联权限，映射后端菜单树，并在挂载成功后调用 `loadMenus` 刷新。
2. PermissionPage 仅展示未关联权限，只提供“挂载到菜单”，不提供创建、编辑、删除和批量删除；挂载动作同时要求 `system:menu:edit` 与 `system:permission:list`。
3. 目标 TreeSelect 仅允许 type=2 的 MENU，目录禁选，BUTTON 不作为目标。
4. 挂载 API 提交 permissionId/menuId；后端创建真实 type=3 BUTTON 子节点；刷新后由 `mapAuthorizationMenuTree` 按真实 parentId 形成树关系。
5. 当前未关联权限治理面板仍在菜单树卡片下方作为单独列表呈现。这是待挂载治理队列，不是按钮权限维护页；不得将待挂载项伪造成某个菜单的子节点，也不得按名称/code 自动猜测父菜单。

### 前后端闭环验收矩阵（下一轮需落实自动化）

- 未关联权限 A 选择 MENU M 挂载成功：菜单树刷新后 A 只出现在 M 的真实 children 中；未关联列表中 A 消失。
- 同一 A 对 M 重复提交：后端返回 alreadyMounted=true；前端展示幂等反馈，不产生第二个 BUTTON。
- A 已挂载到 M，再选择 MENU N：返回 409 / PERMISSION-ALREADY-MAPPED；列表和树状态保持不变。
- 目录或 BUTTON 不可作为目标；前端禁选之外，后端也必须拒绝。
- GLOBAL 权限只允许挂到 GLOBAL MENU；TENANT 权限只允许挂到同一 tenant 的 TENANT MENU；相同 code 不跨作用域合并。
- 挂载后重新载入页面、切换分页、展开/收起树，真实 parent-child 关系不丢失。
- 接口失败或刷新失败时，不得在前端本地伪造“已挂载”；应重新拉取服务端资源目录以恢复权威状态。
- 权限治理面板不暴露历史权限的直接编辑/删除入口；BUTTON 的常规编辑必须回到所属菜单树节点维护。

### 本轮状态核对

- Backend PR #1683：Head `b7d4e5d0bfa16cc74ebe20de9eef3ce5752ca772`，ahead 26 / behind 0；Run `48966352523` 仍 PENDING，Jobs API 空数组。
- Admin PR #454：Head `2a3b1dc3ef515bd388d88338d32634ddc9adf8ee`；Run `48964503662` 的三个标准 Job 已 SUCCESS，AI Dev E2E IN_PROGRESS，AI Studio/video E2E QUEUED。
- Admin 菜单挂载专项本地 lint/typecheck/build/E2E：NOT_RUN。
- 后端 Maven/JUnit/PostgreSQL 服务级事务与并发测试：NOT_RUN / NOT_VERIFIED。
- Code History 分支提交本段后再核实最新 ahead/behind；未合并、未部署。


## 2026-12-12 新一轮推进：复核实际 CI Job 与真实数据库测试入口

### Admin PR #454 当前验收（Head `2a3b1dc3ef515bd388d88338d32634ddc9adf8ee`）

Workflow Run：`48964503662`（run number 3033）。

已完成的 Job：
- Admin page standard unit tests：SUCCESS。
- Changed admin page standard：SUCCESS。
- Typecheck and build：SUCCESS。

尚未完成/发现失败：
- Authenticated AI Development Workbench isolation E2E：IN_PROGRESS；其中步骤“Run AI Dev navigation, configuration and MCP grant E2E”已 FAILURE，后续 requirement analysis review E2E 仍 IN_PROGRESS，proposal/request race E2E 尚未执行。
- Authenticated AI Studio and video E2E：QUEUED。

因此本次 Admin Workflow 整体不能判 PASS。上述失败位于 AI Dev 工作台 E2E，不等于权限挂载专项 E2E 失败；当前 Workflow 没有提供权限挂载专属 Playwright 用例结果。不得把前三个成功 Job扩大解释为权限挂载端到端验收通过。

### Backend PR #1683 当前验收（Head `b7d4e5d0bfa16cc74ebe20de9eef3ce5752ca772`）

- Workflow Run：`48966352523`（run number 10051），状态 PENDING。
- Jobs API 当前返回空数组，尚无可核对的测试数、失败详情或日志路径。
- 本地 Maven/JUnit/PostgreSQL 执行入口未在当前执行环境提供，不能声称已执行。

### 真实 PostgreSQL 服务级集成测试入口结论

已重新核对 Backend 根 `pom.xml` 的 `integration` profile：
- Failsafe 包含 `**/*IT.java` 与 `**/*IntegrationTest.java`。
- 集成环境强制要求独立 `onevue_it` 数据库、独立 master/slave/maintenance URL、Redis 与隔离文件存储等环境变量。
- 因此不能在缺少这些隔离环境的情况下，临时写一个只依赖 Mockito 或临时表的测试并标记为真实 PostgreSQL 服务级验收。

当前权限挂载真实事务 IT 仍需在该 profile 的隔离环境下完成，至少覆盖：
1. Spring R2DBC 事务代理下成功挂载，并断言原 permission 主键/code/name/status 与 role_permission 关系不变。
2. BUTTON 写入后注入失败，断言同一事务整体回滚。
3. 两个独立连接并发把同一历史权限挂载到不同 MENU，断言最多只有一个有效 BUTTON。
4. 挂载与权限改码/删除并发，验证菜单树锁与权限行锁顺序。
5. GLOBAL/TENANT 同 code 隔离，以及同事务重复获取菜单树 advisory lock 的行为。

### 本轮状态与边界

- 代码审查：已重新核对 `MenuPermissionMountService` 锁顺序、作用域校验、幂等判断与原权限只读策略。
- Admin：3 个基础 Job SUCCESS；AI Dev E2E 有步骤失败且仍有步骤运行；AI Studio E2E QUEUED；整体 NOT_VERIFIED。
- Backend：CI PENDING / Jobs 空；本地 Maven 与 PostgreSQL 服务级 IT：NOT_RUN。
- 权限挂载专项 Admin E2E：NOT_RUN。
- 未合并、未部署、未更改生产授权数据。


## 2026-12-12 再核验：Backend PR 已关闭未合并，Admin E2E 失败扩大

### Backend PR #1683 状态纠正

重新读取 GitHub PR 与 Issue Events 后确认：
- PR #1683 当前为 `closed`，`merged=false`，关闭时间 `2026-12-12T11:13:11Z`。
- 关闭事件执行者为仓库所有者账号；事件引用提交 `647403ba6813d7c8809ec9944de5250343247f47`。
- PR Head 记录仍为 `b7d4e5d0bfa16cc74ebe20de9eef3ce5752ca772`；PR 不存在合并提交，不能把关闭误记为合并或验收完成。
- 对应 Backend Run `48966352523` 仍 PENDING，Jobs API 空；Maven/PostgreSQL 服务级 IT 仍 NOT_RUN。
- 本轮不擅自重开 PR、不另建替代 PR、不推送到已关闭分支；后续后端提交必须先确定新的承载 PR/分支基线，且保留原 PR 作为未合并历史记录。

### Admin PR #454 E2E 状态更新

Run `48964503662`，Head `2a3b1dc3ef515bd388d88338d32634ddc9adf8ee`：
- 基础 Job：3 项 SUCCESS（Admin page standard unit tests、Changed admin page standard、Typecheck and build）。
- AI Dev isolation E2E Job `150603174467` 仍 IN_PROGRESS，但以下两个步骤已完成并 FAILURE：
  - `Run AI Dev navigation, configuration and MCP grant E2E`
  - `Run AI Dev requirement analysis review E2E`
- `Run AI Dev proposal/request race E2E` 仍 IN_PROGRESS。
- AI Studio/video E2E Job `150603174471` 仍 QUEUED。
- Workflow Run API 显示 queued，Job API 却已返回上述部分执行结果；以 Job 级 step 状态记录，不将整个 Run 宣告完成。
- 失败 Job 的日志下载端点当前返回 BlobNotFound，Run artifacts 列表为空。因此失败根因、测试数、日志路径尚不可核实，明确标记 `FAILURE_DETAILS_UNAVAILABLE`，不能猜测根因或直接改业务代码。
- Admin PR 的 changed-file 清单仅包含 API、国际化、MenuPage、PermissionPage，没有权限挂载专项 Playwright 测试文件；现有 `e2e/onevue-permissions.spec.ts` 是通用权限矩阵测试，不覆盖历史权限挂载的成功、幂等、跨菜单冲突、刷新后树关系。

### 当前执行边界与下一步

1. Admin：先获取 AI Dev 两个失败步骤的可读 Playwright trace/log；若 GitHub 已清理日志，则重跑失败的单项测试前必须确认不会重复执行仍 queued/running 的同一测试。不能用失败 Job 作为权限专项回归结论。
2. Admin：补充挂载专项 E2E，至少覆盖真实 UI 选择 MENU、提交 permissionId/menuId、成功刷新后 BUTTON 真实出现在指定 MENU children、待挂载列表移除；另覆盖同目标幂等反馈、跨菜单 409、目录/BUTTON 目标禁选、请求失败不乐观更新。
3. Backend：由于 #1683 已关闭未合并，不向该 PR 假装继续开发；新的后端代码/IT 需要在明确的新 PR 上承载。真实事务 IT 继续使用隔离 onevue_it 与 Spring R2DBC 事务代理。
4. Code History：记录本轮 PR 关闭、Job 失败/运行状态、证据缺失与未完成专项验收，避免后续交接继续沿用“Backend PR OPEN”的旧状态。

### 本轮状态

- Backend PR #1683：CLOSED / NOT MERGED；不能作为开放中的实现 PR。
- Backend CI Run 48966352523：PENDING / Jobs 空；本地 Maven 与 PostgreSQL：NOT_RUN。
- Admin PR #454：OPEN / DRAFT；3 个基础 Job SUCCESS；AI Dev E2E 两步骤 FAILURE、一项 IN_PROGRESS；AI Studio/video QUEUED；权限挂载专项 E2E NOT_RUN。
- Code History PR #69：OPEN / DRAFT；最新文档提交后 ahead/behind 需重新核实。
- 未合并、未部署、未更改生产授权数据。


### 同一轮 CI 后续状态增量（再次轮询）

再次读取 Run `48964503662` 的 Job/Step 状态后，AI Dev isolation E2E 的第三个步骤也已结束：
- `Run AI Dev navigation, configuration and MCP grant E2E`：FAILURE
- `Run AI Dev requirement analysis review E2E`：FAILURE
- `Run AI Dev proposal/request race E2E`：FAILURE
- `Dump AI Dev frontend log on failure`：SUCCESS（仅表示日志转储步骤执行成功，不代表 E2E 成功）
- `Preserve AI Dev Playwright evidence`：IN_PROGRESS
- AI Studio/video E2E：仍 QUEUED
- Run API 状态仍返回 queued，不能误判为 workflow 已完成。

失败 Job 当前仍未拿到可读日志/Playwright artifacts，失败原因、断言内容、测试数量仍未知。三项 E2E 均记为 FAILURE，但根因保持 UNKNOWN；权限专项 E2E 仍 NOT_RUN。
