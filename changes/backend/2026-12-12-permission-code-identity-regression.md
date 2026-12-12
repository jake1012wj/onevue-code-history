# 权限挂载历史编码身份回归修复记录

日期：2026-12-12

## 背景与风险

权限挂载功能进入 Backend 主干后，复核最终主干文件发现历史权限编码被 `trim()`。权限编码是授权关联的身份字段，不是展示文本。对其做规范化会改变原始身份，可能使菜单 BUTTON.permission 与权限目录 code、角色权限关联 permission_code 不再逐字一致。

## 主干与修复分支证据

- Backend 主干基线：`647403ba6813d7c8809ec9944de5250343247f47`
- 主干问题文件 Blob：`81e1583b64a306dafada3236518efecb95e96e1f`
- 原功能分支正确实现 Blob：`4f061971dd9da0ba8c35f4a8997173aaca1d2ce3`
- 修复 PR：[#1684](https://github.com/jake1012wj/onevue-webflux/pull/1684)
- 修复分支：`fix/authz-preserve-historical-permission-code-20261212`
- 修复 Head：`eff788765f371f299974c0173157c51dbeab283f`
- 修复提交：`c0c072c6d045a46c1aeb01139c8984ff039ab012`（源码）；`eff788765f371f299974c0173157c51dbeab283f`（测试）

## 修复范围

1. 查重比较使用权限编码原始值，不执行 trim。
2. 创建 BUTTON 时原样复制历史权限编码。
3. 增加首尾空格编码的精确保留回归测试。
4. 恢复并覆盖锁顺序、锁获取失败关闭等既有测试边界。
5. 保持变更仅涉及挂载服务与对应单元测试，不改权限目录和 role_permission 关联。

## 前后端链路复核

### Admin

- `src/pages/admin/MenuPage.tsx` Blob：`955a506cc4752342fe64365acc4d004ecc1cfd7a`
- `src/pages/admin/PermissionPage.tsx` Blob：`7b29c90d01ff637c76bc1164e2d2238d87387ef6`
- `src/pages/admin/menuResourceCatalog.mjs` Blob：已核实递归映射保留子节点结构。
- `src/api/admin.ts` Blob：`6d4bfc0a0fc5153cf8f08f21ae91d7bb1b653e72`

复核结论：

1. 菜单管理页通过 `fetchAuthorizationResourceCatalog()` 一次读取菜单树、未关联权限和菜单数据策略摘要。
2. 菜单树映射递归保留 BUTTON 子节点；菜单管理页在所属菜单下创建 BUTTON，不依赖独立按钮权限页面。
3. `PermissionPage` 仅作为未关联权限治理面板，提供挂载到 MENU 的操作，不提供独立创建、编辑、删除按钮权限的入口。
4. 目标菜单选择器排除 BUTTON，并将非 MENU 节点设为不可选。
5. 上述为源码静态复核，不代表浏览器 E2E 已通过。

### Backend

- `OnevueMenuRepository` Blob：`8ec3e36ce69f56a2ee4712ca097e52456e022471`
- `PermissionServiceImpl` Blob：`b6755f5253c1f4e5c1b79379d95ce4b1dc811c35`
- `MenuPermissionMountController` Blob：`07f4e8437fea3357297f7104d4fd7b525092ddc7`

复核结论：

1. 用户菜单查询同时连接角色菜单授权，并通过 `role_permission.permission_code` 校验带权限码的菜单节点。
2. 权限更新、单条删除、批量删除与挂载采用菜单树事务锁优先、权限行锁随后的一致锁顺序；批量删除先全部校验再统一删除。
3. 因此集成验收必须同时覆盖角色菜单授权与按钮权限码授权，不能仅断言 BUTTON 节点写入成功。
4. 本节为静态源码复核，不等于并发测试或真实数据库验收。

## 验收状态（按实际查询记录）

Backend PR #1684 Run：`48968355850`（Run #10053），Head：`eff788765f371f299974c0173157c51dbeab283f`。

最近查询时：
- Alert adapter security smoke：SUCCESS
- Unit tests：QUEUED
- PostgreSQL integration tests：QUEUED
- 本地 Maven/JUnit：NOT_RUN
- PostgreSQL 服务级事务与并发验收：NOT_RUN / NOT_VERIFIED

Admin 主干 Run：`48967987743`（Run #3034），Head：`2d53c3974e0c7c900f0da2da2953d2f93f54cfdb`。最近查询：Admin page standard unit tests：SUCCESS；Changed admin page standard：SUCCESS；Typecheck and build：IN_PROGRESS。

以上排队状态不构成通过。不得将 Mock、静态分析或 repository-only SQL 测试等同于真实 Spring R2DBC service transaction 验收。

## 第二处权限编码身份回归：授权资源树错误 trim

进一步复核发现，主干 `AuthorizationResourceTreeService` 在 `mappedPermissionKeys` 与 `permissionKey` 中也执行 `trim()`。这会导致同一作用域下 `" system:user:export "` 与 `"system:user:export"` 被错误视为同一个权限，未挂载的标准编码可能因此从治理列表消失。

独立修复 PR：[#1685](https://github.com/jake1012wj/onevue-webflux/pull/1685)

- 分支：`fix/authz-resource-tree-exact-permission-code-20261212`
- 基线：`647403ba6813d7c8809ec9944de5250343247f47`
- 服务提交：`7d5feb73d7e236118fbacced9a29767397897910`
- 测试提交 / Head：`d2b7ff82df6ce394d395db0e37f953e9577f1fb2`
- 服务 Blob：`fd5f99d34cee640205c8600b9f600dc4b9663b8d`
- 测试 Blob：`dd002ee6ecf3cafced3030d8dbc4c81fe6164282`
- 新增回归测试：同一 TENANT 作用域下，首尾空格编码精确映射到既有 BUTTON，去空格的另一个编码仍必须保留在未关联权限列表。
- CI Run：`48969382360`（Run #10054），最近查询状态 QUEUED；本地 Maven/JUnit：NOT_RUN；PostgreSQL 服务级验收：NOT_RUN / NOT_VERIFIED。
- PR #1685 为 Draft/Open，未合并、未部署。因 PR #1684 已进入 main，PR #1685 当前 base `main` 已前移至 `c865b838c403c516ea0d90e44c116e04f8e2d415`，GitHub 最近一次重新查询报告 mergeable=true，但 PR base_sha 仍记录旧基线 `647403ba6813d7c8809ec9944de5250343247f47`，而当前 main 已前进至 `c865b838c403c516ea0d90e44c116e04f8e2d415`；合并前仍需确认 PR 基线同步和最新 CI，不可仅依赖 mergeable 标志。Run `48969382360` 最近三个 Job 均 QUEUED。

此修复与 PR #1684 分离：#1684 修复挂载写入身份，#1685 修复资源目录识别身份；两者共同保证历史权限编码全链路不被 trim。

## 第三处权限模型边界：角色菜单分配不得接收 BUTTON

进一步检查 Admin `RolePage.tsx` 与 Backend `RoleServiceImpl.validateMenuIds()`：

1. Admin `toTreeData()` 过滤 `type === 3`，菜单选择树只提交 MENU/目录节点。
2. 按钮权限通过 `renderMenuPermissionTree()` 按真实菜单父子关系展示，并由 `role_permission.permission_code` 管理。
3. Backend 原先只校验菜单可见性和作用域，没有拒绝 BUTTON ID；直接调用接口仍可能把 BUTTON 写入 `onevue_role_menu`。

独立修复 PR：[#1686](https://github.com/jake1012wj/onevue-webflux/pull/1686)

- 分支：`fix/authz-role-menu-assignment-reject-button-20261212`
- 基线：`c865b838c403c516ea0d90e44c116e04f8e2d415`（当前 main）
- 服务提交：`4dddaea969b354fc41659eb35ece0e0f47d2a99e`
- 测试提交 / Head：`be69b7472adfa609a7aa810264459e3eb0e180ca`
- 增加服务校验：任何 `type=3` 节点混入菜单分配请求，整批在删除旧关系前拒绝。
- 增加测试：合法 MENU + BUTTON 混合请求失败，且不删除、不插入 `role_menu`。
- CI Run：`48969661634`（Run #10056），最近三个 Job 均 QUEUED。
- 本地 Maven/JUnit：NOT_RUN；PostgreSQL 服务级验收：NOT_RUN / NOT_VERIFIED。
- PR #1686 为 Draft/Open，未合并、未部署。

## 第四处修复：旧资源树 PR 基线重放

旧 PR #1685 的 base 仍停留在 #1684 合并前的旧 SHA。没有直接合并旧分支，而是基于当前 main `c865b838c403c516ea0d90e44c116e04f8e2d415` 重新应用相同窄范围修复。

新 PR：[#1687](https://github.com/jake1012wj/onevue-webflux/pull/1687)

- 分支：`fix/authz-resource-tree-exact-code-rebased-20261212`
- 服务提交：`c34c5bd368b6d18baa4e70b120f89fef1e6b9650`
- 测试提交 / Head：`8f67873e3d1c38722385e0d08467722a1df071b2`
- 基线：`c865b838c403c516ea0d90e44c116e04f8e2d415`
- 服务 Blob：`fd5f99d34cee640205c8600b9f600dc4b9663b8d`
- 测试 Blob：`6ffd3a49234315944fb2841a74d6b2ad630a37b6`
- 重新基于当前 main 的测试文件追加原始编码差异回归用例，避免覆盖主干新增测试。
- CI Run：`48970096688`（Run #10057），最近三项 Job 均 QUEUED。
- 本地 Maven/JUnit：NOT_RUN；PostgreSQL 服务级验收：NOT_RUN / NOT_VERIFIED。
- PR #1687 Draft/Open，未合并、未部署。旧 PR #1685 保留供追踪，不作为当前可合并版本。

## 第五处补齐：挂载服务真实 PostgreSQL 事务验收

新建 [PR #1688](https://github.com/jake1012wj/onevue-webflux/pull/1688)，分支：`test/authz-menu-permission-mount-postgres-it-20261212`。

- 基线：`c865b838c403c516ea0d90e44c116e04f8e2d415`
- Head：`38d681b18f2ff3e925e164c6f969dbc2907d1b7`
- 新增 `MenuPermissionMountServicePostgresIT`，使用真实 PostgreSQL 临时表、Spring Data R2DBC repository、`R2dbcTransactionManager` 和 `TransactionInterceptor`。
- 成功路径断言：真实 BUTTON 写入；原 `onevue_permission` 和 `onevue_role_permission` 保持不变。
- 回滚路径断言：BUTTON insert 后注入异常，整个挂载事务回滚，角色权限关系保持不变。
- Backend CI 新增独立 PostgreSQL step，并纳入现有 `check_postgres_suite_coverage.py --strict` 覆盖审计。
- CI Run：`48970404128`（Run #10058），最近三项 Job 均 QUEUED。
- 本地 Maven/JUnit：NOT_RUN。
- 双连接并发挂载、attach 与权限更新/删除竞争：尚未覆盖，NOT_VERIFIED。
- PR #1688 Draft/Open，未合并、未部署。

该 IT 不是完整并发验收；必须等待 CI 实际运行，并检查测试报告与退出码后才能判定成功。

## PostgreSQL 服务级验收缺口

现有 `PermissionRepositoryLockingPostgresIT` 通过真实 PostgreSQL 验证仓储 SQL 与行锁行为；`OnevueMenuServiceImplTransactionalProxyTest` 使用模拟事务管理器验证代理回滚调用路径。两者都没有覆盖真实 `MenuPermissionMountService` 的完整 Spring R2DBC 服务事务。

必须使用隔离测试数据库、完整权限/菜单/角色关联 schema、独立连接和生产式 R2DBC TransactionManager/Spring transactional proxy，覆盖：

1. 成功挂载后原 permission 与 role_permission 关联不变。
2. BUTTON 写入后注入失败，整个事务回滚。
3. 两个独立连接并发将同一 permission 挂载到不同 MENU，只有一个成功创建。
4. attach 与 permission code 更新/删除竞争，验证锁顺序与保护规则。
5. GLOBAL/TENANT 同编码隔离。
6. 同一事务重复获取 advisory lock 不死锁，释放符合预期。
7. 角色菜单授权与按钮权限码授权组合下，用户菜单树返回结果正确。

## 操作边界

PR #1684 已由仓库状态确认于 2026-12-12T11:36:33Z 合并，主干合并提交为 `c865b838c403c516ea0d90e44c116e04f8e2d415`。本轮没有执行合并或部署操作。该 PR 的 CI Run `48968355850` 最近仍有 Job `in_progress/queued`，所以代码已合并不等于全部验收通过；仍须追踪最终结果。未获得明确授权前，不合并其他 PR、不部署。验收结论以对应 SHA 的实际运行记录为准。
