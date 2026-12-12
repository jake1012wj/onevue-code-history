# 2026-12-12 用户角色分配目标角色校验修复

## 代码基线
- Backend main：`4d0bcc9fc8833088fba60c5083d52a6e62500376`
- 修复分支：`fix/rbac-user-role-target-validation-20261212`
- 当前提交：`cfa777c6cc71e0cb931f2196aa4b1043d1e768c5`
- Draft PR：[#1672](https://github.com/jake1012wj/onevue-webflux/pull/1672)
- 关联：Backend #1558、#1556、#1557

## 缺陷
`AdminServiceImpl.assignRoles(userId, roleIds)` 原先只检查角色是否存在、租户字段是否越界和部分 GLOBAL 角色规则，没有验证 `status`、`is_deleted`，也没有拒绝未知 `scope_type` 或错误的 GLOBAL/TENANT 字段组合。

对照 `RoleServiceImpl.validateManagedRole`，角色管理入口会拒绝停用/软删除角色并严格检查 GLOBAL/TENANT 作用域。两个写入口定义不一致。

## 修复
文件：`onevue-system/src/main/java/com/onevue/system/admin/service/impl/AdminServiceImpl.java`

- SELECT 增加 `status`、`is_deleted`。
- 要求 `status=1`；`is_deleted` 非空时必须为 0。
- GLOBAL 要求 `tenant_id IS NULL)；TENANT 要求 `tenant_id=current tenant`；其他 scopeType 拒绝。
- 目标角色按 ID 排序并使用 PostgreSQL `FOR SHARE`，在当前事务内锁定角色状态，避免校验与写关联之间被并发停用/软删除。
- 保留原有 GLOBAL/受保护角色分配限制，不扩大 platformAdmin 权限。
- 关联替换和现有 `USER_ROLE_ASSIGNMENT` authVersion/Outbox 逻辑未改变。

## 新增测试
文件：`onevue-system/src/test/java/com/onevue/system/admin/service/impl/AdminServiceRoleIsolationIT.java`

新增四个 PostgreSQL IT：
1. `rejectsDisabledRoleAndDoesNotWriteRevocationEvent`
2. `rejectsSoftDeletedRoleAndDoesNotWriteRevocationEvent`
3. `rejectsUnknownRoleScopeAndDoesNotWriteRevocationEvent`
4. `rejectsGlobalRoleWithTenantIdAndDoesNotWriteRevocationEvent`

每个拒绝用例验证现有用户角色关联保持不变，且 authVersion/Outbox 生产端未被调用。

## 验收状态
- 当前 PR 为 Draft，尚未合并。
- 本轮未运行 Maven/JUnit/PostgreSQL；全部新增测试仍为 NOT_RUN。
- GitHub push workflow 暂无匹配运行记录。
- 本地验收必须在专用 onevue_it 数据库执行，并记录完整 SHA、命令、退出码、测试数、失败数和日志路径。
- 未修改 Runner 配置、未部署。

## 后续验收
- Maven 编译和相关单元测试。
- `AdminServiceRoleIsolationIT` PostgreSQL 集成测试。
- 额外验证角色状态更新与用户角色分配并发时，行锁保证先后顺序正确。
- 确认数据库 schema 的 `is_deleted` 默认值和非空约束；代码对 NULL 采取与现有 RoleService 一致的兼容处理。

## 第二轮静态对照补充：受保护租户角色

进一步逐行对照 `RoleServiceImpl.validateManagedRole` 后发现，原分配入口还存在一个同类差异：角色管理入口把 `GLOBAL` 或 `is_protected=true` 都视为平台级保护对象，要求 platformAdmin；用户角色分配入口此前只在 GLOBAL 分支检查保护标志，可能让普通租户管理员分配 `TENANT + is_protected=true` 角色。

已在同一 PR 补齐：
- 校验条件改为 `(validGlobal || role.isProtected()) && !platformAdmin`。
- 新增 PostgreSQL IT `rejectsProtectedTenantRoleForTenantAdminAndDoesNotWriteRevocationEvent`，验证普通租户管理员不能分配受保护租户角色，原关联不变且不写 Outbox。
- 最新代码提交：`0d33b8a5d0117983e974fcecc100be6e471fb45a`。
- 最新测试提交：`9e5be0e7666d397286b8e645dd9ad69685d5fa73`。
- 验收仍 NOT_RUN，等待 CI。

同时增加兼容性正向测试 `allowsPlatformAdminToAssignProtectedTenantRole`：平台管理员分配受保护租户角色仍然允许，并验证用户角色关联更新及 `USER_ROLE_ASSIGNMENT` Outbox 事件。这样覆盖“租户管理员拒绝、平台管理员允许”的权限边界两侧。
最新测试提交：`1ce792ff44f528fd5a62e7839734d29d2fe0ae22`。

## 最新验收轮询（2026-12-12 14:53 +08:00）

- Backend PR #1672 最新 HEAD：`1ce792ff44f528fd5a62e7839734d29d2fe0ae22`。
- 对应 Workflow Run：`48943873813`，状态 `pending`，尚无 Jobs 返回；不得记为 PASS。
- 旧 Run `48943383207` 绑定旧 SHA `cfa777c6cc71e0cb931f2196aa4b1043d1e768c5`，仍 QUEUED，不代表最新提交。
- Admin main Run `48942521023`：Changed admin page standard Job `150530628046` SUCCESS；Typecheck/build Job `150530628252` QUEUED；Admin page standard unit tests Job `150530628547` QUEUED。
- 本地 Maven/JUnit/PostgreSQL 仍 NOT_RUN。
- 本轮再次确认 `assignRoles` 方法带 `@Transactional`；角色 `FOR SHARE` 锁与用户 `FOR UPDATE`、关系替换及 authVersion/Outbox 在同一事务边界内。角色目标行按 ID 排序，后续需用并发 PostgreSQL IT 验证与停用/软删除事务的竞争顺序。

## 第三轮兼容性补充：GLOBAL 角色正向路径

新增 PostgreSQL IT：`allowsPlatformAdminToAssignGlobalRoleToTenantMember`。
- 将测试角色改为合法 GLOBAL（`tenant_id=NULL`、`scope_type=GLOBAL`、`is_protected=false`）。
- 平台管理员在当前租户上下文中为该租户成员分配 GLOBAL 角色应成功。
- 验证 user_role 关联仍按当前租户保存，并写入对应租户的 `USER_ROLE_ASSIGNMENT` Outbox 事件。
- 最新测试提交：`0b21912ab69edb8a99f10fea4a402220a799a5ef`。

最新 CI 观察：
- 之前最新 SHA `1ce792ff44f528fd5a62e7839734d29d2fe0ae22` 的 Run `48943873813` 已 CANCELLED；不是测试失败，也不是 PASS。
- 该分支最新 SHA `0b21912ab69edb8a99f10fea4a402220a799a5ef` 当前未发现新的 workflow run。
- 因最新代码没有可用 CI 结果，本地 Maven/PostgreSQL 仍 NOT_RUN，验收 NOT_VERIFIED。

## 最新 SHA 的 CI 已创建（复核更正）

- 最新 HEAD `0b21912ab69edb8a99f10fea4a402220a799a5ef` 对应 Workflow Run `48944327936`，状态 `pending`。
- Jobs API 当前返回空数组，尚未分配/返回可核验的 Job；不能记为 PASS。
- 前一轮“最新 SHA 尚无新 Run”的观察已被后续刷新结果更正；Run 已创建，当前处于 pending。


## 2026-12-12 主干状态再纠正：角色分配校验修复已进入 main

此前根据 PR #1672 的 `state=closed, merged=false` 将其改动判定为“未进入主干”，这个结论不准确。重新检查 main 分支、提交父链和文件内容后确认：

- 当前 Backend main SHA：`827520630c743f94fd43152e3f4ddc0da1e898ce`。
- main 最新提交：`fix(authz): validate active role scope before user assignment (#1672)`。
- 该提交父节点包含基线 `4d0bcc9fc8833088fba60c5083d52a6e62500376` 和角色校验提交 `1ce792ff44f528fd5a62e7839734d29d2fe0ae22`，并且 main 的 `AdminServiceImpl.assignRoles` 已实际包含目标角色 status/is_deleted、严格 GLOBAL/TENANT 组合、受保护角色 platformAdmin 校验及排序 `FOR SHARE`。
- main 的 `AdminServiceRoleIsolationIT` 当前包含：停用拒绝、软删除拒绝、未知 scope 拒绝、GLOBAL 带 tenant_id 拒绝、租户管理员分配受保护角色拒绝、平台管理员分配受保护租户角色允许。原有跨租户拒绝用例也保留。
- 关闭 PR #1672 的 PR API 状态仍是 `closed / merged=false`，但不能据此否认代码已经通过独立提交进入 main；后续以 main SHA 和实际文件为准。
- 最新 PR 分支 HEAD `0b21912ab69edb8a99f10fea4a402220a799a5ef` 上额外的 `allowsPlatformAdminToAssignGlobalRoleToTenantMember` 正向用例目前未出现在 main 测试文件中，不能计入主干覆盖。

### 当前验收状态
- main SHA `827520630c743f94fd43152e3f4ddc0da1e898ce` 对应 Push Run `48944932125`：当前 `pending`，Jobs API 为空，Combined Status 无检查项。
- Maven/JUnit/PostgreSQL 本地验收：`NOT_RUN`。
- 因此生产代码已进入 main，但目标 PostgreSQL 集成测试尚未获得可核验执行证据，整体验收仍 `NOT_VERIFIED`。
- 下一步：在当前 main 上补齐合法 GLOBAL 角色正向用例（确认其未被后续提交引入），然后对专用 PostgreSQL 数据库执行相关 IT；同时检查角色状态更新与分配的锁竞争。不得重复复制 main 已有六个用例。

本次结论来自 main 文件与 commit diff 的直接核对，不依据 PR 的 merged 标志推断代码是否进入主干。