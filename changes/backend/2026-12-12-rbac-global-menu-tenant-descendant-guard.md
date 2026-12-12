# 2026-12-12 RBAC 全局菜单跨租户后代结构保护

## 背景与发现

复核 MENU→BUTTON 类型变更保护时发现一个跨租户边界遗漏：

- 既有菜单结构规则允许 TENANT 子菜单挂在 GLOBAL 父菜单下，以支持平台共享目录。
- 旧的 `existsAnyDescendantIncludingDeleted(parentId, tenantId)` 仅查询 GLOBAL 与当前 tenantId 可见节点。
- 平台管理员将 GLOBAL 菜单转为 BUTTON 时，可能漏掉其他租户挂载的子菜单，造成 BUTTON 节点仍有子节点的非法结构。

该问题属于菜单资源树结构完整性，不涉及登录、Security、TenantContext 或 RBAC evaluator。

## 修复方案

Backend PR：[#1671](https://github.com/jake1012wj/onevue-webflux/pull/1671)

分支：`fix/rbac-menu-postgres-local-acceptance-20261212`

实现调整：

1. Repository 查询增加 `includeAllTenants` 参数。
2. 被修改节点为 GLOBAL 时，平台级结构检查覆盖所有租户分支；被修改节点为 TENANT 时，只检查当前租户分支。
3. 递归 CTE 携带 `branch_tenant_id`。从 GLOBAL 分支进入某个 TENANT 分支后，后续只沿该租户分支递归；保留历史 GLOBAL 后代检查，不穿越其他租户中间节点。
4. 查询不应用软删除过滤，历史软删除后代仍参与结构约束。
5. 服务层单测新增 GLOBAL 菜单有租户子菜单时拒绝转换为 BUTTON。
6. PostgreSQL IT 新增 GLOBAL 菜单同时挂载多个租户分支的覆盖。

## 关键提交

- `a643293ea6a183b6a86e32fea78bbb5b79ebcc99`：GLOBAL 菜单检查全部租户分支。
- `5d62930241446f2efd27848d00afddaac5b902c5`：服务调用根据父菜单作用域选择检查范围。
- `e84febdab8f31ec9e02e4f1bc357077e5612d5b5`：新增 PostgreSQL 多租户分支用例。
- `2617fa05fda3512c5a67ba3507aeb156c2980de6`：新增服务层 GLOBAL→BUTTON 拒绝用例。
- `9f5182da87f2853bcbc29ced9ee37c16ce2421b7`：保留租户分支中的 GLOBAL 后代结构检查。

当前 PR HEAD：`9f5182da87f2853bcbc29ced9ee37c16ce2421b7`。

## 验收证据与限制

- GitHub 源码/差异静态复核：已执行。
- 精确 HEAD Hosted Run：`48942234872`，状态 `pending`，Jobs API 暂无 Job；在线验收 `NOT_VERIFIED`。
- 本地 Maven、定向 JUnit、真实 PostgreSQL IT：`NOT_RUN`。
- 本地验收入口：`bash scripts/acceptance/run-rbac-menu-postgres-local.sh`，要求 `ONEVUE_IT_DB_URL`、`ONEVUE_IT_DB_APP_USER`、`ONEVUE_IT_DB_APP_PASSWORD`，仅允许专用 `onevue_it*` 数据库。
- PR 保持 Draft，未合并；未部署；未修改 Runner 配置。

不得将静态审查或旧 SHA 的测试结果记为本次修复通过。新 SQL 与新增测试必须在精确 HEAD 上完成 Maven/真实 PostgreSQL 验收后才能关闭该风险。
