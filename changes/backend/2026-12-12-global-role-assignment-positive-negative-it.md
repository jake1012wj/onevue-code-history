# GLOBAL 角色分配正反向集成测试补齐

日期：2026-12-12  
项目：onevue-webflux  
关联：Backend PR #1673、Issue #1558、Issue #1559

## 背景

当前主干 `AdminServiceImpl.assignRoles` 对目标角色执行状态、软删除、作用域和受保护角色校验。合法 GLOBAL 角色要求 `scope_type='GLOBAL'` 且 `tenant_id IS NULL`，并且只有平台管理员可以分配。此前主干已有 GLOBAL 作用域字段矛盾的拒绝测试，但缺少“合法 GLOBAL 角色由平台管理员允许、由普通租户管理员拒绝”的成对覆盖。

## 本次测试变更

分支：`test/rbac-global-role-assignment-positive-20261212`  
PR：https://github.com/jake1012wj/onevue-webflux/pull/1673  
最新提交：`7c6faa359e39f481a09c756709ffc0b96446ea4c`  
基线 main：`827520630c743f94fd43152e3f4ddc0da1e898ce`

新增两条 PostgreSQL 集成测试：

1. `rejectsGlobalRoleForTenantAdminAndDoesNotWriteRevocationEvent`
   - 构造合法 GLOBAL 角色（`tenant_id IS NULL`）。
   - 普通租户管理员尝试分配时应返回 `ROLE-ASSIGN-FORBIDDEN`。
   - 原角色关系保持不变，不产生 `USER_ROLE_ASSIGNMENT` Outbox 事件。

2. `allowsPlatformAdminToAssignGlobalRoleToTenantMember`
   - 平台管理员在目标租户上下文为该租户成员分配合法 GLOBAL 角色。
   - 断言关系表按当前操作租户记录关联。
   - 断言产生 `USER_ROLE_ASSIGNMENT` Outbox 事件。

本次只补测试，没有修改生产业务逻辑，也没有改变 user-global authVersion 语义。

## 验收证据

- 最新 Head SHA：`7c6faa359e39f481a09c756709ffc0b96446ea4c`
- 在线 CI：Run #9973 / Run ID `48945945095`，状态 `pending`，尚无可读取 Jobs 结果。
- 本地 PostgreSQL 集成测试：`NOT_RUN`，未连接 onevue-mac 本地 Runner/测试数据库。
- PR #1673：Draft、Open、未合并、未部署。
- 静态差异检查已完成；不能替代编译和集成测试。

## 后续门禁

1. 等待 Run #9973 实际结束并检查 Unit、PostgreSQL IT、Security smoke 三个 Job 的结果和日志。
2. 在本地 PostgreSQL Runner 对同一 SHA 执行对应 IT，并记录命令、退出码、测试数、失败数和日志路径。
3. 明确 GLOBAL 角色关系记录使用操作租户归属的业务语义，并核查跨租户成员的授权快照。
4. 独立验证 Outbox Worker 在目标环境的开关、实例数、积压和 DEAD 事件；配置未知时保持 `NOT_VERIFIED`。
5. 继续完成旧 JWT 在角色变更后的失效端到端测试。不得将 BFF Session 撤销等同于 Bearer JWT 撤销。

## 状态

测试代码已提交 PR 待验收；生产权限实现没有因本次测试变更而宣称完成。


## 后续测试隔离修复（2026-12-12）

复核 `@AfterEach removeFixture()` 时发现，GLOBAL 用例把 fixture 角色 `roleANew` 的 `tenant_id` 置空，而原清理语句只按租户 ID 删除角色，可能留下 GLOBAL 测试角色污染后续测试。

已在 PR #1673 增加清理前恢复逻辑：将 `roleANew` 的 `tenant_id` 恢复为 `tenantA`、`scope_type` 恢复为 `TENANT`，随后执行原有租户范围删除。

- 修复提交：`6b48b1644d92e08cb814a46088aa85cfc106f6b0`
- 最新在线验收：Run #9974 / ID `48946184732`，pending，Jobs 暂无返回。
- 本地 PostgreSQL IT：`NOT_RUN`。
