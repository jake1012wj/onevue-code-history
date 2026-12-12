# 2026-12-12 RBAC 菜单作用域与节点类型约束恢复

## 背景与基线

- Backend main 基线：`9157de18682e354496ba8b242737a90e78692f1c`。
- 原 Backend PR #1669：`CLOSED` 且 `merged=false`；不能将其关闭状态视为完整修复已合并。
- 静态对比 main 与原分支发现：main 只保留了 MENU 有后代时禁止转成 BUTTON 的部分逻辑；节点类型白名单、父节点类型约束、GLOBAL 子节点父级作用域约束未完整进入 main。
- 本次修复以 main 为基线新建 PR #1670，避免复用已关闭的 PR 分支。

## 代码变更

分支：`fix/rbac-menu-scope-type-constraints-20261212`

提交：
- `888f1883b6ab13b01f30542e7bafa6926e35ac05`：恢复创建/更新菜单的类型白名单、父节点类型与作用域校验。
- `5706e6d71795f54a7d5356ae896ca4ddb18b80f0`：恢复已有边界测试。
- `675641fc6cd9187e6c7a1d5e5ac8359f780d8182`：补充更新路径的 GLOBAL/TENANT 作用域及非法父节点测试。

约束：
1. 菜单节点类型只允许 1=目录、2=菜单、3=按钮。
2. BUTTON 必须直接挂在 type=2 MENU 下。
3. 目录/MENU 不能挂在 BUTTON 或历史未知类型节点下。
4. GLOBAL 资源不能挂在 TENANT 私有父节点下。
5. TENANT 子节点允许挂在 GLOBAL 父节点下，保持平台共享目录能力。
6. 不改历史 Flyway、权限表结构、role_permission 语义或 Security evaluator。

## 测试补充

新增/恢复覆盖：
- 创建和更新时拒绝未知节点类型。
- 创建和更新 GLOBAL 资源时拒绝 TENANT 父节点。
- 创建和更新时拒绝挂在未知类型父节点下。
- 保留 TENANT 子节点挂 GLOBAL 父节点的合法路径。
- 保留已有 MENU 转 BUTTON 时存在后代节点的拦截测试。

## PR 与验收

- PR: https://github.com/jake1012wj/onevue-webflux/pull/1670
- 当前状态：OPEN / DRAFT。
- Head SHA：`675641fc6cd9187e6c7a1d5e5ac8359f780d8182`。
- Backend Run #9946：`48938092617`，当前 QUEUED；尚无可认定 PASS 的 Job。
- Maven 本地测试：NOT_RUN。
- 合并：未执行；部署：未执行。

## 后续核验

- 确认 `findListByParentId` SQL 实际返回递归后代，而接口注释写“直接子菜单”；评估是否增加语义明确的直接子节点查询，避免调用方误用。
- 检查软删除子节点与历史异常父子关系的恢复策略；不得静默清理历史授权。
- 补充租户作用域、菜单更新、删除及角色授权回归测试；共享 PostgreSQL/Outbox 检查不重复执行。
- 后续验收需记录精确 SHA、Run/Job ID、命令、退出码、测试数、失败数和日志路径。
